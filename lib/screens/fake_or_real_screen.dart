/// True or False screen (2026-11-27, renamed from Fake or Real per
/// §6.2 — the feature is unchanged, only the label): one claim a day,
/// the reader decides true or false, then the verdict shows the real
/// fact + source + why the false version is wrong.
///
/// Takes [AppState] in the constructor. The coordinator wires it
/// into the nav. [dateOverride] is a test seam (default: today).
/// [shareText] is a test seam for the share call — production uses
/// [ShareService.shareText] (plain text through the system share
/// sheet; the service has no Facebook-specific share, so the reader
/// picks Facebook from the sheet).
///
/// Wrong answers go to the Mistake Bank through the existing
/// [AppState.addMistakes] API ([fakeOrRealMistake]) — no edit to
/// AppState was needed.
///
/// Copy lives in a small const map here (keyed off [AppState.lang]),
/// not in the central strings table — per the build brief.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/fake_or_real.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

const Map<String, Map<String, String>> _copy = {
  'en': {
    'title': 'True or False',
    'prompt': 'Is this claim true or false?',
    'real': 'Real',
    'fake': 'Fake',
    'correct': 'You got it right',
    'wrong': 'Not quite. Here is the real fact.',
    'verdictTrue': 'This claim is TRUE.',
    'verdictFalse': 'This claim is FAKE.',
    'realFact': 'The real fact',
    'whyWrong': 'Why the false version is wrong',
    'source': 'Source',
    'distortionLabel':
        'Distortion of a verified fact. A quiz item, not a real viral post.',
    'trueLabel': 'Verified true claim.',
    'share': 'Share verdict',
    'shared': 'Shared. Pick Facebook in the share sheet.',
    'shareFailed': 'Sharing did not open. Try again.',
    'tomorrow': 'A new claim comes tomorrow.',
    'answered': 'Answered',
  },
  'bn': {
    'title': 'সত্য না মিথ্যা',
    'gloss': 'True or False',
    'prompt': 'এই দাবিটি কি সত্য না মিথ্যা?',
    'real': 'সত্য',
    'fake': 'মিথ্যা',
    'correct': 'ঠিক ধরেছেন',
    'wrong': 'হয়নি। আসল তথ্যটি দেখুন।',
    'verdictTrue': 'এই দাবিটি সত্য।',
    'verdictFalse': 'এই দাবিটি মিথ্যা।',
    'realFact': 'আসল তথ্য',
    'whyWrong': 'মিথ্যা সংস্করণটি কেন ভুল',
    'source': 'সূত্র',
    'distortionLabel':
        'যাচাইকৃত তথ্যের বিকৃতি। একটি কুইজ আইটেম, আসল ভাইরাল পোস্ট নয়।',
    'trueLabel': 'যাচাইকৃত সত্য দাবি।',
    'share': 'ফলাফল শেয়ার করুন',
    'shared': 'শেয়ার হয়েছে। শেয়ার শিট থেকে ফেসবুক বেছে নিন।',
    'shareFailed': 'শেয়ার খোলা যায়নি। আবার চেষ্টা করুন।',
    'tomorrow': 'আগামীকাল নতুন দাবি আসবে।',
    'answered': 'উত্তর দেওয়া হয়েছে',
  },
};

class FakeOrRealScreen extends StatefulWidget {
  final AppState state;

  /// Test seam: the day whose claim to show (default: today).
  final DateTime? dateOverride;

  /// Test seam: the share call (default: [ShareService.shareText]).
  final Future<bool> Function(String text)? shareText;

  const FakeOrRealScreen({
    super.key,
    required this.state,
    this.dateOverride,
    this.shareText,
  });

  @override
  State<FakeOrRealScreen> createState() => _FakeOrRealScreenState();
}

class _FakeOrRealScreenState extends State<FakeOrRealScreen> {
  bool? _userSaidReal;
  bool _shared = false;
  bool _shareFailed = false;

  FakeOrRealClaim get _claim =>
      claimForDate(widget.dateOverride ?? DateTime.now());

  bool get _answered => _userSaidReal != null;

  bool get _userCorrect => _answered && (_userSaidReal == _claim.isTrue);

  Future<void> _answer(bool saidReal) async {
    if (_answered) return;
    setState(() => _userSaidReal = saidReal);
    if (saidReal != _claim.isTrue) {
      // Wrong answer → Mistake Bank via the existing record API.
      // Fire-and-forget: the bank persists; the verdict must not
      // wait on storage.
      unawaited(
          widget.state.addMistakes([fakeOrRealMistake(_claim, saidReal)]));
    }
  }

  Future<void> _share() async {
    final share = widget.shareText ?? ShareService.shareText;
    final ok = await share(buildShareText(
      _claim,
      _userCorrect,
      lang: widget.state.lang,
    ));
    if (!mounted) return;
    setState(() {
      _shared = ok;
      _shareFailed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.state.lang == 'bn' ? 'bn' : 'en';
    final t = _copy[lang]!;
    final claim = _claim;
    final brightness = Theme.of(context).brightness;
    final claimText = lang == 'bn' ? claim.claimBn : claim.claim;
    final realFactText = lang == 'bn' ? claim.realFactBn : claim.realFact;
    final explanationText =
        lang == 'bn' ? claim.explanationBn : claim.explanation;
    return Scaffold(
      appBar: NirjasAppBar(title: t['title']!),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (t['gloss'] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: Text(
                    t['gloss']!,
                    style: AppType.caption.copyWith(
                      height: 1.65,
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                ),
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t['prompt']!,
                      style: AppType.label.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      claimText,
                      key: const ValueKey('fake-or-real-claim'),
                      style: AppType.headline.copyWith(
                        color: AppColors.inkFor(brightness),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      claim.isTrue ? t['trueLabel']! : t['distortionLabel']!,
                      key: const ValueKey('fake-or-real-type-label'),
                      style: AppType.caption.copyWith(
                        height: 1.65,
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              if (!_answered)
                Row(
                  children: [
                    Expanded(
                      child: NirjasButton(
                        key: const ValueKey('fake-or-real-real'),
                        label: t['real']!,
                        onPressed: () => _answer(true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: NirjasButton(
                        key: const ValueKey('fake-or-real-fake'),
                        label: t['fake']!,
                        variant: NirjasButtonVariant.secondary,
                        onPressed: () => _answer(false),
                      ),
                    ),
                  ],
                )
              else ...[
                NirjasBlock(
                  key: const ValueKey('fake-or-real-verdict'),
                  fill: _userCorrect ? NirjasFill.sage : NirjasFill.blush,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _userCorrect ? t['correct']! : t['wrong']!,
                        style: AppType.headline.copyWith(
                          color: AppColors.inkFor(brightness),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        claim.isTrue ? t['verdictTrue']! : t['verdictFalse']!,
                        style: AppType.body.copyWith(
                          color: AppColors.inkFor(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                Text(
                  t['realFact']!,
                  style: AppType.label.copyWith(
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  realFactText,
                  key: const ValueKey('fake-or-real-real-fact'),
                  textAlign: TextAlign.justify,
                  style: AppType.body.copyWith(
                    color: AppColors.inkFor(brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                Text(
                  '${t['source']!}: ${claim.sourceName}',
                  style: AppType.bodyStrong.copyWith(
                    color: AppColors.inkFor(brightness),
                  ),
                ),
                SelectableText(
                  claim.sourceUrl,
                  key: const ValueKey('fake-or-real-source-url'),
                  style: AppType.caption.copyWith(
                    height: 1.65,
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
                if (!claim.isTrue) ...[
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    t['whyWrong']!,
                    style: AppType.label.copyWith(
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    explanationText,
                    style: AppType.body.copyWith(
                      color: AppColors.inkFor(brightness),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.s16),
                NirjasButton(
                  key: const ValueKey('share-verdict'),
                  label: t['share']!,
                  variant: NirjasButtonVariant.secondary,
                  icon: Icons.share,
                  onPressed: _share,
                ),
                if (_shared)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s8),
                    child: Text(
                      t['shared']!,
                      style: AppType.caption.copyWith(
                        height: 1.65,
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ),
                if (_shareFailed)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s8),
                    child: Text(
                      t['shareFailed']!,
                      style: AppType.caption.copyWith(
                        height: 1.65,
                        color: AppColors.errorFor(brightness),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.s12),
                Text(
                  t['tomorrow']!,
                  style: AppType.caption.copyWith(
                    height: 1.65,
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
