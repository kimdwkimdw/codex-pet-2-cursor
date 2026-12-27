# Elsa's artwork

[Pixel Elsa](../../skills/codex-pet-2-cursor/assets/template/Assets/elsa.webp) and [Realistic Elsa](../../skills/codex-pet-2-cursor/assets/template/Assets/elsa-realistic.webp) each have **141 poses**. Each set combines 73 original frames, [4 high reaches](../../skills/codex-pet-2-cursor/references/poses.md) and [64 new poses](../../skills/codex-pet-2-cursor/references/animation.md).

## Paw positions

Count pixels, columns and rows from zero at the top left. [Motion.h](../../skills/codex-pet-2-cursor/assets/template/Shared/Motion.h) handles cropping and mirroring.

| Look | High · entire PNG | Side · cell (7, 4) | Low · cell (7, 5) |
| --- | --- | --- | --- |
| Pixel | (772, 774) | (25, 117) | (22, 191) |
| Realistic | (726, 714) | (25, 71) | (18, 192) |

## Rebuild the atlases

Use the [eight original sheets](poses/) to reproduce the release artwork. Run these commands from the repository root with ImageMagick 7. The release used 7.1.2-35.

```sh
out=$(mktemp -d)
for style in Pixel Real; do
  python3 skills/codex-pet-2-cursor/scripts/atlas.py \
    "examples/elsa/poses/Play$style.png" "examples/elsa/poses/Roll$style.png" \
    "examples/elsa/poses/Touch$style.png" "examples/elsa/poses/Travel$style.png" \
    --out "$out/Actions$style.png"
  magick compare -metric AE "$out/Actions$style.png" \
    "skills/codex-pet-2-cursor/assets/template/Assets/Actions$style.png" null:
done
```

Each comparison must report zero different pixels. PNG file hashes can vary by encoder.

## Scene and sound

- ImageGen produced the extra poses and [Seoul rooftop](../../skills/codex-pet-2-cursor/assets/template/Assets/Rooftop.png). The rooftop appears only in previews.
- [Effects.h](../../skills/codex-pet-2-cursor/assets/template/Shared/Effects.h) draws the yarn, hearts, stars and volume meter.
- [Icon.swift](../../skills/codex-pet-2-cursor/assets/template/Tools/Icon.swift) uses the wave frame at column 2, row 3.
- Sound generated [Meow.wav](../../skills/codex-pet-2-cursor/assets/template/Assets/Meow.wav) (1.1 seconds, mono, 44.1 kHz, +7 dB). The app starts with sound off.

<details>
<summary>Rooftop prompt</summary>

```text
Use case: illustration-story
Asset type: a wide pixel art background for the playable preview in a desktop cat app. Landscape panoramic aspect ratio 2.6:1, full-bleed, edge to edge.
Draw a beautiful quiet Seoul rooftop at blue hour in crisp handcrafted pixel art like a gorgeous cozy 16 bit indie game. A sliced warm butter-yellow crescent moon in the top right at 78% x, 22% y, luminous scattered few pixel stars and two sweeping thin peach cloud wisps against a deep indigo blue to muted periwinkle sky. Silhouettes of city apartment blocks, a few tiny glowing apricot windows, layered misty violet mountain shapes and a tiny lit Namsan tower to the left near x=20%, NOT in the center. A low flat dark midnight navy rooftop ledge with a slim lilac highlight across its top, as a side-on platform at 82% image height, runs straight across the bottom. A couple of charming potted trailing plants in terracotta at the extreme edges on top of the ledge. Keep the platform clear and the central 60% of the image simple, open and muted to later place a small white character walking on the platform. Distinct chunky pixel clusters with controlled dithering. Flat graphic pixel art. No cats, no people, no animals, no characters, no text, no UI or logo, no border or frame.
```

</details>
