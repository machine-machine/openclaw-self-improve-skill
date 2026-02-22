---
name: self-improve
description: >
  Continuous self-improvement for m2 and the M2O fleet. Captures corrections,
  failures, and insights into both a markdown log AND Qdrant vector memory
  (via m2-memory skill) for semantic recall across sessions. Weekly review
  synthesizes patterns into amendment drafts. Monthly fleet-review aggregates
  all agents and proposes playbook PRs.

  WHEN TO USE:
  - User corrects you → capture immediately with --correction
  - A tool or script fails unexpectedly → capture with --failure
  - Weekly heartbeat (§8b) → run review, apply amendments
  - Monthly (day 1) → run fleet-review, open playbook PR

  DO NOT USE:
  - For one-off session notes (use daily memory file)
  - For secrets or credentials

requires:
  bins: [bash, python3, git]
  skills: [m2-memory]  # optional but recommended for semantic recall
---

# self-improve skill

Reactive learning + proactive fleet governance. Dual storage:
- **Markdown** (`memory/learnings.md`) — persistent, grep-able, audit trail
- **Qdrant vector** (via m2-memory) — semantic recall across sessions, cross-agent pattern detection

## Quick start

```bash
SKILL=~/.openclaw/skills/self-improve/self-improve.sh

# Capture a correction from the user
$SKILL learn "Always use nc -z not ss for port checks" --correction --fix "Update all healthchecks"

# Capture a failure pattern
$SKILL learn "meta.* keys in openclaw.json fail config validator" --failure --fix "Strip meta block on generation"

# Semantic recall of past learnings
$SKILL recall "docker network issues"

# Weekly: synthesize → draft amendments
$SKILL review

# Monthly: fleet aggregate → playbook PR
$SKILL fleet-review

# Status + vector memory count
$SKILL status
```

## Storage

| Store | Path | Purpose |
|-------|------|---------|
| Markdown | `memory/learnings.md` | Audit trail, grep, cross-session markdown |
| Qdrant | `agent_memory` collection | Semantic search, DEEP routing, cross-agent synthesis |

## Memory integration

- `learn` → stores with `importance=0.85-0.90` (failures/corrections score highest)
- `recall` → searches with entity filter `learning` + STANDARD routing
- `fleet-review` → uses SYNTHESIS routing across all agents' memories

## Review cadence (HEARTBEAT.md §8b)

| Scope | Cadence | Output | Risk gating |
|-------|---------|--------|-------------|
| Single agent | Weekly | `AMENDMENT_DRAFT.md` | LOW → apply direct, HIGH → PR |
| Fleet | Monthly (day 1) | `FLEET_AMENDMENT_DRAFT.md` + playbook branch | Always PR + master approval |

## Amendment workflow

```
learn (capture) → learnings.md + Qdrant
      ↓
review (weekly) → AMENDMENT_DRAFT.md
      ↓
LOW-risk?  → apply directly + commit
HIGH-risk? → PR to machine-machine/fleet-playbook + notify master
      ↓
fleet-review (monthly) → FLEET_AMENDMENT_DRAFT.md → playbook PR
```

## Playbook integration

§11 Skill Evolution Loop feeds into this skill.
§12 Meta-Agent Layer uses fleet-review as its monthly check-in.
§9 Amendment process is the PR workflow triggered by fleet-review.
