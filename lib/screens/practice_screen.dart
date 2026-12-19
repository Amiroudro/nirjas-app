/// Practice hub (অনুশীলন tab) + Saved hub (সংরক্ষিত tab).
///
/// P3 M4: the hub composition is engine-rendered (FULL tier).
/// Default profile = shipped UI exactly: daily challenge block,
/// then three exclusive accordion groups মনে রাখুন (Forgetting
/// Forecast on top, then Flashcards, Word Garden, Memory
/// Palace…), যাচাই করুন, সংযোগ বুঝুন; only the first group open.
/// Groups/items are nodes: add/remove/reorder/move/duplicate/
/// hide/props/style in the Visual Builder apply live. Item
/// titles/subtitles/destinations resolve per target id from
/// practice_destinations.dart, so due counts stay live and a
/// duplicated shortcut is identical to the shipped row. Each
/// group body shows at most 5 item rows plus "আরও দেখুন (N)".
///
/// Saved is the Library screen under its new name (সংরক্ষিত).
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/app_theme.dart';
import '../widgets/forgetting_forecast_card.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/ui_style_tokens.dart';
import '../widgets/utility_sections.dart';
import 'library_screen.dart';
import 'practice_destinations.dart';
import 'revision_deck_screen.dart';

class PracticeScreen extends StatelessWidget {
  final AppState state;

  /// Layout profile controller; tests inject their own.
  final UiProfileController? uiController;

  const PracticeScreen({super.key, required this.state, this.uiController});

  UiProfileController get _controller =>
      uiController ?? UiProfileController.shared;

  @override
  Widget build(BuildContext context) {
    final bn = state.lang == 'bn';
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    _controller.ensureLoaded();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.screen,
            AppSpacing.screen,
            AppSpacing.s12,
          ),
          child: Text(
            bn ? 'অনুশীলন' : 'Practice',
            style: AppType.display.copyWith(color: ink),
          ),
        ),
        Expanded(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final root = _controller.screen('practice')?.root ??
                  defaultUiProfile().screen('practice')!.root;
              final renderer =
                  UiRenderer(practiceSectionRegistries(state: state));
              return UiStyleScope(
                colorResolver: nirjasColorToken,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    0,
                    AppSpacing.screen,
                    AppSpacing.screen,
                  ),
                  children: [
                    PracticeAccordionScope(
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
                      child: Builder(
                        builder: (context) => renderer.render(context, root),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Exclusive accordion state shared by practice groups on one
/// screen (exactly one open, as shipped). Groups outside a
/// scope (browser miniatures) manage their own open state.
class PracticeAccordionScope extends StatefulWidget {
  final List<String> groupIds;
  final Set<String> initiallyOpenIds;
  final Widget child;
  const PracticeAccordionScope({
    super.key,
    required this.groupIds,
    required this.initiallyOpenIds,
    required this.child,
  });

  /// Registers a dependency on the open-group id, so groups
  /// rebuild when another group opens (M6 fix: returning the
  /// identical child widget from the scope's build meant
  /// setState never reached the groups — tapping a closed
  /// group did nothing).
  static PracticeAccordionScopeState? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_PracticeAccordionInherited>()
      ?.state;

  @override
  State<PracticeAccordionScope> createState() => PracticeAccordionScopeState();
}

class PracticeAccordionScopeState extends State<PracticeAccordionScope> {
  String? _openId;

  @override
  void initState() {
    super.initState();
    _openId =
        widget.groupIds.where(widget.initiallyOpenIds.contains).firstOrNull ??
            widget.groupIds.firstOrNull;
  }

  bool isOpen(String id) => _openId == id;

  void open(String id) => setState(() => _openId = id);

  @override
  Widget build(BuildContext context) => _PracticeAccordionInherited(
        openId: _openId,
        state: this,
        child: widget.child,
      );
}

class _PracticeAccordionInherited extends InheritedWidget {
  final String? openId;
  final PracticeAccordionScopeState state;
  const _PracticeAccordionInherited({
    required this.openId,
    required this.state,
    required super.child,
  });

  @override
  bool updateShouldNotify(_PracticeAccordionInherited oldWidget) =>
      openId != oldWidget.openId;
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Registries for the Practice tree — real screen and builder
/// preview (inert) share these builders exactly.
UiEngineRegistries practiceSectionRegistries({
  required AppState state,
  bool inert = false,
}) {
  final lang = state.lang;
  final bn = lang == 'bn';
  final registries = UiEngineRegistries();
  registerUtilitySections(registries, state: state, inert: inert);
  registries.data.registerAll({
    'practice.itemStatus': (_, binding) =>
        practiceTargetInfo(state, binding.params['target']?.toString() ?? ''),
  });

  registries.components.registerAll({
    'practice.challenge': (context, ctx) {
      final brightness = Theme.of(context).brightness;
      final ink = AppColors.inkFor(brightness);
      final edition = state.selectedEdition;
      // Bottom 8 + root spacing 16 = shipped 24 gap to groups.
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s8),
        child: NirjasBlock(
          fill: NirjasFill.sky,
          elevation: NirjasElevation.raised,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NirjasTag(
                label: bn ? 'আজকের চ্যালেঞ্জ' : 'Daily challenge',
                fill: NirjasFill.sand,
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(state.t('quizSubtitle'),
                  style: AppType.title.copyWith(color: ink)),
              const SizedBox(height: AppSpacing.s8),
              Text(
                edition == null
                    ? ''
                    : storyDigits(
                        bn
                            ? '${edition.mcqCount}টি প্রশ্ন। আজকের সংস্করণ'
                            : '${edition.mcqCount} questions in today\'s edition',
                        lang),
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              NirjasButton(
                label: state.t('startQuiz'),
                onPressed: () => ctx.dispatch('tap', {'target': 'quiz'}),
              ),
            ],
          ),
        ),
      );
    },
    'practice.forecast': (context, ctx) {
      return ForgettingForecastCard(
        state: state,
        framed: ctx.prop<bool>('framed') ?? true,
        onOpenItem: (_) {
          if (!inert) {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) =>
                    RevisionDeckScreen(state: state, initialTab: 0)));
          }
        },
        onOpenDeck: () {
          if (!inert) {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => RevisionDeckScreen(state: state)));
          }
        },
      );
    },
    'practice.item': (context, ctx) {
      final target = ctx.prop<String>('target') ?? 'flashcards';
      final info = practiceTargetInfo(state, target);
      if (!info.available) return const SizedBox.shrink();
      return PracticeItemRow(
        index: (ctx.node.meta['rowIndex'] as num?)?.toInt(),
        info: info,
        onTap: () => ctx.dispatch('tap', {'target': target}),
      );
    },
    'practice.group': (context, ctx) => _PracticeGroupSection(
          key: ValueKey('practice-group-${ctx.node.id}'),
          state: state,
          ctx: ctx,
        ),
  });
  return registries;
}

NirjasFill _fillFor(String? name) => switch (name) {
      'sky' => NirjasFill.sky,
      'sand' => NirjasFill.sand,
      'blush' => NirjasFill.blush,
      'surface' => NirjasFill.surface,
      _ => NirjasFill.sage,
    };

/// One practice group: exclusive accordion whose body renders
/// its child nodes — item rows numbered with the shipped
/// 5-row + see-more rule, other children (forecast, headings…)
/// in place. Empty groups show an honest empty line instead of
/// vanishing, so they stay findable in the builder preview.
class _PracticeGroupSection extends StatefulWidget {
  final AppState state;
  final UiRenderContext ctx;
  const _PracticeGroupSection(
      {super.key, required this.state, required this.ctx});

  @override
  State<_PracticeGroupSection> createState() => _PracticeGroupSectionState();
}

class _PracticeGroupSectionState extends State<_PracticeGroupSection> {
  bool _expanded = false;
  bool? _ownOpen;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final ctx = widget.ctx;
    final node = ctx.node;
    final bn = state.lang == 'bn';
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);

    final visibleChildren = node.children.where((c) => c.visible).toList();
    bool isAvailableItem(UiNode c) =>
        c.type == 'practice.item' &&
        practiceTargetAvailable(
            state, c.props['target']?.toString() ?? 'flashcards');
    final itemChildren = visibleChildren.where(isAvailableItem).toList();
    final shownItems = _expanded ? itemChildren : itemChildren.take(5).toList();
    final shownIds = shownItems.map((c) => c.id).toSet();
    final hidden = itemChildren.length - shownItems.length;

    final bodyChildren = <Widget>[];
    var rowIndex = 0;
    UiNode? previousRendered;
    for (final child in visibleChildren) {
      final isItem = child.type == 'practice.item';
      if (isItem && !shownIds.contains(child.id)) continue;
      if (previousRendered != null) {
        final prevWasItem = previousRendered.type == 'practice.item';
        if (prevWasItem && isItem) {
          bodyChildren.add(Divider(
              height: AppSpacing.s16, color: ink.withValues(alpha: 0.6)));
        } else if (previousRendered.type == 'practice.forecast' && isItem) {
          bodyChildren.add(const SizedBox(height: AppSpacing.s16));
          bodyChildren.add(Divider(
              height: AppSpacing.s16, color: ink.withValues(alpha: 0.6)));
        } else {
          bodyChildren.add(const SizedBox(height: AppSpacing.s12));
        }
      }
      if (isItem) {
        rowIndex += 1;
        // Render through the item node itself (style wrapper +
        // bound action apply), injecting only the row number.
        bodyChildren.add(ctx.renderChild(
            child.copyWith(meta: {...child.meta, 'rowIndex': rowIndex})));
      } else {
        bodyChildren.add(ctx.renderChild(child));
      }
      previousRendered = child;
    }
    if (bodyChildren.isEmpty) {
      bodyChildren.add(Text(
        bn
            ? 'এই দলে এখন কোনো আইটেম নেই। ভিজ্যুয়াল বিল্ডার থেকে যোগ করুন।'
            : 'No items in this group yet. Add some in the Visual Builder.',
        style:
            AppType.caption.copyWith(color: AppColors.secondaryFor(brightness)),
      ));
    }
    if (hidden > 0) {
      bodyChildren.add(const SizedBox(height: AppSpacing.s12));
      bodyChildren.add(NirjasButton(
        label: storyDigits(
            bn ? 'আরও দেখুন ($hidden)' : 'See more ($hidden)', state.lang),
        variant: NirjasButtonVariant.secondary,
        onPressed: () => setState(() => _expanded = true),
      ));
    }

    final title = bn
        ? (node.props['title_bn']?.toString().trim().isNotEmpty == true
            ? node.props['title_bn'].toString()
            : node.props['title']?.toString() ?? '')
        : node.props['title']?.toString() ?? '';
    final tag = bn
        ? (node.props['tag_bn']?.toString().trim().isNotEmpty == true
            ? node.props['tag_bn'].toString()
            : node.props['tag']?.toString() ?? '')
        : node.props['tag']?.toString() ?? '';
    final count = itemChildren.length;
    final scope = PracticeAccordionScope.of(context);
    final open = scope?.isOpen(node.id) ??
        (_ownOpen ?? node.props['initiallyOpen'] == true);
    return NirjasAccordion(
      title: title.isEmpty ? (bn ? 'অনুশীলনের দল' : 'Practice group') : title,
      tag: tag.isEmpty ? (bn ? 'দল' : 'Group') : tag,
      fill: _fillFor(node.props['fill']?.toString()),
      meta: bn ? storyDigits('$countটি', state.lang) : '$count',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: bodyChildren,
      ),
      open: open,
      onToggle: (next) {
        if (scope != null) {
          if (next) scope.open(node.id);
        } else {
          setState(() => _ownOpen = next);
        }
      },
    );
  }
}

/// Contents-page row: numbered like a newspaper index, no
/// icon-per-label. The number is the wayfinding device.
class PracticeItemRow extends StatelessWidget {
  final int? index;
  final PracticeTargetInfo info;
  final VoidCallback onTap;
  const PracticeItemRow(
      {super.key,
      required this.index,
      required this.info,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (index != null) ...[
                SizedBox(
                  width: 28,
                  child: Text('$index',
                      style: AppType.numerical.copyWith(color: ink)),
                ),
                const SizedBox(width: AppSpacing.s12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(info.title,
                              style: AppType.bodyStrong.copyWith(
                                  fontWeight: FontWeight.w700, color: ink)),
                        ),
                        if (info.caption != null) ...[
                          const SizedBox(width: AppSpacing.s8),
                          Flexible(
                            child: Text(info.caption!,
                                style: AppType.caption.copyWith(color: muted),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Text(info.subtitle,
                        textAlign: TextAlign.justify,
                        style: AppType.caption
                            .copyWith(height: 1.65, color: muted)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s2),
                child: Icon(Icons.chevron_right,
                    size: AppIconSizes.standard, color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saved tab (সংরক্ষিত): the Library screen, renamed — saved
/// stories + words, quiz history, My Mistakes. Nothing removed.
class SavedScreen extends StatelessWidget {
  final AppState state;

  const SavedScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) => LibraryScreen(state: state);
}
