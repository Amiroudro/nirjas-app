/// MEMORY BRIDGE CARD (Rudro, 2026-11-27 01:30) — one quiet card
/// at the top of the story page (below the headline, above the
/// body), never a popup, never blocking.
///
/// The coordinator places it in story_detail_screen.dart with one
/// insertion —
///
/// ```dart
/// final bridge = findMemoryBridge(
///   index: _linkIndex,               // the story screen's LinkIndex
///   editions: _state.editions,       // every bundled edition
///   edition: edition,
///   story: story,
///   readStories: _state.readStories,
///   readDates: _state.readDates,
///   dismissedBridges: _state.dismissedBridges,
///   factLedger: _state.factLedger,  // Living Facts contradictions
/// );
/// if (bridge != null)
///   MemoryBridgeCard(
///     bridge: bridge,
///     state: _state,
///     // Optional: push the old story yourself (with the
///     // current-edition guard). When omitted, the card uses
///     // pushStoryOnce itself.
///     onOpenOld: () => pushStoryOnce(
///       context, _state, bridge.oldStory,
///       currentEdition: edition, currentStory: story),
///     // Optional: rebuild the story page after a dismiss.
///     onDismissed: () => setState(() {}),
///   ),
/// ```
///
/// When there is no previously-read related story, [findMemoryBridge]
/// returns null and the coordinator renders NOTHING — silence, not
/// an empty card. The card itself also renders nothing when its
/// story's bridge was dismissed.
///
/// Tapping the card opens the old story with a standard push, so
/// the system back button returns to the new story. Dismissing
/// (the ×) persists the dismissal in [AppState.dismissBridge];
/// reopening the story does not reshow the card.
///
/// Privacy, stated on the card: the bridge is computed on this
/// phone from local read history + the bundled link index. Reading
/// history never leaves the device, never goes to any server
/// (there is none), never appears in any shared board.
library;

import 'package:flutter/material.dart';

import '../data/memory_bridge.dart';
import '../state/app_state.dart';
import 'app_links.dart';
import 'app_theme.dart';

/// The quiet "you read this before" card.
///
/// [bridge] is the computed bridge (never null here — the caller
/// renders nothing when [findMemoryBridge] returns null).
/// [state] supplies the language, the read dates and the dismissal.
/// [onOpenOld] opens the old story; when null, [pushStoryOnce] is
/// used with the current story as the guard. [onDismissed] runs
/// after a dismiss so the parent can rebuild (the dismissal itself
/// is persisted by the card via [AppState.dismissBridge]).
class MemoryBridgeCard extends StatelessWidget {
  final MemoryBridge bridge;
  final AppState state;
  final VoidCallback? onOpenOld;
  final VoidCallback? onDismissed;

  const MemoryBridgeCard({
    super.key,
    required this.bridge,
    required this.state,
    this.onOpenOld,
    this.onDismissed,
  });

  String _t(String key) => state.t(key);

  String _reasonText() {
    return switch (bridge.reason) {
      MemoryBridgeReason.institution =>
        _t('mbSameInstitution').replaceAll('{value}', bridge.sharedValue),
      MemoryBridgeReason.country =>
        _t('mbSameCountry').replaceAll('{value}', bridge.sharedValue),
      MemoryBridgeReason.policy =>
        _t('mbSamePolicy').replaceAll('{value}', bridge.sharedValue),
      MemoryBridgeReason.continuation =>
        '${_t('mbContinuation')}: ${bridge.sharedValue}',
      MemoryBridgeReason.contradiction =>
        bridge.contradictionKind == ContradictionKind.dispute
            ? _t('mbDisputed')
            : _t('mbContradiction'),
      MemoryBridgeReason.consequence => _t('mbConsequence'),
    };
  }

  String _readWhenText() {
    final readDate = bridge.readDate;
    if (readDate == null) return _t('mbReadBefore');
    final bucket = relativeReadBucket(readDate, DateTime.now());
    var when = _t(bucket.key);
    if (bucket.count != null) {
      when = when.replaceAll('{n}', '${bucket.count}');
    }
    return _t('mbReadWhen').replaceAll('{when}', when);
  }

  void _openOld(BuildContext context) {
    if (onOpenOld != null) {
      onOpenOld!();
      return;
    }
    pushStoryOnce(
      context,
      state,
      bridge.oldStory,
      currentEdition: bridge.current.edition,
      currentStory: bridge.current.story,
    );
  }

  Future<void> _dismiss() async {
    await state.dismissBridge(
      bridge.current.edition.date,
      bridge.current.story.id,
    );
    onDismissed?.call();
  }

  @override
  Widget build(BuildContext context) {
    // Dismissed for this story: silence, not an empty card.
    if (state.isBridgeDismissed(
      bridge.current.edition.date,
      bridge.current.story.id,
    )) {
      return const SizedBox.shrink();
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    final faint = AppColors.faintFor(Theme.of(context).brightness);
    final lang = state.lang;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s16),
      decoration: BoxDecoration(
        color: dark
            ? AppColors.darkSurfaceSoft
            : AppColors.surfaceSoft,
        border: Border.all(
          color: dark ? AppColors.darkHairline : AppColors.hairline,
          width: AppShapes.hairlineWidth,
        ),
        borderRadius: BorderRadius.zero,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openOld(context),
          borderRadius: BorderRadius.zero,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history, size: 16, color: accent),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(
                        _t('mbTitle'),
                        style: AppType.chip.copyWith(fontWeight: FontWeight.w800, color: accent),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: _t('mbDismiss'),
                        icon: Icon(Icons.close, size: 18, color: faint),
                        onPressed: _dismiss,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  bridge.oldStory.story.headlineIn(lang),
                  style: AppType.title.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  _reasonText(),
                  style: AppType.chip.copyWith(height: 1.5, color: AppColors.storyTextAccentFor(
                        Theme.of(context).brightness)),
                ),
                const SizedBox(height: AppSpacing.s2),
                Text(
                  _readWhenText(),
                  style: AppType.meta.copyWith(height: 1.5, color: secondary),
                ),
                if (bridge.detail != null &&
                    bridge.detail!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    bridge.reason == MemoryBridgeReason.continuation
                        ? _t('mbWhatsNew')
                            .replaceAll('{value}', bridge.detail!)
                        : bridge.detail!,
                    style: AppType.caption.copyWith(height: 1.6),
                  ),
                ],
                if (bridge.evidence != null &&
                    bridge.evidence!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    _t('mbEvidence')
                        .replaceAll('{value}', bridge.evidence!),
                    style: AppType.meta.copyWith(height: 1.5, color: secondary),
                  ),
                ],
                const SizedBox(height: AppSpacing.s8),
                Text(
                  _t('mbPrivacy'),
                  style: AppType.label.copyWith(height: 1.5, color: faint),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
