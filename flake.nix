{
  description = "Nick's home-manager modules";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    llm-agents.url = "github:numtide/llm-agents.nix";
    codex-profiles = {
      url = "github:Ducksss/codex-profiles/v1.4.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    herdr = {
      # Keep consumers such as the clan on the same stable client/server protocol.
      url = "github:herdrdev/herdr/v0.9.5";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Markdown reader with Pele mermaid and inline comments, used by the cto-rollup skill.
    marginalia = {
      url = "github:nickdichev/marginalia";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Canvas of herdr-core terminals; bgr everywhere, or the app where asked (modules/battleground.nix).
    # Not following nixpkgs: its crane and rust-overlay pins go with its own.
    battleground.url = "github:nickdichev/battleground";

    terminal-browser-src = {
      url = "github:zenbu-labs/terminal-browser/v0.16.4";
      flake = false;
    };

    janestreet-agent-skills = {
      url = "github:janestreet/agent_skills";
      flake = false;
    };

    # Desktop app and backend, repackaged as Hermes.app in pkgs/hermes-desktop.
    hermes-agent.url = "github:NousResearch/hermes-agent/v0.22.0";

    portal-nix-overlay.url = "github:Portal-Wholesale/nix-overlay";
  };

  outputs =
    { self, ... }@inputs:
    let
      supportedSystems = [
        "x86_64-linux"
        "x86_64-darwin"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      forEachSupportedSystem =
        f:
        inputs.nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import inputs.nixpkgs {
              inherit system;
              config.allowUnfree = true;
            };
          }
        );
    in
    {
      darwinModules.codex = import ./modules/codex-system.nix;

      homeModules = {
        # Default: imports all modules, defines shared options. Modules are imported but nothing enabled by default.
        default = import ./modules { inherit inputs; };

        # Bundles: import all modules + set enable flags
        workstation = {
          imports = [
            (import ./modules { inherit inputs; })
            ./bundles/workstation.nix
          ];
        };
        server = {
          imports = [
            (import ./modules { inherit inputs; })
            ./bundles/server.nix
          ];
        };

        # Individual modules (for advanced users who want granular control)
        agent-desk = import ./modules/agent-desk.nix;
        ai = import ./modules/ai.nix { inherit inputs; };
        applications = import ./modules/applications.nix { inherit inputs; };
        audacity = import ./modules/audacity.nix;
        battleground = import ./modules/battleground.nix { inherit inputs; };
        base = import ./modules/base.nix;
        dev = import ./modules/dev.nix { inherit inputs; };
        fonts = import ./modules/fonts.nix;
        git = import ./modules/git.nix;
        hammerspoon = import ./modules/hammerspoon.nix;
        herdr = import ./modules/herdr.nix { inherit inputs; };
        media-processing = import ./modules/media-processing.nix;
        maintenance = import ./modules/maintenance.nix { inherit inputs; };
        neovim = import ./modules/neovim.nix { inherit inputs; };
        onlyeq = import ./modules/onlyeq.nix;
        orchestrator = import ./modules/orchestrator.nix;
        scripts = import ./modules/scripts.nix;
        secrets = import ./modules/secrets.nix;
        shell = import ./modules/shell.nix { inherit inputs; };
        ssh = import ./modules/ssh.nix;
        ultimate-vocal-remover = import ./modules/ultimate-vocal-remover.nix;
        terminal = import ./modules/terminal.nix { inherit inputs; };
        utils = import ./modules/utils.nix { inherit inputs; };
        window-manager = ./modules/window-manager;
        sesame = import ./modules/sesame.nix;
        wrk = import ./modules/wrk.nix;
      };

      nixosModules.codex = import ./modules/codex-system.nix;

      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            packages = [
              self.formatter.${system}
            ];
          };
        }
      );

      # Standalone packages from pkgs/, limited to each package's meta.platforms.
      # hermes-desktop is omitted because it needs the hermes-agent input's builds.
      packages = forEachSupportedSystem (
        { pkgs, ... }:
        let
          inherit (inputs.nixpkgs) lib;
          names = lib.attrNames (
            lib.filterAttrs (name: type: type == "directory" && name != "hermes-desktop") (
              builtins.readDir ./pkgs
            )
          );
          all = lib.genAttrs names (name: pkgs.callPackage ./pkgs/${name} { });
        in
        lib.filterAttrs (_: pkg: lib.meta.availableOn pkgs.stdenv.hostPlatform pkg) all
      );

      checks = forEachSupportedSystem (
        { pkgs, ... }:
        import ./tests/orchestrator.nix {
          inherit pkgs;
          herdr-orch = self.packages.${pkgs.system}.herdr-orch;
        }
        // import ./tests/agent-desk.nix { inherit pkgs; }
        // import ./tests/battleground.nix { inherit pkgs; }
      );

      formatter = forEachSupportedSystem ({ pkgs, ... }: pkgs.nixfmt);
    };
}
