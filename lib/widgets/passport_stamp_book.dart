/// A single local revision book shared by story and progress screens.
library;

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

import '../data/entity_passports.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'entity_passport_card.dart';
import 'nirjas_header.dart';

final PassportStampBook sharedStampBook = PassportStampBook();

Future<void> restoreStampBook({PassportStampBook? book}) async {
  const key = 'passport_stamps_v1';
  final target = book ?? sharedStampBook;
  final prefs = await SharedPreferences.getInstance();
  target.onChanged = (values) async {
    try {
      await prefs.setString(key, jsonEncode(values));
    } catch (_) {
      // Retain this session's stamps even when device storage is full.
    }
  };
  try {
    final values = jsonDecode(prefs.getString(key) ?? '{}');
    if (values is Map) target.restore(values);
  } on FormatException {
    // Ignore a damaged book without blocking edition loading.
  }
}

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
