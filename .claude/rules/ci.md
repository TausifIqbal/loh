---
paths:
  - ".github/**"
  - "nf-test.config"
  - ".nf-core.yml"
---

# CI rules

## Workflows

The workflows in `.github/workflows/` are nf-core template workflows. Edit them by hand, and keep changes minimal so they can still be synced with the nf-core template.

| Workflow | Trigger | Purpose |
|---|---|---|
| `linting.yml` | PR, release | Runs prek hooks and `nf-core pipelines lint` |
| `nf-test.yml` | PR (ignores docs and Markdown-only changes), release, manual | Runs nf-test in parallel shards |
| `branch.yml` | PR to `main` or `master` | Fails PRs that target `main` or `master` from anywhere except the `dev` branch |
| `fix-linting.yml` | Comment `@nf-core-bot fix linting` on a PR | Applies lint fixes |
| `awstest.yml` | Manual | Runs `-profile test` on AWS Batch (only in `nf-core/bafloh`) |
| `awsfulltest.yml` | Manual, release, or PR review submitted | Runs `-profile test_full` on AWS Batch (only in `nf-core/bafloh`) |

## Lint and nf-core version

- `.nf-core.yml` pins `nf_core_version`. Keep the version in the `linting.yml` install step in step with it.
- Run `prek run --all-files` locally before pushing. This is the same check that `linting.yml` runs.
- Lint failures are blocking. Fix the lint, or add an explicit exception in `.nf-core.yml` with a reason.

## nf-test

- Test files use the `.nf.test` extension. `nf-test.config` ignores the tests in `modules/nf-core/**` and `subworkflows/nf-core/**`, because those come from upstream.
- `nf-test.yml` pins `NFT_VER`. Change it in one place, and keep it in step with the local `nf-test` install.
- Files listed under `triggers` in `nf-test.config` run the full test suite on PRs. Add a file there if a change to it should run every test.

## Action pinning

- Pin third-party actions to a full commit SHA, with the version in a trailing comment, as the existing workflows do.
- Don't pin to a floating tag such as `@v4` or `@main`.

## Secrets and permissions

- Use `GITHUB_TOKEN` for PR comments. Don't create new long-lived tokens for CI.
- Set `permissions: {}` at workflow level where the workflow doesn't need any, as `branch.yml` does.

## Version

- The pipeline version is set in `.nf-core.yml` under `template.version`. Bump it there when releasing.
