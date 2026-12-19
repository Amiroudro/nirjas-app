/// Phase 1 token sheet: the Guide §4 tokens rendered as a gallery.
///
/// Light + dark + Extra large (the app's 1.3 font-scale step).
/// First run creates the goldens:
///   flutter test test/token_sheet_test.dart --update-goldens
/// Then READ every PNG in test/goldens/token-sheet/ yourself and fix
/// any overflow, invisible text or clipped label before reporting.
///
/// The sheet avoids the phrase 'শুভ সকাল' (the known golden flake in
/// the test harness). All text here is theme-driven: the same widget
/// renders both themes from the tokens.
///
/// Hand-made feel (Rudro 2026-11-27 17:50: "more amazingly unique,
/// interactive, uncommon and very premium"; Medium neo-brutalism
/// how-to): the STICKERS section (§7.4/§7.12 tilted tags) and the
/// pressed-state pair under PRESS STATES show that feel — exactly on
/// the guide tokens, no brighter colours, no gradients, no neon.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/widgets/app_theme.dart';

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body
    // is Noto Sans Bengali now; picker fonts load below.
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
}

/// One colour row: swatch + name + hex + an "Aa" in the pairing the
/// token is used with (ink text on category fills, on-accent text on
/// the accent fill, muted text on ground/surface).
class _ColourRow extends StatelessWidget {
  final String name;
  final String hex;
  final Color fill;
  final Color sampleText;

  const _ColourRow(this.name, this.hex, this.fill, this.sampleText);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 32,
            decoration: BoxDecoration(
              color: fill,
              border: Border.all(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkInk
                    : AppColors.ink,
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(offset: Offset(2, 2)),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              'Aa',
              style: TextStyle(
                fontFamily: AppType.bodyFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: sampleText,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Text(
              name,
              style: AppType.body.copyWith(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkInk
                    : AppColors.ink,
              ),
            ),
          ),
          Text(
            hex,
            style: AppType.caption.copyWith(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.darkMuted
                  : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.s16,
        bottom: AppSpacing.s8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AppType.label.copyWith(
                color: dark ? AppColors.darkInk : AppColors.ink,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 2,
              color: dark ? AppColors.darkInk : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The token sheet itself. Reads every value from the theme tokens,
/// so the light and dark shots differ only by brightness.
class TokenSheet extends StatelessWidget {
  const TokenSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.darkInk : AppColors.ink;
    final ground = dark ? AppColors.darkGround : AppColors.ground;
    final surface = dark ? AppColors.darkSurface : AppColors.surface;
    final muted = dark ? AppColors.darkMuted : AppColors.muted;
    final sage = dark ? AppColors.darkSage : AppColors.sage;
    final sky = dark ? AppColors.darkSky : AppColors.sky;
    final sand = dark ? AppColors.darkSand : AppColors.sand;
    final blush = dark ? AppColors.darkBlush : AppColors.blush;
    final accent = dark ? AppColors.darkAccent : AppColors.accent;
    final onAccent = dark ? AppColors.darkOnAccent : AppColors.onAccent;

    Widget shadowBlock(String label, List<BoxShadow> shadows) {
      return Container(
        width: 104,
        height: 64,
        decoration: BoxDecoration(
          color: surface,
          border: Border.all(color: ink, width: 2),
          borderRadius:
              const BorderRadius.all(Radius.circular(AppRadii.md)),
          boxShadow: shadows,
        ),
        alignment: Alignment.center,
        child: Text(label, style: AppType.label.copyWith(color: ink)),
      );
    }

    Widget radiusBlock(String label, double radius) {
      return Container(
        width: 104,
        height: 48,
        decoration: BoxDecoration(
          color: sand,
          border: Border.all(color: ink, width: 2),
          borderRadius: BorderRadius.all(Radius.circular(radius)),
        ),
        alignment: Alignment.center,
        child: Text(label, style: AppType.label.copyWith(color: ink)),
      );
    }

    /// Tilted hand-drawn sticker (§7.4/§7.12): 2px ink stroke, hard
    /// 2×2 shadow, slight tilt. Ink text on every category fill.
    Widget sticker(String label, Color fill, double angle) {
      return Transform.rotate(
        angle: angle,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s8,
          ),
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: ink, width: 2),
            borderRadius:
                const BorderRadius.all(Radius.circular(AppRadii.sm)),
            boxShadow: dark ? AppShadows.smallDark : AppShadows.small,
          ),
          child: Text(label, style: AppType.label.copyWith(color: ink)),
        ),
      );
    }

    /// Pressed state (§4.5, 90ms press): the button drops 3px and
    /// its hard shadow disappears. Same fill, border and label as the
    /// resting state — only the offset and the shadow change.
    Widget pressBlock(String label, bool pressed) {
      return Transform.translate(
        offset: pressed ? const Offset(3, 3) : Offset.zero,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s12,
          ),
          decoration: BoxDecoration(
            color: accent,
            border: Border.all(color: ink, width: 2),
            borderRadius:
                const BorderRadius.all(Radius.circular(AppRadii.md)),
            boxShadow: pressed
                ? null
                : (dark ? AppShadows.defaultsDark : AppShadows.defaults),
          ),
          child: Text(
            label,
            style: AppType.bodyStrong.copyWith(color: onAccent),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: ground,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('নির্যাস', style: AppType.displayL.copyWith(color: ink)),
            Text(
              'Token sheet · Guide §4 · Phase 1',
              style: AppType.caption.copyWith(color: muted),
            ),
            const _SectionLabel('COLOURS'),
            _ColourRow('ink', dark ? '#FFF6E5' : '#000000', ink, ground),
            _ColourRow(
                // D5-1 (AMOLED, 2026-11-28): dark ground/surface are
                // true black #000000 (was #151A1D / #1F262A).
                'ground', dark ? '#000000' : '#FFF6E5', ground, ink),
            _ColourRow(
                'surface', dark ? '#000000' : '#FFFFFF', surface, ink),
            _ColourRow(
                'muted', dark ? '#C2C2C2' : '#4D4D4D', muted, surface),
            _ColourRow('sage', dark ? '#245C36' : '#2FA84F', sage, ink),
            _ColourRow('sky', dark ? '#24486B' : '#4CC9F0', sky, ink),
            _ColourRow('sand', dark ? '#6B5F2E' : '#FFCD29', sand, ink),
            _ColourRow('blush', dark ? '#6E3F3B' : '#E78151', blush, ink),
            _ColourRow(
                'accent', dark ? '#FF5C8D' : '#FF5C8D', accent, onAccent),
            _ColourRow('on-accent', dark ? '#000000' : '#000000', onAccent,
                accent),
            const _SectionLabel('TYPE SCALE'),
            // Hero number in ink, as the real screens use it (home
            // hero figure): pink accent as text on cream is 2.93:1,
            // below even the 3:1 large-text bar, so the sheet must
            // not demo it in accent.
            Text('৩৬%', style: AppType.heroNumber.copyWith(color: ink)),
            Text('আজকের খবর',
                style: AppType.displayL.copyWith(color: ink)),
            Text("Today's news",
                style: AppType.displayL.copyWith(color: ink)),
            Text('পোশাক শ্রমিকদের মজুরি বেড়েছে',
                style: AppType.displayM.copyWith(color: ink)),
            Text('বাংলাদেশ ব্যাংক রিজার্ভ চুরির তদন্ত',
                style: AppType.title.copyWith(color: ink)),
            Text(
              'প্রতিবাদের পর ন্যূনতম মজুরি ১২,৫০০ থেকে ১৭,০০০ টাকা করা হয়েছে।',
              style: AppType.body.copyWith(color: ink),
            ),
            Text('বৃদ্ধি ৩৬ শতাংশ।',
                style: AppType.bodyStrong.copyWith(color: ink)),
            Text('উৎস: দ্য ডেইলি স্টার · ২৭ নভেম্বর ২০২৬',
                style: AppType.caption.copyWith(color: muted)),
            Text('অর্থনীতি', style: AppType.label.copyWith(color: ink)),
            const _SectionLabel('SHADOWS'),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                shadowBlock(
                    'small 2×2', dark ? AppShadows.smallDark : AppShadows.small),
                shadowBlock('default 3×3',
                    dark ? AppShadows.defaultsDark : AppShadows.defaults),
                shadowBlock('large 5×5',
                    dark ? AppShadows.largeDark : AppShadows.large),
              ],
            ),
            const _SectionLabel('RADII'),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                radiusBlock('sm 8', AppRadii.sm),
                radiusBlock('md 14', AppRadii.md),
                radiusBlock('pill 999', AppRadii.pill),
              ],
            ),
            const _SectionLabel('SPACING'),
            Text('4 · 8 · 12 · 16 · 20 · 24 · 32 · 48',
                style: AppType.body.copyWith(color: ink)),
            const _SectionLabel('STICKERS'),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                sticker('৩৬% বৃদ্ধি', sand, -0.05),
                sticker('নতুন', blush, 0.04),
                sticker('অর্থনীতি', sky, -0.03),
              ],
            ),
            const _SectionLabel('PRESS STATES'),
            Row(
              children: [
                FilledButton(
                  onPressed: () {},
                  child: const Text('প্রাথমিক'),
                ),
                const SizedBox(width: AppSpacing.s8),
                OutlinedButton(
                  onPressed: () {},
                  child: const Text('দ্বিতীয়'),
                ),
                const SizedBox(width: AppSpacing.s8),
                const FilledButton(
                  onPressed: null,
                  child: Text('নিষ্ক্রিয়'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                pressBlock('পড়া শেষ', false),
                const SizedBox(width: AppSpacing.s16),
                pressBlock('পড়া শেষ', true),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              'স্বাভাবিক · চাপা: ছায়া মিলিয়ে যায়, বোতাম ৩px নেমে আসে',
              style: AppType.caption.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                Switch(value: true, onChanged: (_) {}),
                const SizedBox(width: AppSpacing.s8),
                ChoiceChip(
                  label: const Text('নির্বাচিত'),
                  selected: true,
                  onSelected: (_) {},
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            const TextField(
              decoration: InputDecoration(hintText: 'খুঁজুন…'),
            ),
            const SizedBox(height: AppSpacing.s12),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s12),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(
                  color: AppFocus.ringColor(
                      dark ? Brightness.dark : Brightness.light),
                  width: AppFocus.ringWidth,
                ),
                borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.md)),
              ),
              child: Text(
                'ফোকাস রিং · 3px accent (sky fails 3:1 — see report)',
                style: AppType.body.copyWith(color: ink),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s12,
                vertical: AppSpacing.s8,
              ),
              color: ink,
              child: Text(
                'আজকের শব্দ: অনুপ্রবেশ · সিলেবাস কভার ০%',
                style: AppType.body.copyWith(
                  color: sand,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
          ],
        ),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  Future<void> shot(
    WidgetTester tester,
    String name, {
    bool dark = false,
    double textScale = 1.0,
    Size size = const Size(390, 1900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const TokenSheet(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/token-sheet/$name.png'),
    );
  }

  group('phase 1 token sheet', () {
    testWidgets('token sheet light', (t) async {
      await shot(t, 'token_sheet_light');
    });
    testWidgets('token sheet dark', (t) async {
      await shot(t, 'token_sheet_dark', dark: true);
    });
    testWidgets('token sheet light XL', (t) async {
      await shot(
        t,
        'token_sheet_light_xl',
        textScale: 1.3,
        size: const Size(390, 2400),
      );
    });
  });
}
