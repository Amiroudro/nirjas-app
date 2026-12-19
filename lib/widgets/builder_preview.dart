/// Visual Builder preview registries (P3 M3, generalized M4).
///
/// The builder preview renders the staged tree through the same
/// [UiRenderer] and the same section builders the app uses —
/// Home, Practice, Vocabulary, English, Me and Knowledge
/// registries are the screens' own registration functions with
/// `inert: true`; Exam preview renders the real
/// [ExamDeskSections] widget with the staged tree. There is no
/// separate mockup renderer. Actions are inert (preview taps
/// select, never navigate, never touch learning data), and
/// sample content is labelled where a section would be empty.
library;

import 'package:flutter/material.dart';

import '../data/story_layout.dart' show FactTile, buildStoryLayout;
import '../models.dart';
import '../screens/english_screen.dart';
import '../screens/exam_desk_screen.dart';
import '../screens/knowledge_data_screen.dart';
import '../screens/me_hub_screen.dart';
import '../screens/practice_screen.dart';
import '../screens/vocabulary_lab_screen.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import 'app_theme.dart';
import 'home_sections.dart';

/// Data the preview builders read. Real edition when available;
/// sample strings otherwise (labelled by the builder chrome).
class BuilderPreviewData {
  final AppState state;
  final Edition? edition;

  const BuilderPreviewData({required this.state, required this.edition});

  factory BuilderPreviewData.of(AppState state) =>
      BuilderPreviewData(state: state, edition: state.selectedEdition);

  bool get usesSample => edition == null || edition!.stories.isEmpty;
  String get lang => state.lang;
  String get newsLang => state.newsLang;
  bool get bn => lang == 'bn';

  List<Story> get stories => edition?.stories ?? const [];

  String headline(Story story) => story.headlineIn(newsLang);

  /// Remember tiles: real facts from the selected edition's
  /// first story that has them, else labelled sample tiles.
  ({List<FactTile> tiles, bool sample}) rememberTiles() {
    for (final story in stories) {
      final tiles = buildStoryLayout(story, newsLang).tiles;
      if (tiles.length >= 2) return (tiles: tiles, sample: false);
    }
    return (tiles: sampleRememberTiles(bn: bn), sample: true);
  }
}

/// Labelled sample Remember facts (only when no real story
/// facts are available). Values are invented for layout preview
/// and every label says so.
List<FactTile> sampleRememberTiles({required bool bn}) => [
      FactTile(
        label: bn ? 'নমুনা: মোটের কত অংশ?' : 'Sample: share of the total?',
        value: '42%',
        displayValue: bn ? '৪২%' : '42%',
        isNumeric: true,
        original: bn
            ? 'নমুনা বাক্য: মোটের ৪২% এই খাতে গেছে।'
            : 'Sample sentence: 42% of the total went to this sector.',
      ),
      FactTile(
        label: bn ? 'নমুনা: বৃদ্ধি কত?' : 'Sample: growth?',
        value: '8%',
        displayValue: bn ? '৮%' : '8%',
        isNumeric: true,
        original: bn
            ? 'নমুনা বাক্য: গত বছরের তুলনায় ৮% বেড়েছে।'
            : 'Sample sentence: it grew 8% year on year.',
      ),
      FactTile(
        label: bn ? 'নমুনা: তারিখ কবে?' : 'Sample: which date?',
        value: '16 December',
        displayValue: bn ? '১৬ ডিসেম্বর' : '16 December',
        isNumeric: false,
        original: bn
            ? 'নমুনা বাক্য: ১৬ ডিসেম্বর দিনটি পালিত হয়।'
            : 'Sample sentence: the day is observed on 16 December.',
      ),
      FactTile(
        label: bn ? 'নমুনা: মূল কথা কী?' : 'Sample: main point?',
        value: bn ? 'নমুনা বিবৃতি' : 'Sample statement',
        displayValue: bn ? 'নমুনা বিবৃতি' : 'Sample statement',
        isNumeric: false,
        original: bn
            ? 'নমুনা বাক্য: এটি শুধু সাজ দেখার জন্য।'
            : 'Sample sentence: this exists only to preview layout.',
      ),
    ];

/// Inert registries for rendering a staged [screenId] tree in
/// the builder — the screens' own builders, real data.
UiEngineRegistries builderRegistriesFor(
    String screenId, BuilderPreviewData data) {
  final state = data.state;
  return switch (screenId) {
    'practice' => practiceSectionRegistries(state: state, inert: true),
    'vocab' => vocabSectionRegistries(state: state, inert: true),
    'english' => englishSectionRegistries(state: state, inert: true),
    'me' => meSectionRegistries(state: state, inert: true),
    'knowledge' => knowledgeSectionRegistries(state: state, inert: true),
    _ =>
      homeSectionRegistries(state: state, edition: data.edition, inert: true),
  };
}

/// Back-compat name (M3): Home preview registries.
UiEngineRegistries builderHomeRegistries(BuilderPreviewData data) =>
    builderRegistriesFor('home', data);

/// A recognizable miniature of one component type for the
/// component browser, rendered through the same builders
/// (containers/groups get sample children so their shape reads;
/// exam sections render through the real ExamDeskSections).
Widget builderComponentPreview(
  BuildContext context, {
  required UiComponentSpec spec,
  required BuilderPreviewData data,
  required bool bn,
  String screenId = 'home',
}) {
  final node = _sampleNodeFor(spec, bn: bn);
  final Widget body;
  if (spec.type.startsWith('exam.')) {
    body = ExamDeskSections(
      state: data.state,
      rootOverride:
          UiNode(id: 'sample-root', type: 'layout.column', children: [node]),
      inert: true,
      embedded: true,
    );
  } else {
    final renderer = UiRenderer(builderRegistriesFor(screenId, data));
    body = Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s12, vertical: AppSpacing.s8),
      child: Builder(builder: (context) => renderer.render(context, node)),
    );
  }
  return AbsorbPointer(
    child: ClipRect(
      child: SizedBox(
        height: 76,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 0,
          maxHeight: 1400,
          child: SizedBox(width: 336, child: body),
        ),
      ),
    ),
  );
}

UiNode _sampleNodeFor(UiComponentSpec spec, {required bool bn}) {
  UiNode heading(String id, String en, String bnText) => UiNode(
        id: id,
        type: 'ui.heading',
        props: {'text': bn ? bnText : en},
      );
  UiNode text(String id, String en, String bnText) => UiNode(
        id: id,
        type: 'ui.text',
        props: {'text': bn ? bnText : en},
      );
  UiNode practiceItem(String id, String target) => UiNode(
        id: id,
        type: 'practice.item',
        props: {'target': target},
        dataBinding: const UiDataBinding('practice.itemStatus'),
        actions: const {'tap': UiActionBinding('practice.open')},
      );
  switch (spec.type) {
    case 'layout.column':
    case 'layout.list':
      return UiNode(id: 'sample', type: spec.type, children: [
        heading('s1', 'First block', 'প্রথম অংশ'),
        text('s2', 'Second block below it.', 'তার নিচে দ্বিতীয় অংশ।'),
      ]);
    case 'layout.row':
      return UiNode(id: 'sample', type: spec.type, children: [
        heading('s1', 'Left', 'বামে'),
        heading('s2', 'Right', 'ডানে'),
      ]);
    case 'layout.grid':
      return UiNode(id: 'sample', type: spec.type, props: const {
        'columns': 2
      }, children: [
        heading('s1', 'One', 'এক'),
        heading('s2', 'Two', 'দুই'),
        heading('s3', 'Three', 'তিন'),
        heading('s4', 'Four', 'চার'),
      ]);
    case 'layout.accordion':
      return UiNode(id: 'sample', type: spec.type, props: {
        'title': bn ? 'ভাঁজযোগ্য শিরোনাম' : 'Expandable title'
      }, children: [
        text('s1', 'Hidden until opened.', 'খুললেই দেখা যাবে।'),
      ]);
    case 'ui.heading':
      return heading('sample', 'Your heading', 'আপনার শিরোনাম');
    case 'ui.text':
      return text('sample', 'Your own line of text.', 'আপনার নিজের লেখা।');
    case 'ui.spacer':
      return const UiNode(
          id: 'sample', type: 'ui.spacer', props: {'height': 28});
    case 'practice.group':
      return UiNode(
        id: 'sample',
        type: spec.type,
        props: {
          'title': 'Remember',
          'title_bn': 'মনে রাখুন',
          'tag': 'Recall',
          'tag_bn': 'মনে',
          'fill': 'sage',
          'initiallyOpen': true,
        },
        children: [
          practiceItem('s1', 'flashcards'),
          practiceItem('s2', 'revision'),
        ],
      );
    case 'practice.item':
      return practiceItem('sample', 'flashcards');
    default:
      // Sections render with real data through their registered
      // builders + default bindings/props.
      return UiNode(
        id: 'sample',
        type: spec.type,
        props: spec.defaultProps,
        dataBinding: spec.defaultDataSource == null
            ? null
            : UiDataBinding(spec.defaultDataSource!),
        actions: {
          for (final e in spec.defaultActions.entries)
            e.key: UiActionBinding(e.value),
        },
      );
  }
}
