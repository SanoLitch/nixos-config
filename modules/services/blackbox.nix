{ config, lib, pkgs, secrets, ... }:
let
  inherit (lib) concatMap concatMapStringsSep listToAttrs nameValuePair replaceStrings;

  s = secrets.vps;
  bbPort = config.services.prometheus.exporters.blackbox.port;

  # mihomo inbound listeners on router-home, one per VLESS path.
  mihomoHost = "192.168.20.1";
  mihomoApi = "http://${mihomoHost}:9090";

  paths = [
    { name = "auto";           port = 17890; exitIps = [ s.vps.turkey s.vps.moldova ]; }
    { name = "turkey-direct";  port = 17891; exitIps = [ s.vps.turkey ]; }
    { name = "turkey-relay";   port = 17892; exitIps = [ s.vps.turkey ]; }
    { name = "moldova-direct"; port = 17893; exitIps = [ s.vps.moldova ]; }
    { name = "moldova-relay";  port = 17894; exitIps = [ s.vps.moldova ]; }
  ];
  # Concrete paths that the PROXY fallback group can select.
  selectablePaths = builtins.filter (p: p.name != "auto") paths;

  proxyUrl = p: "http://probe:${s.probeSecret}@${mihomoHost}:${toString p.port}";
  ipRegex = ips: "^(${concatMapStringsSep "|" (replaceStrings [ "." ] [ "\\." ]) ips})$";

  # ---------- blackbox modules ----------
  pathModules = concatMap (p: [
    (nameValuePair "exit_${p.name}" {
      prober = "http";
      timeout = "10s";
      http = {
        proxy_url = proxyUrl p;
        preferred_ip_protocol = "ip4";
        valid_status_codes = [ 200 ];
        fail_if_body_not_matches_regexp = [ (ipRegex p.exitIps) ];
      };
    })
    (nameValuePair "download_${p.name}" {
      prober = "http";
      timeout = "15s";
      http = {
        proxy_url = proxyUrl p;
        preferred_ip_protocol = "ip4";
        valid_status_codes = [ 200 ];
      };
    })
  ]) paths;

  # Succeeds only for the path currently selected in the PROXY group.
  activeModules = map (p:
    nameValuePair "active_${p.name}" {
      prober = "http";
      timeout = "5s";
      http = {
        preferred_ip_protocol = "ip4";
        valid_status_codes = [ 200 ];
        authorization = { type = "Bearer"; credentials = s.apiSecret; };
        fail_if_body_not_matches_regexp = [ ''"now":\s*"${p.name}"'' ];
      };
    }) selectablePaths;

  tlsModule = sni: {
    prober = "tcp";
    timeout = "5s";
    tcp = {
      preferred_ip_protocol = "ip4";
      tls = true;
      tls_config = {
        server_name = sni;
        insecure_skip_verify = true;
      };
    };
  };

  blackboxConfig = {
    modules = listToAttrs (pathModules ++ activeModules) // {
      tcp_connect = {
        prober = "tcp";
        timeout = "5s";
        tcp.preferred_ip_protocol = "ip4";
      };
      # TSPU passes the TCP handshake and drops the TLS ClientHello by SNI,
      # so a plain TCP connect cannot detect blocking — complete a TLS handshake with the real SNI.
      tls_turkey = tlsModule s.sni.turkey;
      tls_moldova = tlsModule s.sni.moldova;
      icmp = {
        prober = "icmp";
        timeout = "5s";
        icmp.preferred_ip_protocol = "ip4";
      };
    };
  };

  # ---------- scrape jobs ----------
  # Every target carries its own module via the __param_module label.
  blackboxJob = { name, interval ? null, timeout ? null, targets }:
    {
      job_name = name;
      metrics_path = "/probe";
      static_configs = map (t: {
        targets = [ t.target ];
        labels = t.labels // { __param_module = t.module; };
      }) targets;
      relabel_configs = [
        { source_labels = [ "__address__" ]; target_label = "__param_target"; }
        { source_labels = [ "__param_target" ]; target_label = "instance"; }
        { target_label = "__address__"; replacement = "127.0.0.1:${toString bbPort}"; }
      ];
    }
    // lib.optionalAttrs (interval != null) { scrape_interval = interval; }
    // lib.optionalAttrs (timeout != null) { scrape_timeout = timeout; };

  hostIp = {
    relay = s.relay.ip;
    turkey = s.vps.turkey;
    moldova = s.vps.moldova;
  };

  probe = module: check: host: service: port: {
    target = "${hostIp.${host}}:${toString port}";
    inherit module;
    labels = { inherit host service check; };
  };
  tcp = probe "tcp_connect" "tcp";
  tls = sni: probe "tls_${sni}" "tls";
in
{
  # NOTE: direct checks rely on the relay and VPS IPs being in nikki.proxy.reserved_ip on router-home.
  # Otherwise nikki redirects the TCP into mihomo, which accepts it itself and every check passes.
  # (mihomo's tun.route-exclude-address does not help: nikki captures TCP via nft redirect, not TUN.)

  services.prometheus.exporters.blackbox = {
    enable = true;
    listenAddress = "127.0.0.1";
    configFile = pkgs.writeText "blackbox.yml" (builtins.toJSON blackboxConfig);
  };

  services.prometheus.scrapeConfigs = [
    # End-to-end: exit IP through each mihomo inbound.
    (blackboxJob {
      name = "vless-exit";
      interval = "1m";
      timeout = "15s";
      targets = map (p: {
        target = "https://api.ipify.org";
        module = "exit_${p.name}";
        labels.path = p.name;
      }) paths;
    })

    # End-to-end: small download, catches frozen connections. Limited size/rate to spare LTE traffic.
    (blackboxJob {
      name = "vless-download";
      interval = "10m";
      timeout = "20s";
      targets = map (p: {
        target = "https://speed.cloudflare.com/__down?bytes=131072";
        module = "download_${p.name}";
        labels.path = p.name;
      }) paths;
    })

    # Which path the PROXY fallback group currently uses (mihomo API).
    (blackboxJob {
      name = "vless-active";
      targets = map (p: {
        target = "${mihomoApi}/proxies/PROXY";
        module = "active_${p.name}";
        labels.path = p.name;
      }) selectablePaths;
    })

    # Direct checks of the relay and both VPS, bypassing mihomo.
    (blackboxJob {
      name = "vless-direct";
      targets = [
        (tls "turkey" "relay" "turkey-forward" 443)
        (tls "moldova" "relay" "moldova-forward" 8443)
        (tcp "relay" "ssh" s.relay.sshPort)
        (tls "turkey" "turkey" "vless" 443)
        (tls "moldova" "moldova" "vless" 443)
        {
          target = hostIp.relay;
          module = "icmp";
          labels = { host = "relay"; service = "icmp"; check = "icmp"; };
        }
      ];
    })
  ];
}
