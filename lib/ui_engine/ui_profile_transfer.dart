/// Portable design-profile export / safe import (M3).
///
/// Export envelope (`.nirjas-profile.json`):
/// ```json
/// {
///   "format": "nirjas-design-profile",
///   "format_version": 1,
///   "exported_at": "2026-12-18T…Z",
///   "app": "nirjas",
///   "profile": { …UiProfile document… },
///   "integrity": {"algorithm": "sha256", "digest": "…"}
/// }
/// ```
/// The digest covers the canonical JSON of `profile`. Export
/// contains appearance data only — by construction it cannot
/// carry bookmarks, learning progress, history, account or
/// article data (proven by test).
///
/// Import NEVER trusts the file: size/depth/node limits first,
/// then structure, format/schema versions, component/action/
/// data-source allowlists, style validation, appearance
/// allowlists, and the Remember semantic presentation rules.
/// Unsupported values are dropped and reported; fatal problems
/// reject the whole file with a clear reason. Imported data is
/// never executed and cannot register actions or bypass
/// allowlists. The caller shows a preview and requires explicit
/// confirmation before anything is stored or activated.
library;

import 'dart:convert';

import 'default_profile.dart';
import 'design_profile.dart';
import 'ui_component_spec.dart';
import 'ui_node.dart';

const String kProfileExportFormat = 'nirjas-design-profile';

/// Hard cap on an imported file (profiles are a few KB).
const int kProfileImportMaxBytes = 256 * 1024;

/// Canonical JSON: sorted keys, compact separators. Used for
/// the integrity digest so key order never matters.
String canonicalJson(Object? value) {
  if (value == null || value is bool) {
    return jsonEncode(value);
  }
  if (value is num) {
    // Total: a non-finite number (JSON `1e999` decodes to
    // Infinity) must never throw here; it canonicalizes to
    // null, so the integrity digest simply will not match.
    return value.isFinite ? jsonEncode(value) : 'null';
  }
  if (value is String) return jsonEncode(value);
  if (value is List) return '[${value.map(canonicalJson).join(',')}]';
  if (value is Map) {
    final keys = [
      for (final k in value.keys)
        if (k is String) k
    ]..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${canonicalJson(value[k])}').join(',')}}';
  }
  return 'null';
}

/// Serializes [profile] as a portable export document.
/// The profile id is preserved as provenance; import always
/// assigns a fresh local id, so sharing never overwrites an
/// existing profile.
String exportDesignProfile(UiProfile profile, {DateTime? exportedAt}) {
  // Conditional format version (P3): 2 only when the profile
  // uses P3-only content, so simple profiles stay importable by
  // v1.6.1 and P3 profiles get its clear "update the app" gate
  // instead of silently losing screens.
  final formatVersion = requiredProfileFormatVersion(profile);
  final doc = profile.copyWith(formatVersion: formatVersion).toJson();
  final envelope = {
    'format': kProfileExportFormat,
    'format_version': formatVersion,
    'exported_at': (exportedAt ?? DateTime.now().toUtc()).toIso8601String(),
    'app': 'nirjas',
    'profile': doc,
    'integrity': {
      'algorithm': 'sha256',
      'digest': sha256Hex(utf8.encode(canonicalJson(doc))),
    },
  };
  return const JsonEncoder.withIndent('  ').convert(envelope);
}

/// Suggested export filename for [profile] (ASCII-safe).
String designProfileFileName(UiProfile profile) {
  final slug = profile.name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return '${slug.isEmpty ? 'nirjas-design' : slug}.nirjas-profile.json';
}

/// Result of validating an imported file. [profile] is the
/// sanitized profile ready for preview (not yet stored);
/// [dropped] lists everything removed or repaired so the
/// preview can tell the reader exactly what will change.
class ProfileImportResult {
  final UiProfile? profile;
  final List<UiConfigIssue> issues;
  final List<String> dropped;

  /// Fatal reason in plain language, when [profile] is null.
  final String? errorEn;
  final String? errorBn;

  const ProfileImportResult({
    this.profile,
    this.issues = const [],
    this.dropped = const [],
    this.errorEn,
    this.errorBn,
  });

  bool get ok => profile != null;
}

ProfileImportResult _reject(String en, String bn,
        [List<UiConfigIssue> issues = const []]) =>
    ProfileImportResult(issues: issues, errorEn: en, errorBn: bn);

/// Maximum bracket nesting in [text], computed iteratively
/// and ignoring brackets inside strings. Bounds every later
/// recursive step (decode, canonicalize, parse).
int _jsonNestingDepth(String text) {
  var depth = 0;
  var maxDepth = 0;
  var inString = false;
  var escaped = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        inString = false;
      }
      continue;
    }
    if (c == '"') {
      inString = true;
    } else if (c == '{' || c == '[') {
      depth++;
      if (depth > maxDepth) maxDepth = depth;
    } else if (c == '}' || c == ']') {
      if (depth > 0) depth--;
    }
  }
  return maxDepth;
}

/// Iterative non-finite scan (depth already bounded above).
bool _containsNonFinite(Object? root) {
  final stack = <Object?>[root];
  while (stack.isNotEmpty) {
    final v = stack.removeLast();
    if (v is num && !v.isFinite) return true;
    if (v is Map) stack.addAll(v.values);
    if (v is List) stack.addAll(v);
  }
  return false;
}

/// Validates + sanitizes imported profile [text]. Never throws.
/// [paletteIds]/[fontFamilies] are the host allowlists for the
/// appearance snapshot; component/action/data/screen allowlists
/// default to the registered sets and can be extended by hosts
/// that register more screens (P4).
ProfileImportResult importDesignProfile(
  String text, {
  required Set<String> paletteIds,
  required Set<String> fontFamilies,
  Set<String> componentTypes = kUiKnownComponentTypes,
  Set<String> actionIds = kUiKnownActionIds,
  Set<String> dataSources = kUiKnownDataSources,
  Set<String> screens = kUiKnownScreens,
}) {
  if (utf8.encode(text).length > kProfileImportMaxBytes) {
    return _reject(
      'This file is too large to be a design profile.',
      'এই ফাইলটি ডিজাইন প্রোফাইলের জন্য অনেক বড়।',
    );
  }
  // Depth pre-scan (P3 M5): a 256 KB file can still nest tens
  // of thousands of brackets, which would stack-overflow the
  // decoder/canonicalizer. Scan iteratively, string-aware,
  // before any recursive parsing. Real profiles nest < 30.
  if (_jsonNestingDepth(text) > 64) {
    return _reject(
      'This file is nested far too deeply to be a design profile.',
      'এই ফাইলটি ডিজাইন প্রোফাইলের জন্য অতিরিক্ত গভীরে সাজানো।',
    );
  }
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } catch (_) {
    return _reject(
      'This file is not valid JSON, so it cannot be a design profile.',
      'এই ফাইলটি সঠিক JSON নয়, তাই এটি ডিজাইন প্রোফাইল হতে পারে না।',
    );
  }
  if (decoded is! Map) {
    return _reject(
      'This file does not contain a design profile.',
      'এই ফাইলে কোনো ডিজাইন প্রোফাইল নেই।',
    );
  }
  // Non-finite numbers (`1e999` → Infinity) anywhere in the
  // document: reject cleanly instead of letting them reach
  // the digest, parser or renderer (P3 M5).
  if (_containsNonFinite(decoded)) {
    return _reject(
      'This profile contains an invalid number and cannot be imported.',
      'এই প্রোফাইলে একটি ভুল সংখ্যা আছে, আমদানি করা যাচ্ছে না।',
    );
  }

  // Envelope (current exports) or a bare profile document
  // (hand-written / older tooling) are both accepted; anything
  // claiming to be our format must match it.
  Object? profileDoc = decoded;
  final format = decoded['format'];
  if (format != null) {
    if (format != kProfileExportFormat) {
      return _reject(
        'This file is a different kind of document, not a Nirjas design profile.',
        'এই ফাইলটি অন্য ধরনের নথি, নির্যাসের ডিজাইন প্রোফাইল নয়।',
      );
    }
    final fv = decoded['format_version'];
    if (fv is! int || fv < 0) {
      return _reject(
        'This profile file is damaged or incomplete and cannot be imported.',
        'এই প্রোফাইল ফাইলটি ক্ষতিগ্রস্ত বা অসম্পূর্ণ, আমদানি করা যাচ্ছে না।',
      );
    }
    if (fv > kUiMaxSupportedFormatVersion) {
      return _reject(
        'This profile was made by a newer version of Nirjas. Update the app to import it.',
        'এই প্রোফাইলটি নির্যাসের নতুন সংস্করণে তৈরি। আমদানি করতে অ্যাপটি আপডেট করুন।',
      );
    }
    profileDoc = decoded['profile'];
    if (profileDoc is! Map) {
      return _reject(
        'This file does not contain a design profile.',
        'এই ফাইলে কোনো ডিজাইন প্রোফাইল নেই।',
      );
    }
    final integrity = decoded['integrity'];
    if (integrity is! Map ||
        integrity['algorithm'] != 'sha256' ||
        integrity['digest'] is! String) {
      return _reject(
        'This file appears damaged or changed after export (integrity check failed).',
        'ফাইলটি ক্ষতিগ্রস্ত বা রপ্তানির পর বদলানো হয়েছে বলে মনে হচ্ছে (যাচাই ব্যর্থ)।',
      );
    }
    {
      final expected = sha256Hex(utf8.encode(canonicalJson(profileDoc)));
      if (expected != (integrity['digest'] as String).toLowerCase()) {
        return _reject(
          'This file appears damaged or changed after export (integrity check failed).',
          'ফাইলটি ক্ষতিগ্রস্ত বা রপ্তানির পর বদলানো হয়েছে বলে মনে হচ্ছে (যাচাই ব্যর্থ)।',
        );
      }
    }
  }

  final parsed = parseUiProfile(profileDoc);
  if (parsed.profile == null) {
    final newer = parsed.issues.any((i) => i.message.contains('newer'));
    return _reject(
      newer
          ? 'This profile needs a newer version of Nirjas. Update the app to import it.'
          : 'This profile is damaged or incomplete and cannot be imported.',
      newer
          ? 'এই প্রোফাইলের জন্য নির্যাসের নতুন সংস্করণ দরকার। অ্যাপটি আপডেট করুন।'
          : 'এই প্রোফাইলটি ক্ষতিগ্রস্ত বা অসম্পূর্ণ, আমদানি করা যাচ্ছে না।',
      parsed.issues,
    );
  }

  final issues = List<UiConfigIssue>.of(parsed.issues);
  final dropped = <String>[];
  var profile = parsed.profile!;

  // --- Allowlist + spec sanitization (P3 M2) ------------------
  // Spec-registry checks on top of the allowlists: nesting
  // matrix, singleton extras, locked visibility repair, props
  // schema, data/action compatibility, and stripping any
  // host-authority metadata claims (locking is code metadata,
  // never document data). Everything removed is reported.
  UiNode? rememberGuard(UiNode node) {
    // Remember semantic guard: a kind template may only be
    // replaced by a presentation its semantics allow (a growth
    // rate never becomes a share donut).
    if (!node.id.startsWith('remember.kind.')) return node;
    final kind = node.id.substring('remember.kind.'.length);
    final allowed = rememberReplacementAllowed[kind];
    final replacement = node.type.startsWith('remember.tile.')
        ? node.type.substring('remember.tile.'.length)
        : null;
    if (allowed == null || replacement == null) {
      dropped.add('remember kind "$kind"');
      return null;
    }
    if (!allowed.contains(replacement)) {
      dropped.add(
          'presentation "$replacement" for $kind (not allowed for its meaning)');
      return node.copyWith(type: 'remember.tile.$kind');
    }
    return node;
  }

  final cleanScreens = <String, UiScreenLayout>{};
  for (final entry in profile.screens.entries) {
    if (!screens.contains(entry.key)) {
      dropped.add('screen "${entry.key}"');
      continue;
    }
    final root = sanitizeUiTree(
      entry.key,
      entry.value.root,
      dropped: dropped,
      componentTypes: componentTypes,
      actionIds: actionIds,
      dataSources: dataSources,
      preTransform: entry.key == 'remember' ? rememberGuard : null,
    );
    if (root != null) {
      cleanScreens[entry.key] = UiScreenLayout(entry.key, root);
    }
  }
  if (cleanScreens.isEmpty) {
    return _reject(
      'Nothing in this profile is supported by this version of Nirjas.',
      'এই প্রোফাইলের কিছুই নির্যাসের এই সংস্করণে সমর্থিত নয়।',
      issues,
    );
  }

  // Appearance against host allowlists; nav is not importable
  // (navigation structure is app-owned until P5).
  final appearance = profile.appearance(
      paletteIds: paletteIds, fontFamilies: fontFamilies, issues: issues);
  for (final issue in issues) {
    if (issue.message.contains('ignored')) dropped.add(issue.message);
  }
  if (profile.nav.isNotEmpty) {
    dropped.add('navigation structure (not importable)');
  }
  // Import is a trust boundary (P3 M5): only the appearance
  // snapshot may ride in theme_overrides. Unknown keys — which
  // could smuggle bookmarks/learning/personal data through an
  // import → re-export round-trip — drop with a report, even
  // though local documents carry them for forward compatibility.
  for (final key in profile.themeOverrides.keys) {
    if (key != 'appearance') {
      dropped.add('theme override "$key" (not importable)');
    }
  }
  profile = profile
      .copyWith(screens: cleanScreens, nav: const {}, themeOverrides: const {})
      .withAppearance(appearance);
  if (profile.profileId == kUiDefaultProfileId) {
    // An import can never become or overwrite the default.
    profile = profile.copyWith(profileId: 'imported');
  }
  return ProfileImportResult(
      profile: profile, issues: issues, dropped: dropped);
}

// --- SHA-256 (pure Dart, no dependency) -----------------------
// Standard FIPS 180-4 implementation; verified against known
// test vectors in test/m3_design_profiles_test.dart.

const List<int> _shaK = [
  0x428a2f98,
  0x71374491,
  0xb5c0fbcf,
  0xe9b5dba5,
  0x3956c25b,
  0x59f111f1,
  0x923f82a4,
  0xab1c5ed5,
  0xd807aa98,
  0x12835b01,
  0x243185be,
  0x550c7dc3,
  0x72be5d74,
  0x80deb1fe,
  0x9bdc06a7,
  0xc19bf174,
  0xe49b69c1,
  0xefbe4786,
  0x0fc19dc6,
  0x240ca1cc,
  0x2de92c6f,
  0x4a7484aa,
  0x5cb0a9dc,
  0x76f988da,
  0x983e5152,
  0xa831c66d,
  0xb00327c8,
  0xbf597fc7,
  0xc6e00bf3,
  0xd5a79147,
  0x06ca6351,
  0x14292967,
  0x27b70a85,
  0x2e1b2138,
  0x4d2c6dfc,
  0x53380d13,
  0x650a7354,
  0x766a0abb,
  0x81c2c92e,
  0x92722c85,
  0xa2bfe8a1,
  0xa81a664b,
  0xc24b8b70,
  0xc76c51a3,
  0xd192e819,
  0xd6990624,
  0xf40e3585,
  0x106aa070,
  0x19a4c116,
  0x1e376c08,
  0x2748774c,
  0x34b0bcb5,
  0x391c0cb3,
  0x4ed8aa4a,
  0x5b9cca4f,
  0x682e6ff3,
  0x748f82ee,
  0x78a5636f,
  0x84c87814,
  0x8cc70208,
  0x90befffa,
  0xa4506ceb,
  0xbef9a3f7,
  0xc67178f2,
];

String sha256Hex(List<int> input) {
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xFFFFFFFF;
  final h = <int>[
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  final bitLength = input.length * 8;
  final padded = List<int>.of(input)..add(0x80);
  while (padded.length % 64 != 56) {
    padded.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    padded.add((bitLength >> (8 * i)) & 0xFF);
  }
  final w = List<int>.filled(64, 0);
  for (var chunk = 0; chunk < padded.length; chunk += 64) {
    for (var i = 0; i < 16; i++) {
      final j = chunk + i * 4;
      w[i] = (padded[j] << 24) |
          (padded[j + 1] << 16) |
          (padded[j + 2] << 8) |
          padded[j + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ (~e & g);
      final t1 = (hh + s1 + ch + _shaK[i] + w[i]) & 0xFFFFFFFF;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xFFFFFFFF;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xFFFFFFFF;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xFFFFFFFF;
    }
    h[0] = (h[0] + a) & 0xFFFFFFFF;
    h[1] = (h[1] + b) & 0xFFFFFFFF;
    h[2] = (h[2] + c) & 0xFFFFFFFF;
    h[3] = (h[3] + d) & 0xFFFFFFFF;
    h[4] = (h[4] + e) & 0xFFFFFFFF;
    h[5] = (h[5] + f) & 0xFFFFFFFF;
    h[6] = (h[6] + g) & 0xFFFFFFFF;
    h[7] = (h[7] + hh) & 0xFFFFFFFF;
  }
  return h.map((x) => x.toRadixString(16).padLeft(8, '0')).join();
}
