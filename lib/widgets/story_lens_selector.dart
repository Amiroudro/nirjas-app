/// One Event, Many Lenses — selector + lens view (Rudro, 2026-11-27).
///
/// Self-contained: the coordinator places ONE widget on the Story DNA
/// page — `StoryLensView(story: story, lang: state.lang, ...)` — and
/// the widget computes the available lenses itself from
/// `lib/data/story_lenses.dart`. It is NOT wired into nav or the story
/// screen by this file.
///
/// ```dart
/// StoryLensView(
///   story: story,                 // required: the Story to view
///   lang: state.lang,             // required: 'en' (default) or 'bn'
///   relatedStories: related,      // optional: LinkIndex StoryRefs for
///                                 //   this story (DNA page already has
///                                 //   them); only 'World'-category ones
///                                 //   feed the international lens.
///   initialLens: StoryLens.legal, // optional: start on this lens when
///                                 //   available, else the first lens.
///   onLensChanged: (lens) {},     // optional: called on every switch.
///   onRelatedStoryTap: (ref) {},  // optional: tap-through for a
///                                 //   related story; without it the
///                                 //   related items render as text.
/// )
/// ```
///
/// Zero lenses: when the story carries nothing for any lens the widget
/// renders [SizedBox.shrink] — the coordinator hides the section
/// entirely (check `availableLenses(story).isNotEmpty` first if the
/// heading must be hidden too). In the bundled editions this never
/// happens: every story carries `why_it_matters`, so the human lens is
/// always available.
///
/// Scroll behaviour (assumption the coordinator relies on): this
/// widget owns NO scrollable and NO ScrollController. It is a plain
/// [Column] sized to its content, and switching lenses is a local
/// `setState` that rebuilds only this subtree — so when the DNA page
/// places it inside the page's existing scroll view, the page's scroll
/// offset does not move on a switch. Give it a stable key (e.g.
/// `ValueKey(story.id)`) so its selected lens survives parent
/// rebuilds; when the story itself changes, the widget resets to the
/// first available lens.
///
/// Colours come only from [AppColors] in `app_theme.dart`: selected
/// chip is teal fill with white text (9.73:1 light, 7.33:1 dark),
/// unselected chips are ink on oat surface, framing text is the
/// secondary ink. Pink appears only as the small bullet dot
/// ([AppColors.pop] is non-text). No colour is hardcoded here.
library;

import 'package:flutter/material.dart';

import '../data/link_index.dart';
import '../data/story_lenses.dart';
import '../data/strings.dart';
import '../models.dart';
import 'app_theme.dart';

/// The lens selector + active lens view for one story on the DNA page.
class StoryLensView extends StatefulWidget {
  /// The story to view through the lenses.
  final Story story;

  /// UI language: 'en' (default) or 'bn'. Strings come from
  /// `lib/data/strings.dart` in both tables.
  final String lang;

  /// Related stories for this story (from [LinkIndex] on the DNA
  /// page). Only 'World'-category ones feed the international lens;
  /// omit to compute lenses from the story alone.
  final List<StoryRef> relatedStories;

  /// Lens to start on when available; otherwise the first available
  /// lens. Defaults to the first available lens.
  final StoryLens? initialLens;

  /// Called with the newly active lens on every switch.
  final ValueChanged<StoryLens>? onLensChanged;

  /// Tap-through for a related-story item in the international lens.
  /// When null, related items render as plain text.
  final ValueChanged<StoryRef>? onRelatedStoryTap;

  const StoryLensView({
    super.key,
    required this.story,
    required this.lang,
    this.relatedStories = const [],
    this.initialLens,
    this.onLensChanged,
    this.onRelatedStoryTap,
  });

  @override
  State<StoryLensView> createState() => _StoryLensViewState();
}

class _StoryLensViewState extends State<StoryLensView> {
  late List<StoryLens> _available;
  late StoryLens _active;

  String _t(String key) => stringsFor(widget.lang)[key] ?? key;

  void _compute({StoryLens? preferred}) {
    _available = availableLenses(
      widget.story,
      relatedStories: widget.relatedStories,
    );
    if (_available.isEmpty) return;
    if (preferred != null && _available.contains(preferred)) {
      _active = preferred;
    } else if (!_available.contains(_active)) {
      _active = _available.first;
    }
  }

  @override
  void initState() {
    super.initState();
    _active = widget.initialLens ?? StoryLens.economic;
    _compute(preferred: widget.initialLens);
  }

  @override
  void didUpdateWidget(StoryLensView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.story.id != widget.story.id ||
        oldWidget.relatedStories != widget.relatedStories) {
      // A different story: reset to the first available lens.
      _active = widget.initialLens ?? StoryLens.economic;
      _compute(preferred: widget.initialLens);
    } else {
      _compute();
    }
  }

  void _select(StoryLens lens) {
    if (lens == _active) return;
    setState(() => _active = lens);
    widget.onLensChanged?.call(lens);
  }

  @override
  Widget build(BuildContext context) {
    if (_available.isEmpty) return const SizedBox.shrink();
    final brightness = Theme.of(context).brightness;
    final section =
        lensSection(widget.story, _active, relatedStories: widget.relatedStories)!;
    final countText = _t('lensCount').replaceAll(
        // Bengali digits in Bengali mode (phase4, 2026-11-27):
        // '২টি দৃষ্টিভঙ্গি', not '2টি দৃষ্টিভঙ্গি'.
        '{n}',
        storyDigits('${_available.length}', widget.lang));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LearnSectionLabel('${_t('lensTitle')} · $countText'),
        // Selector: one chip per available lens only. A lens with no
        // material for this story has no chip at all.
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final lens in _available)
              ChoiceChip(
                label: Text(_t(lensLabelKeys[lens]!)),
                selected: lens == _active,
                onSelected: (_) => _select(lens),
                selectedColor: AppColors.primaryFor(brightness),
                backgroundColor: AppColors.surfaceFor(brightness),
                labelStyle: AppType.chip.copyWith(color: lens == _active
                      ? Colors.white
                      : AppColors.inkFor(brightness)),
                shape: ShapeConfig.active
                    .styleFor(SurfaceRole.chip)
                    .border(),
                showCheckmark: false,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        // One-line framing sentence (UI text, not story content).
        Text(
          _t(lensFramingKeys[_active]!),
          style: AppType.bodySmall.copyWith(color: AppColors.secondaryFor(brightness)),
        ),
        const SizedBox(height: AppSpacing.s12),
        // The active lens view: the story's own items, grouped by the
        // field they came from, in lensFields table order. One fact
        // appears once (deduplicated in lensSection); switching lenses
        // shows the new lens only.
        for (final field in section.fieldsPresent) ...[
          LearnSectionLabel(_t(lensFieldLabelKeys[field]!)),
          for (final item in section.itemsFor(field))
            _LensItemRow(
              item: item,
              lang: widget.lang,
              onRelatedStoryTap: widget.onRelatedStoryTap,
            ),
          const SizedBox(height: AppSpacing.s8),
        ],
      ],
    );
  }
}

/// One lens item: a pink bullet dot + the story's own text. A label
/// (fact label, institution name, knowledge-map node) renders bold
/// before the text; a source line renders under it when the data
/// carries one.
class _LensItemRow extends StatelessWidget {
  final LensItem item;
  final String lang;
  final ValueChanged<StoryRef>? onRelatedStoryTap;

  const _LensItemRow({
    required this.item,
    required this.lang,
    this.onRelatedStoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final faint = AppColors.faintFor(brightness);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: AppType.rowSummary.copyWith(color: ink),
            children: [
              if (item.label != null && item.label != item.text)
                TextSpan(
                  text: '${item.label}: ',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              TextSpan(text: item.text),
            ],
          ),
        ),
        if (item.sourceName != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s2),
            child: Text(
              '${stringsFor(lang)['source'] ?? 'Source'}: ${item.sourceName}',
              style: AppType.meta.copyWith(color: faint),
            ),
          ),
      ],
    );
    final row = Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s8),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: AppShapes.dot,
                color: AppColors.pop,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(child: body),
        ],
      ),
    );
    final ref = item.relatedStory;
    if (ref != null && onRelatedStoryTap != null) {
      return InkWell(
        onTap: () => onRelatedStoryTap!(ref),
        child: row,
      );
    }
    return row;
  }
}
