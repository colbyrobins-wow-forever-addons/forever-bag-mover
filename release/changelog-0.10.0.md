# 0.10.0

**New settings window**

- `/fbm` now opens a movable window with checkboxes, a **Gap** slider, and
  dropdown lists. It remembers its position per character. The close button and
  Escape discard layout changes, like **Cancel**.

**Ready-made layouts for separate bags**

- Pick Classic Stack, Bottom Row, Corner Block, L-Shape, Split Sides, One Apart,
  or Center Grid from the new **Layout** dropdown. They keep clear of right-side
  action bars, including bars you moved in Edit Mode.

**Easier presets**

- Delete a preset with the new **Delete** button.
- The **Preset** box shows which preset your bags match, also after a reload.
- Presets remember whether they were saved with separate bags or the combined
  bag. Picking one for the other kind shows a warning, and loading it changes
  nothing until you switch. Save older presets again to set their kind.
- The **Save as** box clears after saving.

**Reagent bag and key ring**

- Both keep a separate spot for separate bags and for the combined bag. Next to
  the combined bag they sit side by side and move with it, unless you drag them
  away. If you had placed one apart from the combined bag before, drag it there
  once more.
- A bag attached to the combined bag no longer covers it at the screen edge.

**Fixes**

- The settings window and drag bars now hide when combat starts and return, with
  unsaved changes, when it ends.
- The "Drag to move" bar no longer slides off its bag at the screen edges.

Targets Forever beta 1.60.1, interface 16001. The mocked regression suite passes locally.
