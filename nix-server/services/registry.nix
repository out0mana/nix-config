{ config, lib, ... }:
{
  options.homelab = {
    domain = lib.mkOption {
      type = lib.types.str;
      default = "ew.lan";
      description = "Base domain used for generated nginx vhosts and Homer links.";
    };
    scheme = lib.mkOption {
      type = lib.types.str;
      default = "http";
      description = "Scheme used for generated Homer links.";
    };
    groups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          icon = lib.mkOption {
            type = lib.types.str;
            default = "fas fa-folder";
          };
          order = lib.mkOption {
            type = lib.types.int;
            default = 100;
          };
        };
      });
      default = { };
      description = "Homer groups and their presentation metadata.";
    };
    services = lib.mkOption {
      type = lib.types.listOf (lib.types.submodule {
        options = {
          subdomain = lib.mkOption { type = lib.types.str; };
          name = lib.mkOption { type = lib.types.str; };
          subtitle = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
          group = lib.mkOption { type = lib.types.str; };
          port = lib.mkOption {
            type = lib.types.nullOr lib.types.port;
            default = null;
          };
          url = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
          proxy = lib.mkOption {
            type = lib.types.bool;
            default = true;
          };
          websockets = lib.mkOption {
            type = lib.types.bool;
            default = true;
          };
          showInHomer = lib.mkOption {
            type = lib.types.bool;
            default = true;
          };
        };
      });
      default = [ ];
      description = "Single source of truth for homelab services. List order is preserved in Homer.";
    };
  };

  config.homelab = {
    domain = "ew.lan";
    scheme = "http";

    groups = {
      Services = {
        icon = "fas fa-cloud";
        order = 10;
      };
      Arrs = {
        icon = "fas fa-skull-crossbones";
        order = 20;
      };
      Network = {
        icon = "fas fa-network-wired";
        order = 30;
      };
    };

    services = [
      {
        subdomain = "jellyfin";
        name = "Jellyfin";
        subtitle = "Media Server";
        group = "Services";
        port = 8096;
      }
      {
        subdomain = "navidrome";
        name = "Navidrome";
        subtitle = "Music Server";
        group = "Services";
        port = 4533;
      }
      {
        subdomain = "calibre";
        name = "Calibre";
        subtitle = "Book Server";
        group = "Services";
        port = 8083;
      }
      {
        subdomain = "pi-roam";
        name = "Pi Roam";
        subtitle = "Agent Platform";
        group = "Services";
        port = 8799;
        url = "http://pi-roam.${config.homelab.domain}/_pi-roam/sign-in/local/";
        proxy = false;
      }
      {
        subdomain = "qbittorrent";
        name = "qBittorrent";
        subtitle = "Torrents";
        group = "Services";
        port = 8080;
      }
      {
        subdomain = "sonarr";
        name = "Sonarr";
        subtitle = "TV";
        group = "Arrs";
        port = 8989;
      }
      {
        subdomain = "radarr";
        name = "Radarr";
        subtitle = "Movies";
        group = "Arrs";
        port = 7878;
      }
      {
        subdomain = "prowlarr";
        name = "Prowlarr";
        subtitle = "Indexer";
        group = "Arrs";
        port = 9696;
      }
      {
        subdomain = "bazarr";
        name = "Bazarr";
        subtitle = "Subtitles";
        group = "Arrs";
        port = 6767;
      }
      {
        subdomain = "router";
        name = "Router";
        subtitle = "Router Admin";
        group = "Network";
        url = "http://192.168.1.1";
        proxy = false;
      }
      {
        subdomain = "technitium";
        name = "Technitium";
        subtitle = "DNS";
        group = "Network";
        port = 5380;
      }
    ];
  };
}
