/// Entity Passport card + stamp book view (reference cards, 2026-11-27).
///
/// The standard exam card for an organisation, treaty, person or
/// place: founded/year, HQ, members/role, and the Bangladesh link.
/// A field that could not be verified shows "যাচাই করা যায়নি" /
/// "Not verified" — never a guessed year or HQ.
///
/// Each card collected earns a stamp: tapping "Collect stamp" stamps
/// it in the [PassportStampBook] passed in. The stamp book IS the
/// revision list — [StampBookView] lists stamped cards in stamp
/// order. The book is in-memory in this delivery; persisting it and
/// returning stamped cards through the adaptive review loop needs the
/// small AppState follow-up described in REPORT.md (a new
/// 'passport' review kind — the existing loop only knows 'word',
/// 'recall' and 'mistake').
///
/// The coordinator wires this into the story page; the card takes the
/// [EntityPassport], the [PassportStampBook] and the language in its
/// constructor so wiring is one insertion. UI copy lives in the small
/// const map below (en/bn) — nothing is added to the central strings
/// table.
library;

import 'package:flutter/material.dart';

import '../data/entity_passports.dart';
import '../data/strings.dart';
import 'app_theme.dart';

const Map<String, Map<String, String>> _passportCopy = {
  'en': {
    'passport': 'Entity Passport',
    'collectStamp': 'Collect stamp',
    'stamped': 'Stamped',
    'notVerified': 'Not verified',
    'checkedOn': 'Checked on',
    'source': 'Source',
    'stampBook': 'Stamp book',
    'stampBookEmpty': 'No stamps yet. Tap an entity in a story to '
        'collect its passport.',
    'stampBookHint': 'Your stamped cards. Review them again from here.',
  },
  'bn': {
    'passport': 'পরিচয়পত্র',
    'collectStamp': 'স্ট্যাম্প সংগ্রহ করুন',
    'stamped': 'স্ট্যাম্প পেয়েছে',
    'notVerified': 'যাচাই করা যায়নি',
    'checkedOn': 'যাচাইয়ের তারিখ',
    'source': 'সূত্র',
    'stampBook': 'স্ট্যাম্প বই',
    'stampBookEmpty': 'এখনো কোনো স্ট্যাম্প নেই। সংবাদের কোনো সংস্থা বা '
        'স্থানে চাপ দিয়ে তার পরিচয়পত্র সংগ্রহ করুন।',
    'stampBookHint': 'আপনার স্ট্যাম্প পাওয়া কার্ডগুলো। এখান থেকে আবার '
        'পুনরালোচনা করুন।',
  },
};

String _pc(String lang, String key) =>
    _passportCopy[lang]?[key] ?? _passportCopy['en']![key]!;

/// One passport card. Stamping is local state (the book is passed
/// in, so the coordinator owns one book for the whole app).
class EntityPassportCard extends StatefulWidget {
  final EntityPassport passport;
  final PassportStampBook book;
  final String lang;

  /// Called after a stamp is earned, so the coordinator can refresh
  /// any stamp-book view that is already open.
  final VoidCallback? onStamped;

  const EntityPassportCard({
    super.key,
    required this.passport,
    required this.book,
    required this.lang,
    this.onStamped,
  });

  @override
  State<EntityPassportCard> createState() => _EntityPassportCardState();
}

class _EntityPassportCardState extends State<EntityPassportCard> {
  void _stamp() {
    final earned = widget.book.stamp(widget.passport.id);
    if (earned) {
      setState(() {});
      widget.onStamped?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final p = widget.passport;
    final lang = widget.lang;
    final stamped = widget.book.isStamped(p.id);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s14),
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
              Icon(Icons.badge, size: 18, color: accent),
              const SizedBox(width: AppSpacing.s6),
              Text(
                _pc(lang, 'passport'),
                style: AppType.label.copyWith(fontWeight: FontWeight.w800, color: accent),
              ),
              const Spacer(),
              if (stamped)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceFor(brightness),
                    border: Border.all(
                      color: AppColors.inkFor(brightness),
                      width: AppShapes.hairlineWidth,
                    ),
                    borderRadius: BorderRadius.zero,
                  ),
                  child: Text(
                    _pc(lang, 'stamped'),
                    style: AppType.label.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.successFor(brightness),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            lang == 'bn' ? p.nameBn : p.nameEn,
            style: AppType.title.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.s10),
          for (final field in p.fields)
            _PassportFieldRow(field: field, lang: lang),
          const SizedBox(height: AppSpacing.s6),
          Text(
            // Checked-on date: formatted, never the raw ISO date.
            '${_pc(lang, 'checkedOn')}: '
            '${storyDigits(formatEditionDate(p.checkedOn, lang), lang)}',
            style: AppType.meta.copyWith(color: secondary),
          ),
          const SizedBox(height: AppSpacing.s10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: stamped ? null : _stamp,
              icon: const Icon(Icons.verified, size: 18),
              label: Text(
                stamped
                    ? _pc(lang, 'stamped')
                    : _pc(lang, 'collectStamp'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassportFieldRow extends StatelessWidget {
  final PassportField field;
  final String lang;

  const _PassportFieldRow({required this.field, required this.lang});

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppColors.secondaryFor(Theme.of(context).brightness);
    final label = lang == 'bn' ? field.labelBn : field.labelEn;
    final value = lang == 'bn'
        ? (field.valueBn ?? field.valueEn)
        : (field.valueEn ?? field.valueBn);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppType.label.copyWith(fontWeight: FontWeight.w800, color: secondary),
          ),
          const SizedBox(height: AppSpacing.s2),
          Text(
            field.verified
                ? value!
                : _pc(lang, 'notVerified'),
            style: field.verified
                ? AppType.bodySmall
                // Unverified, so never italic (§5): weight 500 + muted
                // colour carry the distinction instead.
                : AppType.bodySmall.copyWith(
                    fontWeight: FontWeight.w500,
                    color: secondary,
                  ),
          ),
          if (field.verified && field.sourceName.isNotEmpty)
            Text(
              '${_pc(lang, 'source')}: ${field.sourceName}',
              style: AppType.label.copyWith(height: 1.5, color: secondary),
            ),
        ],
      ),
    );
  }
}

/// The stamp book view: the revision list for passports. Lists
/// stamped cards in stamp order; an empty book says so plainly.
class StampBookView extends StatelessWidget {
  final PassportStampBook book;
  final String lang;

  const StampBookView({
    super.key,
    required this.book,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppColors.secondaryFor(Theme.of(context).brightness);
    final stamped = book.stampedPassports();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _pc(lang, 'stampBook'),
          style: AppType.title.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _pc(lang, 'stampBookHint'),
          style: AppType.caption.copyWith(height: 1.6, color: secondary),
        ),
        const SizedBox(height: AppSpacing.s12),
        if (stamped.isEmpty)
          Text(
            _pc(lang, 'stampBookEmpty'),
            style: AppType.bodySmall,
          )
        else
          for (final p in stamped)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s10),
              child: EntityPassportCard(
                passport: p,
                book: book,
                lang: lang,
              ),
            ),
      ],
    );
  }
}
