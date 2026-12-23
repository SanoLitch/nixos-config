{
  config,
  lib,
  secrets,
  ...
}:
let
  cfg = config.host.apps.loop;
in
{
  options.host.apps.loop.enable = lib.mkEnableOption "LOOP messenger";
  config = lib.mkIf cfg.enable {
    home-manager.users."${secrets.user.username}" = {
      imports = [ ./hm.nix ];
    };
  };
}
