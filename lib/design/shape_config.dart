/// THE ONE FILE TO EDIT TO CHANGE THE LOOK OF SHAPES.
///
/// Every box, card, button, chip, banner, dialog and input in
/// Nirjas asks the shape engine for its outline. The engine
/// answers from [appShapeConfig]. An empty config means "use each
/// role's default" — which is the current look (boxes for news,
/// soft 14px (md) for learning, round chips). You only add a line here when
/// you want a role to look different EVERYWHERE.
///
/// Examples (uncomment / copy one line):
///   SurfaceRole.card:     ShapeStyle.soft,   // every news card goes soft
///   SurfaceRole.button:   ShapeStyle.round,  // every button becomes a pill
///   SurfaceRole.banner:   ShapeStyle.leaf,   // leaf-shaped story banners
///   SurfaceRole.cardSoft: ShapeStyle.cut,    // cut-corner learning cards
///
/// For ONE place only (a promo section, one screen), do not edit this
/// file: wrap that subtree in `ShapeScope(config: ..., child: ...)` or
/// pass `style:` to a single `AppSurface`. See lib/design/README.md.
///
/// NEOBRUTALIST (2026-11-28, Figma kit "140+ Neobrutalist
/// Components"): nearly every role is [ShapeStyle.brutal] — sharp
/// corners (radius 0), a 2px solid border, a hard 3×3 offset
/// shadow with no blur (black on light, a cream offset outline on
/// dark — see [NeoShadows]). Chips stay [ShapeStyle.round]: the
/// kit's occasional rounded pill. The banner keeps its soft hero
/// corners from 2.1? No — it is brutal now too (sharp, full-bleed);
/// the old `banner: soft` override is gone.
library;

import 'shape_style.dart';

/// Global overrides — the neobrutalist look, app-wide.
/// Roles not listed keep their [SurfaceRole.defaultStyle].
const ShapeConfig appShapeConfig = ShapeConfig({
  SurfaceRole.card: ShapeStyle.brutal,
  SurfaceRole.cardSoft: ShapeStyle.brutal,
  SurfaceRole.button: ShapeStyle.brutal,
  SurfaceRole.chip: ShapeStyle.round,
  SurfaceRole.banner: ShapeStyle.brutal,
  SurfaceRole.dialog: ShapeStyle.brutal,
  SurfaceRole.input: ShapeStyle.brutal,
  SurfaceRole.media: ShapeStyle.brutal,
  SurfaceRole.badge: ShapeStyle.brutal,
});
