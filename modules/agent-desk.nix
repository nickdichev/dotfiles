# agent-desk: the decision queue agents escalate to (cms-ul7n8).
#
# Every Claude session (`claude`, `dc`, workers an orchestrator starts) loads
# the one `agent-desk` MCP entry and reaches the service as an agent of
# `$AGENT_DESK_ROLE` (default `herdr-orchestrator`): it can file, wait and
# reply, never answer. The person answers only on the agent-desk web page.
# See lib/agent-desk.nix for the headers helper and its fail-closed rules.
#
# Tokens are provisioned by clan vars (the sibling clan repo), one file per
# role at `<tokenDir>/<role>`; the file may be a symlink to a 0400 secret
# under /run/secrets. Nobody creates or saves tokens by hand. They never enter
# git, the Nix store or the environment.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.profiles.ai.agentDesk;
  deskLib = import ../lib/agent-desk.nix { inherit lib pkgs; };
  inherit (lib) mkOption types;

  headersHelper = deskLib.mkHeadersHelper { inherit (cfg) tokenDir url; };
in
{
  options.profiles.ai.agentDesk = {
    enable = mkOption {
      type = types.bool;
      default = config.profiles.ai.enable;
      defaultText = lib.literalExpression "config.profiles.ai.enable";
      description = "Give every Claude session the agent-desk MCP entry (as an agent, by a role's token) and the agent-desk skill.";
    };

    url = mkOption {
      type = types.str;
      default = "https://agent-desk.tailb22a98.ts.net";
      description = "Base URL of agent-desk (tailnet only). MCP is at <url>/mcp.";
    };

    queueOwner = mkOption {
      type = types.str;
      default = "nick@portalwholesale.com";
      description = "Tailscale login whose queue agents file into (`queue_owner` of desk_file). Set in every Claude session as AGENT_DESK_QUEUE_OWNER.";
    };

    tokenDir = mkOption {
      type = types.str;
      default = "${config.xdg.configHome}/agent-desk/tokens";
      defaultText = lib.literalExpression ''"''${config.xdg.configHome}/agent-desk/tokens"'';
      description = ''
        Directory holding one token file per role, provisioned by clan vars
        (each file may be a symlink to a 0400 secret), not written by Nix. The headers helper reads `<tokenDir>/''${AGENT_DESK_ROLE:-${deskLib.defaultRole}}`.
      '';
    };

    headersHelper = mkOption {
      type = types.package;
      readOnly = true;
      default = headersHelper;
      defaultText = lib.literalMD "the generated `agent-desk-headers` script";
      description = "The headers helper the agent-desk MCP entry runs.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.claude-code = {
      mcpServers.agent-desk = deskLib.server {
        inherit (cfg) url;
        inherit headersHelper;
      };

      settings.env = {
        AGENT_DESK_URL = cfg.url;
        AGENT_DESK_QUEUE_OWNER = cfg.queueOwner;
      };

      skills.agent-desk = ../config/claude/skills/agent-desk;
    };

    # The token directory, private to the user; the tokens themselves are
    # provisioned by clan vars.
    home.activation.agentDeskTokenDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p ${lib.escapeShellArg cfg.tokenDir}
      run chmod 700 ${lib.escapeShellArg cfg.tokenDir}
    '';
  };
}
