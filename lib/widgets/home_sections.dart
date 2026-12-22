/// Shared Home section builders (P3 M4): the exact widgets the
/// real Home screen renders, registered through one function so
/// the Visual Builder preview and the app can never drift.
/// Preview passes `inert: true` (actions no-op, labelled sample
/// content where a section would be empty); the app passes real
/// navigation callbacks. Hero/story-list props (count, offset,
/// depth) are read here — they are the only props the spec
/// exposes for those sections.
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/sections.dart';
import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../screens/all_news_screen.dart';
import '../screens/english_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/quiz_screen.dart';
import '../screens/revision_deck_screen.dart';
import '../screens/search_screen.dart';
import '../screens/story_detail_screen.dart';
import '../screens/vocabulary_lab_screen.dart';
import '../services/app_update_service.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';
import 'utility_sections.dart';

/// Registries for the Home tree. [edition] null = builder
/// preview before an edition loads: sections render labelled
/// sample content instead of vanishing.
UiEngineRegistries homeSectionRegistries({
  required AppState state,
  required Edition? edition,
  bool inert = false,
  void Function(BuildContext context)? onEditionSwitcher,
  void Function(BuildContext context, Edition edition, Story story,
          ReadingDepth depth)?
      onOpenStory,
  void Function(BuildContext context, int step)? onMissionStep,
}) {
  final lang = state.lang;
  final newsLang = state.newsLang;
  final bn = lang == 'bn';
  final registries = UiEngineRegistries();
  final progress =
      edition == null ? null : HomeMissionProgress.of(state, edition);
  final featured = state.featuredStory;
  final topStory = edition == null || edition.stories.isEmpty
      ? null
      : (featured != null ? featured.story : edition.stories.first);

  registries.data.registerAll({
    'edition.selected': (_, __) => edition,
    'edition.today.stories': (_, __) => edition?.stories ?? const <Story>[],
    'edition.today.summary': (_, __) => edition,
    'notices.active': (_, __) => state.visibleAnnouncements,
    'progress.mission': (_, __) => progress,
  });

  registries.actions.registerAll({
    'edition.switcher.open': (ctx, _) {
      if (!inert) onEditionSwitcher?.call(ctx);
    },
    'story.open': (ctx, params) {
      if (inert || edition == null) return;
      final storyId = params['storyId']?.toString();
      Story? story;
      for (final s in edition.stories) {
        if (s.id == storyId) story = s;
      }
      if (story == null) return;
      final tier = params['readingTier']?.toString();
      if (tier != null) state.setReadingTier(tier);
      onOpenStory?.call(
        ctx,
        edition,
        story,
        params['depth'] == 'quick' ? ReadingDepth.quick : ReadingDepth.deep,
      );
    },
    'mission.step.open': (ctx, params) {
      if (!inert) {
        onMissionStep?.call(ctx, (params['step'] as num?)?.toInt() ?? 0);
      }
    },
    // Per-instance show-all state lives in HomeStoryListSection
    // (keyed by node id); this handler is the bound-action
    // notification only, so duplicated lists toggle independently.
    'home.storyList.toggleMore': (_, __) {},
  });
  registerUtilitySections(registries,
      state: state, inert: inert, padHorizontal: true);

  String sampleHeadline(int i) => bn
      ? 'নমুনা শিরোনাম ${storyDigits('${i + 1}', lang)} — আসল সংস্করণ লোড হলে এখানে খবর দেখা যাবে'
      : 'Sample headline ${i + 1} — real stories appear here once an edition loads';

  registries.components.registerAll({
    'home.masthead': (context, ctx) {
      final brightness = Theme.of(context).brightness;
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Semantics(
                  button: true,
                  label: state.t('editionsTitle'),
                  child: GestureDetector(
                    onTap: () => ctx.dispatch('tap'),
                    child: NirjasSticker(
                      label: bn ? 'নির্যাস' : 'Nirjas',
                      fill: NirjasFill.sand,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Flexible(
                  child: NirjasTag(
                    label: storyDigits(
                      bn
                          ? 'স্ট্রিক ${state.quizStreakDays} দিন'
                          : '${state.quizStreakDays}-day streak',
                      lang,
                    ),
                    fill: NirjasFill.sage,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Semantics(
              button: true,
              label: state.t('editionsTitle'),
              child: GestureDetector(
                onTap: () => ctx.dispatch('tap'),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        edition == null
                            ? (bn ? 'নমুনা সংস্করণ' : 'Sample edition')
                            : '${formatEditionDateLong(edition.date, newsLang)} • '
                                '${storyDigits('${edition.storyCount} ${state.t('stories')}', lang)}',
                        style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(brightness)),
                      ),
                    ),
                    Icon(Icons.expand_more,
                        size: AppIconSizes.control,
                        color: AppColors.secondaryFor(brightness)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
    'home.notices': (context, ctx) {
      final announcements = state.visibleAnnouncements;
      if (inert && announcements.isEmpty && state.availableUpdate == null) {
        final brightness = Theme.of(context).brightness;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
          child: NirjasBlock(
            fill: NirjasFill.sky,
            child: Text(
              bn
                  ? 'নমুনা নোটিশ — এখন কোনো ঘোষণা নেই, তাই অ্যাপে এই অংশ ফাঁকা থাকে।'
                  : 'Sample notice — no announcements right now, so this section stays empty in the app.',
              style: AppType.bodySmall
                  .copyWith(color: AppColors.inkFor(brightness)),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final a in announcements)
            HomeAnnouncementCard(state: state, id: a.id),
          if (state.availableUpdate != null)
            HomeUpdateBanner(state: state, info: state.availableUpdate!),
        ],
      );
    },
    'home.ticker': (context, ctx) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s12),
          child: NirjasTicker(
            text: edition == null || progress == null
                ? (bn
                    ? 'নমুনা টিকার — সংস্করণের সারসংক্ষেপ এখানে ঘুরবে'
                    : 'Sample ticker — the edition summary scrolls here')
                : homeTickerText(state, edition, progress),
          ),
        ),
    'home.hero': (context, ctx) {
      final all = (ctx.data as List<Story>?) ?? edition?.stories ?? const [];
      if (all.isEmpty) {
        final brightness = Theme.of(context).brightness;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen, AppSpacing.s16, AppSpacing.screen, 0),
          child: NirjasBlock(
            fill: NirjasFill.sand,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bn ? 'প্রধান খবর' : 'Top story',
                    style: AppType.label
                        .copyWith(color: AppColors.accentFor(brightness))),
                const SizedBox(height: AppSpacing.s8),
                Text(sampleHeadline(0),
                    style: AppType.headline
                        .copyWith(color: AppColors.inkFor(brightness))),
              ],
            ),
          ),
        );
      }
      final count =
          (ctx.prop<num>('count')?.toInt() ?? all.length).clamp(1, all.length);
      final stories = all.take(count).toList();
      final depth = ctx.prop<String>('depth') ?? 'quick';
      return HomeHeroCarousel(
        key: ValueKey('home-hero-${ctx.node.id}'),
        stories: stories,
        lang: lang,
        newsLang: newsLang,
        initialIndex: topStory == null
            ? 0
            : stories.indexOf(topStory).clamp(0, stories.length - 1),
        onOpenStory: (story) =>
            ctx.dispatch('openStory', {'storyId': story.id, 'depth': depth}),
      );
    },
    'home.mission': (context, ctx) {
      if (edition == null || progress == null) {
        final brightness = Theme.of(context).brightness;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
          child: NirjasBlock(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bn ? 'আজকের মিশন' : "Today's mission",
                    style: AppType.title
                        .copyWith(color: AppColors.inkFor(brightness))),
                const SizedBox(height: AppSpacing.s8),
                Text(
                    bn
                        ? 'পড়ুন → শব্দ → কুইজ → রিভিশন'
                        : 'Read → Words → Quiz → Revision',
                    style: AppType.bodySmall
                        .copyWith(color: AppColors.secondaryFor(brightness))),
              ],
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
        child: HomeTodayMissionCard(
          state: state,
          edition: edition,
          progress: progress,
          onStepTap: (i) => ctx.dispatch('openStep', {'step': i}),
        ),
      );
    },
    'home.story_list': (context, ctx) {
      if (edition == null) {
        final brightness = Theme.of(context).brightness;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen, AppSpacing.s16, AppSpacing.screen, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(state.t('todaysEdition'),
                  style: AppType.title
                      .copyWith(color: AppColors.inkFor(brightness))),
              const SizedBox(height: AppSpacing.s12),
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                  child: Text(sampleHeadline(i),
                      style: AppType.bodyStrong
                          .copyWith(color: AppColors.inkFor(brightness))),
                ),
            ],
          ),
        );
      }
      final listStories = edition.stories.where((s) => s != topStory).toList();
      return HomeStoryListSection(
        key: ValueKey('home-story-list-${ctx.node.id}'),
        state: state,
        edition: edition,
        stories: listStories,
        count: (ctx.prop<num>('count')?.toInt() ?? 5).clamp(1, 15),
        offset: (ctx.prop<num>('offset')?.toInt() ?? 0).clamp(0, 14),
        onOpenStory: (story) => ctx.dispatch('openStory', {
          'storyId': story.id,
          'depth': ctx.prop<String>('depth') ?? 'deep',
        }),
        onToggleMore: () => ctx.dispatch('toggleMore'),
      );
    },
    'home.explore': (context, ctx) {
      final brightness = Theme.of(context).brightness;
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, AppSpacing.s16, AppSpacing.screen, 0),
        child: NirjasBlock(
          onTap: () => ctx.dispatch('tap'),
          child: Row(
            children: [
              Icon(Icons.explore_outlined,
                  size: AppIconSizes.standard,
                  color: AppColors.accentFor(brightness)),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bn ? 'অন্বেষণ' : 'Explore',
                        style: AppType.bodyStrong
                            .copyWith(color: AppColors.inkFor(brightness))),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      bn
                          ? 'সব খবর, মতামত, বিষয় ও বিশ্ব'
                          : 'All news, opinion, topics and the world',
                      style: AppType.caption
                          .copyWith(color: AppColors.secondaryFor(brightness)),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      );
    },
  });
  return registries;
}

/// §7.13 ticker text: the day's word, mission progress and the
/// day's story count. All numerals follow the UI language (§5).
String homeTickerText(
  AppState state,
  Edition edition,
  HomeMissionProgress progress,
) {
  final lang = state.lang;
  final parts = <String>[];
  final featured = state.featuredWord;
  final word =
      featured?.word ?? (edition.words.isNotEmpty ? edition.words.first : null);
  if (word != null) {
    parts.add(lang == 'bn'
        ? 'আজকের শব্দ: ${titleCase(word.headword)}'
        : 'Word of the day: ${titleCase(word.headword)}');
  }
  parts.add(storyDigits(
      lang == 'bn'
          ? 'মিশন ${progress.doneSteps}/4'
          : 'Mission ${progress.doneSteps}/4',
      lang));
  parts.add(storyDigits(
      lang == 'bn'
          ? 'রিভিশন বাকি ${progress.dueReviewCount}টি'
          : 'Due review: ${progress.dueReviewCount}',
      lang));
  parts.add(storyDigits(
      lang == 'bn'
          ? 'আজ ${edition.storyCount}টি খবর'
          : '${edition.storyCount} stories today',
      lang));
  return parts.join('  •  ');
}

/// Story list section with per-instance state (P3 M4): each
/// placed list owns its show-all / open-row state, keyed by node
/// id, so duplicated lists never toggle each other.
class HomeStoryListSection extends StatefulWidget {
  final AppState state;
  final Edition edition;
  final List<Story> stories;
  final int count;
  final int offset;
  final void Function(Story story) onOpenStory;
  final VoidCallback onToggleMore;
  const HomeStoryListSection({
    super.key,
    required this.state,
    required this.edition,
    required this.stories,
    required this.count,
    required this.offset,
    required this.onOpenStory,
    required this.onToggleMore,
  });
  @override
  State<HomeStoryListSection> createState() => _HomeStoryListSectionState();
}

class _HomeStoryListSectionState extends State<HomeStoryListSection> {
  bool _showAll = false;
  int _openIndex = 0;
  final Map<int, GlobalKey> _rowKeys = {};

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final all = widget.stories.skip(widget.offset).toList();
    final visible = _showAll ? all : all.take(widget.count).toList();
    final hiddenCount = all.length - visible.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.s16,
              AppSpacing.screen, AppSpacing.s12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(state.t('todaysEdition'),
                    style: AppType.title
                        .copyWith(color: AppColors.inkFor(brightness))),
              ),
              const SizedBox(width: AppSpacing.s12),
              Text(
                storyDigits(
                    '${widget.edition.storyCount} ${state.t('stories')}', lang),
                style: AppType.caption
                    .copyWith(color: AppColors.secondaryFor(brightness)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.s16),
                HomeStoryRow(
                  key: _rowKeys.putIfAbsent(i, () => GlobalKey()),
                  edition: widget.edition,
                  story: visible[i],
                  state: state,
                  open: _openIndex == i,
                  onToggle: (next) {
                    final key = _rowKeys[i];
                    setState(() => _openIndex = next ? i : -1);
                    if (next) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        final rowCtx = key?.currentContext;
                        if (rowCtx != null) {
                          Scrollable.ensureVisible(rowCtx,
                              duration: AppMotion.duration(
                                  rowCtx, AppMotion.expandCollapse));
                        }
                      });
                    }
                  },
                  onOpen: () => widget.onOpenStory(visible[i]),
                ),
              ],
            ],
          ),
        ),
        if (hiddenCount > 0 || _showAll)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, AppSpacing.s16, AppSpacing.screen, 0),
            child: SizedBox(
              width: double.infinity,
              child: NirjasButton(
                label: _showAll
                    ? (lang == 'bn' ? 'কম দেখুন' : 'See fewer')
                    : storyDigits(
                        lang == 'bn'
                            ? 'আরও দেখুন ($hiddenCount)'
                            : 'See more ($hiddenCount)',
                        lang),
                variant: NirjasButtonVariant.secondary,
                onPressed: () {
                  setState(() {
                    _showAll = !_showAll;
                    if (!_showAll && _openIndex >= widget.count) {
                      _openIndex = 0;
                    }
                  });
                  widget.onToggleMore();
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// One story row in the Today list: a §7.6 accordion. The summary
/// shows the category tag, the headline (max 2 lines, per the
/// component) and, when the story is read, a "পড়া হয়েছে" meta —
/// state carried in words, never colour alone. The body shows the
/// one-line essence and the button that opens the full story.
class HomeStoryRow extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final bool open;
  final ValueChanged<bool> onToggle;
  final VoidCallback onOpen;

  const HomeStoryRow({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    required this.open,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final newsLang = state.newsLang;
    final oneLiner = story.oneLinerIn(newsLang);
    final isRead = state.isStoryRead(edition.date, story.id);
    return NirjasAccordion(
      title: story.headlineIn(newsLang),
      tag: homeStoryTag(story, lang),
      fill: homeStoryFill(story),
      meta: isRead ? (lang == 'bn' ? 'পড়া হয়েছে' : 'Read') : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (oneLiner != null)
            Text(oneLiner,
                textAlign: TextAlign.justify,
                style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)))
          else
            Text(
              lang == 'bn'
                  ? 'পুরো খবর পড়তে নিচের বোতামটি চাপুন।'
                  : 'Tap below to read the full story.',
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
          const SizedBox(height: AppSpacing.s12),
          SizedBox(
            width: double.infinity,
            child: NirjasButton(
              label: lang == 'bn' ? 'পড়ুন' : 'Read story',
              variant: NirjasButtonVariant.secondary,
              onPressed: onOpen,
            ),
          ),
        ],
      ),
      open: open,
      onToggle: onToggle,
    );
  }
}

/// Category tag text (§5: the UI language controls every label).
/// 'Editorial & Opinion' has no section mapping, so it gets its
/// own label instead of leaking English into Bengali UI or
/// mislabelling it as Bangladesh (what sectionFor does).
String homeStoryTag(Story story, String lang) {
  final c = story.category.toLowerCase();
  if (c.contains('editorial') || c.contains('opinion')) {
    return lang == 'bn' ? 'সম্পাদকীয়' : 'Editorial';
  }
  return sectionName(sectionFor(story.category), lang);
}

/// Category fill (§4.1: sage Bangladesh, sky World, sand Economy
/// and Banking, blush Politics and Editorial). Technology and Jobs
/// and Education have no guide colour, so they stay neutral
/// surface rather than borrowing a wrong one.
NirjasFill homeStoryFill(Story story) {
  final c = story.category.toLowerCase();
  if (c.contains('editorial') || c.contains('opinion')) {
    return NirjasFill.blush;
  }
  return switch (sectionFor(story.category)) {
    'Bangladesh' => NirjasFill.sage,
    'World' => NirjasFill.sky,
    'Economy & Banking' => NirjasFill.sand,
    'Politics' => NirjasFill.blush,
    _ => NirjasFill.surface,
  };
}

/// Home hero carousel (Rudro 2026-11-29): the big featured card cycles
/// through EVERY story of today — one page per story, each page in a
/// different token fill — swipeable and auto-advancing every 5 seconds,
/// with a "N / 14" indicator in the tag row. Auto-advance pauses while
/// the reader touches or swipes a card and resumes 8 seconds after the
/// touch ends, and pauses while another tab is showing (TickerMode).
///
/// ONE FIXED HEIGHT ([_kHeight]) for every page, so the mission card
/// below never jumps: 300 dp, sized so header + ticker + carousel +
/// mission end above the nav bar on a 360x800 phone at 1.0x. Long
/// headlines/gists scroll inside the card (a SingleChildScrollView in
/// an Expanded) instead of growing it — no ellipsis on the headline,
/// no clipping. The hero number the old single hero showed is gone: a
/// 14-card carousel has no room for the big figure; it still lives on
/// the story screen.
///
/// Test determinism: the auto-advance timer does not start under
/// `flutter test` (FLUTTER_TEST env), so golden tests never see a
/// page change mid-capture.
class HomeHeroCarousel extends StatefulWidget {
  final List<Story> stories;
  final String lang;
  final String newsLang;
  final void Function(Story story) onOpenStory;
  final int initialIndex;

  const HomeHeroCarousel({
    super.key,
    required this.stories,
    required this.lang,
    required this.newsLang,
    required this.onOpenStory,
    this.initialIndex = 0,
  });

  @override
  State<HomeHeroCarousel> createState() => HomeHeroCarouselState();
}

class HomeHeroCarouselState extends State<HomeHeroCarousel> {
  static const _kHeight = 300.0;
  static const _kAdvanceInterval = Duration(seconds: 5);
  static const _kResumeDelay = Duration(seconds: 8);
  static const _kFills = [
    NirjasFill.sand,
    NirjasFill.sky,
    NirjasFill.blush,
    NirjasFill.sage,
  ];

  late final PageController _controller;
  late int _index;
  Timer? _autoTimer;
  Timer? _resumeTimer;
  bool _userPaused = false;

  bool get _autoEnabled => !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    _index = widget.stories.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.stories.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTimer();
  }

  void _syncTimer() {
    final visible = TickerMode.of(context);
    if (!_autoEnabled || !visible || _userPaused) {
      _autoTimer?.cancel();
      _autoTimer = null;
      return;
    }
    _autoTimer ??= Timer.periodic(_kAdvanceInterval, (_) => _advance());
  }

  void _restartAutoTimer() {
    _autoTimer?.cancel();
    _autoTimer = null;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _syncTimer();
  }

  void _advance() {
    if (!_controller.hasClients || widget.stories.isEmpty) return;
    final next = (_index + 1) % widget.stories.length;
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  void _pauseForTouch() {
    _userPaused = true;
    _autoTimer?.cancel();
    _autoTimer = null;
    _resumeTimer?.cancel();
    _resumeTimer = null;
  }

  void _scheduleResume() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(_kResumeDelay, () {
      _userPaused = false;
      _syncTimer();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _resumeTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stories = widget.stories;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Listener(
      onPointerDown: (_) => _pauseForTouch(),
      onPointerUp: (_) => _scheduleResume(),
      onPointerCancel: (_) => _scheduleResume(),
      child: SizedBox(
        // Fixed height at 1.0x (pages must not jump); grows with
        // the text scale so the headline and gist are not hidden
        // inside the inner scroll at large fonts (M5 visual QA).
        height: _kHeight *
            MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.2),
        child: PageView.builder(
          controller: _controller,
          itemCount: stories.length,
          onPageChanged: (i) {
            setState(() => _index = i);
            _restartAutoTimer();
          },
          itemBuilder: (context, i) {
            final story = stories[i];
            final oneLiner = story.oneLinerIn(widget.newsLang);
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s12,
                AppSpacing.screen,
                0,
              ),
              child: NirjasBlock(
                fill: _kFills[i % _kFills.length],
                shadowSize: NirjasShadowSize.large,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Flexible: at 360dp/2.0x the tag + counter
                        // overflowed the hero row by 19px (M5 QA).
                        Flexible(
                          child: NirjasTag(
                            label: homeStoryTag(story, widget.lang),
                            fill: homeStoryFill(story),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text(
                          '${storyDigits('${i + 1}', widget.lang)} / '
                          '${storyDigits('${stories.length}', widget.lang)}',
                          style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(brightness),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Expanded(
                      child: SingleChildScrollView(
                        primary: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              story.headlineIn(widget.newsLang),
                              style: AppType.headline.copyWith(color: ink),
                            ),
                            if (oneLiner != null) ...[
                              const SizedBox(height: AppSpacing.s8),
                              Text(
                                oneLiner,
                                style: AppType.body.copyWith(color: ink),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    SizedBox(
                      width: double.infinity,
                      child: NirjasButton(
                        label: widget.lang == 'bn'
                            ? '৩০ সেকেন্ডে পড়ুন'
                            : 'Read in 30 seconds',
                        variant: NirjasButtonVariant.secondary,
                        onPressed: () => widget.onOpenStory(story),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Today's mission progress, computed once per build from
/// existing state only — read stories, word answers / revision,
/// today's quiz history, due revision words. No new storage, no
/// invented content.
class HomeMissionProgress {
  final Story? briefing;
  final List<VocabWord> words;
  final int wordsLearned;
  final int quizDone;
  final bool revisionDone;

  /// Unified due-review count (SRS + recall + mistakes + missed
  /// cards) shown on Today (2026-12-21) — previously computed for
  /// revisionDone and thrown away.
  final int dueReviewCount;
  final int doneSteps;
  final int currentIndex;

  /// Per-step done flags, in guide order (read, words, quiz,
  /// revision) — Phase 4 (D3-8): the steps are independent, so the
  /// card shows each step's own flag instead of a leading run.
  final bool readDone;
  final bool wordsDone;
  final bool quizStepDone;

  const HomeMissionProgress({
    required this.briefing,
    required this.words,
    required this.wordsLearned,
    required this.quizDone,
    required this.revisionDone,
    this.dueReviewCount = 0,
    required this.doneSteps,
    required this.currentIndex,
    required this.readDone,
    required this.wordsDone,
    required this.quizStepDone,
  });

  static HomeMissionProgress of(AppState state, Edition edition) {
    Story? briefing;
    final featured = state.featuredStory;
    if (featured != null && featured.edition.date == edition.date) {
      briefing = featured.story;
    } else if (edition.stories.isNotEmpty) {
      briefing = edition.stories.first;
    }

    final words = <VocabWord>[];
    final seen = <String>{};
    final featuredWord = state.featuredWord;
    if (featuredWord != null && featuredWord.edition.date == edition.date) {
      words.add(featuredWord.word);
      seen.add(featuredWord.word.headword);
    }
    for (final w in edition.words) {
      if (words.length >= 3) break;
      if (seen.add(w.headword)) words.add(w);
    }
    final wordsLearned = words
        .where(
          (w) =>
              state.wordResult(edition.date, w.headword) != null ||
              state.isRevisionReviewed(edition.date, w.headword),
        )
        .length;

    final now = DateTime.now();
    var answered = 0;
    for (final r in state.quizHistory) {
      final dt = DateTime.tryParse(r.timestamp);
      if (dt != null &&
          dt.year == now.year &&
          dt.month == now.month &&
          dt.day == now.day) {
        answered += r.total;
      }
    }
    final quizDone = answered.clamp(0, 5);

    // Revision is done only when the unified review queue is
    // empty — the same definition as Forgetting Forecast and the
    // Revision header. Counting due words alone showed a check
    // while a due fact/recall/mistake was still pending.
    final dueReviewCount = state.dueReviewQueue().length;
    final revisionDone = dueReviewCount == 0;

    final readDone =
        briefing != null && state.isStoryRead(edition.date, briefing.id);
    final wordsDone = words.isNotEmpty && wordsLearned >= words.length;
    final quizStepDone = quizDone >= 5;
    // The mission is an ordered path (§9.2) but its four done flags
    // are independent (revision can be trivially done while reading
    // is not), so — Phase 4 (D3-8) — the card shows each step's own
    // flag and the header counts the flags that are actually done.
    // The old leading run hid a done step behind an undone earlier
    // one (e.g. a fresh day showed 0/4 even with nothing due for
    // revision).
    final doneFlags = [readDone, wordsDone, quizStepDone, revisionDone];
    final doneSteps = doneFlags.where((d) => d).length;
    final firstOpen = doneFlags.indexWhere((d) => !d);
    return HomeMissionProgress(
      briefing: briefing,
      words: words,
      wordsLearned: wordsLearned,
      quizDone: quizDone,
      revisionDone: revisionDone,
      dueReviewCount: dueReviewCount,
      doneSteps: doneSteps,
      currentIndex: firstOpen == -1 ? 3 : firstOpen,
      readDone: readDone,
      wordsDone: wordsDone,
      quizStepDone: quizStepDone,
    );
  }
}

/// Today's mission (§9.2): four labelled steps — পড়ুন, শব্দ,
/// কুইজ, রিভিশন — finished steps sage with a check
/// ([NirjasMissionSteps], §7.10). Phase 4 (D3-8): the steps are
/// tappable, each with its own done flag. A tap opens that step's
/// activity (briefing story / Vocabulary Lab / Quiz / Revision
/// Deck); doing the activity is what marks the step done, through
/// the existing AppState (story read, word results, quiz history,
/// due revision words) — no new persistence. All four destinations
/// stay one tap away (hero / story list for reading, Practice for
/// Quiz and Revision, Vocabulary Lab for words).
class HomeTodayMissionCard extends StatelessWidget {
  final AppState state;
  final Edition edition;
  final HomeMissionProgress progress;

  /// When set (engine-rendered home), step taps dispatch through
  /// the layout config's action binding instead of navigating
  /// directly. Functionality is identical either way.
  final ValueChanged<int>? onStepTap;

  const HomeTodayMissionCard({
    super.key,
    required this.state,
    required this.edition,
    required this.progress,
    this.onStepTap,
  });

  /// Open the tapped step's activity. Step order is the guide's:
  /// 0 read, 1 words, 2 quiz, 3 revision.
  void _openStep(BuildContext context, int index) {
    switch (index) {
      case 0:
        final briefing = progress.briefing;
        if (briefing != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => StoryDetailScreen(
                edition: edition,
                story: briefing,
                state: state,
              ),
            ),
          );
        }
      case 1:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VocabularyLabScreen(state: state),
          ),
        );
      case 2:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => QuizScreen(state: state),
          ),
        );
      case 3:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RevisionDeckScreen(state: state),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lang == 'bn' ? 'আজকের মিশন' : "Today's mission",
                  style: AppType.title.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ),
              Text(
                storyDigits('${progress.doneSteps}/4', lang) +
                    (lang == 'bn' ? ' ধাপ' : ' steps'),
                style: AppType.caption.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            lang == 'bn'
                ? '২০ মিনিটের দৈনিক পরিকল্পনা। আজকের মিশনই সেই পরিকল্পনা।'
                : "A 20-minute daily plan. Today's mission is that plan.",
            textAlign: TextAlign.justify,
            style: AppType.caption.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          NirjasMissionSteps(
            steps: lang == 'bn'
                ? const ['পড়ুন', 'শব্দ', 'কুইজ', 'রিভিশন']
                : const ['Read', 'Words', 'Quiz', 'Revision'],
            done: [
              progress.readDone,
              progress.wordsDone,
              progress.quizStepDone,
              progress.revisionDone,
            ],
            currentIndex: progress.currentIndex,
            bengaliDigits: lang == 'bn',
            onStepTap: (i) =>
                onStepTap != null ? onStepTap!(i) : _openStep(context, i),
          ),
          const SizedBox(height: AppSpacing.s12),
          // Due-review count + next action entry (2026-12-21):
          // the count Today never showed, one tap into Revision.
          Semantics(
            button: true,
            label: lang == 'bn'
                ? 'আজকের রিভিশন বাকি ${progress.dueReviewCount}টি'
                : 'Due review today: ${progress.dueReviewCount}',
            child: InkWell(
              key: const ValueKey('today-due-review'),
              onTap: () =>
                  onStepTap != null ? onStepTap!(3) : _openStep(context, 3),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.s8),
                child: Row(
                  children: [
                    Icon(
                      progress.dueReviewCount > 0
                          ? Icons.replay_circle_filled_outlined
                          : Icons.check_circle_outline,
                      size: AppIconSizes.standard,
                      color: accent,
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        storyDigits(
                          progress.dueReviewCount > 0
                              ? (lang == 'bn'
                                  ? 'আজকের রিভিশন বাকি: '
                                      '${progress.dueReviewCount}টি — '
                                      'এখনই শুরু করুন'
                                  : 'Due review today: '
                                      '${progress.dueReviewCount} — '
                                      'start now')
                              : (lang == 'bn'
                                  ? 'আজকের রিভিশন শেষ — পরের ধাপ: '
                                      '${const ['পড়ুন', 'শব্দ', 'কুইজ', 'রিভিশন'][progress.currentIndex]}'
                                  : 'Review clear today — next: '
                                      '${const ['Read', 'Words', 'Quiz', 'Revision'][progress.currentIndex]}'),
                          lang,
                        ),
                        style: AppType.bodyStrong.copyWith(
                          color: AppColors.inkFor(brightness),
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One remote-config announcement banner (max 3, dismissible,
/// date-windowed). The action opens an https URL, a story, or one
/// of the 8 existing screens — anything else is ignored.
/// Tokenised (Phase 3): a surface Block, accent icon, 48 dp
/// action target (§11).
class HomeAnnouncementCard extends StatelessWidget {
  final AppState state;
  final String id;

  const HomeAnnouncementCard(
      {super.key, required this.state, required this.id});

  @override
  Widget build(BuildContext context) {
    final a = state.uiConfig.activeAnnouncements.firstWhere(
      (e) => e.id == id,
      orElse: () => state.uiConfig.activeAnnouncements.first,
    );
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.s12,
        AppSpacing.screen,
        0,
      ),
      child: NirjasBlock(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s12,
          AppSpacing.s12,
          AppSpacing.s8,
          AppSpacing.s12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              a.style == 'exam'
                  ? Icons.school_outlined
                  : a.style == 'update'
                      ? Icons.system_update
                      : Icons.info_outline,
              size: AppIconSizes.standard,
              color: accent,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.title(state.lang),
                      style: AppType.bodyStrong.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness))),
                  if (a.body(state.lang).isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      a.body(state.lang),
                      textAlign: TextAlign.justify,
                      style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                  if (a.actionType != 'none' &&
                      a.actionLabel(state.lang).isNotEmpty)
                    TextButton(
                      onPressed: () => _runAction(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 48),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(a.actionLabel(state.lang)),
                    ),
                ],
              ),
            ),
            if (a.dismissible)
              IconButton(
                onPressed: () => state.dismissAnnouncement(a.id),
                icon: const Icon(Icons.close, size: AppIconSizes.control),
                tooltip: state.t('close'),
              ),
          ],
        ),
      ),
    );
  }

  void _runAction(BuildContext context) {
    final a = state.uiConfig.activeAnnouncements.firstWhere(
      (e) => e.id == id,
      orElse: () => state.uiConfig.activeAnnouncements.first,
    );
    if (a.actionType == 'url') {
      final uri = Uri.tryParse(a.actionTarget);
      if (uri != null && uri.scheme == 'https') {
        openExternalUrl(a.actionTarget);
      }
      return;
    }
    if (a.actionType == 'story') {
      final parts = a.actionTarget.split(':');
      if (parts.length != 2) return;
      final story = state.findStory(parts[0], parts[1]);
      final edition = state.findEdition(parts[0]);
      if (story != null && edition != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => StoryDetailScreen(
              edition: edition,
              story: story,
              state: state,
            ),
          ),
        );
      }
      return;
    }
    if (a.actionType == 'screen') {
      final target = a.actionTarget;
      Widget? page;
      switch (target) {
        case 'search':
          page = SearchScreen(state: state);
        case 'english':
          page = EnglishScreen(state: state);
        case 'quiz':
          page = QuizScreen(state: state);
        case 'profile':
          page = ProfileScreen(state: state);
        case 'currentAffairs':
          page = AllNewsScreen(state: state);
        case 'editorial':
          page = AllNewsScreen(state: state);
        case 'library':
          page = AllNewsScreen(state: state);
      }
      if (page != null) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => page!),
        );
      }
    }
  }
}

/// Self-update banner (2013): shown when GitHub advertises a newer
/// app version. Update opens the APK URL in the browser — the browser
/// downloads it and Android's installer takes over, one Install tap.
/// Later hides the banner for this session.
/// Tokenised (Phase 3): a surface Block, 48 dp action targets.
class HomeUpdateBanner extends StatelessWidget {
  final AppState state;
  final UpdateInfo info;

  const HomeUpdateBanner({super.key, required this.state, required this.info});

  Future<void> _openUpdate() async {
    final uri = Uri.tryParse(info.apkUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.s12,
        AppSpacing.screen,
        0,
      ),
      child: NirjasBlock(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s12,
          AppSpacing.s12,
          AppSpacing.s8,
          AppSpacing.s12,
        ),
        child: Row(
          children: [
            Icon(Icons.system_update,
                size: AppIconSizes.standard, color: accent),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.t('updateAvailable'),
                    style: AppType.bodyStrong.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    '${state.t('updateVersion')} ${info.versionName}',
                    style: AppType.caption.copyWith(
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _openUpdate,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 48),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(state.t('updateNow')),
            ),
            IconButton(
              onPressed: state.dismissUpdate,
              icon: const Icon(Icons.close, size: AppIconSizes.control),
              tooltip: state.t('updateLater'),
            ),
          ],
        ),
      ),
    );
  }
}
