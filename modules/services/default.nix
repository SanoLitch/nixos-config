{ ... }:
{
  imports = [
    ./cloudflared.nix
    ./forgejo.nix
    ./jackett.nix
    ./syncthing.nix
    ./torrserver.nix
    ./flaresolver.nix
    ./mempalace.nix
    ./prometheus.nix
    ./node-exporter.nix
    ./alertmanager.nix
    ./grafana.nix
    ./blackbox.nix
    ./otp
  ];
}
