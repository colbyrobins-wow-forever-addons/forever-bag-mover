# 0.11.0 - 2027-01-01

- New **Campfire** bag filter, at the top of the filter list. It highlights
  campfire kits and the camp objects you place beside a campfire for buffs,
  crafting, and services.
- New **Size** box in the `/fbm` panel: type an exact bag size from 50 to 150
  percent for one bag or for all of them, or click **Reset** for 100 percent.
  Dragging a corner still works.
- Fixed the top bag dropping onto the one below it when you first move or resize
  a bag in a tall default stack, such as after **Reset layout**.
- Right-click the filter button to reset any filter, even in combat. The
  button's tooltip says so, and picking the active filter again also clears it.
- Removed **All items** from the filter list, since resetting replaces it.
- The filter and settings buttons now stay visible in combat. The filter list
  and layout changes still wait until combat ends.
- Fixed bags no longer moving, and presets no longer applying, for the rest of
  the session after an error while a bag was being placed or resized.
- Saving a preset now tells you when closed bags are not included, so you can
  open all your bags and save again.

# 0.10.2 - 2026-12-29

- Closing the backpack or combined bag now resets every bag filter to **All
  items**. Before, Food, Drinks, and Potions were lost while the other filters
  stayed on, and the filter button could still name a filter that was off.

# 0.10.1 - 2026-12-29

- Fixed the **Equipment** filter, which dimmed nothing. It now dims everything
  except gear; bags, quivers, and ammo no longer count as equipment.

# 0.10.0 - 2026-12-28

- Redesigned `/fbm` panel, grouped into **Arrange**, **Saved layouts**, and
  **Settings**, with notes on what Cancel undoes and what saves immediately.
- On/off options are now checkboxes, and **Gap** is a slider.
- Presets and characters are now picked from dropdown lists instead of clicking
  through them one at a time.
- The panel can be dragged anywhere and remembers its position per character.
  Its new close button and Escape discard layout changes, like **Cancel**.
- The reagent bag and key ring now keep a separate spot for each bag style, so
  a separate-bag layout no longer leaves the reagent bag far from the combined
  bag. Both sit beside the combined bag, side by side, unless you drag them
  away. If you had placed one apart from the combined bag before, drag it there
  once more.
- A bag attached to the combined bag no longer covers it at the screen edge; it
  moves to a free side until there is room again.
- Fixed the settings panel and drag bars staying open in combat. They now hide
  when combat starts and return, with unsaved changes, when it ends.
- Fixed the "Drag to move" bar sliding off its bag at the screen edges.
- The **Preset** box now shows which preset your bags match, also after a reload.
- Presets now remember whether they were saved with separate bags or the combined
  bag. Picking one for the other kind shows a warning, and loading it changes
  nothing until you switch.
- The **Save as** box clears after saving and is no longer filled in when you
  pick a preset. To replace a preset, type its name again.
- Saved presets can now be deleted: pick one, click **Delete**, and click again
  to confirm.
- Seven ready-made layouts for separate bags, in a new **Layout** dropdown:
  Classic Stack, Bottom Row, Corner Block, L-Shape, Split Sides, One Apart, and
  Center Grid. They keep clear of right-side action bars, including bars you
  moved in Edit Mode.

# 0.9.2 - 2026-12-20

- Clicking the minimap icon while the settings panel is open now saves your
  layout and closes the panel. Use **Cancel** to discard changes instead.

# 0.9.1 - 2026-12-13

- With **Always movable** on, the drag area over each bag title no longer
  appears when you hover or drag it; bags move without showing the
  "Drag to move" bar. Arrange mode still shows the bar.

# 0.9.0 - 2026-11-26

- Bags touching the combined backpack, such as the reagent bag, are now glued
  to it: they move with it, follow it when it is resized, and stay attached
  after a reload or relog. Presets and character copies keep the glue. Drag a
  bag away from the backpack to unglue it.
- The key ring can now be moved and saved like any other bag, and can be glued
  to the combined backpack too.
- New **Key ring with bags** setting (Arrange panel or `/fbm keyring on|off`):
  opens the key ring with your bags and closes it with them. Off by default.

# 0.8.0 - 2026-11-11

- New minimap button: click the bag icon at the lower-left edge of the minimap
  to open the `/fbm` settings panel. It stays available when bag buttons are
  hidden; opening the panel is still blocked during combat. Drag the icon to
  move it around the minimap edge; its position saves per character.
- New **Minimap icon: Shown/Hidden** toggle in the `/fbm` panel, also available
  as `/fbm minimap hide|show`. Saves per character and works in combat.
- New **Bag buttons: Shown/Hidden** toggle in the `/fbm` panel, also available
  as `/fbm buttons hide|show`, to hide the padlock/settings and filter buttons
  on the bags. Saves per character and persists after reload.

# 0.7.0 - 2026-11-07

- New **Always movable** setting (Arrange panel or `/fbm free on|off`): drag any
  bag by its title at any time without entering Arrange mode. The drag area is
  invisible until hovered, and each drop saves immediately. While it is on, the
  padlock becomes a sliders button that opens the Arrange panel. Off by default.
- Fix "Interface action failed because of an AddOn" when right-clicking a
  consumable in the bags. Category filters now dim items with their own overlay
  instead of calling Blizzard's item-button search code, which tainted item use.

# 0.6.0

- Scale the "Drag to move" handle and its label with each bag's individual size.
- Reset layout now also resets each bag back to its default size, not just its position.
- Reduce lag while dragging or resizing bags by skipping redundant handle/grip
  updates when nothing about that bag changed.
- Fix a crash when a bag frame is shown for the first time, before Blizzard has
  anchored it.
- Keep the drag handle and resize grip in sync with a bag's real position,
  including when something else moves the frame after the fact.
- With Group: On, resizing any bag now scales the whole group together so
  relative spacing is preserved and bags can no longer grow into overlapping
  their neighbors.

Known conflicts: FrameUnlocker can fight with Forever Bag Mover over bag frame
positioning, since both addons try to control the same frames' movement. If
you use FrameUnlocker, exclude your bags from it (or disable it) to avoid
position fights with this addon.

# 0.5.0

- Save named presets in an account-wide library and load them on alts.
- Copy another character's last saved layout through the Arrange panel.
- Preview loaded layouts before committing with Done; Cancel restores the prior layout.
- Adapt copied positions to the destination screen size.
- Preserve independent separate-bag and combined-bag positions in snapshots.
- Saving a preset with the same name replaces it. Source characters must load
  this version and log out or reload before their layouts are available to alts.

Validated with Lua 5.1 and mocked game APIs. In-game UI and cross-character
SavedVariables persistence still need live-client verification.

# 0.4.0

- Snap bags to screen edges and neighboring bags, with visible alignment guides.
- Hold Alt to temporarily bypass snapping or turn snapping off in Arrange mode.
- Preview Row, Column, and Grid layouts with adjustable spacing.
- Move all open bags as a group while preserving their spacing and screen bounds.
- Keep all layout changes reversible through Cancel until saved with Done.
- Reject layouts that cannot fit rather than leaving bags off-screen.

Validated with geometry and mocked WoW regression checks. In-game visual and
interaction testing is still needed for these new tools.

# 0.3.6

- Restore saved positions when ordinary bag windows open or relayout in combat.
- Continue blocking dragging and layout editing during combat.
- Defer protected-frame positioning until combat ends.

# 0.3.5

- Increase padlock contrast with a dark backing, gold outline, and larger bright icon.
- Give drag areas a solid blue backing, gold outline, and white text.
- Use "Drag to move" labels where space permits.

# 0.3.4

- Replace the header text button with a compact gold padlock beside the close button.
- Show an open shackle when movement is enabled and action tooltips on hover.
- Soften drag highlights and keep them clear of the padlock.

# 0.3.3

- Restore the Move/Lock button directly when the backpack opens.
- Draw the toggle above bag header artwork.
- Add a regression check for closing and reopening without an inventory update.

# 0.3.2

- Label the single backpack toggle Move/Lock to make its global behavior clear.
- Clicking Move enables dragging all bags; Lock saves and locks all bags.

# 0.3.1

- Add an Arrange/Done toggle inside the backpack and combined-bag header.
- Anchor it at TOPLEFT (55, -2) to avoid overlapping the bag above.
- Keep title-bar drag highlights clear of the toggle.

# 0.3.0

- Replace permanent per-bag buttons with a single Arrange bags mode.
- Use highlighted title areas to drag bags, with Done, Cancel, and Reset layout.
- Preview edits without saving until Done; Cancel restores the saved layout.
- Hide controls outside Arrange mode and temporarily during combat.
- Keep existing positions and legacy slash-command aliases.

Validated with mocked WoW APIs; in-game visual checks are still required.

# 0.2.0

- Move and lock each separate inventory bag independently.
- Save positions by bag slot, including when bags open in a different order.
- Preserve a separate combined-bag position and migrate existing saved positions.
- Keep other visible bags in place when dragging one bag.
- `/fbm lock`, `/fbm unlock`, and `/fbm reset` apply to all bags.

Validated with mocked WoW APIs; live-client verification is still required.
