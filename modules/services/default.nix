{ ... }:
{
  imports = [
    ./cloudflared.nix
    ./forgejo.nix
    ./jackett.nix
    ./syncthing.nix
    ./torrserver.nix
    ./lampa-plugins.nix
    ./flaresolver.nix
    ./prometheus.nix
    ./node-exporter.nix
    ./alertmanager.nix
    ./grafana.nix
    ./blackbox.nix
    ./otp
  ];
}
