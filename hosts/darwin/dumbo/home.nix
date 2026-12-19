{
  config,
  pkgs,
  inputs,
  ...
}:
{
  # Standalone Home Manager for dumbo (homeConfigurations."chris@dumbo"):
  # applied as the user with `nh home switch`, no sudo. The nix-darwin system in
  # ./default.nix does not load the Home Manager module, so the two are switched
  # separately (`nh darwin switch` for the system).
  imports = [
    ../../../modules/home/base.nix
    ../../../modules/home/dev.nix
    ../../../packages/llms
    inputs.rex.homeManagerModules.default
  ];

  home.username = "chris";
  home.homeDirectory = "/Users/chris";
  home.stateVersion = "26.11";

  targets.darwin.copyApps = {
    enable = true;
    directory = "Applications/HomeManager";
  };
  targets.darwin.linkApps.enable = false;

  # This host's user key is a recipient of github-token only
  # (secrets/agenix-rules.nix)
  age.secrets.github-token.enable = true;

  # Off until this host's user key is a recipient in secrets/agenix-rules.nix
  # and the secrets are re-encrypted (`agenix -r` from a host that can decrypt
  # them). Enabled without that, the agenix service fails on every switch.
  # age.secrets.attic-token.enable = true;
  # age.secrets.atuin-key.enable = true;

  # Commits made on this host are unsigned: it doesn't hold the GPG secret key
  custom.git.signing.enable = false;

  home.sessionVariables = {
    BROWSER = "open";
    COLIMA_HOME = "${config.xdg.configHome}/colima";
  };

  programs.fish = {
    interactiveShellInit = ''
      # Toggle solarized light/dark via ghostty config override
      function toggle-solarized --description "Toggle Ghostty between Solarized Dark/Light"
        set -l override_file ~/.config/ghostty/theme-override.ghostty
        if test -f $override_file
          rm $override_file
          echo "Solarized Dark activated, press  cmd + shift + ,  to activate."
        else
          echo 'theme = "iTerm2 Solarized Light"' > $override_file
          echo "Solarized Light activated, press  cmd + shift + ,  to activate."
        end
      end
    '';

    shellAbbrs = {
      dnscache = "dscacheutil -flushcache";
      "o." = "open .";
    };
  };

  # The rex CLI and its terminfo entry. No services.rex: the module's server
  # service is Linux-only (systemd); on macOS the Rex app runs the server.
  programs.rex.enable = true;

  # The rex module ships no shell integration, so generate fish completions at
  # build time. The script calls back into rex for candidates, so it doesn't
  # go stale when Rex updates.
  xdg.configFile."fish/completions/rex.fish".source = pkgs.runCommand "rex-fish-completion" { } ''
    ${config.programs.rex.package}/bin/rex completion fish > $out
  '';

  # Home Manager owns ~/.ssh/config, so the rex module can put its ssh guard
  # (an Include) at the top of it
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };

  programs.atuin = {
    settings = {
      sync_address = "https://shellsync.cmb.software";
    };
  };

  home.packages = with pkgs; [
    # Cloud & Infrastructure
    container

    # Other
    aria2
    jellyfin-ffmpeg
    tart
    xcodes
    zstd

    # macOS
    pinentry_mac
    terminal-notifier
  ];
}
