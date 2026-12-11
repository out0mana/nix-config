{ user, ... }:
{
  services.navidrome = {
    enable = true;
    # user = user.name;
    openFirewall = true;
    settings = {
      Address = "0.0.0.0";
      MusicFolder = "/run/media/${user.name}/External/music";
      Datafolder = "/home/${user.name}/services/navidrome";
    };
  };
}
