# Agent-desk wiring shared by modules/agent-desk.nix and its checks.
#
# Every Claude session gets one `agent-desk` MCP entry. It reaches the
# service as an agent: a headers helper reads the bearer token of the role in
# `$AGENT_DESK_ROLE` (default `herdr-orchestrator`) from `<tokenDir>/<role>`
# each time Claude connects. Tokens are provisioned by clan vars: the file may
# be a symlink to a 0400 secret under /run/secrets. The token never enters the Nix store, the
# environment, a command line or a log: only Claude reads it, from the
# helper's stdout. Agents file, wait and reply; the person answers only on
# the agent-desk web page.
#
# Fail closed: the entry's static Authorization header is a fixed
# placeholder that is not a token. When the helper refuses (no token file,
# an empty or malformed one, or one others can read) it exits non-zero
# without printing anything, Claude keeps the placeholder and the server
# rejects it. Because an Authorization header is always set, Claude never
# falls back to OAuth or to a token-less request.
{ lib, pkgs }:
rec {
  # Sent when the helper refuses; the server rejects it like any bad token.
  placeholderAuthorization = "Bearer agent-desk-no-token";

  defaultRole = "herdr-orchestrator";

  # `agent-desk-headers`: prints `{"Authorization":"Bearer <token>"}` for
  # `${AGENT_DESK_ROLE:-herdr-orchestrator}`, or exits 1 with the reason on
  # stderr. AGENT_DESK_TOKEN_DIR overrides the directory for the checks;
  # Claude Code (2.1.333) drops variables named like credentials from a
  # plugin's helper environment, so inside Claude only `tokenDir` is read.
  mkHeadersHelper =
    { tokenDir, url }:
    pkgs.writeShellApplication {
      name = "agent-desk-headers";
      runtimeInputs = [ pkgs.coreutils ];
      text = ''
        refuse() {
          echo "agent-desk-headers: $*; sending no token." >&2
          exit 1
        }

        role="''${AGENT_DESK_ROLE:-${defaultRole}}"
        case "$role" in
          "" | -* | *[!a-z0-9-]*) refuse "bad role name in AGENT_DESK_ROLE" ;;
        esac

        token_dir="''${AGENT_DESK_TOKEN_DIR:-}"
        [ -n "$token_dir" ] || token_dir=${lib.escapeShellArg tokenDir}
        token_file="$token_dir/$role"

        [ -f "$token_file" ] \
          || refuse "no token for role '$role' at $token_file (tokens are provisioned by clan vars; check that the role is declared in the clan config and the machine is deployed)"

        mode="$(stat -L -c %a "$token_file")"
        [ "''${mode: -2}" = "00" ] \
          || refuse "$token_file is readable by others (mode $mode); a clan-provisioned token is a symlink to a 0400 secret, so check the clan vars permissions"

        token="$(tr -d '[:space:]' < "$token_file")"
        [ -n "$token" ] || refuse "$token_file is empty"
        # RFC 6750 token characters only, so it can go into JSON unescaped.
        case "$token" in
          *[!A-Za-z0-9._~+/=-]*) refuse "$token_file does not hold a bearer token" ;;
        esac

        # printf is a builtin: the token reaches no command line.
        printf '{"Authorization":"Bearer %s"}\n' "$token"
      '';
    };

  # The `agent-desk` entry for programs.claude-code.mcpServers.
  server =
    { url, headersHelper }:
    {
      type = "http";
      url = "${url}/mcp";
      headers.Authorization = placeholderAuthorization;
      headersHelper = lib.getExe headersHelper;
    };
}
