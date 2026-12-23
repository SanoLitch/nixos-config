{
  config,
  lib,
  secrets,
  ...
}:
let
  cfg = config.host.apps.krita;
in
{
  options.host.apps.krita.enable = lib.mkEnableOption "Krita";
  config = lib.mkIf cfg.enable {
    home-manager.users."${secrets.user.username}" = {
      imports = [ ./hm.nix ];
    };
  };
}
