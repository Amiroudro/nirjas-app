/// Nirjas — Flutter mobile app.
/// English by default (Rudro, 2026-11-26), Bengali toggle in Settings;
/// fully offline, free, no login, no ads, no tracking.
/// Data: bundled edition JSONs (assets/editions/). No network at runtime.
library;

import 'widgets/passport_stamp_book.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/loader.dart';
import 'screens/exam_desk_screen.dart';
import 'screens/home_screen.dart';
import 'screens/me_hub_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/practice_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/vocabulary_lab_screen.dart';
import 'services/app_update_service.dart';
import 'services/daily_notification_service.dart';
import 'services/design_profile_host.dart';
import 'services/low_data_service.dart';
import 'services/morning_check_service.dart';
import 'services/sync_coordinator.dart';
import 'ui_engine/ui_engine.dart';
import 'state/app_state.dart';
import 'widgets/app_theme.dart';
import 'widgets/new_edition_notice.dart';
import 'widgets/nirjas_components.dart';

void main() {
  // Status bar: transparent so the app draws edge to edge, with dark
  // icons on the light paper (light icons once dark mode is on — the
  // AnnotatedRegion below keeps it in sync with the theme).
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const NirjasApp());
}

/// Status-bar + navigation-bar style for the current theme. Light:
/// dark icons on the white paper. Dark: light icons on the dark paper.
SystemUiOverlayStyle _overlayStyleFor(bool dark) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor:
          dark ? AppColors.darkSurface : AppColors.surface,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
    );

/// Tracks pushed routes so auto-sync knows the reader is
/// mid-story/quiz and must defer applying a landed edition
/// (never yank). Returning to the shell applies the deferred
/// load, keeping their selected edition.
class SyncRouteObserver extends NavigatorObserver {
  SyncRouteObserver(this.state);
  final AppState state;
  int pushedDepth = 0;

  bool get readerBusy => pushedDepth > 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) pushedDepth++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (pushedDepth > 0) pushedDepth--;
    if (pushedDepth == 0) {
      // Back at the shell: safe to apply what auto-sync deferred.
      unawaited(state.applyPendingEditionLoad());
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null && pushedDepth > 0) pushedDepth--;
  }
}

class NirjasApp extends StatefulWidget {
  const NirjasApp({super.key});

  @override
  State<NirjasApp> createState() => _NirjasAppState();
}

class _NirjasAppState extends State<NirjasApp> with WidgetsBindingObserver {
  final AppState _state = AppState();
  bool _ready = false;
  String? _error;
  bool _showGoalPick = false;
  late final SyncRouteObserver _routeObserver = SyncRouteObserver(_state);
  Timer? _periodicSync;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    registerSyncBusyChecker(() => _routeObserver.readerBusy);
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _periodicSync?.cancel();
    super.dispose();
  }

  /// Stage 1 resume check: returning to the app syncs if the
  /// throttle allows (returning within 15 min costs no network;
  /// 5 min in the morning window). Also re-arms Stage 2.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _ready) {
      unawaited(
          editionSyncCoordinator(_state).sync(reason: SyncReason.resume));
      unawaited(MorningCheckService.instance.arm(
        newestHeldDate: _state.editions.isEmpty
            ? null
            : _state.editions
                .map((e) => e.date)
                .reduce((a, b) => a.compareTo(b) > 0 ? a : b),
      ));
    }
  }

  Future<void> _boot() async {
    try {
      // Daily edition notification (2026-12-10): initialise before
      // the first update check can fire, so a new edition downloaded
      // in this boot can notify. Never throws; a denied permission
      // just disables notifying. The permission prompt is one-time.
      await DailyNotificationService.instance.init();
      await LowDataService.instance.init();
      await _state.init();
      await restoreStampBook();
      // M3 design profiles: wire appearance ownership, then load
      // (migrating P0/P1 customization on first M3 launch). The
      // default profile renders until load completes; a saved
      // profile then applies live, without restart or flicker
      // beyond the one appearance change itself.
      wireDesignProfiles(_state, UiProfileController.shared);
      unawaited(UiProfileController.shared.ensureLoaded());
      final result = await loadEditions();
      await _state.setEditions(
        result.editions,
        result.correctConsecutive,
        result.correctRule,
        bundledDates: result.bundledDates,
      );
      setState(() => _ready = true);
      // Remote UI config (2026-11-26 §5): fetched AFTER editions
      // load (featured story/vocab can only resolve after editions),
      // in parallel with the edition refresh + update check. Never
      // blocks launch, never fails loudly.
      unawaited(_state.loadUiConfig());
      // Phase 5: check for new editions once at start, against the
      // default Pages URL (or a stored override). Any failure
      // leaves the bundled editions in place, silently.
      await editionSyncCoordinator(_state)
          .sync(reason: SyncReason.coldStart);
      // Stage 1 while-open check: ticks every 5 minutes; the
      // coordinator's throttle/backoff decides whether network
      // happens (15 min normally, 5 in the morning window). No
      // wake lock, no foreground service; suspended ticks while
      // backgrounded are covered by the resume check.
      _periodicSync?.cancel();
      _periodicSync = Timer.periodic(const Duration(minutes: 5), (_) {
        if (_ready) {
          unawaited(editionSyncCoordinator(_state)
              .sync(reason: SyncReason.periodic));
        }
      });
      // Stage 2: arm the native morning job with current truth.
      unawaited(MorningCheckService.instance.arm(
        newestHeldDate: _state.editions.isEmpty
            ? null
            : _state.editions
                .map((e) => e.date)
                .reduce((a, b) => a.compareTo(b) > 0 ? a : b),
      ));
      // Self-update (2013): check GitHub for a newer app version.
      // Never blocks launch and never fails loudly — no update, no
      // network, or a bad version file just means no banner.
      try {
        final update = await const AppUpdateService().checkForUpdate();
        if (update != null) _state.setAvailableUpdate(update);
      } catch (_) {
        // No banner. The app works exactly as before.
      }
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) {
        final strings = _state.strings;
        // Phase 3 (§10, §13.8): the effective dark flag follows the
        // theme mode — explicit dark, or system + a dark OS — and
        // is written back to state.darkMode so every existing
        // reader of it (Profile switch, status bar) stays correct.
        // No notify here: this assignment runs inside the build
        // that the theme change already triggered.
        final effectiveDark = _state.themeMode == ThemeMode.dark ||
            (_state.themeMode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        _state.darkMode = effectiveDark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: _overlayStyleFor(effectiveDark),
          child: MaterialApp(
            title: strings['appName'] ?? 'Nirjas',
            debugShowCheckedModeBanner: false,
            theme: buildLightTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: _state.themeMode,
            navigatorObservers: [_routeObserver],
            builder: (context, child) {
              final base = MediaQuery.textScalerOf(context);
              final factor =
                  (base.scale(1.0) * _state.fontScale).clamp(0.5, 3.0);
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(factor),
                ),
                // Phase 3 (§8.4): the Compact density setting reaches
                // every screen through this scope; components read it
                // via NirjasDensity.of.
                child: NirjasDensityScope(
                  compact: _state.compactDensity,
                  child: child!,
                ),
              );
            },
            home: _homeFor(),
          ),
        );
      },
    );
  }

  /// Splash while loading → Onboarding (once) → Goal Pick (once) →
  /// Home. The onboarding flag is stored in AppState, so a returning
  /// reader goes straight to the shell.
  Widget _homeFor() {
    if (!_ready) {
      return SplashScreen(
        state: _state,
        error: _error,
        onRetry: () {
          setState(() => _error = null);
          _boot();
        },
      );
    }
    if (!_state.onboardingDone) {
      if (_showGoalPick) {
        return GoalPickScreen(
          state: _state,
          onDone: () => setState(() => _showGoalPick = false),
        );
      }
      return OnboardingScreen(
        state: _state,
        onNext: () => setState(() => _showGoalPick = true),
      );
    }
    return AppShell(state: _state);
  }
}

/// The 5-tab shell (guide §6.1, Phase 3; Words added 2026-11-29,
/// Rudro): Read / Practice / Exam / Me / Words. Tab labels come
/// from the active UI language (§5) via the
/// [NirjasBottomNav.labels] parameter. IndexedStack keeps each tab's
/// scroll position.
///
/// Nav mapping (all 22 merged screens → new tab; nothing lost):
/// * Read → HomeScreen (Today: header, ticker, hero, mission,
///   story list). The old Learn tab's ExploreHubScreen stays
///   reachable from Today, one tap below the story list (§6.3).
/// * Practice → PracticeScreen: BCS & Bank Challenge, Case
///   Challenge, Context Recall, Quiz, Vocabulary Lab, Revision
///   Deck, Written Practice, Flashcards, English, Confusable
///   Pairs, Fake or Real, Hardest Week.
/// * Exam → ExamDeskScreen (Worker 5): BCS pathways, bank
///   profiles, official notices, past-paper bank.
/// * Me → _ProgressHub (§9.10): stats, Passport Stamp Book,
///   Hardest for you, Saved, Settings (Profile).
/// * Words → VocabularyLabScreen: Word of the day + today's words
///   first (the Lab opens on the latest edition), then flashcards,
///   drills, Word Garden. The Home word content stays as it is —
///   this is a new direct entry point, not a move.
/// * Detail / flow screens, reached from a tab, never tab roots:
///   Story Detail (layered reading + Exam Capsule), Summary Levels
///   (alias of story detail), Knowledge Map + Data & Stats +
///   Explanation (article detail), Word Detail, Onboarding/Splash.
/// * §7.7 hide rule: pushed full-screen Quiz / Flashcard routes
///   cover the shell (including this nav), so the nav is already
///   hidden during those sessions — no extra work needed.
class AppShell extends StatefulWidget {
  final AppState state;

  const AppShell({super.key, required this.state});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final pages = [
      HomeScreen(state: state),
      PracticeScreen(state: state),
      ExamDeskScreen(state: state),
      ProgressHub(state: state),
      VocabularyLabScreen(state: state),
    ];

    return Scaffold(
      // Top SafeArea ON: without it the masthead and every tab header
      // start at y=0 and slide under the status bar (time, battery,
      // icons). Bottom stays off — the bottom navigation bar sits
      // above the system bar on its own.
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            // Auto-sync arrival notice: quiet, dismissible, never
            // navigates by itself. Hidden behind pushed routes
            // (story/quiz cover the shell), so it waits for return.
            AnimatedBuilder(
              animation: state,
              builder: (context, _) => NewEditionNotice(state: state),
            ),
            Expanded(child: IndexedStack(index: _index, children: pages)),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.s8,
          ),
          // Phase 3 merge: the nav item Column is MainAxisSize.min
          // (nirjas_components.dart), so the nav measures at its
          // intrinsic height (~64 dp, growing at XL per Q2) and the
          // IntrinsicHeight workaround is gone.
          child: NirjasBottomNav(
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            labels: state.lang == 'en'
                ? const ['Read', 'Practice', 'Exam', 'Me', 'Words']
                : null,
          ),
        ),
      ),
    );
  }
}
