{ config, lib, ... }:
let
  cfg = config.homelab;
  proxiedServices = lib.filter (s: s.proxy && s.port != null) cfg.services;
in
{
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;

    virtualHosts = lib.listToAttrs (map (s:
      lib.nameValuePair "${s.subdomain}.${cfg.domain}" {
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString s.port}";
          proxyWebsockets = s.websockets;
          extraConfig = ''
            proxy_ssl_server_name on;
            proxy_pass_header Authorization;
          '';
        };
      }
    ) proxiedServices);
  };
}
