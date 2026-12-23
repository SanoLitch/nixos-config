{
  config,
  lib,
  secrets,
  ...
}:
let
  cfg = config.host.apps.opencode;
in
{
  options.host.apps.opencode.enable = lib.mkEnableOption "OpenCode";

  config = lib.mkIf cfg.enable {
    home-manager.users."${secrets.user.username}" = {
      imports = [ ./hm.nix ];
    };
  };
}
