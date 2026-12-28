# Checks for the agent-desk wiring, run by `nix flake check`:
#
# - The headers helper prints the role's bearer header from a mode-600 token
#   file, and refuses (non-zero, nothing on stdout, no token anywhere) when
#   the file is missing, empty, malformed or readable by others, or the role
#   name is bad.
# - The Home Manager module puts the `agent-desk` entry in
#   programs.claude-code.mcpServers with a placeholder Authorization header
#   (so a refusing helper never leads to OAuth or a token-less request) and
#   the helper, and keeps the other servers.
{ pkgs }:
let
  inherit (pkgs) lib;
  deskLib = import ../lib/agent-desk.nix { inherit lib pkgs; };

  url = "https://agent-desk.example.ts.net";

  helper = deskLib.mkHeadersHelper {
    inherit url;
    tokenDir = "/nonexistent/agent-desk/tokens";
  };

  # The module, evaluated against stand-ins for the Home Manager options it
  # sets (the clan build checks it against the real ones).
  hmConfig =
    (lib.evalModules {
      specialArgs = {
        inherit pkgs;
        lib = lib.extend (_: _: { hm.dag.entryAfter = after: data: { inherit after data; }; });
      };
      modules = [
        ../modules/agent-desk.nix
        (
          { lib, ... }:
          let
            any = lib.mkOption { type = lib.types.attrsOf lib.types.anything; };
          in
          {
            options = {
              profiles.ai.enable = lib.mkEnableOption "ai";
              xdg.configHome = lib.mkOption { type = lib.types.str; };
              home.activation = any;
              programs.claude-code = {
                mcpServers = any;
                settings = any;
                skills = any;
              };
            };
            config = {
              xdg.configHome = "/home/check/.config";
              profiles.ai.enable = true;
              profiles.ai.agentDesk.url = url;
              programs.claude-code.mcpServers.nixos.command = "mcp-nixos";
            };
          }
        )
      ];
    }).config;

  ccServers = hmConfig.programs.claude-code.mcpServers;
  entryJson = pkgs.writeText "agent-desk-entry.json" (builtins.toJSON ccServers.agent-desk);
  serverNames = lib.concatStringsSep "," (lib.attrNames ccServers);
  configuredHelper = hmConfig.profiles.ai.agentDesk.headersHelper;
in
{
  agent-desk =
    pkgs.runCommand "agent-desk-check"
      {
        nativeBuildInputs = [
          pkgs.jq
          helper
        ];
      }
      ''
        set -u
        fail() { echo "FAIL: $*" >&2; exit 1; }
        tokens=$TMPDIR/tokens
        export AGENT_DESK_TOKEN_DIR=$tokens
        mkdir -p "$tokens"
        tok=tok-123_abc.DEF~+/=

        refuses() {
          local want="$1"
          if agent-desk-headers > out 2> err; then fail "helper should refuse ($want)"; fi
          [ ! -s out ] || fail "helper printed on a refusal ($want): $(cat out)"
          grep -q "$want" err || fail "expected '$want', got: $(cat err)"
          if grep -qF "$tok" out err; then fail "token printed on a refusal ($want)"; fi
        }

        # No token file, for the default role and a named one.
        refuses "no token for role 'herdr-orchestrator'"
        AGENT_DESK_ROLE=server-agent refuses "no token for role 'server-agent'"

        # Empty and malformed files.
        printf '\n  \n' > "$tokens/herdr-orchestrator"; chmod 600 "$tokens/herdr-orchestrator"
        refuses "is empty"
        printf '%s\n' 'tok"},"X":"1' > "$tokens/herdr-orchestrator"
        refuses "does not hold a bearer token"

        # Mode 644 or 640: refused even with a valid token.
        printf '%s\n' "$tok" > "$tokens/herdr-orchestrator"
        chmod 644 "$tokens/herdr-orchestrator"; refuses "readable by others"
        chmod 640 "$tokens/herdr-orchestrator"; refuses "readable by others"

        # Bad role names never reach the file system.
        AGENT_DESK_ROLE=../herdr-orchestrator refuses "bad role name"
        AGENT_DESK_ROLE=-x refuses "bad role name"

        # Mode 600: the header, as JSON, for the default and a named role.
        chmod 600 "$tokens/herdr-orchestrator"
        agent-desk-headers > out 2> err || fail "helper refused a good token: $(cat err)"
        [ "$(jq -r .Authorization out)" = "Bearer $tok" ] || fail "header: $(cat out)"
        [ "$(jq -r 'keys | join(",")' out)" = Authorization ] || fail "extra headers: $(cat out)"
        [ ! -s err ] || fail "helper wrote to stderr: $(cat err)"
        printf '%s' other-tok > "$tokens/server-agent"; chmod 600 "$tokens/server-agent"
        [ "$(AGENT_DESK_ROLE=server-agent agent-desk-headers | jq -r .Authorization)" = "Bearer other-tok" ] \
          || fail "named role header"

        # The Home Manager entry.
        entry=${entryJson}
        [ "$(jq -r .type "$entry")" = http ] || fail "type: $(cat "$entry")"
        [ "$(jq -r .url "$entry")" = "${url}/mcp" ] || fail "url: $(cat "$entry")"
        [ "$(jq -r .headers.Authorization "$entry")" = ${lib.escapeShellArg deskLib.placeholderAuthorization} ] \
          || fail "placeholder header: $(cat "$entry")"
        [ "$(jq -r .headersHelper "$entry")" = ${lib.getExe configuredHelper} ] \
          || fail "headersHelper: $(cat "$entry")"
        [ "${serverNames}" = "agent-desk,nixos" ] || fail "servers: ${serverNames}"
        grep -qF /home/check/.config/agent-desk/tokens ${lib.getExe configuredHelper} \
          || fail "helper does not read the default tokenDir"

        touch $out
      '';
}
