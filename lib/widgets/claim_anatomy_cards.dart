/// Claim Anatomy cards (Rudro, 2026-11-27).
///
/// One card per claim, answering the seven questions, plus the
/// tappable-sentence widget for the article view.
///
/// NOT wired into nav or the story screen — the coordinator wires
/// these in. Wiring contract (see [ClaimAnatomySection] and
/// [ClaimSentenceText]):
/// * Build the claims once per story with
///   `buildClaimAnatomy(story, unresolved: <Story DNA unresolved>)`
///   from `lib/data/claim_anatomy.dart` and pass the list in.
/// * [ClaimSentenceText.onSentenceTap] is
///   `void Function(String sentence, List<ClaimAnatomyClaim> matched)`
///   — `matched` is empty when the sentence contains no verified
///   claim; the coordinator then shows the "no verified claim"
///   line (or calls [showClaimSentenceSheet], which does it).
///
/// Colours come only from [AppColors]; shapes only from [AppShapes].
/// Pink is used only as a small dot / dispute marker, never for text
/// or a fill. All body text uses ink colours (≥ 4.5:1 on oat).
library;

import 'compare_view.dart';
import '../data/twin_compare.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/claim_anatomy.dart';
import '../data/strings.dart';
import 'app_theme.dart';

/// ---------------------------------------------------------------------------
/// Claim list section
/// ---------------------------------------------------------------------------

/// The claim list for one story: a section header + one
/// [ClaimAnatomyCard] per claim. The coordinator places this in the
/// story screen (suggested: below the Story DNA section, above the
/// learning module). [lang] is 'en' or 'bn'; strings come from the
/// central tables. [onOpenSource] opens a document URL; when null,
/// taps fall back to [openExternalUrl].
class ClaimAnatomySection extends StatelessWidget {
  final List<ClaimAnatomyClaim> claims;
  final String lang;
  final void Function(String url)? onOpenSource;

  const ClaimAnatomySection({
    super.key,
    required this.claims,
    this.lang = 'en',
    this.onOpenSource,
  });

  @override
  Widget build(BuildContext context) {
    final t = stringsFor(lang);
    if (claims.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screen,
          vertical: AppSpacing.s8,
        ),
        child: Text(
          t['claimNoClaims'] ?? 'No claims extracted for this story.',
          style: AppType.bodySmall.copyWith(
            color: AppColors.faintFor(Theme.of(context).brightness),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.s16,
            AppSpacing.screen,
            AppSpacing.s8,
          ),
          child: Text(
            t['claimAnatomyTitle'] ?? 'Claim Anatomy',
            style: AppType.section,
          ),
        ),
        for (var i = 0; i < claims.length; i++)
          ClaimAnatomyCard(
            claim: claims[i],
            index: i + 1,
            lang: lang,
            onOpenSource: onOpenSource,
          ),
      ],
    );
  }
}

/// One claim card: the seven questions, each as a labelled row.
/// A field the sources do not support is shown, muted, as
/// "not stated" / "no dispute recorded" / "no source in this story"
/// — the absence is visible, never hidden and never filled in.
class ClaimAnatomyCard extends StatelessWidget {
  final ClaimAnatomyClaim claim;
  final int index;
  final String lang;
  final void Function(String url)? onOpenSource;

  const ClaimAnatomyCard({
    super.key,
    required this.claim,
    this.index = 1,
    this.lang = 'en',
    this.onOpenSource,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final t = stringsFor(lang);
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final faint = AppColors.faintFor(brightness);
    final notStated = t['claimNotStated'] ?? 'Not stated';
    final noDispute = t['claimNoDispute'] ?? 'No dispute recorded';
    final noSource = t['claimNoSource'] ?? 'No source in this story';

    Widget row(String label, Widget body) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: AppType.label.copyWith(color: faint),
              ),
              const SizedBox(height: AppSpacing.s4),
              body,
            ],
          ),
        );

    Widget bodyText(String text, {bool muted = false}) => Text(
          text,
          style: AppType.bodySmall.copyWith(
            color: muted ? faint : ink,
          ),
        );

    return AppSurface(
      role: SurfaceRole.cardSoft,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: AppShapes.dot,
                  color: AppColors.pop,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  // Bengali digits in Bengali mode (phase4, 2026-11-27).
                  '${t['claimLabel'] ?? 'Claim'} ${storyDigits('$index', lang)}',
                  style: AppType.label.copyWith(
                    color: AppColors.accentFor(brightness),
                  ),
                ),
              ),
              if (claim.hasDispute)
                MetaPill(text: t['claimDisputedTag'] ?? 'Disputed'),
            ],
          ),
          // 1. What exactly.
          row(
            t['claimWhat'] ?? 'What exactly',
            bodyText(claim.text),
          ),
            if (claim.background case final topic?)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(lang == 'bn'
                    ? 'প্রাসঙ্গিক ধারণা · দাবির প্রমাণ নয়'
                    : 'Background only · separate from claim evidence'),
                children: [CompareView(content: referenceTwin(topic).content)],
              ),
          // 2. Who.
          row(
            t['claimWho'] ?? 'Who said it',
            claim.who.isEmpty
                ? bodyText(notStated, muted: true)
                : bodyText(claim.who.join('; ')),
          ),
          // 3. Which document confirms it.
          row(
            t['claimDocument'] ?? 'Which document confirms it',
            claim.documents.isEmpty
                ? bodyText(noSource, muted: true)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final doc in claim.documents)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s2),
                          child: doc.url != null && doc.url!.isNotEmpty
                              ? InkWell(
                                  onTap: () {
                                    if (onOpenSource != null) {
                                      onOpenSource!(doc.url!);
                                    } else {
                                      openExternalUrl(doc.url);
                                    }
                                  },
                                  child: Text(
                                    doc.name,
                                    style: AppType.bodySmall.copyWith(
                                      color: AppColors.accentFor(brightness),
                                    ),
                                  ),
                                )
                              : bodyText(doc.name),
                        ),
                      if (claim.date != null)
                        bodyText(claim.date!, muted: true),
                    ],
                  ),
          ),
          // 4. What is fact.
          row(
            t['claimFact'] ?? 'What is fact',
            bodyText(claim.factText),
          ),
          // 5. What is interpretation.
          row(
            t['claimInterpretation'] ?? 'What is interpretation',
            claim.hasInterpretation
                ? bodyText(claim.interpretation!)
                : bodyText(notStated, muted: true),
          ),
          // 6. What is still unknown.
          row(
            t['claimUnknown'] ?? 'What is still unknown',
            claim.unknown.isEmpty
                ? bodyText(notStated, muted: true)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final u in claim.unknown)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s2),
                          child: bodyText('• $u'),
                        ),
                    ],
                  ),
          ),
          // 7. Which parts are being disputed.
          row(
            t['claimDisputed'] ?? 'What is disputed',
            claim.dispute == null
                ? bodyText(noDispute, muted: true)
                : _DisputeBody(
                    dispute: claim.dispute!,
                    lang: lang,
                    secondary: secondary,
                    onOpenSource: onOpenSource,
                  ),
          ),
        ],
      ),
    );
  }
}

class _DisputeBody extends StatelessWidget {
  final ClaimDispute dispute;
  final String lang;
  final Color secondary;
  final void Function(String url)? onOpenSource;

  const _DisputeBody({
    required this.dispute,
    required this.lang,
    required this.secondary,
    this.onOpenSource,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final t = stringsFor(lang);
    Widget side(DisputeSide s, String sideLabel) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$sideLabel: ${s.publication}',
                style: AppType.bodySmall.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s2),
              Text(s.stance,
                  textAlign: TextAlign.justify, style: AppType.bodySmall),
              if (s.sourceUrl != null && s.sourceUrl!.isNotEmpty)
                InkWell(
                  onTap: () {
                    if (onOpenSource != null) {
                      onOpenSource!(s.sourceUrl!);
                    } else {
                      openExternalUrl(s.sourceUrl);
                    }
                  },
                  child: Text(
                    s.sourceName ?? s.publication,
                    style: AppType.caption.copyWith(
                      color: AppColors.accentFor(brightness),
                    ),
                  ),
                ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        side(dispute.sideA, t['claimSideA'] ?? 'Side A'),
        side(dispute.sideB, t['claimSideB'] ?? 'Side B'),
        if (dispute.differs.isNotEmpty)
          Text(
            dispute.differs.join('\n'),
            style: AppType.bodySmall.copyWith(color: secondary),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tappable sentences (article view)
// ---------------------------------------------------------------------------

/// Renders article [text] as tappable sentences. A sentence that
/// contains a verified claim is underlined in the primary colour;
/// any sentence can be tapped. On tap, [onSentenceTap] receives the
/// sentence and the claims it matched — an empty list means the
/// sentence contains no verified claim, and the coordinator must say
/// so plainly (see [showClaimSentenceSheet]) instead of inventing one.
///
/// Signature the coordinator must provide:
/// ```dart
/// ClaimSentenceText(
///   text: articleTextFor(story),
///   claims: buildClaimAnatomy(story, unresolved: dnaUnresolved),
///   onSentenceTap: (sentence, matched) =>
///       showClaimSentenceSheet(context, sentence: sentence,
///           matchedClaims: matched, lang: lang),
/// )
/// ```
class ClaimSentenceText extends StatefulWidget {
  final String text;
  final List<ClaimAnatomyClaim> claims;
  final void Function(String sentence, List<ClaimAnatomyClaim> matchedClaims)
      onSentenceTap;
  final String lang;
  final TextStyle? style;

  const ClaimSentenceText({
    super.key,
    required this.text,
    required this.claims,
    required this.onSentenceTap,
    this.lang = 'en',
    this.style,
  });

  @override
  State<ClaimSentenceText> createState() => _ClaimSentenceTextState();
}

class _ClaimSentenceTextState extends State<ClaimSentenceText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final base = widget.style ??
        AppType.storyBody.copyWith(color: AppColors.inkFor(brightness));
    final sentences = splitArticleSentences(widget.text);
    final spans = <TextSpan>[];
    for (var i = 0; i < sentences.length; i++) {
      final sentence = sentences[i];
      final matched = claimsForSentence(sentence, widget.claims);
      final recognizer = TapGestureRecognizer()
        ..onTap = () => widget.onSentenceTap(sentence, matched);
      _recognizers.add(recognizer);
      spans.add(TextSpan(
        text: sentence,
        style: matched.isEmpty
            ? base
            : base.copyWith(
                color: AppColors.primaryFor(brightness),
              ),
        recognizer: recognizer,
      ));
      if (i < sentences.length - 1) {
        spans.add(const TextSpan(text: ' '));
      }
    }
    return RichText(
        textAlign: TextAlign.justify, text: TextSpan(children: spans));
  }
}

/// Opens the claim card(s) for a tapped sentence in a bottom sheet.
/// When [matchedClaims] is empty the sheet says plainly that no
/// verified claim was extracted from the sentence — it never invents
/// one. The coordinator can call this directly from
/// [ClaimSentenceText.onSentenceTap].
Future<void> showClaimSentenceSheet(
  BuildContext context, {
  required String sentence,
  required List<ClaimAnatomyClaim> matchedClaims,
  String lang = 'en',
  void Function(String url)? onOpenSource,
}) {
  final t = stringsFor(lang);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      builder: (context, controller) => SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.only(bottom: AppSpacing.s24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s16,
                AppSpacing.screen,
                AppSpacing.s8,
              ),
              child: Text(
                sentence,
                textAlign: TextAlign.justify,
                style: AppType.bodySmall.copyWith(
                  color: AppColors.secondaryFor(
                    Theme.of(context).brightness,
                  ),
                ),
              ),
            ),
            if (matchedClaims.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                  vertical: AppSpacing.s8,
                ),
                child: Text(
                  t['claimNoClaimForSentence'] ??
                      'No verified claim extracted from this sentence.',
                  style: AppType.body,
                ),
              )
            else
              for (var i = 0; i < matchedClaims.length; i++)
                ClaimAnatomyCard(
                  claim: matchedClaims[i],
                  index: i + 1,
                  lang: lang,
                  onOpenSource: onOpenSource,
                ),
          ],
        ),
      ),
    ),
  );
}
