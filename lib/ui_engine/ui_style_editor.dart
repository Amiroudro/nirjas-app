/// Property editor for the Dynamic UI Engine (P1).
///
/// This is the *property editor + styling foundations*, not the
/// full visual UI Builder (P3+): it edits one component's
/// [StyleSpec] (and, where the host offers it, its presentation
/// type) with live preview. Edits are staged through
/// [UiProfileController] — Apply commits + persists, Cancel
/// discards and restores the prior state exactly. Undo/redo
/// operate within the editing session; applied sessions are
/// undoable afterwards through the controller history.
///
/// The same panel will serve future user-created component
/// compositions: it edits StyleSpec data only and knows nothing
/// about specific screens.
library;

import 'package:flutter/material.dart';

import '../design/neobrutalist_tokens.dart';

import 'ui_node.dart';
import 'ui_profile_controller.dart';
import 'ui_style.dart';

/// Editor copy, supplied by the host so the engine stays
/// language-agnostic. English defaults; hosts pass BN/EN.
///
/// M2 editor grammar: the reader never sees a raw enum value
/// (`box`, `compact`, `diagonalUp`), a font family id, or a bare
/// `#RRGGBB` field as primary UI. Every option has a human label
/// in the reader's language ([shapeLabels] etc.), colours are
/// named swatches grouped semantically (theme colours vs custom
/// colours), and the hex code lives behind an "advanced" toggle.
/// [UiStyleEditorCopy.bengali] is the Bengali-first copy the
/// Profile Manager (M3) inherits.
class UiStyleEditorCopy {
  final String apply;
  final String cancel;
  final String resetComponent;
  final String background;
  final String gradient;
  final String textColor;
  final String accentColor;
  final String chartColor;
  final String shape;
  final String size;
  final String advanced;
  final String border;
  final String shadow;
  final String spacing;
  final String typography;
  final String decorative;
  final String chart;
  final String presentation;
  final String defaultLabel;
  final String hexHint;
  final String undo;
  final String redo;
  final String addStop;
  final String themeColours;
  final String customColours;
  final String customColourCode;
  final String contrastWarning;
  final String contrastFix;
  final String borderWidth;
  final String shadowOffsetX;
  final String shadowOffsetY;
  final String shadowBlur;
  final String paddingLabel;
  final String marginLabel;
  final String cornerRadius;
  final String opacityLabel;
  final String textSize;
  final String ringThickness;
  final String barHeight;

  /// Human labels for raw style values, keyed by the stored value.
  final Map<String, String> shapeLabels;
  final Map<String, String> sizeLabels;
  final Map<String, String> decorativeLabels;
  final Map<String, String> directionLabels;
  final Map<String, String> alignLabels;
  final Map<String, String> weightLabels;
  final Map<String, String> fontLabels;

  const UiStyleEditorCopy({
    this.apply = 'Apply',
    this.cancel = 'Cancel',
    this.resetComponent = 'Reset component',
    this.background = 'Background',
    this.gradient = 'Gradient',
    this.textColor = 'Text colour',
    this.accentColor = 'Accent colour',
    this.chartColor = 'Chart colour',
    this.shape = 'Shape',
    this.size = 'Size',
    this.advanced = 'Advanced',
    this.border = 'Border',
    this.shadow = 'Shadow',
    this.spacing = 'Spacing',
    this.typography = 'Typography',
    this.decorative = 'Decorative elements',
    this.chart = 'Chart',
    this.presentation = 'Presentation',
    this.defaultLabel = 'Default',
    this.hexHint = 'e.g. #1D4ED8',
    this.undo = 'Undo',
    this.redo = 'Redo',
    this.addStop = 'Add colour',
    this.themeColours = 'Theme colours',
    this.customColours = 'More colours',
    this.customColourCode = 'Custom colour code (advanced)',
    this.contrastWarning =
        'This text colour is hard to read on this background. '
            'Choose a darker or lighter pairing.',
    this.contrastFix = 'Use a readable text colour',
    this.borderWidth = 'Border width',
    this.shadowOffsetX = 'Shadow sideways',
    this.shadowOffsetY = 'Shadow down',
    this.shadowBlur = 'Shadow softness',
    this.paddingLabel = 'Inner space',
    this.marginLabel = 'Outer space',
    this.cornerRadius = 'Corner roundness',
    this.opacityLabel = 'Opacity',
    this.textSize = 'Text size',
    this.ringThickness = 'Ring thickness',
    this.barHeight = 'Bar height',
    this.shapeLabels = const {
      'box': 'Square',
      'tag': 'Tag',
      'small': 'Slightly round',
      'medium': 'Rounded',
      'soft': 'Soft round',
      'round': 'Pill',
      'leaf': 'Leaf',
      'cut': 'Cut corner',
      'circle': 'Circle',
      'brutal': 'Sharp + shadow',
    },
    this.sizeLabels = const {
      'compact': 'Compact',
      'regular': 'Regular',
      'large': 'Large',
      'full': 'Full width',
    },
    this.decorativeLabels = const {
      'motif': 'Pattern',
      'dots': 'Dots',
      'lines': 'Lines',
      'none': 'None',
    },
    this.directionLabels = const {
      'vertical': 'Top to bottom',
      'horizontal': 'Left to right',
      'diagonal': 'Diagonal',
      'diagonalUp': 'Diagonal up',
    },
    this.alignLabels = const {
      'left': 'Left',
      'center': 'Centre',
      'right': 'Right',
    },
    this.weightLabels = const {
      '400': 'Regular',
      '500': 'Medium',
      '600': 'Semi-bold',
      '700': 'Bold',
      '800': 'Extra bold',
      '900': 'Black',
    },
    this.fontLabels = const {
      'AnekBangla': 'Anek Bangla',
      'NotoSansBengali': 'Noto Sans Bengali',
      'NotoSerifBengali': 'Noto Serif Bengali',
      'Lipishree': 'Lipishree',
      'Kalpana': 'Kalpana',
      'Atma': 'Atma',
      'Gelasio': 'Gelasio (English)',
    },
  });

  /// Bengali-first editor copy (natural Bangladeshi Bengali).
  const UiStyleEditorCopy.bengali()
      : apply = 'প্রয়োগ করুন',
        cancel = 'বাতিল',
        resetComponent = 'আগের রূপে ফিরুন',
        background = 'পটভূমি',
        gradient = 'রঙের মিশেল',
        textColor = 'লেখার রং',
        accentColor = 'অ্যাকসেন্ট রং',
        chartColor = 'চার্টের রং',
        shape = 'আকার',
        size = 'প্রস্থ',
        advanced = 'আরও বিকল্প',
        border = 'বর্ডার',
        shadow = 'ছায়া',
        spacing = 'ফাঁক',
        typography = 'হরফ',
        decorative = 'সাজসজ্জা',
        chart = 'চার্ট',
        presentation = 'উপস্থাপনা',
        defaultLabel = 'সাধারণ',
        hexHint = 'যেমন #1D4ED8',
        undo = 'পেছনে যান',
        redo = 'সামনে যান',
        addStop = 'আরেকটি রং যোগ করুন',
        themeColours = 'থিমের রং',
        customColours = 'আরও রং',
        customColourCode = 'নিজের রঙের কোড (উন্নত)',
        contrastWarning = 'এই পটভূমিতে এই লেখার রং পড়তে কষ্ট হবে। '
            'আরও গাঢ় বা হালকা রং বেছে নিন।',
        contrastFix = 'পড়া যায় এমন লেখার রং ব্যবহার করুন',
        borderWidth = 'বর্ডারের মোটা ভাব',
        shadowOffsetX = 'ছায়া পাশে',
        shadowOffsetY = 'ছায়া নিচে',
        shadowBlur = 'ছায়ার নরম ভাব',
        paddingLabel = 'ভেতরের ফাঁক',
        marginLabel = 'বাইরের ফাঁক',
        cornerRadius = 'কোণার গোল ভাব',
        opacityLabel = 'স্বচ্ছতা',
        textSize = 'লেখার মাপ',
        ringThickness = 'বৃত্তের মোটা ভাব',
        barHeight = 'বারের উচ্চতা',
        shapeLabels = const {
          'box': 'চারকোনা',
          'tag': 'ট্যাগ',
          'small': 'হালকা গোল',
          'medium': 'গোল',
          'soft': 'নরম গোল',
          'round': 'পিলের মতো',
          'leaf': 'পাতার মতো',
          'cut': 'কাটা কোণা',
          'circle': 'বৃত্ত',
          'brutal': 'ধারালো + ছায়া',
        },
        sizeLabels = const {
          'compact': 'ছোট',
          'regular': 'সাধারণ মাপ',
          'large': 'বড়',
          'full': 'পুরো প্রস্থ',
        },
        decorativeLabels = const {
          'motif': 'নকশা',
          'dots': 'বিন্দু',
          'lines': 'রেখা',
          'none': 'কিছুই নয়',
        },
        directionLabels = const {
          'vertical': 'ওপর থেকে নিচে',
          'horizontal': 'বাঁ থেকে ডাইনে',
          'diagonal': 'কোণাকুণি',
          'diagonalUp': 'উল্টো কোণাকুণি',
        },
        alignLabels = const {
          'left': 'বাঁয়ে',
          'center': 'মাঝখানে',
          'right': 'ডাইনে',
        },
        weightLabels = const {
          '400': 'সাধারণ',
          '500': 'মাঝারি',
          '600': 'আধা-মোটা',
          '700': 'মোটা',
          '800': 'খুব মোটা',
          '900': 'সবচেয়ে মোটা',
        },
        fontLabels = const {
          'AnekBangla': 'অনেক বাংলা',
          'NotoSansBengali': 'নোটো সান্স বাংলা',
          'NotoSerifBengali': 'নোটো সেরিফ বাংলা',
          'Lipishree': 'লিপিশ্রী',
          'Kalpana': 'কল্পনা',
          'Atma': 'আত্মা',
          'Gelasio': 'জেলাসিও (ইংরেজি)',
        };

  String shapeLabel(String value) => shapeLabels[value] ?? value;
  String sizeLabel(String value) => sizeLabels[value] ?? value;
  String decorativeLabel(String value) => decorativeLabels[value] ?? value;
  String directionLabel(String value) => directionLabels[value] ?? value;
  String alignLabel(String value) => alignLabels[value] ?? value;
  String weightLabel(String value) => weightLabels[value] ?? value;
  String fontLabel(String value) => fontLabels[value] ?? value;
}

/// One presentation-replacement option offered by the host
/// (semantics-guarded by the host: only presentations valid for
/// the component's data are listed).
class UiPresentationOption {
  final String type;
  final String label;
  const UiPresentationOption(this.type, this.label);
}

/// Full-screen style editor for one node.
///
/// The host wires [readStyle]/[writeStyle] to the controller
/// (staged), supplies a live [preview] builder, colour swatches
/// and font families, and optionally presentation-replacement
/// options. This screen owns staging Apply/Cancel + session
/// undo/redo.
class UiStyleEditorScreen extends StatefulWidget {
  final UiProfileController controller;
  final String title;
  final StyleSpec Function() readStyle;
  final void Function(StyleSpec spec) writeStyle;
  final Widget Function(BuildContext context, StyleSpec spec) preview;

  /// (colour ref, label) swatches: token refs + hex.
  final List<(String, String)> swatches;
  final List<String> fontFamilies;
  final UiColorTokenResolver? colorResolver;

  /// Show chart controls (ring thickness / bar height).
  final bool chartControls;

  /// Presentation replacement options + current type + callback.
  final List<UiPresentationOption> presentations;
  final String? currentPresentation;
  final void Function(String type)? onPresentationChanged;

  final UiStyleEditorCopy copy;

  const UiStyleEditorScreen({
    super.key,
    required this.controller,
    required this.title,
    required this.readStyle,
    required this.writeStyle,
    required this.preview,
    required this.swatches,
    required this.fontFamilies,
    this.colorResolver,
    this.chartControls = false,
    this.presentations = const [],
    this.currentPresentation,
    this.onPresentationChanged,
    this.copy = const UiStyleEditorCopy(),
  });

  @override
  State<UiStyleEditorScreen> createState() => _UiStyleEditorScreenState();
}

class _UiStyleEditorScreenState extends State<UiStyleEditorScreen> {
  late StyleSpec _spec;
  String? _presentation;
  final List<(StyleSpec, String?)> _undo = [];
  final List<(StyleSpec, String?)> _redo = [];
  bool _ready = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _spec = StyleSpec.empty;
    if (widget.controller.loaded) {
      widget.controller.beginStaging();
      _spec = widget.readStyle();
      _presentation = widget.currentPresentation;
      _ready = true;
    } else {
      widget.controller.ensureLoaded().then((_) {
        if (!mounted || _closing) return;
        widget.controller.beginStaging();
        setState(() {
          _spec = widget.readStyle();
          _presentation = widget.currentPresentation;
          _ready = true;
        });
      });
    }
  }

  @override
  void dispose() {
    if (_ready && !_closing) widget.controller.cancelStaging();
    super.dispose();
  }

  void _change(StyleSpec next) {
    _undo.add((_spec, _presentation));
    _redo.clear();
    setState(() => _spec = next);
    widget.writeStyle(next);
  }

  void _changePresentation(String type) {
    _undo.add((_spec, _presentation));
    _redo.clear();
    setState(() => _presentation = type);
    widget.onPresentationChanged?.call(type);
  }

  void _applyHistory((StyleSpec, String?) entry) {
    setState(() {
      _spec = entry.$1;
      _presentation = entry.$2;
    });
    widget.writeStyle(entry.$1);
    if (entry.$2 != null) widget.onPresentationChanged?.call(entry.$2!);
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    _redo.add((_spec, _presentation));
    _applyHistory(_undo.removeLast());
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add((_spec, _presentation));
    _applyHistory(_redo.removeLast());
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.copy;
    if (!_ready) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_closing) widget.controller.cancelStaging();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            IconButton(
              icon: const Icon(Icons.undo),
              tooltip: copy.undo,
              onPressed: _undo.isEmpty ? null : _doUndo,
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              tooltip: copy.redo,
              onPressed: _redo.isEmpty ? null : _doRedo,
            ),
          ],
        ),
        body: Column(
          children: [
            // Live preview: staged edits render immediately.
            Container(
              constraints: const BoxConstraints(maxHeight: 320),
              width: double.infinity,
              padding: const EdgeInsets.all(NeoSpacing.s16),
              child: SingleChildScrollView(
                child: AnimatedBuilder(
                  animation: widget.controller,
                  builder: (context, _) => widget.preview(context, _spec),
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: UiStyleEditorPanel(
                spec: _spec,
                onChanged: _change,
                swatches: widget.swatches,
                fontFamilies: widget.fontFamilies,
                colorResolver: widget.colorResolver,
                chartControls: widget.chartControls,
                presentations: widget.presentations,
                currentPresentation: _presentation,
                onPresentationChanged: widget.onPresentationChanged == null
                    ? null
                    : _changePresentation,
                copy: copy,
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(NeoSpacing.s12),
                child: Wrap(
                  spacing: NeoSpacing.s8,
                  runSpacing: NeoSpacing.s8,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () => _change(StyleSpec.empty),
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

/// The property panel itself (easy presets first, advanced
/// controls in an expansion). Pure StyleSpec in/out.
class UiStyleEditorPanel extends StatelessWidget {
  final StyleSpec spec;
  final void Function(StyleSpec spec) onChanged;
  final List<(String, String)> swatches;
  final List<String> fontFamilies;
  final UiColorTokenResolver? colorResolver;
  final bool chartControls;
  final List<UiPresentationOption> presentations;
  final String? currentPresentation;
  final void Function(String type)? onPresentationChanged;
  final UiStyleEditorCopy copy;

  const UiStyleEditorPanel({
    super.key,
    required this.spec,
    required this.onChanged,
    required this.swatches,
    required this.fontFamilies,
    this.colorResolver,
    this.chartControls = false,
    this.presentations = const [],
    this.currentPresentation,
    this.onPresentationChanged,
    this.copy = const UiStyleEditorCopy(),
  });

  @override
  Widget build(BuildContext context) {
    // Contrast guardrail (M2, audit P2; P3 M5): warn, never
    // forbid — and offer a one-tap readable alternative. When
    // only one colour is chosen, judge it against the theme
    // default it will actually sit with (a dark custom
    // background under default dark ink is unreadable too).
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final bg = spec.background(brightness, colorResolver) ?? scheme.surface;
    final fg = spec.text(brightness, colorResolver) ?? scheme.onSurface;
    final lowContrast = (spec.backgroundColor != null ||
            spec.textColor != null) &&
        _contrastRatio(fg, bg) < 4.5;
    final readableText = _contrastRatio(Colors.black, bg) >=
            _contrastRatio(Colors.white, bg)
        ? '#000000'
        : '#FFFFFF';
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: NeoSpacing.s8),
      children: [
        if (lowContrast)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                NeoSpacing.s16, NeoSpacing.s8, NeoSpacing.s16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_outlined,
                    size: 20, color: Theme.of(context).colorScheme.error),
                const SizedBox(width: NeoSpacing.s8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy.contrastWarning,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.error,
                            ),
                      ),
                      TextButton(
                        key: const ValueKey('style-contrast-fix'),
                        onPressed: () =>
                            onChanged(spec.copyWith(textColor: readableText)),
                        child: Text(copy.contrastFix),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (presentations.isNotEmpty && onPresentationChanged != null) ...[
          _SectionTitle(copy.presentation),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NeoSpacing.s16),
            child: Wrap(
              spacing: NeoSpacing.s8,
              runSpacing: NeoSpacing.s8,
              children: [
                for (final option in presentations)
                  ChoiceChip(
                    label: Text(option.label),
                    selected: option.type == currentPresentation,
                    onSelected: (_) => onPresentationChanged!(option.type),
                  ),
              ],
            ),
          ),
        ],
        _SectionTitle(copy.background),
        _ColorRow(
          value: spec.backgroundColor,
          swatches: swatches,
          resolver: colorResolver,
          copy: copy,
          onChanged: (ref) => onChanged(spec.copyWith(
            backgroundColor: ref,
            gradient: ref == null ? spec.gradient : null,
          )),
        ),
        _GradientEditor(
          spec: spec,
          onChanged: onChanged,
          swatches: swatches,
          resolver: colorResolver,
          copy: copy,
        ),
        _SectionTitle(copy.shape),
        _ChipRow(
          options: [
            (null, copy.defaultLabel),
            for (final s in kUiShapeNames) (s, copy.shapeLabel(s)),
          ],
          selected: spec.shape,
          onChanged: (v) => onChanged(spec.copyWith(shape: v, radius: null)),
        ),
        _SectionTitle(copy.size),
        _ChipRow(
          options: [
            (null, copy.defaultLabel),
            for (final s in kUiSizePresets) (s, copy.sizeLabel(s)),
          ],
          selected: spec.sizePreset,
          onChanged: (v) =>
              onChanged(spec.copyWith(sizePreset: v, widthFraction: null)),
        ),
        ExpansionTile(
          title: Text(copy.advanced),
          children: [
            _SectionTitle(copy.textColor),
            _ColorRow(
              value: spec.textColor,
              swatches: swatches,
              resolver: colorResolver,
              copy: copy,
              onChanged: (ref) => onChanged(spec.copyWith(textColor: ref)),
            ),
            _SectionTitle(copy.accentColor),
            _ColorRow(
              value: spec.accentColor,
              swatches: swatches,
              resolver: colorResolver,
              copy: copy,
              onChanged: (ref) => onChanged(spec.copyWith(accentColor: ref)),
            ),
            _SectionTitle(copy.chartColor),
            _ColorRow(
              value: spec.chartColor,
              swatches: swatches,
              resolver: colorResolver,
              copy: copy,
              onChanged: (ref) => onChanged(spec.copyWith(chartColor: ref)),
            ),
            _SectionTitle(copy.border),
            _SliderRow(
              label: copy.borderWidth,
              value: spec.border?.width ?? 2,
              min: 0,
              max: 8,
              onChanged: (v) => onChanged(spec.copyWith(
                border: UiBorderSpec(
                  width: v,
                  color: spec.border?.color,
                  style: v == 0 ? 'none' : 'solid',
                ),
              )),
            ),
            _ColorRow(
              value: spec.border?.color,
              swatches: swatches,
              resolver: colorResolver,
              copy: copy,
              onChanged: (ref) => onChanged(spec.copyWith(
                border: UiBorderSpec(
                  width: spec.border?.width,
                  color: ref,
                  style: spec.border?.style,
                ),
              )),
            ),
            _SectionTitle(copy.shadow),
            SwitchListTile(
              title: Text(copy.shadow),
              value: spec.shadow?.enabled != false,
              onChanged: (v) => onChanged(spec.copyWith(
                shadow: UiShadowSpec(
                  enabled: v,
                  offsetX: spec.shadow?.offsetX ?? 3,
                  offsetY: spec.shadow?.offsetY ?? 3,
                  blur: spec.shadow?.blur ?? 0,
                  color: spec.shadow?.color,
                ),
              )),
            ),
            _SliderRow(
              label: copy.shadowOffsetX,
              value: spec.shadow?.offsetX ?? 3,
              min: -16,
              max: 16,
              onChanged: (v) => onChanged(spec.copyWith(
                shadow: UiShadowSpec(
                  enabled: spec.shadow?.enabled,
                  offsetX: v,
                  offsetY: spec.shadow?.offsetY,
                  blur: spec.shadow?.blur,
                  color: spec.shadow?.color,
                ),
              )),
            ),
            _SliderRow(
              label: copy.shadowOffsetY,
              value: spec.shadow?.offsetY ?? 3,
              min: -16,
              max: 16,
              onChanged: (v) => onChanged(spec.copyWith(
                shadow: UiShadowSpec(
                  enabled: spec.shadow?.enabled,
                  offsetX: spec.shadow?.offsetX,
                  offsetY: v,
                  blur: spec.shadow?.blur,
                  color: spec.shadow?.color,
                ),
              )),
            ),
            _SliderRow(
              label: copy.shadowBlur,
              value: spec.shadow?.blur ?? 0,
              min: 0,
              max: 32,
              onChanged: (v) => onChanged(spec.copyWith(
                shadow: UiShadowSpec(
                  enabled: spec.shadow?.enabled,
                  offsetX: spec.shadow?.offsetX,
                  offsetY: spec.shadow?.offsetY,
                  blur: v,
                  color: spec.shadow?.color,
                ),
              )),
            ),
            _ColorRow(
              value: spec.shadow?.color,
              swatches: swatches,
              resolver: colorResolver,
              copy: copy,
              onChanged: (ref) => onChanged(spec.copyWith(
                shadow: UiShadowSpec(
                  enabled: spec.shadow?.enabled,
                  offsetX: spec.shadow?.offsetX,
                  offsetY: spec.shadow?.offsetY,
                  blur: spec.shadow?.blur,
                  color: ref,
                ),
              )),
            ),
            _SectionTitle(copy.spacing),
            _SliderRow(
              label: copy.paddingLabel,
              value:
                  (spec.padding is num) ? (spec.padding as num).toDouble() : 16,
              min: 0,
              max: 40,
              onChanged: (v) => onChanged(spec.copyWith(padding: v)),
            ),
            _SliderRow(
              label: copy.marginLabel,
              value: (spec.margin is num) ? (spec.margin as num).toDouble() : 0,
              min: 0,
              max: 40,
              onChanged: (v) => onChanged(spec.copyWith(margin: v)),
            ),
            _SliderRow(
              label: copy.cornerRadius,
              value: spec.radius ?? 0,
              min: 0,
              max: 48,
              onChanged: (v) =>
                  onChanged(spec.copyWith(radius: v, shape: null)),
            ),
            _SliderRow(
              label: copy.opacityLabel,
              value: spec.opacity ?? 1,
              min: 0.2,
              max: 1,
              onChanged: (v) => onChanged(spec.copyWith(opacity: v)),
            ),
            _SectionTitle(copy.typography),
            _ChipRow(
              options: [
                (null, copy.defaultLabel),
                for (final f in fontFamilies) (f, copy.fontLabel(f)),
              ],
              selected: spec.fontFamily,
              onChanged: (v) => onChanged(spec.copyWith(fontFamily: v)),
            ),
            _SliderRow(
              label: copy.textSize,
              value: spec.fontScale ?? 1,
              min: 0.8,
              max: 1.6,
              onChanged: (v) => onChanged(spec.copyWith(fontScale: v)),
            ),
            _ChipRow(
              options: [
                (null, copy.defaultLabel),
                for (final w in [400, 500, 600, 700, 800, 900])
                  ('$w', copy.weightLabel('$w')),
              ],
              selected: spec.fontWeight?.toString(),
              onChanged: (v) => onChanged(
                  spec.copyWith(fontWeight: v == null ? null : int.parse(v))),
            ),
            _ChipRow(
              options: [
                (null, copy.defaultLabel),
                ('left', copy.alignLabel('left')),
                ('center', copy.alignLabel('center')),
                ('right', copy.alignLabel('right')),
              ],
              selected: spec.textAlign,
              onChanged: (v) => onChanged(spec.copyWith(textAlign: v)),
            ),
            _SectionTitle(copy.decorative),
            SwitchListTile(
              title: Text(copy.decorative),
              value: spec.decorativeVisible,
              onChanged: (v) => onChanged(spec.copyWith(
                decorative: UiDecorativeSpec(
                  visible: v,
                  style: spec.decorative?.style ?? 'motif',
                ),
              )),
            ),
            _ChipRow(
              options: [
                for (final s in kUiDecorativeStyles)
                  (s, copy.decorativeLabel(s)),
              ],
              selected: spec.decorative?.style ?? 'motif',
              onChanged: (v) => onChanged(spec.copyWith(
                decorative: UiDecorativeSpec(
                  visible: v != 'none',
                  style: v,
                ),
              )),
            ),
            if (chartControls) ...[
              _SectionTitle(copy.chart),
              _SliderRow(
                label: copy.ringThickness,
                value: spec.chart?.ringThickness ?? 12,
                min: 2,
                max: 28,
                onChanged: (v) => onChanged(spec.copyWith(
                  chart: UiChartSpec(
                    ringThickness: v,
                    barHeight: spec.chart?.barHeight,
                    trackOpacity: spec.chart?.trackOpacity,
                  ),
                )),
              ),
              _SliderRow(
                label: copy.barHeight,
                value: spec.chart?.barHeight ?? 18,
                min: 4,
                max: 48,
                onChanged: (v) => onChanged(spec.copyWith(
                  chart: UiChartSpec(
                    ringThickness: spec.chart?.ringThickness,
                    barHeight: v,
                    trackOpacity: spec.chart?.trackOpacity,
                  ),
                )),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            NeoSpacing.s16, NeoSpacing.s16, NeoSpacing.s16, NeoSpacing.s8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _ChipRow extends StatelessWidget {
  final List<(String?, String)> options;
  final String? selected;
  final void Function(String?) onChanged;
  const _ChipRow({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: NeoSpacing.s16),
        child: Wrap(
          spacing: NeoSpacing.s8,
          runSpacing: NeoSpacing.s8,
          children: [
            for (final (value, label) in options)
              ChoiceChip(
                label: Text(label),
                selected: value == selected,
                onSelected: (_) => onChanged(value),
              ),
          ],
        ),
      );
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final void Function(double) onChanged;
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: NeoSpacing.s16),
        child: Row(
          children: [
            SizedBox(width: 110, child: Text(label)),
            Expanded(
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(value.toStringAsFixed(value < 2 ? 2 : 0)),
            ),
          ],
        ),
      );
}

/// Colour picker row (M2 grammar): default + named swatches
/// grouped theme/custom + hex code behind an advanced toggle.
class _ColorRow extends StatefulWidget {
  final String? value;
  final List<(String, String)> swatches;
  final UiColorTokenResolver? resolver;
  final UiStyleEditorCopy copy;
  final void Function(String?) onChanged;
  const _ColorRow({
    required this.value,
    required this.swatches,
    required this.resolver,
    required this.copy,
    required this.onChanged,
  });

  @override
  State<_ColorRow> createState() => _ColorRowState();
}

class _ColorRowState extends State<_ColorRow> {
  final _hexController = TextEditingController();
  bool _showHex = false;
  bool _showCustom = false;

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  Color? _resolve(BuildContext context, String ref) => StyleSpec.empty
      .resolveColor(ref, Theme.of(context).brightness, widget.resolver);

  Widget _swatch(BuildContext context, String ref, String label) {
    final selected = widget.value == ref;
    final colour = _resolve(context, ref) ?? Colors.grey;
    // Check mark colour must read on the swatch itself.
    final checkColour =
        colour.computeLuminance() > 0.25 ? Colors.black : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: () => widget.onChanged(ref),
      child: InkWell(
        onTap: () => widget.onChanged(ref),
        child: SizedBox(
          width: 60,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colour,
                  border: Border.all(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outline,
                    width: selected ? 3 : 1.5,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check, size: 20, color: checkColour)
                    : null,
              ),
              const SizedBox(height: NeoSpacing.s4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(
      BuildContext context, String title, List<(String, String)> swatches) {
    if (swatches.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding:
              const EdgeInsets.only(top: NeoSpacing.s8, bottom: NeoSpacing.s6),
          child: Text(title, style: Theme.of(context).textTheme.labelMedium),
        ),
        Wrap(
          spacing: NeoSpacing.s8,
          runSpacing: NeoSpacing.s8,
          children: [
            for (final (ref, label) in swatches) _swatch(context, ref, label),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Semantic grouping (M2): palette/theme colours first (they
    // follow theme changes), then the curated extra colours.
    final themeSwatches = [
      for (final s in widget.swatches)
        if (s.$1.startsWith('token:')) s,
    ];
    final customSwatches = [
      for (final s in widget.swatches)
        if (!s.$1.startsWith('token:')) s,
    ];
    final valueIsHex = widget.value != null && widget.value!.startsWith('#');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: NeoSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: NeoSpacing.s8,
            runSpacing: NeoSpacing.s8,
            children: [
              ChoiceChip(
                label: Text(widget.copy.defaultLabel),
                selected: widget.value == null,
                onSelected: (_) => widget.onChanged(null),
              ),
            ],
          ),
          _group(context, widget.copy.themeColours, themeSwatches),
          // Custom colours collapse by default: named-swatch rows
          // are tall, and theme colours are the primary choice.
          // Opens automatically when the current value is custom.
          if (customSwatches.isNotEmpty) ...[
            TextButton.icon(
              onPressed: () => setState(() => _showCustom = !_showCustom),
              icon: Icon(
                  _showCustom || customSwatches.any((s) => s.$1 == widget.value)
                      ? Icons.expand_less
                      : Icons.expand_more),
              label: Text(widget.copy.customColours),
            ),
            if (_showCustom || customSwatches.any((s) => s.$1 == widget.value))
              _group(context, widget.copy.customColours, customSwatches),
          ],
          // Hex is advanced-only (M2): collapsed unless the
          // current value already is a custom code.
          TextButton.icon(
            onPressed: () => setState(() => _showHex = !_showHex),
            icon: Icon(
                _showHex || valueIsHex ? Icons.expand_less : Icons.expand_more),
            label: Text(widget.copy.customColourCode),
          ),
          if (_showHex || valueIsHex)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hexController,
                    decoration: InputDecoration(
                      hintText: widget.copy.hexHint,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (text) {
                      final ref = text.trim();
                      if (isValidUiColorRef(ref)) widget.onChanged(ref);
                    },
                  ),
                ),
                const SizedBox(width: NeoSpacing.s8),
                if (valueIsHex)
                  Text(widget.value!,
                      style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
        ],
      ),
    );
  }
}

/// Gradient editor: enable toggle, two+ editable stops
/// (swatch/hex via colour rows), direction chips.
class _GradientEditor extends StatelessWidget {
  final StyleSpec spec;
  final void Function(StyleSpec) onChanged;
  final List<(String, String)> swatches;
  final UiColorTokenResolver? resolver;
  final UiStyleEditorCopy copy;
  const _GradientEditor({
    required this.spec,
    required this.onChanged,
    required this.swatches,
    required this.resolver,
    required this.copy,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = spec.gradient;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: Text(copy.gradient),
          value: gradient != null,
          onChanged: (v) => onChanged(spec.copyWith(
            gradient: v
                ? const UiGradientSpec(['token:sky', 'token:blush'], 'diagonal')
                : null,
            backgroundColor: v ? null : spec.backgroundColor,
          )),
        ),
        if (gradient != null) ...[
          for (var i = 0; i < gradient.stops.length; i++) ...[
            _SectionTitle('${copy.gradient} ${i + 1}'),
            _ColorRow(
              value: gradient.stops[i],
              swatches: swatches,
              resolver: resolver,
              copy: copy,
              onChanged: (ref) {
                if (ref == null) return;
                final stops = [...gradient.stops];
                stops[i] = ref;
                onChanged(spec.copyWith(
                  gradient: UiGradientSpec(stops, gradient.direction),
                ));
              },
            ),
          ],
          if (gradient.stops.length < 4)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: NeoSpacing.s16),
              child: TextButton.icon(
                icon: const Icon(Icons.add),
                label: Text(copy.addStop),
                onPressed: () => onChanged(spec.copyWith(
                  gradient: UiGradientSpec(
                    [...gradient.stops, 'token:sand'],
                    gradient.direction,
                  ),
                )),
              ),
            ),
          _ChipRow(
            options: [
              for (final d in kUiGradientDirections)
                (d, copy.directionLabel(d)),
            ],
            selected: gradient.direction,
            onChanged: (v) => onChanged(spec.copyWith(
              gradient: UiGradientSpec(gradient.stops, v ?? 'vertical'),
            )),
          ),
        ],
      ],
    );
  }
}

// Re-exported for hosts wiring node style read/write.
typedef UiNodeStyleReader = StyleSpec Function(UiNode node);
