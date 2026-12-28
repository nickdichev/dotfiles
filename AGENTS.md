# dotfiles

Nick's [Home Manager](https://nix-community.github.io/home-manager/) modules: shell,
editor, git, terminal, window manager, AI tools and their skills. Published as
`github:nickdichev/dotfiles`. There is no standalone `homeConfigurations` here: the
modules are applied by the sibling clan repo.

## Sibling repo: dichevnet

**[`../dichevnet`](../dichevnet/AGENTS.md)** is the NixOS / nix-darwin config, built
with [clan](https://docs.clan.lol/docs/26.05) on flake-parts. It owns the machines
(`liveoak` server, `peregrine` and `buckwheat` Macs), system services, secrets and
deploys, and it imports this repo as its `dotfiles` flake input:

- `dichevnet/inventory/home-profiles/home-manager-module.nix` is the bridge. It
  imports `homeModules.workstation` or `homeModules.server` for user `nick`, plus
  `darwinModules.codex`/`nixosModules.codex` on workstations.
- It passes these `extraSpecialArgs`, which modules here may rely on:
  - `inputs`: dichevnet's inputs (note: modules here get *this* flake's inputs by
    closure, via `import ./modules/x.nix { inherit inputs; }`)
  - `hasGui`, also set as `profiles.hasGui`
  - `clanVars`: `config.clan.core.vars` or null (e.g. the `kagi-api-key` generator)
  - `dotfilesPackages`: packages from dichevnet-only (private) inputs, e.g. `sesame`, `wrk`
  - `system`
- Home Manager runs with `useGlobalPkgs`, so `pkgs` is the system's nixos-26.05 pkgs
  with `allowUnfree`.

| Change | Repo |
|---|---|
| A program, dotfile, shell alias, editor plugin, Claude/Codex skill | dotfiles |
| A system service, machine, secret/var, tailnet exposure, macOS system default | dichevnet |
| A new value modules here need from the system | both: bridge there, consumer here |

Deploying: push here, then in dichevnet run `nix flake update dotfiles` and
`clan machines update <machine>`. To try unpushed changes, run `just dotfiles-local`
in dichevnet (points its lock at this checkout).

## Layout

```
flake.nix          plain flake (no flake-parts): forEachSupportedSystem over 4 systems
modules/           one Home Manager module per area, each gated by profiles.<name>.enable
  default.nix      imports every module; defines profiles.hasGui / profiles.username
bundles/           workstation.nix / server.nix: just sets which profiles are enabled
config/            raw config files linked into $HOME (nvim, ghostty, hammerspoon, …)
  claude/          Claude Code global CLAUDE.md, commands, Claude-only skills, statusline
  skills/          skills shared by Claude Code and Codex
  codex/skills/    Codex-only skills
lib/               shared Nix helpers (mcp-servers.nix, orchestrator.nix)
pkgs/<name>/       derivations, exposed as packages.<system>.<name> automatically
scripts/           Python sources packaged by modules/scripts.nix and pkgs/herdr-orch
tests/             flake checks (orchestrator.nix) + Python tests for scripts/
```

## Conventions

- **Module shape**: `options.profiles.<name>.enable = lib.mkEnableOption "…"` and
  `config = lib.mkIf cfg.enable { … }`. Nothing is enabled by default; bundles turn
  modules on. A module that needs flake inputs is a function `{ inputs }: { … }`
  and is imported as `(import ./x.nix { inherit inputs; })` in `modules/default.nix`,
  then also exposed under `homeModules` in `flake.nix`.
- **New module**: add it to `modules/default.nix`, the `homeModules` attrset in
  `flake.nix`, and (if wanted) a bundle.
- **Skills**: Claude-only skills go in `config/claude/skills/<name>`, and are
  registered under `programs.claude-code.skills` in `modules/ai.nix`. Skills for both
  agents go in `config/skills/<name>`, registered there *and* in `home.file.".agents/skills/<name>"`
  (Codex reads `~/.agents/skills`). An optional `agents/openai.yaml` sets Codex UI metadata.
- **Packages from flake inputs**: `inputs.<x>.packages.${pkgs.system}.default`.
  Pin tool inputs to tags (`?ref=` or `/vX.Y.Z`) where the project tags releases.
- **macOS vs Linux**: guard with `pkgs.stdenv.isDarwin`; guard GUI apps with `config.profiles.hasGui`.
- **Format**: `nix fmt` (nixfmt).
- **Commits**: short imperative subject, no prefix ("Disable herdr notification sounds").

## Commands

```sh
nix fmt                              # format
nix flake check                      # eval + tests/orchestrator.nix (includes test_herdr_orch.py)
nix build .#<pkg>                    # build something from pkgs/
nix shell nixpkgs#python3 -c python3 -m unittest tests/test_portal_dev_reap.py   # not in flake check
```

You can't build a full home configuration from here. To check the real result,
build a machine from dichevnet with `just dotfiles-local` (see above).

## References

- [Home Manager options](https://nix-community.github.io/home-manager/options.xhtml) ·
  [manual](https://nix-community.github.io/home-manager/)
- [nix-darwin options](https://nix-darwin.github.io/nix-darwin/manual/)
- [Clan docs (26.05)](https://docs.clan.lol/docs/26.05), mainly for how the bridge passes
  [vars](https://docs.clan.lol/docs/26.05/guides/vars/intro-to-vars) and the
  [users service](https://docs.clan.lol/docs/26.05/services/official/users).
- [Claude Code skills](https://code.claude.com/docs/en/skills) · `creating-skills` skill in `config/claude/skills/`
- The `nixos` MCP server (`lib/mcp-servers.nix`) looks up NixOS/HM/darwin/clan options.
