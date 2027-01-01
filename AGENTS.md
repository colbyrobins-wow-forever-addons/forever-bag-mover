# Repository workflow

- Follow DEVELOPMENT.md for local checks, in-game testing, and release gates.
- Develop without changing the established TOC version.
- For authorized fixes and features, use a clean, isolated worktree from
  fetched `origin/main` on `fix/<issue>-<slug>` or `feat/<issue>-<slug>`.
  After passing local checks, commit and push only that topic branch and
  open a linked draft PR before in-game testing. Never push directly to `main`.
- Review the draft independently and resolve findings. Require explicit owner
  acceptance in game for the exact clean PR head and passing CI before marking
  ready. A different reviewer identity verifies and approves that head. New
  commits reset review and acceptance; return to draft and repeat. Only the
  owner merges. Documentation-only changes need owner review, not client tests.
- Identify test builds by base Git commit and disclose uncommitted changes.
- Add focused regression coverage for behavior changes. Record local checks
  separately from actual client results and user acceptance.
- Deploy or create/change a client directory junction only when requested;
  back up any real installation folder first. Never recursively delete a junction.
- Assign versions and prepare release archives or tags only after acceptance
  and a request to prepare a release. Release pushes and publication require
  separate explicit authorization; a draft PR never grants it.
- Pushing a `v*` tag publishes: `.github/workflows/ci-release.yml` creates the
  GitHub Release and uploads to CurseForge. Push only the requested tag, and
  only when the user asks to publish that version. Workflow maintenance may be
  committed after local checks.
- Track source, tests, documentation, and required assets. Exclude dependencies,
  deployment backups, and build archives. Preserve unrelated local edits.
- Keep personal paths, credentials, and account/character details out of new
  documentation and commits; use <workspace> for local workspace paths.
