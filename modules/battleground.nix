{ inputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.profiles.battleground;
  packages = inputs.battleground.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  options.profiles.battleground = {
    # bgr drives herdr-core, so it goes wherever Herdr does. Every machine gets
    # it from this one pin, so bgr and the app never disagree on a wire format.
    enable = lib.mkEnableOption "bgr, Battleground's command line" // {
      default = config.profiles.herdr.enable;
    };

    # The app links bgr beside itself, so install one or the other: both would
    # collide on bin/bgr. dichevnet turns this on for its Macs.
    app.enable = lib.mkEnableOption "the Battleground app (macOS), which includes bgr";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.app.enable || packages ? battleground;
        message = "The Battleground app is only built for macOS, not ${pkgs.stdenv.hostPlatform.system}.";
      }
    ];

    home.packages = [ (if cfg.app.enable then packages.battleground else packages.bgr) ];
  };
}
