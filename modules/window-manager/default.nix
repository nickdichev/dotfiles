{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.profiles.windowManager;
  hasGui = config.profiles.hasGui;
  isDarwin = pkgs.stdenv.isDarwin;

  # Each tiling WM wants macOS Spaces configured differently, so the settings
  # follow whichever manager is selected instead of living in its module.
  spacesDefaults = {
    aerospace = {
      # AeroSpace emulates its own workspaces and is more stable with one
      # Space spanning all displays; takes effect after logout.
      "com.apple.spaces".spans-displays = true;
      # Keeps Mission Control usable with AeroSpace's hidden windows.
      "com.apple.dock".expose-group-apps = true;
    };
  };
in
{
  imports = [
    ./aerospace.nix
  ];

  options.profiles.windowManager = {
    manager = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "aerospace"
        ]
      );
      default = null;
      description = "Which macOS tiling window manager to run, if any.";
    };
  };

  config = lib.mkIf (cfg.manager != null && hasGui && isDarwin) {
    targets.darwin.defaults = spacesDefaults.${cfg.manager};
  };
}
