# Forever Bag Mover

Move each Blizzard inventory bag independently or arrange the combined-bag
window. Positions save per character and bag slot, with a separate combined-bag
layout. Existing saved positions migrate automatically.

## Install and use

1. Copy the `ForeverBagMover` folder into your client's `Interface/AddOns`.
2. Restart WoW and enable **Forever Bag Mover**.
3. Open your backpack and click the **closed padlock** beside its close button to enter
   **Arrange bags** mode. The combined bag has the same button. `/fbm` also works.
4. Drag the highlighted title area on each bag.
5. Click the **open padlock** in the backpack header or **Done** in the control panel to save and hide the drag
   highlights, or **Cancel** in the control panel to
   discard changes and restore your saved layout.
6. **Reset layout** previews Blizzard's default positions for all bags. Choose
   **Done** to keep the reset or **Cancel** to restore your previous layout.

The single padlock button controls movement for all bags. Other bags never
show a toggle button.

**Always movable:** turn this on in the Arrange panel (or with `/fbm free on`)
to drag any bag by its title at any time, without entering Arrange mode. The
drag area stays invisible, even while you hover or drag, and each move saves as soon as you
let go, so there is no Cancel for these moves. While it is on, the padlock becomes a
**sliders icon** that opens the Arrange panel for presets, layouts, resizing,
and reset; those still preview until Done. Dragging is blocked in combat.

Changes are previews until you click the open padlock or Done; reloading without Done discards the preview.
The panel and highlights hide during combat and return when combat ends.

Drag the panel by its title bar or background to move it; its position saves
per character. Its close button and **Escape** work like **Cancel**: they
discard layout changes. Everything under **Settings** saves immediately, so
Cancel does not undo it.

Click the **funnel icon** to the left of the backpack/combined-bag search box to choose
Campfire, Food, Drinks, Potions, Quest items, Reagents, Equipment, or Junk.
**Campfire** keeps campfire kits and every camp object you place beside a
campfire, such as the Mana Well or Fish Bowl. Crafting materials and Blueprints
are not included.
Right-click the funnel to reset the filter. Food, Drinks, and Potions use the
client's built-in search terms; matching depends on the client's search behavior.
Other filters use item metadata: quest flags/class, reagent/trade-goods classes,
equipment slots (not bags, quivers, or ammo), and poor quality. Reagents
includes crafting trade goods.
The selected category also applies when editing the search box manually.
Filters apply across open inventory bags and dim nonmatching items. Closing the
backpack or combined bag also resets the filter.
The filter and settings icons stay visible in combat, but the menu and layout
editing are unavailable until combat ends. Right-clicking the funnel works
even in combat. It clears category dimming and the search term
set by Food, Drinks, or Potions, but keeps a different search you typed. Outside
combat you can also reopen the menu and choose **Clear** beside the active
filter.

Normal bag use shows the backpack/combined-bag **filter and padlock** buttons. They sit
inside the header so it does not overlap the bag stacked above. The drag area
leaves space for the padlock and the bag's close button. The filter icon sits
on the search row, opposite Clean Up Bags, and matches its button dimensions.

Commands: `/fbm` (arrange), `/fbm done`, `/fbm cancel`, `/fbm reset`,
`/fbm free` (toggle always movable; also `/fbm free on` / `/fbm free off`).
Legacy `/fbm unlock` enters Arrange mode and `/fbm lock` saves and exits.

Use `/fbm buttons hide` to hide both the settings/padlock and filter buttons,
or `/fbm buttons show` to restore them. This preference saves per character
and persists after reload. `/fbm` still opens Arrange mode while buttons are
hidden; use Done/Cancel in the panel or the slash commands to finish.
Change button visibility outside combat. Hiding buttons leaves the current
filter and search unchanged; reset the filter before hiding if needed.
The `/fbm` panel also has a **Show bag buttons** checkbox for the same
setting. It saves immediately, including when you close the panel with Cancel.

Click the bag icon at the lower-left edge of the minimap to open the same
settings panel, and click it again to save and close. This shortcut stays
available when the bag header buttons are hidden. Like `/fbm`, opening the panel
is blocked during combat. Drag the icon to move it anywhere around the minimap
edge; its position saves per character.
To hide the icon, clear the **Show minimap icon** checkbox in the `/fbm`
panel or `/fbm minimap hide` (`/fbm minimap show` restores it). This saves per
character, works in combat, and `/fbm` still opens the panel while it is hidden.

## Arrange tools (0.4.0)

- **Row / Column / Grid:** Preview a layout for currently open bags, ordered by
  bag slot. Layouts that cannot fit on screen leave the current layout unchanged.
- **Layout:** Pick a ready-made layout for separate bags to preview it at once:
  **Classic Stack** (Blizzard's columns, clear of your action bars), **Bottom
  Row** (one line at the bottom right), **Corner Block** (rows of three in the
  bottom right), **L-Shape** (up the right side and along the bottom), **Split
  Sides** (half on each side of the screen), **One Apart** (the stack, with your
  last bag slot alone at the bottom left), or **Center Grid**. They use the
  current Gap and bag sizes and skip missing bags. All but Center Grid stay
  above the bottom action bars and left of vertical bars in the right quarter of
  the screen, even ones moved in Edit Mode. A layout that cannot fit changes
  nothing. Pick the layout again after changing Gap or moving your bars. Not
  available for the combined bag.
- **Resize grip:** In Arrange mode, drag the bottom-right corner of a bag to
  resize it smoothly from 50% to 150%. Each bag slot and the combined bag retain
  their own scale. Done saves; Cancel restores. Presets hold positions only.
- **Size:** Pick one bag or **All bags**, type a number from 50 to 150, and press
  Enter or click **Set**. **Reset** goes back to 100% without resetting positions. All bags
  includes closed ones, except a placed bag not opened yet this session; a chat
  message names it. Bags close
  together keep their gaps and stay lined up; bags elsewhere stay where they are
  unless something grows into them. The box is empty when the open bags have different sizes, and follows corner drags.
- **Gap:** Slide spacing from 0 to 24 UI pixels in steps of 4 (default 8).
  Click a layout button again to apply the new spacing.
- **Snap to edges:** Drag near another bag's edges or the screen edge to align. Cyan
  guides show the alignment. Hold **Alt** to bypass snapping temporarily.
- **Move as group:** Drag any bag to move all currently open bags together. Relative
  spacing stays unchanged, and movement stops at screen boundaries. Group
  dragging does not snap. Closed bags are not moved.
- **Glue to the combined bag:** Any bag touching the combined backpack, such
  as the reagent bag, is glued to it. It moves with the backpack, follows it
  when the backpack is resized or changes size, and stays attached after a
  reload. Drag the bag away to unglue it, or back against the backpack to glue
  it again. This also works with **Always movable**, and presets keep it. If the
  screen edge leaves no room on that side, the bag sits on a free side until
  there is room again.
- **Two bag styles:** Separate bags and the combined bag each keep their own
  layout, including the reagent bag and key ring. With the combined bag, both
  sit beside it without overlapping and move with it, unless you drag one
  somewhere else in that style.
- **Key ring:** The key ring can be moved and saved like any other bag.
- **Key ring with bags:** Turn this on in the panel (or with
  `/fbm keyring on|off`) to open the key ring along with your backpack or
  combined bag and close it when they close. Off by default; saves per
  character immediately. In combat it waits and catches up once combat ends.

These tools change the preview only; Done saves and Cancel restores the prior
layout. Snap, Group, and Gap preferences last for the current UI session.

## Presets and copying layouts (0.5.0)

- Enter Arrange mode, type a name beside **Save as**, and click **Save**.
  This saves the current preview to the account-wide library immediately.
  Saving the same name replaces that preset; Cancel does not undo a preset save.
- Open all your bags before saving. Closed bags that were never placed are not
  included, and a chat message says how many were left out.
- Pick a name from the **Preset** dropdown, then click **Load**.
  Loading changes only the preview. Choose Done to apply it or Cancel to undo.
- When you open the panel, the **Preset** box shows the preset your open bags
  match in the current bag style, if any. Bag sizes are not compared.
- A preset belongs to the bag style it was saved with, separate or combined.
  Picking one for the other style shows a warning, and **Load** changes nothing
  until you switch styles from the menu on the backpack's icon. Older presets
  that hold both styles load in either; save them again to set their style.
- To remove a preset, pick it, click **Delete**, then click **Confirm?**. Moving
  the mouse off the button calls it off. This deletes it for all your characters
  right away; Cancel does not bring it back. Your bags do not move.
- Pick another character from the **Copy from** dropdown, then click **Copy**
  to preview that character's last saved layout.
- Source characters must log into version 0.5.0 or later first. Log out or reload
  to write their layouts to disk before switching characters. Sharing is within
  the same WoW account/client installation, not between separate accounts.
- Presets include separate and combined bag positions already configured.
  They do not change your combined-bags setting, equipped bags, or UI scale.
- Coordinates adapt proportionally to the destination screen size. Different
  bag sizes may still need adjustment; preview the result before saving.
- Preset names are case-sensitive and limited to 40 characters. Presets and
  character copies remain independent after loading.

## Exact bag sizes, Campfire filter, and filter reset (0.11.0)

- Type a size from 50 to 150 for one bag or all bags in the new **Size** row, or
  click **Reset** for 100%.
- New **Campfire** filter for campfire kits and camp objects.
- Right-click the funnel to reset any filter. This replaces **All items**.
- The filter and settings icons stay visible in combat.
- Saving a preset says how many closed bags it leaves out.
- The top bag of a tall default stack no longer drops onto its neighbor, and
  bags recover after a layout error.

## Filters reset when the backpack closes (0.10.2)

- Closing the backpack or combined bag resets every bag filter.
  Closing another bag keeps the filter.

## Equipment filter fix (0.10.1)

- The **Equipment** bag filter now dims everything except gear. Bags, quivers,
  and ammo do not count as equipment.

## New settings panel, ready-made layouts, and preset tools (0.10.0)

- The `/fbm` panel is a movable window with checkboxes, a Gap slider, and
  dropdowns. Its close button and Escape work like Cancel.
- Seven ready-made layouts for separate bags in the **Layout** dropdown.
- Presets can be deleted, the **Preset** box shows the one your bags match, and
  presets remember which bag style they belong to.
- The reagent bag and key ring keep a separate spot for each bag style.
- The controls now hide in combat, and the drag bar stays on its bag at the
  screen edges.

## Minimap icon closes the panel (0.9.2)

- Click the minimap icon while the settings panel is open to save your layout
  and close the panel. Use **Cancel** to discard changes instead.

## Hidden drag bar with Always movable (0.9.1)

- With **Always movable** on, the drag area over each bag title no longer
  appears on hover or while dragging. Arrange mode still shows it.

## Reagent bag glue and key ring (0.9.0)

- Bags touching the combined backpack, such as the reagent bag, are glued to
  it: they move and resize with it and stay attached after reloads and presets.
- The key ring can be moved and saved like any other bag.
- New **Key ring with bags** setting (`/fbm keyring on|off`) opens and closes
  the key ring with your bags.

## Minimap button and bag-button toggle (0.8.0)

- Click the bag icon on the minimap to open the settings panel, and again to
  save and close it. Drag it to move it around the minimap edge, or hide it
  with `/fbm minimap hide`.
- Hide or show the bag header buttons from the panel or with
  `/fbm buttons hide|show`.

## Always movable and item-use fix (0.7.0)

- New **Always movable** setting (Arrange panel or `/fbm free on|off`): drag
  any bag by its title at any time; each drop saves immediately. Off by default.
- Fixed "Interface action failed because of an AddOn" when right-clicking a
  consumable in the bags.

## Handle scaling, group resize, and fixes (0.6.0)

- The **Drag to move** handle and its label now scale with each bag's own size.
- **Reset layout** also resets each bag back to its default (100%) size, not
  just its position.
- With **Group** on, resizing any bag now scales the whole group together,
  preserving relative spacing so bags can't grow into overlapping their
  neighbors.
- Fixed lag while dragging or resizing bags, and a crash that could occur when
  a bag frame was shown for the first time before Blizzard had anchored it.
- The drag handle and resize grip now stay in sync with a bag's real position
  if something else moves the frame afterward.

### Known conflicts
FrameUnlocker can fight with Forever Bag Mover over bag frame positioning,
since both addons try to control the same frames' movement. If you use
FrameUnlocker, exclude your bags from it (or disable it) to avoid position
fights with this addon.

## Compatibility status

This addon targets modern Blizzard container APIs on Forever 1.60.1.
New Arrange tools require in-game visual testing before release.
The TOC interface value `16001` matches its existing installed addons.
For future builds, run `/dump GetBuildInfo()` in game:
the fourth return value is the interface number. If needed, replace the TOC's
`## Interface:` value with that number and restart the client. Changing this
number only controls version recognition; it does not prove API compatibility.

Implementation reference: Blizzard UI source mirror, Mainline ContainerFrame.lua:
https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua

## In-game validation

- Enter Arrange mode, move bags, and choose Done. Reopen and reload: positions persist.
- Move bags and choose Cancel: the prior layout returns.
- Reset layout, then Cancel: saved positions return. Reset and Done: defaults persist.
- Check separate bags and combined bags, including reopening bags in a different order.
- Confirm other open bags stay in place when one moves.
- Enter combat while arranging: controls hide and return afterward.
- Change UI scale or resolution; verify drag highlights align with the title bars.
- Confirm bag names, close buttons, item actions, and sorting remain usable.

Mocked regression checks: `python tests/check_addon.py` (requires lupa, optionally
installed into `.test-deps`). Visual layout and combat taint need live-client testing.

## Development workflow

See [DEVELOPMENT.md](DEVELOPMENT.md) for local checks, in-game acceptance,
commit timing, and release preparation.

## Support

This addon is free. If you enjoy it and want to say thanks, you can
[buy me a coffee](https://buymeacoffee.com/colbyrobins).
