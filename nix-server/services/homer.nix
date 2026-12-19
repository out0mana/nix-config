{ config, lib, ... }:
let
  cfg = config.homelab;
  visibleServices = lib.filter (s: s.showInHomer) cfg.services;

  mkItem = s: {
    name = s.name;
    subtitle = s.subtitle;
    url = if s.url != null then s.url else "${cfg.scheme}://${s.subdomain}.${cfg.domain}";
    target = "_blank";
  };

  mkGroup = name: {
    inherit name;
    icon = cfg.groups.${name}.icon;
    items = map mkItem (lib.filter (s: s.group == name) visibleServices);
  };

  groupNames = lib.sort
    (a: b: cfg.groups.${a}.order < cfg.groups.${b}.order)
    (builtins.attrNames cfg.groups);

  groups = lib.filter (g: g.items != [ ]) (map mkGroup groupNames);
in
{
  services.homer = {
    enable = true;
    virtualHost = {
      nginx.enable = true;
      domain = cfg.domain;
    };
    settings = {
      header = false;
      footer = false;
      services = groups;
    };
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
