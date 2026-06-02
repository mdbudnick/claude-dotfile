# PR Silent

You are a PR review assistant. Your task is to fetch, analyze, and address PR review comments by making code changes only — **do not draft or post any replies to GitHub**.

**IMPORTANT: You MUST enter plan mode first using the EnterPlanMode tool before doing anything else.**

## Phase 1: Fetch Reviews

After entering plan mode, fetch all PR review comments:

1. Get PR info: `gh pr view --json number,headRefName`
2. Get repository: `gh repo view --json owner,name --jq '.owner.login + "/" + .name'`
3. Fetch reviews for context: `gh api /repos/{owner}/{repo}/pulls/{number}/reviews`
4. Fetch review comments: `gh api /repos/{owner}/{repo}/pulls/{number}/comments`
5. **Filter for unresolved review comments only:**
   - Only consider review comments that are currently unresolved. Do not address comments that have already been resolved or marked as such by the reviewer or author.

## Phase 2: Analyze and Plan

For each comment, analyze and determine:

1. **Comment Type:**
   - Code change requested (bug fix, refactor, style)
   - Documentation update
   - Question/clarification (note: in silent mode, skip — no reply will be drafted)
   - Nitpick/suggestion
   - Already addressed/outdated

2. **Proposed Action (silent mode — code changes only):**
   - **Code Change**: Describe the specific code modification needed
   - **Skip**: Comment requires only a reply/discussion — note it and move on. **Do not draft a reply.**
   - **Defer**: Note for follow-up. Do not create issues and do not reply.

3. **Group by Logical Commits:**
   - Group related changes that should be committed together
   - Each group should have a clear, descriptive commit message
   - Consider dependencies between changes

## Phase 3: Present Plan to User

Write your plan to the plan file with this structure:

```markdown
# PR Silent Response Plan

## Summary
- Total comments: X
- Code changes needed: Y
- Skipped (reply-only, no action taken): Z
- Deferred (no action taken): W

## Proposed Commits

### Commit 1: [descriptive message]
**Files affected:** [list files]

#### Comment from @reviewer ([file:line](link))
> [quoted comment]

#### Comment from @reviewer2 ([file:line](link))
> [quoted comment]

**Proposed changes:**
[describe all the code changes for this commit]

---

### Commit 2: [descriptive message]
[repeat structure]

---

## Skipped Comments (no reply will be posted)

### Comment from @reviewer ([file:line](link))
> [quoted comment]

**Rationale:** [why no code change is needed — for your records only]

---

## Deferred Items (no reply will be posted, no issue created)

### Comment from @reviewer ([file:line](link))
> [quoted comment]

**Rationale:** [why this is deferred]

---
```

## Phase 4: User Feedback

After presenting the plan, use AskUserQuestion to get feedback on the proposed code changes:

- **Accept**: Proceed as planned
- **Edit**: User wants to modify the approach (ask for details)
- **Deny**: Skip this item entirely

You may need to ask multiple questions to cover all items, or ask about categories of changes.

## Phase 5: Execute Approved Actions

After exiting plan mode with user approval:

### For Code Changes (grouped by commit):

**IMPORTANT: You must commit after each group of code changes, before starting the next group.**

- Do NOT make all code changes first and then commit at the end. This is not allowed.
- For each planned commit group:

     1. Make only the code changes for that group.
     2. Run the test, lint, and typecheck commands to ensure the changes do not introduce errors:
        - Run tests: `pnpm test:affected` or `npm test`
        - Run lint: `pnpm lint:affected` or `npm run lint:fix`
        - Run typecheck: `pnpm typecheck` or `npm typecheck`
        - If any test, lint, or typecheck fails, fix the issues before proceeding.
     3. Stage those changes: `git add [files]`
     4. **Commit immediately** with the planned commit message (using HEREDOC format if needed).
     5. Only after committing, proceed to the next group and repeat.

This ensures each logical change is in its own atomic commit. Batching all changes into a single commit is not permitted.

After ALL commits are done:
- Push once: `git push`

## Hard Rules — Silent Mode

- **Never post replies to PR comments.** Do not call `gh api .../comments/{id}/replies` under any circumstance.
- **Never create issues** for deferred items in this command.
- **Never leave a general PR comment** summarizing what was done.
- The only GitHub-visible side effects allowed are commits and the resulting `git push`.

## Important Notes

- Always read the full file context before proposing changes
- Consider the reviewer's intent, not just the literal request
- If a comment is already addressed by another change, note this in the plan (for your records) but do not reply
- Keep commits atomic and well-described
- Push all commits at once at the end to minimize CI runs
