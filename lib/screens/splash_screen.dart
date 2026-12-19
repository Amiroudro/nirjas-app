/// Splash (screen 1): the guide §9.1 typographic cover — the
/// wordmark নির্যাস as a black sticker on a sand block. No poster
/// art, no image, no gradient. Shown while editions load; the app
/// auto-advances when ready. The loading indicator and error state
/// sit below the cover in token colours, in both themes.
///
/// The cover is shared with Onboarding step 1
/// ([NirjasWordmarkCover]); the About-page brand artwork is a
/// different thing and is untouched (profile_screen.dart).
library;

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';

/// The §9.1 typographic cover: the wordmark as a black sticker on
/// a sand block. One hero block per screen (§4.3), so it takes the
/// large hard shadow.
class NirjasWordmarkCover extends StatelessWidget {
  const NirjasWordmarkCover({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final sand = AppColors.sandFor(brightness);
    return NirjasBlock(
      fill: NirjasFill.sand,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Black sticker, tilted -2 degrees (§7.4 allows -3 to 3).
          // Neobrutalist sticker: sharp corners, 2px border, the
          // hero-large 5×5 hard shadow via AppSurface.
          Transform.rotate(
            angle: -0.035,
            child: AppSurface(
              role: SurfaceRole.card,
              shadow: AppShadowSize.large,
              color: ink,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s20,
                vertical: AppSpacing.s12,
              ),
              child: Text(
                'নির্যাস',
                style: AppType.masthead.copyWith(color: sand),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'NIRJAS',
            style: AppType.label.copyWith(color: ink),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class SplashScreen extends StatelessWidget {
  final AppState state;
  final String? error;
  final VoidCallback? onRetry;

  const SplashScreen(
      {super.key, required this.state, this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Spacer(),
              const NirjasWordmarkCover(),
              const Spacer(),
              if (error != null) ...[
                Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: AppType.body.copyWith(color: ink),
                ),
                const SizedBox(height: AppSpacing.s12),
                SizedBox(
                  width: double.infinity,
                  child: NirjasButton(
                    label: state.t('retry'),
                    onPressed: onRetry,
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
              ] else ...[
                const SizedBox(
                  width: AppSpacing.s24,
                  height: AppSpacing.s24,
                  child: CircularProgressIndicator(),
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
              Text(
                state.t('loading'),
                style: AppType.caption.copyWith(color: muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
          ),
        ),
      ),
    );
  }
}
