{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.profiles.audacity;
  hasGui = config.profiles.hasGui;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
in
{
  options.profiles.audacity.enable = lib.mkEnableOption "Audacity 4 audio editor";

  # Upstream's notarized macOS release; nixpkgs builds Audacity from source
  # and lags the latest 4.x release.
  config = lib.mkIf (cfg.enable && hasGui && isDarwin) {
    home.packages = [
      (pkgs.callPackage ../pkgs/audacity { })
    ];
  };
}
