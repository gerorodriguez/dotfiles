---
name: deploy-to-dev
description: Automates the full deploy-to-dev workflow: commit staged/unstaged changes, push to current branch, then merge that branch into the deploy target (beta-release or test, whichever exists). Use when user says "deploy to dev", "deploy a dev", "mandá a dev", "subí a dev", "commit y deploy", or similar.
---

# Deploy to Dev

## Overview

This skill automates the repetitive workflow of committing, pushing, and merging into the dev deploy branch.

**Full flow:**
1. Commit all local changes (staged + unstaged) to the current branch
2. Push the current branch to origin
3. Detect which deploy branch exists: `beta-release` or `test`
4. Merge the current branch into the deploy branch
5. Push the deploy branch

---

## Required Workflow

**Follow these steps in order. Do not skip steps.**

### Step 1: Detect context

Run these in parallel:

```bash
git status
git log --oneline -3
git branch -r | grep -E "beta-release|test"
```

- Identify the current branch
- Identify what files are modified (to write a meaningful commit message)
- Identify which deploy branch exists (`beta-release` takes priority over `test`)

### Step 2: Commit

Stage all modified tracked files and commit:

```bash
git add <modified files>   # prefer specific files over git add -A
git commit -m "<message>"
```

**Commit message rules:**
- Use conventional commits format: `fix(scope):`, `feat(scope):`, `chore(scope):`, etc.
- Infer scope and description from the changed files and the conversation context
- Do NOT add `Co-Authored-By` trailers — commits should be authored only by the user
- Use HEREDOC to avoid quoting issues

### Step 3: Push current branch

```bash
git push origin <current-branch>
```

### Step 4: Merge into deploy branch

```bash
git fetch origin <deploy-branch>
git checkout <deploy-branch>
git pull origin <deploy-branch>
git merge <current-branch> --no-ff -m "Merge branch '<current-branch>' into <deploy-branch>"
git push origin <deploy-branch>
git checkout <current-branch>
```

**Deploy branch priority:**
- If `origin/beta-release` exists → use `beta-release`
- Else if `origin/test` exists → use `test`
- If neither exists → stop and ask the user which branch to use

### Step 5: Report

Tell the user:
- ✅ Commit hash and message
- ✅ Push to current branch confirmed
- ✅ Merged into `<deploy-branch>` and pushed
- If there were merge conflicts → describe them and ask for guidance

---

## Rules

- **Never force-push** to any branch
- **Never skip the merge conflict check** — if `git merge` fails, stop and report to the user
- **Never commit** `.env`, credentials, or secrets
- **Always return to the original branch** after merging into the deploy branch
- If there are no changes to commit (clean working tree), skip steps 2-3 and only do the merge
- If the user explicitly provides a commit message, use it verbatim

## Example invocations

- "deploy a dev" → run full flow
- "commit esto y mandalo a dev" → run full flow
- "subí el fix a beta" → run full flow targeting beta-release
- "deploy to dev, el mensaje es 'fix: adjust datepicker holidays'" → use that exact message

## Error handling

| Situation | Action |
|---|---|
| Merge conflict | Stop, show conflicting files, ask user how to proceed |
| Neither beta-release nor test exists | Ask user which branch to use |
| Push rejected (non-fast-forward) | Show error, do NOT force-push, ask user |
| Nothing to commit | Skip commit/push, only merge current branch tip into deploy branch |
