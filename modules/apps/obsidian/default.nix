{
  config,
  lib,
  secrets,
  ...
}@args:
let
  cfg = config.host.apps.obsidian;
in
{
  options.host.apps.obsidian.enable = lib.mkEnableOption "Obsidian";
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
