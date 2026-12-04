{ config, pkgs, secrets, ... }:
let
  tg = secrets.tg.alertsBot;
  mailFrom = secrets.email.private_1;
  mailTo = secrets.email.private_2;

  # Header: status/severity icon + alert type icon (the `icon` annotation from the rule).
  # Telegram HTML mode requires escaping of <, > and & — hence `html` and reReplaceAll.
  templates = pkgs.writeText "telegram.tmpl" ''
    {{ define "telegram.status" -}}
    {{- if eq .Status "resolved" }}✅ <b>RESOLVED</b>
    {{- else if eq .Labels.severity "critical" }}🔴 <b>CRITICAL</b>
    {{- else if eq .Labels.severity "warning" }}🟠 <b>WARNING</b>
    {{- else }}🔵 <b>{{ .Labels.severity | toUpper | html }}</b>
    {{- end }}
    {{- end }}

    {{ define "telegram.message" -}}
    {{- range $i, $a := .Alerts }}
    {{- if $i }}

    {{ end -}}
    {{ template "telegram.status" $a }} {{ $a.Annotations.icon }} <b>{{ $a.Labels.alertname | html }}</b>
    {{ $a.Annotations.summary | html }}
    {{ $a.Annotations.description | html }}
    {{ if $a.Labels.instance_name }}🖥 <code>{{ $a.Labels.instance_name | html }}</code> · {{ end }}<a href="{{ $a.GeneratorURL | reReplaceAll "&" "&amp;" }}">Source</a>
    {{- end }}
    {{- end }}
  '';

  telegram = {
    bot_token = tg.token;
    chat_id = tg.chatId;
    parse_mode = "HTML";
    message = ''{{ template "telegram.message" . }}'';
    send_resolved = true;
  };

  email = {
    to = mailTo.address;
    from = mailFrom.address;
    smarthost = "smtp.gmail.com:587";
    auth_username = mailFrom.address;
    auth_password = mailFrom.password;
    require_tls = true;
    send_resolved = true;
  };
in
{
  services.prometheus.alertmanager = {
    enable = true;
    port = 9093;
    configuration = {
      templates = [ "${templates}" ];

      route = {
        # warning: Telegram only
        receiver = "telegram";
        group_by = [ "alertname" "instance" ];
        group_wait = "30s";
        group_interval = "5m";
        repeat_interval = "4h";

        routes = [
          # critical: Telegram and email
          {
            matchers = [ ''severity="critical"'' ];
            receiver = "telegram-email";
          }
        ];
      };

      receivers = [
        {
          name = "telegram";
          telegram_configs = [ telegram ];
        }
        {
          name = "telegram-email";
          telegram_configs = [ telegram ];
          email_configs = [ email ];
        }
      ];

      # Without STA association the main router is unreachable anyway: notify only about the root cause.
      inhibit_rules = [
        {
          source_matchers = [ ''alertname="WifiStaDisassociated"'' ];
          target_matchers = [ ''alertname=~"MainRouterUnreachable|InternetDown"'' ];
          equal = [ "instance" ];
        }
        # mwan3 values are frozen: alerts based on them cannot be trusted.
        {
          source_matchers = [ ''alertname="Mwan3MetricsStale"'' ];
          target_matchers = [ ''alertname=~"Mwan3FailoverToLte|Mwan3BackupDown"'' ];
          equal = [ "instance" ];
        }
      ];
    };
  };

  networking.firewall.allowedTCPPorts = [ config.services.prometheus.alertmanager.port ];
}
