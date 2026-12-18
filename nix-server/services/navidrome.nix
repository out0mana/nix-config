{ user, ... }:
{
  services.navidrome = {
    enable = true;
    # user = user.name;
    openFirewall = true;
    settings = {
      Address = "0.0.0.0";
      MusicFolder = "/mnt/external1/music";
      Datafolder = "/home/${user.name}/services/navidrome";
    };
  };
}
