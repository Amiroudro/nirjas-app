/// Generated story-banner artwork.
///
/// Why generated and not photos: the app is offline, free and
/// rights-careful. A publisher's photo is not ours to copy, and
/// hotlinking breaks offline. This painter draws a distinct, on-brand
/// illustration per section from the §4 tokens alone (accent fill,
/// sage / sky / sand motif) — zero bytes in the APK, works offline,
/// no licence question. A real licensed photo can still take over: see
/// StoryBanner in story_detail_screen.dart (image first, art second).
///
/// Phase 3: the art is a standalone decorative strip, never behind
/// text (story detail and the home hero both lay the text on a flat
/// accent fill and put this strip below it). The fill is flat accent;
/// there is no gradient wash and no white overlay layer.
///
/// Each section gets its own motif:
///   Economy & Banking  rising bars + coin ring
///   Bangladesh         delta river lines + sun
///   World              globe meridians
///   Politics           columns / arches
///   Technology         circuit grid + nodes
///   Jobs & Education   open-book spread + rising steps
///
/// Same (section, seed) always paints the same picture, so a story's
/// banner never changes between launches.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/sections.dart';
import '../widgets/app_theme.dart';

/// Which motif a section uses. Unknown sections fall back to
/// [BannerMotif.delta] (Bangladesh), matching [sectionFor]'s fallback.
enum BannerMotif { bars, delta, globe, columns, circuit, book }

BannerMotif motifForSection(String section) {
  switch (section) {
    case 'Economy & Banking':
      return BannerMotif.bars;
    case 'World':
      return BannerMotif.globe;
    case 'Politics':
      return BannerMotif.columns;
    case 'Technology':
      return BannerMotif.circuit;
    case 'Jobs & Education':
      return BannerMotif.book;
    default:
      return BannerMotif.delta;
  }
}

/// A stable small integer from a string (FNV-1a, 32-bit), so the same
/// story id always yields the same variation. `String.hashCode` is not
/// guaranteed stable across runs, so it is not used.
int stableSeed(String s) {
  var h = 0x811C9DC5;
  for (final unit in s.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// The painter. The motif occupies the right ~60% of the box by
/// design; everything is a §4 token on a flat accent fill. No text is
/// ever laid over the art — callers put text on the flat fill above
/// the strip, or (onboarding, world explorer) at the bottom-left
/// over the flat part of the fill.
class BannerArtPainter extends CustomPainter {
  final BannerMotif motif;
  final int seed;
  final Brightness brightness;

  const BannerArtPainter({
    required this.motif,
    required this.seed,
    required this.brightness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final base = AppColors.primaryFor(brightness);
    // Motif tones: sage and sky shapes with one sand pop, all §4
    // tokens, all solid (no alpha, no gradient, no overlay layer).
    final tint = AppColors.sageFor(brightness);
    final tint2 = AppColors.skyFor(brightness);
    final pop = AppColors.sandFor(brightness);
    final rnd = math.Random(seed);

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Flat accent fill (§4): the strip is one solid token colour.
    canvas.drawRect(Offset.zero & size, Paint()..color = base);

    final w = size.width;
    final h = size.height;
    final art = Rect.fromLTWH(w * 0.38, 0, w * 0.62, h);

    switch (motif) {
      case BannerMotif.bars:
        _bars(canvas, art, tint, tint2, pop, rnd);
      case BannerMotif.delta:
        _delta(canvas, art, tint, tint2, pop, rnd);
      case BannerMotif.globe:
        _globe(canvas, art, tint, tint2, pop);
      case BannerMotif.columns:
        _columns(canvas, art, tint, tint2, pop, rnd);
      case BannerMotif.circuit:
        _circuit(canvas, art, tint, tint2, pop, rnd);
      case BannerMotif.book:
        _book(canvas, art, tint, tint2, pop);
    }
    canvas.restore(); // clip
  }

  void _bars(Canvas c, Rect r, Color t, Color t2, Color pop, math.Random rnd) {
    const n = 7;
    final gap = r.width * 0.035;
    final bw = (r.width - gap * (n + 1)) / n;
    final paint = Paint();
    for (var i = 0; i < n; i++) {
      // Rising trend with a little seeded wobble.
      final frac =
          0.25 + 0.65 * (i / (n - 1)) + (rnd.nextDouble() - 0.5) * 0.12;
      final bh = r.height * frac.clamp(0.15, 0.95);
      final x = r.left + gap + i * (bw + gap);
      paint.color = i == n - 1 ? pop : (i.isEven ? t : t2);
      c.drawRect(Rect.fromLTWH(x, r.bottom - bh, bw, bh), paint);
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = t2;
    c.drawCircle(
      Offset(r.left + r.width * 0.2, r.height * 0.28),
      r.height * 0.16,
      ring,
    );
    c.drawCircle(
      Offset(r.left + r.width * 0.2, r.height * 0.28),
      r.height * 0.09,
      ring,
    );
  }

  void _delta(Canvas c, Rect r, Color t, Color t2, Color pop, math.Random rnd) {
    final sun = Paint()..color = pop;
    c.drawCircle(
      Offset(r.right - r.width * 0.22, r.height * 0.3),
      r.height * 0.11,
      sun,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    // Branching river lines fanning toward the bottom edge.
    for (var i = 0; i < 6; i++) {
      line.color = i.isEven ? t : t2;
      final startX =
          r.left + r.width * (0.05 + 0.1 * i) + rnd.nextDouble() * 10;
      final path = Path()..moveTo(startX, r.height * 0.45);
      path.cubicTo(
        startX + 30,
        r.height * 0.6,
        startX - 20 + rnd.nextDouble() * 40,
        r.height * 0.75,
        startX + (i - 2.5) * 22,
        r.height,
      );
      c.drawPath(path, line);
    }
  }

  void _globe(Canvas c, Rect r, Color t, Color t2, Color pop) {
    final centre = Offset(r.left + r.width * 0.55, r.height * 0.5);
    final radius = r.height * 0.58;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = t2;
    c.drawCircle(centre, radius, p);
    for (var i = 1; i <= 3; i++) {
      c.drawOval(
        Rect.fromCenter(
          center: centre,
          width: radius * 2 * (i / 4),
          height: radius * 2,
        ),
        p..color = i.isOdd ? t : t2,
      );
    }
    for (var i = -2; i <= 2; i++) {
      final y = centre.dy + i * radius * 0.35;
      final half = math.sqrt(
        math.max(0, radius * radius - math.pow(y - centre.dy, 2)),
      );
      c.drawLine(
        Offset(centre.dx - half, y),
        Offset(centre.dx + half, y),
        p..color = t,
      );
    }
    c.drawCircle(
      Offset(centre.dx + radius * 0.45, centre.dy - radius * 0.35),
      6,
      Paint()..color = pop,
    );
  }

  void _columns(
    Canvas c,
    Rect r,
    Color t,
    Color t2,
    Color pop,
    math.Random rnd,
  ) {
    final base = r.bottom;
    final colW = r.width * 0.09;
    final top = r.height * 0.28;
    final p = Paint();
    for (var i = 0; i < 5; i++) {
      final x = r.left + r.width * 0.12 + i * r.width * 0.16;
      p.color = i == 2 ? pop : (i.isEven ? t : t2);
      c.drawRect(Rect.fromLTWH(x, top, colW, base - top), p);
    }
    p.color = t2;
    // Pediment slab and plinth.
    c.drawRect(
      Rect.fromLTWH(r.left + r.width * 0.06, top - 14, r.width * 0.9, 10),
      p,
    );
    p.color = t;
    c.drawRect(
      Rect.fromLTWH(r.left + r.width * 0.04, base - 12, r.width * 0.94, 12),
      p,
    );
  }

  void _circuit(
    Canvas c,
    Rect r,
    Color t,
    Color t2,
    Color pop,
    math.Random rnd,
  ) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = t2;
    final dot = Paint()..color = t;
    final nodes = <Offset>[];
    for (var i = 0; i < 9; i++) {
      nodes.add(
        Offset(
          r.left + r.width * (0.08 + 0.1 * i),
          r.height * (0.2 + 0.6 * rnd.nextDouble()),
        ),
      );
    }
    for (var i = 0; i < nodes.length - 1; i++) {
      final a = nodes[i];
      final b = nodes[i + 1];
      // Right-angled traces.
      c.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, a.dy)
          ..lineTo(b.dx, b.dy),
        line,
      );
    }
    for (var i = 0; i < nodes.length; i++) {
      c.drawCircle(
        nodes[i],
        i == 4 ? 7 : 4.5,
        i == 4 ? (Paint()..color = pop) : dot,
      );
    }
  }

  void _book(Canvas c, Rect r, Color t, Color t2, Color pop) {
    final mid = r.left + r.width * 0.55;
    final top = r.height * 0.42;
    final bottom = r.height * 0.86;
    final left = Path()
      ..moveTo(mid, top + 10)
      ..quadraticBezierTo(
        mid - r.width * 0.18,
        top - 14,
        mid - r.width * 0.36,
        top,
      )
      ..lineTo(mid - r.width * 0.36, bottom)
      ..quadraticBezierTo(mid - r.width * 0.18, bottom - 14, mid, bottom + 6)
      ..close();
    final right = Path()
      ..moveTo(mid, top + 10)
      ..quadraticBezierTo(
        mid + r.width * 0.18,
        top - 14,
        mid + r.width * 0.36,
        top,
      )
      ..lineTo(mid + r.width * 0.36, bottom)
      ..quadraticBezierTo(mid + r.width * 0.18, bottom - 14, mid, bottom + 6)
      ..close();
    c.drawPath(left, Paint()..color = t);
    c.drawPath(right, Paint()..color = t2);
    // Rising steps above the book.
    final p = Paint();
    for (var i = 0; i < 4; i++) {
      p.color = i == 3 ? pop : t2;
      final sh = 10.0 + i * 12;
      c.drawRect(
        Rect.fromLTWH(
          mid - r.width * 0.2 + i * r.width * 0.11,
          top - 18 - sh,
          r.width * 0.08,
          sh,
        ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(BannerArtPainter old) =>
      old.motif != motif || old.seed != seed || old.brightness != brightness;
}

/// The art as a widget: fills its parent, paints the motif on a flat
/// accent fill, adds no text of its own (callers lay text above the
/// strip, never over the art).
class BannerArt extends StatelessWidget {
  final String category;
  final String storyId;

  const BannerArt({super.key, required this.category, required this.storyId});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: BannerArtPainter(
          motif: motifForSection(sectionFor(category)),
          seed: stableSeed(storyId),
          brightness: Theme.of(context).brightness,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
