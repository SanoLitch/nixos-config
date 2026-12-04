{ config, ... }:
let
  nodePort = config.services.prometheus.exporters.node.port;
  amPort = config.services.prometheus.alertmanager.port;
in
{
  services.prometheus = {
    enable = true;
    port = 9090;
    retentionTime = "365d";
    # Used in alert "Source" links (GeneratorURL), so it must be reachable from a phone.
    webExternalUrl = "http://192.168.20.10:${toString config.services.prometheus.port}/";

    globalConfig = {
      scrape_interval = "30s";
      evaluation_interval = "30s";
    };

    scrapeConfigs = [
      {
        job_name = "openwrt";
        # More frequent than global so short bursts (e.g. speedtest) are visible on throughput graphs.
        scrape_interval = "10s";
        static_configs = [
          {
            targets = [ "192.168.10.1:9100" ];
            labels.instance_name = "router-outdoor";
          }
          {
            targets = [ "192.168.20.1:9100" ];
            labels.instance_name = "router-home";
          }
        ];
      }
      {
        job_name = "node";
        static_configs = [
          {
            targets = [ "127.0.0.1:${toString nodePort}" ];
            labels.instance_name = "mac-mini";
          }
        ];
      }
    ];

    alertmanagers = [
      { static_configs = [ { targets = [ "127.0.0.1:${toString amPort}" ]; } ]; }
    ];

    rules = [
      (builtins.toJSON {
        groups = [
          {
            name = "exporters";
            rules = [
              {
                alert = "ExporterDown";
                expr = "up == 0";
                for = "2m";
                labels.severity = "critical";
                annotations = {
                  icon = "🔌";
                  summary = "Exporter down: {{ $labels.instance_name }} ({{ $labels.instance }})";
                  description = "Job {{ $labels.job }} on {{ $labels.instance }} has been unreachable for more than 2 minutes.";
                };
              }
            ];
          }

          {
            name = "wifi";
            rules = [
              {
                # Router is up but the STA interface is not associated: the series is missing entirely,
                # or iwinfo reports a zero BSSID / zero quality.
                alert = "WifiStaDisassociated";
                expr = ''
                  (
                    up{job="openwrt", instance_name="router-outdoor"} == 1
                    unless on (instance) wifi_network_quality{mode="Client"}
                  )
                  or wifi_network_quality{mode="Client"} == 0
                  or wifi_network_quality{mode="Client", bssid="00:00:00:00:00:00"}
                '';
                for = "1m";
                labels.severity = "critical";
                annotations = {
                  icon = "📶";
                  summary = "{{ $labels.instance_name }}: Wi-Fi STA lost association";
                  description = "Wi-Fi client{{ if $labels.ifname }} {{ $labels.ifname }} ({{ $labels.ssid }}){{ end }} has not been associated with an access point for more than 1 minute.";
                };
              }
              {
                alert = "WifiStaWeakSignal";
                expr = ''wifi_network_signal_dbm{mode="Client"} < -75 and wifi_network_signal_dbm{mode="Client"} > -100'';
                for = "10m";
                labels.severity = "warning";
                annotations = {
                  icon = "📉";
                  summary = "{{ $labels.instance_name }}: weak signal on {{ $labels.ifname }}";
                  description = "Signal to {{ $labels.ssid }} ({{ $labels.bssid }}) is {{ $value }} dBm (threshold -75 dBm) for more than 10 minutes.";
                };
              }
            ];
          }

          {
            name = "pingmon";
            rules = [
              {
                alert = "MainRouterUnreachable";
                expr = ''pingmon_up{name="main-router"} == 0'';
                for = "2m";
                labels.severity = "critical";
                annotations = {
                  icon = "📡";
                  summary = "Main router {{ $labels.target }} is unreachable from {{ $labels.instance_name }}";
                  description = "{{ $labels.target }} has not responded to ping for more than 2 minutes.";
                };
              }
              {
                alert = "InternetDown";
                expr = ''
                  max by (instance, instance_name) (pingmon_up{name!="main-router"}) == 0
                  and on (instance) pingmon_up{name="main-router"} == 1
                '';
                for = "2m";
                labels.severity = "critical";
                annotations = {
                  icon = "🌐";
                  summary = "No internet from {{ $labels.instance_name }}";
                  description = "Main router responds, but no external target has responded to ping for more than 2 minutes.";
                };
              }
              {
                alert = "PingmonStale";
                expr = "time() - pingmon_last_run_timestamp_seconds > 60";
                for = "2m";
                labels.severity = "warning";
                annotations = {
                  icon = "⏱️";
                  summary = "pingmon on {{ $labels.instance_name }} is stuck";
                  description = "Last pingmon round was {{ $value | humanizeDuration }} ago.";
                };
              }
            ];
          }

          {
            name = "mwan3";
            rules = [
              {
                alert = "Mwan3FailoverToLte";
                expr = ''mwan3_policy_percent{policy="failover", interface="wwan"} > 0'';
                for = "1m";
                labels.severity = "critical";
                annotations = {
                  icon = "📱";
                  summary = "{{ $labels.instance_name }}: running on LTE";
                  description = "Failover policy routes {{ $value }}% of traffic via wwan: the primary link is down.";
                };
              }
              {
                alert = "Mwan3BackupDown";
                expr = ''mwan3_interface_online{interface="wwan"} == 0'';
                for = "10m";
                labels.severity = "warning";
                annotations = {
                  icon = "🛟";
                  summary = "{{ $labels.instance_name }}: LTE backup link is down";
                  description = "mwan3 has considered wwan offline for more than 10 minutes: there is nothing to fail over to if the primary link goes down.";
                };
              }
              {
                alert = "Mwan3MetricsStale";
                expr = "time() - mwan3_metrics_timestamp_seconds > 180";
                labels.severity = "warning";
                annotations = {
                  icon = "🧊";
                  summary = "{{ $labels.instance_name }}: mwan3 metrics are stale";
                  description = "mwan3 metrics have not been updated for {{ $value | humanizeDuration }}.";
                };
              }
            ];
          }

          {
            name = "vless";
            rules = [
              {
                alert = "VlessAllDown";
                expr = ''probe_success{job="vless-exit", path="auto"} == 0'';
                for = "3m";
                labels.severity = "critical";
                annotations = {
                  icon = "🔐";
                  summary = "VPN is down: exit-IP check via path=auto fails";
                  description = "Requests through the mihomo auto (fallback) inbound have not returned an expected VPS exit IP for more than 3 minutes.";
                };
              }
              {
                alert = "RelayDown";
                # Relay host liveness only; broken forwarding paths are covered by VlessAllDown.
                expr = ''probe_success{job="vless-direct", host="relay", service=~"ssh|icmp"} == 0'';
                for = "3m";
                labels.severity = "critical";
                annotations = {
                  icon = "🛰";
                  summary = "Relay host is unreachable ({{ $labels.service }})";
                  description = "{{ $labels.service }} check to {{ $labels.instance }} has been failing for more than 3 minutes.";
                };
              }
            ];
          }
        ];
      })
    ];
  };

  networking.firewall.allowedTCPPorts = [ config.services.prometheus.port ];
}
