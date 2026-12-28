# Rollup template

Use these sections in this order. Drop a section only when it has nothing true to say,
and keep the heading with "None" for **Needs you**, **Red flags** and
**Assumptions vs. reality**. Those are the ones a reader checks first.

Status keys: 🟢 on track · 🟡 at risk · 🔴 blocked or off track.
Assumption verdicts: ✅ held · ⚠️ partly or unverified · ❌ broke.

````markdown
---
title: <Project> rollup
date: 2026-12-28T15:30   # local time, ISO 8601; the script names the backup after this
commit: <full HEAD sha>
branch: <branch>
previous: history/2026-12-14-0910.md   # or: none
---

# <Project> rollup: <one-line headline, e.g. "auth migration done, billing blocked on API keys">

**Status:** 🟡 at risk: <why, in one clause> · **Confidence:** medium: <what would raise it>
**Since:** [previous rollup](history/2026-12-14-0910.md) · <N> commits, <M> PRs merged

## TL;DR

- 3–5 bullets a CTO could repeat in a meeting: outcome, current state, biggest risk, next milestone.

## Needs you

What the user (not the agents) has to do for work to continue. Most blocking first.
Each item says what it unblocks and how to do it.

1. **<Action>**: unblocks <what>. <Exact command, link, decision, or credential needed.>
2. **Decide:** <question>? Options: A (<tradeoff>) / B (<tradeoff>). Recommend: <A>, because <reason>.

Or: None. Agents can continue on their own.

## Since last rollup

| Area | Shipped | In flight | Slipped/dropped |
|---|---|---|---|
| <area> | <PR/commit links> | <branch/PR, % or state> | <what and why> |

## How it works now

<2–4 sentences on the current shape of the system, then a diagram.>

```mermaid
flowchart LR
  user[User] --> api["API (new)"]
  api --> db[(Postgres)]
  api -. "planned" .-> queue[[Queue]]
```

## Assumptions vs. reality

What we believed when the work started (or at the last rollup), checked against what we found.

| Assumption | Verdict | Evidence | Consequence |
|---|---|---|---|
| <e.g. the upstream API is idempotent> | ❌ | <retries double-charged in test, `pay.go:88`> | <added an idempotency key; +1 day> |
| <…> | ✅ | <…> | <…> |

## Green flags

Evidence the project is healthy: things that went better than expected, risks retired,
good test coverage of the risky parts, simplifications.

- <flag>: <evidence>

## Red flags

Evidence of trouble, worst first. Each has a severity and a proposed response.

- 🔴 **<flag>**: <evidence>. *Proposed:* <action, owner (you/agent)>.
- 🟡 **<flag>**: <evidence>. *Proposed:* <action>.

## Decisions

Decisions made since the last rollup, including ones agents made on their own.

| Decision | Why | Reversible? | Who |
|---|---|---|---|
| <chose X over Y> | <reason> | <easy / costly / one-way> | <you / agent / together> |

## Details that matter

Only what changes a decision or is likely to bite: interfaces, data migrations,
invariants, security boundaries, performance cliffs, operational gotchas. Short code
snippets labeled with `path:line` where they explain something faster than prose.

### <Topic>

<Explanation.>

```<lang>
// src/billing/charge.ts:42: the idempotency key now wraps every charge
```

## Quality signals

| Check | Command | Result |
|---|---|---|
| Tests | `<cmd>` | ✅ 214 passed / ❌ 3 failed (<which>) / not run (<why>) |
| Types/lint | `<cmd>` | <…> |
| CI | <PR link> | <…> |

Untested or unverified: <list, or "nothing notable">.

## Risks and open questions

- **Risk:** <what could go wrong> · likelihood <L/M/H> · impact <L/M/H> · mitigation <…>
- **Question:** <unknown that affects the plan>, and how we'll find out.

## Debt and shortcuts

Shortcuts taken on purpose, with the trigger for paying them back.

- <shortcut>: <where>. Revisit when <trigger>.

## Next

- **Agents, next:** <concrete next steps, in order>
- **Parked:** <what's intentionally not being done, and why>
- **Next milestone:** <what "done" looks like for the next rollup>

## Responses to your comments

Answers to open marginalia threads on the previous rollup. Quote the comment, then
say what was done.

- > <comment> (*<author>*, previous rollup line <n>)

  <Done in <link> / not done, because… / question back>

Or: No open comments.
````
