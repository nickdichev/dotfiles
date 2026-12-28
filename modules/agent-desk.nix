# agent-desk: the decision queue agents escalate to (cms-ul7n8).
#
# - The person gets the token-less `agent-desk` MCP entry only by starting
#   their own session with `desk-me`: it reaches the service by Tailscale
#   login, as the person, and may answer. The entry is not in
#   programs.claude-code.mcpServers, so plain `claude`/`dc`/`dcc`/`dcr`
#   sessions, and any worker started with them, have no agent-desk entry.
# - Agents start through `desk-claude <role>`, which loads only the agent MCP
#   config (`--strict-mcp-config`), so the token-less entry never reaches them,
#   and sends the role's own bearer token. An agent token can never answer.
#   Strict mode also drops the claude.ai connectors and plugin MCP servers:
#   agents get only the Home Manager MCP servers plus agent-desk.
# - Residual, by design: any local process (curl, bgr) can still reach
#   agent-desk token-less as the person, by the device's Tailscale identity.
#   Keeping agents out of the person's entry is guidance, not a boundary.
#
# Tokens are created by the person on <url>/tokens and saved, one file per
# role, under `tokenDir` with mode 600. They never enter git or the Nix store.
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

  roleNamePattern = "[a-z0-9][a-z0-9-]*";

  agentMcpConfig = deskLib.agentMcpConfig {
    servers = config.programs.claude-code.mcpServers;
    inherit (cfg) url;
  };

  desk-claude = deskLib.mkDeskClaude {
    claude = lib.getExe config.programs.claude-code.finalPackage;
    mcpConfig = agentMcpConfig;
    inherit (cfg)
      roles
      tokenDir
      url
      queueOwner
      ;
  };

  desk-me = deskLib.mkDeskMe {
    claude = lib.getExe config.programs.claude-code.finalPackage;
    mcpConfig = deskLib.personMcpConfig cfg.url;
  };
in
{
  options.profiles.ai.agentDesk = {
    enable = mkOption {
      type = types.bool;
      default = config.profiles.ai.enable;
      defaultText = lib.literalExpression "config.profiles.ai.enable";
      description = "Wire Claude Code to agent-desk: desk-me (the person's session with the token-less MCP entry), desk-claude and the agent-desk skill.";
    };

    url = mkOption {
      type = types.str;
      default = "https://agent-desk.tailb22a98.ts.net";
      description = "Base URL of agent-desk (tailnet only). MCP is at <url>/mcp, tokens at <url>/tokens.";
    };

    queueOwner = mkOption {
      type = types.str;
      default = "nick@portalwholesale.com";
      description = "Tailscale login whose queue agents file into (`queue_owner` of desk_file). Exported to agents as AGENT_DESK_QUEUE_OWNER.";
    };

    roles = mkOption {
      type = types.listOf (types.strMatching roleNamePattern);
      default = [ "herdr-orchestrator" ];
      description = ''
        Agent roles, one named agent token each. `desk-claude <role>` reads
        `<tokenDir>/<role>`. Workers launched by an orchestrator use its role
        and are told apart by the item's origin field.
      '';
    };

    tokenDir = mkOption {
      type = types.str;
      default = "${config.xdg.configHome}/agent-desk/tokens";
      defaultText = lib.literalExpression ''"''${config.xdg.configHome}/agent-desk/tokens"'';
      description = "Directory holding one token file per role (mode 600). Not managed by Nix.";
    };

    package = mkOption {
      type = types.package;
      readOnly = true;
      default = desk-claude;
      defaultText = lib.literalMD "the generated `desk-claude` wrapper";
      description = "The desk-claude wrapper.";
    };

    personPackage = mkOption {
      type = types.package;
      readOnly = true;
      default = desk-me;
      defaultText = lib.literalMD "the generated `desk-me` wrapper";
      description = "The desk-me wrapper: the person's own Claude session with the token-less agent-desk entry.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.roles != [ ];
        message = "profiles.ai.agentDesk.roles must name at least one role.";
      }
      {
        assertion = config.programs.claude-code.finalPackage != null;
        message = "profiles.ai.agentDesk needs programs.claude-code.package.";
      }
      {
        # Every claude process loads these, agents included; the person's
        # token-less entry belongs only in desk-me.
        assertion = !(config.programs.claude-code.mcpServers ? agent-desk);
        message = "programs.claude-code.mcpServers must not have an agent-desk entry: every Claude session, agents included, would reach agent-desk as the person. Use desk-me.";
      }
    ];

    # Fail closed: no agent-desk entry in programs.claude-code.mcpServers,
    # which every claude process loads. The person's entry comes only from
    # desk-me.
    programs.claude-code.skills.agent-desk = ../config/claude/skills/agent-desk;

    home.packages = [
      desk-claude
      desk-me
    ];

    # Start an orchestrator as an agent: `dco` then `/herdr-orchestrator <epic>`.
    programs.zsh.shellAliases = lib.mkIf (lib.elem "herdr-orchestrator" cfg.roles) {
      dco = "desk-claude herdr-orchestrator";
    };

    # The token directory, private to the user; the tokens themselves are
    # saved by hand from the tokens page.
    home.activation.agentDeskTokenDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p ${lib.escapeShellArg cfg.tokenDir}
      run chmod 700 ${lib.escapeShellArg cfg.tokenDir}
    '';
  };
}
