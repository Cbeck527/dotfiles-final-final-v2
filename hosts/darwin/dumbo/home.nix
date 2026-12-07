{ pkgs, ... }:
{
  # Standalone Home Manager for dumbo (homeConfigurations."chris@dumbo"):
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
  home.stateVersion = "26.11";

  # Off until this host's user key is a recipient in secrets/agenix-rules.nix
  # and the secrets are re-encrypted (`agenix -r` from a host that can decrypt
  # them). Enabled without that, the agenix service fails on every switch.
  # age.secrets.attic-token.enable = true;
  # age.secrets.atuin-key.enable = true;

  programs.atuin = {
    settings = {
      sync_address = "https://shellsync.cmb.software";
    };
  };

  home.packages = with pkgs; [
    ffmpeg
    google-cloud-sdk
  ];
}
