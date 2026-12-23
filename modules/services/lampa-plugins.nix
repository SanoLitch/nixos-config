{ inputs, pkgs, ... }:
let
  port = 8091;
  plugins = inputs.lampa-plugins or (pkgs.runCommand "lampa-plugins-empty" { } "mkdir $out");
in
{
  services.nginx = {
    enable = true;

    virtualHosts."lampa-plugins" = {
      listen = [
        {
          addr = "0.0.0.0";
          inherit port;
        }
      ];
      root = "${plugins}";

      locations."/".extraConfig = ''
        autoindex on;
        expires -1;
        add_header 'Access-Control-Allow-Origin' '*' always;
        add_header 'Access-Control-Allow-Methods' 'GET, OPTIONS' always;
        add_header 'Access-Control-Allow-Headers' '*' always;
      '';
    };
  };

  networking.firewall.allowedTCPPorts = [ port ];
}
