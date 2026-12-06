{ pkgs, lib, ... }:

{
  home.packages = with pkgs; [
    amp
    antigravity-cli
    claude-code
    codex
    pi
  ];

  programs.git.settings."credential \"https://ampcode.com/\"".helper = [
    ""
    "!${lib.getExe pkgs.amp} git-credential-helper"
  ];
}
