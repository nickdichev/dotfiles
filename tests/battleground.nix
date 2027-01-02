# Checks for profiles.battleground's config.kdl, run by `nix flake check`:
#
# - With no sources and no extraConfig the module writes no config.kdl (the
#   Macs' file is still dichevnet's).
# - A source renders as bgr's `source` line, with KDL strings escaped, and
#   extraConfig follows it.
# - Each of bgr's source rules is an assertion.
{ pkgs }:
let
  inherit (pkgs) lib;

  # The module, evaluated against stand-ins for the Home Manager options it
  # sets (the clan build checks it against the real ones).
  eval =
    settings:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../modules/battleground.nix {
          inputs.battleground.packages.${pkgs.stdenv.hostPlatform.system}.bgr = pkgs.emptyFile;
        })
        (
          { lib, ... }:
          let
            any = lib.mkOption { type = lib.types.anything; };
          in
          {
            options = {
              profiles.herdr.enable = lib.mkEnableOption "herdr";
              assertions = any;
              home.packages = any;
              xdg.configFile = lib.mkOption {
                type = lib.types.attrsOf lib.types.anything;
                default = { };
              };
            };
            config.profiles.battleground = {
              enable = true;
            }
            // settings;
          }
        )
      ];
    }).config;

  failed = config: map (a: a.message) (lib.filter (a: !a.assertion) config.assertions);
  file = config: config.xdg.configFile."battleground/config.kdl".text or null;

  desk = {
    url = "wss://agent-desk.example.ts.net/desk/socket/websocket";
    topic = "queue";
    tokenFile = "/home/check/.config/agent-desk/tokens/herdr-orchestrator";
  };

  cases = {
    "no sources, no file" = file (eval { }) == null;

    "desk source" =
      file (eval {
        sources.desk = desk;
      }) == ''
        // Written by Home Manager (profiles.battleground in github:nickdichev/dotfiles).
        source "desk" url="wss://agent-desk.example.ts.net/desk/socket/websocket" topic="queue" token-file="/home/check/.config/agent-desk/tokens/herdr-orchestrator"
      '';

    "extraConfig alone, escaped strings, all props" =
      file (eval {
        sources = {
          deploy = {
            url = "wss://d.example/deploy/socket/websocket";
            topic = "deploys";
            tokenEnv = "DC_KEY";
            tokenIn = "header";
          };
          fake.command = ''bg-fake "q" \x'';
        };
        extraConfig = ''
          theme "catppuccin-mocha"
        '';
      }) == ''
        // Written by Home Manager (profiles.battleground in github:nickdichev/dotfiles).
        source "deploy" url="wss://d.example/deploy/socket/websocket" topic="deploys" token-env="DC_KEY" token-in="header"
        source "fake" command="bg-fake \"q\" \\x"
        theme "catppuccin-mocha"
      '';

    "extraConfig only writes the file" =
      file (eval {
        extraConfig = "theme \"x\"";
      }) != null;

    "valid sources pass" =
      failed (eval {
        sources.desk = desk;
      }) == [ ];

    "bgr's rules are assertions" =
      failed (eval {
        sources = {
          role.url = "ws://x";
          both = {
            url = "ws://x";
            command = "y";
          };
          neither = { };
          cmdtoken = {
            command = "y";
            tokenFile = "/t";
          };
          http.url = "http://x";
          twotokens = {
            url = "ws://x";
            tokenEnv = "T";
            tokenFile = "/t";
          };
          emptyfile = {
            url = "ws://x";
            tokenFile = "";
          };
          inalone = {
            url = "ws://x";
            tokenIn = "header";
          };
          "Bad" = desk;
        };
      }) == [
        "profiles.battleground.sources.Bad: the name should be 1-32 of a-z 0-9 - _, starting with a letter."
        "profiles.battleground.sources.both: set exactly one of url or command."
        "profiles.battleground.sources.cmdtoken: tokenEnv and tokenFile go with url."
        "profiles.battleground.sources.emptyfile: tokenFile is a path."
        "profiles.battleground.sources.http: url should start with ws:// or wss://."
        "profiles.battleground.sources.inalone: tokenIn goes with tokenEnv or tokenFile."
        "profiles.battleground.sources.neither: set exactly one of url or command."
        "profiles.battleground.sources.role: the name is reserved (it already means something in bgr addresses)."
        "profiles.battleground.sources.twotokens: set tokenEnv or tokenFile, not both."
      ];
  };

  failures = lib.attrNames (lib.filterAttrs (_: ok: !ok) cases);
in
{
  battleground = pkgs.runCommand "battleground-config-check" { } (
    if failures == [ ] then
      "touch $out"
    else
      ''
        echo "FAIL: ${lib.concatStringsSep "; " failures}" >&2
        exit 1
      ''
  );
}
