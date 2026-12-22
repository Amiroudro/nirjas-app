/// Quiet in-app arrival notice for auto-sync (2026-12-21).
///
/// Shown in the shell when a genuinely new edition arrived while
/// the reader was browsing an older edition, was mid-story/quiz
/// (apply deferred), or was discovered notify-only under low-data.
/// It never navigates by itself and never covers the current
/// screen: [পড়ুন] is the reader's tap. Dismissing keeps the
/// edition in the list for whenever they want it.
library;

import 'package:flutter/material.dart';

import '../data/loader.dart';
import '../data/strings.dart';
import '../services/sync_coordinator.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

class NewEditionNotice extends StatelessWidget {
  final AppState state;

  /// Test/preview hook: replaces the real Read action.
  final VoidCallback? onReadOverride;

  const NewEditionNotice({super.key, required this.state, this.onReadOverride});

  Future<void> _read() async {
    if (onReadOverride != null) {
      onReadOverride!();
      return;
    }
    final date = state.newEditionNoticeDate;
    if (date == null) return;
    if (state.newEditionNoticeNeedsDownload) {
      // Low-data discovery: the tap is the download consent.
      await editionSyncCoordinator(state)
          .sync(reason: SyncReason.notificationTap);
    }
    await state.applyPendingEditionLoad(selectNewest: true);
    if (state.editions.any((e) => e.date == date)) {
      await state.selectEdition(date);
    }
    state.dismissNewEditionNotice();
  }

  @override
  Widget build(BuildContext context) {
    final date = state.newEditionNoticeDate;
    if (date == null) return const SizedBox.shrink();
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final needsDownload = state.newEditionNoticeNeedsDownload;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.s12,
        AppSpacing.screen,
        0,
      ),
      child: Semantics(
        liveRegion: true,
        label: 'আজকের সংবাদপত্র এসেছে',
        child: NirjasBlock(
          fill: NirjasFill.sage,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s12,
            AppSpacing.s8,
            AppSpacing.s8,
            AppSpacing.s8,
          ),
          child: Row(
            children: [
              Icon(Icons.newspaper_outlined,
                  size: AppIconSizes.standard, color: accent),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'আজকের সংবাদপত্র এসেছে',
                      style: AppType.bodyStrong.copyWith(
                          color: AppColors.inkFor(brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      storyDigits(
                        needsDownload
                            ? '${formatEditionDateLong(date, 'bn')} • '
                                'কম ডেটা মোড: ট্যাপ করলে ডাউনলোড হবে'
                            : formatEditionDateLong(date, 'bn'),
                        'bn',
                      ),
                      style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _read,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('পড়ুন'),
              ),
              IconButton(
                onPressed: state.dismissNewEditionNotice,
                icon: const Icon(Icons.close, size: AppIconSizes.control),
                tooltip: 'বন্ধ করুন',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
