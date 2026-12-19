/// Remember section style editor (P1).
///
/// Edits per-visualization-kind style + presentation
/// replacement, scoped to the Remember section only (profile
/// `remember` screen — never leaks into home or other screens).
/// Live preview renders this story's actual facts; edits are
/// staged: Apply commits + persists, Cancel restores the prior
/// state exactly. Undo/redo work within the session.
library;

import 'package:flutter/material.dart';

import '../data/story_layout.dart';
import '../ui_engine/ui_engine.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';
import 'nirjas_header.dart';
import 'remember_mosaic.dart';
import 'ui_style_tokens.dart';

class RememberStyleEditorScreen extends StatefulWidget {
  final List<FactTile> tiles;
  final String lang;
  final UiProfileController controller;

  const RememberStyleEditorScreen({
    super.key,
    required this.tiles,
    required this.lang,
    required this.controller,
  });

  @override
  State<RememberStyleEditorScreen> createState() =>
      _RememberStyleEditorScreenState();
}

class _RememberStyleEditorScreenState extends State<RememberStyleEditorScreen> {
  late final List<RememberVisualKind> _kindsPresent;
  late RememberVisualKind _selected;
  final List<UiProfile> _undo = [];
  final List<UiProfile> _redo = [];
  bool _ready = false;
  bool _closing = false;

  bool get _bn => widget.lang == 'bn';

  @override
  void initState() {
    super.initState();
    final seen = <RememberVisualKind>{};
    _kindsPresent = [
      for (final tile in widget.tiles)
        if (seen.add(classifyRememberVisual(tile).kind))
          classifyRememberVisual(tile).kind,
    ];
    _selected = _kindsPresent.first;
    if (widget.controller.loaded) {
      widget.controller.beginStaging();
      _ready = true;
    } else {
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

  UiNode? get _kindNode => widget.controller
      .screen('remember')
      ?.root
      .findById(rememberKindNodeId(_selected.name));

  RememberVisualSpec get _representativeSpec => classifyRememberVisual(
        widget.tiles
            .firstWhere((t) => classifyRememberVisual(t).kind == _selected),
      );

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

  UiStyleEditorCopy get _copy =>
      _bn ? const UiStyleEditorCopy.bengali() : const UiStyleEditorCopy();

  @override
  Widget build(BuildContext context) {
    final copy = _copy;
    if (!_ready) {
      return Scaffold(
        appBar: NirjasAppBar(
          title: _bn ? 'রূপ বদলান' : 'Change look',
          backTooltip: _bn ? 'পেছনে' : 'Back',
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_closing) widget.controller.cancelStaging();
      },
      child: Scaffold(
        appBar: NirjasAppBar(
          // Short title: the longer 'মনে রাখুন — রূপ' ellipsized to
          // 'মনে রা…' on Rudro's phone beside undo/redo/reset.
          title: _bn ? 'রূপ বদলান' : 'Change look',
          backTooltip: _bn ? 'পেছনে' : 'Back',
          actions: [
            NirjasIconButton(
              icon: Icons.undo,
              tooltip: copy.undo,
              shadow: false,
              onPressed: _undo.isEmpty ? null : _doUndo,
            ),
            NirjasIconButton(
              icon: Icons.redo,
              tooltip: copy.redo,
              shadow: false,
              onPressed: _redo.isEmpty ? null : _doRedo,
            ),
            // Icon, not a text button: 'সব রিসেট' beside undo/redo
            // starved the title into ellipsis on Rudro's phone.
            NirjasIconButton(
              icon: Icons.restart_alt,
              tooltip: _bn ? 'সব রিসেট' : 'Reset all',
              semanticLabel: _bn ? 'সব রিসেট' : 'Reset all',
              shadow: false,
              onPressed: () =>
                  _edit(() => widget.controller.resetScreen('remember')),
            ),
          ],
        ),
        body: Column(
          children: [
            // Live preview with this story's actual facts.
            Container(
              constraints: const BoxConstraints(maxHeight: 300),
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: SingleChildScrollView(
                child: RememberSection(
                  tiles: widget.tiles,
                  lang: widget.lang,
                  showChrome: false,
                  initiallyRevealed: true,
                  uiController: widget.controller,
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s12,
                  AppSpacing.s16, AppSpacing.s4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _bn ? 'কোন ধরনের তথ্য সাজাবেন?' : 'Which fact type?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    for (final kind in _kindsPresent)
                      ChoiceChip(
                        label: Text(rememberKindLabel(kind, widget.lang)),
                        selected: kind == _selected,
                        onSelected: (_) => setState(() => _selected = kind),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: widget.controller,
                builder: (context, _) => UiStyleEditorPanel(
                  spec: _kindNode?.styleSpec ?? StyleSpec.empty,
                  onChanged: (spec) => _edit(() => widget.controller
                      .setNodeStyle('remember',
                          rememberKindNodeId(_selected.name), spec.toJson())),
                  swatches: nirjasStyleSwatchesFor(widget.lang),
                  fontFamilies: nirjasStyleFonts,
                  colorResolver: nirjasColorToken,
                  chartControls: true,
                  presentations: [
                    for (final kind
                        in supportedPresentationsFor(_representativeSpec))
                      UiPresentationOption(
                        rememberTileType(kind),
                        rememberKindLabel(kind, widget.lang),
                      ),
                  ],
                  currentPresentation:
                      _kindNode?.type ?? rememberTileType(_selected),
                  onPresentationChanged: (type) => _edit(() => widget.controller
                      .replaceNodeType('remember',
                          rememberKindNodeId(_selected.name), type)),
                  copy: copy,
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s12),
                child: Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () => _edit(() {
                        widget.controller.resetNodeStyle(
                            'remember', rememberKindNodeId(_selected.name));
                        widget.controller.replaceNodeType(
                            'remember',
                            rememberKindNodeId(_selected.name),
                            rememberTileType(_selected));
                      }),
                      child: Text(copy.resetComponent),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        _closing = true;
                        widget.controller.cancelStaging();
                        Navigator.of(context).pop(false);
                      },
                      child: Text(copy.cancel),
                    ),
                    FilledButton(
                      onPressed: () {
                        _closing = true;
                        widget.controller.applyStaging();
                        Navigator.of(context).pop(true);
                      },
                      child: Text(copy.apply),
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
