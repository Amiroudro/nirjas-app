/// Newspaper Opinion / Different Viewpoints: the existing
/// Editorial list, plus viewpoints tabs by paper (real
/// `sources[].publication` where present) and a "কী মিলে? কী ভিন্ন?"
/// footer. The footer shows real per-paper viewpoints from
/// `story.viewpoints` and real `story.opinion_comparison` where the
/// renovation (2026-11-26) added them; where a story has no verified
/// viewpoints, the footer keeps its sample note. §8.2: the footer
/// shows at most 5 viewpoint stories, then "আরও দেখুন (N)".
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/story_card.dart';
import 'editorial_screen.dart';
import 'hub_widgets.dart';
import 'story_detail_screen.dart';

class NewspaperOpinionScreen extends StatefulWidget {
  final AppState state;

  const NewspaperOpinionScreen({super.key, required this.state});

  @override
  State<NewspaperOpinionScreen> createState() => _NewspaperOpinionScreenState();
}

class _NewspaperOpinionScreenState extends State<NewspaperOpinionScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final edition = state.selectedEdition;
    if (edition == null) {
      return Scaffold(
        appBar: NirjasAppBar(
            title: lang == 'bn' ? 'সংবাদপত্রের মতামত' : 'Newspaper Opinion'),
        body: SafeArea(
          top: false,
          bottom: true,
          child:
              EmptyState(icon: Icons.newspaper, body: state.t('errorLoading')),
        ),
      );
    }
    final editorials = edition.stories.where(isEditorial).toList();
    // Real per-paper viewpoints (renovation 2026-11-26) in the
    // selected edition; fall back to all editions if this one has none.
    final viewpointStories =
        edition.stories.where((s) => s.viewpoints.isNotEmpty).toList();
    final allViewpointStories = viewpointStories.isNotEmpty
        ? viewpointStories
        : state.editions
            .expand((e) => e.stories)
            .where((s) => s.viewpoints.isNotEmpty)
            .take(5)
            .toList();
    // Real publications across all editions, most frequent first.
    final pubCounts = <String, int>{};
    for (final e in state.editions) {
      for (final s in e.stories) {
        for (final src in s.sources) {
          if (src.publication.trim().isEmpty) continue;
          pubCounts[src.publication] = (pubCounts[src.publication] ?? 0) + 1;
        }
      }
    }
    final pubs = pubCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topPubs = pubs.take(4).map((e) => e.key).toList();
    final tabs = [
      lang == 'bn' ? 'সব মতামত' : 'All opinions',
      ...topPubs,
    ];
    final selectedPub = _tab == 0 ? null : topPubs[_tab - 1];
    final shown = selectedPub == null
        ? editorials
        : editorials
            .where(
                (s) => s.sources.any((src) => src.publication == selectedPub))
            .toList();

    return Scaffold(
      appBar: NirjasAppBar(
          title: lang == 'bn' ? 'সংবাদপত্রের মতামত' : 'Newspaper Opinion'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.s12),
            FilterChips(
              labels: tabs,
              selected: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: AppSpacing.s8),
            Expanded(
              child: shown.isEmpty
                  ? SingleChildScrollView(
                      child: Column(
                        children: [
                          EmptyState(
                            icon: Icons.edit_note,
                            title: state.t('editorialEmptyTitle'),
                            body: state.t('editorialEmptyBody'),
                          ),
                          _ComparisonFooter(
                              viewpointStories: allViewpointStories,
                              lang: lang),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                      itemCount: shown.length + 1,
                      itemBuilder: (context, i) {
                        if (i == shown.length) {
                          return _ComparisonFooter(
                              viewpointStories: allViewpointStories,
                              lang: lang);
                        }
                        final story = shown[i];
                        return StoryCard(
                          edition: edition,
                          story: story,
                          state: state,
                          index: i,
                          showDivider: i < shown.length - 1,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => StoryDetailScreen(
                                edition: edition,
                                story: story,
                                state: state,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonFooter extends StatefulWidget {
  final List<Story> viewpointStories;
  final String lang;

  const _ComparisonFooter({required this.viewpointStories, required this.lang});

  @override
  State<_ComparisonFooter> createState() => _ComparisonFooterState();
}

class _ComparisonFooterState extends State<_ComparisonFooter> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final stories = widget.viewpointStories;
    if (stories.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.s8,
          AppSpacing.screen,
          0,
        ),
        child: NirjasBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'কী মিলে? কী ভিন্ন?',
                      style: AppType.bodyStrong.copyWith(color: ink),
                    ),
                  ),
                  const SampleBadge(),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'একই বিষয়ে বিভিন্ন পত্রিকার মতামত পাশাপাশি তুলনা করার যাচাই করা তথ্য এখনও পাওয়া যায়নি। ভবিষ্যতে প্রতিটি পত্রিকার অবস্থান এখানে দেখাবে, মিল ও ভিন্নতা আলাদা করে।',
                textAlign: TextAlign.justify,
                style: AppType.bodySmall.copyWith(height: 1.65, color: ink),
              ),
            ],
          ),
        ),
      );
    }
    final shown = _showAll ? stories : stories.take(5).toList();
    final remaining = stories.length - shown.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.s8,
        AppSpacing.screen,
        0,
      ),
      child: NirjasBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'পত্রিকার অবস্থান',
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            if (shown.any((s) => s.opinionComparison != null)) ...[
              Text(
                'কী মিলে? কী ভিন্ন?',
                style: AppType.bodyStrong.copyWith(color: ink),
              ),
              const SizedBox(height: AppSpacing.s4),
            ],
            for (final story in shown) ...[
              Text(
                story.headline,
                style: AppType.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.65,
                  color: ink,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              for (final viewpoint in story.viewpoints)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${viewpoint.publication}: ${viewpoint.stanceBn}',
                        style: AppType.bodySmall.copyWith(
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        viewpoint.summaryBn,
                        textAlign: TextAlign.justify,
                        style: AppType.bodySmall
                            .copyWith(height: 1.65, color: ink),
                      ),
                      if (viewpoint.sourceName != null)
                        Text(
                          'উৎস: ${viewpoint.sourceName}',
                          style: AppType.caption.copyWith(color: muted),
                        ),
                    ],
                  ),
                ),
              if (story.opinionComparison != null) ...[
                const SizedBox(height: AppSpacing.s4),
                if (story.opinionComparison!.matches.isNotEmpty) ...[
                  Text('মিল:',
                      style: AppType.bodySmall
                          .copyWith(fontWeight: FontWeight.w700, color: ink)),
                  for (final m in story.opinionComparison!.matches)
                    Text('•  $m',
                        style: AppType.bodySmall
                            .copyWith(height: 1.65, color: ink)),
                ],
                if (story.opinionComparison!.differs.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s4),
                  Text('ভিন্নতা:',
                      style: AppType.bodySmall
                          .copyWith(fontWeight: FontWeight.w700, color: ink)),
                  for (final d in story.opinionComparison!.differs)
                    Text('•  $d',
                        style: AppType.bodySmall
                            .copyWith(height: 1.65, color: ink)),
                ],
                const SizedBox(height: AppSpacing.s8),
              ],
            ],
            if (remaining > 0)
              NirjasButton(
                label: widget.lang == 'bn'
                    ? 'আরও দেখুন (${storyDigits('$remaining', widget.lang)})'
                    : 'See more (${storyDigits('$remaining', widget.lang)})',
                variant: NirjasButtonVariant.quiet,
                onPressed: () => setState(() => _showAll = true),
              ),
          ],
        ),
      ),
    );
  }
}
