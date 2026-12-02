{ pkgs, ... }:
let
  dotnet = pkgs.dotnet-sdk_10;
  godot = pkgs.godot-mono.overrideAttrs { dotnet-sdk = dotnet; };
in
{
  home.packages = [
    godot
  ];
}
