{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.module.apps.gaming;
  opensave = pkgs.callPackage ./opensave.nix { };
in
{
  options.module.apps.gaming.enable = mkEnableOption "gaming support (Steam)";

  config = mkIf cfg.enable {
    environment.systemPackages = [ opensave ];

    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
      gamescopeSession.enable = true;
    };
  };
}
