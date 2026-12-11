{ pkgs, user, ... }:

{
  home.packages = [
    (pkgs.writeShellScriptBin "nrs" ''
          exec nixos-rebuild switch --flake /home/${user.name}/nix-config#
    '')
  ];
}
