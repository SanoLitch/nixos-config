{ pkgs, ... }:
let
  pname = "loop-desktop";
  version = "6.0.4";
  src = pkgs.fetchurl {
    url = "https://artifacts.wilix.dev/repository/loop-files/loop-${version}/loop-desktop-${version}-linux-x86_64.AppImage";
    hash = "sha256-Z3zFxqLlS2/ISVMAkYiTEzZiS4PoHaCxhnaLTVXqhdw=";
  };
  contents = pkgs.appimageTools.extractType2 { inherit pname version src; };
  loop = pkgs.appimageTools.wrapType2 {
    inherit pname version src;
    extraInstallCommands = ''
      install -Dm444 ${contents}/loop-desktop.png $out/share/icons/hicolor/512x512/apps/loop-desktop.png
      install -Dm444 ${contents}/loop-desktop.desktop $out/share/applications/loop-desktop.desktop
      substituteInPlace $out/share/applications/loop-desktop.desktop \
        --replace-fail 'Exec=AppRun   %U' 'Exec=${pname} --ozone-platform-hint=auto --enable-wayland-ime %U' \
        --replace-fail 'MimeType=x-scheme-handler/loop;x-scheme-handler/ru.loop.app;x-scheme-handler/ru.loop.app.beta;x-scheme-handler/http;x-scheme-handler/https;x-scheme-handler/ftp;x-scheme-handler/mailto;x-scheme-handler/tel;' 'MimeType=x-scheme-handler/loop;x-scheme-handler/ru.loop.app;x-scheme-handler/ru.loop.app.beta;'
    '';
  };
in
{
  home.packages = [ loop ];
}
