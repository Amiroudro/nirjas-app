import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/study_brief.dart';
import '../models.dart';
import 'app_theme.dart';

/// Local self-assessment, deliberately separate from scored MCQs.
class StudySession extends StatefulWidget {
  final Story story;
  final String lang;

  /// Rudro 2026-12-19: missed cards (আবার পড়ব) persist into
  /// revision. Called with the card on every mark; the host
  /// (story detail) saves/reschedules via AppState. Null in
  /// isolated tests — practice still works, nothing persists.
  final void Function(StudyPrompt card, bool remembered)? onMark;
  const StudySession(
      {super.key, required this.story, required this.lang, this.onMark});

  @override
  State<StudySession> createState() => _StudySessionState();
}

class _StudySessionState extends State<StudySession> {
  bool get bn => widget.lang == 'bn';
  StudyBrief? get brief => widget.story.studyBrief;
  String tr(String b, String e) => bn ? b : e;
  String numLabel(int i) =>
      bn ? '$i'.split('').map((c) => '০১২৩৪৫৬৭৮৯'[int.parse(c)]).join() : '$i';
  bool expanded = false, revealed = false;
  int position = 0;
  final missed = <StudyPrompt>[];
  late List<StudyPrompt> deck;

  List<StudyPrompt> _cards() {
    final s = widget.story;
    final lesson = brief?.prompts[widget.lang];
    final seen = <String>{
      if (lesson != null) lesson.question.trim().toLowerCase(),
    };
    return [
      if (lesson != null) lesson,
      for (final item in [
        ...s.examQaIn(widget.lang),
        ...?s.learningModule?.revision?.flashcards,
        for (final c in s.recallCardsIn(widget.lang))
          ExamQa(q: c.cloze, a: c.answer),
      ])
        if (item.q.trim().isNotEmpty &&
            item.a.trim().isNotEmpty &&
            seen.add(item.q.trim().toLowerCase()))
          StudyPrompt(item.q.trim(), item.a.trim(), ''),
    ].take(6).toList();
  }

  void _reset({bool retry = false}) {
    deck = retry ? missed.toList() : _cards();
    missed.clear();
    revealed = false;
    position = 0;
  }

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(StudySession oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.story != widget.story || oldWidget.lang != widget.lang) {
      expanded = false;
      _reset();
    }
  }

  void _mark(bool remembered) {
    final card = deck[position];
    widget.onMark?.call(card, remembered);
    setState(() {
      if (!remembered) missed.add(card);
      position++;
      revealed = false;
    });
  }

  String get _signal => switch (brief?.status) {
    'conflict' => tr(
      'অন্য প্রতিবেদনে অমিল থাকতে পারে। উত্তর মুখস্থ করার আগে সূত্র মিলিয়ে দেখুন।',
      'Possible disagreement. Compare reports before memorising this story.',
    ),
    'corroborated' => tr(
      'অন্য প্রতিবেদনেও মিল আছে। এটি স্বয়ংক্রিয় তুলনা, সত্যতার নিশ্চয়তা নয়।',
      'Overlap found in another report. This automated comparison cannot verify a claim.',
    ),
    // Rudro 2026-12-19: single-source / unconfirmed is noise —
    // data still computed and stored, display only for মিল
    // (corroborated) and অমিল (conflict) above.
    _ => '',
  };

  String _detail(StudyLink row) {
    final location = row.anchor == 'lead'
        ? tr('প্রথম তথ্য', 'Lead')
        : tr('শিরোনাম', 'Headline');
    final reason = switch (row.reason) {
      'figures' => tr('সংখ্যায় অমিল', 'different figures'),
      'negation' => tr('বক্তব্যে সম্ভাব্য বিরোধ', 'possible opposite wording'),
      'shared_figures' => tr('সংখ্যায় মিল', 'shared figures'),
      _ => tr('ভাষায় মিল', 'similar wording'),
    };
    return '$location · $reason';
  }

  Widget _link(Uri uri, String label) => TextButton.icon(
    icon: const Icon(Icons.open_in_new, size: 16),
    label: Text('$label\n${uri.host}'),
    onPressed: () async {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
      } catch (_) {
        // A browser may be unavailable on this device.
      }
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              tr('লিংকটি খোলা যায়নি।', 'Unable to open this link.'),
            ),
          ),
        );
      }
    },
  );

  List<Widget> _practice(BuildContext context) {
    if (deck.isEmpty) return [];
    if (position == deck.length) {
      return [
        Text(
          tr(
            'মনে ছিল ${numLabel(deck.length - missed.length)}টি, আবার দেখুন ${numLabel(missed.length)}টি।',
            'Remembered ${deck.length - missed.length} · Review ${missed.length}',
          ),
        ),
        if (missed.isNotEmpty && widget.onMark != null) ...[
          const SizedBox(height: 4),
          Text(tr(
            'আবার পড়ার কার্ডগুলো পুনরালোচনায় রাখা হয়েছে।',
            'Missed cards saved to Revision.',
          )),
        ],
        TextButton(
          onPressed: () => setState(() => _reset(retry: missed.isNotEmpty)),
          child: Text(
            missed.isEmpty
                ? tr('আবার শুরু করুন', 'Start again')
                : tr('শুধু ভুলগুলো দেখুন', 'Retry missed cards'),
          ),
        ),
      ];
    }
    final card = deck[position];
    final contextCard = card.distinction.isNotEmpty;
    return [
      const SizedBox(height: 8),
      LinearProgressIndicator(value: position / deck.length),
      const SizedBox(height: 12),
      Text(
        '${contextCard ? tr("প্রাসঙ্গিক সাধারণ জ্ঞান", "Background knowledge") : tr("খবর থেকে", "From the story")}  ·  ${numLabel(position + 1)}/${numLabel(deck.length)}',
        style: Theme.of(context).textTheme.labelLarge,
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: true,
        child: Text(
          card.question,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (!revealed)
        TextButton(
          onPressed: () => setState(() => revealed = true),
          child: Text(tr('উত্তর দেখুন', 'Reveal answer')),
        )
      else ...[
        const SizedBox(height: 8),
        Semantics(liveRegion: true, child: Text(card.answer)),
        if (contextCard) ...[
          const SizedBox(height: 8),
          Text(card.distinction),
          _link(brief!.reference!, brief!.publisher!),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => _mark(false),
              child: Text(tr('আবার পড়ব', 'Review again')),
            ),
            FilledButton(
              onPressed: () => _mark(true),
              child: Text(tr('মনে ছিল', 'Got it')),
            ),
          ],
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final reports = _signal.isEmpty
        ? const <StudyLink>[]
        : brief?.reports ?? const <StudyLink>[];
    if (deck.isEmpty && brief == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    // Centralized tokens (neobrutalist system), not raw Material
    // defaults: 2px ink border, learn-surface radius, card padding.
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.blockGap),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        border: Border.all(
          color: AppColors.borderFor(Theme.of(context).brightness),
          width: AppShapes.hairlineWidth,
        ),
        borderRadius: AppShapes.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_signal.isNotEmpty)
            Text(
              _signal,
              style: TextStyle(
                color: brief?.status == 'conflict'
                    ? colors.error
                    : colors.onSurface,
              ),
            ),
          if (deck.isNotEmpty || reports.isNotEmpty)
            TextButton.icon(
              icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(
                expanded
                    ? tr('গুটিয়ে রাখুন', 'Collapse')
                    : deck.isEmpty
                    ? tr('সূত্র তুলনা করুন', 'Compare reports')
                    : tr(
                        'নিজেকে যাচাই করুন · ${numLabel(deck.length)}টি কার্ড',
                        'Practise · ${deck.length} cards',
                      ),
              ),
              onPressed: () => setState(() => expanded = !expanded),
            ),
          if (expanded) ...[
            for (final report in reports) _link(report.uri, _detail(report)),
            ..._practice(context),
          ],
        ],
      ),
    );
  }
}
