/// Home tab — Today (guide §9.2, Phase 3). Exactly this order
/// above the fold: header (wordmark sticker left, streak tag
/// right), ticker, hero block, mission block, then the story list.
/// Everything else is one tap away: the Explore entry below the
/// story list, the Practice / Exam / Me tabs.
///
/// What moved off Today (guide §6.3 — nothing removed, all one
/// tap away, see the Phase 3 Group 1 report):
/// * Search, All News, Current Affairs, Editorial, Opinion,
///   Topics, World, Research, Memory Palace, Twin Compare,
///   Passport Stamp Book, Signal Board, Knowledge Map → Explore.
/// * English, Quiz, Vocabulary Lab, Flashcards, Revision Deck,
///   Fake or Real, Confusable Pairs → Practice tab.
/// * Syllabus map → Exam tab (Exam desk, §9.9).
/// * The mission's old "সংযোগ খুলুন" step is gone: the guide's
///   mission is exactly পড়ুন / শব্দ / কুইজ / রিভিশন. Connections
///   still live in each story's detail screen.
/// * The section filter chips moved to All News (Explore).
///
/// Kept on Today: announcements + update banner (transient system
/// notices, directly under the header), the edition switcher
/// (wordmark / dateline tap), pull-to-refresh.
library;

import 'package:flutter/material.dart';

import '../data/loader.dart';
import '../data/strings.dart';
import '../models.dart';
import '../services/sync_coordinator.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/app_theme.dart';
import '../widgets/day_tile.dart';
import '../widgets/home_sections.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/ui_style_tokens.dart';
import 'quiz_screen.dart';
import 'revision_deck_screen.dart';
import 'story_detail_screen.dart';
import 'vocabulary_lab_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppState state;

  /// Layout profile controller (Dynamic UI Engine). Defaults to
  /// the shared instance; tests inject their own.
  final UiProfileController? uiController;

  const HomeScreen({super.key, required this.state, this.uiController});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<void> _refresh() async {
    // Phase 5: pull-to-refresh also checks the remote index (default
    // Pages URL, or a stored override) and re-reads the editions;
    // any failure leaves the bundled editions in place.
    // It also re-fetches the remote UI config (forced, bypassing
    // the 15-minute throttle).
    await editionSyncCoordinator(widget.state)
        .sync(reason: SyncReason.pullRefresh);
    await widget.state.loadUiConfig(force: true);
  }

  void _openStory(
    BuildContext context,
    Edition edition,
    Story story, {
    ReadingDepth depth = ReadingDepth.deep,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StoryDetailScreen(
          edition: edition,
          story: story,
          state: widget.state,
          initialDepth: depth,
        ),
      ),
    );
  }

  void _showEditionSheet(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final newsLang = state.newsLang;
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      shape: RoundedRectangleBorder(borderRadius: AppShapes.sheet),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.s8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairlineFor(brightness),
                borderRadius: AppShapes.metaPill,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.s8,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  state.t('editionsTitle'),
                  style: AppType.title.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: state.editions.length,
                itemBuilder: (context, i) {
                  final e = state.editions[i];
                  final selected = e.date == state.selectedEdition?.date;
                  return Semantics(
                    button: true,
                    selected: selected,
                    child: InkWell(
                      onTap: () {
                        state.selectEdition(e.date);
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        color: selected
                            ? AppColors.sandFor(brightness)
                            : Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screen,
                          vertical: AppSpacing.s8,
                        ),
                        child: Row(
                          children: [
                            DayTile(isoDate: e.date, lang: newsLang),
                            const SizedBox(width: AppSpacing.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatEditionDateLong(e.date, newsLang),
                                    style: AppType.body.copyWith(
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: selected ? accent : null,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s4),
                                  Text(
                                    storyDigits(
                                      '${e.storyCount} ${state.t('stories')} • '
                                      '${e.wordCount} ${state.t('words')} • '
                                      '${e.mcqCount} ${state.t('mcqs')}',
                                      lang,
                                    ),
                                    style: AppType.caption.copyWith(
                                      color: AppColors.secondaryFor(brightness),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (selected)
                              Icon(Icons.check,
                                  size: AppIconSizes.control, color: accent),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final edition = state.selectedEdition;
    if (edition == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: NirjasEmptyState(
            sentence: state.t('errorLoading'),
            actionLabel: state.t('retry'),
            onAction: _refresh,
          ),
        ),
      );
    }
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    // Dynamic UI Engine (P0): home renders from layout
    // configuration through the shared section builders
    // (home_sections.dart — the same builders the Visual Builder
    // preview uses, P3 M4). The default profile reproduces the
    // exact pre-engine section order and widgets; user edits
    // apply live through the profile controller (scoped rebuild
    // of this screen only, not AppState).
    final controller = _uiController;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final layout = controller.screen('home');
        final root = layout?.root ?? defaultUiProfile().screen('home')!.root;
        final renderer = UiRenderer(
          homeSectionRegistries(
            state: state,
            edition: edition,
            onEditionSwitcher: _showEditionSheet,
            onOpenStory: (ctx, ed, story, depth) =>
                _openStory(ctx, ed, story, depth: depth),
            onMissionStep: (ctx, step) => _openMissionStep(
                ctx, edition, HomeMissionProgress.of(state, edition), step),
          ),
        );
        return RefreshIndicator(
          onRefresh: _refresh,
          color: accent,
          child: UiStyleScope(
            colorResolver: nirjasColorToken,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                ...renderer.renderSlivers(context, root),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.s24),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  UiProfileController get _uiController =>
      widget.uiController ?? UiProfileController.shared;

  @override
  void initState() {
    super.initState();
    // Default profile paints first; a saved customization then
    // applies live when loading completes.
    _uiController.ensureLoaded();
  }

  /// Mission step destinations (guide order: read, words, quiz,
  /// revision). Bound as action `mission.step.open`.
  void _openMissionStep(
    BuildContext context,
    Edition edition,
    HomeMissionProgress progress,
    int index,
  ) {
    final state = widget.state;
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
}
