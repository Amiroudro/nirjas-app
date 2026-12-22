import 'dart:convert';

import 'knowledge_catalog.g.dart';

typedef RowData = Map<String, dynamic>;
final catalog = jsonDecode(knowledgeCatalogJson) as RowData;
final topics = (catalog['topics'] as List).cast<RowData>();
final entities = catalog['entities'] as RowData;
List<RowData> pair(RowData t) => (t['pair'] as List).cast<RowData>();
List<String> source(String key) =>
    (catalog['sources'][key] as List).cast<String>();
final _breaks = RegExp(r'[^A-Za-z0-9\u0980-\u09ff]+');
final _caps = RegExp(r'^[A-Z ]{2,5}$');
String _clean(String s) => s
    .replaceAll('য়', 'য়')
    .replaceAll('ড়', 'ড়')
    .replaceAll('ঢ়', 'ঢ়')
    .replaceAll(_breaks, ' ')
    .trim();

class _Term {
  final String raw;
  final bool exact;
  final List<String> forms;
  _Term(this.raw)
      : exact = _caps.hasMatch(_clean(raw)),
        forms = _forms(raw);
  static List<String> _forms(String term) {
    final clean = _clean(term);
    final key = _caps.hasMatch(clean) ? clean : clean.toLowerCase();
    final suffixes = key.codeUnits.last >= 0x980
        ? const ['', 'র', 'ের', 'এর', 'কে', 'তে', 'ে', 'য়', 'দের']
        : const [''];
    return [for (final suffix in suffixes) ' $key$suffix '];
  }
}

final _rules = {
  for (final t in topics)
    t['id']: [
      for (final rule in (t['triggers'] as List).cast<String>())
        rule.split('+').map(_Term.new).toList()
    ]
};
final _places = {
  for (final e in (catalog['regions'] as RowData).entries)
    _Term(e.key): e.value as String
};

class _Field {
  final String original, folded;
  _Field(String s)
      : original = ' $s ',
        folded = ' ${s.toLowerCase()} ';
  bool has(_Term term) =>
      term.forms.any((term.exact ? original : folded).contains);
}

/// Check each language and field independently. A compound rule cannot
/// combine a headline from one language with a translated summary.
class ReferenceIndex {
  final List<_Field> _fields;
  final List<String> hints;
  ReferenceIndex(List<String?> fields, {this.hints = const []})
      : _fields = fields
            .whereType<String>()
            .map(_clean)
            .where((s) => s.isNotEmpty)
            .map(_Field.new)
            .toList();
  late final List<RowData> matched = _match();
  List<RowData> _match() {
    final result = <RowData>[];
    for (final field in _fields) {
      for (final t in topics) {
        if (!result.contains(t) &&
            _rules[t['id']]!.any((rule) => rule.every(field.has))) {
          result.add(t);
          if (result.length == 3) break;
        }
      }
      if (result.length == 3) break;
    }
    // Only accept an engine ordering if all IDs still match this article.
    if (hints.length == result.length &&
        hints.toSet().length == result.length &&
        result.every((t) => hints.contains(t['id']))) {
      result.sort(
          (a, b) => hints.indexOf(a['id']).compareTo(hints.indexOf(b['id'])));
    }
    return List.unmodifiable(result);
  }

  bool mentions(String s) {
    if (_clean(s).isEmpty) return false;
    final term = _Term(s);
    return _fields.any((field) => field.has(term));
  }

  late final Map<String, String> places = {
    for (final e in _places.entries)
      if (_fields.any((f) => f.has(e.key))) e.key.raw: e.value
  };
  late final Set<String> placeLabels = {
    for (final name in places.keys)
      if (!const {'Bangladesh', 'Bangladeshi', 'Dhaka', 'বাংলাদেশ', 'ঢাকা'}
          .contains(name))
        catalog['placeGroups'][name] as String? ?? name,
  };
  Set<String> get regions => places.values.toSet();
  bool get international => placeLabels.isNotEmpty;
}
