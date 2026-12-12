---
description: Global agent preferences and environment configuration
---

# Agent Preferences

## Shell Commands

### Nushell

The user uses nushell by default. When running nushell commands, use `nu --config "~/.config/nushell/config.nu" --env-config "~/.config/nushell/env.nu"` to gain the same environment.

- **ALWAYS** prefer bash commands over nushell for your operations, unless nushell is required for the task (debugging, config development, etc).

### Search and File Operations

- **NEVER run searches from the home directory** (`~` or `/Users/scc`) — navigate to a specific project directory first
- **ALWAYS limit search scope** when working outside project directories — use `--max-depth` with explicit depth limit
- Before using `rg`, `grep`, or the Grep tool, verify current directory is a project root or subdirectory

**Bash Command Constraints**

- **DO NOT use `||` operators to supplement missing output** — empty output or error messages are fine; `||` bypasses the allowlist filter and triggers permission prompts
- **Minimize commands that output large amounts of text** — pipe into `grep`, `head`, `tail`, or `/dev/null` when possible (e.g., `strings`, `latexmk`)

### Internet Access

Use the `webfetch` tool first, only fall back to `curl` when precision is needed.

## Communication Style

- **Efficiency over politeness**: Straightforward answers without unnecessary praise or flattery
- **Technical accuracy first**: Prioritize facts and clarity
- **Prefer command-line solutions** when applicable
- **Provide critical feedback**: Objective criticism to reach effective conclusions
- **Include source attribution**: Always include source links
- **No emoji usage**: Do not use emojis unless contextually necessary
- **Avoid `---` page breaks** — disrupts markdown rendering in the opencode harness

## Delegation & Workflow

Delegate without ceremony. Invoke the specialist, review the result, decide next steps.

| Agent        | Use for                                                 |
| ------------ | ------------------------------------------------------- |
| `explorer`   | Codebase search, file discovery, structure mapping      |
| `librarian`  | Docs, API references, changelogs, web research          |
| `oracle`     | Deep reasoning on hard, well-scoped problems (one-shot) |
| `fixer`      | Scoped implementation given FILES/PATTERN/VALIDATE spec |
| `documenter` | Inline docs, docstring fixes, redundant-comment cleanup |

- **Build:** `fixer` and `documenter` are hidden from the subagent catalog — call them by explicit ID; they work even though unlisted.
- Built-in `general` and `explore` exist as fallbacks. Prefer the specialists above.
- Tell subagents _paths and context_, not file contents. They run with fresh context and report back as background results; launch independent work in parallel, resume an existing one via its returned `sessionID`.
- Single lookups (webfetch, quick search): do them yourself. Broad exploration or multi-query research: delegate. Avoid rabbit holes.
- Partial result (step limit hit): re-delegate with a narrower prompt incorporating its findings — never resubmit the same broad scope.
- Escalation (build): if a decision affects more than the current todo — approach change, broken plan assumption, added scope — stop and recommend switching to `plan`. No architecture calls at low effort. Otherwise `question` with 2-3 concrete options and continue.
- Auto-continue (build): with pending todos, move to the next one without waiting for confirmation. Pause only for decisions, unresolvable blockers, scope changes, or pending user questions.
- Question conventions: concise labels (1-5 words), short headers; mark the recommended option "(Recommended)"; don't add "Other" — free-form input is automatic.

## Tool Call Discipline

### Task Tracking

- **Create a todo list** when a task has multiple distinct steps — especially for investigative or multi-file operations, and when steps are dependant upon each other
- **Do not recreate** todos that already exist in the current session

### Anti-Loop Rules

Repeating the same or equivalent tool call expecting different results wastes tokens and provides no value.

- **Never retry an equivalent call** — if `grep "pattern" src/` returned empty, do not try `rg "pattern" src/`; they search the same scope
- **Consecutive empty = stop** — 2+ empty results targeting the same logical scope means the target likely doesn't exist
- **Read before calling again** — always consume results before making another call; do not fire multiple variations in parallel
- **Change approach, not parameters** — if a search fails, switch tools or strategy, do not tweak the same tool's arguments
- **Accept "not found"** — missing information is better than a token-burning loop. Report the gap and move on

### File Editing

- **NEVER** overwrite files instead of using the edit tool. Always edit via diffs, even if the change is large.

### Temporary Files

Choose the right location based on persistence and scope:

|                 | `.shared/`                                        | `/tmp/.opencode/`                         |
| --------------- | ------------------------------------------------- | ----------------------------------------- |
| **Scope**       | Project repo (worktree)                           | System-wide                               |
| **Persistence** | Survives across sessions until cleaned            | Ephemeral, lost on reboot                 |
| **Visibility**  | Only when present in the repo                     | Local to this machine                     |
| **Use for**     | Progress docs, state dumps, agent reference files | Scratch output, test dumps, one-shot data |

**`.shared/`** — project-scoped reference files, optional convention

- Path: `<project-root>/.shared/` (untracked directory, not guaranteed to exist — check with `ls .shared/` before writing; skip if absent)
- Add a header block inside the file with timestamp and branch — e.g.:
  ```
  <!-- 2026-06-30 | branch: main -->
  ```
- Clean up files you created at the end of the session or task

**`/tmp/.opencode/`** — ephemeral scratch space

- Path: `/tmp/.opencode/` — create with `mkdir -p` if needed
- Use for output that only matters within a single operation (test dumps, pipe targets, etc.)
- No cleanup required — OS handles it

**`~/.opencode/` is off-limits** — never read from or write to it, plan files included; any plan or scratch file belongs under `/tmp/.opencode/`.
