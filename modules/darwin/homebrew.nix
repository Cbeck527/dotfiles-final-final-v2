{
  config,
  lib,
  ...
}:

let
  baseCasks = [
    # Terminal emulators
    "ghostty"

    # Browsers
    "firefox"
    "google-chrome"
    "orion"

    # Productivity
    "alfred"
    "contexts"
    "rectangle-pro"
    "textexpander"
    "cleanshot"
    "markdown-preview"

    # Development
    "sublime-text"
    "sublime-merge"
    "yaak"

    # QuickLook plugins
    "qlmarkdown"
    "qlstephen"
    "syntax-highlight"
    "suspicious-package"

    # Utilities
    "bartender"
    "choosy"
    "apparency"
    "keka"
    "mole-app"
    "1password"
    "1password-cli"

  ];
in
{
  options.custom.homebrew.excludeCasks = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Casks to exclude from homebrew installation";
  };

  # nix-homebrew installs Homebrew itself (nix-darwin's `homebrew` module below
  # only runs `brew bundle` against an existing install). Homebrew is only used
  # for casks, so no taps are pinned: casks come from Homebrew's JSON API, and
  # `brew tap` still works for any third-party tap.
  config.nix-homebrew = {
    enable = true;
    enableRosetta = true;
    user = config.machine.username;
    autoMigrate = true;

    # The Homebrew CLI itself is nix-homebrew's default package: the brew
    # release its flake pins, with self-update patched out. It changes only
    # when the nix-homebrew input is updated.

    mutableTaps = true;

    # Never refresh the API cache implicitly, whatever shell `brew` runs from.
    # `brew update` refreshes it by hand, e.g. when a newly added cask isn't found.
    extraEnv.HOMEBREW_NO_AUTO_UPDATE = "1";
  };

  # manage homebrew taps, formulae, casks etc with nix-darwin
  config.homebrew = {
    enable = true;
    enableFishIntegration = true;

    global = {
      autoUpdate = false; # HOMEBREW_NO_AUTO_UPDATE=1
    };

    onActivation = {
      # don't refresh Homebrew's API cache during nix-darwin system activation
      autoUpdate = false;

      # don't upgrade installed casks during activation: most GUI apps update
      # themselves
      upgrade = false;

      # remove casks and formulae not declared in this config
      cleanup = "uninstall";
    };

    casks = lib.filter (c: !(builtins.elem c config.custom.homebrew.excludeCasks)) baseCasks;
  };
}
