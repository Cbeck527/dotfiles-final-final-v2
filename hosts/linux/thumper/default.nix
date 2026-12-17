{
  pkgs,
  config,
  ...
}:
{
  imports = [
    ../../../modules/shared/machine.nix
    ../../../modules/shared/nix.nix
    ../../../modules/home/base.nix
    ../../../modules/home/dev.nix
    ../../../packages/bash.nix
  ];

  machine.username = "chris";
  machine.home = "/home/chris";

  home = {
    username = config.machine.username;
    homeDirectory = config.machine.home;
    stateVersion = "26.11";

    packages = with pkgs; [
      gitea-cli
    ];

    # k3s's kubectl, first on PATH from system-manager, reads the root-only
    # /etc/rancher/k3s/k3s.yaml whenever KUBECONFIG is unset, never
    # ~/.kube/config. The copy there is made by hand (see AGENTS.md).
    sessionVariables.KUBECONFIG = "${config.home.homeDirectory}/.kube/config";
  };

  programs.atuin.settings.sync_address = "https://shellsync.cmb.software";
  # This host's user key is a recipient (secrets/agenix-rules.nix)
  age.secrets.atuin-key.enable = true;
  age.secrets.github-token.enable = true;

  # only true on darwin by default
  custom.git.githubCredentialHelper.enable = true;

  # Commits made on this host are unsigned
  custom.git.signing.enable = false;

  # Home Manager can't change the /etc/passwd login shell, and a nix-profile
  # fish there breaks logins if the profile is ever missing. Keep bash as the
  # login shell and exec fish for interactive sessions instead.
  custom.bash.fishHandoff.enable = true;

  # sweetums's system GC schedule, as a systemd user timer: it only expires this
  # user's profile generations before collecting the store. It fires at 02:00
  # only with `loginctl enable-linger`; otherwise it catches up at next login.
  nix.gc = {
    automatic = true;
    dates = "Sun 02:00";
    options = "--delete-older-than 30d";
  };
}
