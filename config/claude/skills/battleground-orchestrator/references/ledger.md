# Ledger

`<state_dir>/battleground/<slug>.json` is the run's source of truth and the orchestrator's memory across restarts. `herdr-orch` reads it, which is why some fields still say `pane`: here they hold Battleground terminal IDs (`t7`). The orchestrator writes it, except for the fields marked *(watcher)* or *(record-usage)*.

```json
{
  "slug": "<slug>",
  "source": "<epic id or plan path>",
  "backend": "battleground",
  "region": "<slug>",
  "project": {"id": "<project region id>", "name": "<project name>"},
  "orchestrator_origin": {"region": "<region id you were in, or \"home\">", "x": 0, "y": 0},
  "orchestrator_pane": "<your terminal ID, from bgr whoami>",
  "orchestrator_agent": "orch-<slug>",
  "orchestrator_sessions": ["<$CLAUDE_CODE_SESSION_ID>"],
  "watcher_pane": "<terminal running herdr-orch watch>",
  "fallback_job": "<CronCreate job id>",
  "started_at": "<ISO timestamp>",
  "closed_at": null,
  "rotate_requested": false,
  "rotations": 0,
  "workers": [
    {
      "name": "<slug>-<task>",
      "task": "<bead id or plan step>",
      "role": "implement|review|other",
      "tier": "<tier name from config>",
      "model": "<tier.model>",
      "effort": "<tier.effort>",
      "recipe": null,
      "pane_id": "<terminal ID, from bgr spawn | null once its terminal is closed>",
      "cwd": "...",
      "worktree": null,
      "status": "running|done|failed|closed",
      "failures": 0,
      "prs": [],
      "started_at": "...",
      "updated_at": "...",
      "finished_at": null,
      "session_ids": ["<the --session-id you started it with>"],
      "usage": null,
      "usage_source": null
    }
  ],
  "pr_gates": {},
  "decisions": [],
  "escalations": [],
  "handoff": null
}
```

- `backend` must be `battleground`: without it the watcher looks for the run in Herdr.
- `orchestrator_sessions` and `session_ids`: Claude session IDs, the current one last. Battleground doesn't report them, so you write them.
- `status: running` is the only status the watcher watches. Set `done`, `failed` or `closed` as soon as that is true.
- `prs`: add a worker's PR URLs here (they also come from its report). The watcher polls their checks and mergeability.
- `failures`: failed attempts on this task, which drive the escalation to `workers.escalate_to_tier`. When you relaunch a task on a higher tier, add a new worker entry and set the old one to `failed`.
- *(record-usage)* `finished_at`, `session_ids`, `usage` and `usage_source`: `herdr-orch record-usage --ledger <ledger> --worker <name>` fills these in from the worker's Claude transcripts, as token totals by model. If no transcript is found, `usage` stays null and `usage_source` says why.
- *(watcher)* `rotate_requested` and `rotations`: the watcher clears `rotate_requested` after it restarts you.
- `closed_at`: setting it stops the watcher.

The run directory `<state_dir>/battleground/<slug>/` holds:

- `<worker>.brief.md`: the briefs workers were started with;
- `<worker>.report.md`: worker reports;
- `watch-state.json`: watcher state, `heartbeat_at`, and the session IDs it has seen for each agent;
- `classifier.jsonl`: one line per tier-2 classification (label, confidence, cost; no terminal text).

## PR gates

One entry per implementation PR, keyed by URL. It records where the PR stands in the gates of SKILL.md §5, so a restart doesn't repeat or skip one.

```json
"pr_gates": {
  "<PR url>": {
    "task": "<bead id or plan step>",
    "head": "<current head SHA>",
    "ci": "pending|pass|fail",
    "reviews": [
      {"worker": "<slug>-<task>-review", "head": "<sha>", "verdict": "approve | changes needed: N blocking", "comment": "<url>"}
    ],
    "fix_rounds": [
      {"n": 1, "worker": "<slug>-<task>-fix1", "pre_fix_head": "<sha>", "fix_head": "<sha>",
       "rereview": "<slug>-<task>-rereview1", "rereview_verdict": "clean | N blocking"}
    ],
    "olive": {
      "gate": "WAITING_REVIEW|TRIAGE|CLEAR|NOT_CONFIGURED",
      "head": "<sha the gate was run on>",
      "items": [
        {"specialist": "Backend", "item": "<one line>", "first_head": "<sha>",
         "status": "fix|fixed|disputed|deferred", "ref": "<fix commit | reason | question and answer>"}
      ]
    }
  }
}
```

- `olive.items` keeps every blocking item from every head. When a fix round's head clears an item from Olive's list, set it `fixed` with the commit. The ready report lists them all.
- A PR is ready only as SKILL.md's ready report says; `pr_gates` is where you check it.

## Escalations

One entry per agent-desk item you filed or joined, or tried to file while the desk was unreachable (SKILL.md [Escalation](../SKILL.md#escalation)). On every wake, `desk_get` the ones still `open` or `sent_back`, and retry filing the `unfiled` ones.

```json
"escalations": [
  {
    "item": "desk:item/<id> | null (unfiled)",
    "title": "<item title>",
    "filed_at": "<ISO timestamp | null>",
    "urgency": "low|normal|urgent",
    "deadline": "<ISO timestamp | null>",
    "blocks": ["<task or worker this decision blocks>"],
    "bead": "<linked Beads issue | null>",
    "state": "unfiled|open|sent_back|answered|expired|withdrawn|closed",
    "pending": "<unfiled only: every desk_file field, as you would file it | null>",
    "notified": false,
    "outcome": "<what was decided and how: accept_recommendation, choose_option <label>, own_words, expired, close_stale (nothing to do), decide_yourself (+ what you decided and why) | null>",
    "beads_commented": false
  }
]
```

- `state` is the last state you saw. An item that is `open` has one `bgr wait` running in the background (SKILL.md [Escalation](../SKILL.md#escalation)); after a restart, start it again. `unfiled` is the ledger's own state for an item the desk never received; there is nothing to wait on.
- `pending` holds the full R1 content (title, question, options with the recommendation and why, why, links, blocks, keeps running, urgency, origin, `blocks_orchestrator`, deadline, `dedupe_key`), so a retry after a restart can file it unchanged. No secrets, as for a filed item. A deadline in `pending` takes effect only once filed: never apply the recommendation by default to an unfiled entry.
- `notified` is true once the single desk-unreachable `bgr need-user` was raised for this entry; never raise another.
- Close the loop only when `outcome` is acted on, recorded under `decisions`, and `beads_commented` is true (or `bead` is null). A `withdrawn` item you only joined closes with `outcome: "withdrawn by its filer"`.

## Handoff

Write this before every rotation. It is all that survives the restart besides the ledger itself and the plan.

```json
"handoff": {
  "written_at": "<ISO timestamp>",
  "state": "on track | at risk | blocked",
  "decisions": ["<decision in force and why, one line each>"],
  "in_flight": ["<worker> → <task> (<tier>): <where it stands>"],
  "next": ["<the next concrete step>"],
  "watch_for": ["<anything easy to forget, e.g. 'PR 12 needs review once CI is green'>"]
}
```

Keep it to about 15 lines. If it needs more, the ledger's `decisions` and `workers` should hold that detail instead.
