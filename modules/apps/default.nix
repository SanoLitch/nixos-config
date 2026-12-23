{ lib, ... }:
{
  imports = [
    ./antigravity
    ./claude
    ./opencode
    ./keepassxc
    ./mpv
    ./syncthing
    ./zen
    ./steam
    ./easy-effects
    ./nixvim
    ./clash-verge
    ./zoom
    ./misc
    ./sunshine
    ./helium
    ./vinegar
    ./rtk
    ./mempalace
    ./godot
    ./blender
    ./obsidian
    ./otp
    ./krita
    ./loop
  ];

  host = {
    apps = {
      antigravity.enable = lib.mkDefault true;
      claude.enable = lib.mkDefault true;
      opencode.enable = lib.mkDefault true;
      keepassxc.enable = lib.mkDefault true;
      mpv.enable = lib.mkDefault true;
      syncthing.enable = lib.mkDefault true;
      zen.enable = lib.mkDefault true;
      helium.enable = lib.mkDefault true;
      steam.enable = lib.mkDefault true;
      easyeffects.enable = lib.mkDefault true;
      krita.enable = lib.mkDefault true;
      loop.enable = lib.mkDefault true;
      nixvim.enable = lib.mkDefault true;
      clash-verge.enable = lib.mkDefault true;
      zoom.enable = lib.mkDefault true;
      misc.enable = lib.mkDefault true;
      rtk.enable = lib.mkDefault true;
      mempalace.enable = lib.mkDefault false;
      obsidian.enable = lib.mkDefault true;
      sunshine.enable = lib.mkDefault false;
      vinegar.enable = lib.mkDefault false;
      godot.enable = lib.mkDefault false;
      blender.enable = lib.mkDefault false;
      otp.enable = lib.mkDefault false;
    };
  };
}
