{ ... }:

{
  home.username = "aaron";
  home.homeDirectory = "/home/aaron";
  home.stateVersion = "24.11";

  # Home Manager master still reports 26.11 while nixos-unstable has moved to 27.05.
  home.enableNixpkgsReleaseCheck = false;

  nixpkgs.config.allowUnfree = true;

  nixpkgs.overlays = [
    (final: prev: {
      remarkable = prev.callPackage ../packages/remarkable.nix { };
      spec-kit = prev.callPackage ../packages/spec-kit.nix { };
      claude-code = prev.callPackage ../packages/claude-code.nix { };
    })
  ];

  home.sessionVariables = { };

  programs.home-manager.enable = true;
}
