# Public read-only caches shared by nemo and its disposable CI guests.
# NixOS also supplies cache.nixos.org and its key.
{
  nix.settings = {
    substituters = [
      "https://nix-community.cachix.org"
      "https://cache.numtide.com"
      "https://my-prompt.cachix.org"
    ];
    trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "my-prompt.cachix.org-1:aIzUDavhE5lzcsn6awg73yVAUnjMrAeqPATi3XrIZ0Q="
    ];
  };
}
