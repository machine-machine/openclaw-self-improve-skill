#!/usr/bin/env bash
# self-improve.sh — Reactive + proactive self-improvement for m2 and the M2O fleet
#
# Memory stack:
#   m2-memory  — Qdrant + BGE-M3, M4 routing (STANDARD/DEEP/SYNTHESIS)
#                → best for retrieval-focused queries with known target
#   rlm-memory — Recursive Language Model, Cerebras multi-hop
#                → best for open-ended reasoning ("what patterns are we missing?")
#   Both are used — they complement each other.
#
# Commands:
#   learn <desc> [--correction|--failure|--insight] [--fix <fix>]
#   observe <desc> [--agent <name>]   — park a fleet-wide retro observation
#   recall <query>                    — semantic search via m2-memory
#   review                            — weekly: synthesize → AMENDMENT_DRAFT.md
#   fleet-review                      — monthly: RLM+m2-memory synthesis → playbook PR
#   status                            — pending counts + memory stats
#   retro                             — show all parked fleet observations

set -euo pipefail

WORKSPACE="${WORKSPACE:-/home/developer/.openclaw/workspace}"
LEARNINGS_FILE="$WORKSPACE/memory/learnings.md"
RETRO_FILE="$WORKSPACE/memory/fleet-retro.md"
AMENDMENT_DRAFT="$WORKSPACE/docs/AMENDMENT_DRAFT.md"
FLEET_DRAFT="$WORKSPACE/docs/FLEET_AMENDMENT_DRAFT.md"
PLAYBOOK_REPO="$WORKSPACE/projects/fleet-playbook"
MEMORY_SH="${MEMORY_SH:-$HOME/.openclaw/skills/m2-memory/memory.sh}"
RLM_SH="${RLM_SH:-$HOME/.openclaw/skills/rlm-memory/rlm.sh}"
AGENT_ID="${AGENT_ID:-m2}"

# ─── helpers ────────────────────────────────────────────────────────────────

ts()    { date -u '+%Y-%m-%d %H:%M UTC'; }
date_s(){ date -u '+%Y-%m-%d'; }

has_memory() { [ -f "$MEMORY_SH" ]; }
has_rlm()    { [ -f "$RLM_SH" ]; }

memory_store() {
    local content="$1"; shift
    has_memory && "$MEMORY_SH" store "$content" "$@" 2>/dev/null || true
}

memory_search() {
    local query="$1"; shift
    if has_memory; then
        "$MEMORY_SH" search "$query" "$@" 2>/dev/null || echo "(m2-memory unavailable)"
    else
        echo "(m2-memory not installed)"
    fi
}

rlm_query() {
    local query="$1"; shift
    if has_rlm; then
        "$RLM_SH" "$query" "$@" 2>/dev/null || echo "(RLM unavailable)"
    else
        echo "(rlm-memory not installed)"
    fi
}

ensure_file() {
    local file="$1" header="$2"
    if [ ! -f "$file" ]; then
        mkdir -p "$(dirname "$file")"
        printf "%s\n" "$header" > "$file"
    fi
}

ensure_learnings() {
    ensure_file "$LEARNINGS_FILE" \
"# Learnings Log

Captured corrections, failures, and insights. Also stored in Qdrant for semantic recall.

| Date | Type | Agent | Learning | Proposed Fix | Applied |
|------|------|-------|----------|--------------|---------|"
}

ensure_retro() {
    ensure_file "$RETRO_FILE" \
"# Fleet Retro Observations

Parked by any agent at any time. Fed into monthly fleet-review.
Format: one observation per line → synthesized at month-end into playbook amendments.

| Date | Agent | Observation | Category |
|------|-------|-------------|----------|"
}

# ─── commands ───────────────────────────────────────────────────────────────

cmd_learn() {
    local msg="${1:-}"
    local type="insight"
    local proposed_fix="-"

    shift || true
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --correction) type="correction" ;;
            --failure)    type="failure" ;;
            --insight)    type="insight" ;;
            --fix)        shift; proposed_fix="${1:-}" ;;
        esac
        shift || true
    done

    [ -z "$msg" ] && { echo "Usage: self-improve.sh learn <description> [--correction|--failure|--insight] [--fix <fix>]"; exit 1; }

    ensure_learnings

    # 1. Markdown log (audit trail)
    echo "| $(ts) | $type | $AGENT_ID | $msg | $proposed_fix | ☐ |" >> "$LEARNINGS_FILE"

    # 2. Vector memory — failures/corrections score highest importance
    local importance=0.70
    [ "$type" = "failure" ]    && importance=0.85
    [ "$type" = "correction" ] && importance=0.90

    local mem_content="[$type] $msg"
    [ "$proposed_fix" != "-" ] && mem_content+=" → Fix: $proposed_fix"

    memory_store "$mem_content" \
        --importance "$importance" \
        --entities "learning,$type,self-improve,$AGENT_ID" \
        --memory-type semantic

    echo "✅ Captured ($type, importance $importance): $msg"
    [ "$proposed_fix" != "-" ] && echo "   Fix: $proposed_fix"
}

cmd_observe() {
    # Park a fleet-wide retro observation — lower stakes than a learning,
    # but accumulates month-over-month for the group review
    local msg="${1:-}"
    local agent="$AGENT_ID"
    local category="process"

    shift || true
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --agent)    shift; agent="${1:-}" ;;
            --category) shift; category="${1:-}" ;;
            --infra)    category="infra" ;;
            --comms)    category="comms" ;;
            --workflow) category="workflow" ;;
            --tooling)  category="tooling" ;;
        esac
        shift || true
    done

    [ -z "$msg" ] && { echo "Usage: self-improve.sh observe <observation> [--agent <name>] [--infra|--comms|--workflow|--tooling]"; exit 1; }

    ensure_retro

    # 1. Fleet retro file
    echo "| $(ts) | $agent | $msg | $category |" >> "$RETRO_FILE"

    # 2. Store in vector memory with retro tag (lower importance — fleet-level signal)
    memory_store "[$category retro] $msg" \
        --importance 0.65 \
        --entities "retro,fleet-observation,$category,$agent" \
        --memory-type semantic

    echo "📌 Observation parked ($category): $msg"
}

cmd_recall() {
    local query="${1:-corrections failures lessons}"
    echo "🔍 Semantic recall: \"$query\""
    echo ""
    memory_search "$query" \
        --limit 10 \
        --routing-strategy standard \
        --filter-entities "learning" 2>/dev/null \
    || grep -i "${query// /\\|}" "$LEARNINGS_FILE" 2>/dev/null \
    || echo "No results"
}

cmd_retro() {
    ensure_retro
    local count
    count=$(grep -c '|' "$RETRO_FILE" 2>/dev/null || echo 0)
    echo "📌 Fleet retro observations: $((count - 5)) parked"
    echo ""
    grep -v '^#\|^|\s*Date\|^$' "$RETRO_FILE" | tail -20
}

cmd_review() {
    ensure_learnings

    local count
    count=$(grep -c '☐' "$LEARNINGS_FILE" 2>/dev/null || echo 0)

    [ "$count" -eq 0 ] && { echo "No unreviewed learnings ✓"; return 0; }

    echo "📋 Reviewing $count learnings..."

    # m2-memory: retrieval-focused — find related past patterns
    local mem_context=""
    if has_memory; then
        echo "🧠 m2-memory: retrieving related patterns (DEEP)..."
        mem_context=$(memory_search "recurring failures corrections agent improvements" \
            --limit 15 --routing-strategy deep --filter-entities "learning" 2>/dev/null || echo "")
    fi

    local pending
    pending=$(grep '☐' "$LEARNINGS_FILE" 2>/dev/null || echo "")

    mkdir -p "$(dirname "$AMENDMENT_DRAFT")"
    cat > "$AMENDMENT_DRAFT" << DRAFT
# Amendment Draft — $(ts)
Agent: $AGENT_ID | Unreviewed: $count

## Pending Learnings
$pending

## Related Patterns (m2-memory DEEP)
$mem_context

## Proposed Amendments

### 🔴 Failures → Script/Dockerfile fixes (LOW risk — apply directly)
- [ ] TODO

### 🟡 Corrections → AGENTS.md / SOUL.md / skill rule updates
- [ ] TODO (LOW risk = wording; HIGH risk = behavior → PR)

### 🟢 Insights → HEARTBEAT.md / Playbook process additions
- [ ] TODO

---
Apply checklist:
- [ ] LOW-risk: apply + commit
- [ ] HIGH-risk: open PR + notify master
- [ ] Mark ☐ → ✅ in learnings.md
- [ ] Update heartbeat-state.json → lastSelfReview: $(date +%s)
DRAFT

    echo "📝 Draft: $AMENDMENT_DRAFT"
}

cmd_fleet_review() {
    echo "🌐 Fleet group review — $(ts)"

    # ── 1. Collect per-agent learnings ──────────────────────────────────────
    local fleet_section=""
    local total_pending=0

    for agent_home in /opt/m2o/*/home; do
        [ -d "$agent_home" ] || continue
        local agent_name
        agent_name=$(basename "$(dirname "$agent_home")")
        local agent_learnings="$agent_home/home/developer/.openclaw/workspace/memory/learnings.md"
        local agent_retro="$agent_home/home/developer/.openclaw/workspace/memory/fleet-retro.md"

        local pending=0
        [ -f "$agent_learnings" ] && pending=$(grep -c '☐' "$agent_learnings" 2>/dev/null || echo 0)
        total_pending=$((total_pending + pending))

        fleet_section+="### $agent_name ($pending pending learnings)\n"
        if [ "$pending" -gt 0 ] && [ -f "$agent_learnings" ]; then
            fleet_section+="$(grep '☐' "$agent_learnings" | head -5)\n"
        fi
        if [ -f "$agent_retro" ]; then
            local retro_count
            retro_count=$(grep -c '|' "$agent_retro" 2>/dev/null || echo 5)
            fleet_section+="Retro observations: $((retro_count - 5))\n"
            fleet_section+="$(grep -v '^#\|^|\s*Date\|^$' "$agent_retro" | tail -3)\n"
        fi
        fleet_section+="\n"
    done

    ensure_learnings
    ensure_retro
    local m2_pending
    m2_pending=$(grep -c '☐' "$LEARNINGS_FILE" 2>/dev/null || echo 0)
    local m2_retro_count
    m2_retro_count=$(grep -c '|' "$RETRO_FILE" 2>/dev/null || echo 5)

    # ── 2. m2-memory SYNTHESIS — retrieval-focused cross-agent patterns ──────
    local synthesis_context=""
    if has_memory; then
        echo "🧠 m2-memory: SYNTHESIS routing for cross-agent patterns..."
        synthesis_context=$(memory_search \
            "fleet agent recurring problems infrastructure patterns tooling" \
            --limit 20 --routing-strategy synthesis \
            --filter-entities "learning,retro" 2>/dev/null || echo "(unavailable)")
    fi

    # ── 3. RLM — open-ended iterative reasoning ──────────────────────────────
    local rlm_insights=""
    if has_rlm; then
        echo "🔁 RLM: open-ended fleet reasoning (depth 3)..."
        rlm_insights=$(rlm_query \
            "Based on our fleet agent learnings, corrections, and retro observations, what systemic patterns or blind spots should we address in the fleet playbook? Focus on recurring infrastructure issues, workflow gaps, and tooling improvements." \
            --depth 3 2>/dev/null || echo "(RLM unavailable)")
    fi

    # ── 4. Write fleet draft ─────────────────────────────────────────────────
    mkdir -p "$(dirname "$FLEET_DRAFT")"
    cat > "$FLEET_DRAFT" << DRAFT
# Fleet Amendment Draft — $(ts)
m2 pending: $m2_pending | Fleet pending: $total_pending | Retro items: $((m2_retro_count - 5))

---

## m2 (orchestrator) — $m2_pending pending learnings

$(grep '☐' "$LEARNINGS_FILE" 2>/dev/null || echo "*none*")

### m2 retro observations
$(grep -v '^#\|^|\s*Date\|^$' "$RETRO_FILE" 2>/dev/null || echo "*none*")

---

## Fleet Agents

$fleet_section

---

## m2-memory SYNTHESIS (cross-agent retrieval patterns)

$synthesis_context

---

## RLM Analysis (open-ended fleet reasoning)

$rlm_insights

---

## Proposed Playbook Amendments

For each pattern in 2+ agents or flagged by RLM:

### § Additions
- [ ] TODO

### § Corrections / Deprecations
- [ ] TODO

### New Skills Needed
- [ ] TODO

---

## Process
1. Review patterns above
2. Edit machine-machine/fleet-playbook → branch amendment/$(date_s)
3. Open PR → Telegram inline button for master approval
4. On merge → propagate to all agent AGENTS.md

*$(ts)*
DRAFT

    echo "📋 Fleet draft: $FLEET_DRAFT"

    # Create amendment branch if playbook repo exists
    if [ -d "$PLAYBOOK_REPO/.git" ]; then
        local branch="amendment/$(date_s)"
        cd "$PLAYBOOK_REPO"
        git checkout -b "$branch" 2>/dev/null || git checkout "$branch"
        cp "$FLEET_DRAFT" "$PLAYBOOK_REPO/pending-$(date_s).md"
        git add -A && git commit -m "fleet-review: $(date_s) — $m2_pending m2 + $total_pending fleet pending" 2>/dev/null || true
        echo "🌿 Branch: $branch"
    fi
}

cmd_status() {
    ensure_learnings; ensure_retro
    local total pending applied retro_count
    total=$(grep -c '|' "$LEARNINGS_FILE" 2>/dev/null || echo 0)
    pending=$(grep -c '☐' "$LEARNINGS_FILE" 2>/dev/null || echo 0)
    applied=$(grep -c '✅' "$LEARNINGS_FILE" 2>/dev/null || echo 0)
    retro_count=$(grep -c '|' "$RETRO_FILE" 2>/dev/null || echo 5)

    echo "📊 $AGENT_ID learnings: $total total | $pending pending | $applied applied"
    echo "📌 Fleet retro observations: $((retro_count - 5)) parked"
    has_memory && echo "🧠 m2-memory: $(\"$MEMORY_SH\" count --filter-entities 'learning' 2>/dev/null || echo '?') learning entries in Qdrant"
    has_rlm    && echo "🔁 RLM: available (rlm-memory skill)"

    if [ "$pending" -gt 0 ]; then
        echo ""
        echo "Recent pending learnings:"
        grep '☐' "$LEARNINGS_FILE" | tail -3
    fi
}

# ─── dispatch ───────────────────────────────────────────────────────────────

CMD="${1:-status}"
shift || true

case "$CMD" in
    learn)        cmd_learn "$@" ;;
    observe)      cmd_observe "$@" ;;
    recall)       cmd_recall "$@" ;;
    retro)        cmd_retro ;;
    review)       cmd_review ;;
    fleet-review) cmd_fleet_review ;;
    status)       cmd_status ;;
    *)
        echo "Usage: self-improve.sh <command>"
        echo "  learn <desc> [--correction|--failure|--insight] [--fix <fix>]"
        echo "  observe <desc> [--infra|--comms|--workflow|--tooling] [--agent <name>]"
        echo "  recall <query>     — m2-memory semantic search of learnings"
        echo "  retro              — show all parked fleet observations"
        echo "  review             — weekly: m2-memory DEEP → AMENDMENT_DRAFT.md"
        echo "  fleet-review       — monthly: m2-memory SYNTHESIS + RLM → playbook PR"
        echo "  status             — counts + memory stack status"
        exit 1
        ;;
esac
