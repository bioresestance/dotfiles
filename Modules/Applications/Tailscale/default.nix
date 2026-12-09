{
  config,
  lib,
  pkgs,
  ...
}:
with lib;
let
  cfg = config.module.apps.tailscale;
in
{
  options = {
    module.apps.tailscale.enable = mkOption {
      description = "Enable Tailscale Module.";
      default = true;
      type = types.bool;
    };

  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      tailscale
    ];

    services.tailscale = {
      enable = true;
      # Loosens reverse-path filtering so advertised subnet routes work.
      useRoutingFeatures = "client";
      # extraUpFlags only apply with authKeyFile; `tailscale set` runs on every start.
      extraSetFlags = [ "--accept-routes" ];
    };
  };
}
