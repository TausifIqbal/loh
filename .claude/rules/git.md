---
paths:
  - "**/*"
---

# Git rules

## Pre-commit hooks

Before the first commit in any session, ensure prek hooks are installed:

```bash
prek --version || pip install prek
prek install
```

Verify the hook exists:

```bash
test -f .git/hooks/pre-commit && echo "Hook installed" || echo "MISSING — run prek install"
```

The hook runs automatically on every `git commit`. If it rejects a commit (e.g., Prettier reformats a file or `check-added-large-files` blocks a file), fix the problem and repeat the commit. In some cases, pulling a change made directly on GitHub introduces files that were committed without running the hook; run `prek run --all-files` to fix them.

## Branching conventions

- **Feature/bug fix:** `<user_unix_id>/<summary>` (e.g., `iqbalt1/add-loh-plot-title`).
- Use kebab-case for the summary portion.
- Ask the user for their unix ID if not known.

## Pull requests

- Open pull requests as drafts unless the user asks otherwise.
- One approving review required, all CI checks must pass, all conversations resolved before merge.

## Large files

- `check-added-large-files` blocks files over 5 MB. Don't work around it by committing large binaries; ask the user where the data should live first.
