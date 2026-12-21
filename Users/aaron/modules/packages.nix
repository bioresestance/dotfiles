{ pkgs, inputs, ... }:

let
  remarkable = pkgs.callPackage ../packages/remarkable.nix { };
  spec-kit = pkgs.callPackage ../packages/spec-kit.nix { };
  cursorAgent = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.cursor-agent;
in
{
  home.file.".local/bin/agent".source = "${cursorAgent}/bin/cursor-agent";

  home.packages = with pkgs; [
    # Shell and Terminal
    eza
    cmatrix
    cowsay
    oh-my-zsh
    fastfetch
    kitty-themes
    cascadia-code
    zsh-autosuggestions
    oh-my-posh
    usbutils
    wakeonlan
    transmission_4
    pandoc
    tea
    codex
    cursorAgent

    # Desktop Applications
    google-chrome
    (vivaldi.overrideAttrs (old: {
      # Vivaldi can unload Plasma's GTK color module while its file watcher is still active.
      postFixup = (old.postFixup or "") + ''
        wrapProgram "$out/bin/vivaldi" --unset GTK_PATH
      '';
    }))
    discord
    thunderbird
    zoom-us
    moonlight-qt
    obsidian
    remarkable
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.hermes-desktop
    telegram-desktop

    # Media and Creative
    vlc
    plexamp
    gimp
    kicad
    cheese
    feishin

    # Office and Productivity
    libreoffice
    stirling-pdf

    # File Management and Transfer
    filezilla
    taler-sync

    # Development
    (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.orca.overrideAttrs (old: {
      # Orca checks this browser's upstream hash before copying it to an SSH host.
      postFixup =
        let
          browserSearch = ''$(find "$out/lib/Orca/resources" -mindepth 1 -maxdepth 1 ! -name orcad-template)'';
          preservedBrowserSearch = ''$(find "$out/lib/Orca/resources" -mindepth 1 -maxdepth 1 ! -name orcad-template ! -name agent-browser-linux-x64)'';
        in
        assert pkgs.lib.hasInfix browserSearch old.postFixup;
        pkgs.lib.replaceStrings [ browserSearch ] [ preservedBrowserSearch ] old.postFixup
        + ''
          substituteInPlace "$out/share/applications/orca-ide.desktop" \
            --replace-fail "Icon=orca-ide" "Icon=$out/share/icons/hicolor/256x256/apps/orca-ide.png" \
            --replace-fail "StartupWMClass=orca" "StartupWMClass=orca-ide"
        '';
    }))
    hugo
    spec-kit
    openspec
    godot

    # KDE Applications
    kdePackages.okular
    kdePackages.kate
  ];
}
