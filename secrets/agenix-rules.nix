# agenix setup
#
# Each secret is encrypted to every key in its `publicKeys`. Who can decrypt
# it at activation depends on which module consumes it:
#   - Home Manager `age.secrets` (every host): the user's ~/.ssh/id_ed25519
#   - NixOS `age.secrets` (sweetums): the host's /etc/ssh/ssh_host_ed25519_key
#   - system-manager units (thumper): the host's /etc/ssh/ssh_host_ed25519_key,
#     read by root oneshots: k3s-config in modules/system-manager/k3s.nix and
#     github-runner-token in modules/system-manager/github-runner.nix

let
  # After adding or removing a key here, run `agenix -r` from secrets/.
  chris-beckbook-pro = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINGIwjJ4f/Ipv019+XD1WPkbDt/ArshotElsNN6OuR70";
  chris-mac-h99xrph3j9 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBzCOy0HrMg1yJzQRUwii9C617wbpHJM2GcmejvL0Oos";
  chris-bambi = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC1Z5TAqmq1BeJwutTbFqEcYhIY087GnY1U06fESzGobkjnbYfsaSkg4WixK/O4WUCBSVcHmg05Hida9vbx475yt+fHr5Azwmhpl8i5rEhb1ZIguoCUdDJQq7AQU5wvyy0hTzn8yZU/ARO9ttVVgFvw9wwh0Mx4AnhQ62BicFqIWlTHaSL7OgPYqL9WFPv9xnejLLE8X+2AYvLTO66lqHpUG+Y3/RGCkjdytdAkPSyagN32MA3jZnOyoi2yuAyAgn5IUZ5yYsrAhxcs+tOOiObdvbh6ghCqaHH+wK00zGIYFA8ypu7n8NBPxxrbb6RYIWfOx6/Rl5+6VcDLPpG0xALA9W09LSEMO9Pj1aNVgGgX/9u5Aaq3KQCRNNPX4mkc7ofC4aULlBG5vN9dIMvTqDGi5+UjZtHFhds/RGFsVg6MX8dQvGH9GRoWVqS8IzKHEIZnRxSZ9qbOkv2+rnRRvveFXdgN81hPfZDVNBz/pRzZBQvOaGoH4uiEhOBGUyRGRwk=";
  christopher-becker-coder = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKSwonGyarOw1ZTyNaawO6twMZydc8ZwP/2w6yTPxRRR";
  chris-figment = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKVId4aY1wGjO10MLn6DiYFkt/FJLwiA2FMS01PoZ4UV";
  chris-thumper = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFXocHcjP58YFg0X/gah0LHFFMYzkkXO2Fu7+On8lvsP";
  chris-sweetums = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDMgQBGWzTQcFzLvECKGtxFFmC/FPl16MTh0XAfpAY49";
  chris-dumbo = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID9BcB2Udmh/iMD2de+8XEyB+NaX4sXz2H+Mow2Bqiwk";

  # Host keys (/etc/ssh/ssh_host_ed25519_key.pub), for system-level secrets
  sweetums = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF6e/+yORAv3DkHmvC4gBc6aUiiqxo7AvP0Uu+ik9CPw";
  thumper = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF3GHRQYdEOH12v5z1vWiGdEj5FMbfAlmwrIOTrjoOEA";

  users = [
    chris-beckbook-pro
    chris-bambi
    chris-mac-h99xrph3j9
    christopher-becker-coder
  ];
in
{
  # attic push token for nix.cmb.software (modules/home/base.nix)
  "attic-token.age".publicKeys = users ++ [ sweetums ];

  # atuin sync encryption key (modules/home/base.nix, personal hosts only)
  "atuin-key.age".publicKeys = [
    chris-beckbook-pro
    chris-bambi
    chris-figment
    chris-thumper
    chris-sweetums
  ];

  # nix.conf fragment `access-tokens = github.com=<PAT>`, !included from the
  # user's nix.conf (modules/home/base.nix) so flake fetches authenticate.
  # Every user key, the work Mac's included: the PAT has no permissions.
  "github-token.age".publicKeys = [
    chris-beckbook-pro
    chris-dumbo
    chris-mac-h99xrph3j9
    chris-bambi
    christopher-becker-coder
    chris-figment
    chris-thumper
    chris-sweetums
  ];

  # k3s config.yaml (node-ip), decrypted with thumper's host key by
  # modules/system-manager/k3s.nix. beckbook-pro keeps an editing key.
  "thumper-k3s-config.age".publicKeys = [
    thumper
    chris-beckbook-pro
  ];

  # Fine-grained PAT the GitHub Actions runners register with, decrypted with
  # thumper's host key by modules/system-manager/github-runner.nix.
  # beckbook-pro keeps an editing key.
  "thumper-github-runner.age".publicKeys = [
    thumper
    chris-beckbook-pro
  ];

  # sweetums' WireGuard client of the home Firewalla (hosts/nixos/sweetums/wireguard.nix)
  "sweetums-firewalla-wg.age".publicKeys = [
    chris-beckbook-pro
    sweetums
  ];
  "sweetums-firewalla-endpoint.age".publicKeys = [
    chris-beckbook-pro
    sweetums
  ];

  # sweetums' Beszel agent EnvironmentFile: KEY, TOKEN, HUB_URL, LISTEN
  # (hosts/nixos/sweetums/default.nix)
  "sweetums-beszel-agent.age".publicKeys = [
    chris-beckbook-pro
    sweetums
  ];
}
