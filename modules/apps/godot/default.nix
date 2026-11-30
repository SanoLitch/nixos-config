{
  config,
  lib,
  secrets,
  ...
}@args:
let
  cfg = config.host.apps.godot;
in
{
  options.host.apps.godot.enable = lib.mkEnableOption "Godot";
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
