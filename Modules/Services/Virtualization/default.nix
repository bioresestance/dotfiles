{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.module.services.virtualization;
in
{
  options.module.services.virtualization.enable = mkEnableOption "virtualization support (Docker)";

  config = mkIf cfg.enable {
    virtualisation.docker.enable = true;
  };
}
