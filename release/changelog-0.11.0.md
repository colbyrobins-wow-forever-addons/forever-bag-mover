# 0.11.0

**Exact bag sizes**

- The `/fbm` panel has a new **Size** row. Pick one bag or **All bags**, type a
  number from 50 to 150, and click **Set**. **Reset** goes back to 100%. Dragging
  a corner still works. Thanks to armrule for the idea!

**Campfire filter**

- A new **Campfire** filter highlights campfire kits and the camp objects you
  place beside a campfire.

**Easier filters**

- Right-click the filter button to reset any filter, even in combat. This
  replaces **All items** in the list. Picking the active filter again also
  clears it.
- The filter and settings buttons now stay visible in combat. The filter list
  and layout changes still wait until combat ends.

**Presets**

- Saving a preset now tells you when closed bags are not included. Open all your
  bags and save again to include them.

**Fixes**

- The top bag no longer drops onto the one below it when you first move or
  resize a bag in a tall default stack, such as after **Reset layout**.
- Bags and presets keep working after an error while a bag is being placed or
  resized. Before, they could stay stuck until a reload.

Targets Forever beta 1.60.1, interface 16001. The mocked regression suite passes in CI.
