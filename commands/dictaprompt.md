# Dictaprompt

Turn rambling dictation into a professional, XML-tagged PRD prompt.

Take an unstructured brain-dump — typed or dictated, disorganized, repetitive, thinking-out-loud — and translate it into a well-formed product requirements document, wrapped as a reusable instructional prompt.

This is **not** a straight a → b transcription. Spend tokens in the middle: investigate the situation, surface blind spots, and resolve ambiguity before writing a single requirement. The output is a **high-level, professional PRD** — it describes *what should be* and *why*, giving informed context for real thinking and research. It does **not** prescribe implementation details (no code, no file layouts, no API signatures, no tech choices unless the user made them a hard constraint).

The raw ramble is in `$ARGUMENTS`. If it's empty, ask the user to paste or dictate their ramble, then proceed.

## Process

1. **Absorb** — Read the whole ramble first. Extract intent, not phrasing. Ignore filler, false starts, and repetition. Identify: what they want, why, for whom, and any constraints they mentioned in passing.

2. **Investigate** — Don't jump to drafting. Spend real effort understanding the situation: if there's a codebase or domain to ground the request, explore it (Serena tools, `Explore` agent, prior docs/tickets); research unfamiliar concepts, comparable products, or standards the request touches. The goal is *informed* context — you should understand the landscape well enough to spot what the user hasn't considered.

3. **Structure silently** — Map what you heard onto standard PRD sections (below). Note which sections the ramble covered and which are empty, vague, or internally contradictory.

4. **Grill for blind spots** — Invoke the `grill-me` skill to interrogate the plan and close gaps. Use it to stress-test scope, assumptions, and unstated tradeoffs — not just to fill blanks. Drive out every material ambiguity and contradiction the ramble left open before drafting. Batch discrete choices via `AskUserQuestion`. Don't re-ask anything the ramble or your investigation already answered; a rich ramble may need only one focused round.

5. **Draft the PRD** — Fill every section at a *product* altitude. Where the user genuinely doesn't know, write `TBD — [what needs deciding]` rather than inventing. Keep requirements atomic, testable, numbered, and free of implementation prescription.

6. **Emit the prompt** — Output the final artifact in the format below and write it to a file when the user wants to keep it (default: `./<slug>-prd.md`).

## PRD Sections

Follow well-known conventions (roughly IEEE 830 / modern product-spec practice):

- **Overview** — One-paragraph summary: what and why.
- **Problem Statement** — The pain, the current state, who feels it.
- **Goals** — Measurable objectives.
- **Non-Goals** — Explicitly out of scope (prevents scope creep).
- **Users & Personas** — Who uses this and their context.
- **User Stories** — `As a <role>, I want <capability>, so that <benefit>.`
- **Functional Requirements** — Numbered `FR-1`, `FR-2`… Each atomic and testable.
- **Non-Functional Requirements** — Numbered `NFR-1`… Performance, security, accessibility, scale.
- **Acceptance Criteria** — Given/When/Then, tied to requirements.
- **Constraints & Assumptions** — Stack, dependencies, deadlines, compliance, known unknowns.
- **Open Questions** — Unresolved decisions with owners if known.
- **Success Metrics** — How we'll know it worked.

## Output Format

Emit a single fenced block containing an XML-tagged, markdown-body instructional prompt:

```xml
<prompt>
  <role>You are a senior engineer implementing the spec below.</role>

  <context>
    [1-2 sentences of background so the prompt stands alone.]
  </context>

  <prd title="[Feature name]" version="0.1" date="[YYYY-MM-DD]">

## Overview
[...]

## Problem Statement
[...]

## Goals
- [...]

## Non-Goals
- [...]

## Users & Personas
[...]

## User Stories
- As a [role], I want [capability], so that [benefit].

## Functional Requirements
- **FR-1:** [...]
- **FR-2:** [...]

## Non-Functional Requirements
- **NFR-1:** [...]

## Acceptance Criteria
- **AC-1 (FR-1):** Given [...], when [...], then [...].

## Constraints & Assumptions
- [...]

## Open Questions
- [...]

## Success Metrics
- [...]

  </prd>

  <instructions>
    [What the reader should do with this PRD: implement, plan, review, etc.
    Reference requirements by ID.]
  </instructions>
</prompt>
```

## Rules

- Never go straight from ramble to PRD. Investigate and grill first — the value is in the thinking between a and b.
- Stay at product altitude: *what* should be true and *why*, not *how* to build it. No code, schemas, file structures, or tech-stack decisions unless the user set them as hard constraints.
- Translate intent faithfully — never invent requirements the user didn't imply. Gaps become `TBD` or Open Questions, not fabrication.
- Use `grill-me` to expose blind spots and contradictions, not just to fill blanks. Then interview minimally — a rich ramble may need no further rounds.
- Requirements must be atomic, numbered, and testable — no compound "and/or" requirements.
- Prefer the user's own domain terms over generic PRD boilerplate.
- Keep the XML well-formed: tags balanced, attributes quoted, markdown body inside `<prd>`.
- After emitting, offer in one line to hand off to `/plan-feature` or `to-issues` for the implementation-detail layer.
