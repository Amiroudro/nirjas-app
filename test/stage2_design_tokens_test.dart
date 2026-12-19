/// Stage 2 tests: design tokens, AppShapes, theme-level shapes,
/// and the reusable components built in Stage 2 (MetaPill,
/// NumberedStoryRow, TopStoryHero, Masthead). Behaviour tests
/// (bookmarks, quiz, SRS, search) live in the other test files and
/// are untouched here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/masthead.dart';
import 'package:nirjas/widgets/story_card.dart';

Edition _fixtureEdition() {
  final story = Story(
    id: 'CA01',
    headline: 'পরীক্ষার শিরোনাম',
    category: 'জাতীয়',
    summary: 'সারসংক্ষেপ।',
    examRelevance: 'High',
    sources: const [],
  );
  return Edition(
    date: '2026-11-17',
    stories: [story],
    words: const [],
    revisionWords: const [],
    phrases: const [],
    mcqs: const [],
    sources: const [],
    counts: const {'stories': 1, 'words': 0, 'mcqs': 0},
  );
}

void main() {
  test('neobrutalist colour tokens (light + dark)', () {
    // Neobrutalist reskin (2026-11-28, Figma kit): pale cream
    // canvas, Primary Dark #23318C, Secondary #FFCD29, Accent
    // #FF5C8D (pink fill, black text only), Error #E78151, Info
    // #4CC9F0, Success #2FA84F, black ink/borders. The old
    // calm-palette values (terracotta accent, misty ground,
    // sage/sky/sand/blush pastels) are gone. M2 (2026-12-18)
    // superseded D5-1 AMOLED: dark canvas is warm charcoal
    // #121110, surface #1B1916. Dark category
    // fills are DEEP tones so cream ink text passes on them.
    expect(AppColors.ink, const Color(0xFF000000));
    expect(AppColors.ground, const Color(0xFFFFF6E5));
    expect(AppColors.surface, const Color(0xFFFFFFFF));
    expect(AppColors.muted, const Color(0xFF4D4D4D));
    expect(AppColors.sage, const Color(0xFF2FA84F));
    expect(AppColors.sky, const Color(0xFF4CC9F0));
    expect(AppColors.sand, const Color(0xFFFFCD29));
    expect(AppColors.blush, const Color(0xFFE78151));
    expect(AppColors.accent, const Color(0xFFFF5C8D));
    expect(AppColors.onAccent, const Color(0xFF000000));
    expect(AppColors.primaryDark, const Color(0xFF23318C));
    expect(AppColors.primary, const Color(0xFF3556D4));
    expect(AppColors.darkInk, const Color(0xFFF2EAD8));
    expect(AppColors.darkGround, const Color(0xFF121110));
    expect(AppColors.darkSurface, const Color(0xFF1B1916));
    expect(AppColors.darkMuted, const Color(0xFFB8B2A6));
    expect(AppColors.darkSage, const Color(0xFF245C36));
    expect(AppColors.darkSky, const Color(0xFF24486B));
    expect(AppColors.darkSand, const Color(0xFF6B5F2E));
    expect(AppColors.darkBlush, const Color(0xFF6E3F3B));
    expect(AppColors.darkAccent, const Color(0xFFE58AAA));
    expect(AppColors.darkOnAccent, const Color(0xFF000000));
    // Accent TEXT is Primary Dark on light (pink text would be
    // 2.93:1) and muted gold on dark (M2) — never the pink fill.
    expect(
      AppColors.accentFor(Brightness.light),
      AppColors.primaryDark,
    );
    expect(AppColors.accentFor(Brightness.dark), const Color(0xFFE3C878));
    // Primary fills: Primary Dark in both themes; on-primary
    // text is white in both themes (11.11:1).
    expect(AppColors.primaryFor(Brightness.light), AppColors.primaryDark);
    expect(
      AppColors.primaryFor(Brightness.dark),
      AppColors.primaryDark,
    );
    expect(AppColors.onAccentFor(Brightness.light), AppColors.onPrimary);
    expect(
      AppColors.onAccentFor(Brightness.dark),
      AppColors.onPrimary,
    );
    expect(AppColors.paper, AppColors.ground);
    expect(AppColors.paperFor(Brightness.dark), AppColors.darkGround);
    expect(AppColors.inkFor(Brightness.dark), AppColors.darkInk);
    // Success is the green fill, error the orange-red fill.
    expect(AppColors.success, AppColors.sage);
    expect(AppColors.error, AppColors.blush);
  });

  test('radii + type tokens match guide §4.3–§4.4', () {
    // §4.3: exactly three radii — sm 8, md 14, pill 999.
    expect(AppRadii.news, 0);
    expect(AppRadii.learn, 14);
    expect(AppRadii.button, 14);
    expect(AppRadii.sheet, 14);
    expect(AppRadii.chip, 999);
    expect(AppRadii.small, 8);
    expect(AppType.title.fontSize, 18);
    expect(AppType.masthead.fontSize, 30);
    expect(AppType.numeral.fontSize, 40);
    expect(AppType.headword.fontSize, 22);
    expect(AppType.headwordLarge.fontSize, 34);
    expect(AppType.ipa.fontSize, 15);
    expect(AppShadows.none, isEmpty);
    expect(AppShadows.learn, hasLength(1));
  });

  test('AppShapes roles read the token values (one-line change test)', () {
    // The roles ARE the token values: editing a role here changes
    // every use of that role with no other file edited.
    expect(AppShapes.card.radius, BorderRadius.circular(AppRadii.news));
    // Neobrutalist reskin 2026-11-28: cardSoft is sharp (0), not 14.
    expect(AppShapes.cardSoft.radius, BorderRadius.zero);
    expect(AppShapes.button.radius, BorderRadius.circular(AppRadii.button));
    expect(AppShapes.button.minHeight, AppSpacing.s48);
    expect(AppShapes.chip.radius, BorderRadius.circular(AppRadii.chip));
    expect(AppShapes.input.radius, BorderRadius.circular(AppRadii.small));
    expect(AppShapes.dialog.radius, BorderRadius.circular(AppRadii.learn));
    // Neobrutalist reskin 2026-11-28: sheets are sharp boxes (0).
    expect(AppShapes.sheet.topLeft, Radius.zero);
    expect(AppShapes.sheet.bottomLeft, Radius.zero);
    expect(AppShapes.box, BorderRadius.zero);
    expect(AppShapes.cardSoft.padding, const EdgeInsets.all(AppSpacing.s16));
    // Borders resolve per brightness from the hairline token.
    expect(
      AppShapes.card.borderFor(Brightness.light).color,
      AppColors.hairline,
    );
    expect(
      AppShapes.card.borderFor(Brightness.dark).color,
      AppColors.darkHairline,
    );
    expect(AppShapes.card.borderFor(Brightness.light).width, 2);
    // §4.3: one 2 px stroke weight — the learning surface carries
    // it too (it used to have no border at all).
    expect(
      AppShapes.cardSoft.borderFor(Brightness.light),
      BorderSide(color: AppColors.hairline, width: 2),
    );
    final deco = AppShapes.cardSoft.decoration(
      Brightness.light,
      color: AppColors.surfaceSoft,
    );
    // Neobrutalist reskin 2026-11-28: cardSoft decoration is sharp (0).
    expect(deco.borderRadius, BorderRadius.zero);
    expect(deco.color, AppColors.surfaceSoft);
  });

  test('theme-level widgets read AppShapes (light + dark)', () {
    final light = buildLightTheme();
    final dark = buildDarkTheme();
    Color? resolve(ButtonStyle? s, Set<WidgetState> states) =>
        s?.backgroundColor?.resolve(states);
    expect(resolve(light.filledButtonTheme.style, {}), AppColors.primaryDark);
    expect(
      resolve(dark.filledButtonTheme.style, {}),
      AppColors.primaryDark,
    );
    expect(light.segmentedButtonTheme.style, isNotNull);
    expect(dark.segmentedButtonTheme.style, isNotNull);
    expect(
      resolve(light.segmentedButtonTheme.style, {WidgetState.selected}),
      AppColors.sand,
    );
    expect(
      resolve(dark.segmentedButtonTheme.style, {WidgetState.selected}),
      AppColors.darkSand,
    );
    expect(light.dialogTheme.shape, isNotNull);
    expect(light.bottomSheetTheme.shape, isNotNull);
    expect(
      light.inputDecorationTheme.focusedBorder?.borderSide.color,
      AppFocus.ringColor(Brightness.light),
    );
    expect(
      light.inputDecorationTheme.focusedBorder?.borderSide.width,
      AppFocus.ringWidth,
    );
    expect(
      dark.inputDecorationTheme.focusedBorder?.borderSide.color,
      AppFocus.ringColor(Brightness.dark),
    );
    expect(
      dark.inputDecorationTheme.focusedBorder?.borderSide.width,
      AppFocus.ringWidth,
    );
  });

  testWidgets('MetaPill renders square pill with text + icon', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: const Scaffold(
          body: MetaPill(text: 'ডাউনলোড করা', icon: Icons.check),
        ),
      ),
    );
    expect(find.text('ডাউনলোড করা'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('EmptyState renders body and fires its action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: EmptyState(
            icon: Icons.search,
            body: 'কিছু পাওয়া যায়নি',
            actionLabel: 'আবার চেষ্টা করুন',
            onAction: () => tapped = true,
          ),
        ),
      ),
    );
    expect(find.text('কিছু পাওয়া যায়নি'), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);
    await tester.tap(find.text('আবার চেষ্টা করুন'));
    expect(tapped, isTrue);
  });

  testWidgets('LearnSurface renders its child on the soft surface',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: const Scaffold(
          body: LearnSurface(child: Text('শেখার পৃষ্ঠা')),
        ),
      ),
    );
    expect(find.text('শেখার পৃষ্ঠা'), findsOneWidget);
  });

  testWidgets('NumberedStoryRow renders kicker numeral, headline, no arrow',
      (tester) async {
    final edition = _fixtureEdition();
    final state = AppState();
    // Bengali numerals/labels asserted; app default is now English
    // (Rudro 2026-11-26), so pin this state to Bengali.
    state.lang = 'bn';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: NumberedStoryRow(
            edition: edition,
            story: edition.stories.first,
            state: state,
            onTap: () {},
            index: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('০২ ·'), findsOneWidget);
    expect(find.text('পরীক্ষার শিরোনাম'), findsOneWidget);
    // 2.1: the whole row is the tap target; no per-row arrow button.
    expect(find.byIcon(Icons.arrow_forward), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TopStoryHero renders numeral + top-story kicker + headline',
      (tester) async {
    final edition = _fixtureEdition();
    final state = AppState();
    // Bengali kicker asserted; app default is now English
    // (Rudro 2026-11-26), so pin this state to Bengali.
    state.lang = 'bn';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: TopStoryHero(
            edition: edition,
            story: edition.stories.first,
            state: state,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('০১ ·'), findsOneWidget);
    expect(find.textContaining('প্রধান খবর'), findsOneWidget);
    expect(find.text('পরীক্ষার শিরোনাম'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StoryCard delegates: hero flag picks TopStoryHero',
      (tester) async {
    final edition = _fixtureEdition();
    final state = AppState();
    // Bengali kicker asserted; app default is now English
    // (Rudro 2026-11-26), so pin this state to Bengali.
    state.lang = 'bn';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: StoryCard(
            edition: edition,
            story: edition.stories.first,
            state: state,
            onTap: () {},
            hero: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('প্রধান খবর'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Masthead renders wordmark + dateline', (tester) async {
    final edition = _fixtureEdition();
    final state = AppState();
    // Bengali wordmark asserted; app default is now English
    // (Rudro 2026-11-26), so pin this state to Bengali.
    state.lang = 'bn';
    state.editions = [edition];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: Masthead(
            state: state,
            greeting: 'শুভ সকাল',
            onEditionTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('নির্যাস'), findsOneWidget);
    expect(find.text('শুভ সকাল'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
