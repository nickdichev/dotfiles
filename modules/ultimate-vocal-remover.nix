{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.profiles.ultimate-vocal-remover;
  hasGui = config.profiles.hasGui;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
in
{
  options.profiles.ultimate-vocal-remover.enable = lib.mkEnableOption "Ultimate Vocal Remover, AI vocal/instrument stem separation";

  # Only the macOS release is packaged; models download to
  # ~/Library/Application Support/UVR/models on first use.
  config = lib.mkIf (cfg.enable && hasGui && isDarwin) {
    home.packages = [
      (pkgs.callPackage ../pkgs/ultimate-vocal-remover { })
    ];
  };
}
