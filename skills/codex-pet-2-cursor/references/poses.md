# Paw calibration

Both Elsa sheets include calibrated contacts. Keep the built-in crop for Pixel Elsa.

## Measure a new pet

1. Set `cursor` as shown in [the skill](../SKILL.md). Replace `Milo` with the pet folder name or `pet.json` path.
2. Export the wave frame.

   ```sh
   work=$(mktemp -d)
   python3 "$cursor" inspect Milo --out "$work/wave.png"
   ```

3. Measure the center of the raised paw, wing or tool in source pixels. Check the image yourself. The script rejects transparent pixels but cannot identify the paw.

Count from zero at the top left. X increases to the right. Y increases down.

| Option | Origin | Contact |
| --- | --- | --- |
| `--tip X Y` | 192 × 208 wave frame | Column 2, row 3 of the original sheet |
| `--reach FILE X Y` | Entire 1254 × 1254 image | Bottom-right cell, X 651–938 and Y 627–1250 |
| `--actions FILE SIDE_X SIDE_Y LOW_X LOW_Y` | Each 192 × 208 cell | Column 7, row 4 for side and row 5 for low. Use the left half of each cell. |

For a second pet, use `--tip2`, `--reach2` and `--actions2`.

## High reach

An offline draft uses wave frames 0, 1, 2, 2. For full motion, add the high reach and [action sheet](animation.md). If no reach sheet matches, use the pet's wave and gaze frames with this prompt.

> Keep the supplied pet's exact face, anatomy, coat, proportions and rendering style. Make a transparent square 2 by 2 sprite atlas of the same seated pet facing upper left. Each cell has identical scale, fixed hips, grounded feet and a clear silhouette. Reading order: tuck one forepaw, lift that paw, reach up and left, visibly press with a splayed paw pad at ear height and gently squint. Keep the extended pad on the left of the body. Leave margins around every pose. No button, cursor, text, background, grid, shadows or effects.

Save a transparent PNG. In each 627 × 627 cell, check the 576 × 624 crop starting at (24, 0). Keep ears, paw and tail inside the crop.

## Verify contact

Run `make test` to check sizes 36, 64 and 96. Run `make preview` and check the close-button video at 1.2, 1.6 and 2.3 seconds. The paw must touch the pointer tip during the hold and retract after release. The renderer mirrors the pose.

For a live test, use a disposable window. Never send a click to another app.
