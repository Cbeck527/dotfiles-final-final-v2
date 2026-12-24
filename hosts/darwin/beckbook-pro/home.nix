{ config, pkgs, ... }:
{
  # Standalone Home Manager for beckbook-pro (homeConfigurations."chris@beckbook-pro"):
  # applied as the user with `nh home switch`, no sudo. The nix-darwin system in
  # ./default.nix does not load the Home Manager module, so the two are switched
  # separately (`nh darwin switch` for the system).
  imports = [
    ../../../modules/home/base.nix
    ../../../modules/home/darwin.nix
    ../../../modules/home/dev.nix
    ../../../packages/llms
  ];

  home.username = "chris";
  home.homeDirectory = "/Users/chris";
  home.stateVersion = "25.05";

  # This host's user key is a recipient (secrets/agenix-rules.nix)
  age.secrets.attic-token.enable = true;
  age.secrets.atuin-key.enable = true;
  age.secrets.github-token.enable = true;

  # The checkout here is still at the old location
  programs.nh.flake = "${config.home.homeDirectory}/.config/nix-config";

  programs.atuin = {
    settings = {
      sync_address = "https://shellsync.cmb.software";
    };
  };

  # Backplane.app expects this layout. Keep the parent writable for the guard's locks.
  home.file = {
    ".local/share/backplane/CURRENT".source = "${pkgs.backplane}/share/backplane/CURRENT";
    ".local/share/backplane/backplane".source = "${pkgs.backplane}/share/backplane/backplane";
    ".local/share/backplane/builds".source = "${pkgs.backplane}/share/backplane/builds";
  };

  home.packages = with pkgs; [
    backplane
    cowsay
    fortune
    jellyfin-ffmpeg
  ];
}
