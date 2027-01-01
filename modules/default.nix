{ inputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  isDarwin = pkgs.stdenv.isDarwin;
in
{
  imports = [
    (import ./ai.nix { inherit inputs; })
    ./agent-desk.nix
    (import ./applications.nix { inherit inputs; })
    ./audacity.nix
    ./base.nix
    ./sesame.nix
    ./wrk.nix
    (import ./dev.nix { inherit inputs; })
    ./fonts.nix
    ./git.nix
    (import ./battleground.nix { inherit inputs; })
    (import ./herdr.nix { inherit inputs; })
    ./media-processing.nix
    (import ./maintenance.nix { inherit inputs; })
    (import ./neovim.nix { inherit inputs; })
    ./onlyeq.nix
    ./orchestrator.nix
    ./ultimate-vocal-remover.nix
    ./scripts.nix
    ./secrets.nix
    (import ./shell.nix { inherit inputs; })
    ./ssh.nix
    ./hammerspoon.nix
    (import ./terminal.nix { inherit inputs; })
    (import ./utils.nix { inherit inputs; })
    ./window-manager
  ];

  options.profiles = {
    hasGui = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to install GUI applications. Set by the consuming clan's bridge module.";
    };

    username = lib.mkOption {
      type = lib.types.str;
      default = "nick";
      description = "The username for home.username and home directory path.";
    };
  };

  config = {
    home.username = config.profiles.username;
    home.homeDirectory = lib.mkForce (
      if isDarwin then "/Users/${config.profiles.username}" else "/home/${config.profiles.username}"
    );
  };
}
