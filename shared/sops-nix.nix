{ pkgs, inputs, ...}:
{
  imports = [ inputs.sops-nix.nixosModules.sops ];
  environment.systemPackages = [ pkgs.sops pkgs.age ];
  
  sops.age.keyFile = "/home/p001/.config/sops/age/keys.txt";
  sops.defaultSopsFile = ../secrets/github.yaml;
  sops.defaultSopsFormat = "yaml";
  
  sops.secrets."github_ssh_key" = {
    owner = "p001";
    group = "users";
    mode = "0400";
  };

  sops.secrets."github_ssh_pub" = {
    owner = "p001";
    mode = "0444";
  };
}
