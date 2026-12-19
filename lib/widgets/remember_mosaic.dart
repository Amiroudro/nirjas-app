/// "Knowledge Mosaic" — Remember section presentation
/// (Concept C, with Concept A poster typography for key figures).
///
/// Each fact tile becomes an independent visualization component
/// registered in the Dynamic UI Engine (`remember.tile.*` node
/// types, `remember.fact` data binding, `remember.fact.toggleReveal`
/// action). The classic flashcard grid stays registered as
/// `remember.presentation.classic` — a selectable, zero-regression
/// fallback. Mosaic is the default presentation; the choice
/// persists locally.
///
/// Honesty rules (non-negotiable):
/// * A visualization is used only when the fact's own data
///   supports it. Percentages are classified semantically
///   (share-of-total / growth / decline / unclassified): only a
///   true share-of-total 0–100 gets a donut labelled as a share;
///   growth and decline get directional oversized figures, never
///   a share label; unclassified percentages get typographic
///   poster treatment. >100% and ranges never get a fake whole.
/// * Comparisons are drawn only when the source sentence reliably
///   contains both values, same unit, with an explicit period cue
///   ("আগের বছর…", "last year…"). Any doubt → typographic tile.
/// * Question, answer, source sentence and explanation are always
///   preserved; tap reveals answer + source + explanation.
/// * Bengali text always wraps in full; narrow screens and large
///   text scaling fall back to a single column.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/story_layout.dart';
import '../data/strings.dart';
import '../ui_engine/ui_engine.dart';
import 'app_theme.dart';
import 'remember_fact_cards.dart';
import 'remember_style_editor.dart';
import 'ui_style_tokens.dart';

/// Visualization kinds a fact can take in the mosaic.
enum RememberVisualKind {
  donutPercent,
  growthPercent,
  changePercent,
  comparisonBars,
  posterFigure,
  peopleDots,
  dateBadge,
  statement,

  /// P1 additions (available via presentation replacement; the
  /// classifier never defaults to them, so shipped rendering is
  /// unchanged): a labelled magnitude bar for percentages, and
  /// an editorial quote composition for statements/figures.
  progressBar,
  editorialQuote,
}

/// What a percentage actually means. Only [share] may be drawn
/// as a donut / labelled a share of the whole.
enum PercentSemantics { share, growth, decline, unclassified }

/// A reliably extracted two-value comparison from a source
/// sentence. Display strings are the sentence's own words.
class RememberComparison {
  final String currentText;
  final double currentValue;
  final String previousText;
  final double previousValue;

  /// Period cue as written, e.g. 'আগের বছর' / 'last year'.
  final String periodCue;

  const RememberComparison({
    required this.currentText,
    required this.currentValue,
    required this.previousText,
    required this.previousValue,
    required this.periodCue,
  });
}

/// Mapping decision for one fact tile.
class RememberVisualSpec {
  final RememberVisualKind kind;
  final double? percent;
  final PercentSemantics? semantics;
  final RememberComparison? comparison;
  const RememberVisualSpec(this.kind,
      {this.percent, this.semantics, this.comparison});

  /// Full-width mosaic span (comparisons and statements need the
  /// room to stay readable); others pair up.
  bool get fullWidth =>
      kind == RememberVisualKind.comparisonBars ||
      kind == RememberVisualKind.statement ||
      kind == RememberVisualKind.editorialQuote;
}

const _bnDigits = '০১২৩৪৫৬৭৮৯';

String _latinDigits(String s) => s.replaceAllMapped(
      RegExp('[০-৯]'),
      (m) => '${_bnDigits.indexOf(m.group(0)!)}',
    );

double? _firstNumber(String s) {
  final m = RegExp(r'[0-9]+(?:\.[0-9]+)?').firstMatch(_latinDigits(s));
  return m == null ? null : double.tryParse(m.group(0)!);
}

const _units = [
  'বিলিয়ন ডলার',
  'মিলিয়ন ডলার',
  'কোটি টাকা',
  'লাখ টাকা',
  'হাজার টাকা',
  'billion dollars',
  'million dollars',
  'crore taka',
  'lakh taka',
  'বিলিয়ন',
  'মিলিয়ন',
  'কোটি',
  'লাখ',
  'শতাংশ',
  'billion',
  'million',
  'crore',
  'lakh',
  'percent',
  '%',
];

const _periodCues = [
  'আগের বছর',
  'গত বছর',
  'আগের অর্থবছর',
  'গত অর্থবছর',
  'আগের মাসে',
  'গত মাসে',
  'আগের প্রান্তিকে',
  'previous year',
  'last year',
  'year earlier',
  'previous month',
  'last month',
  'previous quarter',
  'last quarter',
];

/// Conservative comparison extraction. Returns non-null only when
/// ALL of these hold:
/// * the source sentence names an explicit earlier period;
/// * it contains exactly two amounts sharing one unit;
/// * one amount equals the tile's answer figure (the current
///   value), the other differs (the earlier value).
/// Anything else returns null and the tile falls back to a
/// typographic presentation — never an invented relationship.
RememberComparison? extractComparison(FactTile tile) {
  final original = tile.original;
  if (original == null || original.isEmpty) return null;
  final lower = original.toLowerCase();
  String? cue;
  for (final c in _periodCues) {
    if (lower.contains(c)) {
      cue = c;
      break;
    }
  }
  if (cue == null) return null;

  final answerNumber = _firstNumber(tile.displayValue);
  if (answerNumber == null) return null;

  // Collect amounts grouped by unit.
  final byUnit = <String, List<(String, double)>>{};
  for (final unit in _units) {
    final pattern = RegExp(
      '([০-৯0-9]+(?:\\.[০-৯0-9]+)?)\\s*${RegExp.escape(unit)}',
      caseSensitive: false,
    );
    for (final m in pattern.allMatches(original)) {
      final value = _firstNumber(m.group(1)!);
      if (value == null || value <= 0) continue;
      byUnit.putIfAbsent(unit, () => []).add((m.group(0)!.trim(), value));
    }
  }

  for (final amounts in byUnit.values) {
    // Dedupe identical values (same figure repeated in sentence).
    final seen = <double>{};
    final unique = [
      for (final a in amounts)
        if (seen.add(a.$2)) a,
    ];
    if (unique.length != 2) continue;
    final current = unique.where((a) => (a.$2 - answerNumber).abs() < 0.001);
    if (current.length != 1) continue;
    final cur = current.first;
    final prev = unique.firstWhere((a) => a.$2 != cur.$2);
    // Sanity: refuse absurd ratios (likely a parsing accident).
    final ratio = cur.$2 / prev.$2;
    if (ratio < 0.01 || ratio > 100) continue;
    return RememberComparison(
      currentText: cur.$1,
      currentValue: cur.$2,
      previousText: prev.$1,
      previousValue: prev.$2,
      periodCue: cue,
    );
  }
  return null;
}

const _shareLabelCues = ['অংশ', 'share'];
const _growthLabelCues = [
  'বেড়েছে',
  'বাড়বে',
  'বৃদ্ধি',
  'প্রবৃদ্ধি',
  'grew',
  'grow',
  'growth',
  'rose',
  'rise',
  'rising',
  'increased',
  'increase',
];
const _declineLabelCues = [
  'কমেছে',
  'কমবে',
  'হ্রাস',
  'fell',
  'fall',
  'falling',
  'declined',
  'decline',
  'declining',
  'dropped',
  'decreased',
  'decrease',
];

bool _containsCue(String text, String cue) {
  // English cues need word boundaries ('fall' ≠ 'fallback',
  // 'rise' ≠ 'arise', 'share' ≠ 'shared'); Bengali cues are
  // substrings (inflections attach to the stem).
  if (RegExp(r'^[a-z ]+$').hasMatch(cue)) {
    return RegExp('\\b${RegExp.escape(cue)}\\b').hasMatch(text);
  }
  return text.contains(cue);
}

Set<PercentSemantics> _cueCategories(String text) {
  final found = <PercentSemantics>{};
  if (_shareLabelCues.any((c) => _containsCue(text, c))) {
    found.add(PercentSemantics.share);
  }
  if (_growthLabelCues.any((c) => _containsCue(text, c))) {
    found.add(PercentSemantics.growth);
  }
  if (_declineLabelCues.any((c) => _containsCue(text, c))) {
    found.add(PercentSemantics.decline);
  }
  return found;
}

/// Semantic classification of a percentage fact. Conservative:
/// any conflict or doubt → [PercentSemantics.unclassified]
/// (typographic treatment, never a donut).
///
/// The label (question) describes this specific fact, so it is
/// trusted first. The source sentence is consulted only when the
/// label is neutral AND the sentence carries a single percentage
/// figure — multi-fact sentences mix other facts' cues (e.g. a
/// tariff tile whose sentence also mentions an export share).
/// "Fell/rose TO x%" and "কমে/বেড়ে x%-এ" are levels, not
/// changes, and stay unclassified.
PercentSemantics classifyPercentSemantics(FactTile tile) {
  final label = tile.label.toLowerCase();
  final labelCats = _cueCategories(label);
  if (labelCats.length == 1) return labelCats.single;
  if (labelCats.length > 1) return PercentSemantics.unclassified;

  final original = tile.original?.toLowerCase() ?? '';
  if (original.isEmpty) return PercentSemantics.unclassified;
  // Distinct percentage figures in the sentence.
  final figures = RegExp(r'[0-9০-৯]+(?:\.[0-9০-৯]+)?\s*(?:%|শতাংশ)')
      .allMatches(original)
      .map((m) => _latinDigits(m.group(0)!).replaceAll(RegExp(r'\s'), ''))
      .toSet();
  if (figures.length != 1) return PercentSemantics.unclassified;
  // Level, not change: "fell to 54%", "কমে ৫৪%-এ নেমেছে".
  if (RegExp(r'\b(?:fell|rose|dropped|declined|increased|grew)\s+to\b')
          .hasMatch(original) ||
      RegExp(r'(?:কমে|বেড়ে)\s*[0-9০-৯]').hasMatch(original)) {
    return PercentSemantics.unclassified;
  }
  final cats = _cueCategories(original);
  if (RegExp(r'[0-9]+(?:\.[0-9]+)?\s*%\s+of\b').hasMatch(original)) {
    cats.add(PercentSemantics.share);
  }
  if (cats.length == 1) return cats.single;
  return PercentSemantics.unclassified;
}

/// Maps one fact tile to its visualization. Pure and testable.
RememberVisualSpec classifyRememberVisual(FactTile tile) {
  final comparison = extractComparison(tile);
  if (comparison != null) {
    return RememberVisualSpec(RememberVisualKind.comparisonBars,
        semantics: rememberFactType(tile) == RememberFactType.percent
            ? classifyPercentSemantics(tile)
            : null,
        comparison: comparison);
  }
  final type = rememberFactType(tile);
  final value = tile.displayValue.trim();
  if (type == RememberFactType.percent) {
    final pct = _firstNumber(value);
    final isRange = RegExp(r'[0-9০-৯]\s*[–—-]\s*[0-9০-৯]').hasMatch(value);
    final semantics = classifyPercentSemantics(tile);
    if (pct == null || isRange) {
      return RememberVisualSpec(RememberVisualKind.posterFigure,
          semantics: semantics);
    }
    return switch (semantics) {
      PercentSemantics.share => (pct >= 0 && pct <= 100)
          ? RememberVisualSpec(RememberVisualKind.donutPercent,
              percent: pct, semantics: semantics)
          : RememberVisualSpec(RememberVisualKind.posterFigure,
              semantics: semantics),
      PercentSemantics.growth => RememberVisualSpec(
          RememberVisualKind.growthPercent,
          percent: pct,
          semantics: semantics),
      PercentSemantics.decline => RememberVisualSpec(
          RememberVisualKind.changePercent,
          percent: pct,
          semantics: semantics),
      PercentSemantics.unclassified => RememberVisualSpec(
          RememberVisualKind.posterFigure,
          semantics: semantics),
    };
  }
  if (type == RememberFactType.date) {
    return const RememberVisualSpec(RememberVisualKind.dateBadge);
  }
  if (!tile.isNumeric) {
    return const RememberVisualSpec(RememberVisualKind.statement);
  }
  if (type == RememberFactType.people) {
    return const RememberVisualSpec(RememberVisualKind.peopleDots);
  }
  return const RememberVisualSpec(RememberVisualKind.posterFigure);
}

/// Node type for a visual kind (engine registry key).
String rememberTileType(RememberVisualKind kind) => switch (kind) {
      RememberVisualKind.donutPercent => 'remember.tile.donutPercent',
      RememberVisualKind.growthPercent => 'remember.tile.growthPercent',
      RememberVisualKind.changePercent => 'remember.tile.changePercent',
      RememberVisualKind.comparisonBars => 'remember.tile.comparisonBars',
      RememberVisualKind.posterFigure => 'remember.tile.posterFigure',
      RememberVisualKind.peopleDots => 'remember.tile.peopleDots',
      RememberVisualKind.dateBadge => 'remember.tile.dateBadge',
      RememberVisualKind.statement => 'remember.tile.statement',
      RememberVisualKind.progressBar => 'remember.tile.progressBar',
      RememberVisualKind.editorialQuote => 'remember.tile.editorialQuote',
    };

/// Inverse of [rememberTileType]; null for unknown types.
RememberVisualKind? rememberKindForType(String type) {
  for (final kind in RememberVisualKind.values) {
    if (rememberTileType(kind) == type) return kind;
  }
  return null;
}

/// Presentations a fact may be replaced with (P1), semantics
/// guard included: a growth/decline rate can never become a
/// share donut, a comparison keeps its bars or falls back to
/// the figure poster, and so on. The first entry is the
/// classifier's own choice. Replacement swaps only the visual
/// node type — data binding, actions and fact data are intact.
List<RememberVisualKind> supportedPresentationsFor(RememberVisualSpec spec) {
  return switch (spec.kind) {
    RememberVisualKind.donutPercent => const [
        RememberVisualKind.donutPercent,
        RememberVisualKind.progressBar,
        RememberVisualKind.posterFigure,
      ],
    RememberVisualKind.growthPercent => const [
        RememberVisualKind.growthPercent,
        RememberVisualKind.progressBar,
        RememberVisualKind.posterFigure,
      ],
    RememberVisualKind.changePercent => const [
        RememberVisualKind.changePercent,
        RememberVisualKind.progressBar,
        RememberVisualKind.posterFigure,
      ],
    RememberVisualKind.comparisonBars => const [
        RememberVisualKind.comparisonBars,
        RememberVisualKind.posterFigure,
      ],
    RememberVisualKind.peopleDots => const [
        RememberVisualKind.peopleDots,
        RememberVisualKind.posterFigure,
      ],
    RememberVisualKind.dateBadge => const [
        RememberVisualKind.dateBadge,
        RememberVisualKind.posterFigure,
        RememberVisualKind.editorialQuote,
      ],
    RememberVisualKind.posterFigure => const [
        RememberVisualKind.posterFigure,
        RememberVisualKind.editorialQuote,
      ],
    RememberVisualKind.statement => const [
        RememberVisualKind.statement,
        RememberVisualKind.editorialQuote,
      ],
    RememberVisualKind.progressBar => const [
        RememberVisualKind.progressBar,
        RememberVisualKind.posterFigure,
      ],
    RememberVisualKind.editorialQuote => const [
        RememberVisualKind.editorialQuote,
        RememberVisualKind.statement,
      ],
  };
}

/// Display label for a visualization kind (editor).
String rememberKindLabel(RememberVisualKind kind, String lang) {
  final bn = lang == 'bn';
  return switch (kind) {
    RememberVisualKind.donutPercent => bn ? 'ডোনাট' : 'Donut',
    RememberVisualKind.growthPercent => bn ? 'বৃদ্ধি' : 'Growth',
    RememberVisualKind.changePercent => bn ? 'হ্রাস' : 'Decline',
    RememberVisualKind.comparisonBars => bn ? 'তুলনা' : 'Comparison',
    RememberVisualKind.posterFigure => bn ? 'বড় সংখ্যা' : 'Poster figure',
    RememberVisualKind.peopleDots => bn ? 'মানুষ' : 'People',
    RememberVisualKind.dateBadge => bn ? 'তারিখ' : 'Date badge',
    RememberVisualKind.statement => bn ? 'বক্তব্য' : 'Statement',
    RememberVisualKind.progressBar => bn ? 'বার' : 'Progress bar',
    RememberVisualKind.editorialQuote => bn ? 'উদ্ধৃতি' : 'Editorial quote',
  };
}

/// Display lines for a revealed tile (P1 refinement): the
/// complete original source sentence is always preserved; the
/// explanation line is shown only when it adds information
/// beyond that sentence. When the explanation merely repeats
/// part of the source (the common derivation), showing both
/// was repetitive — display-layer dedup only, data untouched.
({String? source, String? explanation}) rememberDisplayLines(FactTile tile) {
  final source = tile.original?.trim();
  final explanation = tile.explanation?.trim();
  final hasSource = source != null && source.isNotEmpty;
  final hasExplanation = explanation != null && explanation.isNotEmpty;
  if (!hasSource) {
    return (source: null, explanation: hasExplanation ? explanation : null);
  }
  if (!hasExplanation) return (source: source, explanation: null);

  String normalize(String t) => t
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[।.!?]+$'), '')
      .trim();
  final nSource = normalize(source);
  final nExplanation = normalize(explanation);
  if (nSource.contains(nExplanation) || nExplanation.contains(nSource)) {
    return (source: source, explanation: null);
  }
  // Long shared prefix: explanation restates the sentence start.
  var shared = 0;
  final limit = nSource.length < nExplanation.length
      ? nSource.length
      : nExplanation.length;
  while (shared < limit && nSource[shared] == nExplanation[shared]) {
    shared++;
  }
  if (shared > 24 && shared / nExplanation.length > 0.6) {
    return (source: source, explanation: null);
  }
  return (source: source, explanation: explanation);
}

/// Remember section: mosaic (default) or classic cards, rendered
/// through the Dynamic UI Engine. Presentation choice persists.
///
/// P1: per-kind style overrides and presentation replacements
/// come from the profile's `remember` screen (scoped to this
/// section only) and apply live through the profile controller.
/// Default profile = no overrides = shipped rendering.
class RememberSection extends StatefulWidget {
  final List<FactTile> tiles;
  final String lang;

  /// Hide the presentation chips + customize entry (editor
  /// preview, screenshots).
  final bool showChrome;

  /// Start with every tile revealed (editor preview).
  final bool initiallyRevealed;

  /// Profile controller override for tests; defaults to shared.
  final UiProfileController? uiController;

  /// Customize-chip destination override (P3 M4): story detail
  /// deep-links to the Visual Builder's Remember page. Null =
  /// the standalone Remember style editor (editor previews).
  final VoidCallback? onCustomize;

  const RememberSection({
    super.key,
    required this.tiles,
    required this.lang,
    this.showChrome = true,
    this.initiallyRevealed = false,
    this.uiController,
    this.onCustomize,
  });

  static const String presentationKey = 'remember_presentation';

  @override
  State<RememberSection> createState() => _RememberSectionState();
}

class _RememberSectionState extends State<RememberSection> {
  bool _mosaic = true;
  bool _chipTapped = false;
  final Set<int> _revealed = {};

  UiProfileController get _controller =>
      widget.uiController ?? UiProfileController.shared;

  String get _tilesKey =>
      widget.tiles.map((t) => '${t.label}|${t.displayValue}').join('~');

  void _resetRevealed() {
    _revealed.clear();
    if (widget.initiallyRevealed) {
      _revealed.addAll(List.generate(widget.tiles.length, (i) => i));
    }
  }

  @override
  void initState() {
    super.initState();
    _resetRevealed();
    _controller.ensureLoaded();
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getString(RememberSection.presentationKey);
      if (mounted && saved == 'classic') {
        setState(() => _mosaic = false);
      }
    }).catchError((_) {});
  }

  @override
  void didUpdateWidget(RememberSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey =
        oldWidget.tiles.map((t) => '${t.label}|${t.displayValue}').join('~');
    if (oldKey != _tilesKey) _resetRevealed();
  }

  Future<void> _setMosaic(bool mosaic) async {
    setState(() {
      _mosaic = mosaic;
      _chipTapped = true;
    });
    // Write the rollback-mirror pref immediately so the tap is
    // never lost behind a slow profile load. The profile write
    // still waits for load, so a startup tap cannot fork from
    // the default and then be overwritten by the loaded profile;
    // it runs after load and therefore wins over any appearance
    // the load fires.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          RememberSection.presentationKey, mosaic ? 'mosaic' : 'classic');
    } catch (_) {
      // Choice still applies for this session.
    }
    await _controller.ensureLoaded();
    if (!mounted) return;
    _controller.updateAppearanceField(
        rememberPresentation: mosaic ? 'mosaic' : 'classic');
  }

  /// Effective presentation: the active profile's snapshot wins
  /// once profiles are loaded; before that (or in engine-only
  /// tests) the persisted pref / local choice applies.
  bool get _effectiveMosaic {
    // A candidate/preview controller carries its profile before
    // load completes; its explicit snapshot wins over the saved
    // pref (preview must show the candidate, not current choice).
    final saved = _controller.appearance.rememberPresentation;
    if (saved != null) return saved != 'classic';
    if (_controller.loaded) {
      // Loaded profile with no snapshot = shipped default,
      // unless this section's own chip was just tapped in a
      // context where the controller has no host wiring yet
      // (appearance write is then a no-op fork guard) — the
      // local state covers that session choice.
      // Default active + no snapshot: a pre-migration saved
      // Classic pref still applies until the reader taps a
      // chip (which forks) or activates another profile.
      if (_controller.isDefault && !_chipTapped) return _mosaic;
      return true;
    }
    return _mosaic;
  }

  /// The profile node carrying this kind's style/replacement.
  UiNode? _kindNode(RememberVisualKind kind) => _controller
      .screen('remember')
      ?.root
      .findById(rememberKindNodeId(kind.name));

  @override
  Widget build(BuildContext context) {
    final bn = widget.lang == 'bn';
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showChrome) ...[
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                _PresentationChip(
                  label: bn ? 'মোজাইক' : 'Mosaic',
                  selected: _effectiveMosaic,
                  onTap: () => _setMosaic(true),
                ),
                _PresentationChip(
                  label: bn ? 'কার্ড' : 'Cards',
                  selected: !_effectiveMosaic,
                  onTap: () => _setMosaic(false),
                ),
                _PresentationChip(
                  label: bn ? 'রূপ বদলান' : 'Customize',
                  selected: false,
                  onTap: widget.onCustomize ??
                      () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RememberStyleEditorScreen(
                                tiles: widget.tiles,
                                lang: widget.lang,
                                controller: _controller,
                              ),
                            ),
                          ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final singleColumn = largeText || constraints.maxWidth < 340;
              final root = _buildNodeTree(singleColumn: singleColumn);
              final renderer = UiRenderer(_registries());
              return UiStyleScope(
                colorResolver: nirjasColorToken,
                child: renderer.render(context, root),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Layout as engine nodes: presentation → rows → tiles. Each
  /// tile node carries its fact index as a data binding and the
  /// reveal action binding, so tiles are replaceable components,
  /// not hardcoded widgets. Per-kind style + presentation
  /// replacement merge in from the profile `remember` screen;
  /// a replacement type is honoured only when the semantics
  /// guard allows it for this fact.
  UiNode _buildNodeTree({required bool singleColumn}) {
    final rootStyle = _controller.screen('remember')?.root.style ?? const {};
    if (!_effectiveMosaic) {
      return UiNode(
        id: 'remember.presentation',
        type: 'remember.presentation.classic',
        style: rootStyle,
        dataBinding: const UiDataBinding('remember.facts'),
      );
    }
    final specs = [for (final t in widget.tiles) classifyRememberVisual(t)];
    UiNode tileNode(int i) {
      final spec = specs[i];
      final kindNode = _kindNode(spec.kind);
      var type = rememberTileType(spec.kind);
      final overrideKind =
          kindNode == null ? null : rememberKindForType(kindNode.type);
      if (overrideKind != null &&
          supportedPresentationsFor(spec).contains(overrideKind)) {
        type = kindNode!.type;
      }
      return UiNode(
        id: 'remember.tile.$i',
        type: type,
        props: {'index': i, 'kind': spec.kind.name},
        style: kindNode?.style ?? const {},
        dataBinding: UiDataBinding('remember.fact', {'index': i}),
        actions: const {
          'tap': UiActionBinding('remember.fact.toggleReveal'),
        },
      );
    }

    bool fullWidth(int i) {
      final kindNode = _kindNode(specs[i].kind);
      final overrideKind =
          kindNode == null ? null : rememberKindForType(kindNode.type);
      final displayKind = (overrideKind != null &&
              supportedPresentationsFor(specs[i]).contains(overrideKind))
          ? overrideKind
          : specs[i].kind;
      return displayKind == RememberVisualKind.comparisonBars ||
          displayKind == RememberVisualKind.statement ||
          displayKind == RememberVisualKind.editorialQuote;
    }

    final rows = <List<int>>[];
    var i = 0;
    while (i < widget.tiles.length) {
      if (singleColumn || fullWidth(i)) {
        rows.add([i]);
        i++;
      } else if (i + 1 < widget.tiles.length && !fullWidth(i + 1)) {
        rows.add([i, i + 1]);
        i += 2;
      } else {
        rows.add([i]);
        i++;
      }
    }

    return UiNode(
      id: 'remember.presentation',
      type: 'remember.presentation.mosaic',
      style: rootStyle,
      dataBinding: const UiDataBinding('remember.facts'),
      children: [
        for (var r = 0; r < rows.length; r++)
          UiNode(
            id: 'remember.row.$r',
            type: UiTypes.row,
            props: const {'crossAxisAlignment': 'start'},
            children: [for (final idx in rows[r]) tileNode(idx)],
          ),
      ],
    );
  }

  UiEngineRegistries _registries() {
    final registries = UiEngineRegistries();
    registries.data.registerAll({
      'remember.facts': (_, __) => widget.tiles,
      'remember.fact': (_, binding) {
        final index = (binding.params['index'] as num?)?.toInt() ?? -1;
        return (index >= 0 && index < widget.tiles.length)
            ? widget.tiles[index]
            : null;
      },
    });
    registries.actions.register('remember.fact.toggleReveal', (_, params) {
      final index = (params['index'] as num?)?.toInt();
      if (index == null) return;
      setState(() {
        if (!_revealed.remove(index)) _revealed.add(index);
      });
    });

    Widget tile(BuildContext context, UiRenderContext ctx) {
      final index = (ctx.node.props['index'] as num?)?.toInt() ?? 0;
      final fact = ctx.data as FactTile? ?? widget.tiles[index];
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: _MosaicTile(
          tile: fact,
          spec: classifyRememberVisual(fact),
          displayKind: rememberKindForType(ctx.node.type) ??
              RememberVisualKind.statement,
          style: ctx.style,
          lang: widget.lang,
          revealed: _revealed.contains(index),
          onTap: () => ctx.dispatch('tap', {'index': index}),
        ),
      );
    }

    registries.components.registerAll({
      'remember.presentation.classic': (context, ctx) =>
          RememberFactCards(tiles: widget.tiles, lang: widget.lang),
      'remember.presentation.mosaic': (context, ctx) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in ctx.node.children) ctx.renderChild(row),
            ],
          ),
    });
    // Tiles consume their StyleSpec themselves (border, shadow,
    // chart colours, motif) — renderer wrapper must not reapply.
    for (final kind in RememberVisualKind.values) {
      registries.components
          .register(rememberTileType(kind), tile, consumesStyle: true);
    }
    return registries;
  }
}

class _PresentationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PresentationChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints:
              const BoxConstraints(minHeight: 48), // M2 a11y target (was 40)
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12, vertical: AppSpacing.s8),
          decoration: BoxDecoration(
            color: selected ? accent : Colors.transparent,
            border: Border.all(color: accent, width: 1.5),
          ),
          child: Text(
            label,
            style: AppType.label.copyWith(
              color: selected
                  ? AppColors.onAccentFor(brightness)
                  : AppColors.inkFor(brightness),
            ),
          ),
        ),
      ),
    );
  }
}

/// One mosaic tile. Unrevealed: question poster with a geometric
/// motif for its kind. Revealed: the visualization itself, then
/// source sentence and (non-repetitive) explanation. Text always
/// wraps in full.
///
/// P1: [displayKind] may differ from the classified kind
/// (presentation replacement); [style] carries the per-kind
/// StyleSpec overrides. Empty style = shipped rendering exactly.
class _MosaicTile extends StatelessWidget {
  final FactTile tile;
  final RememberVisualSpec spec;
  final RememberVisualKind displayKind;
  final StyleSpec style;
  final String lang;
  final bool revealed;
  final VoidCallback onTap;

  const _MosaicTile({
    required this.tile,
    required this.spec,
    required this.displayKind,
    this.style = StyleSpec.empty,
    required this.lang,
    required this.revealed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bn = lang == 'bn';
    final brightness = Theme.of(context).brightness;
    final resolver = UiStyleScope.resolverOf(context);
    final ink =
        style.text(brightness, resolver) ?? AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final type = rememberFactType(tile);
    // Accent/chart colour: user override wins, else the
    // (dark-harmonized) fact-type colour.
    final color = style.chartPrimary(brightness, resolver) ??
        rememberFactColor(type, brightness);
    final question = tile.label.trim();
    final hint = revealed
        ? (bn ? 'ট্যাপ করে লুকান' : 'Tap to hide')
        : (bn ? 'ট্যাপ করে উত্তর দেখুন' : 'Tap to reveal answer');
    final lines = rememberDisplayLines(tile);

    final bg = style.background(brightness, resolver) ??
        AppColors.surfaceFor(brightness);
    final gradient = style.linearGradient(brightness, resolver);
    final borderSpec = style.border;
    final borderColor =
        style.resolveColor(borderSpec?.color, brightness, resolver) ?? color;
    final shadowSpec = style.shadow;
    final radius = style.borderRadius ?? BorderRadius.zero;
    final padding =
        style.paddingInsets ?? const EdgeInsets.all(AppSpacing.cardPadding);

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (question.isNotEmpty)
          Text(
            storyDigits(question, lang),
            style: AppType.title.copyWith(
              color: ink,
              fontFamily: style.fontFamily,
              fontFamilyFallback:
                  style.fontFamily == null ? null : const ['NotoSansBengali'],
              fontWeight: style.fontWeightValue,
            ),
            textAlign: style.textAlignValue,
          ),
        const SizedBox(height: AppSpacing.s8),
        if (revealed) ...[
          _visual(context, color, ink),
          if (lines.source != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              storyDigits(lines.source!, lang),
              style: AppType.caption.copyWith(color: secondary),
            ),
          ],
          if (lines.explanation != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              storyDigits(lines.explanation!, lang),
              style: AppType.caption.copyWith(color: secondary),
            ),
          ],
        ],
        // Text economy (M4): the hint row shows only while the
        // answer is hidden, where it teaches the gesture. Once
        // revealed it repeated on every tile and stretched the
        // mosaic; the semantics label still carries the hint.
        if (!revealed) ...[
          const SizedBox(height: AppSpacing.s8),
          Row(
            children: [
              Icon(
                Icons.touch_app_outlined,
                size: AppIconSizes.inline,
                color: secondary,
              ),
              const SizedBox(width: AppSpacing.s4),
              Expanded(
                child: Text(
                  hint,
                  style: AppType.caption.copyWith(color: secondary),
                ),
              ),
            ],
          ),
        ],
      ],
    );
    if (style.fontScale != null && style.fontScale != 1) {
      content = MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: UiScaledTextScaler(
              MediaQuery.textScalerOf(context), style.fontScale!),
        ),
        child: content,
      );
    }

    Widget tileWidget = Material(
      color: gradient == null ? bg : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 96),
          decoration: BoxDecoration(
            // Fill is required: without it the opaque hard
            // shadow paints through the whole tile interior
            // and swallows the ink text.
            color: gradient == null ? bg : null,
            gradient: gradient,
            borderRadius: radius,
            border: borderSpec?.style == 'none'
                ? null
                : Border.all(
                    color: borderColor,
                    width: borderSpec?.width ?? 2,
                  ),
            boxShadow: shadowSpec?.enabled == false
                ? null
                : [
                    BoxShadow(
                      color: style.resolveColor(
                              shadowSpec?.color, brightness, resolver) ??
                          AppColors.shadowColorFor(brightness),
                      offset: Offset(
                        shadowSpec?.offsetX ?? 3,
                        shadowSpec?.offsetY ?? 3,
                      ),
                      blurRadius: shadowSpec?.blur ?? 0,
                    ),
                  ],
          ),
          child: Stack(
            children: [
              if (style.decorativeVisible)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MotifPainter(
                      displayKind,
                      color,
                      style.decorative?.style ?? 'motif',
                    ),
                  ),
                ),
              Padding(padding: padding, child: content),
            ],
          ),
        ),
      ),
    );
    if (style.opacity != null) {
      tileWidget = Opacity(opacity: style.opacity!, child: tileWidget);
    }
    if (style.marginInsets != null) {
      tileWidget = Padding(padding: style.marginInsets!, child: tileWidget);
    }
    return Semantics(
      button: true,
      label: [
        if (question.isNotEmpty) storyDigits(question, lang),
        hint,
        if (revealed) storyDigits(tile.displayValue, lang),
      ].join('. '),
      onTap: onTap,
      child: tileWidget,
    );
  }

  /// Oversized poster figure, sized to the tile so the number
  /// token never breaks mid-figure in half-width tiles or at
  /// large text scaling.
  Widget _figureText(String value, Color color) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final size = (constraints.maxWidth / 4.2 / scale).clamp(24.0, 40.0);
        return Text(
          value,
          style: AppType.display.copyWith(
            color: color,
            fontSize: size,
            height: 1.05,
            fontFamily: style.fontFamily,
            fontFamilyFallback:
                style.fontFamily == null ? null : const ['NotoSansBengali'],
            fontWeight: style.fontWeightValue,
          ),
          textAlign: style.textAlignValue,
        );
      },
    );
  }

  Widget _visual(BuildContext context, Color color, Color ink) {
    final bn = lang == 'bn';
    final brightness = Theme.of(context).brightness;
    final resolver = UiStyleScope.resolverOf(context);
    final secondaryChart = style.chartSecondary(brightness, resolver) ??
        color.withValues(alpha: 0.35);
    final value = storyDigits(tile.displayValue, lang);
    return switch (displayKind) {
      RememberVisualKind.donutPercent => LayoutBuilder(
          builder: (context, constraints) {
            final donut = SizedBox(
              width: 96,
              height: 96,
              child: CustomPaint(
                painter: _DonutPainter(
                  (spec.percent ?? 0) / 100,
                  color,
                  ringThickness: style.chart?.ringThickness ?? 12,
                  trackOpacity: style.chart?.trackOpacity ?? 0.18,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        textAlign: TextAlign.center,
                        style: AppType.title.copyWith(
                            color: color, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
            );
            final label = Text(
              bn ? 'মোটের এই অংশ' : 'Share of the whole',
              style: AppType.body.copyWith(color: ink),
            );
            // Half-width tiles: side-by-side squeezes the Bengali
            // label into one word per line — stack instead.
            if (constraints.maxWidth < 230) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  donut,
                  const SizedBox(height: AppSpacing.s8),
                  label,
                ],
              );
            }
            return Row(
              children: [
                donut,
                const SizedBox(width: AppSpacing.s12),
                Expanded(child: label),
              ],
            );
          },
        ),
      // Directional oversized figure for growth / decline rates.
      // Never a donut, never labelled a share of the whole.
      RememberVisualKind.growthPercent ||
      RememberVisualKind.changePercent =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  displayKind == RememberVisualKind.growthPercent
                      ? Icons.trending_up
                      : Icons.trending_down,
                  size: 28,
                  color: color,
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  displayKind == RememberVisualKind.growthPercent
                      ? (bn ? 'বৃদ্ধি' : 'Growth')
                      : (bn ? 'হ্রাস' : 'Decline'),
                  style: AppType.bodyStrong.copyWith(color: ink),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            _figureText(value, color),
          ],
        ),
      // Labelled magnitude bar (P1). The label carries the
      // semantics — share/growth/decline — so the bar never
      // implies a whole that the data does not support.
      RememberVisualKind.progressBar => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    switch (spec.semantics) {
                      PercentSemantics.share =>
                        bn ? 'মোটের এই অংশ' : 'Share of the whole',
                      PercentSemantics.growth => bn ? 'বৃদ্ধি' : 'Growth',
                      PercentSemantics.decline => bn ? 'হ্রাস' : 'Decline',
                      _ => bn ? 'শতাংশ' : 'Percent',
                    },
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                ),
                Text(
                  value,
                  style: AppType.title
                      .copyWith(color: color, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Container(
              height: style.chart?.barHeight ?? 18,
              color: color.withValues(alpha: style.chart?.trackOpacity ?? 0.18),
              child: FractionallySizedBox(
                widthFactor: ((spec.percent ?? 0) / 100).clamp(0.02, 1),
                alignment: Alignment.centerLeft,
                child: Container(color: color),
              ),
            ),
          ],
        ),
      RememberVisualKind.comparisonBars => _ComparisonBars(
          comparison: spec.comparison!,
          lang: lang,
          color: color,
          secondaryColor: secondaryChart,
          ink: ink,
          barHeight: style.chart?.barHeight ?? 18,
        ),
      RememberVisualKind.dateBadge => LayoutBuilder(
          builder: (context, constraints) {
            final badge = Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 3),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(AppSpacing.s8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: AppType.bodyStrong.copyWith(color: color),
                ),
              ),
            );
            final label = Text(
              bn ? 'তারিখটি মনে রাখুন' : 'Remember this date',
              style: AppType.body.copyWith(color: ink),
            );
            if (constraints.maxWidth < 230) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  badge,
                  const SizedBox(height: AppSpacing.s8),
                  label,
                ],
              );
            }
            return Row(
              children: [
                badge,
                const SizedBox(width: AppSpacing.s12),
                Expanded(child: label),
              ],
            );
          },
        ),
      // Poster typography (Concept A): the figure IS the graphic.
      RememberVisualKind.posterFigure ||
      RememberVisualKind.peopleDots =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 48, height: 6, color: color),
            const SizedBox(height: AppSpacing.s8),
            _figureText(value, color),
          ],
        ),
      RememberVisualKind.statement => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 6, height: 64, color: color),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Text(
                value,
                style: AppType.headline.copyWith(
                  color: ink,
                  fontFamily: style.fontFamily,
                  fontFamilyFallback: style.fontFamily == null
                      ? null
                      : const ['NotoSansBengali'],
                  fontWeight: style.fontWeightValue,
                ),
                textAlign: style.textAlignValue,
              ),
            ),
          ],
        ),
      // Editorial quote composition (P1): oversized quote mark,
      // statement as magazine pull-quote.
      RememberVisualKind.editorialQuote => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '“',
              style: AppType.display.copyWith(
                color: color,
                fontSize: 56,
                height: 0.9,
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    value,
                    style: AppType.headline.copyWith(
                      color: ink,
                      fontFamily: style.fontFamily,
                      fontFamilyFallback: style.fontFamily == null
                          ? null
                          : const ['NotoSansBengali'],
                      fontWeight: style.fontWeightValue,
                    ),
                    textAlign: style.textAlignValue,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Container(width: 48, height: 4, color: color),
                ],
              ),
            ),
          ],
        ),
    };
  }
}

class _ComparisonBars extends StatelessWidget {
  final RememberComparison comparison;
  final String lang;
  final Color color;
  final Color secondaryColor;
  final Color ink;
  final double barHeight;
  const _ComparisonBars({
    required this.comparison,
    required this.lang,
    required this.color,
    required this.secondaryColor,
    required this.ink,
    this.barHeight = 18,
  });

  @override
  Widget build(BuildContext context) {
    final bn = lang == 'bn';
    final maxValue = comparison.currentValue > comparison.previousValue
        ? comparison.currentValue
        : comparison.previousValue;
    Widget bar(String label, String text, double value, Color fill) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ${storyDigits(text, lang)}',
            style: AppType.bodyStrong.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          FractionallySizedBox(
            widthFactor: (value / maxValue).clamp(0.04, 1),
            alignment: Alignment.centerLeft,
            child: Container(height: barHeight, color: fill),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar(bn ? 'এখন' : 'Now', comparison.currentText, comparison.currentValue,
            color),
        const SizedBox(height: AppSpacing.s12),
        bar(
          storyDigits(comparison.periodCue, lang),
          comparison.previousText,
          comparison.previousValue,
          secondaryColor,
        ),
      ],
    );
  }
}

/// Donut arc for a true share-of-whole percentage.
class _DonutPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final double ringThickness;
  final double trackOpacity;
  const _DonutPainter(
    this.fraction,
    this.color, {
    this.ringThickness = 12,
    this.trackOpacity = 0.18,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringThickness
      ..color = color.withValues(alpha: trackOpacity);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringThickness
      ..strokeCap = StrokeCap.butt
      ..color = color;
    final inset = rect.deflate(ringThickness / 2 + 2);
    canvas.drawArc(inset, 0, 6.283185307179586, false, track);
    canvas.drawArc(
        inset, -1.5707963267948966, 6.283185307179586 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.ringThickness != ringThickness ||
      old.trackOpacity != trackOpacity;
}

/// Subtle geometric motif per kind, behind the text. Decoration
/// only — never carries data, never reduces readability.
/// Style variants (P1): `motif` (per-kind geometry), `dots`
/// (dot grid), `lines` (diagonal rules); visibility is the
/// caller's StyleSpec decision.
class _MotifPainter extends CustomPainter {
  final RememberVisualKind kind;
  final Color color;
  final String decorativeStyle;
  const _MotifPainter(this.kind, this.color, [this.decorativeStyle = 'motif']);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.10);
    if (decorativeStyle == 'dots') {
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 5; c++) {
          canvas.drawCircle(
            Offset(size.width - 76 + c * 16, 20 + r * 16),
            4,
            paint,
          );
        }
      }
      return;
    }
    if (decorativeStyle == 'lines') {
      final line = Paint()
        ..color = color.withValues(alpha: 0.12)
        ..strokeWidth = 3;
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(
          Offset(size.width - 84 + i * 22, size.height),
          Offset(size.width - 44 + i * 22, 0),
          line,
        );
      }
      return;
    }
    switch (kind) {
      case RememberVisualKind.donutPercent:
      case RememberVisualKind.dateBadge:
        canvas.drawCircle(Offset(size.width - 24, 24), 44, paint);
      case RememberVisualKind.growthPercent:
        final path = Path()
          ..moveTo(size.width - 76, 64)
          ..lineTo(size.width - 44, 34)
          ..lineTo(size.width - 16, 14)
          ..lineTo(size.width - 16, 64)
          ..close();
        canvas.drawPath(path, paint);
      case RememberVisualKind.changePercent:
        final path = Path()
          ..moveTo(size.width - 76, 14)
          ..lineTo(size.width - 44, 44)
          ..lineTo(size.width - 16, 64)
          ..lineTo(size.width - 16, 14)
          ..close();
        canvas.drawPath(path, paint);
      case RememberVisualKind.comparisonBars:
      case RememberVisualKind.progressBar:
        for (var i = 0; i < 3; i++) {
          canvas.drawRect(
            Rect.fromLTWH(size.width - 70 + i * 22, size.height - 34 - i * 14,
                14, 34.0 + i * 14),
            paint,
          );
        }
      case RememberVisualKind.peopleDots:
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 5; c++) {
            canvas.drawCircle(
              Offset(size.width - 76 + c * 16, 20 + r * 16),
              4,
              paint,
            );
          }
        }
      case RememberVisualKind.posterFigure:
        final path = Path()
          ..moveTo(size.width, 0)
          ..lineTo(size.width - 72, 0)
          ..lineTo(size.width, 72)
          ..close();
        canvas.drawPath(path, paint);
      case RememberVisualKind.statement:
      case RememberVisualKind.editorialQuote:
        canvas.drawRect(
            Rect.fromLTWH(size.width - 18, 0, 18, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_MotifPainter old) =>
      old.kind != kind ||
      old.color != color ||
      old.decorativeStyle != decorativeStyle;
}
