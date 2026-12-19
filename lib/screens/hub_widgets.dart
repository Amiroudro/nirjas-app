/// Shared helpers for the merged-UI screens (2026-11-26), restyled
/// to the guide in Phase 3 Group 3 (2026-11-27): the "নমুনা" sample
/// badge, story opening, relevance pill, filter chips and the
/// all-editions story list. Public API is unchanged (same names,
/// params, return types) so other groups consume it unchanged.
///
/// Filter chips are now [NirjasChip] (§7.3: sand fill + check when
/// selected, never colour alone). The sample badge is a [NirjasTag].
/// All text uses [AppType] styles; all spacing uses [AppSpacing].
library;

import 'package:flutter/material.dart';

import '../data/sections.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import 'story_detail_screen.dart';

/// Opens a story on its detail page.
void openStory(
  BuildContext context,
  AppState state,
  Edition edition,
  Story story,
) {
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

/// Every story in every loaded edition, newest edition first.
List<({Edition edition, Story story})> allStories(AppState state) {
  final out = <({Edition edition, Story story})>[];
  final sorted = [...state.editions]..sort((a, b) => b.date.compareTo(a.date));
  for (final e in sorted) {
    for (final s in e.stories) {
      out.add((edition: e, story: s));
    }
  }
  return out;
}

/// Every word in every loaded edition, newest first.
List<({Edition edition, VocabWord word})> allWords(AppState state) {
  final out = <({Edition edition, VocabWord word})>[];
  final sorted = [...state.editions]..sort((a, b) => b.date.compareTo(a.date));
  for (final e in sorted) {
    for (final w in [...e.words, ...e.revisionWords]) {
      out.add((edition: e, word: w));
    }
  }
  return out;
}

/// "নমুনা" badge: marks sample content derived from the boards until
/// the engine emits the real data. Shown next to every sample-only
/// section, never hidden.
class SampleBadge extends StatelessWidget {
  const SampleBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return const NirjasTag(label: 'নমুনা');
  }
}

/// Small note under a sample section explaining why it is a sample.
class SampleNote extends StatelessWidget {
  final String text;

  const SampleNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: Text(
        text,
        textAlign: TextAlign.justify,
        style: AppType.caption.copyWith(
          height: 1.65,
          color: AppColors.secondaryFor(brightness),
        ),
      ),
    );
  }
}

/// Relevance as High/Medium only, the boards' invented 9.0/8.0/7.0
/// scores are never shown.
String relevanceBn(String? level, AppState state) {
  return switch (level) {
    'High' => state.t('relevanceHigh'),
    'Medium' => state.t('relevanceMedium'),
    'Low' => state.t('relevanceLow'),
    _ => state.t('relevanceUnknown'),
  };
}

/// Selectable filter chips (§7.3): one [NirjasChip] per label,
/// selected chip carries sand fill + check, never colour alone.
class FilterChips extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  const FilterChips({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s8),
              child: NirjasChip(
                label: labels[i],
                selected: selected == i,
                onSelected: (_) => onSelected(i),
              ),
            ),
        ],
      ),
    );
  }
}

/// A screen header: title + optional subtitle. M2: delegates to
/// the single header grammar ([NirjasHeader]); kept as a name so
/// existing hub call sites compile unchanged. New code should
/// use [NirjasHeader] directly.
class HubHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const HubHeader(
      {super.key, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) =>
      NirjasHeader(title: title, subtitle: subtitle, trailing: trailing);
}

/// Counts of stories per section across all loaded editions.
Map<String, int> sectionCounts(AppState state) {
  final counts = <String, int>{for (final s in sixSections) s: 0};
  for (final e in state.editions) {
    for (final s in e.stories) {
      final section = sectionFor(s.category);
      counts[section] = (counts[section] ?? 0) + 1;
    }
  }
  return counts;
}
