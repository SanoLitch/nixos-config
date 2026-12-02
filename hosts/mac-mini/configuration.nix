{
  inputs,
  hostname,
  pkgs,
  secrets,
  lib,
  ...
}:
{
  nixpkgs.config = {
    allowUnfreePredicate =
      pkg:
      builtins.elem (lib.getName pkg) [
        "vault"
      ];
  };

  imports = [
    inputs.home-manager.nixosModules.home-manager

    ./hardware-configuration.nix
    ./substituter.nix
    ../../modules/apps
    ../../modules/core
    ../../modules/hardware
    ../../modules/services
    ../../modules/terminal
    ../../modules/cli

    inputs.nixos-hardware.nixosModules.apple-t2
  ];

  boot.kernelPackages =
    let
      kernelPkgs = inputs.nixpkgs-t2.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      t2Kernel = kernelPkgs.callPackage "${inputs.nixos-hardware-t2}/apple/t2/pkgs/linux-t2" { };
    in
    lib.mkForce (kernelPkgs.linuxPackagesFor t2Kernel);

  boot.initrd.kernelModules = lib.mkForce [
    "btrfs"
    "dm_mod"
  ];

  home-manager = {

    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "bak";

    extraSpecialArgs = { inherit inputs secrets; };

    users."${secrets.user.username}" =
      { ... }:
      {
        home.stateVersion = "26.11";
      };
  };

  users.users.${secrets.user.username} = {
    isNormalUser = true;
    initialPassword = secrets.user.password;
    extraGroups = secrets.user.groups;
    shell = pkgs.zsh;
  };

  time.timeZone = "Europe/Moscow";
  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocaleSettings = {
      LC_TIME = "ru_RU.UTF-8";
    };
  };
  networking.hostName = hostname;

  host = {
    core = {
      vpn.enable = false;
    };
    hardware = {
      audio.enable = false;
      bluetooth.enable = true;
      graphics.enable = false;
      keyd.enable = false;
      power.enable = false;
    };
    cli = {
      calendar.enable = false;
      email.enable = false;
    };
    apps = {
      antigravity.enable = false;
      claude.enable = false;
      keepassxc.enable = true;
      mpv.enable = false;
      syncthing.enable = false;
      zen.enable = false;
      helium.enable = false;
      steam.enable = false;
      easyeffects.enable = false;
      nixvim.enable = true;
      clash-verge.enable = false;
      zoom.enable = false;
      misc.enable = false;
      rtk.enable = false;
      mempalace.enable = false;
      obsidian.enable = false;
    };
    terminal = {
      fastfetch.enable = false;
      kitty.enable = false;
    };
  };

  system.stateVersion = "26.11";
}
