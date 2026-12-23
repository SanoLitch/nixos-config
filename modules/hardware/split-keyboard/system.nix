{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    vial
  ];

  hardware.keyboard.qmk.enable = true;

  services.udev.packages = with pkgs; [
    vial
    qmk-udev-rules
  ];
}
