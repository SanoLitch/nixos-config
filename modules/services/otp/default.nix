# One-time code relay (server side, mac-mini).
#
#   iPhone Shortcut ──POST raw SMS text──▶ ntfy topic "in"   (user iphone: write-only)
#   goimapnotify (IMAP IDLE, 2 Gmail boxes) ─▶ otp-mail ─┐
#   otp-handler: ntfy subscribe "in" ────────────────────┴─▶ otp-handle (regex)
#        └─▶ code found ─▶ ntfy topic "out" (user handler)  ─▶ PC subscriber (user pc: read-only)
#
# Contract of the "out" topic: message = the code only, title = source label
# ("SMS" / "Почта"), tag "key". The PC side lives in modules/apps/otp.
{
  lib,
  pkgs,
  secrets,
  ...
}:
let
  ntfy = secrets.ntfy;
  port = toString ntfy.port;
  localUrl = "http://127.0.0.1:${port}";

  # Message text in (stdin, or $NTFY_MESSAGE when run by `ntfy subscribe`),
  # code out to the "out" topic. Neither the text nor the code is logged.
  otp-handle = pkgs.writeShellApplication {
    name = "otp-handle";
    runtimeInputs = [
      pkgs.perl
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      # Usage: otp-handle [SOURCE_LABEL] < text
      if [[ -n "''${NTFY_ID:-}" ]]; then
        text="''${NTFY_MESSAGE:-}"
        label="''${1:-''${NTFY_TITLE:-SMS}}"
      else
        text="$(cat)"
        label="''${1:-SMS}"
      fi

      code="$(printf '%s' "$text" | perl ${./extract.pl})"
      [[ -n "$code" ]] || { echo "otp-handle: no code found" >&2; exit 0; }

      jq -cn --arg topic ${lib.escapeShellArg ntfy.topics.out} --arg code "$code" --arg title "$label" \
          '{topic: $topic, message: $code, title: $title, tags: ["key"], priority: 4}' |
        curl -fsS --max-time 10 -o /dev/null \
          -H "Authorization: Bearer ${ntfy.users.handler.token}" \
          --data-binary @- ${localUrl}/ ||
        { echo "otp-handle: publish failed" >&2; exit 1; }
      echo "otp-handle: code forwarded" >&2
    '';
  };

  otp-mail-fetch = pkgs.writers.writePython3Bin "otp-mail-fetch" {
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ./mail-fetch.py);

  # Run by goimapnotify on new mail; $OTP_IMAP_CONFIG comes from the service env.
  otp-mail = pkgs.writeShellApplication {
    name = "otp-mail";
    runtimeInputs = [
      otp-mail-fetch
      otp-handle
    ];
    text = ''
      text="$(otp-mail-fetch "$OTP_IMAP_CONFIG" "$1")"
      [[ -n "$text" ]] || exit 0
      printf '%s' "$text" | otp-handle "Почта"
    '';
  };

  mailAccounts = [
    "private_1"
    "private_2"
  ];

  imapConfig = pkgs.writeText "otp-goimapnotify.json" (
    builtins.toJSON {
      configurations = map (alias: {
        inherit alias;
        inherit (secrets.email.${alias}.imap) host port;
        tls = true;
        username = secrets.email.${alias}.username;
        password = secrets.email.${alias}.password;
        boxes = [
          {
            mailbox = "INBOX";
            onNewMail = "${otp-mail}/bin/otp-mail ${alias}";
          }
        ];
      }) mailAccounts;
    }
  );

  hardening = {
    DynamicUser = true;
    ProtectSystem = "strict";
    ProtectHome = true;
    PrivateTmp = true;
    PrivateDevices = true;
    NoNewPrivileges = true;
    RestrictAddressFamilies = [
      "AF_INET"
      "AF_INET6"
      "AF_UNIX"
    ];
    Restart = "always";
    RestartSec = 5;
  };
in
{
  services.ntfy-sh = {
    enable = true;
    settings = {
      base-url = ntfy.url;
      listen-http = ":${port}";
      log-level = "info"; # info never logs message bodies

      # Codes must not outlive their usefulness.
      cache-duration = "5m";
      web-root = "disable";
      enable-signup = false;
      enable-login = false;

      auth-default-access = "deny-all";
      auth-users = map (u: "${u}:${ntfy.users.${u}.hash}:user") [
        "iphone"
        "handler"
        "pc"
      ];
      auth-tokens = map (u: "${u}:${ntfy.users.${u}.token}:${u}") [
        "iphone"
        "handler"
        "pc"
      ];
      auth-access = [
        "iphone:${ntfy.topics."in"}:wo"
        "handler:${ntfy.topics."in"}:ro"
        "handler:${ntfy.topics.out}:wo"
        "pc:${ntfy.topics.out}:ro"
      ];
    };
  };

  networking.firewall.allowedTCPPorts = [ ntfy.port ];

  systemd.services.otp-handler = {
    description = "OTP relay: extract codes from incoming SMS texts";
    wantedBy = [ "multi-user.target" ];
    after = [ "ntfy-sh.service" ];
    wants = [ "ntfy-sh.service" ];
    path = [ pkgs.bash ];
    environment = {
      NTFY_TOKEN = ntfy.users.handler.token;
      NTFY_LOG_LEVEL = "warn";
    };
    serviceConfig = hardening // {
      ExecStart = "${pkgs.ntfy-sh}/bin/ntfy subscribe ${localUrl}/${ntfy.topics."in"} ${otp-handle}/bin/otp-handle";
    };
  };

  systemd.services.otp-imapnotify = {
    description = "OTP relay: watch Gmail INBOXes via IMAP IDLE";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "otp-handler.service"
    ];
    path = [ pkgs.bash ];
    environment.OTP_IMAP_CONFIG = imapConfig;
    serviceConfig = hardening // {
      ExecStart = "${pkgs.goimapnotify}/bin/goimapnotify -conf ${imapConfig} -log-level info";
      StateDirectory = "otp-mail";
      RestartSec = 30;
    };
  };
}
