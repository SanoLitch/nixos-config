{
  config,
  lib,
  pkgs,
  ...
}@args:
let
  cfg = config.host.hardware.split-keyboard;
in
{
  options.host.hardware.split-keyboard.enable = lib.mkEnableOption "Split keybords";
  config = lib.mkIf cfg.enable (import ./system.nix args);
}
