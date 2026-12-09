{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.module.apps.threeDPrinting;
  orcaSlicerWithSystemCa = pkgs.symlinkJoin {
    name = "orca-slicer-with-system-ca";
    paths = [ pkgs.orca-slicer ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/orca-slicer" \
        --set SSL_CERT_FILE /etc/ssl/certs/ca-bundle.crt \
        --set SSL_CERT_DIR /etc/ssl/certs
    '';
  };
in
{
  options.module.apps.threeDPrinting.enable = mkEnableOption "3D printing applications";

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      snapmaker-luban
      orcaSlicerWithSystemCa
      # bambu-studio
    ];

    nixpkgs.config.permittedInsecurePackages = [
      "snapmaker-luban-4.15.0"
    ];
  };
}
