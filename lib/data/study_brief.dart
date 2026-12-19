/// Additive v1 study material. Invalid optional data never blocks a story.
class StudyLink {
  final Uri uri;
  final String reason;
  final String anchor;
  const StudyLink(this.uri, this.reason, this.anchor);
}

class StudyPrompt {
  final String question, answer, distinction;
  const StudyPrompt(this.question, this.answer, this.distinction);
}

class StudyBrief {
  final String status;
  final List<StudyLink> reports;
  final Map<String, StudyPrompt> prompts;
  final Uri? reference;
  final String? publisher;

  const StudyBrief._(
    this.status,
    this.reports,
    this.prompts,
    this.reference,
    this.publisher,
  );

  static Uri? _uri(dynamic v) {
    if (v is! String ||
        v.length > 2048 ||
        RegExp(r'[\s\\\x00-\x1f]').hasMatch(v)) {
      return null;
    }
    final u = Uri.tryParse(v);
    if (u == null ||
        u.scheme != 'https' ||
        u.userInfo.isNotEmpty ||
        u.hasPort ||
        !RegExp(r'^(?:[a-z0-9-]+\.)+[a-z]{2,}$').hasMatch(u.host)) {
      return null;
    }
    return u;
  }

  static bool _valid(dynamic s) =>
      s is String &&
      s.trim().isNotEmpty &&
      s.length <= 600 &&
      !RegExp(r'[\x00-\x1f\x7f]').hasMatch(s);

  static StudyBrief? parse(dynamic raw) {
    if (raw is! Map || raw['version'] != 1) return null;
    var status = raw['status'];
    if (!const {
      'single-source',
      'unconfirmed',
      'conflict',
      'corroborated',
    }.contains(status)) {
      return null;
    }
    final links = <StudyLink>[];
    final rows = raw['reports'];
    final reasons = status == 'conflict'
        ? const {'negation', 'figures'}
        : status == 'corroborated'
            ? const {'wording', 'shared_figures'}
            : const <String>{};
    if (rows is List) {
      // Scan a bounded prefix, but collect up to 3 VALID links:
      // taking 3 rows before filtering let invalid rows crowd out
      // a valid comparison report.
      for (final r in rows.take(50)) {
        if (links.length >= 3) break;
        if (r is! Map ||
            !reasons.contains(r['reason']) ||
            !const {'headline', 'lead'}.contains(r['anchor'])) {
          continue;
        }
        final u = _uri(r['url']);
        if (u != null && !links.any((l) => l.uri.host == u.host)) {
          links.add(StudyLink(u, r['reason'], r['anchor']));
        }
      }
    }
    if (reasons.isNotEmpty && links.isEmpty) status = 'unconfirmed';
    final prompts = <String, StudyPrompt>{};
    Uri? reference;
    String? publisher;
    final lesson = raw['lesson'];
    if (lesson is Map && _valid(lesson['publisher'])) {
      reference = _uri(lesson['url']);
      if (reference != null) {
        publisher = lesson['publisher'];
        for (final lang in ['bn', 'en']) {
          final q = lesson[lang];
          if (q is Map &&
              [q['question'], q['answer'], q['distinction']].every(_valid)) {
            prompts[lang] = StudyPrompt(
              q['question'],
              q['answer'],
              q['distinction'],
            );
          }
        }
      }
    }
    return StudyBrief._(status, links, prompts, reference, publisher);
  }
}
