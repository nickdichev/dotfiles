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

  # A KDL string: quoted, with the escapes KDL v1 and v2 share.
  kdlString =
    s:
    ''"''
    + lib.replaceStrings [ "\\" ''"'' "\n" "\r" "\t" ] [ "\\\\" ''\"'' "\\n" "\\r" "\\t" ] s
    + ''"'';

  # bgr's source names (battleground_config::check_source_name).
  reservedSourceNames = [
    "role"
    "tag"
    "card"
    "self"
    "all"
    "local"
    "t"
  ];

  # `source NAME url=… [topic=…] [token-env=…|token-file=…] [token-in=…]`, or
  # `source NAME command=… [topic=…]`: bgr's syntax (crates/config/src/lib.rs).
  sourceLine =
    name: s:
    let
      props = lib.filter (p: p.value != null) [
        {
          key = "url";
          value = s.url;
        }
        {
          key = "command";
          value = s.command;
        }
        {
          key = "topic";
          value = s.topic;
        }
        {
          key = "token-env";
          value = s.tokenEnv;
        }
        {
          key = "token-file";
          value = s.tokenFile;
        }
        {
          key = "token-in";
          value = s.tokenIn;
        }
      ];
    in
    lib.concatStringsSep " " (
      [
        "source"
        (kdlString name)
      ]
      ++ map (p: "${p.key}=${kdlString p.value}") props
    );

  # The checks bgr makes when it reads a source, so a bad entry fails the
  # build instead of leaving the source down.
  sourceProblems =
    name: s:
    lib.optional (
      builtins.match "[a-z][a-z0-9_-]{0,31}" name == null
    ) "the name should be 1-32 of a-z 0-9 - _, starting with a letter"
    ++ lib.optional (lib.elem name reservedSourceNames) "the name is reserved (it already means something in bgr addresses)"
    ++ lib.optional ((s.url == null) == (s.command == null)) "set exactly one of url or command"
    ++ lib.optional (
      s.url != null && !(lib.hasPrefix "ws://" s.url || lib.hasPrefix "wss://" s.url)
    ) "url should start with ws:// or wss://"
    ++ lib.optional (s.command != null && s.command == "") "command is empty"
    ++ lib.optional (
      s.url == null && (s.tokenEnv != null || s.tokenFile != null)
    ) "tokenEnv and tokenFile go with url"
    ++ lib.optional (s.tokenEnv != null && s.tokenFile != null) "set tokenEnv or tokenFile, not both"
    ++ lib.optional (s.tokenFile != null && s.tokenFile == "") "tokenFile is a path"
    ++ lib.optional (
      s.tokenIn != null && s.tokenEnv == null && s.tokenFile == null
    ) "tokenIn goes with tokenEnv or tokenFile";

  configText =
    lib.concatStringsSep "\n" (
      [
        "// Written by Home Manager (profiles.battleground in github:nickdichev/dotfiles)."
      ]
      ++ lib.mapAttrsToList sourceLine cfg.sources
      ++ lib.optional (cfg.extraConfig != "") (lib.removeSuffix "\n" cfg.extraConfig)
    )
    + "\n";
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

    sources = lib.mkOption {
      description = ''
        Battleground sources (`source` lines in
        `~/.config/battleground/config.kdl`): programs that own nodes, such as
        agent-desk's decision queue. See Battleground's
        docs/architecture/sources.md.
      '';
      default = { };
      example = lib.literalExpression ''
        {
          desk = {
            url = "wss://agent-desk.example.ts.net/desk/socket/websocket";
            topic = "queue";
            tokenFile = "''${config.xdg.configHome}/agent-desk/tokens/herdr-orchestrator";
          };
        }
      '';
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            url = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "The websocket (`ws://` or `wss://`). Set this or `command`.";
            };
            command = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "A program that speaks the protocol on stdio, split on whitespace. Set this or `url`.";
            };
            topic = lib.mkOption {
              type = lib.types.nullOr (
                lib.types.enum [
                  "fleet"
                  "queue"
                  "deploys"
                ]
              );
              default = null;
              description = "The channel joined: `fleet` (bgr's default), `queue` (agent-desk) or `deploys` (deploy-control).";
            };
            tokenEnv = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "The environment variable holding the token (never the token itself).";
            };
            tokenFile = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = ''
                The file holding the token (never the token itself), read at
                every connect. It must not be open to group or others.
              '';
            };
            tokenIn = lib.mkOption {
              type = lib.types.nullOr (
                lib.types.enum [
                  "query"
                  "header"
                ]
              );
              default = null;
              description = "Send the token as `?token=` (`query`, bgr's default) or `Authorization: Bearer` (`header`).";
            };
          };
        }
      );
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Raw KDL lines appended to `config.kdl`.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.app.enable || packages ? battleground;
        message = "The Battleground app is only built for macOS, not ${pkgs.stdenv.hostPlatform.system}.";
      }
    ]
    ++ lib.concatLists (
      lib.mapAttrsToList (
        name: s:
        map (problem: {
          assertion = false;
          message = "profiles.battleground.sources.${name}: ${problem}.";
        }) (sourceProblems name s)
      ) cfg.sources
    );

    home.packages = [ (if cfg.app.enable then packages.battleground else packages.bgr) ];

    # Only when something is set: dichevnet still writes this file for the
    # Macs itself.
    xdg.configFile."battleground/config.kdl" = lib.mkIf (cfg.sources != { } || cfg.extraConfig != "") {
      text = configText;
    };
  };
}
