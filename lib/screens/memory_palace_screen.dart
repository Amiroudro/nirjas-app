/// Bangla Memory Palace (Memory Tricks, 2026-11-27).
///
/// Phase 3 (2026-11-27, Group 6): rebuilt on the guide §7
/// components only — [NirjasBlock] palace cards, [NirjasAccordion]
/// spot rows (§8: spots collapse, at most 5 shown before a
/// "show more" row), [NirjasButton] for the recall actions. No
/// hard-coded colour, radius, shadow or font size; no italics or
/// underlines on Bangla; numerals follow the UI language (§5, §13.5:
/// the old `10/10` Latin counts in Bengali UI are now Bengali
/// digits). Public API unchanged: [MemoryPalaceScreen(state)] and
/// [palaceSpotKey].
///
/// Three fixed-order walks — a village home, a haor, a Dhaka street —
/// Bangla-first (English only where the exam itself uses it). Each spot
/// pins one verified fact from the bundled editions; a spot with no
/// verified fact stays empty and says so — never an invented fact.
///
/// The walk is a simple schematic: a winding path drawn with
/// [CustomPainter] plus numbered spots in walk order. Tap a spot to see
/// its fact. "Walk the palace" is a recall mode: each spot in order asks
/// for its fact, then shows what was missed. A missed spot returns
/// through the adaptive review loop via [AppState.recordReviewAnswer]
/// (kind 'recall', 1/7/30-day ladder) — read-only reuse, no AppState
/// edit. A correct recall advances the same ladder.
///
/// Screens take [AppState] in the constructor so wiring is one insertion.
/// UI copy lives in the small [_copy] map below ('bn' / 'en', keyed off
/// `state.lang`); the palace itself is Bangla-first by design.
library;

import 'package:flutter/material.dart';

import '../data/memory_palace.dart';
import '../data/strings.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

const Map<String, Map<String, String>> _copy = {
  'bn': {
    'title': 'স্মৃতির প্রাসাদ',
    'subtitle':
        'চেনা জায়গায় হেঁটে মনে রাখুন। গ্রামের বাড়ি, হাওর, ঢাকার রাস্তা। প্রতিটি জায়গায় একটি যাচাই করা তথ্য।',
    'walk': 'হেঁটে দেখুন',
    'recall': 'হেঁটে মনে করুন',
    'pinned': 'তথ্য আছে',
    'empty': 'এখনো তথ্য বসানো হয়নি',
    'spotEmpty': 'এই জায়গায় এখনো কোনো যাচাই করা তথ্য বসানো হয়নি।',
    'recallQ': 'এই জায়গায় কোন তথ্য ছিল?',
    'reveal': 'উত্তর দেখুন',
    'remembered': 'মনে আছে',
    'forgot': 'মনে নেই',
    'nextSpot': 'পরের জায়গা',
    'finish': 'শেষ করুন',
    'missed': 'যা মনে পড়েনি',
    'allRemembered': 'সব মনে আছে। দারুণ।',
    'recallAgain': 'আবার হাঁটুন',
    'source': 'সূত্র',
    'reviewNote': 'মনে না-পড়া জায়গা কাল আবার ফিরবে।',
    'showMore': 'আরও দেখুন',
    'showLess': 'কম দেখুন',
  },
  'en': {
    'title': 'Memory Palace',
    'subtitle':
        'Remember by walking familiar places: a village home, a haor, a Dhaka street. One verified fact per spot.',
    'walk': 'Walk it',
    'recall': 'Walk & recall',
    'pinned': 'facts pinned',
    'empty': 'not pinned yet',
    'spotEmpty': 'No verified fact is pinned here yet.',
    'recallQ': 'Which fact was pinned here?',
    'reveal': 'Show the answer',
    'remembered': 'I remembered',
    'forgot': 'Forgot it',
    'nextSpot': 'Next spot',
    'finish': 'Finish',
    'missed': 'What you missed',
    'allRemembered': 'You remembered everything. Well done.',
    'recallAgain': 'Walk again',
    'source': 'Source',
    'reviewNote': 'Missed spots return tomorrow.',
    'showMore': 'Show more',
    'showLess': 'Show less',
  },
};

String _t(AppState state, String key) =>
    _copy[state.lang]?[key] ?? _copy['en']![key]!;

/// Review-loop key for one palace spot. Kind 'recall': a wrong answer
/// schedules it again in 1 day, a right answer advances the 1/7/30-day
/// ladder ([AppState.recordReviewAnswer]).
String palaceSpotKey(String palaceId, int spotIndex) =>
    'palace:$palaceId:spot$spotIndex';

class MemoryPalaceScreen extends StatelessWidget {
  final AppState state;

  const MemoryPalaceScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      appBar: NirjasAppBar(title: _t(state, 'title')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              _t(state, 'subtitle'),
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s16),
            for (final palace in kMemoryPalaces)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                child: _PalaceCard(
                  palace: palace,
                  state: state,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          _PalaceWalkPage(state: state, palace: palace),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PalaceCard extends StatelessWidget {
  final MemoryPalace palace;
  final AppState state;
  final VoidCallback onTap;

  const _PalaceCard({
    required this.palace,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final lang = state.lang;
    // The palace name is a Bangla proper name (Bangla-first by
    // design); it stays in Bangla in both UIs, with the English
    // name as a small caption (§6.2).
    return Semantics(
      button: true,
      child: NirjasBlock(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const _PalacePathIcon(),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        palace.nameBn,
                        style: AppType.title.copyWith(color: ink),
                      ),
                      Text(
                        palace.nameEn,
                        style: AppType.caption.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: ink),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              palace.introBn,
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              // §13.5: Bengali digits in Bengali UI (was Latin 10/10).
              '${storyDigits('${palace.pinnedCount}/${palace.spots.length}', lang)} ${_t(state, 'pinned')}'
              '${palace.emptyCount > 0 ? ' • ${storyDigits('${palace.emptyCount}', lang)} ${_t(state, 'empty')}' : ''}',
              style: AppType.caption.copyWith(
                color: ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small schematic winding path — the palace mark, drawn not photographed.
class _PalacePathIcon extends StatelessWidget {
  const _PalacePathIcon();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: CustomPaint(
        painter: _PathPainter(
          color: AppColors.inkFor(Theme.of(context).brightness),
        ),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  final Color color;

  _PathPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.9)
      ..quadraticBezierTo(size.width * 0.9, size.height * 0.7,
          size.width * 0.25, size.height * 0.5)
      ..quadraticBezierTo(size.width * 0.1, size.height * 0.35,
          size.width * 0.8, size.height * 0.1);
    canvas.drawPath(path, paint);
    final dotPaint = Paint()..color = color;
    final metric = path.computeMetrics().first;
    for (final t in [0.0, 0.5, 1.0]) {
      final pos = metric.getTangentForOffset(metric.length * t)?.position;
      if (pos != null) {
        canvas.drawCircle(pos, 4, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PalaceWalkPage extends StatefulWidget {
  final AppState state;
  final MemoryPalace palace;

  const _PalaceWalkPage({required this.state, required this.palace});

  @override
  State<_PalaceWalkPage> createState() => _PalaceWalkPageState();
}

class _PalaceWalkPageState extends State<_PalaceWalkPage> {
  int? _openSpot;
  bool _showAllSpots = false;
  bool _recallMode = false;
  int _recallIndex = 0;
  bool _recallRevealed = false;
  final List<int> _missed = [];

  MemoryPalace get _palace => widget.palace;

  /// Recall walks only the pinned spots, in walk order. Empty spots are
  /// shown as empty, never scored as missed.
  List<int> get _recallSpots => [
        for (var i = 0; i < _palace.spots.length; i++)
          if (_palace.spots[i].fact != null) i,
      ];

  void _startRecall() {
    setState(() {
      _recallMode = true;
      _recallIndex = 0;
      _recallRevealed = false;
      _missed.clear();
    });
  }

  Future<void> _markRecall(bool remembered) async {
    final spotIndex = _recallSpots[_recallIndex];
    // Missed spots return through the adaptive review loop (1/7/30-day
    // ladder); a correct recall advances it. Read-only reuse of the
    // existing API — no AppState edit.
    await widget.state.recordReviewAnswer(
      palaceSpotKey(_palace.id, spotIndex),
      kind: 'recall',
      correct: remembered,
    );
    if (!remembered) _missed.add(spotIndex);
    if (!mounted) return;
    setState(() {
      if (_recallIndex < _recallSpots.length - 1) {
        _recallIndex++;
        _recallRevealed = false;
      } else {
        _recallMode = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final lang = widget.state.lang;
    // §8.2: a list shows at most 5 rows, then a show-more row.
    final visibleSpots = _showAllSpots
        ? List<int>.generate(_palace.spots.length, (i) => i)
        : List<int>.generate(
            _palace.spots.length > 5 ? 5 : _palace.spots.length,
            (i) => i,
          );
    final hiddenCount = _palace.spots.length - visibleSpots.length;
    // Walk page title: the palace's Bangla proper name, as on the card.
    return Scaffold(
      appBar: NirjasAppBar(title: _palace.nameBn),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              _palace.introBn,
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t(widget.state, 'reviewNote'),
              style: AppType.caption.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s16),
            if (!_recallMode)
              SizedBox(
                width: double.infinity,
                child: NirjasButton(
                  label: _t(widget.state, 'recall'),
                  icon: Icons.directions_walk,
                  onPressed: _recallSpots.isEmpty ? null : _startRecall,
                  disabledReason: _recallSpots.isEmpty
                      ? _t(widget.state, 'spotEmpty')
                      : null,
                ),
              ),
            if (_recallMode) ...[
              const SizedBox(height: AppSpacing.s16),
              _RecallCard(
                palace: _palace,
                spotIndex: _recallSpots[_recallIndex],
                position: _recallIndex + 1,
                total: _recallSpots.length,
                revealed: _recallRevealed,
                state: widget.state,
                onReveal: () => setState(() => _recallRevealed = true),
                onMark: _markRecall,
              ),
            ] else ...[
              const SizedBox(height: AppSpacing.s16),
              for (var i = 0; i < visibleSpots.length; i++) ...[
                _SpotRow(
                  palace: _palace,
                  index: visibleSpots[i],
                  open: _openSpot == visibleSpots[i],
                  state: widget.state,
                  onTap: () => setState(
                    () => _openSpot =
                        _openSpot == visibleSpots[i] ? null : visibleSpots[i],
                  ),
                ),
                if (i < visibleSpots.length - 1)
                  const SizedBox(height: AppSpacing.s12),
              ],
              if (hiddenCount > 0) ...[
                const SizedBox(height: AppSpacing.s12),
                NirjasButton(
                  label:
                      '${_t(widget.state, 'showMore')} (${storyDigits('$hiddenCount', lang)})',
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () => setState(() => _showAllSpots = true),
                ),
              ] else if (_palace.spots.length > 5 && _showAllSpots) ...[
                const SizedBox(height: AppSpacing.s12),
                NirjasButton(
                  label: _t(widget.state, 'showLess'),
                  variant: NirjasButtonVariant.quiet,
                  onPressed: () => setState(() => _showAllSpots = false),
                ),
              ],
              if (_missed.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s20),
                Text(
                  _t(widget.state, 'missed'),
                  style: AppType.title.copyWith(color: ink),
                ),
                const SizedBox(height: AppSpacing.s8),
                for (final i in _missed)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppSpacing.s12,
                    ),
                    child: _SpotRow(
                      palace: _palace,
                      index: i,
                      open: true,
                      state: widget.state,
                      onTap: () {},
                    ),
                  ),
              ] else if (_recallIndex > 0) ...[
                const SizedBox(height: AppSpacing.s20),
                Text(
                  _t(widget.state, 'allRemembered'),
                  style: AppType.bodyStrong.copyWith(
                    color: AppColors.successFor(brightness),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SpotRow extends StatelessWidget {
  final MemoryPalace palace;
  final int index;
  final bool open;
  final AppState state;
  final VoidCallback onTap;

  const _SpotRow({
    required this.palace,
    required this.index,
    required this.open,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final spot = palace.spots[index];
    final hasFact = spot.fact != null;
    final lang = state.lang;
    return NirjasAccordion(
      title: spot.nameBn,
      tag: storyDigits('${index + 1}', lang),
      fill: hasFact ? NirjasFill.sage : NirjasFill.surface,
      open: open,
      onToggle: (_) => onTap(),
      body: hasFact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spot.fact!.text,
                  style: AppType.body.copyWith(color: ink),
                ),
                const SizedBox(height: AppSpacing.s8),
                _FactSource(fact: spot.fact!, state: state),
              ],
            )
          : Text(
              _t(state, 'spotEmpty'),
              style: AppType.body.copyWith(color: muted),
            ),
    );
  }
}

class _FactSource extends StatelessWidget {
  final PalaceFact fact;
  final AppState state;

  const _FactSource({required this.fact, required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_t(state, 'source')}: ${fact.sourceLabel.isNotEmpty ? fact.sourceLabel : fact.sourceName}',
          style: AppType.caption.copyWith(color: muted),
        ),
        Text(
          fact.sourceName,
          style: AppType.caption.copyWith(color: muted),
        ),
      ],
    );
  }
}

class _RecallCard extends StatelessWidget {
  final MemoryPalace palace;
  final int spotIndex;
  final int position;
  final int total;
  final bool revealed;
  final AppState state;
  final VoidCallback onReveal;
  final ValueChanged<bool> onMark;

  const _RecallCard({
    required this.palace,
    required this.spotIndex,
    required this.position,
    required this.total,
    required this.revealed,
    required this.state,
    required this.onReveal,
    required this.onMark,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final spot = palace.spots[spotIndex];
    final fact = spot.fact!;
    final lang = state.lang;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Pinned by memory_tricks_test ('1/10: উঠান' in the
            // default English UI): numerals localised, separator kept.
            '${storyDigits('$position/$total', lang)}: ${spot.nameBn}',
            style: AppType.title.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            _t(state, 'recallQ'),
            style: AppType.body.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.s16),
          if (!revealed)
            SizedBox(
              width: double.infinity,
              child: NirjasButton(
                label: _t(state, 'reveal'),
                onPressed: onReveal,
              ),
            )
          else ...[
            Text(
              fact.text,
              style: AppType.body.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            _FactSource(fact: fact, state: state),
            const SizedBox(height: AppSpacing.s16),
            Row(
              children: [
                Expanded(
                  child: NirjasButton(
                    label: _t(state, 'forgot'),
                    variant: NirjasButtonVariant.secondary,
                    onPressed: () => onMark(false),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: NirjasButton(
                    label: _t(state, 'remembered'),
                    onPressed: () => onMark(true),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
