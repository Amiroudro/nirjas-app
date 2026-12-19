/// Visual Builder (P3 M3 interface, M4 integration): screen
/// selector, faithful preview, component browser, structure
/// editor and properties editor for Home/Practice/Exam (FULL)
/// and Vocabulary/English/Remember/Knowledge/Me (LIMITED),
/// through the M2 editing-session engine.
///
/// Design: editorial index grammar, same as the rest of Nirjas —
/// numbered contents rows, ink rules, flat blocks, tier stamps.
/// No card grid, no icon-per-label, no generic dashboard.
///
/// Honesty rules (M1 tiers): only implemented screens are
/// selectable; planned screens appear in the selector stamped
/// "coming later" with their tier and reason, never as
/// customizable. NONE screens are absent. The component browser
/// offers only `placeableIn` components for the chosen
/// destination. Preview renders the staged tree through the real
/// [UiRenderer] with real edition data (labelled sample only
/// where a section would be empty); preview actions are inert,
/// so learning data is never touched.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart' show storyDigits;
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/app_theme.dart';
import '../widgets/builder_preview.dart';
import 'exam_desk_screen.dart';
import 'practice_destinations.dart';
import 'practice_screen.dart' show PracticeAccordionScope;
import '../widgets/nirjas_header.dart';
import '../widgets/remember_mosaic.dart';
import '../widgets/ui_style_tokens.dart';

/// Human labels for Remember kinds (builder copy, BN first).
const Map<String, (String, String)> _rememberKindLabels = {
  'donutPercent': ('অংশের ডোনাট', 'Share donut'),
  'growthPercent': ('বৃদ্ধির হার', 'Growth rate'),
  'changePercent': ('পরিবর্তনের হার', 'Change rate'),
  'comparisonBars': ('তুলনার বার', 'Comparison bars'),
  'posterFigure': ('বড় সংখ্যা', 'Poster figure'),
  'peopleDots': ('মানুষের বিন্দু', 'People dots'),
  'dateBadge': ('তারিখের ব্যাজ', 'Date badge'),
  'statement': ('বিবৃতি', 'Statement'),
  'progressBar': ('অগ্রগতির বার', 'Progress bar'),
  'editorialQuote': ('সম্পাদকীয় উদ্ধৃতি', 'Editorial quote'),
};

const Map<UiComponentCategory, (String, String)> _categoryLabels = {
  UiComponentCategory.editorial: ('সম্পাদকীয়', 'Editorial'),
  UiComponentCategory.navigation: ('নেভিগেশন', 'Navigation'),
  UiComponentCategory.learning: ('শেখা', 'Learning'),
  UiComponentCategory.progress: ('অগ্রগতি', 'Progress'),
  UiComponentCategory.knowledge: ('জ্ঞান-চিত্র', 'Knowledge visualization'),
  UiComponentCategory.content: ('বিষয়বস্তু', 'Content presentation'),
  UiComponentCategory.utility: ('ছোট উপাদান', 'Utility'),
  UiComponentCategory.container: ('ধারক', 'Containers'),
};

class VisualBuilderScreen extends StatefulWidget {
  final AppState state;
  final UiProfileController? controller;

  /// Open straight into this screen's editor (deep-link from the
  /// Home layout row / Remember customize). Null = selector.
  final String? initialScreen;

  const VisualBuilderScreen({
    super.key,
    required this.state,
    this.controller,
    this.initialScreen,
  });

  @override
  State<VisualBuilderScreen> createState() => _VisualBuilderScreenState();
}

enum _BuilderTab { structure, add, kinds }

class _VisualBuilderScreenState extends State<VisualBuilderScreen> {
  UiEditingSession? _session;
  bool _closing = false;
  bool _showSelector = true;
  _BuilderTab _tab = _BuilderTab.structure;
  String? _selectedNodeId;
  String _selectedKind = rememberKindNames.first;
  Brightness? _previewBrightness; // null = follow app
  double _previewWidth = 360;
  String? _dragHoverId;
  bool _dragValid = true;
  String? _dragReason;

  UiProfileController get _controller =>
      widget.controller ?? UiProfileController.shared;
  bool get _bn => widget.state.lang == 'bn';
  String _t(String bn, String en) => _bn ? bn : en;

  @override
  void initState() {
    super.initState();
    _showSelector = widget.initialScreen == null;
    UiEditingSession.begin(
      _controller,
      initialScreen: widget.initialScreen ?? 'home',
    ).then((session) {
      if (!mounted || _closing) {
        session.cancel();
        session.dispose();
        return;
      }
      session.addListener(_onSession);
      setState(() => _session = session);
    });
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final session = _session;
    if (session != null) {
      session.removeListener(_onSession);
      if (!_closing) session.cancel();
      session.dispose();
    }
    super.dispose();
  }

  // --- session shell -------------------------------------------

  void _exit(bool applied) {
    _closing = true;
    Navigator.of(context).pop(applied);
  }

  Future<void> _handleBack() async {
    final session = _session;
    if (session == null || !session.isOpen) {
      _exit(false);
      return;
    }
    if (session.backDecision() == UiBackDecision.exit) {
      session.cancel();
      _exit(false);
      return;
    }
    final choice = await showDialog<UiBackChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_bn ? kUiBackConfirmBn : kUiBackConfirmEn),
        content: Text(_t(
          'পরিবর্তনগুলো এখনো প্রয়োগ হয়নি। প্রয়োগ করলে সক্রিয় ডিজাইন প্রোফাইলে সংরক্ষিত হবে।',
          'Your changes are not applied yet. Applying saves them into the active design profile.',
        )),
        actions: [
          TextButton(
            key: const ValueKey('builder-back-stay'),
            onPressed: () => Navigator.of(context).pop(UiBackChoice.stay),
            child: Text(_t('থাকুন', 'Stay')),
          ),
          TextButton(
            key: const ValueKey('builder-back-discard'),
            onPressed: () => Navigator.of(context).pop(UiBackChoice.discard),
            child: Text(_t('বাদ দিন', 'Discard')),
          ),
          FilledButton(
            key: const ValueKey('builder-back-apply'),
            onPressed: () => Navigator.of(context).pop(UiBackChoice.apply),
            child: Text(_t('প্রয়োগ করুন', 'Apply')),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    final outcome = session.resolveBack(choice);
    switch (outcome) {
      case UiBackOutcome.exited:
        _exit(choice == UiBackChoice.apply);
      case UiBackOutcome.stayed:
        break;
      case UiBackOutcome.applyRejected:
        _showApplyRejected();
    }
  }

  void _apply() {
    final session = _session;
    if (session == null) return;
    final result = session.apply();
    if (result.applied) {
      _exit(true);
    } else {
      _showApplyRejected(result.issues);
    }
  }

  void _showApplyRejected([List<UiTreeIssue> issues = const []]) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('প্রয়োগ করা যায়নি', 'Could not apply')),
        content: Text(
          issues.isEmpty
              ? _t('কাঠামোটি সঠিক নয়; আগের সাজানো অবস্থাই থাকবে।',
                  'The layout is not valid; the previous layout stays.')
              : issues.map((i) => _bn ? i.messageBn : i.messageEn).join('\n'),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_t('ঠিক আছে', 'OK')),
          ),
        ],
      ),
    );
  }

  Future<void> _cancel() async {
    final session = _session;
    if (session == null || !session.isDirty) {
      session?.cancel();
      _exit(false);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('পরিবর্তন বাদ দেবেন?', 'Discard changes?')),
        content: Text(_t(
          'প্রয়োগ না করা সব পরিবর্তন মুছে যাবে। আগের সাজানো অবস্থা ফিরে আসবে।',
          'All unapplied changes will be lost. The previous layout returns.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('থাকুন', 'Stay')),
          ),
          FilledButton(
            key: const ValueKey('builder-discard-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_t('বাদ দিন', 'Discard')),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      session.cancel();
      _exit(false);
    }
  }

  void _report(UiEditOutcome outcome) {
    if (outcome.ok) return;
    final rejection = outcome.rejection!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_bn ? rejection.messageBn : rejection.messageEn)),
    );
  }

  Future<bool> _confirm(String titleBn, String titleEn, String bodyBn,
      String bodyEn, String actionBn, String actionEn) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t(titleBn, titleEn)),
        content: Text(_t(bodyBn, bodyEn)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('বাতিল', 'Cancel')),
          ),
          FilledButton(
            key: const ValueKey('builder-confirm-action'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_t(actionBn, actionEn)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _resetScreen(String screenId) async {
    final session = _session;
    if (session == null) return;
    final ok = await _confirm(
      'স্ক্রিনটি আগের অবস্থায় ফেরাবেন?',
      'Reset this screen?',
      'এই স্ক্রিনের সাজানো অবস্থা আসল অবস্থায় ফিরে যাবে। প্রয়োগ না করা পর্যন্ত বাতিল করা যাবে।',
      'This screen returns to its original arrangement. You can still undo or cancel before applying.',
      'রিসেট',
      'Reset',
    );
    if (!ok || !mounted) return;
    final fallback = defaultUiProfile().screen(screenId);
    if (fallback == null) return;
    final profile = session.profile;
    _report(session.stageProfile(
      profile.copyWith(screens: {...profile.screens, screenId: fallback}),
      screenId: screenId,
    ));
    setState(() => _selectedNodeId = null);
  }

  Future<void> _resetProfile() async {
    final session = _session;
    if (session == null) return;
    final ok = await _confirm(
      'পুরো প্রোফাইল আগের অবস্থায় ফেরাবেন?',
      'Reset the whole profile?',
      'সব স্ক্রিন ও রূপ আসল অবস্থায় ফিরে যাবে। পড়ার অগ্রগতি কখনো বদলায় না। প্রয়োগ না করা পর্যন্ত বাতিল করা যাবে।',
      'Every screen and the appearance return to the original. Study progress never changes. You can still undo or cancel before applying.',
      'রিসেট',
      'Reset',
    );
    if (!ok || !mounted) return;
    final defaults = defaultUiProfile();
    _report(session.stageProfile(
      session.profile.copyWith(
        screens: defaults.screens,
        themeOverrides: const {},
      ),
      screenId: session.currentScreen,
    ));
    setState(() => _selectedNodeId = null);
  }

  // --- tree helpers --------------------------------------------

  UiNode? _rootOf(String screenId) => _session?.profile.screen(screenId)?.root;

  UiNode? _parentOf(UiNode root, String nodeId) {
    for (final n in root.walk) {
      for (final c in n.children) {
        if (c.id == nodeId) return n;
      }
    }
    return null;
  }

  String _labelFor(UiNode node) {
    final spec = uiSpecRegistry.specFor(node.type);
    if (spec == null) return node.type;
    final base = _bn ? spec.labelBn : spec.labelEn;
    final text = node.props['text'] ?? node.props['title'];
    if (text is String && text.trim().isNotEmpty) {
      final trimmed = text.trim();
      return '$base — ${trimmed.length > 28 ? '${trimmed.substring(0, 28)}…' : trimmed}';
    }
    return base;
  }

  /// Destination container for the component browser: the
  /// selected container, else the selected node's parent, else
  /// the screen root.
  UiNode _destination(UiNode root) {
    final selected =
        _selectedNodeId == null ? null : root.findById(_selectedNodeId!);
    if (selected == null) return root;
    final spec = uiSpecRegistry.specFor(selected.type);
    if (spec != null && spec.isContainer) return selected;
    return _parentOf(root, selected.id) ?? root;
  }

  void _openScreen(UiScreenSpec spec) {
    final session = _session;
    if (session == null || !spec.implemented) return;
    session.switchScreen(spec.id);
    setState(() {
      _showSelector = false;
      _selectedNodeId = null;
      _tab = spec.id == 'remember' ? _BuilderTab.kinds : _BuilderTab.structure;
    });
  }

  // --- build ----------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final session = _session;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.backgroundFor(brightness),
        appBar: NirjasAppBar(
          title: _t('ভিজ্যুয়াল বিল্ডার', 'Visual Builder'),
          kicker: _t('স্ক্রিন সাজান', 'Arrange your screens'),
          backTooltip: _t('ফিরুন', 'Back'),
          actions: [
            IconButton(
              key: const ValueKey('builder-undo'),
              icon: const Icon(Icons.undo),
              tooltip: _t('আগের অবস্থা', 'Undo'),
              onPressed: session != null && session.canUndo
                  ? () => session.undo()
                  : null,
            ),
            IconButton(
              key: const ValueKey('builder-redo'),
              icon: const Icon(Icons.redo),
              tooltip: _t('আবার করুন', 'Redo'),
              onPressed: session != null && session.canRedo
                  ? () => session.redo()
                  : null,
            ),
          ],
        ),
        body: session == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child:
                        _showSelector ? _selector(session) : _editor(session),
                  ),
                  _sessionBar(session),
                ],
              ),
      ),
    );
  }

  Widget _sessionBar(UiEditingSession session) {
    final brightness = Theme.of(context).brightness;
    final dirty = session.isDirty;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.hairlineFor(brightness), width: 2),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, AppSpacing.s8, AppSpacing.screen, AppSpacing.s8),
        // Wrap (P3 M5): at 2.0x text on a 320dp phone the
        // status line and both buttons cannot share one row.
        child: Wrap(
          alignment: WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s4,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                dirty
                    ? _t('পরিবর্তন প্রয়োগ হয়নি · ${session.profile.name}',
                        'Unsaved changes · ${session.profile.name}')
                    : _t('কোনো পরিবর্তন নেই · ${session.profile.name}',
                        'No changes · ${session.profile.name}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.caption
                    .copyWith(color: AppColors.secondaryFor(brightness)),
              ),
            ),
            TextButton(
              key: const ValueKey('builder-cancel'),
              onPressed: _cancel,
              child: Text(_t('বাতিল', 'Cancel')),
            ),
            FilledButton(
              key: const ValueKey('builder-apply'),
              onPressed: dirty ? _apply : null,
              child: Text(_t('প্রয়োগ করুন', 'Apply')),
            ),
          ],
        ),
      ),
    );
  }

  // --- screen selector (editorial index) ------------------------

  Widget _tierStamp(UiScreenSpec spec, {required bool dimmed}) {
    final brightness = Theme.of(context).brightness;
    final full = spec.tier == UiScreenTier.full;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: dimmed
            ? Colors.transparent
            : (full
                ? AppColors.inkFor(brightness)
                : AppColors.surfaceSoftFor(brightness)),
        border:
            Border.all(color: AppColors.hairlineFor(brightness), width: 1.5),
      ),
      child: Text(
        full ? _t('পুরোপুরি', 'FULL') : _t('সীমিত', 'LIMITED'),
        style: AppType.label.copyWith(
          color: dimmed
              ? AppColors.secondaryFor(brightness)
              : (full
                  ? AppColors.paperFor(brightness)
                  : AppColors.inkFor(brightness)),
        ),
      ),
    );
  }

  Widget _selector(UiEditingSession session) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final dirty = session.dirtyScreens;
    final full = [
      for (final s in nirjasScreenSpecs)
        if (s.tier == UiScreenTier.full) s,
    ];
    final limited = [
      for (final s in nirjasScreenSpecs)
        if (s.tier == UiScreenTier.limited) s,
    ];
    var number = 0;

    Widget row(UiScreenSpec spec) {
      number += 1;
      final n = number;
      final implemented = spec.implemented;
      return Semantics(
        button: implemented,
        enabled: implemented,
        label: '${_bn ? spec.labelBn : spec.labelEn}. '
            '${spec.tier == UiScreenTier.full ? _t('পুরোপুরি সাজানো যাবে', 'Fully customizable') : _t('সীমিত সাজানো যাবে', 'Limited customization')}. '
            '${implemented ? '' : _t('পরে আসবে।', 'Coming later.')}',
        child: InkWell(
          key: ValueKey('builder-screen-${spec.id}'),
          onTap: implemented ? () => _openScreen(spec) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 40,
                  child: Text(
                    storyDigits('$n'.padLeft(2, '0'), widget.state.lang),
                    style: AppType.label.copyWith(
                        color: implemented
                            ? AppColors.accentFor(brightness)
                            : secondary),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _bn ? spec.labelBn : spec.labelEn,
                              style: AppType.title.copyWith(
                                  color: implemented ? ink : secondary),
                            ),
                          ),
                          if (dirty.contains(spec.id)) ...[
                            const SizedBox(width: AppSpacing.s8),
                            Container(
                              key: ValueKey('builder-dirty-${spec.id}'),
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: AppColors.accentFor(brightness),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        _bn ? spec.reasonBn : spec.reasonEn,
                        style: AppType.bodySmall.copyWith(color: secondary),
                      ),
                      if (!implemented) ...[
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          _t('পরে আসবে — এখন সাজানো যাবে না।',
                              'Coming later — not customizable yet.'),
                          style: AppType.label.copyWith(color: secondary),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                _tierStamp(spec, dimmed: !implemented),
                if (implemented) ...[
                  const SizedBox(width: AppSpacing.s4),
                  Icon(Icons.chevron_right, color: ink),
                ],
              ],
            ),
          ),
        ),
      );
    }

    Widget groupHeader(String bn, String en) => Padding(
          padding:
              const EdgeInsets.only(top: AppSpacing.s24, bottom: AppSpacing.s4),
          child: Row(
            children: [
              Flexible(
                child:
                    Text(_t(bn, en), style: AppType.title.copyWith(color: ink)),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Container(
                    height: 2, color: AppColors.hairlineFor(brightness)),
              ),
            ],
          ),
        );

    return ListView(
      key: const ValueKey('builder-selector'),
      cacheExtent: 3000,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.s16, AppSpacing.screen, AppSpacing.s24),
      children: [
        Text(
          _t('কোন স্ক্রিন সাজাবেন?', 'Which screen will you arrange?'),
          style: AppType.display.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          _t(
            'পরিবর্তন সক্রিয় ডিজাইন প্রোফাইলে (${session.profile.name}) সংরক্ষিত হবে। পড়ার অগ্রগতি কখনো বদলায় না।',
            'Changes save into the active design profile (${session.profile.name}). Study progress never changes.',
          ),
          style: AppType.bodySmall.copyWith(color: secondary),
        ),
        groupHeader('পুরোপুরি সাজানো যাবে', 'Fully customizable'),
        for (final spec in full) ...[
          row(spec),
          Divider(height: 1, color: AppColors.hairlineFor(brightness)),
        ],
        groupHeader('সীমিত সাজানো যাবে', 'Limited customization'),
        for (final spec in limited) ...[
          row(spec),
          Divider(height: 1, color: AppColors.hairlineFor(brightness)),
        ],
        const SizedBox(height: AppSpacing.s24),
        Text(
          _t(
            'বাকি স্ক্রিন (খবর পড়া, কুইজ, ফ্ল্যাশকার্ড…) এখানে নেই — সেগুলো রঙ, ফন্ট ও থিম অনুযায়ী বদলায়, কাঠামো নয়।',
            'Other screens (reading, quiz, flashcards…) are not listed — they follow colour, font and theme, not structure.',
          ),
          style: AppType.caption.copyWith(color: secondary),
        ),
        const SizedBox(height: AppSpacing.s16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            key: const ValueKey('builder-reset-profile'),
            onPressed: _resetProfile,
            child: Text(_t('পুরো প্রোফাইল রিসেট', 'Reset whole profile')),
          ),
        ),
      ],
    );
  }

  // --- editor ---------------------------------------------------

  Widget _editor(UiEditingSession session) {
    final screenId = session.currentScreen;
    final spec = screenSpecFor(screenId);
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final isRemember = screenId == 'remember';
    return LayoutBuilder(builder: (context, constraints) {
      // Preview shrinks on short/large-text geometries so the
      // header, tabs and structure list always fit (P3 M5:
      // fixed 300dp overflowed the column at 2.0x text).
      final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final previewHeight = (constraints.maxHeight * 0.30)
          .clamp(110.0, largeText ? 135.0 : 300.0);
      return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
          // Wrap (P3 M5): at large text the tier stamp + Screens
          // button squeezed the reason into a truncated sliver;
          // they now wrap under the title instead.
          child: Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: (MediaQuery.sizeOf(context).width -
                            AppSpacing.screen * 2) *
                        (MediaQuery.textScalerOf(context).scale(1) > 1.3
                            ? 1.0
                            : 0.52)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      spec == null
                          ? screenId
                          : (_bn ? spec.labelBn : spec.labelEn),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.headline.copyWith(color: ink),
                    ),
                    if (spec != null)
                      Text(
                        _bn ? spec.reasonBn : spec.reasonEn,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(brightness)),
                      ),
                  ],
                ),
              ),
              if (spec != null) _tierStamp(spec, dimmed: false),
              OutlinedButton(
                key: const ValueKey('builder-screens'),
                onPressed: () => setState(() => _showSelector = true),
                child: Text(_t('স্ক্রিন', 'Screens')),
              ),
            ],
          ),
        ),
        _previewPane(session, screenId, height: previewHeight),
        _tabBar(isRemember: isRemember),
        Expanded(
          child: isRemember
              ? _rememberPanel(session)
              : switch (_tab) {
                  _BuilderTab.structure => _structurePanel(session, screenId),
                  _BuilderTab.add => _browserPanel(session, screenId),
                  _BuilderTab.kinds => _structurePanel(session, screenId),
                },
        ),
      ],
      );
    });
  }

  Widget _tabBar({required bool isRemember}) {
    final brightness = Theme.of(context).brightness;
    // Short visible labels at large text so the tab row does not
    // clip mid-word against the pinned Reset button (M6 QA);
    // semantics below still carry the full label.
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.15;
    final tabs = isRemember
        ? [(_BuilderTab.kinds, 'ধরন ও রূপ', 'Kinds & style')]
        : [
            (_BuilderTab.structure, 'কাঠামো', 'Structure'),
            (
              _BuilderTab.add,
              largeText ? 'যোগ' : 'উপাদান যোগ',
              largeText ? 'Add' : 'Add component'
            ),
          ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
      // Single scrollable row (P3 M5): wrapping tabs ate the
      // editor height at large text / narrow widths.
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
          for (var i = 0; i < tabs.length; i++) ...[
            Semantics(
              button: true,
              selected: _tab == tabs[i].$1,
              label: tabs[i].$1 == _BuilderTab.add
                      ? _t('উপাদান যোগ', 'Add component')
                      : _t(tabs[i].$2, tabs[i].$3),
              child: InkWell(
              key: ValueKey('builder-tab-${tabs[i].$1.name}'),
              onTap: () => setState(() => _tab = tabs[i].$1),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${storyDigits('${i + 1}', widget.state.lang)}. ${_t(tabs[i].$2, tabs[i].$3)}',
                      style: AppType.bodyStrong.copyWith(
                        color: _tab == tabs[i].$1
                            ? AppColors.inkFor(brightness)
                            : AppColors.secondaryFor(brightness),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: 3,
                      width: 44,
                      color: _tab == tabs[i].$1
                          ? AppColors.accentFor(brightness)
                          : Colors.transparent,
                    ),
                  ],
                ),
              ),
              ),
            ),
            const SizedBox(width: AppSpacing.s16),
          ],
                ],
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('builder-reset-screen'),
            onPressed: () => _resetScreen(_session!.currentScreen),
            child: Text(
                MediaQuery.textScalerOf(context).scale(1) >= 1.15
                    ? _t('রিসেট', 'Reset')
                    : _t('স্ক্রিন রিসেট', 'Reset screen')),
          ),
        ],
      ),
    );
  }

  // --- preview --------------------------------------------------

  Widget _previewPane(UiEditingSession session, String screenId,
      {double height = 300}) {
    final brightness = Theme.of(context).brightness;
    final previewBrightness = _previewBrightness ?? brightness;
    final data = BuilderPreviewData.of(widget.state);
    final root = _rootOf(screenId);
    final remember = screenId == 'remember' ? data.rememberTiles() : null;
    final usesSample = remember?.sample ?? data.usesSample;

    Widget previewBody;
    if (screenId == 'remember') {
      previewBody = Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
        child: RememberSection(
          tiles: remember!.tiles,
          lang: widget.state.lang,
          showChrome: false,
          initiallyRevealed: true,
          uiController: _controller,
        ),
      );
    } else if (root == null) {
      previewBody = Text(_t(
          'এই স্ক্রিন প্রোফাইলে নেই।', 'This screen is not in the profile.'));
    } else if (screenId == 'home') {
      final renderer = UiRenderer(builderRegistriesFor(screenId, data));
      final spacing =
          (root.props['spacing'] as num?)?.toDouble().clamp(0.0, 96.0) ?? 0.0;
      previewBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < root.children.length; i++) ...[
            if (i > 0 && spacing > 0) SizedBox(height: spacing),
            _previewChild(renderer, root.children[i], previewBrightness),
          ],
          const SizedBox(height: AppSpacing.s24),
        ],
      );
    } else {
      // Whole-tree preview through the screen's own builders
      // (Exam through the real ExamDeskSections widget). Hidden
      // top-level sections show as ghost strips above the tree;
      // tapping the preview selects the root, structure list
      // selects individual components.
      final hiddenChildren = root.children.where((c) => !c.visible).toList();
      final Widget tree = screenId == 'exam'
          ? ExamDeskSections(
              state: widget.state,
              rootOverride: root,
              inert: true,
              embedded: true,
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
              child: Builder(
                builder: (context) =>
                    UiRenderer(builderRegistriesFor(screenId, data))
                        .render(context, root),
              ),
            );
      previewBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in hiddenChildren)
            _previewChild(UiRenderer(builderRegistriesFor(screenId, data)),
                child, previewBrightness),
          GestureDetector(
            key: ValueKey('builder-preview-tree-$screenId'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _selectedNodeId = root.id),
            child: AbsorbPointer(
              child: screenId == 'practice'
                  ? PracticeAccordionScope(
                      groupIds: [
                        for (final n in root.walk)
                          if (n.type == 'practice.group' && n.visible) n.id,
                      ],
                      initiallyOpenIds: {
                        for (final n in root.walk)
                          if (n.type == 'practice.group' &&
                              n.props['initiallyOpen'] == true)
                            n.id,
                      },
                      child: tree,
                    )
                  : tree,
            ),
          ),
          if (screenId == 'exam')
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
              child: Text(
                _t('নম্বরবণ্টন ও ব্যাংক প্রোফাইল ট্র্যাক অনুযায়ী বদলায় — ব্যাংক ট্র্যাকে নম্বরবণ্টন ফাঁকা থাকে।',
                    'Weights and bank profiles depend on the track — weights stay empty on the bank track.'),
                style: AppType.caption
                    .copyWith(color: AppColors.secondaryFor(previewBrightness)),
              ),
            ),
          if (screenId == 'knowledge')
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
              child: Text(
                _t('শুধু উপস্থাপনা: প্রথম রূপ ও ঘনত্ব। মানচিত্রের তথ্য বদলায় না।',
                    'Presentation only: first view and density. Map data never changes.'),
                style: AppType.caption
                    .copyWith(color: AppColors.secondaryFor(previewBrightness)),
              ),
            ),
          const SizedBox(height: AppSpacing.s24),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(_t('প্রিভিউ', 'Preview'),
                  style: AppType.label
                      .copyWith(color: AppColors.inkFor(brightness))),
              if (usesSample)
                Container(
                  key: const ValueKey('builder-sample-marker'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: AppColors.hairlineFor(brightness), width: 1.5),
                  ),
                  child: Text(_t('নমুনা তথ্য', 'SAMPLE DATA'),
                      style: AppType.label
                          .copyWith(color: AppColors.inkFor(brightness))),
                ),
              const SizedBox(width: AppSpacing.s8),
              _previewToggle(
                key: const ValueKey('builder-preview-light'),
                label: _t('হালকা', 'Light'),
                selected: previewBrightness == Brightness.light,
                onTap: () =>
                    setState(() => _previewBrightness = Brightness.light),
              ),
              const SizedBox(width: AppSpacing.s8),
              _previewToggle(
                key: const ValueKey('builder-preview-dark'),
                label: _t('গাঢ়', 'Dark'),
                selected: previewBrightness == Brightness.dark,
                onTap: () =>
                    setState(() => _previewBrightness = Brightness.dark),
              ),
              const SizedBox(width: AppSpacing.s8),
              _previewToggle(
                key: const ValueKey('builder-preview-360'),
                label: storyDigits('360', widget.state.lang),
                selected: _previewWidth == 360,
                onTap: () => setState(() => _previewWidth = 360),
              ),
              const SizedBox(width: AppSpacing.s8),
              _previewToggle(
                key: const ValueKey('builder-preview-412'),
                label: storyDigits('412', widget.state.lang),
                selected: _previewWidth == 412,
                onTap: () => setState(() => _previewWidth = 412),
              ),
            ],
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Container(
            key: const ValueKey('builder-preview'),
            height: height,
            decoration: BoxDecoration(
              color: AppColors.paperFor(previewBrightness),
              border: Border.all(
                  color: AppColors.hairlineFor(brightness), width: 2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.hairlineFor(brightness),
                  offset: const Offset(5, 5),
                ),
              ],
            ),
            child: Theme(
              data: previewBrightness == Brightness.dark
                  ? buildDarkTheme(palette: AppColors.currentPalette)
                  : buildLightTheme(palette: AppColors.currentPalette),
              child: UiStyleScope(
                colorResolver: nirjasColorToken,
                // Render at the chosen phone width, scaled to fit
                // the frame — layout is the real 360/412 layout,
                // never clipped by a narrower phone.
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scale =
                        (constraints.maxWidth / _previewWidth).clamp(0.5, 1.0);
                    return ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: 0,
                        maxHeight: height / scale,
                        child: Transform.scale(
                          scale: scale,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: _previewWidth,
                            height: height / scale,
                            child: SingleChildScrollView(
                              child: previewBody,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewToggle({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final brightness = Theme.of(context).brightness;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.inkFor(brightness) : Colors.transparent,
          border:
              Border.all(color: AppColors.hairlineFor(brightness), width: 1.5),
        ),
        child: Text(
          label,
          style: AppType.label.copyWith(
            color: selected
                ? AppColors.paperFor(brightness)
                : AppColors.inkFor(brightness),
          ),
        ),
      ),
      ),
    );
  }

  /// One top-level preview block. Tapping selects the component;
  /// the component's own actions stay inert in preview.
  Widget _previewChild(
      UiRenderer renderer, UiNode child, Brightness previewBrightness) {
    final selected = _selectedNodeId == child.id;
    if (!child.visible) {
      return Semantics(
        button: true,
        selected: selected,
        label: '${_labelFor(child)} — '
            '${_t('লুকানো। বেছে নিতে ছুঁয়ে দিন।', 'hidden. Tap to select.')}',
        child: InkWell(
        key: ValueKey('builder-preview-node-${child.id}'),
        onTap: () => setState(() => _selectedNodeId = child.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          margin: const EdgeInsets.fromLTRB(
              AppSpacing.screen, AppSpacing.s8, AppSpacing.screen, 0),
          padding: const EdgeInsets.all(AppSpacing.s8),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected
                  ? AppColors.accentFor(previewBrightness)
                  : AppColors.secondaryFor(previewBrightness),
              width: selected ? 2.5 : 1.5,
            ),
          ),
          child: Text(
            '${_labelFor(child)} — ${_t('লুকানো (অ্যাপে দেখা যাবে না)', 'hidden (not shown in the app)')}',
            style: AppType.caption
                .copyWith(color: AppColors.secondaryFor(previewBrightness)),
          ),
        ),
        ),
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: '${_labelFor(child)}. '
          '${_t('বেছে নিতে ছুঁয়ে দিন।', 'Tap to select.')}',
      child: GestureDetector(
      key: ValueKey('builder-preview-node-${child.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedNodeId = child.id),
      child: AbsorbPointer(
        child: Container(
          decoration: selected
              ? BoxDecoration(
                  border: Border.all(
                    color: AppColors.accentFor(previewBrightness),
                    width: 2.5,
                  ),
                )
              : null,
          child: Builder(
            builder: (context) => renderer.render(context, child),
          ),
        ),
      ),
      ),
    );
  }

  // --- structure editor -----------------------------------------

  List<({UiNode node, int depth, UiNode? parent, int index})> _flatten(
      UiNode root) {
    final rows = <({UiNode node, int depth, UiNode? parent, int index})>[];
    void walk(UiNode node, int depth, UiNode? parent, int index) {
      rows.add((node: node, depth: depth, parent: parent, index: index));
      for (var i = 0; i < node.children.length; i++) {
        walk(node.children[i], depth + 1, node, i);
      }
    }

    walk(root, 0, null, 0);
    return rows;
  }

  bool _dropValid(String screenId, UiNode root, String draggedId,
      ({UiNode node, int depth, UiNode? parent, int index}) target) {
    if (draggedId == target.node.id) return false;
    final dragged = root.findById(draggedId);
    if (dragged == null || target.parent == null) return false;
    if (dragged.findById(target.node.id) != null) return false;
    final spec = uiSpecRegistry.specFor(dragged.type);
    if (spec == null || spec.locked) return false;
    return uiSpecRegistry.canNest(screenId, target.parent!.type, dragged.type);
  }

  String _dropReason(String screenId, UiNode root, String draggedId,
      ({UiNode node, int depth, UiNode? parent, int index}) target) {
    final dragged = root.findById(draggedId);
    if (dragged != null && dragged.findById(target.node.id) != null) {
      return _t('উপাদান নিজের ভিতরে যাবে না।',
          'A component cannot go inside itself.');
    }
    final spec = dragged == null ? null : uiSpecRegistry.specFor(dragged.type);
    if (spec != null && spec.locked) {
      return _t('এটি থাকতেই হবে — সরানো যাবে না।',
          'This must stay — it cannot be moved.');
    }
    return _t('এই উপাদান ওই জায়গায় বসানো যাবে না।',
        'This component cannot go there.');
  }

  void _onDrop(UiEditingSession session, String screenId, String draggedId,
      ({UiNode node, int depth, UiNode? parent, int index}) target) {
    final root = _rootOf(screenId)!;
    if (!_dropValid(screenId, root, draggedId, target)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_dropReason(screenId, root, draggedId, target))));
      return;
    }
    final draggedParent = _parentOf(root, draggedId)!;
    if (draggedParent.id == target.parent!.id) {
      final oldIndex =
          draggedParent.children.indexWhere((c) => c.id == draggedId);
      _report(session.reorderNode(screenId,
          parentId: draggedParent.id,
          oldIndex: oldIndex,
          newIndex: target.index));
    } else {
      _report(session.moveNode(screenId,
          nodeId: draggedId,
          newParentId: target.parent!.id,
          index: target.index));
    }
    setState(() => _selectedNodeId = draggedId);
  }

  Widget _structurePanel(UiEditingSession session, String screenId) {
    final root = _rootOf(screenId);
    final brightness = Theme.of(context).brightness;
    if (root == null) {
      return Center(
          child: Text(_t('এই স্ক্রিন প্রোফাইলে নেই।',
              'This screen is not in the profile.')));
    }
    final rows = _flatten(root);
    return ListView(
      key: const ValueKey('builder-structure'),
      cacheExtent: 3000,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.s8, AppSpacing.screen, AppSpacing.s24),
      children: [
        Text(
          _t('চেপে ধরে টানুন, অথবা উপাদান বেছে তীর চিহ্ন ব্যবহার করুন।',
              'Long-press to drag, or select a component and use the arrows.'),
          style: AppType.caption
              .copyWith(color: AppColors.secondaryFor(brightness)),
        ),
        const SizedBox(height: AppSpacing.s8),
        for (final row in rows) _structureRow(session, screenId, root, row),
      ],
    );
  }

  Widget _structureRow(
    UiEditingSession session,
    String screenId,
    UiNode root,
    ({UiNode node, int depth, UiNode? parent, int index}) row,
  ) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final node = row.node;
    final spec = uiSpecRegistry.specFor(node.type);
    final selected = _selectedNodeId == node.id;
    final isRoot = row.parent == null;
    final hovered = _dragHoverId == node.id;

    final content = Container(
      decoration: BoxDecoration(
        color: selected ? AppColors.surfaceSoftFor(brightness) : null,
        border: Border(
          top: BorderSide(
            color: hovered
                ? (_dragValid
                    ? AppColors.accentFor(brightness)
                    : Theme.of(context).colorScheme.error)
                : Colors.transparent,
            width: hovered ? 3 : 0,
          ),
          left: BorderSide(
            color:
                selected ? AppColors.accentFor(brightness) : Colors.transparent,
            width: 4,
          ),
          bottom:
              BorderSide(color: AppColors.hairlineFor(brightness), width: 0.75),
        ),
      ),
      padding: EdgeInsets.fromLTRB(AppSpacing.s8 + row.depth * 20,
          AppSpacing.s8, AppSpacing.s8, AppSpacing.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!isRoot)
                Icon(Icons.drag_handle,
                    size: 20, color: AppColors.secondaryFor(brightness)),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRoot
                          ? _t('স্ক্রিনের মূল ধারক', 'Screen root')
                          : _labelFor(node),
                      style: AppType.bodyStrong.copyWith(
                        color: node.visible
                            ? ink
                            : AppColors.secondaryFor(brightness),
                      ),
                    ),
                    Text(
                      [
                        node.type,
                        if (spec?.locked ?? false) _t('বন্ধ', 'locked'),
                        if (!node.visible) _t('লুকানো', 'hidden'),
                        if (spec?.singleton ?? false) _t('একটিই', 'only one'),
                      ].join(' · '),
                      style: AppType.caption
                          .copyWith(color: AppColors.secondaryFor(brightness)),
                    ),
                  ],
                ),
              ),
              if (spec?.locked ?? false)
                Icon(Icons.lock_outline, size: 18, color: ink),
            ],
          ),
          if (hovered && !_dragValid && _dragReason != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: Text(
                _dragReason!,
                key: const ValueKey('builder-drop-reason'),
                style: AppType.caption
                    .copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (selected && !isRoot) _nodeActions(session, screenId, root, row),
          if (selected && isRoot)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s8),
              child: Text(
                _t('মূল ধারক সরানো বা লুকানো যাবে না। ভিতরের উপাদান সাজান।',
                    'The root cannot be moved or hidden. Arrange what is inside it.'),
                style: AppType.caption
                    .copyWith(color: AppColors.secondaryFor(brightness)),
              ),
            ),
        ],
      ),
    );

    final tappable = Semantics(
      button: true,
      selected: selected,
      label: [
        isRoot ? _t('স্ক্রিনের মূল ধারক', 'Screen root') : _labelFor(node),
        if (spec?.locked ?? false) _t('বন্ধ — থাকতেই হবে', 'locked, must stay'),
        if (!node.visible) _t('লুকানো', 'hidden'),
        if (spec?.singleton ?? false) _t('একটিই', 'only one'),
      ].join('. '),
      child: InkWell(
        key: ValueKey('builder-node-${node.id}'),
        onTap: () => setState(() => _selectedNodeId = node.id),
        child: content,
      ),
    );

    if (isRoot) return tappable;
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) {
        final valid = _dropValid(screenId, root, details.data, row);
        setState(() {
          _dragHoverId = node.id;
          _dragValid = valid;
          _dragReason =
              valid ? null : _dropReason(screenId, root, details.data, row);
        });
        return true; // accept so the reason can be shown on drop
      },
      onLeave: (_) => setState(() {
        _dragHoverId = null;
        _dragReason = null;
      }),
      onAcceptWithDetails: (details) {
        setState(() {
          _dragHoverId = null;
          _dragReason = null;
        });
        _onDrop(session, screenId, details.data, row);
      },
      builder: (context, candidate, rejected) => LongPressDraggable<String>(
        data: node.id,
        feedback: Material(
          color: AppColors.inkFor(brightness),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(_labelFor(node),
                style: AppType.label
                    .copyWith(color: AppColors.paperFor(brightness))),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: tappable),
        child: tappable,
      ),
    );
  }

  Widget _nodeActions(
    UiEditingSession session,
    String screenId,
    UiNode root,
    ({UiNode node, int depth, UiNode? parent, int index}) row,
  ) {
    final node = row.node;
    final spec = uiSpecRegistry.specFor(node.type);
    final parent = row.parent!;
    final siblings = parent.children.length;
    Widget action(String key, String bn, String en, VoidCallback? onTap) =>
        OutlinedButton(
          key: ValueKey(key),
          onPressed: onTap,
          child: Text(_t(bn, en)),
        );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          action(
              'builder-move-up',
              'উপরে',
              'Up',
              row.index > 0
                  ? () => _report(session.reorderNode(screenId,
                      parentId: parent.id,
                      oldIndex: row.index,
                      newIndex: row.index - 1))
                  : null),
          action(
              'builder-move-down',
              'নিচে',
              'Down',
              row.index < siblings - 1
                  ? () => _report(session.reorderNode(screenId,
                      parentId: parent.id,
                      oldIndex: row.index,
                      newIndex: row.index + 2))
                  : null),
          action('builder-move-to', 'অন্য ধারকে', 'Move to…',
              () => _moveToSheet(session, screenId, root, node)),
          if (spec != null && spec.hideable && !spec.locked)
            action(
              'builder-toggle-visible',
              node.visible ? 'লুকান' : 'দেখান',
              node.visible ? 'Hide' : 'Show',
              () => _report(
                  session.setNodeVisible(screenId, node.id, !node.visible)),
            ),
          if (spec != null && spec.duplicable && !spec.singleton)
            action('builder-duplicate', 'অনুলিপি', 'Duplicate', () {
              final outcome = session.duplicateNode(screenId, node.id);
              _report(outcome);
              if (outcome.ok) {
                setState(() => _selectedNodeId = outcome.nodeId);
              }
            }),
          action('builder-properties', 'বৈশিষ্ট্য ও রূপ', 'Properties & style',
              () => _propertiesSheet(session, screenId, node.id)),
          if (spec != null && spec.removable && !spec.locked)
            action('builder-remove', 'সরান', 'Remove', () async {
              final ok = await _confirm(
                'উপাদানটি সরাবেন?',
                'Remove this component?',
                'প্রয়োগের আগে বাতিল বা আগের অবস্থায় ফেরা যাবে।',
                'You can undo or cancel before applying.',
                'সরান',
                'Remove',
              );
              if (!ok || !mounted) return;
              _report(session.removeNode(screenId, node.id));
              setState(() => _selectedNodeId = null);
            }),
        ],
      ),
    );
  }

  Future<void> _moveToSheet(UiEditingSession session, String screenId,
      UiNode root, UiNode node) async {
    final spec = uiSpecRegistry.specFor(node.type);
    final containers = [
      for (final n in root.walk)
        if (uiSpecRegistry.specFor(n.type)?.isContainer ?? false) n,
    ];
    final currentParent = _parentOf(root, node.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paperFor(Theme.of(context).brightness),
      builder: (sheetContext) {
        final brightness = Theme.of(sheetContext).brightness;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              Text(_t('কোথায় সরাবেন?', 'Move to where?'),
                  style: AppType.headline
                      .copyWith(color: AppColors.inkFor(brightness))),
              const SizedBox(height: AppSpacing.s8),
              for (final container in containers)
                Builder(builder: (context) {
                  final insideSelf = node.findById(container.id) != null;
                  final alreadyThere = currentParent?.id == container.id;
                  final nestingOk = spec != null &&
                      uiSpecRegistry.canNest(
                          screenId, container.type, node.type);
                  final valid = !insideSelf && !alreadyThere && nestingOk;
                  final reason = insideSelf
                      ? _t('উপাদান নিজের ভিতরে যাবে না।',
                          'A component cannot go inside itself.')
                      : alreadyThere
                          ? _t('এখন এখানেই আছে।', 'Already here.')
                          : !nestingOk
                              ? _t('এই উপাদান ওই ধারকে বসানো যাবে না।',
                                  'This component cannot go in that container.')
                              : null;
                  return Semantics(
                    button: true,
                    enabled: valid,
                    label: container.id == root.id
                        ? _t('স্ক্রিনের মূল ধারক', 'Screen root')
                        : _labelFor(container),
                    child: InkWell(
                    key: ValueKey('builder-move-target-${container.id}'),
                    onTap: valid
                        ? () {
                            Navigator.of(sheetContext).pop();
                            _report(session.moveNode(screenId,
                                nodeId: node.id, newParentId: container.id));
                          }
                        : null,
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.s12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            container.id == root.id
                                ? _t('স্ক্রিনের মূল ধারক', 'Screen root')
                                : _labelFor(container),
                            style: AppType.bodyStrong.copyWith(
                              color: valid
                                  ? AppColors.inkFor(brightness)
                                  : AppColors.secondaryFor(brightness),
                            ),
                          ),
                          Text(
                            reason ?? container.type,
                            style: AppType.bodySmall.copyWith(
                              color: valid
                                  ? AppColors.secondaryFor(brightness)
                                  : Theme.of(sheetContext).colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  // --- component browser ----------------------------------------

  Widget _browserPanel(UiEditingSession session, String screenId) {
    final root = _rootOf(screenId);
    final brightness = Theme.of(context).brightness;
    if (root == null) {
      return Center(
          child: Text(_t('এই স্ক্রিন প্রোফাইলে নেই।',
              'This screen is not in the profile.')));
    }
    final destination = _destination(root);
    final presentTypes = {for (final n in root.walk) n.type};
    final placeable = [
      for (final spec in uiSpecRegistry.placeableIn(screenId, destination.type))
        if (!(spec.singleton && presentTypes.contains(spec.type))) spec,
    ];
    final data = BuilderPreviewData.of(widget.state);
    final byCategory = <UiComponentCategory, List<UiComponentSpec>>{};
    for (final spec in placeable) {
      byCategory.putIfAbsent(spec.category, () => []).add(spec);
    }
    return ListView(
      key: const ValueKey('builder-browser'),
      cacheExtent: 3000,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.s8, AppSpacing.screen, AppSpacing.s24),
      children: [
        Text(
          _t(
            'যোগ হবে: ${destination.id == root.id ? 'স্ক্রিনের মূল ধারকে' : _labelFor(destination)}। অন্য ধারক বাছতে কাঠামো থেকে সেটি বেছে নিন।',
            'Adding into: ${destination.id == root.id ? 'the screen root' : _labelFor(destination)}. Select another container in Structure to change the destination.',
          ),
          style: AppType.bodySmall
              .copyWith(color: AppColors.secondaryFor(brightness)),
        ),
        if (placeable.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s24),
            child: Text(
              _t('এই ধারকে যোগ করার মতো উপাদান নেই।',
                  'Nothing can be added inside this container.'),
              style: AppType.bodyStrong
                  .copyWith(color: AppColors.inkFor(brightness)),
            ),
          ),
        for (final category in UiComponentCategory.values)
          if (byCategory[category] != null) ...[
            Padding(
              padding: const EdgeInsets.only(
                  top: AppSpacing.s24, bottom: AppSpacing.s8),
              child: Row(
                children: [
                  Text(
                    _t(_categoryLabels[category]!.$1,
                        _categoryLabels[category]!.$2),
                    style: AppType.title
                        .copyWith(color: AppColors.inkFor(brightness)),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Container(
                        height: 2, color: AppColors.hairlineFor(brightness)),
                  ),
                ],
              ),
            ),
            for (final spec in byCategory[category]!)
              Container(
                key: ValueKey('builder-component-${spec.type}'),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                        color: AppColors.hairlineFor(brightness), width: 0.75),
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: AppColors.hairlineFor(brightness),
                            width: 1.5),
                      ),
                      child: builderComponentPreview(context,
                          spec: spec, data: data, bn: _bn, screenId: screenId),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_bn ? spec.labelBn : spec.labelEn,
                                  style: AppType.bodyStrong.copyWith(
                                      color: AppColors.inkFor(brightness))),
                              Text(
                                _bn ? spec.descriptionBn : spec.descriptionEn,
                                style: AppType.bodySmall.copyWith(
                                    color: AppColors.secondaryFor(brightness)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        FilledButton(
                          key: ValueKey('builder-add-${spec.type}'),
                          onPressed: () {
                            final outcome = session.addNode(screenId,
                                parentId: destination.id, type: spec.type);
                            _report(outcome);
                            if (outcome.ok) {
                              setState(() {
                                _selectedNodeId = outcome.nodeId;
                                _tab = _BuilderTab.structure;
                              });
                            }
                          },
                          child: Text(_t('যোগ করুন', 'Add')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
      ],
    );
  }

  // --- properties editor (bottom sheet) -------------------------

  Future<void> _propertiesSheet(
      UiEditingSession session, String screenId, String nodeId) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.paperFor(Theme.of(context).brightness),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return AnimatedBuilder(
              animation: session,
              builder: (context, _) {
                final root = _rootOf(screenId);
                final node = root?.findById(nodeId);
                if (node == null) {
                  return Center(
                      child: Text(_t('উপাদানটি আর নেই।',
                          'This component no longer exists.')));
                }
                return _propertiesBody(
                    session, screenId, node, scrollController);
              },
            );
          },
        );
      },
    );
  }

  Widget _propertiesBody(UiEditingSession session, String screenId, UiNode node,
      ScrollController scrollController) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final spec = uiSpecRegistry.specFor(node.type);
    final restrictions = <String>[
      if (spec?.locked ?? false)
        _t('এটি অ্যাপের জরুরি অংশ — লুকানো, সরানো বা অনুলিপি করা যাবে না।',
            'Essential app infrastructure — it cannot be hidden, removed or duplicated.'),
      if (spec?.singleton ?? false)
        _t('এক স্ক্রিনে এই উপাদান একটিই থাকে।',
            'Only one of these per screen.'),
      if (spec != null && !spec.duplicable && !spec.locked)
        _t('অনুলিপি করা যাবে না — দুটি একই তথ্য দেখালে বিভ্রান্তি হবে।',
            'Cannot be duplicated — two copies would show identical data.'),
      if (node.dataBinding != null)
        _t('তথ্যের উৎস ঠিক করা: ${node.dataBinding!.source}। এটি বদলানো যাবে না, যাতে তথ্য ভুল না হয়।',
            'Data source is fixed: ${node.dataBinding!.source}. It cannot be changed, so facts stay correct.'),
      if (node.actions.isNotEmpty)
        _t('ছোঁয়ার কাজ ঠিক করা: ${node.actions.values.map((a) => a.id).join(', ')}।',
            'Tap action is fixed: ${node.actions.values.map((a) => a.id).join(', ')}.'),
    ];
    return ListView(
      key: const ValueKey('builder-properties-sheet'),
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.s24),
      children: [
        Text(_labelFor(node), style: AppType.headline.copyWith(color: ink)),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _t('পরিধি: শুধু এই উপাদান · ${node.type} · পরিবর্তন সঙ্গে সঙ্গে প্রিভিউতে দেখা যাবে, প্রয়োগ করলেই সংরক্ষিত হবে।',
              'Scope: this component only · ${node.type} · changes preview immediately and save on Apply.'),
          style: AppType.caption.copyWith(color: secondary),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (spec != null && spec.hideable && !spec.locked)
          SwitchListTile(
            key: const ValueKey('builder-prop-visible'),
            contentPadding: EdgeInsets.zero,
            title: Text(_t('দেখা যাবে', 'Visible'),
                style: AppType.bodyStrong.copyWith(color: ink)),
            value: node.visible,
            onChanged: (v) =>
                _report(session.setNodeVisible(screenId, node.id, v)),
          ),
        for (final restriction in restrictions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline, size: 16, color: secondary),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                    child: Text(restriction,
                        style: AppType.bodySmall.copyWith(color: secondary))),
              ],
            ),
          ),
        if (spec != null && spec.propsSchema.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(_t('বৈশিষ্ট্য', 'Properties'),
              style: AppType.title.copyWith(color: ink)),
          for (final prop in spec.propsSchema)
            _propControl(session, screenId, node, prop),
        ],
        const SizedBox(height: AppSpacing.s16),
        Row(
          children: [
            Expanded(
              child: Text(_t('রূপ (স্টাইল)', 'Style'),
                  style: AppType.title.copyWith(color: ink)),
            ),
            TextButton(
              key: const ValueKey('builder-reset-style'),
              onPressed: () => _report(session.setNodeStyle(
                  screenId, node.id, const {},
                  coalesceKey: 'style-${node.id}')),
              child: Text(_t('রূপ রিসেট', 'Reset style')),
            ),
          ],
        ),
        Text(
          _t('রঙ, আকার, ফাঁক — শুধু এই উপাদানের জন্য। পুরো অ্যাপের রঙ প্রোফাইল থেকে বদলায়।',
              'Colour, shape and spacing for this component only. Whole-app colours change through the profile.'),
          style: AppType.caption.copyWith(color: secondary),
        ),
        // The existing P1 style panel, embedded (not nested
        // staging): edits stage through the builder session, so
        // undo/redo and Cancel cover style too.
        SizedBox(
          height: 520,
          child: UiStyleEditorPanel(
            spec: node.styleSpec,
            onChanged: (style) => _report(session.setNodeStyle(
                screenId, node.id, style.toJson(),
                coalesceKey: 'style-${node.id}')),
            swatches: nirjasStyleSwatchesFor(widget.state.lang),
            fontFamilies: nirjasStyleFonts,
            colorResolver: nirjasColorToken,
            copy: _bn
                ? const UiStyleEditorCopy.bengali()
                : const UiStyleEditorCopy(),
          ),
        ),
      ],
    );
  }

  Widget _propControl(
      UiEditingSession session, String screenId, UiNode node, UiPropSpec prop) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final label = _bn ? prop.labelBn : prop.labelEn;
    final value = node.props[prop.key] ?? prop.defaultValue;
    void commit(Object? next) {
      if (next == null) return;
      _report(session.setNodeProps(screenId, node.id, {prop.key: next}));
    }

    switch (prop.kind) {
      case UiPropKind.string:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
          child: _PropTextField(
            key: ValueKey('builder-prop-${prop.key}-${node.id}'),
            label: label,
            initial: value is String ? value : '',
            maxLength: prop.maxLength,
            onCommit: commit,
          ),
        );
      case UiPropKind.boolean:
        return SwitchListTile(
          key: ValueKey('builder-prop-${prop.key}'),
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: AppType.bodyStrong.copyWith(color: ink)),
          value: value == true,
          onChanged: commit,
        );
      case UiPropKind.enumeration:
        const valueLabels = <String, (String, String)>{
          'start': ('শুরুতে', 'Start'),
          'center': ('মাঝে', 'Centre'),
          'end': ('শেষে', 'End'),
          'stretch': ('পুরো প্রস্থ', 'Full width'),
          'sage': ('হালকা সবুজ', 'Sage'),
          'sky': ('আকাশি', 'Sky'),
          'sand': ('বালি', 'Sand'),
          'blush': ('হালকা গোলাপি', 'Blush'),
          'surface': ('সাধারণ', 'Surface'),
          'quick': ('৩০ সেকেন্ড', '30 seconds'),
          'deep': ('গভীর পড়া', 'Deep read'),
          'explore.open': ('অন্বেষণ', 'Explore'),
          'search.open': ('খুঁজুন', 'Search'),
          'practice.open': ('অনুশীলন', 'Practice'),
          'index': ('সূচি', 'Index'),
          'canvas': ('মানচিত্র', 'Canvas'),
          'comfortable': ('স্বাভাবিক', 'Comfortable'),
          'compact': ('ঘন', 'Compact'),
        };
        String optionLabel(String option) {
          if (prop.key == 'target') {
            return practiceTargetInfo(widget.state, option).title;
          }
          final pair = valueLabels[option];
          return pair == null ? option : _t(pair.$1, pair.$2);
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppType.bodyStrong.copyWith(color: ink)),
              const SizedBox(height: AppSpacing.s8),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  for (final option in prop.allowedValues)
                    ChoiceChip(
                      key: ValueKey('builder-prop-${prop.key}-$option'),
                      label: Text(optionLabel(option)),
                      selected: value == option,
                      onSelected: (_) => commit(option),
                    ),
                ],
              ),
            ],
          ),
        );
      case UiPropKind.integer:
      case UiPropKind.decimal:
        // Phone-width cap (M1/M2): grid columns beyond 3 are
        // unreadable on a phone, so the builder caps at 3 even
        // though the renderer/import schema allows 6.
        final isGridColumns =
            node.type == 'layout.grid' && prop.key == 'columns';
        final min = (prop.min ?? 0).toDouble();
        final max = isGridColumns ? 3.0 : (prop.max ?? (min + 10)).toDouble();
        final current = (value is num ? value.toDouble() : min).clamp(min, max);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(label,
                        style: AppType.bodyStrong.copyWith(color: ink)),
                  ),
                  IconButton(
                    key: ValueKey('builder-prop-${prop.key}-minus'),
                    icon: const Icon(Icons.remove),
                    tooltip: _t('কমান', 'Decrease'),
                    onPressed: current > min
                        ? () => commit(prop.kind == UiPropKind.integer
                            ? current.toInt() - 1
                            : (current - 1).clamp(min, max))
                        : null,
                  ),
                  Text(
                    storyDigits(
                        prop.kind == UiPropKind.integer
                            ? '${current.toInt()}'
                            : current.toStringAsFixed(0),
                        widget.state.lang),
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                  IconButton(
                    key: ValueKey('builder-prop-${prop.key}-plus'),
                    icon: const Icon(Icons.add),
                    tooltip: _t('বাড়ান', 'Increase'),
                    onPressed: current < max
                        ? () => commit(prop.kind == UiPropKind.integer
                            ? current.toInt() + 1
                            : (current + 1).clamp(min, max))
                        : null,
                  ),
                ],
              ),
              Slider(
                key: ValueKey('builder-prop-${prop.key}'),
                value: current,
                min: min,
                max: max,
                divisions: prop.kind == UiPropKind.integer
                    ? (max - min).toInt().clamp(1, 100)
                    : null,
                label: current.toStringAsFixed(0),
                onChanged: (_) {},
                onChangeEnd: (v) =>
                    commit(prop.kind == UiPropKind.integer ? v.round() : v),
              ),
              if (isGridColumns)
                Text(
                  _t('ফোনের প্রস্থে সর্বোচ্চ ৩ কলাম পড়া যায়।',
                      'At most 3 columns stay readable at phone width.'),
                  style: AppType.caption
                      .copyWith(color: AppColors.secondaryFor(brightness)),
                ),
            ],
          ),
        );
    }
  }

  // --- Remember (LIMITED) ---------------------------------------

  Widget _rememberPanel(UiEditingSession session) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final presentation =
        _controller.appearance.rememberPresentation ?? 'mosaic';
    final root = _rootOf('remember');
    final kindNode = root?.findById(rememberKindNodeId(_selectedKind));
    final allowed =
        rememberReplacementAllowed[_selectedKind] ?? [_selectedKind];
    final currentType = kindNode?.type ?? 'remember.tile.$_selectedKind';
    final currentKind = currentType.replaceFirst('remember.tile.', '');

    void setPresentation(String value) {
      final appearance = _controller.appearance;
      final next = UiAppearance(
        paletteId: appearance.paletteId,
        banglaFont: appearance.banglaFont,
        themeMode: appearance.themeMode,
        fontScale: appearance.fontScale,
        compactDensity: appearance.compactDensity,
        rememberPresentation: value,
      );
      _report(session.stageProfile(session.profile.withAppearance(next),
          screenId: 'remember'));
    }

    void setReplacement(String kind) {
      if (!allowed.contains(kind)) return; // semantics guard
      final profile = session.profile;
      final layout = profile.screen('remember');
      if (layout == null) return;
      final nextRoot = layout.root.mapNode(
        rememberKindNodeId(_selectedKind),
        (node) => node.copyWith(type: 'remember.tile.$kind'),
      );
      _report(session.stageProfile(
        profile.copyWith(screens: {
          ...profile.screens,
          'remember': UiScreenLayout('remember', nextRoot),
        }),
        screenId: 'remember',
      ));
    }

    return ListView(
      key: const ValueKey('builder-remember'),
      cacheExtent: 3000,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.s8, AppSpacing.screen, AppSpacing.s24),
      children: [
        Text(
          _t('তথ্যের ক্রম তথ্য থেকেই আসে, তাই এখানে শুধু উপস্থাপনা ও ধরন অনুযায়ী রূপ বদলানো যাবে। সংখ্যার অর্থ কখনো বদলায় না — বৃদ্ধির হার অংশের ডোনাট হবে না।',
              'Fact order comes from the data, so here only presentation and per-kind style change. A number\'s meaning never changes — a growth rate never becomes a share donut.'),
          style: AppType.bodySmall.copyWith(color: secondary),
        ),
        const SizedBox(height: AppSpacing.s16),
        Text(_t('উপস্থাপনা', 'Presentation'),
            style: AppType.title.copyWith(color: ink)),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          children: [
            ChoiceChip(
              key: const ValueKey('builder-remember-mosaic'),
              label: Text(_t('জ্ঞান মোজাইক', 'Knowledge Mosaic')),
              selected: presentation != 'classic',
              onSelected: (_) => setPresentation('mosaic'),
            ),
            ChoiceChip(
              key: const ValueKey('builder-remember-classic'),
              label: Text(_t('ক্লাসিক কার্ড', 'Classic cards')),
              selected: presentation == 'classic',
              onSelected: (_) => setPresentation('classic'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s24),
        Text(_t('ধরন অনুযায়ী রূপ', 'Style by kind'),
            style: AppType.title.copyWith(color: ink)),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final kind in rememberKindNames)
              ChoiceChip(
                key: ValueKey('builder-kind-$kind'),
                label: Text(_t(_rememberKindLabels[kind]!.$1,
                    _rememberKindLabels[kind]!.$2)),
                selected: _selectedKind == kind,
                onSelected: (_) => setState(() => _selectedKind = kind),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        Text(
          _t('এই ধরনটি দেখানো হবে যেভাবে', 'Show this kind as'),
          style: AppType.bodyStrong.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final kind in allowed)
              ChoiceChip(
                key: ValueKey('builder-replacement-$kind'),
                label: Text(_t(_rememberKindLabels[kind]!.$1,
                    _rememberKindLabels[kind]!.$2)),
                selected: currentKind == kind,
                onSelected: (_) => setReplacement(kind),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          _t('শুধু অর্থ ঠিক রাখে এমন রূপই দেওয়া হয়েছে।',
              'Only presentations that keep the meaning are offered.'),
          style: AppType.caption.copyWith(color: secondary),
        ),
        const SizedBox(height: AppSpacing.s16),
        Row(
          children: [
            Expanded(
              child: Text(
                _t('রূপ — ${_rememberKindLabels[_selectedKind]!.$1}',
                    'Style — ${_rememberKindLabels[_selectedKind]!.$2}'),
                style: AppType.title.copyWith(color: ink),
              ),
            ),
            TextButton(
              key: const ValueKey('builder-kind-reset-style'),
              onPressed: kindNode == null
                  ? null
                  : () => _report(session.setNodeStyle(
                      'remember', kindNode.id, const {},
                      coalesceKey: 'style-${kindNode.id}')),
              child: Text(_t('রূপ রিসেট', 'Reset style')),
            ),
          ],
        ),
        Text(
          _t('পরিধি: শুধু এই ধরনের টাইল, শুধু মনে রাখুন অংশে।',
              'Scope: tiles of this kind only, inside Remember only.'),
          style: AppType.caption.copyWith(color: secondary),
        ),
        SizedBox(
          height: 520,
          child: UiStyleEditorPanel(
            spec: kindNode?.styleSpec ?? StyleSpec.empty,
            onChanged: kindNode == null
                ? (_) {}
                : (style) => _report(session.setNodeStyle(
                    'remember', kindNode.id, style.toJson(),
                    coalesceKey: 'style-${kindNode.id}')),
            swatches: nirjasStyleSwatchesFor(widget.state.lang),
            fontFamilies: nirjasStyleFonts,
            colorResolver: nirjasColorToken,
            chartControls: true,
            copy: _bn
                ? const UiStyleEditorCopy.bengali()
                : const UiStyleEditorCopy(),
          ),
        ),
      ],
    );
  }
}

/// Text prop field: commits on submit / focus loss so one edit
/// is one undo step, not one per keystroke.
class _PropTextField extends StatefulWidget {
  final String label;
  final String initial;
  final int? maxLength;
  final void Function(String) onCommit;

  const _PropTextField({
    super.key,
    required this.label,
    required this.initial,
    required this.maxLength,
    required this.onCommit,
  });

  @override
  State<_PropTextField> createState() => _PropTextFieldState();
}

class _PropTextFieldState extends State<_PropTextField> {
  late final TextEditingController _controller;
  late String _committed;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
    _committed = widget.initial;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit() {
    if (_controller.text == _committed) return;
    _committed = _controller.text;
    widget.onCommit(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (focused) {
        if (!focused) _commit();
      },
      child: TextField(
        controller: _controller,
        maxLength: widget.maxLength,
        decoration: InputDecoration(
          labelText: widget.label,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}
