---
name: pr-descriptions
description: Write PR descriptions that a reviewer can absorb in 15 seconds. Use whenever creating or editing a PR description, or when asked to explain what a branch/diff does in a PR body.
---

# PR Descriptions

A reviewer skims. They want to know what changed and whether they can approve it. Nothing else.

## Hard limits

- **15 lines max** for the whole body. Under 10 is better.
- **One line per idea.** Never a paragraph. If two sentences are stuck together, cut one.
- **No section headers** unless the PR has a real blocker or dependency. Then one header, max.
- **No preamble.** First line states what the PR does. Not "This PR adds…", just "Adds…".

## Lead with the Shortcut story

If the branch name carries an `sc-<digits>` suffix, the story link is the first line of the body:

```
https://app.shortcut.com/proxima-ai/story/17272
```

Bare URL, nothing else on the line, no "Story:" label. The slug after the id is optional — the bare id resolves fine.

Get the id from the branch name (`sc-17272` → `17272`). If the branch has no `sc-` ref, skip this — do not invent one, do not go hunting for a story, do not add a placeholder.

## Shape

```
<shortcut link, if the branch has an sc- ref>

<One sentence: what this does.>

- <change or decision>
- <change or decision>
- <change or decision>

<Blocker, if any. One line.>
```

That's it. Most PRs need nothing more.

## Rules

**Lead with the change, not the backstory.** The reviewer can read the diff. They cannot read your reasoning, so spend the few lines you have on decisions that aren't visible in code.

**Every line lands its point.** Terse is not cryptic. A line that names a change but not what it buys you is a wasted line — the reviewer is left asking "and?". Each bullet should carry the change *and* the reason, in one sentence.

| | |
|---|---|
| Cryptic | "`publish()` now returns the posted message's `ts` (was `void`)." |
| Padded | "`publish()` previously returned `void`, which meant that callers had no way to obtain the timestamp of the message they had just posted. Since Slack requires a parent message's `ts` in order to thread a reply, this made threading impossible." |
| Right | "`publish()` returns the posted message's `ts` so callers can thread a reply off it." |

The fix for a wall of text is not fewer words per idea — it's fewer ideas. Keep the "why", cut the ideas that don't earn a line.

**One line per decision, and only decisions a reviewer might push back on.** Skip anything self-evident from the diff.

**Show, don't describe.** For user-visible output (Slack message, CLI output, API response), paste 5-8 lines of the actual thing. A sample beats three sentences of prose.

**State blockers in one line.** "Needs X published first — CI fails on install until then." Done.

**Tests get one line, or zero.** "20 formatter tests, 12 service integration tests." Never enumerate what each covers.

**Cut every one of these:**
- Restating what a file/function does when the diff shows it
- Explaining why the old code was wrong at length — one clause is plenty
- "Worth noting", "A few choices worth surfacing", "It's worth mentioning"
- Migration notes nobody asked for
- Anything you'd describe as "context"

## Open questions

If you need the author to decide something, ask it as a question at the end. One line. Not a paragraph explaining the tradeoff.

```
Zero-run workflow types are omitted rather than shown as `: 0` — want explicit zeros?
```

## Before you post

Two questions, both have to pass:

1. Would a reviewer skim this, or actually read it? If any line could be deleted without them losing something they need, delete it.
2. Does every surviving line say why it matters? If a line leaves them asking "and?", it's not done.

Compare:

**Wall of text** (real example, 12 lines of prose):
> `SlackPublisher` could post messages but never tell you which message it posted. Slack needs a parent message's `ts` to reply in its thread, and `publish()` threw that away by returning `void`. It also hand-picked five fields off the payload before calling `chat.postMessage`, so anything else a caller passed was silently dropped. That made threaded replies impossible for consumers…

**Too terse** — every line names a change, none says what it's for:
> Lets callers reply in a Slack thread.
>
> - `publish()` now returns the posted message's `ts` (was `void`).
> - `thread_ts` is accepted and forwarded.
> - `unfurl_links`/`unfurl_media` forwarded too.

**Right:**
> Lets callers reply in a Slack thread, which the daily workflows report needs so its run-count breakdown doesn't land as a second message in the channel.
>
> - `publish()` returns the posted message's `ts` so callers can thread off it. Always a string — a successful `postMessage` always carries one, so a missing ts throws instead of pushing a null check onto every caller.
> - `thread_ts` is accepted and forwarded, so a caller can post into an existing thread.
> - `unfurl_links`/`unfurl_media` forwarded too — they were being dropped, so nobody's link-preview suppression actually worked.
>
> Breaking for anyone with their own `ISlackPublisher` impl or a typed test double; nothing in-repo.
