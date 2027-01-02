# Development and release workflow

Use an isolated branch and draft PR for development. In-game acceptance gates
readiness, not the first commit. Versioning and publication are separate requests.

## Development cycle

1. Make a focused change and add relevant regression coverage.
2. From the repository root, run `python tests/check_addon.py` with Lupa
   available, then `git diff --check`. The harness uses `lupa.lua51` and prepends
   `.test-deps` to its import path. Local dependencies are never distributed.
3. After passing local checks, commit only the intended source, tests, docs and
   assets on the isolated branch described in AGENTS.md. Push that branch and open
   a draft PR with the issue, evidence, risks and client checklist. Resolve initial
   independent review findings on the same branch. Record `git rev-parse HEAD`
   and `git status --short` with each test. Test the clean PR head, not a different
   checkout that an existing game junction may still target.
4. Deploy for testing when requested, backing up the existing addon first and
   verifying copied files against the source. The previously verified target is
   `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\ForeverBagMover`.
   Confirm the active client path before future deployment. A source junction is
  now established at that target after an explicit user request; see the junction
  test session below. Source edits load on reload; restart for TOC changes.
5. Test in Forever 1.60.1 (record the actual build). Reload after Lua edits;
   restart after adding files or changing the TOC. Check the README's in-game
   scenarios plus scenarios specific to the change. Fix problems and repeat.
6. Record explicit owner acceptance for the tested SHA. Verify it remains the
   PR head, CI passes and findings are resolved before marking ready. Require
   independent approval of that head, then leave merge to the owner. Any new
   commit resets acceptance and review: return to draft and repeat the checks.
   Keep the release version unchanged until release preparation.

`scripts/check.ps1` (needs Docker Desktop) runs `scripts/check.sh` in the same
Ubuntu image and packages as CI: luacheck, `tests/check_addon.py`, and the TOC
file check. Without Docker, the Python harness above still runs, but luacheck
does not; say so when recording results.
Mocked checks cannot establish visual layout, combat safety, or client compatibility.

## CI and release pipeline

`.github/workflows/ci-release.yml` runs `scripts/check.sh` on pushes and pull
requests to `main`. A `v*` tag also checks that the tag matches the TOC
version and that `release/changelog-<version>.md` exists, then runs the
BigWigsMods packager (`.pkgmeta`) to create the GitHub Release and upload to
CurseForge. Upload needs the `CF_API_TOKEN` repository secret.

## Release gate

After the user accepts in-game results and requests release preparation:

1. Choose the version and update `ForeverBagMover/ForeverBagMover.toc`,
   `CHANGELOG.md`, `README.md`, `release/changelog-<version>.md` (new),
   `release/curseforge-description.md`, and `release/UPLOAD-GUIDE.md` consistently.
2. Run local checks and compare runtime files with the accepted test build.
   Changes beyond release metadata require relevant retesting.
3. Commit as `Prepare ForeverBagMover <version> release` in a release PR. After
   the owner merges it, create the annotated tag `v<version>` on the merge
   commit. Do not push it during preparation.
4. Pushing a `v*` tag publishes. Push only the requested tag
   (`git push origin v<version>`) when asked, check the workflow result, and
   record publication separately from preparation.

## 2027-01-01: Release preparation 0.11.0

- At the user's request ("prepare 0.11.0"). Minor version for new features.
- Includes PRs #3, #4, #5, #6, #7, and #9. The owner accepted each in game on its
  tested head; individual checks were not all reported separately.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.11.0.md`,
  `release/curseforge-description.md`, and `release/UPLOAD-GUIDE.md`. Runtime Lua
  files are unchanged from `83029df`, which matches the accepted build of PR #9;
  only the TOC version changed.
- Issue #1 stays open: its reporter has not confirmed a cause or a fix.
- Not tagged or published yet.

## 2027-01-01: Campfire bag filter

- Requested by the user: a filter for campfires and campfire buff items, at the
  top of the list. **Campfire** is the first entry, and no filter is the
  default. It matches campfire kits and every camp object by item ID.
  Materials and Blueprints are left out.
- The 39 IDs match efficient.games (build 1.60.1.71619). foreverdb.net lists the
  same ones except the second Faction Banner (279972). New camp items in later
  builds must be added by hand.
- Ported from local work on 89b3907 to a feature branch based on 6a301df.
  Changes cover `ForeverBagMover/Filters.lua`,
  `ForeverBagMover/ForeverBagMover.lua`, `tests/check_addon.py`, `README.md`,
  `CHANGELOG.md`, and this file.
- Local: `scripts/check.ps1` (luacheck, Python tests, TOC check) and
  `git diff --check` passed.
- In game: the user accepted it on 2027-01-01 (PR #4). Individual checks were not
  reported separately. The checklist was: pick Campfire with a kit and a camp
  object in the bags, in both bag styles; check that the longer menu fits; close and reopen the backpack
  (filter reset); right-click a kit with the filter on.
- After the first playtest the user asked for a reset hint on the filter button
  and for All items to go. The tooltip always shows the hint, and an unset
  `filters.selected` now means no filter.
- No version change.

## 2026-12-29: Published 0.10.2

- At the user's request, pushed `main` (CI passed), then the `v0.10.2` tag. The
  tag workflow passed: the packager uploaded
  `ForeverBagMover-v0.10.2-forever.zip` (1.60.1 release) to CurseForge project
  1702198 and created the GitHub Release.
- Downloaded the GitHub Release ZIP: it holds the five addon files, each
  matching the `v0.10.2` tag apart from line endings. CurseForge moderation
  status and the public page were not checked here.
- After publication, the user confirmed on 2026-12-29 that the filter reset was
  tested in game and worked.

## 2026-12-29: Release preparation 0.10.2

- At the user's request ("deploy it"), as release authorization; no in-game
  results were reported. Patch version for a fix.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.10.2.md`, and
  `release/UPLOAD-GUIDE.md`. Runtime Lua files are unchanged from `73744b0`; only
  the TOC version changed.
- Local: `scripts/check.ps1` (luacheck, Python tests, TOC check) and
  `git diff --check` passed.

## 2026-12-29: Filters reset when the backpack closes

- Reported by the user: after closing and reopening a bag, every filter stayed on
  except Food. Food, Drinks, and Potions use Blizzard's search box, which
  `BagSearch_OnHide` clears; the other filters are the addon's own dimming. The
  user chose to reset all of them over keeping all of them, which would mean
  writing to the search box on every open.
- Closing the backpack or combined bag now selects All items and clears all
  dimming. Closing another bag keeps the filter.
- Base commit 907912b, uncommitted edits to `ForeverBagMover/Filters.lua`,
  `ForeverBagMover/ForeverBagMover.lua`, `tests/check_addon.py`, `README.md`,
  `CHANGELOG.md`, and this file.
- Local: `scripts/check.ps1` (luacheck, Python tests, TOC check) and
  `git diff --check` passed. The new tests fail without the fix.
- The user asked to deploy on 2026-12-29 without reporting test results. Recorded
  as release authorization, not in-game confirmation.
- In game: after the release, the user reported on 2026-12-29 that it was tested
  and worked. Individual checks were not reported separately. The checklist was:
  close and reopen with Food and with Equipment on, in both bag styles; close only another bag; close the backpack with other bags open;
  close in combat; right-click a consumable afterwards. Blizzard keeps the search
  text while another of its search boxes is visible, so also try the bank.
- No version change.

## 2026-12-29: Published 0.10.1

- At the user's request, pushed `main` (CI passed), then the `v0.10.1` tag. The
  tag workflow passed: the packager uploaded
  `ForeverBagMover-v0.10.1-forever.zip` (1.60.1 release) to CurseForge project
  1702198 and created the GitHub Release.
- Downloaded the GitHub Release ZIP: it holds the five addon files, each
  matching the `v0.10.1` tag apart from line endings. CurseForge moderation
  status and the public page were not checked here.

## 2026-12-29: Release preparation 0.10.1

- At the user's request ("deploy it"). Patch version for a fix.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.10.1.md`, and
  `release/UPLOAD-GUIDE.md`. Runtime Lua files are unchanged from `2174319`,
  which the user accepted in game; only the TOC version changed.
- Local: `scripts/check.ps1` (luacheck, Python tests, TOC check) and
  `git diff --check` passed.

## 2026-12-29: Equipment filter fix

- Reported by the user: the Equipment filter did not work. It accepted
  `INVTYPE_NON_EQUIP_IGNORE`, the newer name for items that cannot be equipped,
  so nothing was dimmed. At the user's agreement, bags, quivers, and ammo no
  longer count as equipment either.
- Base commit c4be909, uncommitted edits to `ForeverBagMover/Filters.lua`,
  `tests/check_addon.py`, `README.md`, `CHANGELOG.md`, and this file.
- Local: `scripts/check.ps1` (luacheck, Python tests, TOC check) and
  `git diff --check` passed. The new tests fail without the fix.
- In game: the user reported on 2026-12-29 that it worked, accepting the fix.
  Individual checks (spare bags, ammo, both bag styles) were not reported
  separately.
- No version change.

## 2026-12-28: Published 0.10.0

- At the user's request, pushed `main` (CI passed), then the `v0.10.0` tag. The
  tag workflow passed: the packager uploaded
  `ForeverBagMover-v0.10.0-forever.zip` (1.60.1 release) to CurseForge project
  1702198 and created the GitHub Release.
- Downloaded the GitHub Release ZIP: it holds the five addon files, each
  matching the `v0.10.0` tag apart from line endings. CurseForge moderation
  status and the public page were not checked here.

## 2026-12-28: Release preparation 0.10.0

- At the user's request ("deploy 0.10.0"). Minor version for new features.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.10.0.md`,
  `release/curseforge-description.md`, and `release/UPLOAD-GUIDE.md`. Runtime Lua
  files are unchanged from `74b8f84`, which the user accepted in game; only the
  TOC version changed. In-game results are recorded in the entries below. The
  user did not mention whether a preset now deletes with one click on
  **Confirm?**.
- Local: `scripts/check.ps1` (luacheck, Python tests, TOC check) and
  `git diff --check` passed.

## Current work — 2026-12-28

### Typed bag size (issue #8)

- Requested by a player on CurseForge. The panel has a new Size row, so everything
  below it moved down 28 pixels. The bag picker starts on All bags each time the
  panel opens and switches to a bag when its corner is dragged.
- Sizing every bag lays out Blizzard's stack or an unchanged ready-made layout
  again, recognized by comparing saved spots, so it also works after a
  reload. Other layouts are resized in groups of nearby bags, which keep their
  gaps and shared edges. Groups that grow into each other are merged. A size that
  cannot fit is refused.
- Closed bags with a saved spot are sized and moved too, using the size last seen
  this session. One not opened yet is left alone, and a message names it.
- Sizing only a glued bag keeps its side facing the combined bag in place.
- Checked in wow-ui-sim with Blizzard's own bag code. It showed a hole left in a
  column after one bag was sized alone, and a closed stack bag reopening on top
  of another; both are fixed. The simulator does not replace the client test.
- Sizing one bag can cover its neighbor, as with a corner drag.
- The owner asked for the Reset button during the first playtest, and accepted
  the final build in game on 2027-01-01 (PR #9).

### Note for closed bags when saving a preset

- Requested by the user. A preset holds only bags that are open or already
  placed. In game, the user saved one with a single bag open; loading it left
  the other bags at Blizzard's defaults. Saving now counts the equipped bags left
  out. What is saved and loaded is unchanged. The key ring is never counted, nor
  the reagent bag in combined mode, where it follows the combined bag.
- Related to issue #1, not confirmed as its cause. The user accepted it in game
  on 2027-01-01 (PR #6).

### Warning for presets of the other bag style

- Requested by the user: loading a preset saved with the other bag style seemed
  to do nothing. Presets now store `style`; picking a mismatched one shows a red
  note in the panel, and **Load** refuses with a chat message. Older presets are
  judged by their positions and load as before if they hold both styles. Copies
  from other characters are not checked, since they hold both styles.
- Base commit 529659f, uncommitted, together with the work below.
  `scripts/check.ps1` passed locally. In game: the user reported on 2026-12-28
  that it works. No version change.

### Top bag dropping in a tall default stack

- Reported by the user: after Reset, dragging a middle bag dropped the top bag
  onto the one below. Blizzard's column check ignores the 8-pixel gaps, so the
  top bag can sit above the 28-pixel limit in `Clamp`. Pinning every bag for a
  drag then moved only that one. `PinBags` now lowers the touching bags in that
  column together. Reproduced with mocked bags chained like the client's; the
  user's own bag sizes were not recorded. The user accepted the fix in game on
  2027-01-01 (PR #7).

### Preset box shows the matching preset

- Requested by the user. Opening the panel selects the preset that every open bag
  matches within 1 pixel, and layout changes update it. A preset picked to load
  or delete stays picked. Only open bags are compared, so only the current bag
  style; sizes are not part of presets.
- Base commit 529659f, uncommitted. `scripts/check.ps1` passed locally (luacheck,
  Python tests, TOC check). In game: accepted together with the entry above.
  No version change.

### In-game test and fixes

- Test build: 7b99cea plus the uncommitted work below. User results, 2026-12-28:
  dragging to all corners works, saving a layout works, `/reload` was fine, no
  flicker seen, and attached bags moving with the combined bag is as expected.
- Reported: the drag bar slid off its bag near screen edges, in both bag styles.
  The bar was moved by the client while the bag was clamped or snapped. The bag
  now follows the cursor, and the bar follows the bag.
- Reported: entering combat hid nothing. Lockdown starts only after
  `PLAYER_REGEN_DISABLED`, and the mocks had that order wrong. The controls now
  hide on the next frame; a drag in progress is finished first.
- From code review: a dragged bag no longer snaps to bags that make way for it
  (they could shake), and enlarging the combined bag before it was ever moved
  takes the reagent bag along.
- `scripts/check.ps1` passed locally (luacheck, Python tests, TOC check) for all
  uncommitted work.
- In game: the user retested this build on 2026-12-28 and accepted it, reporting
  that everything checks out. That covers the entries below, including the
  settings panel redesign; their "pending" notes describe earlier builds.
- The same test found that deleting a preset took two clicks on **Confirm?**. The
  double-click guard ignored clicks for 0.5 seconds; it is now 0.3. This change
  came after the accepted build and has only been checked locally.
- No version change.

### Empty Save as box

- Requested by the user: the box clears after a save, and picking a preset no
  longer fills in its name. A refused save keeps the typed name.
- Uncommitted, together with the work below. `python tests/check_addon.py` passed
  locally; luacheck passed later the same day (see the top entry). In game: pending.

### Reagent bag beside the combined bag

- Reported by the user: after a separate-bag layout, switching to the combined
  bag left the reagent bag at its separate-bag spot. Both styles shared one key.
- First in-game test, 2026-12-28: the reagent bag moved only after closing and
  reopening the bags. Blizzard reopens them while `combinedBags` is changing, so
  the CVar was probably still old. The addon now asks
  `ContainerFrameSettingsManager:IsUsingCombinedBags()` and also places the bags
  again one frame after `USE_COMBINED_BAGS_CHANGED`.
- Second in-game test, 2026-12-28: the user reported switching works better, but
  the key ring covered the reagent bag. Blizzard still placed the key ring. The
  addon now places both in the first free spot beside the combined bag, reagent
  bag first. Retest pending.
- Code review, 2026-12-28, four fixes: older bag sizes are copied to the new keys
  once (`scalesSplit`); group moves and resizes no longer pin bags that only
  follow the combined bag; a glued bag the screen edge would push over the
  combined bag uses a free side and keeps its glue; the Layout picker checks the
  bag style, not whether the combined bag is open. Each has a mocked regression
  test. In game: pending.
- With the combined bag in use, the reagent bag and key ring now use
  `combined-bag5` and `combined-keyring` for positions and sizes. Without a saved
  spot, they sit beside a moved combined bag, on the side with room.
- Older saves, presets, and character copies: a glued bag is copied to the new
  key; an unglued one stays with separate bags, because its style is unknown.
  An older addon version rejects presets that contain the new keys.
- Uncommitted, together with the work below; also edits `Presets.lua`.
- `python tests/check_addon.py` passed locally and `git diff --check` is clean;
  luacheck passed later the same day (see the top entry).
- In game: pending. Check switching both ways after a separate-bag layout, the
  combined bag near each screen edge, dragging the reagent bag away in each
  style, the key ring, and `/reload`.
- No version change.

### Delete saved presets

- New **Delete** button beside **Load**, with a second click to confirm on the
  button itself; a Blizzard popup could open behind this panel. The preset
  dropdown is narrower to make room.
- Uncommitted, together with the ready-made layouts below.
- `python tests/check_addon.py` passed locally and `git diff --check` is clean;
  luacheck passed later the same day (see the top entry).
- In game: pending. Check that "Confirm?" fits the button, moving away calls it
  off, the dropdown updates, long preset names, and the deletion after `/reload`.
- No version change.

### Ready-made layouts for separate bags

- New **Layout** picker with Classic Stack, Bottom Row, Corner Block, L-Shape,
  Split Sides, One Apart, and Center Grid; picking one changes only the draft.
  Unavailable while the combined bag is open. The geometry is in `Layout.lua`.
- The bottom margin is Blizzard's `CONTAINER_OFFSET_Y`. The right margin is the
  larger of `EditModeUtil:GetRightActionBarWidth()`, which reportedly ignores
  moved bars, and the real position of vertical bars in the right quarter.
- Base commit 7b99cea, uncommitted edits to `ForeverBagMover/Layout.lua`,
  `ForeverBagMover/ForeverBagMover.lua`, `tests/check_addon.py`, `.luacheckrc`,
  `README.md`, `CHANGELOG.md`, and this file.
- `python tests/check_addon.py` passed locally and `git diff --check` is clean;
  luacheck passed later the same day (see the top entry).
- In game: pending. Check each layout with all separate bags open, clearance
  from the action bars in their default spot and moved in Edit Mode, a missing bag slot, the key ring, Gap changes, Cancel
  and Done, and the picker while the combined bag is in use.
- No version change.

### Combined or separate bags checkbox (removed)

- Built and removed the same day at the user's request, before any in-game test.
  It set the client's `combinedBags` CVar. `USE_COMBINED_BAGS_CHANGED` is
  documented as a synchronous event, so Blizzard's handler may store a tainted
  bag style and block item use until a UI reload. The bag's own portrait menu
  switches without that risk.

### Settings panel redesign

- The `/fbm` panel is now a movable Blizzard-style window with a close button
  and Escape support, section headings, checkboxes, a gap slider, and dropdowns
  for presets and characters. Close and Escape cancel the draft; combat and
  hiding the interface keep it. Slash commands and existing saved data are
  unchanged; `panelPosition` is a new per-character saved value.
- Clients without `WowStyle1DropdownTemplate` get cycling buttons (right-click
  goes back), and without `BasicFrameTemplateWithInset` a plain window.
- Base commit 3976d8c, uncommitted edits to `ForeverBagMover/ForeverBagMover.lua`,
  `tests/check_addon.py`, `.luacheckrc`, `README.md`, `CHANGELOG.md`, and this file.
- `python tests/check_addon.py` passed locally and `git diff --check` is clean;
  luacheck was not run (Docker not running).
- User accepted the panel design on 2026-12-28 and asked to commit it. No
  in-game results were reported for: both dropdowns with several entries and a
  40-character preset name, the window position after `/reload`, Escape, the
  close button, entering combat with the panel open, and Alt-Z.
- No version change.

## Current work — 2026-12-20

### Minimap icon closes the settings panel

- A second click on the minimap icon now saves and closes the panel, matching
  the padlock button. Previously it only re-ran the open action.
- Base commit 391489f, uncommitted edits to `ForeverBagMover/ForeverBagMover.lua`,
  `tests/check_addon.py`, `README.md`, `CHANGELOG.md`, and this file.
- `scripts/check.ps1` passed locally (luacheck, Python tests, TOC check) and
  `git diff --check` is clean.
- In game: user reported the build as verified on 2026-12-20.
- No version change.

## Current work — 2026-12-13

### Hidden Always movable drag bar

- With Always movable on, the title drag area stays fully invisible on hover
  and during drags (previously 60% opaque "Drag to move" bar). Arrange mode
  is unchanged.
- Base commit 90954f2, uncommitted edits to `ForeverBagMover/ForeverBagMover.lua`,
  `tests/check_addon.py`, `README.md`, `CHANGELOG.md`, and this file.
- `python tests/check_addon.py` passed locally and `git diff --check` is clean;
  luacheck was not run (Docker not used).
- In game: pending. Check hover shows no bar, dragging a title still moves
  and saves the bag, and Arrange mode still shows the bar.
- No version change.

### Junction repointed to the workspace

- At the user's request, the client `AddOns\ForeverBagMover` junction was moved
  from the older OneDrive clone to `<workspace>/wow-addon-ForeverBagMover/ForeverBagMover`.
  Only the link was removed (`rmdir`); the old clone is untouched. The client was
  running at the time, at the user's direction.
- All five addon files read through the junction match the source (SHA-256).
- Saved variables untouched.

## Current work — 2026-11-10

### Junction test session

- User confirmed WoW closed; elevated process check confirmed before changes.
  Compared the installed folder with source: main Lua and TOC differed, and
  the other three files matched. Moved the real installation to
  `<workspace>/../addon-deployment-backups/ForeverBagMover-before-junction-7cd8aaf-6662ad897fe740b6992a49651b6e2029`;
  verified all five backup files with SHA-256.
- Created the client addon junction targeting `<workspace>/ForeverBagMover`.
  Verified link type, destination, and all five files read through the junction.
  Saved variables and other addons were untouched.
- Test build: base `7cd8aaf` with uncommitted main Lua, TOC, tests, README,
  and DEVELOPMENT changes; unrelated untracked `.vscode/` preserved.
- Launch WoW and check the minimap icon, tooltip, settings panel, button
  visibility toggle and slash commands, reload persistence, and combat behavior.
  In-game acceptance pending. Version remains 0.7.0; no commit or publication.

### Minimap settings shortcut and CurseForge metadata

- Added a bag icon at the lower-left of the minimap to open the `/fbm` panel.
  It remains visible when bag header buttons are hidden; existing combat checks
  still block opening the panel. Repeated events do not create duplicate icons.
- Recorded user-provided CurseForge project ID `1702198` in the TOC. Version
  remains 0.7.0; no release or publication performed.
- Base `7cd8aaf` plus uncommitted Lua, TOC, tests, README, and development log
  changes. Mocked regression suite passed with `.scale-test-deps`; whitespace
  and TOC file checks passed. Luacheck and in-game checks remain pending.
- Pending client checks: icon appearance/placement, tooltip, opening settings
  with bag buttons hidden, and combat behavior. Restart after the TOC update.
- Now available through the verified source junction described above.
  User acceptance remains pending; changes remain uncommitted.

### Settings panel follow-up

- Added a Bag buttons: Shown/Hidden toggle to `/fbm`, sharing the slash command
  handler and combat guard. This preference saves immediately, including Cancel.
  Expanded the panel by one row and moved existing controls to preserve spacing.
- Base `7cd8aaf` plus uncommitted runtime, tests, README, and development log edits.
  Full mocked regression suite passed using the `.scale-test-deps` workaround;
  `git diff --check` passed. Luacheck was not run.
- Menu follow-up deployed on 2026-11-10: all five installed addon files match
  source by SHA-256. Previous installation backed up and hash-verified at
  `<workspace>/dist/deployment-backups/ButtonMenu-7cd8aaf-a40c7647848e46d5adca56380adbb6a5/ForeverBagMover`.
  Target remains a regular directory. Reload the client to load the menu update.
  In-game checks pending: panel spacing, toggle in both directions, slash/menu
  synchronization, reload persistence, and combat.
- User acceptance pending; TOC remains 0.7.0; no commit or release prepared.

### Minimap icon alignment fix — 2026-11-11

- User reported the bag icon was not set properly in the minimap button. The
  icon was centered on the button while the tracking-border ring sits in the
  top-left of its texture, so the bag sat off-center with corners outside the
  ring. Switched to standard minimap-button geometry (31px button, dark round
  backdrop, 17px icon at TOPLEFT 7,-6, 53px border) and placed the button just
  outside the lower-left minimap edge, derived from the minimap width.
- Added regression checks for launcher placement and icon anchoring. Mocked
  suite passed with `.scale-test-deps`; `git diff --check` passed. Not yet
  deployed to the client; in-game appearance check pending.

- Unreleased work: saved button visibility commands; TOC version 0.7.0 unchanged.
- Local verification: documentation references and TOC-listed files checked;
  see the setup commit for the exact changes. No new in-game testing performed.
- Pending client checks: Always movable hover/drag/snap/group behavior, title-bar
  clicks, sliders icon and panel layout, persistence after reload, and combat hiding.
  Earlier scaling and combined-bag scenarios without explicit acceptance remain
  pending; see the historical records below.
- Known unresolved issues: prior `.test-deps/lupa` PermissionError; the historical
  workaround used `.scale-test-deps`. Do not treat historical results as a fresh run.
- Acceptance: the consumable taint fix was accepted on 2026-11-07; remaining
  scenarios were not individually confirmed. The version string alone does not
  establish what was published.

## Reusable test record

### 2026-11-10: Button visibility commands

- Base Git commit: `7cd8aaf`; uncommitted changes in the main addon Lua file,
  `tests/check_addon.py`, `README.md`, and `DEVELOPMENT.md`. Existing untracked
  `.vscode/` remains unrelated and untouched.
- Added per-character `/fbm buttons hide` and `/fbm buttons show`. Defaults to
  visible; changes are blocked in combat. Arrange remains accessible via `/fbm`.
- Local: standard test command hit the known `.test-deps/lupa` PermissionError.
  Full mocked suite passed with the existing workaround:
  `python -c "import sys; sys.path.insert(0, '.scale-test-deps'); import lupa.lua51; import runpy; runpy.run_path('tests/check_addon.py', run_name='__main__')"`.
  `git diff --check` passed. Coverage includes hide/show, closing the filter menu,
  reopening bags, saved-value initialization, slash access, and combat rejection.
- In-game testing and user acceptance pending: test separate and combined bags,
  hide/show with a filter menu open, `/fbm` then Done/Cancel while hidden,
  close/reopen, reload persistence, and combat transitions.
- Deployed for testing on 2026-11-10 at the user's request: copied all five
  addon files into the existing client installation; SHA-256 hashes match source.
  All five previous installation files were backed up and hash-verified under
  `<workspace>/dist/deployment-backups/ButtonVisibility-7cd8aaf-bc32cc5bdf504440b3c0bd20ef83d0e2/ForeverBagMover`.
  The target remains a regular directory; no junction was created. No running
  WoW process was observed. Base `7cd8aaf` plus the uncommitted changes listed
  above identifies this test build. Reload or launch the client to test.
- In-game acceptance pending. No commit, release version change, or publication.

- Date and change:
- Base Git commit and uncommitted files:
- Local commands and observed results:
- Client build, installation path, and deployment/backup identification:
- In-game scenarios and observed results:
- Pending cases and known issues:
- User acceptance (who requested/confirmed what, and when):
- Release preparation and publication status:

## Historical validation records

The entries below retain their original chronology and claims. Statements about
an untracked repository describe that earlier state, not the current checkout.

# Development validation

## 2026-12-20: Published 0.9.2

- At the user's request, pushed `main` (CI passed, luacheck 0 warnings / 0
  errors), then the `v0.9.2` tag. The tag workflow passed: the packager uploaded
  `ForeverBagMover-v0.9.2-forever.zip` (1.60.1 release) to CurseForge project
  1702198 and created the GitHub Release with the ZIP and `release.json`.
- Downloaded the GitHub Release ZIP: it holds the five addon files, each
  matching the `v0.9.2` tag apart from line endings. CurseForge moderation
  status not checked here.

## 2026-12-20: Release preparation 0.9.2

- User reported the minimap icon build as verified in game and asked for a new
  release. Patch version for a fix: 0.9.2.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.9.2.md`,
  `release/curseforge-description.md`, and `release/UPLOAD-GUIDE.md`. Runtime
  Lua files are unchanged from the tested build, committed as `481a61e`; only the
  TOC version changed.
- Local: `python tests/check_addon.py` and `git diff --check` passed.
  Docker was not running, so luacheck was not rerun after the TOC change; it
  passed earlier on identical Lua files and runs in CI on the branch push.
- Not pushed or published.

## 2026-12-13: Published 0.9.1

- At the user's request, pushed `free-move` (CI passed, luacheck 0 warnings / 0
  errors), then the `v0.9.1` tag. The tag workflow passed: the packager uploaded
  `ForeverBagMover-v0.9.1-forever.zip` (1.60.1 release) to CurseForge project
  1702198 and created the GitHub Release with the ZIP and `release.json`.
- Downloaded the GitHub Release ZIP: it holds the five addon files, each
  matching the `v0.9.1` tag apart from line endings. CurseForge moderation
  status not checked here.
- Then, at the user's request, renamed the default branch `free-move` to `main`
  and pointed the CI triggers at `main`.

## 2026-12-13: Release preparation 0.9.1

- User reported the hidden-drag-bar build as tested ("tested") and asked to
  commit and release a new version. Patch version for a behavior fix: 0.9.1.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.9.1.md`,
  `release/curseforge-description.md`, and `release/UPLOAD-GUIDE.md`. Runtime
  Lua files are unchanged from the tested build `cfb5600`; only the TOC version
  changed.
- Local: mocked suite and `git diff --check` passed. Luacheck runs in CI on the
  branch push, which must pass before the `v0.9.1` tag is pushed.
- Not pushed or published.

## 2026-11-26: Published 0.9.0

- At the user's request, pushed `free-move` (CI passed, luacheck 0 warnings / 0
  errors), then the `v0.9.0` tag. The tag workflow passed: the packager uploaded
  `ForeverBagMover-v0.9.0-forever.zip` (1.60.1 release) to CurseForge project
  1702198 and created the GitHub Release with the ZIP and `release.json`.
- Downloaded the GitHub Release ZIP: it holds the five addon files, each
  matching the `v0.9.0` tag. CurseForge moderation status not checked here.

## 2026-11-26: Release preparation 0.9.0

- User accepted the in-game results ("everything is working") and asked to
  prepare and push the release. Minor version for new features: 0.9.0.
- Updated the TOC version, CHANGELOG, README, `release/changelog-0.9.0.md`,
  `release/curseforge-description.md`, and `release/UPLOAD-GUIDE.md`. Runtime
  Lua files are unchanged from the accepted build `de63f1a`; only the TOC
  version changed.
- Local: mocked suite and `git diff --check` passed. Luacheck runs in CI on the
  branch push, which must pass before the `v0.9.0` tag is pushed.

## 2026-11-26: Reagent bag glue and movable key ring

- Player feedback: the reagent bag did not stay attached to the combined
  backpack after reloads or relogs (even with a preset), and did not move when
  the combined bag was dragged. A second request asked for a movable key bag.
- Bags touching the combined bag (within the gap setting, minimum 8, plus 4 px)
  are now glued: their saved position keeps an offset from the nearest
  combined-bag edges (`glue = {h, v, dx, dy}`). They follow drags, resizes,
  and changes in the combined bag's size, and are re-placed whenever it is
  positioned. The absolute x/y stays as a fallback while the combined bag is
  closed. Presets and character copies carry glue; invalid glue is dropped on
  load. Combined-bag drags no longer snap to the bags glued to them.
- The key ring (`KEYRING_CONTAINER`, -2) is now a movable bag, saved as
  `keyring`. Assumes the Forever client opens it in a `ContainerFrameN`;
  confirm in game.
- Added opt-in **Key ring with bags** (`ForeverBagMoverDB.keyringWithBags`,
  panel toggle beside Always movable, `/fbm keyring [on|off]`). When the
  backpack or combined bag shows or hides, it opens (`ToggleKeyRing`, else
  `OpenBag`) or closes (`CloseBag`) the key ring on the next frame via
  `C_Timer.After(0)`. Skipped in combat; `PLAYER_REGEN_ENABLED` catches up.
  Taint risk: the key ring's container frame is now opened from addon code.
  In game, right-click consumables after the key ring has opened and closed
  several times, in both separate and combined bag modes.
- Exact cause of the reported reload drift was not reproduced locally. The
  likely cause is absolute positions breaking when the combined bag's size or
  default placement differs; glue removes that dependency.
- Local: mocked suite passed with `.scale-test-deps`, including the new glue and
  key ring checks (checked by temporarily turning off glue and confirming the
  new test fails). `git diff --check` passed. Luacheck not run: Docker Desktop
  was not running.
- Test build: base `fc0e8e9` plus uncommitted Lua, `.luacheckrc`, tests,
  README, CHANGELOG, and DEVELOPMENT changes. The client junction loads it on
  `/reload`.
- In-game checklist: combined bags with the reagent bag open, then
  drag the backpack (free move and arrange mode), resize the backpack, reload and
  relog, save and load a preset, drag the reagent bag away and back, open and
  move the key ring, and switch to separate bags. For key ring with bags: on/off
  via panel and slash, B / Shift+B / bag-bar opening, Escape closing, closing
  the key ring by hand, combat open/close, reload persistence, consumable use.
- 2026-11-26: the user tested this build in game and reported "everything is
  working", accepting it. Individual checklist items were not reported
  separately. Committed after acceptance. Version remains 0.8.0; no release
  prepared or published.

## 2026-11-11: Minimap icon visibility setting

- Added **Minimap icon: Shown/Hidden** beside **Bag buttons** in the `/fbm`
  panel (that row is now two half-width buttons) and `/fbm minimap hide|show`.
  Saves per character (`ForeverBagMoverDB.hideMinimap`, default shown) and
  immediately, including on Cancel; allowed in combat since the launcher is
  not protected.
- Local: mocked suite passed with `.scale-test-deps` (new visibility checks);
  `git diff --check` passed. Luacheck not run locally.
- Uncommitted on base `a8f9ce1` together with the draggable-button change below.
  In-game checks pending: half-width buttons fit their labels, hide/show from
  panel and slash, hidden after reload/relog.

## 2026-11-11: Draggable minimap button

- User reported the minimap icon could not be moved. Dragging it now moves it
  around the minimap edge; the angle saves per character
  (`ForeverBagMoverDB.minimapAngle`, default 225 = lower-left, invalid values
  reset). Angle math lives in `Layout.lua`; tooltip mentions dragging.
- Local: mocked suite (new drag/angle checks) passed with `.scale-test-deps`;
  `git diff --check` passed. Luacheck not run locally (CI will).
- Base `a8f9ce1` plus uncommitted Lua, tests, README, and log edits. Not yet
  deployed; in-game checks pending: drag around the edge, click still opens
  settings, position after reload. Planned to ship in 0.8.0 before the
  `v0.8.0` tag is moved; release notes not yet updated.

## 2026-11-11: CI and release automation

- Added the shared pipeline from `../WOW-ADDON-PRACTICES.md`: GitHub Actions
  workflow, `scripts/check.sh`/`check.ps1`, `.luacheckrc`, `.pkgmeta`, and the
  `release/` upload kit (`CurseForgeDescription.md` moved to
  `release/curseforge-description.md`; added `changelog-0.8.0.md`).
- The test harness now prefers an installed lupa over `.test-deps` so CI and
  Docker can use a Linux build.
- Local: mocked suite passed with `.scale-test-deps`. Luacheck was not run
  locally (Docker unavailable); the `.luacheckrc` globals list was built from a
  code scan and is verified only by the first CI run.
- `v0.8.0` was pushed before the workflow existed, so it did not run the
  release job; 0.8.0 is not yet published to CurseForge. `CF_API_TOKEN` is
  not configured by this change.

## 2026-11-11: Published 0.8.0

- `v0.8.0` (release commit `2f16e03`) force-pushed at the user's request.
  Workflow run 43132863292 passed checks and release: uploaded
  `ForeverBagMover-v0.8.0-forever.zip` to CurseForge project 1702198 (1.60.1,
  Release) and created the GitHub Release. Downloaded ZIP holds only the
  addon folder; its files match the tag apart from CRLF line endings.
- CurseForge moderation status and in-game checks of the 0.8.0 minimap
  features remain pending.

## 2026-11-11: Release 0.8.0 (amended)

- User requested a release after adding the draggable minimap button and the
  minimap icon visibility setting. Recorded as release authorization; neither
  feature was deployed or checked in game.
- Both features folded into 0.8.0, which had not reached CurseForge or a GitHub
  Release. Updated CHANGELOG, README, `release/changelog-0.8.0.md`,
  `release/curseforge-description.md`, and the upload guide. The `v0.8.0` tag
  is moved to the amended release commit (force-pushed) to publish through CI.

## 2026-11-11: Release 0.8.0

- User requested commit, version tag, and push after the minimap icon
  alignment fix. Recorded as release authorization; the minimap alignment fix
  and the button-visibility in-game checks were not separately reported.
- Minor version for the minimap button and bag-button visibility toggle.
  Updated TOC, CHANGELOG, README, CurseForgeDescription. Tagged `v0.8.0`.

## 2026-11-07: Release preparation 0.7.0

- User requested a release after confirming the consumable taint fix in-game.
  Recorded as release authorization; the remaining Always movable in-game
  checks were not separately reported.
- Minor version for the new Always movable feature, plus the taint fix.
  Updated TOC, CHANGELOG, README, CurseForgeDescription.
- Runtime files match deployed test build 288e3a9 apart from the TOC version.

## 2026-11-07: Fix blocked consumable use (taint)

- Symptom: right-clicking a consumable in the bags gave an addon-blocked
  action message. Cause: `Filters.lua` called Blizzard's
  `button:SetMatchesSearch()` on every slot each Refresh (even with
  "All items") and hooked it, so the addon wrote item-button search/context
  fields and the secure use path then ran tainted.
- Fix: category dimming now uses an addon-owned overlay texture per button
  (weak table); Blizzard item-button methods are never called or hooked.
  "All items" touches nothing. Native search dimming is left to Blizzard.
- Local: `tests/check_addon.py` passes (lupa from `.scale-test-deps`); filter
  test now errors if `SetMatchesSearch` is called.
- In-game pending: right-click food/potion/bandage with each filter selected,
  in and out of combat; category dimming looks right; search box still dims.
- Deployed commit 288e3a9 (no uncommitted changes; includes the free-move
  feature) to `_forever_\Interface\AddOns\ForeverBagMover`; all five files
  SHA-256 verified. Backup: dist/deployment-backups/TaintFix-20261107-205603.
  Version unchanged (0.6.0); in-game acceptance pending.
- 2026-11-07 in-game: user confirmed consumables no longer give the blocked
  action message. Other free-move in-game checks remain pending.

## 2026-11-07: Always movable (free move) setting

- New per-character `ForeverBagMoverDB.freeMove` (default off; non-boolean
  saved values reset to off). Toggle via the Arrange panel's
  **Always movable** button (new bottom row; panel grew 310 -> 342 px) or
  `/fbm free [on|off]`. Cannot change in combat.
- When on and not arranging: title drag handles stay shown but transparent
  (alpha 0, 0.6 on hover/drag); drops write straight to saved positions and
  refresh the character snapshot. Snap, Alt-bypass, and Group still apply.
  Resize grips stay arrange-only. The padlock is replaced by a code-drawn
  sliders icon that opens/saves the Arrange panel. Arrange mode still drafts;
  Cancel does not change the setting.
- Test harness fixes: the suite was failing before this change (mock frames
  lacked `GetFont`/`SetFont`, and three assertions predated 0.6.0's
  reset-pins-primary-bag behavior). Added those stubs, updated those
  assertions, and gave mock textures a `scripts` table.
- Local: `tests/check_addon.py` passes (run with lupa from `.scale-test-deps`;
  `.test-deps/lupa` still raises PermissionError), including new free-move
  regression coverage. TOC file check and `git diff --check` pass.
- In-game pending: invisible handle does not block anything on the title bar;
  hover feedback; drag/snap/group in free mode; sliders icon look; panel layout
  with the new row; reload keeps the setting and positions; combat hiding.
- Not deployed. No version change (TOC stays 0.6.0).

Bag scaling development change; release version unchanged.

Run `python tests/check_addon.py` with lupa available. Regression coverage includes
scale preview, saving, canceling, bounds, and combat blocking.
Local execution is blocked: existing `.test-deps/lupa` raises PermissionError;
a fresh dependency install failed because package-host DNS was unavailable.

Pending target-client validation: separate and combined bags at 50%, 100%, and
150%; drag/snap/group layouts; close/reopen; Done then reload; Cancel; entering
and leaving combat; resolution/UI-scale changes. Check item tooltips and clicks.
User acceptance has not been performed. Do not assign a release version yet.

The repository has no commits and its existing project files are all untracked.
Changes remain uncommitted to avoid absorbing the existing work into this feature.

## Test deployment — 2026-11-05
Deployed the uncommitted workspace build to C:\Program Files (x86)\World of Warcraft\_forever_\AddOns\ForeverBagMover. All five deployed files passed SHA-256 comparison. Previous installation backed up under dist/deployment-backups/ForeverBagMover-20261105-192242/ForeverBagMover. Release version unchanged; in-game user acceptance pending.

Deployment correction: confirmed running Wow.exe is in _forever_. The earlier root AddOns deployment was not discovered by the game. Installed and hash-verified all five files in C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\ForeverBagMover. User must restart the client to discover this newly installed addon; acceptance remains pending.

Individual scaling added and deployed 2026-11-05 to _forever_\Interface\AddOns\ForeverBagMover; backup: dist/deployment-backups/IndividualScale-20261105-192803. All deployed file hashes matched. Full mocked Lua regression suite passed using lupa from .scale-test-deps (preloaded before running tests/check_addon.py via runpy). Covers individual isolation, saving, canceling, global bounds and combat blocking. In-game acceptance pending; release version unchanged. Existing untracked repository state preserved.

Corner resize replaces the scale selector/buttons (2026-11-05). Mocked regression suite passed with isolated lupa: individual resizing, isolation, Cancel, Done, upper bound, and combat interruption. Deployed with SHA-256 verification to _forever_\Interface\AddOns\ForeverBagMover; backup dist/deployment-backups/CornerResize-20261105-193241. Test corner alignment, combined bags, screen edges, and mouse behavior in-game. Acceptance pending; version unchanged; workspace remains uncommitted.

Resize grip visual update: replaced square background and text with three gold diagonal strokes forming a corner triangle. Mocked regression suite passed; deployed Lua file hash verified. Backup: dist/deployment-backups/TriangleGrip-20261105-193426. In-game visual acceptance pending.
