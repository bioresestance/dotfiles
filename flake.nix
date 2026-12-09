{
  description = "NixOS configurations";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Keep Numtide's nixpkgs pin so its prebuilt packages match.
    llm-agents.url = "github:numtide/llm-agents.nix";
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      llm-agents,
    }@inputs:

    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      pkgs = nixpkgs.legacyPackages.${system};
      formatApp = mode: description: {
        type = "app";
        meta = { inherit description; };
        program = toString (
          pkgs.writeShellScript "format-nix" ''
            export DOTFILES_NIXFMT=${pkgs.nixfmt}/bin/nixfmt
            exec ${pkgs.bash}/bin/bash ./scripts/format.sh ${mode}
          ''
        );
      };
    in
    {
      # Formatter for 'nix fmt'
      formatter.${system} = pkgs.nixfmt;

      # Development environment loaded by direnv via .envrc
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.nixfmt
          pkgs.nixd
        ];
        # Scope the repo's hooks to this repo instead of global git config.
        shellHook = ''
          git config core.hooksPath .githooks
        '';
      };

      # Both apps use the same file selection and formatter script.
      apps.${system} = {
        format = formatApp "" "Format all Nix files in the repository";
        check-format = formatApp "--check" "Check formatting of all Nix files";
      };

      # Run by `nix flake check` (locally and in CI) alongside evaluating
      # nixosConfigurations, which includes the Home Manager config.
      checks.${system} = {
        deadnix = pkgs.runCommand "deadnix" { nativeBuildInputs = [ pkgs.deadnix ]; } ''
          deadnix --fail --no-lambda-pattern-names ${self}
          touch $out
        '';
        shellcheck = pkgs.runCommand "shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
          cd ${self}
          find . -name '*.sh' -print0 | xargs -0 shellcheck -s bash .githooks/pre-commit
          touch $out
        '';
      };

      nixosConfigurations = {
        Bromma-Laptop = lib.nixosSystem {
          inherit system;
          modules = [ ./Systems/Bromma-Laptop/configuration.nix ];
          specialArgs = {
            inherit inputs;
          };
        };
      };
    };
}
