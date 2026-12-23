{ config, lib, ... }:
let
  home = config.home.homeDirectory;
  dirs = {
    Desktop = "desktop";
    Documents = "documents";
    Downloads = "downloads";
    Music = "music";
    Pictures = "pictures";
    Public = "public";
    Templates = "templates";
    Videos = "videos";
    Projects = "projects";
  };
in
{
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    desktop = "${home}/desktop";
    documents = "${home}/documents";
    download = "${home}/downloads";
    music = "${home}/music";
    pictures = "${home}/pictures";
    publicShare = "${home}/public";
    templates = "${home}/templates";
    videos = "${home}/videos";
    projects = "${home}/projects";
  };

  home.activation.migrateXdgUserDirs = lib.hm.dag.entryBefore [ "writeBoundary" ] (
    lib.concatStrings (
      lib.mapAttrsToList (old: new: ''
        if [ -d "${home}/${old}" ] && [ ! -L "${home}/${old}" ] && [ ! -e "${home}/${new}" ]; then
          run mv $VERBOSE_ARG "${home}/${old}" "${home}/${new}"
        fi
      '') dirs
    )
  );
}
