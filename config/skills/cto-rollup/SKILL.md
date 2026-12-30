---
name: cto-rollup
description: Writes a CTO-level status rollup of the current project (high-level summary, the details that matter, code examples, mermaid diagrams, green and red flags, assumptions checked against what was found, and what the user must do to unblock the work), keeps every previous rollup as linked history, and serves it on the tailnet with marginalia. Use when the user runs /cto-rollup or asks for a rollup, status report, or executive summary of a project or agent work.
---

# CTO rollup

A rollup is for a technical owner who hasn't watched the work. They should be able to
read it in five minutes, know whether the project is on track, and know what they need
to do. Everything in it must come from evidence (git, PRs, CI, files, this session's
work), not from memory of intentions.

Rollups live outside the repo, one directory per project:

```
${CTO_ROLLUP_HOME:-~/.local/share/cto-rollup}/<project>/
  rollup.md                  the current rollup
  history/YYYY-MM-DD-HHMM.md backups; rollup.md links to them at the end
```

`scripts/cto-rollup` (next to this file) does all of the file bookkeeping. Run it from
inside the project. Don't move or rename rollup files by hand: comment threads are
keyed by path, and the script moves them with the backup.

## Workflow

1. **Locate.** Run `scripts/cto-rollup info`. If `EXISTS=yes`, read `CURRENT`: it is the
   baseline. `LAST_COMMIT` is where "since last rollup" starts.

2. **Collect feedback.** If a rollup exists, run `marginalia comments <CURRENT>` to get the
   user's open comment threads on it. Every thread gets an answer in the new rollup's
   "Responses to your comments" section, even if the answer is "not done, because…".

3. **Gather evidence.** Use what fits the project and skip the rest:
   - `git log --stat <LAST_COMMIT>..HEAD` (or the last ~2 weeks on a first rollup), plus `git status` and other branches/worktrees with recent work
   - `gh pr list --author @me`, `gh pr view` / `gh pr checks` for open PRs, and recent issues
   - plan, design, or ADR docs in the repo (`docs/`, `plans/`, `*.md` near the change), and the project's AGENTS.md/CLAUDE.md
   - this session's work: what was tried, what failed, and decisions made with the user
   - agent orchestration state if present (for example herdr-orchestrator ledgers and worker reports)
   - quality signals: run the project's tests, typecheck, or `nix flake check` if they're cheap, and report the commands and results
   - `TODO`/`FIXME`/`XXX` added since the last rollup (`git diff <LAST_COMMIT> -G 'TODO|FIXME|XXX'`)

   On a large repo, delegate the sweep to a subagent and keep only its conclusions.

4. **Draft** the new rollup in a scratch file, following [references/template.md](references/template.md).
   Rules:
   - Put what the user must do near the top. A blocker the reader doesn't see is a blocker that stays.
   - Say what is true and how you know it ("CI green on `abc1234`", "untested", "assumed").
   - Be high level by default. Go into detail only where it changes a decision or is
     likely to bite: an interface, a migration, a tricky invariant, a security boundary.
     Show code only when it explains something faster than prose (a key type, a config
     shape, a before/after), and keep snippets short and labeled with `path:line`.
   - Add 1–3 mermaid diagrams where structure or flow matters (architecture, data flow,
     state machine, timeline). marginalia renders them with [Pele](https://pele.run),
     which supports flowchart, sequence, state, class, ER, gantt, timeline, mindmap,
     quadrant, C4, architecture, kanban, and more. Quote node labels that contain
     punctuation (`A["parse(x)"]`). Don't add a diagram that only restates a list.
   - Compare against the previous rollup: assumptions that broke, risks that came true
     or went away, plans that slipped. Don't copy its content forward unchanged.
   - Leave out the "Previous rollups" section; step 6 writes it.

5. **Rotate, then write.** Run `scripts/cto-rollup rotate`. It moves the old `rollup.md`
   into `history/` (with its comment threads) and prints `BACKUP=`. Then write the draft
   to `CURRENT`. In frontmatter, set `previous:` to the backup's path relative to the
   project directory (`history/<name>.md`), or `none` on a first rollup.

6. **Link history.** Run `scripts/cto-rollup finalize`. It appends the "Previous rollups"
   list (newest first) to `rollup.md`. Run it again any time you edit the file.

7. **Serve.** Run `scripts/cto-rollup serve`. It starts marginalia (detached, serving every
   project's rollups) if it isn't already running, and prints `URL=` for this rollup.
   marginalia does the `tailscale serve`, renders mermaid with Pele, and reloads live, so
   later edits show up without a restart. If it prints `WARN=` about tailscale serve
   being denied, pass the `sudo tailscale set --operator=$USER` fix on to the user.

8. **Report** in chat: the URL, the overall status line, and the "Needs you" items. Don't
   paste the rollup into chat.

## Notes

- Ports: `CTO_ROLLUP_PORT` (local, default 7718) and `CTO_ROLLUP_TS_PORT` (tailnet HTTPS,
  default 8444), so it doesn't collide with an ad hoc `marginalia` on 7717/8443.
  `serve` reuses a server anywhere in the next 20 ports whose `/api/docs` lists docs under
  the rollup root; otherwise it warns and takes the first free port (tailnet port shifted
  to match). `info` and `serve` print URLs for the port actually picked.
- The project name is the main worktree's directory name. Override it with `CTO_ROLLUP_PROJECT`.
- The user reads the rollup in marginalia, comments inline, and asks for the next rollup.
  Those comments are step 2's input, so the loop closes on its own.
- If `marginalia` isn't on `PATH`, the script falls back to `nix run github:nickdichev/marginalia`.
