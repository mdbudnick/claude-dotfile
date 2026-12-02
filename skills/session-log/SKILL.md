---
name: session-log
description: Keep and search the per-session work log under ~/code/claude-dotfile/sessions. Use when a session-start message names a session log file, or when the user wants to find, list, or resume a past Claude session.
---

# Session log

Every session has one log file:

```
~/code/claude-dotfile/sessions/<cwd relative to ~>/<session-uuid>.md
```

The exact path and the append command arrive in a `<session_log>` block at session start.

## Writing

Append one line each time a chunk of work is finished: a fix landed, a PR or ticket was created, a decision was made, an investigation reached its conclusion.

```
node <append-session-log.mjs> '<log path>' 'Fixed null brand tag crash in creative brief export, PR 571'
```

- One sentence, past tense, about 15 words.
- Include what someone would grep for: story ref, PR number, branch, feature or file name.
- No quotes or backticks in the text; it is a single-quoted shell argument.
- Skip questions, trivial turns, and work still in flux.
- Main session only. Subagents never write; fold their work into your own line.

## Finding a session

```
grep -ril '<term>' ~/code/claude-dotfile/sessions
```

The path under `sessions/` is the directory the session ran in; the filename without `.md` is the id:

```
cd ~/<that directory> && claude --resume <uuid>
```
