/// Palette-aware colour-token resolution for the Dynamic UI
/// Engine style system (P1).
///
/// Style colour refs may be hex (custom colours beyond the
/// palettes — resolved by the engine itself) or `token:<name>`,
/// resolved here against the active palette + brightness so
/// token-styled components follow palette/theme changes live.
library;

import 'package:flutter/material.dart';

import '../ui_engine/ui_engine.dart';
import 'app_theme.dart';

/// Resolves a style colour token against the active palette.
Color? nirjasColorToken(String token, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return switch (token) {
    'accent' => AppColors.accentFor(brightness),
    'primary' => AppColors.primaryFor(brightness),
    'ink' => AppColors.inkFor(brightness),
    'muted' => AppColors.secondaryFor(brightness),
    'surface' => AppColors.surfaceFor(brightness),
    'surfaceSoft' => AppColors.surfaceSoftFor(brightness),
    'ground' => AppColors.groundFor(brightness),
    'sage' => AppColors.sageFor(brightness),
    'sky' => AppColors.skyFor(brightness),
    'sand' => AppColors.sandFor(brightness),
    'blush' => AppColors.blushFor(brightness),
    'success' => AppColors.successFor(brightness),
    'error' => AppColors.errorFor(brightness),
    'info' => AppColors.infoFor(brightness),
    'shadow' => AppColors.shadowColorFor(brightness),
    'transparent' => Colors.transparent,
    _ => dark ? Colors.white : Colors.black,
  };
}

/// Wraps [child] so engine-rendered subtrees resolve token
/// colour refs against the active palette.
Widget nirjasStyleScope(Widget child) =>
    UiStyleScope(colorResolver: nirjasColorToken, child: child);

/// Editor colour swatches: palette tokens first (they follow
/// theme changes), then a curated hex set. The editor groups
/// them semantically (theme colours / more colours) and shows
/// the NAME under each swatch (M2 grammar) — labels must be
/// human colour names in the reader's language, never token ids.
/// Users can also type any hex value behind the editor's
/// advanced toggle (custom colours).
const List<(String, String)> nirjasStyleSwatches = [
  ('token:accent', 'Accent'),
  ('token:primary', 'Primary'),
  ('token:ink', 'Ink'),
  ('token:surface', 'Surface'),
  ('token:surfaceSoft', 'Soft surface'),
  ('token:sage', 'Sage'),
  ('token:sky', 'Sky'),
  ('token:sand', 'Sand'),
  ('token:blush', 'Blush'),
  ('token:success', 'Success'),
  ('token:error', 'Error'),
  ('token:info', 'Info'),
  ('#177245', 'Deep green'),
  ('#1D4ED8', 'Blue'),
  ('#B45309', 'Amber'),
  ('#6D28D9', 'Purple'),
  ('#C21856', 'Rose'),
  ('#0F766E', 'Teal'),
  ('#111111', 'Near black'),
  ('#FFFFFF', 'White'),
];

/// Bundled font families offered in the style editor.
const List<String> nirjasStyleFonts = [
  'AnekBangla',
  'NotoSansBengali',
  'NotoSerifBengali',
  'Lipishree',
  'Kalpana',
  'Atma',
  'Gelasio',
];

/// Swatches with labels in the reader's language (M2).
List<(String, String)> nirjasStyleSwatchesFor(String lang) {
  if (lang != 'bn') return nirjasStyleSwatches;
  const bn = {
    'token:accent': 'অ্যাকসেন্ট',
    'token:primary': 'প্রধান রং',
    'token:ink': 'কালি',
    'token:surface': 'পৃষ্ঠ',
    'token:surfaceSoft': 'নরম পৃষ্ঠ',
    'token:sage': 'সবুজাভ',
    'token:sky': 'আকাশি',
    'token:sand': 'বালি-হলুদ',
    'token:blush': 'হালকা লাল',
    'token:success': 'সফল',
    'token:error': 'ভুল',
    'token:info': 'তথ্য',
    '#177245': 'গাঢ় সবুজ',
    '#1D4ED8': 'নীল',
    '#B45309': 'অ্যাম্বার',
    '#6D28D9': 'বেগুনি',
    '#C21856': 'গোলাপি',
    '#0F766E': 'টিল',
    '#111111': 'প্রায় কালো',
    '#FFFFFF': 'সাদা',
  };
  return [
    for (final (ref, label) in nirjasStyleSwatches)
      (ref, bn[ref] ?? label),
  ];
}
