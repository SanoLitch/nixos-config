{
  secrets,
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    cloudflared
  ];

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings = {
      personal-git = {
        header = ''Match host "${secrets.git.personal.ssh_host}"'';
        ProxyCommand = "${pkgs.cloudflared}/bin/cloudflared access ssh --hostname %h";
        StrictHostKeyChecking = "no";
      };

      "*" = {
        ControlMaster = "auto";
        ControlPath = "~/.ssh/sockets/%r@%h-%p";
        ControlPersist = "10m";
      };
    };
  };
}
