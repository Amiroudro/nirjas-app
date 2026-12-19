/// Signal Board screen (Rudro, 2026-11-27), restyled to the guide
/// in Phase 3 Group 3. Reached from Read behind the "Trends" row
/// (§6.2): the board is clear enough to build, not hide. Every
/// signal carries, in plain words, WHY it appeared (its rule and
/// its numbers) plus its evidence and a link to its stories.
///
/// A Signal Board is NOT a trend page: it highlights importance,
/// acceleration, uncertainty and undercoverage, never popularity.
/// No AI, no hidden score.
///
/// The coordinator wires this screen into the nav and supplies
/// [onOpenStory]: `void Function(String editionDate, String storyId)`
///, called when the reader taps a story link. The screen does not
/// resolve editions itself; it only passes the edition date + story
/// id the signal carries, and the coordinator opens the story page
/// (e.g. via `openStory` in hub_widgets.dart after finding the
/// edition + story in `AppState.editions`).
///
/// [signals] is the parsed board (see [loadSignals] in
/// lib/data/signals.dart); [designedNotBuilt] names the two staged
/// signal types so the reader can see what is coming without ever
/// seeing a fake signal for them.
library;

import 'package:flutter/material.dart';

import '../data/signals.dart';
import '../data/strings.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

class SignalBoardScreen extends StatefulWidget {
  final AppState state;
  final List<Signal> signals;
  final List<StagedSignalDesign> designedNotBuilt;
  final String latestDate;

  /// Called with (editionDate, storyId) when the reader taps a
  /// story link. The coordinator must provide this, it owns
  /// opening the story page.
  final void Function(String editionDate, String storyId) onOpenStory;

  const SignalBoardScreen({
    super.key,
    required this.state,
    required this.signals,
    required this.onOpenStory,
    this.designedNotBuilt = stagedSignalDesigns,
    this.latestDate = '',
  });

  @override
  State<SignalBoardScreen> createState() => _SignalBoardScreenState();
}

class _SignalBoardScreenState extends State<SignalBoardScreen> {
  /// Evidence rows shown before the "show more" button, per card.
  final Map<String, bool> _expanded = {};

  String _t(String key) => widget.state.t(key);

  String _typeLabel(SignalType type) => switch (type) {
        SignalType.suddenEmergence => _t('signalSuddenEmergence'),
        SignalType.coverageSurge => _t('signalCoverageSurge'),
        SignalType.repeatedReference => _t('signalRepeatedReference'),
        SignalType.narrowCoverage => _t('signalNarrowCoverage'),
      };

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      appBar: NirjasAppBar(title: _t('signalBoard')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: widget.signals.isEmpty
            ? _emptyState()
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.screen),
                children: [
                  Text(
                    _t('signalBoardIntro'),
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(height: 1.7, color: muted),
                  ),
                  if (widget.latestDate.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      _t('signalUpdated')
                          .replaceAll('{date}', widget.latestDate),
                      style: AppType.caption.copyWith(color: muted),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  for (var i = 0; i < widget.signals.length; i++) ...[
                    FadeSlideIn(
                      index: i,
                      child: _signalCard(widget.signals[i], ink, muted),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                  ],
                  const SizedBox(height: AppSpacing.s12),
                  _designedSection(ink, muted),
                ],
              ),
      ),
    );
  }

  Widget _emptyState() {
    return EmptyState(
      icon: Icons.sensors_outlined,
      title: _t('signalNoSignals'),
      body: _t('signalNoSignalsBody'),
    );
  }

  Widget _signalCard(Signal signal, Color ink, Color muted) {
    final expanded = _expanded[signal.id] ?? false;
    const shownEvidence = 5;
    final evidence = expanded
        ? signal.evidence
        : signal.evidence.take(shownEvidence).toList();
    final certain = signal.certainty == 'certain';
    final lang = widget.state.lang;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kicker line, not tag pills (M4): type and certainty
          // are metadata; colour alone never carries certainty.
          Text(
            '${_typeLabel(signal.type)} • ${certain ? _t('signalCertain') : _t('signalUncertain')}',
            style: AppType.kicker.copyWith(
              color: certain
                  ? AppColors.successFor(Theme.of(context).brightness)
                  : AppColors.warningFor(Theme.of(context).brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(signal.topic, style: AppType.title.copyWith(color: ink)),
          const SizedBox(height: AppSpacing.s4),
          Text(
            signal.title,
            textAlign: TextAlign.justify,
            style: AppType.bodySmall.copyWith(height: 1.65, color: muted),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            _t('signalWhy'),
            style: AppType.bodySmall
                .copyWith(fontWeight: FontWeight.w700, color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            signal.why,
            textAlign: TextAlign.justify,
            style: AppType.bodySmall.copyWith(height: 1.65, color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            signal.rule,
            textAlign: TextAlign.justify,
            style: AppType.bodySmall.copyWith(height: 1.65, color: muted),
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              NirjasTag(
                label: storyDigits(
                  '${signal.numbers.articleCount} ${_t('signalArticles')}',
                  lang,
                ),
              ),
              NirjasTag(
                label: storyDigits(
                  '${signal.numbers.sourceCount} ${_t('signalSources')}',
                  lang,
                ),
              ),
              if (signal.numbers.baselinePerDay != null)
                NirjasTag(
                  label: storyDigits(
                    _t('signalBaseline').replaceAll(
                      '{n}',
                      signal.numbers.baselinePerDay!.toStringAsFixed(1),
                    ),
                    lang,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            _t('signalEvidence'),
            style: AppType.bodySmall
                .copyWith(fontWeight: FontWeight.w700, color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          for (final item in evidence)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s4),
              child: Text(
                '${item.source}: ${item.title}',
                style: AppType.bodySmall.copyWith(height: 1.65, color: ink),
              ),
            ),
          if (signal.evidence.length > shownEvidence)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s8),
              child: NirjasButton(
                label: expanded
                    ? _t('signalShowLess')
                    : storyDigits(
                        _t('signalMoreEvidence').replaceAll(
                          '{n}',
                          '${signal.evidence.length - shownEvidence}',
                        ),
                        lang,
                      ),
                variant: NirjasButtonVariant.quiet,
                onPressed: () => setState(
                  () => _expanded[signal.id] = !expanded,
                ),
              ),
            ),
          if (signal.storyLinks.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(
              _t('signalStories'),
              style: AppType.bodySmall
                  .copyWith(fontWeight: FontWeight.w700, color: ink),
            ),
            const SizedBox(height: AppSpacing.s4),
            for (final link in signal.storyLinks)
              _StoryLinkRow(
                label: link.headline,
                onTap: () => widget.onOpenStory(link.editionDate, link.storyId),
              ),
          ],
        ],
      ),
    );
  }

  Widget _designedSection(Color ink, Color muted) {
    final lang = widget.state.lang;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('signalDesignedTitle'),
            style: AppType.bodySmall
                .copyWith(fontWeight: FontWeight.w700, color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            _t('signalDesignedBody'),
            textAlign: TextAlign.justify,
            style: AppType.bodySmall.copyWith(height: 1.65, color: muted),
          ),
          for (final design in widget.designedNotBuilt) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              design.type == 'officials_language_change'
                  ? (lang == 'bn'
                      ? 'কর্মকর্তাদের ভাষার পরিবর্তন'
                      : 'Officials’ language change')
                  : (lang == 'bn'
                      ? 'ছড়ানো বনাম নিশ্চিতকরণ'
                      : 'Spread vs corroboration'),
              style: AppType.bodySmall
                  .copyWith(fontWeight: FontWeight.w700, color: ink),
            ),
            Text(
              design.summary,
              textAlign: TextAlign.justify,
              style: AppType.bodySmall.copyWith(height: 1.65, color: ink),
            ),
            Text(
              lang == 'bn'
                  ? 'প্রয়োজন: ${design.needsArchive}'
                  : 'Needs: ${design.needsArchive}',
              style: AppType.caption.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// One story link: a divider row, never a button with a truncated
/// headline.
class _StoryLinkRow extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _StoryLinkRow({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
              child: Row(
                children: [
                  Icon(Icons.article_outlined,
                      size: AppIconSizes.control,
                      color: AppColors.accentFor(brightness)),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      label,
                      style: AppType.bodySmall.copyWith(
                        height: 1.65,
                        color: AppColors.inkFor(brightness),
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: AppColors.secondaryFor(brightness)),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: AppColors.hairlineFor(brightness),
            ),
          ],
        ),
      ),
    );
  }
}
