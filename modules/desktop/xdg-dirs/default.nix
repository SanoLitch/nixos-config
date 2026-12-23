{ config, lib, secrets, ... }:
let
  cfg = config.host.desktop.xdg-dirs;
in
{
  options.host.desktop.xdg-dirs.enable = lib.mkEnableOption "Lowercase XDG user directories";

  config = lib.mkIf cfg.enable {
    home-manager.users."${secrets.user.username}" = {
      imports = [ ./hm.nix ];
    };
  };
}
