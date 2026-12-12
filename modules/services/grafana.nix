{ config, pkgs, ... }:
let
  promPort = config.services.prometheus.port;
  amPort = config.services.prometheus.alertmanager.port;
  grafanaPort = 3001; # 3000 is taken by forgejo
  secretKey = "/var/lib/grafana/secret_key";
in
{
  services.grafana = {
    enable = true;
    settings = {
      server = {
        http_addr = "0.0.0.0";
        http_port = grafanaPort;
      };
      security.secret_key = "$__file{${secretKey}}";
      analytics.reporting_enabled = false;
      "auth.anonymous" = {
        enabled = true;
        org_role = "Viewer";
      };
    };

    provision = {
      enable = true;
      datasources.settings = {
        apiVersion = 1;
        datasources = [
          {
            name = "Prometheus";
            uid = "prometheus"; # referenced by dashboards
            type = "prometheus";
            access = "proxy";
            url = "http://127.0.0.1:${toString promPort}";
            isDefault = true;
          }
          {
            name = "Alertmanager";
            type = "alertmanager";
            access = "proxy";
            url = "http://127.0.0.1:${toString amPort}";
            jsonData.implementation = "prometheus";
          }
        ];
      };

      dashboards.settings.providers = [
        {
          name = "default";
          options.path = ./grafana-dashboards;
          allowUiUpdates = false;
        }
      ];
    };
  };

  # Generate secret_key once so it does not end up in the world-readable /nix/store
  systemd.services.grafana-secret-key = {
    description = "Generate Grafana secret_key";
    wantedBy = [ "grafana.service" ];
    before = [ "grafana.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      if [ ! -s ${secretKey} ]; then
        install -d -m 0700 -o grafana -g grafana /var/lib/grafana
        ${pkgs.openssl}/bin/openssl rand -hex 32 > ${secretKey}
        chown grafana:grafana ${secretKey}
        chmod 0400 ${secretKey}
      fi
    '';
  };

  networking.firewall.allowedTCPPorts = [ grafanaPort ];
}
