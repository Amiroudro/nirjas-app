/// Living Facts badge (features 7–9, 2026-11-27).
///
/// Shows ONLY for a fact that was genuinely replaced: the ledger entry
/// is volatile AND flagged superseded AND its replacement exists in the
/// same ledger. The badge always says WHAT changed — old value →
/// new value, with the new source and date — never a bare "updated".
/// A non-volatile fact, a current fact, or a superseded entry whose
/// replacement is missing shows nothing at all.
///
/// Matching story text to a superseded entry is by the entry's
/// [FactLedgerEntry.matchTokens]: Bengali digits are normalised to
/// Latin and commas stripped before comparing, so "১২,৫০০" matches
/// the token "12500". No fuzzy text similarity, no invented values.
///
/// UI copy lives in the small const map below (en/bn, keyed off the
/// caller's lang) — nothing is added to the central strings table.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../models.dart';
import 'app_theme.dart';

const Map<String, Map<String, String>> _livingFactsCopy = {
  'en': {
    'updated': 'Updated',
    'changedTo': 'Changed to',
    'newSource': 'New source',
    'asOf': 'as of',
    'reviewAgain': 'This fact changed. It is back in your revision queue.',
  },
  'bn': {
    'updated': 'হালনাগাদ হয়েছে',
    'changedTo': 'নতুন মান',
    'newSource': 'নতুন সূত্র',
    'asOf': 'তারিখ',
    'reviewAgain': 'এই তথ্যটি বদলেছে। এটি আবার আপনার পুনরালোচনায় ফিরেছে।',
  },
};

String _lf(String lang, String key) =>
    _livingFactsCopy[lang]?[key] ?? _livingFactsCopy['en']![key]!;

/// Normalises digits for matching: Bengali digits → Latin, commas
/// and spaces stripped, lower-cased. "১২,৫০০" and "12,500" both
/// become "12500".
String normalizeFactDigits(String text) {
  final buf = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x09E6 && rune <= 0x09EF) {
      buf.writeCharCode(0x0030 + (rune - 0x09E6));
    } else if (rune == 0x002C || rune == 0x0020) {
      // Skip commas and spaces: "12,500" matches "12500".
    } else {
      buf.writeCharCode(rune);
    }
  }
  return buf.toString().toLowerCase();
}

/// The replacement entry for [entry], or null when there is no
/// genuine replacement: entry not volatile, not superseded, no
/// replaced_by, or the id is not in [entries].
FactLedgerEntry? findLivingFactsReplacement(
  List<FactLedgerEntry> entries,
  FactLedgerEntry entry,
) {
  if (!entry.hasReplacement) return null;
  for (final e in entries) {
    if (e.id == entry.replacedBy) return e;
  }
  return null;
}

/// Superseded ledger entries whose old value appears in [text]
/// (via match tokens) and whose replacement exists. Empty when
/// nothing genuinely changed — the caller then shows no badge.
List<FactLedgerEntry> supersededEntriesForFact(
  String text,
  List<FactLedgerEntry> entries,
) {
  if (text.trim().isEmpty) return const [];
  final hay = normalizeFactDigits(text);
  final out = <FactLedgerEntry>[];
  for (final entry in entries) {
    if (findLivingFactsReplacement(entries, entry) == null) continue;
    if (entry.matchTokens.isEmpty) continue;
    final hit = entry.matchTokens.any(
      (t) => hay.contains(normalizeFactDigits(t)),
    );
    if (hit) out.add(entry);
  }
  return out;
}

/// The "Updated" badge: old value → new value, new source + date.
///
/// [oldEntry] is the superseded entry, [newEntry] its replacement
/// (found via [findLivingFactsReplacement] — never constructed by
/// hand in the UI). The claim shown is the entry's claim in [lang]
/// (English when the ledger carries one, else Bengali).
class LivingFactsBadge extends StatelessWidget {
  final FactLedgerEntry oldEntry;
  final FactLedgerEntry newEntry;
  final String lang;

  const LivingFactsBadge({
    super.key,
    required this.oldEntry,
    required this.newEntry,
    required this.lang,
  });

  String _claim(FactLedgerEntry e) =>
      (lang == 'en' && e.claimEn != null && e.claimEn!.trim().isNotEmpty)
          ? e.claimEn!
          : e.claimBn;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.surfaceFor(brightness),
        border: Border.all(
          color: AppColors.inkFor(brightness),
          width: AppShapes.hairlineWidth,
        ),
        borderRadius: BorderRadius.zero,
        boxShadow: AppShadows.forBrightness(brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.update, size: 18, color: accent),
              const SizedBox(width: AppSpacing.s6),
              Text(
                _lf(lang, 'updated'),
                style: AppType.chip.copyWith(fontWeight: FontWeight.w800, color: accent),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s6),
          Text(
            '${_claim(oldEntry)}  →  ${_claim(newEntry)}',
            style: AppType.bodySmall,
            textAlign: TextAlign.justify,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            '${_lf(lang, 'newSource')}: '
            '${newEntry.sourceName ?? newEntry.sourceUrl} · '
            // The as-of date is formatted, never raw ISO.
            '${_lf(lang, 'asOf')} '
            '${storyDigits(formatEditionDate(newEntry.asOf, lang), lang)}',
            style: AppType.meta.copyWith(height: 1.6, color: secondary),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            _lf(lang, 'reviewAgain'),
            style: AppType.meta.copyWith(height: 1.6, color: secondary),
            textAlign: TextAlign.justify,
          ),
        ],
      ),
    );
  }
}
