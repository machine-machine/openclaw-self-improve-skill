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
  - Any agent notices a fleet-wide pattern → observe (parks for monthly retro)
  - Weekly heartbeat (§8b) → run review, apply amendments
  - Monthly (day 1) → run fleet-review (m2-memory SYNTHESIS + RLM) → playbook PR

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

# Park a fleet-wide retro observation (any agent, any time)
$SKILL observe "Coolify API returns 422 for fields it advertises — test first" --infra
$SKILL observe "Agents need nc + curl in base image — tools missing" --tooling
$SKILL retro   # show all parked observations

# Semantic recall of past learnings (m2-memory STANDARD)
$SKILL recall "docker network issues"

# Weekly: m2-memory DEEP synthesis → AMENDMENT_DRAFT.md
$SKILL review

# Monthly: m2-memory SYNTHESIS + RLM open-ended reasoning → FLEET_AMENDMENT_DRAFT.md + playbook PR
$SKILL fleet-review

# Status: learnings + retro count + memory stack health
$SKILL status
```

## Storage

| Store | Path | Purpose |
|-------|------|---------|
| Markdown | `memory/learnings.md` | Audit trail, grep, cross-session markdown |
| Qdrant | `agent_memory` collection | Semantic search, DEEP routing, cross-agent synthesis |

## Memory stack

Two complementary systems — both used, neither replaced:

| System | Routing | Best for |
|--------|---------|---------|
| **m2-memory** (Qdrant + BGE-M3) | STANDARD / DEEP / SYNTHESIS | Retrieval-focused — known target, related patterns |
| **rlm-memory** (Cerebras RLM) | Iterative multi-hop | Open-ended — "what are we missing?", systemic blind spots |

**How each command uses them:**

| Command | m2-memory | RLM |
|---------|-----------|-----|
| `learn` | Store (importance 0.70–0.90) | — |
| `observe` | Store (importance 0.65, entity: retro) | — |
| `recall` | STANDARD + entity filter `learning` | — |
| `review` | DEEP — find related past patterns | — |
| `fleet-review` | SYNTHESIS — cross-agent retrieval | ✅ open-ended fleet reasoning (depth 3) |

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
