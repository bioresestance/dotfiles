{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.module.apps.development;
in
{
  options.module.apps.development.enable = mkEnableOption "development toolchains and tools";

  config = mkIf cfg.enable (
    let
      globalPython = pkgs.python313.withPackages (ps: [
        ps.proxmoxer
        ps.pytest
        ps."ansible-core"
      ]);
    in
    {
      nixpkgs.config.permittedInsecurePackages = [
        "segger-jlink-qt4-970"
        "snapmaker-luban-4.15.0"
      ];
      nixpkgs.config.segger-jlink.acceptLicense = true;

      # segger-jlink is unfree, so it is rebuilt locally after most nixpkgs bumps and
      # needs its source tarball. fetchurl currently can't download it (fetchurl's
      # `--continue-at -` + Segger's `--data` license POST fail with curl 8.23,
      # NixOS/nixpkgs#580434), so keep the tarball in the system closure to stop
      # nix.gc from deleting it. If a version bump fails to fetch, download it with
      # `curl -L --data accept_license_agreement=accepted -O <url>` and
      # `nix-store --add-fixed sha256 <file>`. Drop this once #580434 is fixed.
      system.extraDependencies = [ pkgs.segger-jlink.src ];

      programs.nix-ld = {
        enable = true;
        libraries = with pkgs; [
          libglvnd
          mesa

          stdenv.cc.cc
          zlib

          libx11
          libxext
          libxrender
          libsm
          libice

          fontconfig
          freetype
          glib

          expat
          libGL

        ];
      };

      environment.systemPackages = [
        globalPython
        (pkgs.python313Packages.pipx.overridePythonAttrs (_: {
          # Tests fail on nixpkgs unstable due to packaging lib output formatting changes.
          doCheck = false;
          doInstallCheck = false;
        }))
      ]
      ++ (with pkgs; [
        # Build Tools
        gcc14
        clang
        clang-tools
        cppcheck
        libgcc
        gnumake
        cmake
        ninja
        kdePackages.extra-cmake-modules
        stdenv.cc.cc.lib
        just

        # Languages and Runtimes
        go
        jdk21_headless
        nodejs_22

        # Version Control
        git

        # Code Quality and Linting
        nixfmt
        nixd
        ansible-lint

        # Infrastructure as Code

        # Other Development Tools
        direnv
        platformio
        avrdude
        openocd
        segger-jlink
        mongodb-tools
        hugo
        github-copilot-cli
        gh
        jq
        iperf3
        unzip
        traceroute
        minicom
      ]);
    }
  );
}
