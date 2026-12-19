/// Practice destination catalogue (P3 M4): the single source for
/// what a `practice.item` target means — title, gloss, live
/// subtitle (due counts), availability and the screen it opens.
/// The Practice hub, `ui.action_row` practice shortcuts and the
/// builder preview all read this, so a duplicated shortcut can
/// never drift from the shipped row.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import 'bcs_challenge_screen.dart';
import 'concept_chain_screen.dart';
import 'confusable_pairs_screen.dart';
import 'english_screen.dart';
import 'event_timeline_screen.dart';
import 'fake_or_real_screen.dart';
import 'flashcard_screen.dart';
import 'hardest_week_screen.dart';
import 'memory_palace_screen.dart';
import 'quiz_screen.dart';
import 'revision_deck_screen.dart';
import 'vocabulary_lab_screen.dart';
import 'written_practice_screen.dart';

/// Display info for one practice destination.
class PracticeTargetInfo {
  final String title;
  final String? caption;
  final String subtitle;
  final bool available;
  const PracticeTargetInfo({
    required this.title,
    this.caption,
    required this.subtitle,
    this.available = true,
  });
}

void _push(BuildContext context, Widget screen) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}

/// Whether [target] can open right now. Written practice,
/// timeline and concept chain need an edition with a story —
/// exactly the pre-engine conditional rows.
bool practiceTargetAvailable(AppState state, String target) {
  switch (target) {
    case 'written_practice':
    case 'timeline':
    case 'concept_chain':
      final edition = state.selectedEdition;
      return edition != null && edition.stories.isNotEmpty;
    default:
      return true;
  }
}

/// Title/gloss/subtitle for [target], with live due counts.
/// Subtitles are resolved per target id at render time, so
/// reordering/duplicating a row never freezes its count.
PracticeTargetInfo practiceTargetInfo(AppState state, String target) {
  final lang = state.lang;
  final bn = lang == 'bn';
  final dueCount = state.dueRevisionWords().length;
  final dueQueueCount = state.dueReviewQueue().length;
  final activeMistakes = state.activeMistakes.length;
  final available = practiceTargetAvailable(state, target);
  PracticeTargetInfo info(String title, String subtitle, [String? caption]) =>
      PracticeTargetInfo(
          title: title,
          subtitle: subtitle,
          caption: caption,
          available: available);
  switch (target) {
    case 'flashcards':
      return info(
          state.t('flashcards'),
          bn ? 'শব্দের ফ্ল্যাশকার্ড ডেক' : 'Flashcard deck of words',
          bn ? 'Flashcards' : 'ফ্ল্যাশকার্ড');
    case 'word_garden':
      return info(
          bn ? 'শব্দের বাগান' : 'Word Garden',
          bn
              ? 'আজকের শব্দ, ফ্ল্যাশকার্ড, অনুশীলন'
              : 'Today\'s words and practice',
          bn ? 'Word Garden' : 'শব্দের বাগান');
    case 'memory_palace':
      return info(
          bn ? 'স্মৃতি প্রাসাদ' : 'Memory Palace',
          bn
              ? '৩টি প্রাসাদ, ২৯টি স্থান। তথ্য মনে রাখার ঘর'
              : '3 palaces, 29 places to hold facts',
          bn ? 'Memory Palace' : 'স্মৃতি প্রাসাদ');
    case 'revision':
      return info(
          bn ? 'পুনরালোচনা' : 'Revision',
          dueCount > 0
              ? storyDigits(
                  bn
                      ? '$dueCountটি শব্দ আজকের পড়ায়'
                      : '$dueCount words due today',
                  lang)
              : dueQueueCount > 0
                  ? storyDigits(
                      bn
                          ? '$dueQueueCountটি পড়া আজ বাকি'
                          : '$dueQueueCount review due today',
                      lang)
                  : bn
                      ? state.t('revisionDueEmpty').split('।').first
                      : 'No words due today');
    case 'todays_review':
      return info(
          bn ? 'আজকের পড়া' : 'Today\'s review',
          dueQueueCount > 0
              ? storyDigits(
                  bn
                      ? '$dueQueueCountটি পড়া বাকি। শব্দ, মনে-করা ও ভুল মিলিয়ে'
                      : '$dueQueueCount reviews due — words, recall, facts and mistakes',
                  lang)
              : bn
                  ? 'আজকের পড়া শেষ। এরপর যা আসছে, পুনরালোচনায় দেখুন'
                  : 'Today\'s review is done');
    case 'english':
      return info(state.t('english'),
          bn ? 'সংস্করণ অনুযায়ী শব্দ ও শব্দবন্ধ' : 'Words by edition');
    case 'quiz':
      return info(state.t('quiz'), state.t('quizSubtitle'));
    case 'true_false':
      return info(
          bn ? 'সত্যি না মিথ্যা' : 'True or False',
          bn
              ? 'আজকের দাবি। সত্যি, না বানানো?'
              : 'Today\'s claim. True or made up?',
          bn ? 'True or False' : 'সত্যি না মিথ্যা');
    case 'look_alike_pairs':
      return info(
          bn ? 'গুলিয়ে যাওয়া জোড়া' : 'Look-alike pairs',
          bn
              ? '২৭টি জোড়া। কোনটি কোনটি, নির্ণায়ক পার্থক্যসহ'
              : '27 pairs, with the deciding difference',
          bn ? 'Look-alike pairs' : 'গুলিয়ে যাওয়া জোড়া');
    case 'practice_quiz':
      return info(
          state.t('practiceQuiz'),
          bn
              ? 'সমার্থক, বিপরীত, বানান ও সাদৃশ্যের প্রশ্ন'
              : 'Synonym, antonym, spelling and analogy questions');
    case 'bcs_bank_challenge':
      return info(bn ? 'BCS ও ব্যাংক চ্যালেঞ্জ' : 'BCS and Bank challenge',
          bn ? 'আজকের ২৫টি প্রশ্ন, সময়সহ' : 'Today\'s 25 questions, timed');
    case 'case_challenge':
      return info(
          bn ? 'কেস চ্যালেঞ্জ' : 'Case challenge',
          bn
              ? 'আসল খবরের পরিস্থিতি। সেরা সাড়াটি বেছে নিন'
              : 'A real news situation. Pick the best response');
    case 'recall_context':
      return info(
          bn ? 'প্রসঙ্গ থেকে মনে করুন' : 'Recall from context',
          bn
              ? 'খবরের বাক্যে ফাঁকা শব্দটি খুঁজুন'
              : 'Find the missing word in the news sentence');
    case 'written_practice':
      return info(
          bn ? 'লিখিত অনুশীলন' : 'Written practice',
          bn
              ? 'আজকের প্রধান খবরের প্রশ্নে লিখুন'
              : 'Write on today\'s main story');
    case 'mistake_bank':
      return info(
          bn ? 'ভুলের খাতা' : 'Mistake Bank',
          activeMistakes > 0
              ? storyDigits(
                  bn
                      ? '$activeMistakesটি ভুল বাকি। টানা ৩ বার ঠিক করলে মুছে যাবে'
                      : '$activeMistakes mistakes left — 3 correct retries clears one',
                  lang)
              : state.mistakesClearedCount > 0
                  ? storyDigits(
                      bn
                          ? 'খাতা খালি। মুছে গেছে: ${state.mistakesClearedCount}টি'
                          : 'Bank empty — ${state.mistakesClearedCount} cleared',
                      lang)
                  : bn
                      ? 'ভুল উত্তরগুলো এখানে জমা হবে'
                      : 'Wrong answers collect here');
    case 'hardest':
      return info(
          bn ? 'আপনার সবচেয়ে কঠিন' : 'Hardest for you',
          state.hardestThisWeek().isEmpty
              ? bn
                  ? 'এই সপ্তাহে কোনো ভুল হয়নি। ভুল হলে এখানে জমা হবে'
                  : 'No mistakes this week yet'
              : bn
                  ? 'এই সপ্তাহের সবচেয়ে বেশি ভুল হওয়া প্রশ্ন'
                  : 'This week\'s most-missed questions');
    case 'timeline':
      return info(
          bn ? 'সময়রেখা' : 'Timeline',
          bn
              ? 'আজকের প্রধান খবরের ঘটনা, সময়ের ক্রমে'
              : 'Today\'s main story, in time order',
          bn ? 'Timeline' : 'সময়রেখা');
    case 'concept_chain':
      return info(
          bn ? 'ধারণা শৃঙ্খল' : 'Concept Chain',
          bn
              ? 'একটি খবরের ধারণাগুলো কীভাবে যুক্ত। শৃঙ্খল ধরে শিখুন'
              : 'How one story\'s ideas link together',
          bn ? 'Concept Chain' : 'ধারণা শৃঙ্খল');
    case 'twin_compare':
      return info(
          bn ? 'যমজ তুলনা' : 'Twin Compare',
          bn
              ? 'IMF বনাম বিশ্বব্যাংক। গুলিয়ে যাওয়া জোড়া, পাশাপাশি'
              : 'IMF vs World Bank, side by side',
          bn ? 'Twin Compare' : 'যমজ তুলনা');
    default:
      return info(target, '', null);
  }
}

/// Opens the screen for [target]. Unknown/unavailable targets
/// do nothing — a stale profile can never crash navigation.
void openPracticeTarget(BuildContext context, AppState state, String target) {
  final edition = state.selectedEdition;
  final firstStory = edition != null && edition.stories.isNotEmpty
      ? edition.stories.first
      : null;
  switch (target) {
    case 'flashcards':
      _push(context, FlashcardScreen(state: state));
    case 'word_garden':
      _push(context, VocabularyLabScreen(state: state));
    case 'memory_palace':
      _push(context, MemoryPalaceScreen(state: state));
    case 'revision':
      _push(context, RevisionDeckScreen(state: state));
    case 'todays_review':
    case 'mistake_bank':
      _push(
          context,
          RevisionDeckScreen(
              state: state, initialTab: target == 'mistake_bank' ? 2 : 0));
    case 'english':
      _push(context, EnglishScreen(state: state));
    case 'quiz':
    case 'practice_quiz':
      _push(context, QuizScreen(state: state));
    case 'true_false':
      _push(context, FakeOrRealScreen(state: state));
    case 'look_alike_pairs':
      _push(context, ConfusablePairsScreen(state: state));
    case 'bcs_bank_challenge':
      _push(context, BcsChallengeScreen(state: state));
    case 'case_challenge':
      _push(context, BcsChallengeScreen(state: state, initialMode: 'case'));
    case 'recall_context':
      _push(context, ContextRecallScreen(state: state));
    case 'written_practice':
      if (edition != null && firstStory != null) {
        _push(
            context,
            WrittenPracticeScreen(
                edition: edition, story: firstStory, state: state));
      }
    case 'hardest':
      _push(context, HardestWeekScreen(state: state));
    case 'timeline':
      if (edition != null && firstStory != null) {
        _push(
            context,
            EventTimelineScreen(
                edition: edition, story: firstStory, state: state));
      }
    case 'concept_chain':
      if (edition != null && firstStory != null) {
        _push(
            context,
            ConceptChainScreen(
                edition: edition,
                story: firstStory,
                state: state,
                allEditions: state.editions));
      }
    case 'twin_compare':
      _push(
          context,
          TwinCompareScreen(
              state: state, entityA: 'IMF', entityB: 'World Bank'));
  }
}
