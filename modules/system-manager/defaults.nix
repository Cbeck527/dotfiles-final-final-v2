{ lib, ... }:
{
  # Lix and the Nix settings every host shares. With nix.enable = false only
  # nix.package matters here: it is the Nix that units put on their PATH, which
  # is what the GitHub runner's jobs run.
  imports = [ ../shared/nix.nix ];

  # Every host allows unfree packages (see nixpkgsConfig in flake.nix)
  nixpkgs.config.allowUnfree = true;

  # Keep system-manager away from /etc/nix: the Lix installer wrote nix.conf,
  # and trusted-users lives in nix.custom.conf next to it.
  nix.enable = false;

  # Debian owns /etc/passwd, /etc/group and /etc/shadow. system-manager runs
  # userborn by default, which rewrites them on every switch and boot: it
  # applies NixOS's values to root and nobody (root's shell becomes
  # /run/system-manager/sw/bin/bash), adds a wheel group, and re-sorts the
  # files. With it off, `users.users`/`users.groups` declarations do nothing;
  # create any static user a service needs by hand.
  services.userborn.enable = false;

  # system-manager still declares root and nobody, and installs their NixOS
  # shells (bash, sh, nologin) into /run/system-manager/sw/bin, which its
  # profile.d script puts first on every login shell's PATH: `sh` would be
  # bash instead of Debian's dash. Plain paths aren't installed.
  users.users.root.shell = lib.mkForce "/bin/bash";
  users.users.nobody.shell = lib.mkForce "/usr/sbin/nologin";
}
