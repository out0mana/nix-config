{ ... }:
{
  services.technitium-dns-server = {
    enable = true;
    openFirewall = true;
  };

  # fileSystems."/var/lib/private/technitium-dns-server" = {
  #   device = "/home/p001/services/technitium/private";
  #   fsType = "none";
  #   options = [ "bind" ];
  # };
  #
  # fileSystems."/var/lib/technitium-dns-server" = {
  #   device = "/home/p001/services/technitium";
  #   fsType = "none";
  #   options = [ "bind" ];
  # };
  #

}
