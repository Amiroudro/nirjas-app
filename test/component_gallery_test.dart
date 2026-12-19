/// Phase 2 component gallery: every Guide §7 component, all states,
/// light + dark + Extra large (the app's 1.3 font-scale step).
/// First run creates the goldens:
///   flutter test test/component_gallery_test.dart --update-goldens
/// Then READ every PNG in test/goldens/component-gallery/ yourself and
/// fix any overflow, invisible text or clipped label before reporting.
///
/// The gallery avoids the phrase 'শুভ সকাল' (the known golden flake
/// in the test harness). All text here is theme-driven: the same
/// widget renders both themes from the tokens. The gallery is a TEST
/// harness render only — it is NOT added to the production navigation
/// (Phase 2 scope: no new user-facing route).
///
/// Behaviour tests (§11) live in the same file, below the goldens:
/// target sizes, accordion semantics + exclusivity, tier switch,
/// answer selection, ticker pause + reduce-motion, compact density,
/// focus ring, dialog and toast helpers.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body is Noto Sans Bengali now; picker fonts load below.
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
  // Material Icons are NOT a bundle asset, so the harness renders every
  // Icon as an empty square unless the SDK font is loaded. Load it from
  // the Flutter SDK cache when present; if the path is absent (another
  // machine), skip quietly — the tests still pass, the goldens just show
  // tofu squares for icons.
  final home = Platform.environment['HOME'];
  final iconsFile = File(
    home == null
        ? '../../../tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
        : '$home/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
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

/// One density demo row: body text + a caption under it. In Compact
/// the caption hides and the body drops to 15 sp (§8.4).
class _DensityRow extends StatelessWidget {
  final String title;
  final String caption;

  const _DensityRow(this.title, this.caption);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: NirjasDensity.vPadding(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceFor(brightness),
        border: Border.all(color: AppColors.inkFor(brightness), width: 2),
        borderRadius:
            const BorderRadius.all(Radius.circular(AppRadii.md)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: NirjasDensity.bodyStyle(context)
                .copyWith(color: AppColors.inkFor(brightness)),
          ),
          if (NirjasDensity.captionVisible(context)) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              caption,
              style: AppType.caption
                  .copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// The gallery itself. Stateful only for the interactive demos
/// (tier switch, chips, answer tap, bottom nav).
class ComponentGallery extends StatefulWidget {
  const ComponentGallery({super.key});

  @override
  State<ComponentGallery> createState() => _ComponentGalleryState();
}

class _ComponentGalleryState extends State<ComponentGallery> {
  NirjasTier _tier = NirjasTier.min2;
  int _navIndex = 0;
  int? _pickedAnswer;
  final Set<int> _pickedChips = {1};

  static const _answerTexts = [
    'সেনাবাহিনীর হঠাৎ আক্রমণ',
    'ক্ষতিকর কিছুর অবাঞ্ছিত প্রবেশ',
    'সভায় আনুষ্ঠানিক পরিচয়',
    'বিজ্ঞানের একটি নতুন ধারণা',
  ];

  Text _body(BuildContext context, String text) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text,
      style: AppType.body.copyWith(
        color: dark ? AppColors.darkInk : AppColors.ink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.darkInk : AppColors.ink;
    final muted = dark ? AppColors.darkMuted : AppColors.muted;
    final ground = dark ? AppColors.darkGround : AppColors.ground;

    return Scaffold(
      backgroundColor: ground,
      body: Column(
        children: [
          const NirjasTicker(
            text: 'আজকের শব্দ: অনুপ্রবেশ • মিশন ০/৪ • সিলেবাস কভার ০% • ',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Column(
                key: const Key('gallery-column'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('উপাদান গ্যালারি',
                      style: AppType.displayL.copyWith(color: ink)),
                  Text(
                    'Guide §7 · Phase 2 · সব অবস্থা',
                    style: AppType.caption.copyWith(color: muted),
                  ),
                  const _SectionLabel('7.1 BLOCK'),
                  Row(
                    children: [
                      Expanded(
                        child: NirjasBlock(
                          fill: NirjasFill.surface,
                          padding: const EdgeInsets.all(AppSpacing.s12),
                          child: Text('surface',
                              style: AppType.label.copyWith(color: ink)),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: NirjasBlock(
                          fill: NirjasFill.sage,
                          padding: const EdgeInsets.all(AppSpacing.s12),
                          child: Text('sage',
                              style: AppType.label.copyWith(color: ink)),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: NirjasBlock(
                          fill: NirjasFill.sky,
                          padding: const EdgeInsets.all(AppSpacing.s12),
                          child: Text('sky',
                              style: AppType.label.copyWith(color: ink)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Row(
                    children: [
                      Expanded(
                        child: NirjasBlock(
                          fill: NirjasFill.sand,
                          padding: const EdgeInsets.all(AppSpacing.s12),
                          child: Text('sand',
                              style: AppType.label.copyWith(color: ink)),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: NirjasBlock(
                          fill: NirjasFill.blush,
                          padding: const EdgeInsets.all(AppSpacing.s12),
                          child: Text('blush',
                              style: AppType.label.copyWith(color: ink)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  NirjasReadingBlock(
                    child: _body(context,
                        'পড়ার ব্লক: ছায়া নেই, হালকা ১.৫px স্ট্রোক। লম্বা ব্যাখ্যা এখানে শান্তভাবে বসে।'),
                  ),
                  const _SectionLabel('7.2 BUTTON'),
                  Row(
                    children: [
                      NirjasButton(
                        label: 'প্রাথমিক',
                        onPressed: () {},
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      NirjasButton(
                        label: 'দ্বিতীয়',
                        variant: NirjasButtonVariant.secondary,
                        onPressed: () {},
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      NirjasButton(
                        label: 'নীরব',
                        variant: NirjasButtonVariant.quiet,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  const NirjasButton(
                    label: 'পরের প্রশ্ন',
                    onPressed: null,
                    disabledReason: 'উত্তর দিলে পরের প্রশ্ন খুলবে।',
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Row(
                    children: [
                      NirjasButton(label: 'পড়া শেষ', onPressed: () {}),
                      const SizedBox(width: AppSpacing.s16),
                      // Pressed demo (gallery-only illustration, as in
                      // Phase 1): resting button translated 3px, no
                      // shadow — the §4.5 press state.
                      Transform.translate(
                        offset: const Offset(3, 3),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s16),
                          decoration: BoxDecoration(
                            color: dark
                                ? AppColors.darkAccent
                                : AppColors.accent,
                            border: Border.all(color: ink, width: 2),
                            borderRadius: const BorderRadius.all(
                                Radius.circular(AppRadii.md)),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'চাপা',
                            style: NirjasButton.labelStyle.copyWith(
                              color: dark
                                  ? AppColors.darkOnAccent
                                  : AppColors.onAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'স্বাভাবিক · চাপা: ছায়া মিলিয়ে যায়, বোতাম ৩px নেমে আসে',
                    style: AppType.caption.copyWith(color: muted),
                  ),
                  const _SectionLabel('7.3 TAG + CHIP'),
                  const Wrap(
                    spacing: AppSpacing.s8,
                    runSpacing: AppSpacing.s8,
                    children: [
                      NirjasTag(label: 'বাংলাদেশ', fill: NirjasFill.sage),
                      NirjasTag(label: 'বিশ্ব', fill: NirjasFill.sky),
                      NirjasTag(
                          label: 'অর্থনীতি', fill: NirjasFill.sand),
                      NirjasTag(label: 'রাজনীতি', fill: NirjasFill.blush),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Wrap(
                    spacing: AppSpacing.s8,
                    runSpacing: AppSpacing.s8,
                    children: [
                      for (var i = 0; i < 3; i++)
                        NirjasChip(
                          label: ['সব', 'অর্থনীতি', 'বিশ্ব'][i],
                          selected: _pickedChips.contains(i),
                          onSelected: (value) {
                            setState(() {
                              if (value) {
                                _pickedChips.add(i);
                              } else {
                                _pickedChips.remove(i);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const _SectionLabel('7.4 STICKER'),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      NirjasSticker(
                          label: '৩৬% বৃদ্ধি',
                          fill: NirjasFill.sand,
                          angle: -0.05),
                      NirjasSticker(
                          label: 'নতুন',
                          fill: NirjasFill.blush,
                          angle: 0.04),
                      NirjasSticker(
                          label: 'অর্থনীতি',
                          fill: NirjasFill.sky,
                          angle: -0.03),
                    ],
                  ),
                  const _SectionLabel('7.5 TIER SWITCH'),
                  NirjasTierSwitch(
                    value: _tier,
                    onChanged: (tier) => setState(() => _tier = tier),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'নির্বাচিত: ${_tier.label} · শেষ পছন্দ মনে রাখা হয়',
                    style: AppType.caption.copyWith(color: muted),
                  ),
                  const _SectionLabel('7.6 ACCORDION · একসাথে একটি'),
                  NirjasAccordionGroup(
                    initialOpen: 0,
                    items: [
                      NirjasAccordionData(
                        title: 'মনে রাখুন',
                        tag: 'ফ্ল্যাশকার্ড',
                        fill: NirjasFill.sand,
                        meta: '২০টি',
                        body: _body(context,
                            'শব্দ ও তথ্য মুখস্থ করার উপায়। ফ্ল্যাশকার্ড, শব্দের বাগান, স্মৃতি প্রাসাদ।'),
                      ),
                      NirjasAccordionData(
                        title: 'যাচাই করুন',
                        tag: 'কুইজ',
                        fill: NirjasFill.blush,
                        meta: '২৫টি',
                        body: _body(context,
                            'নিজেকে পরীক্ষা করুন। কুইজ, সত্য না মিথ্যা, দেখতে একরকম জোড়া।'),
                      ),
                      NirjasAccordionData(
                        title: 'সংযোগ বুঝুন',
                        tag: 'টাইমলাইন',
                        fill: NirjasFill.sage,
                        meta: '৩টি',
                        body: _body(context,
                            'ঘটনার আগে-পরে ও কারণ। টাইমলাইন, ধারণা শৃঙ্খল, যমজ তুলনা।'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  const _SectionLabel('7.6 ACCORDION · স্বাধীন প্রমাণ'),
                  NirjasAccordion(
                    title: 'উৎস',
                    tag: 'প্রমাণ',
                    fill: NirjasFill.sky,
                    meta: '২টি',
                    initiallyOpen: true,
                    body: _body(context,
                        'দ্য ডেইলি স্টার · ২৭ নভেম্বর ২০২৬। প্রথম আলো · ২৬ নভেম্বর ২০২৬।'),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  NirjasAccordion(
                    title: 'পরীক্ষার প্রাসঙ্গিকতা',
                    tag: 'বিসিএস',
                    fill: NirjasFill.sand,
                    body: _body(context,
                        'বাংলাদেশ বিষয়াবলি · ২৫ নম্বর। মজুরি নীতি থেকে প্রশ্ন আসে।'),
                  ),
                  const _SectionLabel('7.7 BOTTOM NAV'),
                  NirjasBottomNav(
                    currentIndex: _navIndex,
                    onTap: (i) => setState(() => _navIndex = i),
                  ),
                  const _SectionLabel('7.8 SEARCH'),
                  const NirjasSearchField(
                    autofocus: true,
                    recentSearches: ['বাজেট', 'পদ্মা সেতু', 'বিসিএস'],
                  ),
                  Text(
                    'উপরের খোঁজার ঘরে ফোকাস রিং দেখা যাচ্ছে',
                    style: AppType.caption.copyWith(color: muted),
                  ),
                  const _SectionLabel('7.9 ANSWER OPTION · উত্তর দিন'),
                  for (var i = 0; i < 4; i++) ...[
                    NirjasAnswerOption(
                      key: Key('gallery-opt-${'abcd'[i]}'),
                      letter: 'ABCD'[i],
                      text: _answerTexts[i],
                      state: _pickedAnswer == i
                          ? NirjasAnswerState.selected
                          : NirjasAnswerState.unanswered,
                      onTap: () => setState(() => _pickedAnswer = i),
                    ),
                    if (i < 3) const SizedBox(height: AppSpacing.s8),
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  const _SectionLabel('7.9 ANSWER OPTION · ফলাফল'),
                  const NirjasAnswerOption(
                    letter: 'A',
                    text: 'সেনাবাহিনীর হঠাৎ আক্রমণ',
                    state: NirjasAnswerState.wrong,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  const NirjasAnswerOption(
                    letter: 'B',
                    text: 'ক্ষতিকর কিছুর অবাঞ্ছিত প্রবেশ',
                    state: NirjasAnswerState.correct,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  const NirjasAnswerOption(
                    letter: 'C',
                    text: 'সভায় আনুষ্ঠানিক পরিচয়',
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  const NirjasExplanationBlock(
                    explanation:
                        'অনুপ্রবেশ মানে কোনো সীমা পেরিয়ে ভেতরে ঢোকা, যেমন লবণাক্ত পানি মাটির ভেতরে ঢোকা।',
                  ),
                  const _SectionLabel('7.10 PROGRESS'),
                  const NirjasProgressBar(
                      fraction: 4 / 25, label: '৪/২৫'),
                  const SizedBox(height: AppSpacing.s16),
                  NirjasMissionSteps(
                    steps: const ['পড়ুন', 'শব্দ', 'কুইজ', 'রিভিশন'],
                    doneCount: 2,
                    currentIndex: 2,
                  ),
                  const _SectionLabel('7.11 TOAST + DIALOG'),
                  const NirjasToast(
                    message: 'সংরক্ষণ করা হয়েছে',
                    actionLabel: 'পূর্বাবস্থা',
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Container(
                    color: dark
                        ? AppColors.darkGround.withValues(alpha: 0.6)
                        : AppColors.ground.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    child: NirjasDialogContent(
                      title: 'আবার চেষ্টা করবেন?',
                      body: 'আপনার উত্তরটি সংরক্ষণ করা হয়নি।',
                      primaryLabel: 'আবার চেষ্টা করুন',
                      onPrimary: () {},
                      secondaryLabel: 'বাতিল',
                      onSecondary: () {},
                    ),
                  ),
                  const _SectionLabel('7.12 EMPTY + ERROR'),
                  NirjasEmptyState(
                    sentence: 'আজ কোনো শব্দ রিভিশনের জন্য নেই।',
                    actionLabel: 'নতুন শব্দ শিখুন',
                    onAction: () {},
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  NirjasErrorState(
                    whatHappened: 'সংস্করণটি ডাউনলোড করা যায়নি।',
                    whatToDo: 'ইন্টারনেট দেখে আবার চেষ্টা করুন।',
                    actionLabel: 'আবার চেষ্টা করুন',
                    onAction: () {},
                  ),
                  const _SectionLabel('8.4 COMPACT'),
                  Text(
                    'স্ট্যান্ডার্ড',
                    style: AppType.label.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  const _DensityRow(
                    'পোশাক শ্রমিকদের ন্যূনতম মজুরি',
                    'দ্য ডেইলি স্টার · ২৭ নভেম্বর ২০২৬',
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'কমপ্যাক্ট · ক্যাপশন লুকানো, বডি ১৫',
                    style: AppType.label.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  const NirjasDensityScope(
                    compact: true,
                    child: _DensityRow(
                      'পোশাক শ্রমিকদের ন্যূনতম মজুরি',
                      'দ্য ডেইলি স্টার · ২৭ নভেম্বর ২০২৬',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  Future<void> pumpGallery(
    WidgetTester tester, {
    bool dark = false,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = const Size(390, 10000);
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
          home: const ComponentGallery(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    // Measure the real content height, then size the viewport to it
    // exactly — no clipped content, no dead space at the bottom.
    final contentHeight = tester
        .getSize(find.byKey(const Key('gallery-column')))
        .height;
    final totalHeight = NirjasTicker.height +
        AppSpacing.screen * 2 +
        contentHeight;
    tester.view.physicalSize = Size(390, totalHeight);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  }

  Future<void> shot(
    WidgetTester tester,
    String name, {
    bool dark = false,
    double textScale = 1.0,
  }) async {
    await pumpGallery(tester, dark: dark, textScale: textScale);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/component-gallery/$name.png'),
    );
  }

  group('phase 2 component gallery', () {
    testWidgets('gallery light', (t) async {
      await shot(t, 'component_gallery_light');
    });
    testWidgets('gallery dark', (t) async {
      await shot(t, 'component_gallery_dark', dark: true);
    });
    testWidgets('gallery light XL', (t) async {
      await shot(t, 'component_gallery_light_xl', textScale: 1.3);
    });
  });

  Future<void> pumpHarness(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    double textScale = 1.0,
    bool disableAnimations = false,
  }) async {
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  }

  group('phase 2 behaviour (§11)', () {
    testWidgets('button is 48 dp, 44 dp in Compact', (t) async {
      await pumpHarness(
        t,
        Column(
          children: [
            NirjasButton(label: 'প্রাথমিক', onPressed: () {}),
            const NirjasDensityScope(
              compact: true,
              child: NirjasButton(label: 'কমপ্যাক্ট', onPressed: null),
            ),
          ],
        ),
      );
      // The button widget itself is 48 high; its inner Text is not.
      final primaryFinder = find.ancestor(
        of: find.text('প্রাথমিক'),
        matching: find.byType(NirjasButton),
      );
      expect(t.getSize(primaryFinder).height, 48);
      // The compact button is disabled (onPressed null) with no
      // reason line, so its height is the button height itself.
      final compactFinder = find.ancestor(
        of: find.text('কমপ্যাক্ট'),
        matching: find.byType(NirjasButton),
      );
      expect(t.getSize(compactFinder).height, 44);
    });

    testWidgets('chip target is 48 dp (M2 a11y, was 44)', (t) async {
      await pumpHarness(
        t,
        const NirjasChip(label: 'অর্থনীতি', selected: false),
      );
      expect(t.getSize(find.byType(NirjasChip)).height, 48);
    });

    testWidgets('accordion summary is at least 48 dp', (t) async {
      await pumpHarness(
        t,
        const NirjasAccordion(
          title: 'উৎস',
          tag: 'প্রমাণ',
          fill: NirjasFill.sky,
          body: Text('দেহ'),
        ),
      );
      // Closed: the accordion is exactly its summary row.
      expect(
        t.getSize(find.byType(NirjasAccordion)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('accordion announces expanded state', (t) async {
      final semantics = t.ensureSemantics();
      await pumpHarness(
        t,
        const NirjasAccordion(
          title: 'উৎস',
          tag: 'প্রমাণ',
          fill: NirjasFill.sky,
          body: Text('দেহের লেখা'),
        ),
      );
      // Nearest Semantics ancestor is the accordion's own node.
      final node = t.getSemantics(find
          .ancestor(
            of: find.text('উৎস'),
            matching: find.byType(Semantics),
          )
          .first);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isExpanded, isFalse);
      expect(find.text('দেহের লেখা'), findsNothing);
      await t.tap(find.text('উৎস'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('দেহের লেখা'), findsOneWidget);
      final openNode = t.getSemantics(find
          .ancestor(
            of: find.text('উৎস'),
            matching: find.byType(Semantics),
          )
          .first);
      expect(openNode.flagsCollection.isExpanded, isTrue);
      // Dispose before the test ends: the framework verifies no
      // SemanticsHandle is still active at end of test.
      semantics.dispose();
    });

    testWidgets('accordion group is exclusive', (t) async {
      await pumpHarness(
        t,
        const NirjasAccordionGroup(
          initialOpen: 0,
          items: [
            NirjasAccordionData(
              title: 'প্রথম',
              tag: 'ক',
              fill: NirjasFill.sand,
              body: Text('প্রথম দেহ'),
            ),
            NirjasAccordionData(
              title: 'দ্বিতীয়',
              tag: 'খ',
              fill: NirjasFill.sky,
              body: Text('দ্বিতীয় দেহ'),
            ),
          ],
        ),
      );
      expect(find.text('প্রথম দেহ'), findsOneWidget);
      expect(find.text('দ্বিতীয় দেহ'), findsNothing);
      await t.tap(find.text('দ্বিতীয়'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('প্রথম দেহ'), findsNothing);
      expect(find.text('দ্বিতীয় দেহ'), findsOneWidget);
    });

    testWidgets(
        'accordion body is tappable one frame after opening (Phase 4, '
        'D3-4)', (t) async {
      var bodyTapped = false;
      await pumpHarness(
        t,
        NirjasAccordion(
          title: 'উৎস',
          tag: 'প্রমাণ',
          fill: NirjasFill.sky,
          body: NirjasButton(
            label: 'দেহের বোতাম',
            onPressed: () => bodyTapped = true,
          ),
        ),
      );
      await t.tap(find.text('উৎস'));
      // One frame only: the 180 ms expand has barely started. With
      // the old AnimatedSize clip the body was still ~0 px tall and
      // this tap could never land.
      await t.pump();
      await t.tap(find.text('দেহের বোতাম'));
      await t.pump(const Duration(milliseconds: 300));
      expect(bodyTapped, isTrue);
    });

    testWidgets('mission steps take per-step done flags + tap (Phase 4, '
        'D3-8)', (t) async {
      int? tapped;
      await pumpHarness(
        t,
        NirjasMissionSteps(
          steps: const ['পড়ুন', 'শব্দ', 'কুইজ', 'রিভিশন'],
          done: const [false, true, false, true],
          onStepTap: (i) => tapped = i,
        ),
      );
      // Out-of-order done flags: only steps 2 and 4 check — the old
      // leading-run display would have shown none done.
      expect(find.byIcon(Icons.check), findsNWidgets(2));
      await t.tap(find.text('কুইজ'));
      await t.pump(const Duration(milliseconds: 100));
      expect(tapped, 2);
      await t.tap(find.text('পড়ুন'));
      await t.pump(const Duration(milliseconds: 100));
      expect(tapped, 0);
    });

    testWidgets('tier switch reports the chosen tier', (t) async {
      NirjasTier? picked;
      await pumpHarness(
        t,
        NirjasTierSwitch(
          value: NirjasTier.min2,
          onChanged: (tier) => picked = tier,
        ),
      );
      await t.tap(find.text('বিস্তারিত'));
      await t.pump(const Duration(milliseconds: 300));
      expect(picked, NirjasTier.detailed);
    });

    testWidgets('answer option tap selects it', (t) async {
      await pumpGallery(t);
      expect(
        t.widget<NirjasAnswerOption>(
            find.byKey(const Key('gallery-opt-b'))).state,
        NirjasAnswerState.unanswered,
      );
      await t.tap(find.byKey(const Key('gallery-opt-b')));
      await t.pump(const Duration(milliseconds: 300));
      expect(
        t.widget<NirjasAnswerOption>(
            find.byKey(const Key('gallery-opt-b'))).state,
        NirjasAnswerState.selected,
      );
    });

    testWidgets('ticker pauses on touch', (t) async {
      final key = GlobalKey<NirjasTickerState>();
      await pumpHarness(
        t,
        NirjasTicker(
          key: key,
          text: 'আজকের শব্দ: অনুপ্রবেশ • মিশন ০/৪ • ',
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      final state = key.currentState!;
      final before = state.scrollOffset;
      await t.pump(const Duration(seconds: 2));
      expect(state.scrollOffset, greaterThan(before));
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(const Key('nirjas-ticker-animated'))),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(state.isPaused, isTrue);
      final held = state.scrollOffset;
      await t.pump(const Duration(seconds: 2));
      expect(state.scrollOffset, held);
      await gesture.up();
      await t.pump(const Duration(milliseconds: 100));
      expect(state.isPaused, isFalse);
    });

    testWidgets('ticker is static with reduce-motion', (t) async {
      await pumpHarness(
        t,
        const NirjasTicker(text: 'আজকের শব্দ: অনুপ্রবেশ • '),
        disableAnimations: true,
      );
      expect(find.byKey(const Key('nirjas-ticker-static')),
          findsOneWidget);
      expect(find.byKey(const Key('nirjas-ticker-animated')),
          findsNothing);
    });

    testWidgets('compact hides captions, body 15, targets stay 44',
        (t) async {
      await pumpHarness(
        t,
        const Column(
          children: [
            NirjasDensityScope(
              compact: true,
              child: _DensityRow('শিরোনাম', 'ক্যাপশন লেখা'),
            ),
            NirjasDensityScope(
              compact: true,
              child: NirjasButton(label: 'কমপ্যাক্ট', onPressed: null),
            ),
          ],
        ),
      );
      expect(find.text('ক্যাপশন লেখা'), findsNothing);
      expect(
        t.widget<Text>(find.text('শিরোনাম')).style?.fontSize,
        15,
      );
      final compactFinder = find.ancestor(
        of: find.text('কমপ্যাক্ট'),
        matching: find.byType(NirjasButton),
      );
      expect(t.getSize(compactFinder).height, 44);
    });

    testWidgets('focus ring appears on the focused search field',
        (t) async {
      await pumpGallery(t);
      // The gallery search field has autofocus: true.
      expect(find.byKey(const Key('nirjas-focus-ring')),
          findsOneWidget);
    });

    testWidgets('dialog shows with primary on the right', (t) async {
      await pumpHarness(
        t,
        Builder(
          builder: (context) => NirjasButton(
            label: 'সংলাপ খুলুন',
            onPressed: () => showNirjasDialog<void>(
              context: context,
              title: 'আবার চেষ্টা করবেন?',
              body: 'আপনার উত্তরটি সংরক্ষণ করা হয়নি।',
              primaryLabel: 'আবার চেষ্টা করুন',
              secondaryLabel: 'বাতিল',
            ),
          ),
        ),
      );
      await t.tap(find.text('সংলাপ খুলুন'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('আবার চেষ্টা করবেন?'), findsOneWidget);
      final primaryX =
          t.getTopLeft(find.text('আবার চেষ্টা করুন')).dx;
      final secondaryX = t.getTopLeft(find.text('বাতিল')).dx;
      expect(primaryX, greaterThan(secondaryX));
    });

    testWidgets('toast shows and dismisses after 3 s', (t) async {
      await pumpHarness(
        t,
        Builder(
          builder: (context) => NirjasButton(
            label: 'টোস্ট দেখান',
            onPressed: () =>
                NirjasToast.show(context, 'সংরক্ষণ করা হয়েছে'),
          ),
        ),
      );
      await t.tap(find.text('টোস্ট দেখান'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('সংরক্ষণ করা হয়েছে'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('সংরক্ষণ করা হয়েছে'), findsNothing);
    });
  });
}
