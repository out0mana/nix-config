{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  pi = lib.getExe inputs.pi.packages.${pkgs.stdenv.hostPlatform.system}.default;

  piSandboxed =
      pkgs.writeShellApplication {
        name = "pi";
        runtimeInputs = [ pkgs.bubblewrap ];
        text = ''
          mkdir -p "$HOME/.pi"

          sandbox=(
            --die-with-parent
            --unshare-all
            --share-net
            --ro-bind / /
            --dev /dev
            --proc /proc
            --tmpfs /tmp
            --tmpfs "$HOME"
            --bind "$PWD" "$PWD"
            --bind "$HOME/.pi" "$HOME/.pi"
            --chdir "$PWD"
            --setenv HOME "$HOME"
            --setenv PWD "$PWD"
            --setenv PATH "$PATH"
          )

          exec bwrap "''${sandbox[@]}" "${pi}" "$@"
        '';
      };

  packages = [ piSandboxed ] ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.bubblewrap;
in
{
  home.packages = packages;
}
