/// Shared, in-memory Entity Passport stamp book (merge wiring,
/// 2026-11-27).
///
/// ONE book for the whole app: the story page's passport cards and
/// the Learn / Progress stamp-book entries all stamp into this one
/// instance, so a stamp earned on a story shows up in the book.
///
/// FOLLOW-UP (persistence): stamps live only in memory for now.
/// `AppState` has no `passportStamps` yet, so stamps are lost when
/// the app restarts. When that field lands, point this at it instead
/// of this in-memory book — do not invent a second store.
library;

import 'package:flutter/material.dart';

import '../data/entity_passports.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'entity_passport_card.dart';
import 'nirjas_header.dart';

final PassportStampBook sharedStampBook = PassportStampBook();

/// Minimal entry-point screen for the stamp book: the builder
/// supplied [StampBookView] (a widget, not a screen), so this thin
/// Scaffold is the only new piece — it adds no data of its own.
class StampBookScreen extends StatelessWidget {
  final AppState state;

  const StampBookScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    return Scaffold(
      appBar: NirjasAppBar(title: lang == 'bn' ? 'পাসপোর্ট স্ট্যাম্প বই' : 'Passport Stamp Book'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            StampBookView(book: sharedStampBook, lang: lang),
          ],
        ),
      ),
    );
  }
}
