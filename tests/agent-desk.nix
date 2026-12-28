# Checks for lib/agent-desk.nix, run by `nix flake check`: desk-claude refuses
# a missing, empty or loosely permissioned token, and otherwise starts Claude
# with only the agent MCP config and the token in its environment. The MCP
# config must name the token variable, never a token value.
{ pkgs }:
let
  inherit (pkgs) lib;
  deskLib = import ../lib/agent-desk.nix { inherit lib pkgs; };

  url = "https://agent-desk.example.ts.net";

  mcpConfig = deskLib.agentMcpConfig {
    inherit url;
    servers = {
      nixos.command = "mcp-nixos";
      off = {
        command = "off";
        enabled = false;
      };
      # The person's token-less entry, which agents must not get.
      agent-desk = deskLib.personServer url;
    };
  };

  # Stands in for claude: prints its arguments and the desk environment.
  fakeClaude = pkgs.writeShellScript "fake-claude" ''
    printf '%s\n' "$@" > "$OUT_DIR/args"
    printf '%s\n' "$BG_DESK_TOKEN" "$AGENT_DESK_ROLE" "$AGENT_DESK_URL" "$AGENT_DESK_QUEUE_OWNER" > "$OUT_DIR/env"
  '';

  deskClaude = deskLib.mkDeskClaude {
    claude = fakeClaude;
    inherit mcpConfig url;
    roles = [
      "herdr-orchestrator"
      "server-agent"
    ];
    tokenDir = "/nonexistent/agent-desk/tokens";
    queueOwner = "owner@example.com";
  };
in
{
  agent-desk =
    pkgs.runCommand "agent-desk-check"
      {
        nativeBuildInputs = [
          pkgs.jq
          deskClaude
        ];
      }
      ''
        set -u
        fail() { echo "FAIL: $*" >&2; exit 1; }
        tokens=$TMPDIR/tokens
        export AGENT_DESK_TOKEN_DIR=$tokens
        export OUT_DIR=$TMPDIR/out
        mkdir -p "$tokens" "$OUT_DIR"

        refuses() {
          local want="$1"; shift
          if desk-claude "$@" 2> err; then fail "desk-claude $* should fail"; fi
          grep -q "$want" err || fail "desk-claude $*: expected '$want', got: $(cat err)"
        }

        refuses usage
        refuses "unknown role" nobody
        refuses "no token" herdr-orchestrator
        printf '\n  \n' > "$tokens/herdr-orchestrator"; chmod 600 "$tokens/herdr-orchestrator"
        refuses "is empty" herdr-orchestrator
        echo tok-123 > "$tokens/herdr-orchestrator"; chmod 644 "$tokens/herdr-orchestrator"
        refuses "readable by others" herdr-orchestrator
        chmod 640 "$tokens/herdr-orchestrator"
        refuses "readable by others" herdr-orchestrator
        [ ! -e "$OUT_DIR/args" ] || fail "claude ran despite a refusal"

        chmod 600 "$tokens/herdr-orchestrator"
        desk-claude herdr-orchestrator --model sonnet --effort medium
        printf '%s\n' --dangerously-skip-permissions --strict-mcp-config --mcp-config ${mcpConfig} \
          --model sonnet --effort medium > want-args
        diff want-args "$OUT_DIR/args" || fail "claude arguments"
        printf '%s\n' tok-123 herdr-orchestrator ${url} owner@example.com > want-env
        diff want-env "$OUT_DIR/env" || fail "claude environment"

        cfg=${mcpConfig}
        [ "$(jq -r '.mcpServers["agent-desk"].headers.Authorization' "$cfg")" = 'Bearer ''${BG_DESK_TOKEN}' ] \
          || fail "agent-desk entry must carry the token variable"
        [ "$(jq -r '.mcpServers["agent-desk"].url' "$cfg")" = "${url}/mcp" ] || fail "agent-desk url"
        [ "$(jq -r '.mcpServers | keys | join(",")' "$cfg")" = "agent-desk,nixos" ] \
          || fail "servers: $(jq -c .mcpServers "$cfg")"
        if grep -q tok-123 "$cfg"; then fail "token value in the MCP config"; fi

        touch $out
      '';
}
