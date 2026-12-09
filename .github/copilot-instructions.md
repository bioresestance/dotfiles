# Repository guidance

This is a Nix flake for one NixOS host (`Bromma-Laptop`). Home Manager for
`aaron` runs as a NixOS module, so the system build includes it. Read [README.md](../README.md) for
setup and [MODULES.md](../MODULES.md) for module options.

## Where changes belong

- `flake.nix`: inputs, formatter apps, and system/home outputs.
- `Systems/Bromma-Laptop/configuration.nix`: imports and enabled features.
- `Systems/Bromma-Laptop/networking.nix`: host mounts, dock profile, and network device rules.
- `Systems/Bromma-Laptop/stability.nix`: host boot, kernel, and systemd tuning.
- `Modules/`: reusable NixOS modules. `Modules/default.nix` imports all of them; every feature defaults to off and the host enables it with `module.*.enable`. Add new modules to that import list.
- `Modules/Users/aaron`: the user account and its `home-manager.users.aaron` wiring.
- `Users/aaron/home.nix`: imports Home Manager modules. Edit the relevant file in `Users/aaron/modules/` for user settings. Do not set `nixpkgs.*` there (`useGlobalPkgs` is on).
- `Users/aaron/modules/desktop/` and `editors/`: source files for larger themes, scripts, and VS Code settings.

Use PascalCase module directory names and lower camel case for new option
names. `Modules/Applications/ThreeDPrinting` declares
`module.apps.threeDPrinting`. Preserve existing option names unless all
callers are intentionally migrated.

Keep host-specific device and stability settings in the host directory.
Move them into reusable modules when another host actually shares them.
Keep application script bodies and large settings maps in separate source
files where they are easier to edit.

## Checks

Run `nix run .#check-format` and `nix flake check` before applying changes.
`nix flake check` evaluates the system and Home Manager config and runs
deadnix and shellcheck.
`nix run .#format` formats the Nix files selected by `scripts/format.sh`.
CI and the pre-commit hook use the same check-only path. The hook does not
re-stage changes.

To build without applying, use `nixos-rebuild build --flake .#Bromma-Laptop`.
To try a change without making it the boot default, use
`sudo nixos-rebuild test --flake .#Bromma-Laptop`. Both cover Home Manager
changes too.
