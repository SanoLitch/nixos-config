{
  config,
  lib,
  pkgs,
  secrets,
  ...
}:
let
  cfg = config.host.apps.otp;
in
{
  options.host.apps.otp.enable =
    lib.mkEnableOption "OTP relay subscriber (codes from mac-mini ntfy -> clipboard)";

  config = lib.mkIf cfg.enable {
    home-manager.users."${secrets.user.username}" = {
      imports = [ ./hm.nix ];
    };

    # A TCP stream that was open across suspend may be dead without the client
    # noticing; reconnect right after resume instead of waiting for a timeout.
    powerManagement.resumeCommands = ''
      ${pkgs.systemd}/bin/systemctl --user --machine=${secrets.user.username}@ \
        try-restart otp-subscriber.service || true
    '';
  };
}
