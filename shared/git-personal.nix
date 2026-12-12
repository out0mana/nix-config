{ pkgs, ... }:
{
  programs.git = {
    enable = true;
    config = {
      push = {
        autoSetupRemote = true;
      };
      pull = {
        rebase = false;
      };
      user = {
        name = "out0mana";
        email = "out0mana@fakemail";
      };
      core.sshCommand = "ssh -i /run/secrets/github_ssh_key -o IdentitiesOnly=yes";
      url."git@github.com:".insteadOf = "https://github.com/";
    };
  };
}
