/// Easy UI editor (P0 layout + P1 style): reorder + hide/restore
/// sections of one screen, tap a section to style it, with
/// staged live preview.
///
/// Constrained editing only — drag to reorder within the screen's
/// section list, switch to hide/restore, property panel for
/// style. No absolute positioning, so every arrangement stays
/// responsive and accessible.
///
/// Staging (P1): edits apply live through [UiProfileController]
/// for preview but persist only on Apply; Cancel restores the
/// exact prior profile. Undo/redo work within the session;
/// applied sessions are undoable via controller history.
///
/// The advanced visual builder (tree editing, insert/duplicate/
/// compose) is P3 and builds on this.
library;

import 'package:flutter/material.dart';

import '../design/neobrutalist_tokens.dart';

import 'ui_node.dart';
import 'ui_profile_controller.dart';
import 'ui_style.dart';
import 'ui_style_editor.dart';

/// Labels + copy for the editor, supplied by the host screen so
/// the engine stays language-agnostic.
class UiEditorCopy {
  final String title;
  final String hint;
  final String reset;
  final String resetConfirmTitle;
  final String resetConfirmBody;
  final String cancel;
  final String alwaysVisible;
  final String apply;
  final String style;

  const UiEditorCopy({
    required this.title,
    required this.hint,
    required this.reset,
    required this.resetConfirmTitle,
    required this.resetConfirmBody,
    required this.cancel,
    required this.alwaysVisible,
    this.apply = 'Apply',
    this.style = 'Style',
  });
}

class UiSectionEditorScreen extends StatefulWidget {
  final UiProfileController controller;
  final String screenId;

  /// nodeId → display label. Nodes without a label show their id.
  final Map<String, String> labels;

  /// Node ids that may be hidden. Others show a locked switch.
  final Set<String> hideableIds;

  final UiEditorCopy copy;

  /// Style editing (P1). When [swatches] is non-empty each row
  /// gets a style button opening [UiStyleEditorScreen] for that
  /// node, with [stylePreview] rendering the live preview.
  final List<(String, String)> swatches;
  final List<String> fontFamilies;
  final UiColorTokenResolver? colorResolver;
  final Widget Function(BuildContext context, UiNode node, StyleSpec spec)?
      stylePreview;
  final UiStyleEditorCopy styleCopy;

  const UiSectionEditorScreen({
    super.key,
    required this.controller,
    required this.screenId,
    required this.labels,
    required this.hideableIds,
    required this.copy,
    this.swatches = const [],
    this.fontFamilies = const [],
    this.colorResolver,
    this.stylePreview,
    this.styleCopy = const UiStyleEditorCopy(),
  });

  @override
  State<UiSectionEditorScreen> createState() => _UiSectionEditorScreenState();
}

class _UiSectionEditorScreenState extends State<UiSectionEditorScreen> {
  final List<UiProfile> _undo = [];
  final List<UiProfile> _redo = [];
  bool _ready = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller.loaded) {
      widget.controller.beginStaging();
      _ready = true;
    } else {
      // Never snapshot the default while stored profiles are
      // still loading: Cancel would restore the wrong profile.
      widget.controller.ensureLoaded().then((_) {
        if (!mounted || _closing) return;
        widget.controller.beginStaging();
        setState(() => _ready = true);
      });
    }
  }

  @override
  void dispose() {
    if (_ready && !_closing) widget.controller.cancelStaging();
    super.dispose();
  }

  void _edit(void Function() action) {
    _undo.add(widget.controller.profile);
    _redo.clear();
    action();
    setState(() {});
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    _redo.add(widget.controller.profile);
    widget.controller.applySnapshot(_undo.removeLast());
    setState(() {});
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add(widget.controller.profile);
    widget.controller.applySnapshot(_redo.removeLast());
    setState(() {});
  }

  Future<void> _confirmReset() async {
    final copy = widget.copy;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(copy.resetConfirmTitle),
        content: Text(copy.resetConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(copy.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(copy.reset),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      // Staged screen reset: live immediately, persisted on
      // Apply, discarded on Cancel like every other edit.
      _edit(() => widget.controller.resetScreen(widget.screenId));
    }
  }

  Future<void> _openStyleEditor(UiNode node) async {
    // The style editor stages on the same controller session:
    // its Apply commits the whole session, its Cancel restores
    // the state from before this editor opened. To keep Cancel
    // scoped to the style session, snapshot now and restore on
    // cancel instead of cancelling the outer staging.
    final before = widget.controller.profile;
    final applied = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => UiStyleEditorScreen(
          controller: widget.controller,
          title: '${widget.labels[node.id] ?? node.id} — ${widget.copy.style}',
          readStyle: () =>
              widget.controller
                  .screen(widget.screenId)
                  ?.root
                  .findById(node.id)
                  ?.styleSpec ??
              StyleSpec.empty,
          writeStyle: (spec) => widget.controller
              .setNodeStyle(widget.screenId, node.id, spec.toJson()),
          preview: (context, spec) =>
              widget.stylePreview?.call(context, node, spec) ??
              _SamplePreview(
                label: widget.labels[node.id] ?? node.id,
                spec: spec,
                resolver: widget.colorResolver,
              ),
          swatches: widget.swatches,
          fontFamilies: widget.fontFamilies,
          colorResolver: widget.colorResolver,
          copy: widget.styleCopy,
        ),
      ),
    );
    if (!mounted) return;
    if (applied == true) {
      // Inner style session applied into this layout session;
      // outer Apply persists, outer Cancel still discards all.
      _undo.add(before);
      _redo.clear();
    }
    // Cancel/back in the style editor already restored its own
    // staging snapshot; the outer session remains untouched.
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.copy.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_closing) widget.controller.cancelStaging();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.copy.title),
          actions: [
            IconButton(
              icon: const Icon(Icons.undo),
              tooltip: 'Undo',
              onPressed: _undo.isEmpty ? null : _doUndo,
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              tooltip: 'Redo',
              onPressed: _redo.isEmpty ? null : _doRedo,
            ),
            TextButton(
              onPressed: _confirmReset,
              child: Text(widget.copy.reset),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: widget.controller,
                builder: (context, _) {
                  final layout = widget.controller.screen(widget.screenId);
                  final sections = layout?.root.children ?? const <UiNode>[];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(NeoSpacing.s20,
                            NeoSpacing.s16, NeoSpacing.s20, NeoSpacing.s8),
                        child: Text(
                          widget.copy.hint,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Expanded(
                        child: ReorderableListView.builder(
                          padding: const EdgeInsets.symmetric(
                              vertical: NeoSpacing.s8),
                          itemCount: sections.length,
                          onReorder: (oldIndex, newIndex) {
                            _edit(() => widget.controller.reorder(
                                  widget.screenId,
                                  layout!.root.id,
                                  oldIndex,
                                  newIndex,
                                ));
                          },
                          itemBuilder: (context, i) {
                            final node = sections[i];
                            final hideable =
                                widget.hideableIds.contains(node.id);
                            return ListTile(
                              key: ValueKey('ui-editor-${node.id}'),
                              leading: const Icon(Icons.drag_handle),
                              title: Text(widget.labels[node.id] ?? node.id),
                              subtitle: hideable
                                  ? null
                                  : Text(widget.copy.alwaysVisible),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.swatches.isNotEmpty)
                                    IconButton(
                                      icon: const Icon(Icons.palette_outlined),
                                      tooltip: widget.copy.style,
                                      onPressed: () => _openStyleEditor(node),
                                    ),
                                  Switch(
                                    value: node.visible,
                                    // A non-hideable section imported
                                    // hidden must be restorable; only
                                    // hiding it is locked.
                                    onChanged: hideable || !node.visible
                                        ? (v) => _edit(() => widget.controller
                                            .setVisible(
                                                widget.screenId, node.id, v))
                                        : null,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(NeoSpacing.s12),
                child: Wrap(
                  spacing: NeoSpacing.s8,
                  runSpacing: NeoSpacing.s8,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        _closing = true;
                        widget.controller.cancelStaging();
                        Navigator.of(context).pop(false);
                      },
                      child: Text(widget.copy.cancel),
                    ),
                    FilledButton(
                      onPressed: () {
                        _closing = true;
                        widget.controller.applyStaging();
                        Navigator.of(context).pop(true);
                      },
                      child: Text(widget.copy.apply),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fallback live preview when the host provides none: a sample
/// card rendered with the staged style, so every property
/// (background/gradient, border, shadow, radius, typography,
/// decorative) is visible as it changes.
class _SamplePreview extends StatelessWidget {
  final String label;
  final StyleSpec spec;
  final UiColorTokenResolver? resolver;
  const _SamplePreview({
    required this.label,
    required this.spec,
    required this.resolver,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final bg = spec.background(brightness, resolver);
    final gradient = spec.linearGradient(brightness, resolver);
    final radius = spec.borderRadius ?? BorderRadius.circular(4);
    return Container(
      width: double.infinity,
      padding: spec.paddingInsets ?? const EdgeInsets.all(NeoSpacing.s16),
      decoration: BoxDecoration(
        color: gradient == null
            ? (bg ?? Theme.of(context).colorScheme.surface)
            : null,
        gradient: gradient,
        borderRadius: radius,
        border: spec.border == null || spec.border!.style == 'none'
            ? Border.all(color: Theme.of(context).dividerColor)
            : Border.all(
                color: spec.resolveColor(
                        spec.border!.color, brightness, resolver) ??
                    Theme.of(context).colorScheme.outline,
                width: spec.border!.width ?? 1,
              ),
        boxShadow: spec.shadow == null || spec.shadow!.enabled == false
            ? null
            : [
                BoxShadow(
                  color: spec.resolveColor(
                          spec.shadow!.color, brightness, resolver) ??
                      Colors.black.withValues(alpha: 0.25),
                  offset: Offset(
                      spec.shadow!.offsetX ?? 3, spec.shadow!.offsetY ?? 3),
                  blurRadius: spec.shadow!.blur ?? 0,
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: spec.fontFamily,
              fontFamilyFallback: const ['NotoSansBengali'],
              fontSize: 20 * (spec.fontScale ?? 1),
              fontWeight: spec.fontWeightValue ?? FontWeight.w700,
              color: spec.text(brightness, resolver),
            ),
            textAlign: spec.textAlignValue,
          ),
          const SizedBox(height: NeoSpacing.s6),
          Text(
            'মনে রাখুন — Remember ৩১%',
            style: TextStyle(
              fontFamily: spec.fontFamily,
              fontFamilyFallback: const ['NotoSansBengali'],
              fontSize: 15 * (spec.fontScale ?? 1),
              color: spec.text(brightness, resolver),
            ),
            textAlign: spec.textAlignValue,
          ),
        ],
      ),
    );
  }
}
