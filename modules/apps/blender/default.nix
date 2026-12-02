{
  config,
  lib,
  secrets,
  ...
}@args:
let
  cfg = config.host.apps.blender;
in
{
  options.host.apps.blender.enable = lib.mkEnableOption "Blender";
  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        home-manager.users."${secrets.user.username}" = {
          imports = [ ./hm.nix ];
        };
      }
      # (import ./system.nix args)
    ]
  );
}
