{ ... }:
{
  imports = [
    ../../../modules/shared/machine.nix
    ../../../modules/darwin/defaults.nix
    ../../../modules/darwin/homebrew.nix
    ../../../modules/darwin/services.nix
    ../../../modules/darwin/user.nix
    # NOTE: temporarily commented out in favor of manual build fom
    # https://github.com/jimeh/build-emacs-for-macos/
    # Re-enabling it needs its package moved into ./home.nix: it sets
    # home-manager.users.*, which doesn't exist on this host any more.
    # ../../../modules/darwin/emacs-macport.nix
  ];

  machine.username = "chris";
  machine.home = "/Users/chris";

  system.primaryUser = "chris";

  # Home Manager runs standalone on this host (./home.nix, `just switch-home`),
  # so dotfile changes don't need sudo.

  homebrew.casks = [
    "openscad@snapshot"
    "discord"
    "iina"
    "inkscape"
    "jdownloader"
    "kicad"
    "reader"
    "telegram"
    "transmission"
    "xcodes-app"
    "xld"
    "slack"
    "wireshark-app"
  ];
}
