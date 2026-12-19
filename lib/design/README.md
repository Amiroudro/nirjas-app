# lib/design — the hidden shape engine

Screens never write a radius. They ask for a **role**; the engine decides
the outline.

```dart
AppSurface(role: SurfaceRole.card, child: ...)              // news row: box
AppSurface(role: SurfaceRole.cardSoft, child: ...)          // learning card
AppSurface(role: SurfaceRole.chip, onTap: pick, child: ...) // round chip
AppSurface(role: SurfaceRole.card, style: ShapeStyle.leaf, child: ...) // rare one-off
```

## Three levels of change (smallest first)

| I want…                                   | Do this                                                        |
| ----------------------------------------- | -------------------------------------------------------------- |
| ONE widget to look different              | `AppSurface(style: ShapeStyle.xxx)`                            |
| ONE screen / block to look different      | wrap it in `ShapeScope(config: ShapeConfig({...}), child: …)`  |
| EVERY card/button/… app-wide to change    | add one line to `lib/design/shape_config.dart`                 |

Nothing else changes. No screen file is edited for a look change.

## Vocabulary

* `ShapeStyle`: box, tag, small, medium, soft, round, leaf, cut, circle, brutal.
* `SurfaceRole`: card, cardSoft, button, chip, banner, dialog, input,
  media, badge. Pick by **meaning**, not looks. The app-wide config
  (`shape_config.dart`) maps nearly every role to `brutal` — sharp
  corners, 2px solid border, hard 3×3 offset shadow, no blur — and
  chips to `round` (the kit's occasional pill).
* `brutal` shadows: black on light, a cream offset outline on dark
  (black is invisible on black). Pressed state = no shadow (the
  pressing widget translates by the shadow offset, 90ms).
  `AppSurface` paints the shadow itself; roles that carried a
  shadow before keep it through `ShapeRole.shadowsFor`.

## Two vocabularies (known, unresolved)

`SurfaceRole`/`ShapeConfig` (this engine — the one screens use)
and `AppShapes`/`ShapeRole` (the older semantic layer in
`app_theme.dart`, read directly by theme-level widgets and by
`LearnSurface`/`MetaPill`) still coexist. The neobrutalist work
went through `SurfaceRole`/`ShapeConfig` because that is the
engine screens and `AppSurface` resolve through, and the one
config line changes every role at once. `AppShapes` radii were
left in sync (`brutal` radius 0 = `AppRadii.news`), but the two
layers were NOT unified — unifying them means touching every
theme-level widget and is a separate job, not a drive-by.
* Material buttons / dialogs / inputs (theme level, no BuildContext) read
  `ShapeConfig.active` (= `appShapeConfig`), so the one config line also
  changes them.

## Adding a new shape

1. Add a value to `ShapeStyle`.
2. Add its case to `radius` and `border()` in `shape_style.dart`.
3. Use it in `shape_config.dart` / `ShapeScope` / `style:`.
No other file changes. Add a line to `test/shape_engine_test.dart`.

## Adding a new role

Add to `SurfaceRole`, then `spec` (padding / border width) and
`defaultStyle`. Do not reuse a wrong role.

## Rules enforced by `tools/check_design_rules.py`

No `BorderRadius.circular/all/only`, `Radius.circular`, `BoxShape.circle`,
`CircleBorder()` or colour literals in `lib/screens` / `lib/widgets`
(except `app_theme.dart`). Run it before every commit; CI should too.

## Banner art (`banner_art.dart`)

Offline, generated, rights-free story banners (one motif per section,
seeded by story id so it never changes). Photos are optional on top: the
story screen tries a licensed image first, then this art.
