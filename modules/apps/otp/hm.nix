# PC side of the OTP relay (server side: modules/services/otp on mac-mini).
# Contract of the "out" topic: message = the code only, title = source label.
{ pkgs, secrets, ... }:
let
  ntfy = secrets.ntfy;

  # Run by `ntfy subscribe` for every message; fields arrive as NTFY_* env vars.
  otp-receive = pkgs.writeShellApplication {
    name = "otp-receive";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.wl-clipboard
      pkgs.libnotify
    ];
    text = ''
      max_age=120 # after suspend the server may replay a cached, stale code

      code="''${NTFY_MESSAGE:-}"
      if ! [[ "$code" =~ ^[A-Za-z0-9-]{4,40}$ ]]; then
        echo "otp-receive: message does not match the contract, ignored" >&2
        exit 0
      fi
      if (( $(date +%s) - ''${NTFY_TIME:-0} > max_age )); then
        echo "otp-receive: stale code ignored" >&2
        exit 0
      fi

      printf '%s' "$code" | wl-copy
      notify-send -a "OTP" -i dialog-password -u normal -t 20000 \
        "Код скопирован" "$code · ''${NTFY_TITLE:-}"
    '';
  };
in
{
  systemd.user.services.otp-subscriber = {
    Unit = {
      Description = "OTP relay subscriber: codes from ntfy to clipboard";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.ntfy-sh}/bin/ntfy subscribe ${ntfy.url}/${ntfy.topics.out} ${otp-receive}/bin/otp-receive";
      Environment = [
        "NTFY_TOKEN=${ntfy.users.pc.token}"
        "NTFY_LOG_LEVEL=warn"
      ];
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
