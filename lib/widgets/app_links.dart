/// ONE consistent link style for the whole app (Rudro 2026-11-26
/// 23:23: 'Make our app linked so it will be amazing').
///
/// * Guide tokens (§4, §5): chips get a sky fill + accent border +
///   ink label + a small accent link icon; inline text links get ink
///   text on a sky highlight block — never an underline, never the
///   old teal. The accent colour carries the link cue through the
///   border/icon, not the text: accent text on sky fails 4.5:1
///   (3.53:1 light, 2.99:1 dark — Phase 3 contrast check), while ink
///   on sky passes in both themes (10.72:1 light, 6.32:1 dark).
/// * NEVER a dead link: callers only build these widgets when the
///   [LinkIndex] lookup hit. A miss renders plain text.
/// * Navigation stays sane: [pushWordDetailOnce] / [pushStoryOnce]
///   push the target, and do nothing when the target is the page
///   already open (never the same page twice in a row). Back always
///   returns — plain [MaterialPageRoute] pushes, no replacement.
///
/// Sources keep linking out to the publisher as today (see
/// [openExternalUrl]); these widgets are for in-app targets only.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/link_index.dart';
import '../data/word_index.dart';
import '../models.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import '../screens/story_detail_screen.dart';
import '../screens/word_detail_screen.dart';

/// Pushes a word's detail page (with its OWN edition) unless that
/// exact word page is already open.
void pushWordDetailOnce(
  BuildContext context,
  AppState state,
  WordIndexEntry entry, {
  Edition? currentEdition,
  VocabWord? currentWord,
}) {
  if (currentEdition != null &&
      currentWord != null &&
      entry.edition.date == currentEdition.date &&
      entry.word.headword.trim().toLowerCase() ==
          currentWord.headword.trim().toLowerCase()) {
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => WordDetailScreen(
        edition: entry.edition,
        word: entry.word,
        state: state,
      ),
    ),
  );
}

/// Pushes a story's detail page unless that exact story page is
/// already open.
void pushStoryOnce(
  BuildContext context,
  AppState state,
  StoryRef ref, {
  Edition? currentEdition,
  Story? currentStory,
}) {
  if (currentEdition != null &&
      currentStory != null &&
      ref.edition.date == currentEdition.date &&
      ref.story.id == currentStory.id) {
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => StoryDetailScreen(
        edition: ref.edition,
        story: ref.story,
        state: state,
      ),
    ),
  );
}

/// The link chip: sky fill, accent border, bold ink label, small
/// accent link icon. Used for linked synonyms, related words, linked
/// timeline vocabulary, people/places and knowledge-map nodes.
class AppLinkChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const AppLinkChip({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final linkBg = AppColors.skyFor(brightness);
    final linkBorder = AppColors.accentFor(brightness);
    final linkText = AppColors.inkFor(brightness);
    final linkIcon = AppColors.accentFor(brightness);
    // A chip label can be a whole story headline: cap the chip at
    // the width its parent offers (a Wrap cannot break one child)
    // and ellipsis the label instead of overflowing the row.
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0;
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: AppSurface(
            role: SurfaceRole.chip,
            color: linkBg,
            borderColor: linkBorder,
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s14, vertical: AppSpacing.s8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: linkText,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                Icon(Icons.open_in_new, size: 14, color: linkIcon),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The inline text link: bold ink text on a sky highlight block
/// (§5: no underline for links), with a small accent link icon. Used
/// for 'see the source story' / 'see the word' rows.
class AppLinkText extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const AppLinkText({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final linkText = AppColors.inkFor(brightness);
    final linkIcon = AppColors.accentFor(brightness);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: AppColors.skyFor(brightness),
          borderRadius: BorderRadius.zero,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: AppType.body.copyWith(
                  fontWeight: FontWeight.w700,
                  color: linkText,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s4),
            Icon(Icons.open_in_new, size: 15, color: linkIcon),
          ],
        ),
      ),
    );
  }
}

/// A paragraph in which every known headword is a tappable link
/// (bold ink text on a sky highlight block, no underline, §5)
/// opening that word's detail page; every other word renders as
/// plain text. Matching is whole-word, case-insensitive, exact — the
/// same rule as [WordIndex]. The headword itself ([skipHeadword]) is
/// never linked: it would only re-open the page already showing.
///
/// Does NOT capitalise anything: this is running text (a newspaper
/// sentence or a context note), never a standalone headword display.
class LinkedText extends StatelessWidget {
  final String text;
  final WordIndex index;
  final void Function(WordIndexEntry entry) onWordTap;
  final TextStyle? style;
  final String? skipHeadword;

  /// Running paragraphs render justified; list items and short
  /// fragments keep the default (start). Justification only
  /// stretches lines other than the last, so a one-line text is
  /// visually unchanged.
  final TextAlign textAlign;

  const LinkedText({
    super.key,
    required this.text,
    required this.index,
    required this.onWordTap,
    this.style,
    this.skipHeadword,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    final brightness = Theme.of(context).brightness;
    final linkColor = AppColors.inkFor(brightness);
    final linkBg = AppColors.skyFor(brightness);
    final skip = WordIndex.normalize(skipHeadword ?? '');
    final spans = <InlineSpan>[];
    final wordPattern = RegExp(r"[A-Za-z]+(?:['\-][A-Za-z]+)?");
    var start = 0;
    for (final m in wordPattern.allMatches(text)) {
      if (m.start > start) {
        spans.add(TextSpan(text: text.substring(start, m.start)));
      }
      final token = m.group(0)!;
      final key = WordIndex.normalize(token);
      final entry = key == skip ? null : index.lookup(token);
      if (entry != null) {
        spans.add(
          TextSpan(
            text: token,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: linkColor,
              backgroundColor: linkBg,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => onWordTap(entry),
          ),
        );
      } else {
        spans.add(TextSpan(text: token));
      }
      start = m.end;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }
    return RichText(
        textAlign: textAlign, text: TextSpan(style: base, children: spans));
  }
}
