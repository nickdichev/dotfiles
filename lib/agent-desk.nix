# Agent-desk wiring shared by modules/agent-desk.nix and its checks.
#
# An agent reaches the agent-desk MCP server with its own bearer token, so it
# is never mistaken for the person (who reaches it token-less, by Tailscale
# login, and is the only one allowed to answer). The token never enters the
# Nix store: the MCP config below names `${BG_DESK_TOKEN}`, which Claude Code
# expands at start, and `desk-claude` exports it from a token file that only
# the user can read.
#
# The token-less entry is in no shared Claude config (fail closed): only
# `desk-me`, the person's own launcher, loads it. A plain `claude` or `dc`
# session has no agent-desk entry at all.
#
# Residual, by design: agent-desk knows the person by the device's Tailscale
# identity, so any local process (curl, bgr) can still reach it token-less as
# the person. Keeping agents out of the person's entry is guidance against a
# misbehaving local agent, not an enforced boundary.
{ lib, pkgs }:
let
  tokenVar = "BG_DESK_TOKEN";
in
rec {
  inherit tokenVar;

  # The agent-desk MCP server entry for an agent session.
  agentServer = url: {
    type = "http";
    url = "${url}/mcp";
    headers.Authorization = "Bearer \${${tokenVar}}";
  };

  # The token-less entry for the person's own Claude session.
  personServer = url: {
    type = "http";
    url = "${url}/mcp";
  };

  # The `--mcp-config` file for `desk-me`: only the token-less entry. It is
  # loaded without `--strict-mcp-config`, so the person's other MCP servers
  # and claude.ai connectors stay.
  personMcpConfig =
    url:
    (pkgs.formats.json { }).generate "agent-desk-person-mcp.json" {
      mcpServers.agent-desk = personServer url;
    };

  # The `--mcp-config` file for agents: every enabled server the person's
  # session has, with agent-desk swapped for the token-carrying entry.
  # `--strict-mcp-config` makes it the only MCP config the agent loads.
  agentMcpConfig =
    { servers, url }:
    let
      enabled = lib.filterAttrs (_: server: server.enabled or true) (
        removeAttrs servers [ "agent-desk" ]
      );
    in
    (pkgs.formats.json { }).generate "agent-desk-agent-mcp.json" {
      mcpServers = lib.mapAttrs (_: server: removeAttrs server [ "enabled" ]) enabled // {
        agent-desk = agentServer url;
      };
    };

  # `desk-claude <role> [claude args]`: Claude with permissions skipped (the
  # `dc` alias), started as the agent-desk agent of <role>.
  mkDeskClaude =
    {
      claude,
      mcpConfig,
      roles,
      tokenDir,
      url,
      queueOwner,
    }:
    pkgs.writeShellApplication {
      name = "desk-claude";
      runtimeInputs = [ pkgs.coreutils ];
      text = ''
        usage() {
          echo "usage: desk-claude <role> [claude args...]" >&2
          echo "roles: ${lib.concatStringsSep " " roles}" >&2
          exit 64
        }

        [ "$#" -ge 1 ] || usage
        role="$1"
        shift

        roles=" ${lib.concatStringsSep " " roles} "
        case "$roles" in
          *" $role "*) ;;
          *)
            echo "desk-claude: unknown role '$role'" >&2
            usage
            ;;
        esac

        # AGENT_DESK_TOKEN_DIR overrides the directory (the checks use it).
        token_dir="''${AGENT_DESK_TOKEN_DIR:-}"
        [ -n "$token_dir" ] || token_dir=${lib.escapeShellArg tokenDir}
        token_file="$token_dir/$role"
        if [ ! -f "$token_file" ]; then
          echo "desk-claude: no token for role '$role' at $token_file." >&2
          echo "Create a named token on ${url}/tokens and save it there with mode 600." >&2
          exit 1
        fi

        mode="$(stat -L -c %a "$token_file")"
        if [ "''${mode: -2}" != "00" ]; then
          echo "desk-claude: $token_file is readable by others (mode $mode); run chmod 600 on it." >&2
          exit 1
        fi

        token="$(tr -d '[:space:]' < "$token_file")"
        if [ -z "$token" ]; then
          echo "desk-claude: $token_file is empty." >&2
          exit 1
        fi

        # Only this Claude process and its children see the token.
        export ${tokenVar}="$token"
        export AGENT_DESK_ROLE="$role"
        export AGENT_DESK_URL=${lib.escapeShellArg url}
        export AGENT_DESK_QUEUE_OWNER=${lib.escapeShellArg queueOwner}

        exec ${claude} --dangerously-skip-permissions \
          --strict-mcp-config --mcp-config ${mcpConfig} "$@"
      '';
    };

  # `desk-me [claude args]`: the person's own Claude session plus the
  # token-less agent-desk entry; the only way to get that entry. Permissions
  # are not skipped, so `desk_answer` asks before it answers (pass
  # --dangerously-skip-permissions yourself to change that). It refuses to
  # start inside an agent session (one started by desk-claude).
  mkDeskMe =
    { claude, mcpConfig }:
    pkgs.writeShellApplication {
      name = "desk-me";
      text = ''
        if [ -n "''${${tokenVar}:-}" ] || [ -n "''${AGENT_DESK_ROLE:-}" ]; then
          echo "desk-me: this shell belongs to an agent started by desk-claude; desk-me is for the person only." >&2
          exit 1
        fi
        exec ${claude} --mcp-config ${mcpConfig} "$@"
      '';
    };
}
