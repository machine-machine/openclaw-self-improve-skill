---
name: self-improve
description: >
  Continuous self-improvement for m2 and the fleet. Two modes:
  (1) REACTIVE — capture corrections, failures, and lessons the moment they happen.
  (2) PROACTIVE — weekly review that synthesizes patterns and proposes amendments
  to AGENTS.md, SOUL.md, PLAYBOOK, or skills via git PR.

  WHEN TO USE:
  - User corrects you → learn immediately
  - A command or tool fails unexpectedly → log the pattern
  - Heartbeat or cron fires weekly review → synthesize + propose
  - Fleet-level monthly review → aggregate across agents, open playbook PR

  DO NOT USE:
  - For one-off notes (use daily memory file instead)
  - For secrets or credentials

requires:
  bins: [bash, python3, git]
---

# self-improve skill

## Quick start

```bash
SKILL=~/.openclaw/skills/self-improve

# Capture a learning right now
$SKILL/self-improve.sh learn "Always use nc -z not ss for port checks (ss missing in agent images)"

# Capture a correction from the user
$SKILL/self-improve.sh learn "Renamed compose service to {name}-desktop for stable DNS" --correction

# Capture a failure pattern  
$SKILL/self-improve.sh learn "generate-openclaw-config.js emits meta.* keys that fail config validation" --failure

# Weekly review: synthesize learnings → propose amendments
$SKILL/self-improve.sh review

# Fleet group review: aggregate, open playbook PR
$SKILL/self-improve.sh fleet-review
```

## Learning file

Learnings accumulate in `~/.openclaw/workspace/memory/learnings.md`.
Each entry: timestamp, type (correction|failure|insight), description, proposed fix.

## Review cadence

| Scope | Cadence | Output |
|-------|---------|--------|
| Single agent | Weekly (HEARTBEAT.md §8 or cron) | Amendments to AGENTS.md / SOUL.md / skills |
| Fleet | Monthly (m2 orchestrates) | PR to machine-machine/fleet-playbook |

## Amendment workflow

1. `self-improve.sh review` → synthesizes learnings → writes `docs/AMENDMENT_DRAFT.md`
2. m2 reads draft → decides what to apply immediately vs gate on master
3. Low-risk (wording, style) → apply directly + commit
4. High-risk (new capability, removes safeguard) → open PR + notify master
