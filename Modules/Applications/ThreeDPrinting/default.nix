{
  config,
  lib,
  pkgs,
  ...
}:
with lib;
let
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
  options = {
    module.apps.threeDPrinting = {
      enable = mkOption {
        description = "Enable 3D printing services and applications.";
        default = false;
        type = types.bool;
      };

    };
  };

  config = mkIf config.module.apps.threeDPrinting.enable {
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
