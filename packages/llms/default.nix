{ pkgs, ... }:

{
  imports = [
    ./pi.nix
    ./omp.nix
  ];

  home.packages = with pkgs; [
    amp
    antigravity-cli
    claude-code
    codex
  ];
}
