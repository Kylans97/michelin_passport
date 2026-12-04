import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// A small drawing for one cuisine family (product owner, 2026-12-04:
/// "logo's in kleur van de desbetreffende keukens", then "Drawn glyphs").
/// Our own, in the house line style: ivory strokes and one colour from the
/// cuisine's world as a fill. Never gold or yellow (DESIGN.md: gold is for
/// MICHELIN stars and Keys alone), no emoji, no flags. Drawn on a 48 grid.
class CuisineGlyph extends StatelessWidget {
  const CuisineGlyph({super.key, required this.slug, this.size = 44});

  final String slug;
  final double size;

  /// The one colour each cuisine is drawn with.
  static Color colourFor(String slug) => _colours[slug] ?? _fallbackColour;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(slug)),
    ),
  );
}

const _fallbackColour = Color(0xFFD9967C); // terracotta on dark

const _colours = <String, Color>{
  'african': Color(0xFFB8734A),
  'north-american': Color(0xFFB5543C),
  'asian': Color(0xFFC4503F),
  'belgian-dutch': Color(0xFFB86F45),
  'british-irish': Color(0xFF8C9C74),
  'central-european': Color(0xFFA8673E),
  'chinese': Color(0xFFC4503F),
  'classic-traditional': Color(0xFFA9B4AE),
  'french': Color(0xFFC27C55),
  'fusion-international': Color(0xFF6F9A8E),
  'grill-meat': Color(0xFFB5543C),
  'indian': Color(0xFFD07A3A),
  'italian': Color(0xFFC8553D),
  'japanese': Color(0xFFD0604A),
  'korean': Color(0xFFB04A4A),
  'latin-american': Color(0xFFC0442E),
  'mediterranean-middle-east': Color(0xFF8A9A5B),
  'modern-creative': Color(0xFFD9967C),
  'nordic': Color(0xFF6E8F84),
  'portuguese': Color(0xFF4F7CA8),
  'seafood': Color(0xFF5E8FA8),
  'seasonal-farm': Color(0xFF9A8456),
  'southeast-asian': Color(0xFFC77A8A),
  'spanish': Color(0xFFD08A3E),
  'vegetarian': Color(0xFF6F9A5E),
};

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.slug);
  final String slug;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    final line = Paint()
      ..color = AppColors.ivory
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = CuisineGlyph.colourFor(slug);
    final draw = _drawings[slug] ?? _plate;
    draw(canvas, line, fill);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.slug != slug;
}

typedef _Draw = void Function(Canvas c, Paint line, Paint fill);

final _drawings = <String, _Draw>{
  'african': _tagine,
  'north-american': _burger,
  'asian': _bowlChopsticks,
  'belgian-dutch': _waffle,
  'british-irish': _teapot,
  'central-european': _pretzel,
  'chinese': _dumpling,
  'classic-traditional': _cloche,
  'french': _croissant,
  'fusion-international': _globeFork,
  'grill-meat': _flame,
  'indian': _curryBowl,
  'italian': _pastaFork,
  'japanese': _nigiri,
  'korean': _stoneBowl,
  'latin-american': _chilli,
  'mediterranean-middle-east': _olives,
  'modern-creative': _plating,
  'nordic': _fir,
  'portuguese': _tile,
  'seafood': _fish,
  'seasonal-farm': _wheat,
  'southeast-asian': _lotus,
  'spanish': _paella,
  'vegetarian': _leaf,
};

// ── The drawings ────────────────────────────────────────────────────────

void _plate(Canvas c, Paint l, Paint f) {
  c.drawCircle(const Offset(24, 24), 12, f);
  c.drawCircle(const Offset(24, 24), 16, l);
  c.drawLine(const Offset(5, 12), const Offset(5, 36), l);
  c.drawLine(const Offset(43, 12), const Offset(43, 36), l);
}

void _tagine(Canvas c, Paint l, Paint f) {
  final lid = Path()
    ..moveTo(10, 32)
    ..quadraticBezierTo(22, 26, 24, 9)
    ..quadraticBezierTo(26, 26, 38, 32)
    ..close();
  c.drawPath(lid, f);
  c.drawPath(lid, l);
  c.drawCircle(const Offset(24, 8), 1.8, l);
  c.drawLine(const Offset(6, 32), const Offset(42, 32), l);
  final base = Path()
    ..moveTo(8, 32)
    ..quadraticBezierTo(24, 42, 40, 32);
  c.drawPath(base, l);
}

void _burger(Canvas c, Paint l, Paint f) {
  final top = Path()
    ..moveTo(9, 22)
    ..quadraticBezierTo(24, 6, 39, 22)
    ..close();
  c.drawPath(top, f);
  c.drawPath(top, l);
  final wave = Path()..moveTo(9, 26);
  for (var x = 9.0; x < 39; x += 5) {
    wave.quadraticBezierTo(x + 2.5, 29, x + 5, 26);
  }
  c.drawPath(wave, l);
  c.drawRRect(RRect.fromLTRBR(9, 31, 39, 37, const Radius.circular(3)), l);
}

void _bowlChopsticks(Canvas c, Paint l, Paint f) {
  final bowl = Path()
    ..moveTo(8, 24)
    ..lineTo(40, 24)
    ..quadraticBezierTo(38, 38, 24, 38)
    ..quadraticBezierTo(10, 38, 8, 24)
    ..close();
  c.drawPath(bowl, f);
  c.drawPath(bowl, l);
  c.drawLine(const Offset(28, 22), const Offset(40, 7), l);
  c.drawLine(const Offset(31, 22), const Offset(43, 9), l);
}

void _waffle(Canvas c, Paint l, Paint f) {
  final r = RRect.fromLTRBR(10, 10, 38, 38, const Radius.circular(5));
  c.drawRRect(r, f);
  c.drawRRect(r, l);
  for (final v in [17.0, 24.0, 31.0]) {
    c.drawLine(Offset(v, 10), Offset(v, 38), l);
    c.drawLine(Offset(10, v), Offset(38, v), l);
  }
}

void _teapot(Canvas c, Paint l, Paint f) {
  c.drawOval(const Rect.fromLTRB(12, 18, 34, 38), f);
  c.drawOval(const Rect.fromLTRB(12, 18, 34, 38), l);
  c.drawLine(const Offset(17, 18), const Offset(29, 18), l);
  c.drawCircle(const Offset(23, 14), 2, l);
  final spout = Path()
    ..moveTo(13, 28)
    ..quadraticBezierTo(6, 26, 5, 19);
  c.drawPath(spout, l);
  final handle = Path()
    ..moveTo(33, 22)
    ..quadraticBezierTo(42, 23, 34, 33);
  c.drawPath(handle, l);
}

void _pretzel(Canvas c, Paint l, Paint f) {
  final p = Path()
    ..moveTo(14, 36)
    ..cubicTo(2, 24, 12, 8, 22, 16)
    ..lineTo(32, 32)
    ..moveTo(34, 36)
    ..cubicTo(46, 24, 36, 8, 26, 16)
    ..lineTo(16, 32);
  c.drawPath(
    p,
    Paint.from(f)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5,
  );
  c.drawPath(p, l);
}

void _dumpling(Canvas c, Paint l, Paint f) {
  final d = Path()
    ..moveTo(8, 32)
    ..quadraticBezierTo(24, 6, 40, 32)
    ..close();
  c.drawPath(d, f);
  c.drawPath(d, l);
  for (final x in [16.0, 21.0, 26.0, 31.0]) {
    c.drawLine(Offset(x, 26 - (x - 24).abs() * 0.4), Offset(x + 1, 21), l);
  }
  c.drawLine(const Offset(5, 36), const Offset(43, 36), l);
}

void _cloche(Canvas c, Paint l, Paint f) {
  final dome = Path()
    ..moveTo(9, 32)
    ..quadraticBezierTo(9, 13, 24, 13)
    ..quadraticBezierTo(39, 13, 39, 32)
    ..close();
  c.drawPath(dome, f);
  c.drawPath(dome, l);
  c.drawCircle(const Offset(24, 10), 2, l);
  c.drawLine(const Offset(5, 35), const Offset(43, 35), l);
}

void _croissant(Canvas c, Paint l, Paint f) {
  final p = Path()
    ..moveTo(6, 30)
    ..quadraticBezierTo(24, 4, 42, 30)
    ..quadraticBezierTo(34, 26, 24, 26)
    ..quadraticBezierTo(14, 26, 6, 30)
    ..close();
  c.drawPath(p, f);
  c.drawPath(p, l);
  for (final x in [16.0, 24.0, 32.0]) {
    c.drawLine(Offset(x, 26), Offset(x + (24 - x) * 0.2, 15), l);
  }
}

void _globeFork(Canvas c, Paint l, Paint f) {
  c.drawCircle(const Offset(24, 24), 14, f);
  c.drawCircle(const Offset(24, 24), 14, l);
  c.drawOval(const Rect.fromLTRB(17, 10, 31, 38), l);
  c.drawLine(const Offset(10, 24), const Offset(38, 24), l);
}

void _flame(Canvas c, Paint l, Paint f) {
  final p = Path()
    ..moveTo(24, 6)
    ..cubicTo(34, 16, 38, 24, 32, 34)
    ..quadraticBezierTo(24, 42, 16, 34)
    ..cubicTo(10, 26, 16, 20, 18, 14)
    ..quadraticBezierTo(22, 20, 24, 6)
    ..close();
  c.drawPath(p, f);
  c.drawPath(p, l);
  c.drawLine(const Offset(8, 42), const Offset(40, 42), l);
}

void _curryBowl(Canvas c, Paint l, Paint f) {
  final bowl = Path()
    ..moveTo(7, 26)
    ..lineTo(41, 26)
    ..quadraticBezierTo(39, 40, 24, 40)
    ..quadraticBezierTo(9, 40, 7, 26)
    ..close();
  c.drawPath(bowl, f);
  c.drawPath(bowl, l);
  for (final x in [17.0, 24.0, 31.0]) {
    final s = Path()
      ..moveTo(x, 21)
      ..quadraticBezierTo(x - 3, 16, x, 12)
      ..quadraticBezierTo(x + 3, 9, x, 6);
    c.drawPath(s, l);
  }
}

void _pastaFork(Canvas c, Paint l, Paint f) {
  c.drawOval(const Rect.fromLTRB(11, 10, 31, 26), f);
  for (var i = 0; i < 4; i++) {
    c.drawOval(Rect.fromLTRB(11.0 + i, 10.0 + i, 31.0 - i, 26.0 - i), l);
  }
  c.drawLine(const Offset(21, 26), const Offset(30, 42), l);
  for (final dx in [-3.0, 0.0, 3.0]) {
    c.drawLine(Offset(21 + dx, 26), Offset(19 + dx, 18), l);
  }
}

void _nigiri(Canvas c, Paint l, Paint f) {
  final rice = RRect.fromLTRBR(9, 24, 39, 36, const Radius.circular(6));
  c.drawRRect(rice, l);
  final fish = Path()
    ..moveTo(7, 25)
    ..quadraticBezierTo(24, 10, 41, 23)
    ..quadraticBezierTo(24, 28, 7, 25)
    ..close();
  c.drawPath(fish, f);
  c.drawPath(fish, l);
  for (final x in [18.0, 25.0, 32.0]) {
    c.drawLine(Offset(x, 22), Offset(x + 3, 17), l);
  }
}

void _stoneBowl(Canvas c, Paint l, Paint f) {
  c.drawOval(const Rect.fromLTRB(8, 18, 40, 28), f);
  final bowl = Path()
    ..moveTo(8, 23)
    ..quadraticBezierTo(10, 40, 24, 40)
    ..quadraticBezierTo(38, 40, 40, 23);
  c.drawPath(bowl, l);
  c.drawOval(const Rect.fromLTRB(8, 18, 40, 28), l);
  c.drawCircle(const Offset(24, 23), 2.5, l);
  c.drawLine(const Offset(30, 18), const Offset(42, 6), l);
}

void _chilli(Canvas c, Paint l, Paint f) {
  final p = Path()
    ..moveTo(14, 14)
    ..cubicTo(26, 12, 38, 22, 38, 40)
    ..cubicTo(30, 30, 18, 26, 12, 18)
    ..close();
  c.drawPath(p, f);
  c.drawPath(p, l);
  final stem = Path()
    ..moveTo(13, 15)
    ..quadraticBezierTo(8, 10, 12, 5);
  c.drawPath(stem, l);
}

void _olives(Canvas c, Paint l, Paint f) {
  final stem = Path()
    ..moveTo(8, 40)
    ..quadraticBezierTo(22, 26, 40, 8);
  c.drawPath(stem, l);
  for (final (o, a) in [
    (const Offset(18, 26), -0.6),
    (const Offset(28, 16), -0.6),
  ]) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a);
    c.drawOval(const Rect.fromLTRB(-3, -8, 3, 8), l);
    c.restore();
  }
  c.drawOval(const Rect.fromLTRB(24, 25, 32, 35), f);
  c.drawOval(const Rect.fromLTRB(24, 25, 32, 35), l);
  c.drawOval(const Rect.fromLTRB(33, 16, 41, 26), f);
  c.drawOval(const Rect.fromLTRB(33, 16, 41, 26), l);
}

void _plating(Canvas c, Paint l, Paint f) {
  c.drawCircle(const Offset(24, 24), 17, l);
  c.drawCircle(const Offset(24, 24), 12, l);
  final swoosh = Path()
    ..moveTo(15, 28)
    ..quadraticBezierTo(24, 18, 33, 22);
  c.drawPath(
    swoosh,
    Paint.from(f)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round,
  );
  c.drawCircle(const Offset(28, 28), 2.5, f);
}

void _fir(Canvas c, Paint l, Paint f) {
  final p = Path()
    ..moveTo(24, 6)
    ..lineTo(34, 20)
    ..lineTo(29, 20)
    ..lineTo(37, 32)
    ..lineTo(11, 32)
    ..lineTo(19, 20)
    ..lineTo(14, 20)
    ..close();
  c.drawPath(p, f);
  c.drawPath(p, l);
  c.drawLine(const Offset(24, 32), const Offset(24, 41), l);
}

void _tile(Canvas c, Paint l, Paint f) {
  final r = RRect.fromLTRBR(9, 9, 39, 39, const Radius.circular(2));
  c.drawRRect(r, l);
  c.drawCircle(const Offset(24, 24), 7, f);
  for (var i = 0; i < 4; i++) {
    final a = i * math.pi / 2 + math.pi / 4;
    final o = Offset(24 + math.cos(a) * 15, 24 + math.sin(a) * 15);
    c.drawCircle(o, 4, f);
  }
  c.drawCircle(const Offset(24, 24), 7, l);
  c.drawLine(const Offset(24, 9), const Offset(24, 17), l);
  c.drawLine(const Offset(24, 31), const Offset(24, 39), l);
  c.drawLine(const Offset(9, 24), const Offset(17, 24), l);
  c.drawLine(const Offset(31, 24), const Offset(39, 24), l);
}

void _fish(Canvas c, Paint l, Paint f) {
  final body = Path()
    ..moveTo(8, 24)
    ..quadraticBezierTo(22, 10, 34, 24)
    ..quadraticBezierTo(22, 38, 8, 24)
    ..close();
  c.drawPath(body, f);
  c.drawPath(body, l);
  final tail = Path()
    ..moveTo(34, 24)
    ..lineTo(42, 17)
    ..lineTo(42, 31)
    ..close();
  c.drawPath(tail, l);
  c.drawCircle(const Offset(15, 22), 1.4, l);
}

void _wheat(Canvas c, Paint l, Paint f) {
  c.drawLine(const Offset(24, 42), const Offset(24, 8), l);
  for (var i = 0; i < 4; i++) {
    final y = 12.0 + i * 7;
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.translate(24 + side * 4, y);
      c.rotate(side * 0.5);
      c.drawOval(const Rect.fromLTRB(-2.5, -5, 2.5, 5), f);
      c.drawOval(const Rect.fromLTRB(-2.5, -5, 2.5, 5), l);
      c.restore();
    }
  }
}

void _lotus(Canvas c, Paint l, Paint f) {
  for (final a in [-0.9, -0.45, 0.0, 0.45, 0.9]) {
    c.save();
    c.translate(24, 34);
    c.rotate(a);
    final petal = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-6, -12, 0, -22)
      ..quadraticBezierTo(6, -12, 0, 0)
      ..close();
    if (a == 0.0) c.drawPath(petal, f);
    c.drawPath(petal, l);
    c.restore();
  }
  c.drawLine(const Offset(10, 38), const Offset(38, 38), l);
}

void _paella(Canvas c, Paint l, Paint f) {
  c.drawCircle(const Offset(24, 25), 14, f);
  c.drawCircle(const Offset(24, 25), 14, l);
  c.drawLine(const Offset(4, 25), const Offset(10, 25), l);
  c.drawLine(const Offset(38, 25), const Offset(44, 25), l);
  final dot = Paint()..color = AppColors.ivory;
  for (final o in const [
    Offset(19, 20),
    Offset(28, 19),
    Offset(24, 27),
    Offset(17, 30),
    Offset(31, 29),
  ]) {
    c.drawCircle(o, 1.6, dot);
  }
}

void _leaf(Canvas c, Paint l, Paint f) {
  final p = Path()
    ..moveTo(10, 38)
    ..quadraticBezierTo(8, 12, 38, 10)
    ..quadraticBezierTo(38, 38, 10, 38)
    ..close();
  c.drawPath(p, f);
  c.drawPath(p, l);
  c.drawLine(const Offset(10, 38), const Offset(30, 18), l);
}
