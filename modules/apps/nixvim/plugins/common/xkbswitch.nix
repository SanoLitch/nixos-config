{ pkgs, ... }:
let
  niri-xkbswitch = pkgs.stdenv.mkDerivation {
    pname = "niri-xkbswitch";
    version = "0.1.0";

    dontUnpack = true;
    src = ./niri_xkbswitch.c;

    buildPhase = ''
      runHook preBuild
      $CC -O2 -Wall -Wextra -shared -fPIC "$src" -o libnirikbswitch.so
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 libnirikbswitch.so "$out/lib/libnirikbswitch.so"
      runHook postInstall
    '';
  };

  vim-xkbswitch-niri = pkgs.vimPlugins.vim-xkbswitch.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace plugin/xkbswitch.vim \
        --replace-fail \
          "if !has('macunix') && has('unix') && empty(\$DISPLAY) && empty(\$SWAYSOCK)" \
          "if !has('macunix') && has('unix') && empty(\$DISPLAY) && empty(\$SWAYSOCK) && empty(\$NIRI_SOCKET)"
    '';
  });
in
{
  extraPlugins = [ vim-xkbswitch-niri ];

  globals = {
    XkbSwitchEnabled = 1;
    XkbSwitchLib = "${niri-xkbswitch}/lib/libnirikbswitch.so";
    XkbSwitchNLayout = "0";
  };
}
