/// Written Practice (screen 19): standalone — prompt (real
/// `LmWrittenItem` question + outline where present), text box,
/// word count (0/300 as on boards), "সংরক্ষণ করুন" saves locally
/// (SharedPreferences, no backend, no evaluation). Where no prompt
/// exists, a generic prompt labelled SAMPLE is shown.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

class WrittenPracticeScreen extends StatefulWidget {
  final Edition edition;
  final Story story;
  final AppState state;

  const WrittenPracticeScreen({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
  });

  @override
  State<WrittenPracticeScreen> createState() => _WrittenPracticeScreenState();
}

class _WrittenPracticeScreenState extends State<WrittenPracticeScreen> {
  late final TextEditingController _controller;
  int _promptIndex = 0;
  bool _saved = false;

  /// Rubric self-scoring (Addendum §8): the reader ticks each item
  /// themselves. Indices into [_rubricItems]. Kept in memory only
  /// for this visit — no automated Bengali scoring, no AI feedback.
  final Set<int> _rubricChecked = {};

  /// The five rubric items, in the order the Upgrade Plan lists them.
  static const List<({String label, String hint})> _rubricItemsBn = [
    (label: 'ভূমিকা', hint: 'প্রশ্নের প্রসঙ্গ পরিষ্কারভাবে শুরু হয়েছে কি?'),
    (label: 'মূল বিষয়', hint: 'আসল যুক্তি ও তথ্যগুলো আছে কি?'),
    (label: 'উদাহরণ', hint: 'উদাহরণ বা সংখ্যা দিয়ে বোঝানো হয়েছে কি?'),
    (label: 'উপসংহার', hint: 'শেষে সারমর্ম টানা হয়েছে কি?'),
    (label: 'শব্দসীমা', hint: '৩০০ শব্দের মধ্যে আছে কি?'),
  ];

  static const List<({String label, String hint})> _rubricItemsEn = [
    (
      label: 'Introduction',
      hint: 'Does it open clearly with the question\'s context?'
    ),
    (label: 'Main points', hint: 'Are the real arguments and facts there?'),
    (label: 'Examples', hint: 'Is it explained with examples or numbers?'),
    (label: 'Conclusion', hint: 'Is the summary drawn at the end?'),
    (label: 'Word limit', hint: 'Is it within 300 words?'),
  ];

  List<({String label, String hint})> get _rubricItems =>
      widget.state.lang == 'bn' ? _rubricItemsBn : _rubricItemsEn;

  List<LmWrittenItem> get _prompts =>
      widget.story.learningModule?.writtenPrep ?? const [];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text:
          widget.state.writtenDraft(widget.edition.date, widget.story.id, 0) ??
              '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _wordCount {
    final text = _controller.text.trim();
    if (text.isEmpty) return 0;
    return text.split(RegExp(r'\s+')).length;
  }

  Future<void> _save() async {
    await widget.state.saveWrittenDraft(
      widget.edition.date,
      widget.story.id,
      _promptIndex,
      _controller.text,
    );
    setState(() => _saved = true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              widget.state.lang == 'bn' ? 'সংরক্ষণ করা হয়েছে।' : 'Saved.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.state.lang;
    final bn = lang == 'bn';
    final brightness = Theme.of(context).brightness;
    final prompts = _prompts;
    final hasPrompt = prompts.isNotEmpty;
    final prompt = hasPrompt ? prompts[_promptIndex] : null;
    return Scaffold(
      appBar: NirjasAppBar(title: bn ? 'লিখিত অনুশীলন' : 'Written Practice'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              widget.story.headlineIn(lang),
              style: AppType.headline.copyWith(
                color: AppColors.inkFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            NirjasReadingBlock(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          prompt != null
                              ? (prompt.isAnalytical
                                  ? widget.state.t('lmWrittenAnalytical')
                                  : widget.state.t('lmWrittenShort'))
                              : (bn ? 'সাধারণ প্রশ্ন' : 'General question'),
                          style: AppType.label.copyWith(
                            color: AppColors.secondaryFor(brightness),
                          ),
                        ),
                      ),
                      if (!hasPrompt) NirjasTag(label: bn ? 'নমুনা' : 'Sample'),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    prompt?.question ??
                        (bn
                            ? 'এই খবরের মূল বিষয়টি নিজের ভাষায় ৩০০ শব্দের মধ্যে লিখুন।'
                            : 'Write the main point of this story in your own words, within 300 words.'),
                    style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(brightness),
                    ),
                  ),
                  if (prompt != null && prompt.outline.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      widget.state.t('lmOutline'),
                      style: AppType.label.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    for (final line in prompt.outline)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '•  ',
                              style: AppType.body.copyWith(
                                color: AppColors.inkFor(brightness),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                line,
                                style: AppType.body.copyWith(
                                  color: AppColors.inkFor(brightness),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (!hasPrompt)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s12),
                      child: Text(
                        bn
                            ? 'এই খবরে লিখিত প্রস্তুতির প্রশ্ন নেই। তাই সাধারণ নমুনা প্রশ্ন দেখানো হয়েছে।'
                            : 'This story has no written-prep question, so a general sample question is shown.',
                        style: AppType.caption.copyWith(
                          height: 1.65,
                          color: AppColors.secondaryFor(brightness),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (prompts.length > 1) ...[
              const SizedBox(height: AppSpacing.s12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < prompts.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.s8),
                        child: NirjasChip(
                          label: storyDigits(
                            bn ? 'প্রশ্ন ${i + 1}' : 'Question ${i + 1}',
                            lang,
                          ),
                          selected: _promptIndex == i,
                          onSelected: (_) {
                            setState(() {
                              _promptIndex = i;
                              _saved = false;
                              _rubricChecked.clear();
                              _controller.text = widget.state.writtenDraft(
                                      widget.edition.date,
                                      widget.story.id,
                                      i) ??
                                  '';
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s16),
            TextField(
              controller: _controller,
              maxLines: 12,
              minLines: 8,
              onChanged: (_) {
                setState(() => _saved = false);
              },
              decoration: InputDecoration(
                hintText: bn ? 'এখানে লিখুন…' : 'Write here…',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Row(
              children: [
                Text(
                  storyDigits('$_wordCount / 300', lang),
                  style: AppType.label.copyWith(
                    color: _wordCount > 300
                        ? AppColors.errorFor(brightness)
                        : AppColors.secondaryFor(brightness),
                  ),
                ),
                const Spacer(),
                if (_saved)
                  Text(
                    bn ? 'সংরক্ষিত' : 'Saved',
                    style: AppType.label.copyWith(
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            NirjasButton(
              label: bn ? 'সংরক্ষণ করুন' : 'Save',
              onPressed: _save,
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              bn
                  ? 'উত্তর শুধু এই ফোনে সংরক্ষিত হয়। কোনো মূল্যায়ন বা সার্ভারে পাঠানো হয় না।'
                  : 'Your answer is saved only on this phone. It is not sent for evaluation or to any server.',
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            Text(
              bn ? 'মডেল উত্তর (রূপরেখা)' : 'Model answer (outline)',
              style: AppType.headline.copyWith(
                color: AppColors.inkFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            if (prompt != null && prompt.outline.isNotEmpty) ...[
              Text(
                bn
                    ? 'এই রূপরেখা খবরের নিজস্ব লিখিত প্রস্তুতি থেকে নেওয়া। নতুন করে লেখা হয়নি।'
                    : 'This outline comes from the story\'s own written prep. It was not rewritten.',
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              NirjasReadingBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in prompt.outline)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '•  ',
                              style: AppType.body.copyWith(
                                color: AppColors.inkFor(brightness),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                line,
                                style: AppType.body.copyWith(
                                  color: AppColors.inkFor(brightness),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ] else
              Text(
                bn
                    ? 'এই খবরে মডেল উত্তর নেই। নিজের লেখাটি প্রশ্নের সঙ্গে মিলিয়ে দেখুন।'
                    : 'This story has no model answer. Compare your writing with the question.',
                textAlign: TextAlign.justify,
                style: AppType.body.copyWith(
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
            const SizedBox(height: AppSpacing.sectionGap),
            Text(
              bn ? 'নিজে যাচাই করুন' : 'Check yourself',
              style: AppType.headline.copyWith(
                color: AppColors.inkFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              bn
                  ? 'নিচের প্রতিটি বিষয় আপনার লেখায় আছে কি না, নিজে টিক দিন। এটি স্বয়ংক্রিয় মূল্যায়ন নয়। আপনার নিজের মূল্যায়ন।'
                  : 'Tick each item below if it is in your writing. This is not automated marking. It is your own check.',
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            NirjasReadingBlock(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s4,
              ),
              child: Column(
                children: [
                  for (var i = 0; i < _rubricItems.length; i++)
                    _RubricRow(
                      label: _rubricItems[i].label,
                      hint: _rubricItems[i].hint,
                      checked: _rubricChecked.contains(i),
                      onToggle: () {
                        setState(() {
                          if (_rubricChecked.contains(i)) {
                            _rubricChecked.remove(i);
                          } else {
                            _rubricChecked.add(i);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Semantics(
              label: storyDigits(
                bn
                    ? 'নিজের মূল্যায়ন: ${_rubricChecked.length} এর মধ্যে ${_rubricItems.length}'
                    : 'Self-check: ${_rubricChecked.length} of ${_rubricItems.length}',
                lang,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.fact_check_outlined,
                    size: AppIconSizes.control,
                    color: AppColors.secondaryFor(brightness),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      bn ? 'নিজের মূল্যায়ন: ' : 'Self-check: ',
                      style: AppType.bodyStrong.copyWith(
                        color: AppColors.inkFor(brightness),
                      ),
                    ),
                  ),
                  Text(
                    storyDigits(
                      '${_rubricChecked.length} / ${_rubricItems.length}',
                      lang,
                    ),
                    style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(brightness),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              bn
                  ? 'স্কোরটি শুধু আপনার টিক দেওয়া বিষয়ের সংখ্যা। কোনো স্বয়ংক্রিয় বা AI মূল্যায়ন নয়।'
                  : 'The score is only how many items you ticked. It is not automated or AI marking.',
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One rubric row: a 28dp token checkbox (2px ink border, sand
/// fill + ink check when ticked) beside the label and hint. The
/// whole row is one 48dp Semantics button, so the target and the
/// state never rest on the box alone.
class _RubricRow extends StatelessWidget {
  final String label;
  final String hint;
  final bool checked;
  final VoidCallback onToggle;

  const _RubricRow({
    required this.label,
    required this.hint,
    required this.checked,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Semantics(
      button: true,
      selected: checked,
      label: '$label. $hint',
      onTap: onToggle,
      child: GestureDetector(
        onTap: onToggle,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s8,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Rubric checkbox: the kit's small square toggle —
              // sand fill when checked, surface when not, 2px border.
              SizedBox(
                width: 28,
                height: 28,
                child: AppSurface(
                  role: SurfaceRole.badge,
                  color: checked
                      ? AppColors.sandFor(brightness)
                      : AppColors.surfaceFor(brightness),
                  padding: EdgeInsets.zero,
                  child: checked
                      ? Center(
                          child: Icon(
                            Icons.check,
                            size: AppIconSizes.control,
                            color: AppColors.inkFor(brightness),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppType.bodyStrong.copyWith(
                        color: AppColors.inkFor(brightness),
                      ),
                    ),
                    Text(
                      hint,
                      style: AppType.caption.copyWith(
                        height: 1.65,
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
