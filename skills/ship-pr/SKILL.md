---
name: ship-pr
description: Sync the feature branch with the default branch, push, open a PR from the repo's own template, then optionally watch CI and merge. Use for "开 PR", "提个 PR", "同步主干", "把 main / testing 合进来", "ship it".
argument-hint: "[--sync-only] [--draft] [--no-merge] [--rebase|--merge]"
---

# ship-pr

Take a feature branch from "work is done" to "PR is open", and to merged when the user wants that. With `--sync-only`, or when the user only asked to bring the default branch in, do section 1 and stop without pushing.

The project's own instructions (`CLAUDE.md` / `AGENTS.md`) win over anything here: base branch, commit format, gates, merge method.

## 1. Sync

Resolve names, never assume them: `git symbolic-ref --quiet refs/remotes/origin/HEAD`, or the base branch the project names; fall back to `main`, `master`, then ask.

Stop and report, changing nothing, if you are on the base branch, the tree is dirty, or a merge / rebase / cherry-pick is in progress.

**Merge or rebase**: what the user said; else what the history shows (`git log --merges --oneline -30 | grep "Merge remote-tracking branch 'origin/<base>'"` has hits: this repo merges; none, and feature branches sit linearly on the base: it rebases); else ask. `git config pull.rebase` does not answer this: it governs pulling the same branch.

```sh
git fetch origin
git log --oneline HEAD..origin/<base>     # incoming; empty means already up to date
git merge origin/<base>                   # or: git rebase origin/<base>
```

**On conflict, stop.** Report the paths (`git diff --name-only --diff-filter=U`), what each side changed, and the two ways out (resolve and continue, or `--abort`). Don't resolve, abort, push or open a PR unasked.

After a clean sync run the project's test or gate command if one exists: a textually clean merge can still break the build.

## 2. Push

`git push -u origin HEAD`. After a rebase of an already pushed branch use `--force-with-lease`, never `--force`. A non-fast-forward rejection on a branch you did not rebase means someone else pushed: stop and report.

## 3. Open the PR

`gh pr view --json number,url,state` first; if an open PR exists, the push already updated it, so reuse it.

- **Title**: from `git log --oneline origin/<base>..HEAD`, in the style of the recent history.
- **Body**: the project's template, filled in. Look in `.github/pull_request_template.md`, then `.github/PULL_REQUEST_TEMPLATE/`, then wherever `CLAUDE.md` / `AGENTS.md` points. Keep every section and its order; write `None` where one doesn't apply; strip comments and placeholders. No template: what changed and why, plus an Ops section.
- **Language**: that of the existing PRs (`gh pr list --limit 10 --json title,body`).
- **On an sdd repo**, `docs/sdd/release/<batch>/CR-NNN-<slug>.md` is this project's template already filled in (in Chinese) while the code was written. Translate it into the body instead of re-deriving the facts, after checking its headings still match the template.

**Ops steps are not optional.** Work them out from the diff (`git diff origin/<base>...HEAD --stat`, and `--diff-filter=A --name-only`), don't ask the user to recall them. Put each into the template's matching section, or into an Ops checklist if there is none:

| Look for | Say |
|---|---|
| new env var / config key | default, what breaks if unset, production value to use |
| migration | what it does, whether it locks, whether the previous binary still runs |
| seed / backfill SQL | when to run it, whether it is idempotent. Name the file (`docs/sdd/release/<batch>/CR-NNN-<slug>.seed*.sql` on an sdd repo), don't paste the SQL |
| new dependency or external service | what to provision, credentials, network access |
| feature flag | state at deploy, who flips it |
| more than one of these | the order |

Nothing needed: write "Ops: none", so it reads as checked rather than forgotten. Never put secret values in the body.

Report the PR URL as soon as it exists.

## 4. Merge

Merge only when the user, or the project's instructions, said to merge once checks pass; otherwise ask once: "merge this when it's green?" With `--no-merge`, stop here.

- `gh pr checks <n>`. Still running: `gh pr checks <n> --watch --fail-fast` in the background, no polling loop. No checks configured: that is not "green". Use the project's local gate result if it has one, otherwise say so and ask.
- **Green**: merge with the method the project prescribes; else the only one the repo allows (`gh api repos/{owner}/{repo}`), else what the history shows, else ask. If the merge is refused (protection, required review, stale base), report the refusal and stop.
- **Red**: report which check failed with its URL, the actual error lines (`gh run view <id> --log-failed`), and whether the base has the same failure. Leave the PR open and ask. Never merge red, or re-run CI hoping for another answer, without being told to.

## Report

Sync result and how the style was decided; PR URL; checks and verdicts; merged or why not.
