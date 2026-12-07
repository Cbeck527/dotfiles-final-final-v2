{ ... }:
{
  imports = [
    ../../../modules/shared/machine.nix
    ../../../modules/darwin/defaults.nix
    ../../../modules/darwin/homebrew.nix
    ../../../modules/darwin/services.nix
    ../../../modules/darwin/user.nix
  ];

  machine.username = "chris";
  machine.home = "/Users/chris";

  system.primaryUser = "chris";

  # nh picks darwinConfigurations/homeConfigurations by this name
  networking.hostName = "dumbo";
  networking.localHostName = "dumbo";
  networking.computerName = "dumbo";

  # Home Manager runs standalone on this host (./home.nix, `nh home switch`),
  # so dotfile changes don't need sudo.

  homebrew.casks = [
    "iina"
    "xcodes-app"
  ];
}
