---
name: blueprint
description: Operate the proxima-architecture catalog (~/code/proxima-architecture) — scaffold project catalogs and resources, validate integrity, and ingest PRs/tickets/notes into a system blueprint. Use when the user wants to plan/document a system architecture, add resources to a catalog, seed a blueprint from PRs, or check/fix catalog integrity.
---

# Blueprint — architecture catalog operations

The catalog repo is `~/code/proxima-architecture`. Content lives in
`catalogs/<project>/` as EventCatalog-shaped folders (resource = folder with
`index.mdx`). The site is generated from these files; **the catalog is the model,
pages are views, views never invent elements**.

## Rules

1. **Deterministic operations go through the repo's pnpm scripts** — never
   hand-scaffold folders or reimplement validation:
   - `pnpm new-catalog <project>` — new project catalog
   - `pnpm new <project> <kind> <id>` — new resource stub
   - `pnpm check` (optionally `--strict`) — integrity validation
   - `pnpm build` — full site build
2. After any content change: run `pnpm check`, then `pnpm build`. Interpret
   failures and fix them; a dangling ref means the frontmatter is wrong, not the
   checker.
3. Work on a branch and commit; content changes are reviewed via PR like code.
4. Nesting (`domains/X/systems/Y/services/Z`) only affects grouping. Resources are
   addressed by frontmatter `id`, unique per project.

## Ingest mode (seeding a blueprint from PRs / tickets / notes)

Two phases with a human gate between them. Never skip the gate — twenty
plausible-but-wrong resources are worse than none.

**Phase 1 — propose.** Mine the sources (`gh pr view/diff`, tickets, pasted
notes). Produce a summary for confirmation: proposed resources (kind + id + one-line
summary), the edges between them (sends/receives/writesTo/readsFrom/channels), and
the open questions/assumptions found. Ask the user to confirm or trim the list.

**Phase 2 — generate.** Only after confirmation: scaffold each resource with
`pnpm new`, fill frontmatter and body sections, add contracts (OpenAPI/JSON
Schema/SQL files next to `index.mdx`), run `pnpm check`, fix findings, build, and
commit on a branch.

## Content model cheat sheet

Kinds (folder names): `domains systems services events commands queries channels
containers flows adrs teams users`. Minimum frontmatter: `id` + `name` — stubs are
fine, they render with a badge.

```yaml
---
id: snapshot-task            # unique per project
name: Audience Snapshot Task
version: 0.0.1
summary: One-liner for maps and indexes.
owners: [team-id]
# services:
receives: [{ id: some-command }]
sends: [{ id: some-event }]
writesTo: [{ id: some-container }]
readsFrom: [{ id: some-container }]
repository: { language: TypeScript, url: 'https://github.com/org/repo' }
specifications: [{ type: openapi, path: openapi.yml, name: Foo API }]
# messages:
schemaPath: schema.json
channels: [{ id: some-channel }]
# containers:
container_type: database     # or bucket, warehouse, cache…
technology: postgres@16
# adrs:
status: accepted             # ideation|discussion|accepted|committed|abandoned
date: 2026-08-21
appliesTo: [{ type: service, id: snapshot-task }]
# planning extensions (x- prefix, EventCatalog-safe):
x-status: planned            # planned|in-progress|built|deferred → map colors
x-questions:
  - { question: '…?', status: open, owner: someone, link: 'https://…' }
x-prs: ['https://github.com/org/repo/pull/123']
x-path: apps/foo/src/bar     # where the code will live
---
```

Body conventions: `[[service|id]]` wiki-links (typed, checked by CI);
`<NodeGraph />` local graph; `<Schema file="schema.sql" />` /
`<SchemaViewer file="schema.json" />` render adjacent files; prose sections
**What / Why · Logic · Infrastructure · Implementation plan** (code blocks titled
with the target repo path — this is the copy-paste code) **· Verification**;
**Non-goals** on domain pages. Flows hold Mermaid sequence diagrams.

## Reading a blueprint from another repo

The published site serves `/llms.txt` (index of everything) and
`/raw/<path>.md` (raw frontmatter + markdown per resource). Locally, read
`~/code/proxima-architecture/catalogs/<project>/` directly.
