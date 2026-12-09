{
  home.username = "aaron";
  home.homeDirectory = "/home/aaron";
  home.stateVersion = "24.11";

  # Home Manager master still reports 26.11 while nixos-unstable has moved to 27.05.
  home.enableNixpkgsReleaseCheck = false;

  # nixpkgs settings (allowUnfree, overlays) come from the NixOS system
  # because home-manager.useGlobalPkgs is enabled.
}
