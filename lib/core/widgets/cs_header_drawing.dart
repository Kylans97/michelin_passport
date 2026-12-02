import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

import '../../models/event.dart';
import '../../models/journey.dart';
import '../constants/app_colors.dart';

/// The line-drawn stand-in for a restaurant, hotel, private chef or event
/// that has no photo yet — the vineyard estate header's vocabulary (two
/// deep-green planes, thin ivory line at low opacity, one faint round
/// light) applied to fifteen generic scenes. Chosen by the product owner
/// on 2026-11-20 from the header-drawings design canvas, with the
/// explicit wish that all of them are used and alternate, "anders wordt
/// het ook zo eentonig".
///
/// A drawing is never content about the place: no names, no dates, no
/// gold, nothing a viewer could read as a fact. The venue's own approved
/// photo always replaces it. Gold stays reserved for MICHELIN stars and
/// Keys, which is also why no hotel scene draws a key.
enum HeaderDrawingScene {
  tableSetting,
  kitchenPass,
  archedRoom,
  // Restaurants, 2026-12-02 (product owner: "more drawings ... restaurants
  // more linked to restaurants"), drawn with their light as warm fills.
  chefsCounter,
  wineWall,
  openFire,
  chandelierRoom,
  tableForTwo,
  // Hotels, the same day: "different hotel drawings actually linked to
  // hotels".
  grandStaircase,
  poolside,
  balconyView,
  mountainChalet,
  reception,
  facade,
  frontDoor,
  chefBoard,
  chefTable,
  dinner,
  lunch,
  festival,
  gala,
  tasting,
  brunch,
  party,
  vineyardRows,
  vineyardHouse,
  vineyardCellar,
  train,
  ship,
  sailingYacht,
  // Hottest Places (product owner, 2026-12-01: drawings instead of venue
  // logos, which we have no rights to).
  eveningRoom,
  barCounter,
  passAtService,
  terraceLights,
  streetFront,
}

/// The ground a drawing is painted on, on a warm-lit card (2026-12-02,
/// product owner: "willen we meer andere kleuren in die kaarten?", then
/// "Yes, try it"): the house green, or for an event a deep tone that says
/// what kind of evening it is. Claret belongs to wine (DESIGN.md), umber
/// is the terracotta family. Lines stay ivory and the light warm; gold is
/// never used.
enum HeaderDrawingPalette {
  green,

  /// Tastings and events tagged Wine or Winemaker.
  claret,

  /// Festivals, galas and parties.
  umber;

  /// The tones of this ground, from the background up: ground, mid,
  /// forest (raised planes), dark (floors and the card's fade).
  (Color, Color, Color, Color) get tones => switch (this) {
    green => (
      AppColors.deepGreen,
      const Color(0xFF1B3B33),
      AppColors.forestGreen,
      AppColors.darkGreen,
    ),
    claret => (
      const Color(0xFF2B1519),
      const Color(0xFF381C22),
      const Color(0xFF4C2630),
      const Color(0xFF1E0E11),
    ),
    umber => (
      const Color(0xFF2C1C15),
      const Color(0xFF39251C),
      const Color(0xFF4E3226),
      const Color(0xFF1F140F),
    ),
  };

  /// The colour a card's text fade runs into over this ground.
  Color get fade => tones.$4;
}

/// Which drawing a subject gets, and the small details that vary with it,
/// all derived from [seed] — the venue's or event's id. The same id always
/// resolves to the same picture on every screen and device; a list of
/// photo-less places varies quietly instead of repeating one image.
///
/// The subject decides the pool (a restaurant never gets a hotel façade);
/// the id picks within it. Events are drawn by their type — a Dinner also
/// draws from the restaurant rooms, since dinners are the most common
/// type and would otherwise all show the same candles. A type without a
/// drawing of its own (Market, Experience, other) draws from every event
/// scene.
@immutable
class HeaderDrawing {
  final String seed;
  final List<HeaderDrawingScene> pool;

  /// The ground on a warm-lit card; see [HeaderDrawingPalette].
  final HeaderDrawingPalette palette;

  const HeaderDrawing._(
    this.seed,
    this.pool, [
    this.palette = HeaderDrawingPalette.green,
  ]);

  const HeaderDrawing.restaurant(String id) : this._(id, _restaurantPool);
  const HeaderDrawing.hotel(String id) : this._(id, _hotelPool);
  const HeaderDrawing.privateChef(String id) : this._(id, _chefPool);

  /// A hottest place without its own photo: a busy evening, never a
  /// specific room (product owner, 2026-12-01).
  const HeaderDrawing.hottest(String id) : this._(id, _hottestPool);

  /// A wine estate: rows over the hills, the house on the ridge, or the
  /// cellar (product owner, 2026-11-20: "all three, alternating").
  const HeaderDrawing.vineyard(String id) : this._(id, _vineyardPool);

  /// A luxury train or small ship — one scene each, and sails for a
  /// [shipType] of `sailing_yacht` (a phinisi or schooner never has a
  /// funnel).
  factory HeaderDrawing.journey(
    String id,
    JourneyKind kind, {
    String? shipType,
  }) => HeaderDrawing._(id, switch (kind) {
    JourneyKind.train => const [HeaderDrawingScene.train],
    JourneyKind.ship when shipType == 'sailing_yacht' => const [
      HeaderDrawingScene.sailingYacht,
    ],
    JourneyKind.ship => const [HeaderDrawingScene.ship],
  });

  /// [wine]: the event carries the Wine or Winemaker tag, which gives it
  /// the claret ground on a card, as a tasting has.
  factory HeaderDrawing.event(String id, EventType type, {bool wine = false}) =>
      HeaderDrawing._(
        id,
        switch (type) {
          EventType.dinner => _dinnerPool,
          EventType.lunch => const [
            HeaderDrawingScene.lunch,
            HeaderDrawingScene.tableSetting,
          ],
          EventType.brunch => const [HeaderDrawingScene.brunch],
          EventType.festival => const [HeaderDrawingScene.festival],
          EventType.gala => const [HeaderDrawingScene.gala],
          EventType.tasting => const [HeaderDrawingScene.tasting],
          EventType.party => const [HeaderDrawingScene.party],
          EventType.market ||
          EventType.experience ||
          EventType.other => _eventPool,
        },
        switch (type) {
          _ when wine => HeaderDrawingPalette.claret,
          EventType.tasting => HeaderDrawingPalette.claret,
          EventType.festival ||
          EventType.gala ||
          EventType.party => HeaderDrawingPalette.umber,
          _ => HeaderDrawingPalette.green,
        },
      );

  static const _restaurantPool = [
    HeaderDrawingScene.tableSetting,
    HeaderDrawingScene.kitchenPass,
    HeaderDrawingScene.archedRoom,
    HeaderDrawingScene.chefsCounter,
    HeaderDrawingScene.wineWall,
    HeaderDrawingScene.openFire,
    HeaderDrawingScene.chandelierRoom,
    HeaderDrawingScene.tableForTwo,
  ];
  // The garden allée read as a jetty at card size, not a hotel (product
  // owner, 2026-12-02), so it was removed.
  static const _hotelPool = [
    HeaderDrawingScene.facade,
    HeaderDrawingScene.frontDoor,
    HeaderDrawingScene.grandStaircase,
    HeaderDrawingScene.poolside,
    HeaderDrawingScene.balconyView,
    HeaderDrawingScene.mountainChalet,
    HeaderDrawingScene.reception,
  ];
  static const _hottestPool = [
    HeaderDrawingScene.eveningRoom,
    HeaderDrawingScene.barCounter,
    HeaderDrawingScene.passAtService,
    HeaderDrawingScene.terraceLights,
    HeaderDrawingScene.streetFront,
  ];
  static const _vineyardPool = [
    HeaderDrawingScene.vineyardRows,
    HeaderDrawingScene.vineyardHouse,
    HeaderDrawingScene.vineyardCellar,
  ];
  static const _chefPool = [
    HeaderDrawingScene.chefBoard,
    HeaderDrawingScene.chefTable,
  ];
  static const _dinnerPool = [
    HeaderDrawingScene.dinner,
    HeaderDrawingScene.tableSetting,
    HeaderDrawingScene.kitchenPass,
    HeaderDrawingScene.archedRoom,
  ];
  static const _eventPool = [
    HeaderDrawingScene.dinner,
    HeaderDrawingScene.lunch,
    HeaderDrawingScene.festival,
    HeaderDrawingScene.gala,
    HeaderDrawingScene.tasting,
    HeaderDrawingScene.brunch,
    HeaderDrawingScene.party,
  ];

  /// FNV-1a over the id's UTF-16 code units, then mixed — stable across platforms and
  /// releases, unlike [String.hashCode], which Dart does not promise.
  static int hashSeed(String seed) {
    var h = 0x811c9dc5;
    for (final unit in seed.codeUnits) {
      h ^= unit;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    // MurmurHash3's finaliser: FNV alone leaves ids that differ only in
    // their last character close together, and the first draws would
    // correlate.
    return _fmix(h);
  }

  static int _fmix(int h) {
    h ^= h >> 16;
    h = (h * 0x85ebca6b) & 0xFFFFFFFF;
    h ^= h >> 13;
    h = (h * 0xc2b2ae35) & 0xFFFFFFFF;
    return h ^ (h >> 16);
  }

  // The k-th independent draw for one id: each detail gets its own mixed
  // value rather than successive outputs of one small generator, whose
  // low bits would correlate with the scene choice.
  static int _draw(int h, int k) =>
      _fmix((h + (k + 1) * 0x9E3779B9) & 0xFFFFFFFF);

  HeaderDrawingVariant resolve() {
    final h = hashSeed(seed);
    final scene = pool[_draw(h, 0) % pool.length];
    final mirrored = _mirrorable.contains(scene) && _draw(h, 1).isOdd;
    final light = HeaderDrawingLight.values[_draw(h, 2) % 4];
    final lit = <int>{};
    final windows = _windows[scene];
    if (windows != null) {
      // Never more than the scene has, or picking distinct windows below
      // would never finish (the yacht has three).
      final count = math.min(1 + _draw(h, 3) % 4, windows.length);
      for (var k = 4; lit.length < count; k++) {
        lit.add(_draw(h, k) % windows.length);
      }
    }
    return HeaderDrawingVariant._(scene, mirrored, light, lit);
  }

  // Scenes whose mirror image is still true. Not the table setting (the
  // knife belongs on the right), the board (same), the front door and the
  // façade (symmetric, so mirroring changes nothing).
  static const _mirrorable = {
    HeaderDrawingScene.eveningRoom,
    HeaderDrawingScene.barCounter,
    HeaderDrawingScene.passAtService,
    HeaderDrawingScene.terraceLights,
    HeaderDrawingScene.streetFront,
    HeaderDrawingScene.vineyardRows,
    HeaderDrawingScene.vineyardHouse,
    HeaderDrawingScene.vineyardCellar,
    HeaderDrawingScene.train,
    HeaderDrawingScene.ship,
    HeaderDrawingScene.sailingYacht,
    HeaderDrawingScene.kitchenPass,
    HeaderDrawingScene.archedRoom,
    HeaderDrawingScene.chefTable,
    HeaderDrawingScene.dinner,
    HeaderDrawingScene.lunch,
    HeaderDrawingScene.festival,
    HeaderDrawingScene.tasting,
    HeaderDrawingScene.brunch,
    HeaderDrawingScene.party,
  };

  @override
  bool operator ==(Object other) =>
      other is HeaderDrawing &&
      other.seed == seed &&
      other.pool == pool &&
      other.palette == palette;

  @override
  int get hashCode => Object.hash(seed, pool, palette);
}

/// One id's resolved picture: the scene plus its seeded details.
@immutable
class HeaderDrawingVariant {
  final HeaderDrawingScene scene;
  final bool mirrored;
  final HeaderDrawingLight light;

  /// Indexes into the scene's windows that are lit (the façade, the
  /// carriage, the ship's saloon); empty elsewhere.
  final Set<int> litWindows;

  const HeaderDrawingVariant._(
    this.scene,
    this.mirrored,
    this.light,
    this.litWindows,
  );

  @override
  bool operator ==(Object other) =>
      other is HeaderDrawingVariant &&
      other.scene == scene &&
      other.mirrored == mirrored &&
      other.light == light &&
      setEquals(other.litWindows, litWindows);

  @override
  int get hashCode =>
      Object.hash(scene, mirrored, light, Object.hashAllUnordered(litWindows));
}

/// Where the scene's faint round light (moon or sun) sits for one id.
enum HeaderDrawingLight { asDrawn, opposite, none, small }

/// Paints [drawing] cover-fitted into whatever box it is given — a 300 pt
/// hero, a 4:3 card, a 52 pt thumbnail — centre-cropped like a photo would
/// be. Lines stay 1.2 logical px at every size, so a thumbnail reads as
/// texture rather than hairline noise.
///
/// Sizes itself to its constraints (or [width]/[height]), the same way
/// [CsImagePlaceholder] does, so it drops into the same slots. [muted]
/// is the greyed treatment for a permanently closed venue.
class CsHeaderDrawing extends StatelessWidget {
  final HeaderDrawing drawing;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final bool muted;

  /// For a full-bleed detail-page hero: the scene starts below the status
  /// bar and toolbar instead of behind them, so no lamp hangs under the
  /// camera cutout and no moon sits behind the back or Follow button.
  /// Cords and chains still run up to the top edge. Cards leave it false.
  final bool belowToolbar;

  /// For a detail-page hero: the height of the text over the bottom of the
  /// hero (eyebrow, name, award chips). The scene is fitted above it, so
  /// its subject isn't hidden behind the title (product owner, 2026-11-20:
  /// the drawing sometimes sits relatively low); see [heroTextBand]. 0 for
  /// cards and thumbnails.
  final double bottomInset;

  /// Candle-warm light on a card (2026-12-02, product owner: "Make them
  /// come alive? As now it's just very very green"): the scene's lamps,
  /// flames, lit windows and moon glow warm instead of ivory, over a soft
  /// warm pool of light. Lines stay ivory. Detail heroes leave it off.
  final bool warm;

  /// The text band every detail hero passes as [bottomInset]: about a
  /// name on one or two lines plus an eyebrow or a row of awards.
  static const double heroTextBand = 120;

  const CsHeaderDrawing({
    super.key,
    required this.drawing,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.muted = false,
    this.belowToolbar = false,
    this.bottomInset = 0,
    this.warm = false,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = belowToolbar
        ? MediaQuery.paddingOf(context).top + kToolbarHeight
        : 0.0;
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.hasBoundedWidth ? constraints.maxWidth : 64.0;
            final h = constraints.hasBoundedHeight
                ? constraints.maxHeight
                : w * _designHeight / _designWidth;
            return CustomPaint(
              size: Size(w, h),
              painter: HeaderDrawingPainter(
                drawing.resolve(),
                muted: muted,
                topInset: topInset,
                bottomInset: bottomInset,
                warm: warm && !muted,
                palette: warm && !muted
                    ? drawing.palette
                    : HeaderDrawingPalette.green,
              ),
            );
          },
        ),
      ),
    );
  }
}

const double _designWidth = 390;
const double _designHeight = 300;

class HeaderDrawingPainter extends CustomPainter {
  final HeaderDrawingVariant variant;
  final bool muted;

  /// Height at the top kept clear of the scene (see
  /// [CsHeaderDrawing.belowToolbar]). The scene then fills the rest,
  /// top-aligned: any crop falls on the ground plane, under the hero's
  /// vignette, rather than on the lamps.
  final double topInset;

  /// Height at the bottom where the hero's own text sits (eyebrow, name,
  /// award chips). The scene is fitted into the band between [topInset]
  /// and that text, so its subject is not hidden behind the title; only
  /// the ground plane runs on under the text. 0 for cards and thumbnails.
  final double bottomInset;

  /// See [CsHeaderDrawing.warm].
  final bool warm;

  HeaderDrawingPainter(
    this.variant, {
    this.muted = false,
    this.topInset = 0,
    this.bottomInset = 0,
    this.warm = false,
    this.palette = HeaderDrawingPalette.green,
  });

  /// See [HeaderDrawing.palette]; only on warm-lit cards.
  final HeaderDrawingPalette palette;

  /// Candlelight: from the terracotta family (DESIGN.md), never the gold
  /// that is kept for stars and Keys.
  static const Color _warmLight = Color(0xFFE8A878);

  static const double _lineWidth = 1.2;
  static const Color _ink = AppColors.textOnDark;

  Color _tone(_Tone tone) => switch (tone) {
    _Tone.ground => muted ? const Color(0xFF3E3B35) : palette.tones.$1,
    _Tone.mid => muted ? const Color(0xFF34322D) : palette.tones.$2,
    _Tone.forest => muted ? const Color(0xFF4A463F) : palette.tones.$3,
    _Tone.dark => muted ? const Color(0xFF26241F) : palette.tones.$4,
    _Tone.ink => _ink,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()..color = muted ? const Color(0xFF3E3B35) : palette.tones.$1,
    );

    final top = topInset.clamp(0.0, size.height / 2);
    final area = Size(size.width, size.height - top);
    var scale = math.max(
      area.width / _designWidth,
      area.height / _designHeight,
    );
    final bottom = bottomInset.clamp(0.0, area.height / 2);
    var fadeSides = false;
    if (bottom > 0) {
      // Fit the scene into the band above the text, letting its lowest
      // part (the ground) run a little way under the title.
      final band = area.height - bottom * _textOverlap;
      final fitted = band / _designHeight;
      if (fitted < scale) {
        scale = fitted;
        fadeSides = true;
      }
    }
    final dx = (area.width - _designWidth * scale) / 2;
    final dy = top > 0 ? top : (area.height - _designHeight * scale) / 2;
    if (warm) {
      // A soft warm pool, low in the room, as if lit from the table. On the
      // whole card, before the scene's own layer, so its faded sides never
      // show as a lighter box (2026-12-02).
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(
              dx + _designWidth / 2 * scale,
              dy + _designHeight * 0.58 * scale,
            ),
            math.max(size.width, size.height) * 0.62,
            [
              _warmLight.withValues(alpha: 0.16),
              _warmLight.withValues(alpha: 0),
            ],
          ),
      );
    }
    if (fadeSides) {
      // Narrower than the hero now: paint the scene in its own layer and
      // fade its left and right edges into the background, so its planes
      // don't end in a hard box.
      canvas.saveLayer(rect, Paint());
    }
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _lineWidth / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final scene = _scenes[variant.scene]!;
    final light = scene.light;
    if (light != null) {
      final placed = switch (variant.light) {
        HeaderDrawingLight.asDrawn => light,
        HeaderDrawingLight.opposite => _Light(
          _designWidth - light.cx,
          light.cy,
          light.r,
          light.opacity,
        ),
        HeaderDrawingLight.small => _Light(
          light.cx - 14,
          light.cy - 8,
          light.r * 0.75,
          light.opacity,
        ),
        HeaderDrawingLight.none => null,
      };
      if (placed != null) {
        canvas.drawCircle(
          Offset(placed.cx, placed.cy),
          placed.r,
          fill
            ..color = warm
                ? _warmLight.withValues(alpha: placed.opacity * 3)
                : _ink.withValues(alpha: placed.opacity),
        );
      }
    }

    canvas.save();
    if (variant.mirrored) {
      canvas.translate(_designWidth, 0);
      canvas.scale(-1, 1);
    }
    if (top > 0 && scene.hangers.isNotEmpty) {
      // Cords and chains reach the top edge of the scene; carry them on
      // up through the cleared band, so a lamp never hangs from nothing.
      line.color = _ink.withValues(alpha: _l);
      for (final x in scene.hangers) {
        canvas.drawLine(Offset(x, -top / scale), Offset(x, 0), line);
      }
    }
    for (final layer in scene.layers) {
      final path = layer.path;
      final fillTone = layer.fill;
      if (fillTone != null) {
        fill.color = warm && fillTone == _Tone.ink
            ? _warmLight.withValues(
                alpha: math.min(0.7, layer.fillOpacity * 2.2),
              )
            : _tone(fillTone).withValues(alpha: layer.fillOpacity);
        canvas.drawPath(path, fill);
      }
      final lineOpacity = layer.line;
      if (lineOpacity != null) {
        line.color = _ink.withValues(alpha: lineOpacity);
        canvas.drawPath(path, line);
      }
    }
    // Inside the mirror, so a lit window stays in its frame.
    final windows = _windows[variant.scene];
    if (windows != null && variant.litWindows.isNotEmpty) {
      fill.color = warm
          ? _warmLight.withValues(alpha: 0.3)
          : _ink.withValues(alpha: 0.14);
      for (final index in variant.litWindows) {
        canvas.drawRect(windows[index], fill);
      }
    }
    canvas.restore();
    if (fadeSides) {
      final sceneRect = Rect.fromLTWH(0, 0, _designWidth, _designHeight);
      canvas.drawRect(
        sceneRect.inflate(1),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            sceneRect.centerLeft,
            sceneRect.centerRight,
            const [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            const [0, 0.2, 0.8, 1],
          ),
      );
      // And its foot, where the ground plane would otherwise stop short
      // under the title.
      canvas.drawRect(
        sceneRect.inflate(1),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            sceneRect.topCenter,
            sceneRect.bottomCenter,
            const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
            const [0, 0.82, 1],
          ),
      );
      canvas.restore(); // the scene's layer
    }
    canvas.restore();
  }

  /// How much of the text band the scene's ground may run under.
  static const double _textOverlap = 0.3;

  @override
  bool shouldRepaint(HeaderDrawingPainter old) =>
      old.variant != variant ||
      old.muted != muted ||
      old.topInset != topInset ||
      old.bottomInset != bottomInset ||
      old.warm != warm ||
      old.palette != palette;
}

// ---------------------------------------------------------------------------
// Scene data. Every scene is drawn in a 390×300 design space — the detail
// hero at phone width — as SVG path data, ported one to one from the
// header-drawings design canvas
// (https://claude.ai/artifact/891UF37f9npbsWwYFzrXE5). Layers paint in
// order: fill first, then line, each with its own opacity.
// ---------------------------------------------------------------------------

/// [ground] is the background itself, for openings cut back out of a
/// plane (the viaduct's arches).
enum _Tone { ground, mid, forest, dark, ink }

class _Light {
  final double cx;
  final double cy;
  final double r;
  final double opacity;
  const _Light(this.cx, this.cy, this.r, [this.opacity = 0.08]);
}

class _Layer {
  final String d;
  final _Tone? fill;
  final double fillOpacity;

  /// Line opacity; null for a fill-only layer.
  final double? line;

  const _Layer(this.d, {this.fill, this.fillOpacity = 1, this.line});

  Path get path => _pathCache[d] ??= _parse(d);
}

class _Scene {
  final List<_Layer> layers;
  final _Light? light;

  /// x of every cord or chain that starts at the scene's top edge.
  final List<double> hangers;
  const _Scene(this.layers, {this.light, this.hangers = const []});
}

final Map<String, Path> _pathCache = {};

Path _parse(String d) {
  final builder = _PathBuilder();
  writeSvgPathDataToPath(d, builder);
  return builder.path;
}

class _PathBuilder extends PathProxy {
  final Path path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}

// Shape helpers, written as path data so every layer is one string.
String _circle(double cx, double cy, double r) =>
    'M${cx - r} ${cy}a$r $r 0 1 0 ${2 * r} 0a$r $r 0 1 0 ${-2 * r} 0Z';

String _ellipse(double cx, double cy, double rx, double ry) =>
    'M${cx - rx} ${cy}a$rx $ry 0 1 0 ${2 * rx} 0a$rx $ry 0 1 0 ${-2 * rx} 0Z';

String _rect(double x, double y, double w, double h) =>
    'M$x ${y}h${w}v${h}h${-w}Z';

String _roundRect(double x, double y, double w, double h, double r) =>
    'M${x + r} ${y}H${x + w - r}A$r $r 0 0 1 ${x + w} ${y + r}'
    'V${y + h - r}A$r $r 0 0 1 ${x + w - r} ${y + h}'
    'H${x + r}A$r $r 0 0 1 $x ${y + h - r}V${y + r}A$r $r 0 0 1 ${x + r} ${y}Z';

const double _l = 0.22; // the default line opacity, as in the vineyard

// The windows a seed may light, per scene.
final Map<HeaderDrawingScene, List<Rect>> _windows = {
  HeaderDrawingScene.facade: _facadeWindows,
  HeaderDrawingScene.train: [
    for (var x = 58.0; x <= 298; x += 30) Rect.fromLTWH(x, 156, 20, 14),
  ],
  HeaderDrawingScene.sailingYacht: [
    for (final x in [102.0, 112.0, 122.0]) Rect.fromLTWH(x, 186, 6, 5),
  ],
  HeaderDrawingScene.ship: [
    for (final x in [134.0, 150.0, 166.0, 182.0, 198.0, 214.0, 230.0, 246.0])
      Rect.fromLTWH(x, 168, 10, 8),
  ],
};

final List<Rect> _facadeWindows = [
  for (final x in [99.0, 142.0, 186.0, 230.0, 273.0]) ...[
    Rect.fromLTWH(x, 110, 18, 28),
    Rect.fromLTWH(x, 156, 18, 28),
    // The ground floor's middle bay is the door.
    if (x != 186) Rect.fromLTWH(x, 206, 18, 30),
  ],
];

final Map<HeaderDrawingScene, _Scene> _scenes = {
  HeaderDrawingScene.tableSetting: _Scene([
    _Layer(_rect(0, 40, 390, 214), fill: _Tone.mid),
    _Layer(_circle(195, 140, 82), fill: _Tone.forest),
    const _Layer('M0 40H390M0 254H390', line: 0.1),
    _Layer(_circle(195, 140, 64), line: _l),
    _Layer(_circle(195, 140, 44), line: 0.12),
    const _Layer(
      'M96 222V134M88 84V120M93 84V120M99 84V120M104 84V120'
      'M88 120Q96 134 104 120',
      line: _l,
    ),
    const _Layer('M292 222V136M290 80Q303 98 300 136H290Z', line: _l),
    const _Layer('M318 222V122', line: _l),
    _Layer(_ellipse(318, 102, 7, 12), line: _l),
    _Layer(_circle(262, 66, 16), line: _l),
    _Layer(_circle(262, 66, 11), line: 0.12),
    _Layer(_circle(122, 62, 18), line: _l),
    const _Layer('M110 56L134 68', line: 0.16),
  ]),
  HeaderDrawingScene.kitchenPass: _Scene(
    [
      const _Layer(
        'M98 76L70 196H150L122 76Z M183 76L155 196H235L207 76Z '
        'M268 76L240 196H320L292 76Z',
        fill: _Tone.ink,
        fillOpacity: 0.045,
      ),
      _Layer(_rect(0, 196, 390, 104), fill: _Tone.mid),
      const _Layer('M110 0V54M195 0V54M280 0V54', line: _l),
      const _Layer(
        'M96 74L102 54H118L124 74Z M181 74L187 54H203L209 74Z '
        'M266 74L272 54H288L294 74Z',
        fill: _Tone.forest,
        line: _l,
      ),
      const _Layer('M28 126H362', line: 0.3),
      const _Layer(
        'M44 126V148H58V126M64 126V144H78V126M312 126V150H326V126'
        'M332 126V142H346V126',
        line: 0.16,
      ),
      const _Layer('M0 196H390', line: _l),
      const _Layer('M0 206H390', line: 0.1),
      const _Layer('M84 196Q110 186 136 196M254 196Q280 186 306 196', line: _l),
      const _Layer(
        'M172 196A23 22 0 0 1 218 196Z',
        fill: _Tone.forest,
        line: _l,
      ),
      _Layer(_circle(195, 171, 3), line: _l),
      const _Layer('M164 196H226', line: 0.3),
    ],
    hangers: const [110, 195, 280],
  ),
  HeaderDrawingScene.archedRoom: _Scene(
    [
      const _Layer(_arches, fill: _Tone.mid),
      _Layer(_circle(206, 116, 11), fill: _Tone.ink, fillOpacity: 0.09),
      _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
      const _Layer(_arches, line: _l),
      const _Layer(
        'M68 224V110A37 37 0 0 1 142 110V224 M158 224V110A37 37 0 0 1 232 110V224 '
        'M248 224V110A37 37 0 0 1 322 110V224',
        line: 0.1,
      ),
      const _Layer(
        'M105 79V222M195 79V222M285 79V222M74 150H136M164 150H226M254 150H316',
        line: 0.14,
      ),
      const _Layer('M0 236H390M195 0V40', line: _l),
      const _Layer('M181 54Q195 36 209 54Z', fill: _Tone.forest, line: _l),
      _Layer(_ellipse(195, 230, 46, 6), fill: _Tone.forest, line: _l),
      const _Layer(
        'M195 236V272M178 272H212'
        'M128 196Q125 236 130 272M130 240H156M154 240V272'
        'M262 196Q265 236 260 272M260 240H234M236 240V272',
        line: _l,
      ),
    ],
    hangers: const [195],
  ),
  HeaderDrawingScene.facade: _Scene([
    const _Layer('M86 86L104 58H286L304 86Z', fill: _Tone.mid),
    _Layer(_rect(78, 92, 234, 170), fill: _Tone.forest),
    const _Layer('M0 262C120 250 270 250 390 262V300H0Z', fill: _Tone.mid),
    const _Layer(
      'M86 86L104 58H286L304 86M70 92H320M74 86H316'
      'M120 58V44H130V58M260 58V44H270V58M78 262V92M312 262V92'
      'M183 262V226A12 12 0 0 1 207 226V262',
      line: _l,
    ),
    const _Layer(
      'M142 80V68H158V80M187 80V68H203V80M232 80V68H248V80'
      'M140 68L150 60L160 68M185 68L195 60L205 68M230 68L240 60L250 68'
      'M172 262H218M166 268H224',
      line: 0.16,
    ),
    const _Layer('M78 148H312M78 196H312', line: 0.12),
    _Layer(
      [
        for (final w in _facadeWindows) _rect(w.left, w.top, w.width, w.height),
      ].join(' '),
      line: _l,
    ),
  ], light: const _Light(330, 54, 18)),
  HeaderDrawingScene.frontDoor: _Scene([
    const _Layer('M140 140A55 55 0 0 1 250 140Z', fill: _Tone.mid),
    _Layer(_rect(140, 140, 110, 132), fill: _Tone.forest),
    _Layer(_rect(0, 272, 390, 28), fill: _Tone.mid),
    const _Layer(
      'M0 24H390M0 48H390M0 96H110M280 96H390M0 120H110M280 120H390'
      'M0 144H70M320 144H390M0 168H62M318 168H390M0 192H62M318 192H390'
      'M0 216H62M318 216H390M0 240H62M318 240H390',
      line: 0.07,
    ),
    const _Layer('M110 78H280M114 72H276', line: _l),
    const _Layer(
      'M120 78V272M134 78V272M256 78V272M270 78V272'
      'M179 140A16 16 0 0 1 211 140'
      'M195 140L242.6 112.5M195 140L222.5 92.4M195 140V85'
      'M195 140L167.5 92.4M195 140L147.4 112.5'
      'M128 272H262M120 280H270M112 288H278',
      line: 0.16,
    ),
    _Layer(
      'M140 140A55 55 0 0 1 250 140Z ${_rect(140, 140, 110, 132)} '
      'M195 140V272 ${_circle(189, 208, 2)} ${_circle(201, 208, 2)} '
      'M88 250V214M302 250V214',
      line: _l,
    ),
    _Layer(
      '${_rect(150, 152, 36, 50)} ${_rect(204, 152, 36, 50)} '
      '${_rect(150, 214, 36, 48)} ${_rect(204, 214, 36, 48)}',
      line: 0.14,
    ),
    const _Layer(
      'M78 272L82 250H94L98 272Z M292 272L296 250H308L312 272Z',
      fill: _Tone.mid,
      line: _l,
    ),
    _Layer(
      '${_circle(88, 198, 18)} ${_circle(302, 198, 18)}',
      fill: _Tone.forest,
      line: _l,
    ),
  ]),
  HeaderDrawingScene.chefBoard: _Scene([
    _Layer(_roundRect(70, 70, 250, 150, 14), fill: _Tone.forest, line: _l),
    const _Layer(
      'M84 100C150 94 220 106 280 98M84 140C160 134 230 146 280 140'
      'M84 186C150 180 230 192 280 184',
      line: 0.08,
    ),
    _Layer(_circle(300, 145, 7), line: _l),
    const _Layer(
      'M118 206L236 112C246 106 250 114 242 120L136 214Z',
      fill: _Tone.mid,
      line: _l,
    ),
    _Layer(
      'M120 206L88 230C82 234 86 242 92 240L134 214 '
      '${_circle(100, 228, 1.5)} ${_circle(114, 219, 1.5)} '
      'M100 96Q130 110 160 108',
      line: _l,
    ),
    const _Layer(
      'M112 101q6-8 12-2q-6 8-12 2Z M126 106q6 8 12 2q-6-8-12-2Z '
      'M140 108q6-8 12-2q-6 8-12 2Z M150 108q6 8 12 2q-6-8-12-2Z',
      fill: _Tone.mid,
      line: _l,
    ),
    _Layer(
      '${_circle(204, 86, 2)} ${_circle(212, 92, 2)} ${_circle(200, 94, 2)}',
      line: 0.16,
    ),
  ]),
  HeaderDrawingScene.chefTable: _Scene(
    [
      _Layer(_circle(195, 140, 64), fill: _Tone.ink, fillOpacity: 0.04),
      _Layer(_rect(0, 262, 390, 38), fill: _Tone.mid),
      const _Layer('M290 36H350V86H290Z', line: 0.12),
      const _Layer('M298 76L314 58L326 70L334 62L342 76', line: 0.1),
      const _Layer('M163 96Q195 60 227 96Z', fill: _Tone.forest, line: _l),
      _Layer(_rect(95, 192, 200, 6), fill: _Tone.forest, line: _l),
      const _Layer('M160 192A35 32 0 0 1 230 192Z', fill: _Tone.mid),
      _Layer(
        'M195 0V74M105 198V262M285 198V262M160 192A35 32 0 0 1 230 192 '
        '${_circle(195, 156, 4)} '
        'M66 150Q64 200 70 262M70 214H92M92 214V262'
        'M324 150Q326 200 320 262M320 214H298M298 214V262M0 262H390',
        line: _l,
      ),
      const _Layer('M152 192H238', line: 0.3),
    ],
    hangers: const [195],
  ),
  HeaderDrawingScene.dinner: _Scene([
    _Layer(
      '${_circle(95, 126, 16)} ${_circle(145, 108, 16)} ${_circle(195, 92, 18)} '
      '${_circle(245, 108, 16)} ${_circle(295, 126, 16)}',
      fill: _Tone.ink,
      fillOpacity: 0.05,
    ),
    _Layer(_rect(30, 196, 330, 56), fill: _Tone.mid),
    const _Layer(
      'M95 132q4-6 0-14q-4 8 0 14Z M145 114q4-6 0-14q-4 8 0 14Z '
      'M195 98q4-6 0-14q-4 8 0 14Z M245 114q4-6 0-14q-4 8 0 14Z '
      'M295 132q4-6 0-14q-4 8 0 14Z',
      fill: _Tone.ink,
      fillOpacity: 0.35,
    ),
    const _Layer(
      'M30 196H360M30 196V252M360 196V252'
      'M87 196H103M95 196V176M89 176H101 M137 196H153M145 196V176M139 176H151 '
      'M187 196H203M195 196V176M189 176H201 M237 196H253M245 196V176M239 176H251 '
      'M287 196H303M295 196V176M289 176H301',
      line: _l,
    ),
    const _Layer('M30 252H360', line: 0.14),
    const _Layer('M90 198V252M195 198V252M300 198V252', line: 0.08),
    const _Layer(
      'M92 136h6v40h-6Z M142 118h6v58h-6Z M192 102h6v74h-6Z '
      'M242 118h6v58h-6Z M292 136h6v40h-6Z',
      fill: _Tone.forest,
      line: _l,
    ),
    const _Layer(
      'M114 168q0 12 6 13q6-1 6-13Z M120 181V196M115 196H125 '
      'M264 168q0 12 6 13q6-1 6-13Z M270 181V196M265 196H275',
      line: 0.18,
    ),
  ]),
  HeaderDrawingScene.lunch: _Scene([
    _Layer(_rect(0, 150, 390, 150), fill: _Tone.mid),
    _Layer(_rect(0, 230, 390, 70), fill: _Tone.forest),
    const _Layer('M60 112Q140 70 220 112Z', fill: _Tone.forest),
    const _Layer('M0 150H390', line: 0.16),
    const _Layer(
      'M24 166H120M220 170H340M60 184H180M250 192H370M10 206H90',
      line: 0.1,
    ),
    const _Layer(
      'M0 230H390M60 112Q140 70 220 112'
      'M60 112q10 8 20 0q10 8 20 0q10 8 20 0q10 8 20 0q10 8 20 0'
      'q10 8 20 0q10 8 20 0q10 8 20 0M140 84V230',
      line: _l,
    ),
    const _Layer(
      'M140 91L60 112M140 91L100 112M140 91L180 112M140 91L220 112',
      line: 0.14,
    ),
    _Layer(_ellipse(140, 196, 44, 5), fill: _Tone.mid, line: _l),
    const _Layer(
      'M110 200L106 230M170 200L174 230'
      'M196 168Q194 200 198 230M198 206H220M220 206V230'
      'M84 168Q86 200 82 230M82 206H60M60 206V230',
      line: _l,
    ),
  ], light: const _Light(304, 58, 22, 0.1)),
  HeaderDrawingScene.festival: _Scene([
    const _Layer(
      'M0 176C80 150 170 156 250 172C310 184 350 178 390 166V300H0Z',
      fill: _Tone.forest,
    ),
    const _Layer(
      'M0 230C90 206 200 210 290 226C340 234 370 232 390 228V300H0Z',
      fill: _Tone.mid,
    ),
    const _Layer(
      'M84 172L96 146L120 132L144 146L156 172Z '
      'M186 174L194 156L210 146L226 156L234 174Z '
      'M270 182L277 168L290 160L303 168L310 182Z',
      fill: _Tone.mid,
      line: _l,
    ),
    const _Layer(
      'M112 172L120 152L128 172M204 174L210 160L216 174M286 182L290 172L294 182'
      'M120 124Q165 150 210 138Q250 162 290 152',
      line: 0.16,
    ),
    const _Layer('M120 132V120M210 146V136M290 160V152', line: _l),
    const _Layer(
      'M120 120L130 124L120 128M210 136L218 139L210 142M290 152L297 155L290 158',
      line: 0.3,
    ),
    const _Layer(
      'M134 133L138 141L142 133M152 139L156 147L160 139M170 141L174 149L178 141'
      'M188 141L192 149L196 141M226 148L230 156L234 148M246 153L250 161L254 153'
      'M266 155L270 163L274 155',
      line: 0.26,
    ),
    const _Layer('M40 300C90 262 150 250 196 232', line: 0.12),
  ], light: const _Light(320, 64, 18)),
  HeaderDrawingScene.gala: _Scene(
    [
      _Layer(_circle(195, 124, 72), fill: _Tone.ink, fillOpacity: 0.035),
      _Layer(_circle(195, 124, 44), fill: _Tone.ink, fillOpacity: 0.04),
      _Layer(_rect(0, 250, 390, 50), fill: _Tone.mid),
      _Layer(
        '${_ellipse(150, 75, 2, 3.5)} ${_ellipse(240, 75, 2, 3.5)} '
        '${_ellipse(118, 111, 2, 3.5)} ${_ellipse(156, 122, 2, 3.5)} '
        '${_ellipse(234, 122, 2, 3.5)} ${_ellipse(272, 111, 2, 3.5)}',
        fill: _Tone.ink,
        fillOpacity: 0.4,
      ),
      _Layer(
        'M195 0V40M185 40H205M189 40L195 32L201 40M195 40V150'
        'M150 92Q195 112 240 92M118 128Q195 158 272 128'
        'M145 92H155M150 92V80M235 92H245M240 92V80M113 128H123M118 128V116'
        'M151 139H161M156 139V127M229 139H239M234 139V127M267 128H277M272 128V116'
        '${_circle(130, 149, 2.5)} ${_circle(150, 155, 2.5)} '
        '${_circle(175, 159, 2.5)} ${_circle(215, 159, 2.5)} '
        '${_circle(240, 155, 2.5)} ${_circle(260, 149, 2.5)} '
        'M195 150L189 162L195 176L201 162Z M0 250H390',
        line: _l,
      ),
      const _Layer(
        'M130 132V146M150 138V152M175 142V156M215 142V156M240 138V152M260 132V146',
        line: 0.16,
      ),
      const _Layer(
        'M150 250L60 300M240 250L330 300M195 250V300M105 250L-30 300M285 250L420 300',
        line: 0.08,
      ),
    ],
    hangers: const [195],
  ),
  HeaderDrawingScene.tasting: _Scene([
    _Layer(_rect(0, 214, 390, 86), fill: _Tone.mid),
    const _Layer(
      'M66 158c2 10 7 13 13 14c6-1 11-4 13-14Z '
      'M122 146c1 16 7 24 15 26c8-2 14-10 15-26Z '
      'M239 152c1 12 7 19 14 20c7-1 13-8 14-20Z '
      'M301 164c2 5 6 7 10 8c4-1 8-3 10-8Z',
      fill: _Tone.ink,
      fillOpacity: 0.1,
    ),
    _Layer(
      'M0 214H390 ${[
        for (final x in const [79.0, 137.0, 195.0, 253.0, 311.0]) _glass(x),
      ].join(' ')}',
      line: _l,
    ),
    const _Layer('M66 158H92M122 146H152M239 152H267M301 164H321', line: 0.18),
    _Layer(
      [
        for (final x in const [69.0, 127.0, 185.0, 243.0, 301.0])
          _rect(x, 226, 20, 12),
      ].join(' '),
      line: 0.12,
    ),
  ]),
  HeaderDrawingScene.brunch: _Scene([
    _Layer(_rect(112, 34, 166, 168), fill: _Tone.mid),
    _Layer(_circle(236, 146, 20), fill: _Tone.ink, fillOpacity: 0.1),
    _Layer(_rect(0, 236, 390, 64), fill: _Tone.forest),
    const _Layer(
      'M132 240H286L318 290H156Z',
      fill: _Tone.ink,
      fillOpacity: 0.04,
    ),
    _Layer(
      '${_rect(112, 34, 166, 168)} M195 34V202M112 118H278M0 236H390',
      line: _l,
    ),
    const _Layer('M153 34V202M236 34V202M112 176H278', line: 0.12),
    const _Layer(
      'M104 236L108 196Q120 188 132 196L136 236Z M186 234L184 218H208L206 234Z',
      fill: _Tone.mid,
      line: _l,
    ),
    _Layer(
      'M132 206L146 196M106 204Q94 214 106 226 ${_circle(120, 188, 3)} '
      'M180 236H212M208 222Q216 224 208 230'
      'M262 236Q258 222 266 214V202H270V214Q278 222 274 236Z'
      'M268 202Q266 180 272 166M268 188Q276 182 278 176 '
      '${_circle(272, 161, 5)}',
      line: _l,
    ),
    const _Layer('M194 212Q190 204 196 198Q200 192 196 186', line: 0.16),
  ]),
  // The four Hottest Places scenes (2026-12-01): an evening at its
  // busiest, never a particular room.
  HeaderDrawingScene.eveningRoom: _Scene(
    [
      _Layer(_rect(30, 62, 330, 170), fill: _Tone.mid),
      _Layer(
        '${_circle(110, 112, 30)} ${_circle(195, 104, 32)} '
        '${_circle(280, 112, 30)}',
        fill: _Tone.ink,
        fillOpacity: 0.06,
      ),
      _Layer(_rect(0, 232, 390, 68), fill: _Tone.dark),
      const _Layer('M30 62H360', line: 0.1),
      const _Layer('M110 0V84M195 0V76M280 0V84', line: _l),
      const _Layer(
        'M98 98L104 84H116L122 98Z M183 90L189 76H201L207 90Z '
        'M268 98L274 84H286L292 98Z',
        fill: _Tone.forest,
        line: _l,
      ),
      const _Layer(
        'M110 196q3-5 0-10q-3 5 0 10Z M195 196q3-5 0-10q-3 5 0 10Z '
        'M280 196q3-5 0-10q-3 5 0 10Z',
        fill: _Tone.ink,
        fillOpacity: 0.35,
      ),
      const _Layer(
        'M86 198H134M110 198V232M100 232H120 '
        'M171 198H219M195 198V232M185 232H205 '
        'M256 198H304M280 198V232M270 232H290',
        line: _l,
      ),
      const _Layer(
        'M70 232V206q0-8 8-8M150 232V206q0-8 8-8M232 232V206q0-8 8-8 '
        'M320 232V206q0-8-8-8',
        line: 0.16,
      ),
      const _Layer('M0 232H390', line: _l),
      const _Layer('M30 150H360', line: 0.06),
    ],
    hangers: const [110, 195, 280],
  ),
  HeaderDrawingScene.barCounter: _Scene([
    _Layer(_ellipse(195, 96, 150, 46), fill: _Tone.ink, fillOpacity: 0.04),
    const _Layer('M56 74H334M56 118H334', line: 0.18),
    _Layer(
      [
        for (var x = 70.0; x <= 318; x += 24)
          'M$x 74v-20h8v20 M${x + 2} 54v-8h4v8',
      ].join(' '),
      line: 0.14,
    ),
    _Layer(
      [for (var x = 82.0; x <= 306; x += 32) 'M$x 118v-14h10v14'].join(' '),
      line: 0.1,
    ),
    _Layer(_rect(36, 178, 318, 58), fill: _Tone.mid),
    const _Layer('M28 178H362M36 186H354', line: _l),
    const _Layer(
      'M112 166q0 10 6 11q6-1 6-11Z M118 177V178 '
      'M182 166q0 10 6 11q6-1 6-11Z M188 177V178 '
      'M252 166q0 10 6 11q6-1 6-11Z M258 177V178',
      line: 0.2,
    ),
    _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
    const _Layer('M0 236H390', line: _l),
    const _Layer(
      'M100 292V256M88 256H112 M195 292V256M183 256H207 '
      'M290 292V256M278 256H302',
      line: 0.16,
    ),
  ]),
  HeaderDrawingScene.passAtService: _Scene(
    [
      _Layer(
        '${_ellipse(120, 120, 34, 46)} ${_ellipse(195, 120, 34, 46)} '
        '${_ellipse(270, 120, 34, 46)}',
        fill: _Tone.ink,
        fillOpacity: 0.05,
      ),
      const _Layer('M48 36H342', line: 0.18),
      const _Layer(
        'M70 36v22h14v-22 M104 36v18h14v-18 M262 36v24h14v-24 '
        'M300 36v18h14v-18',
        line: 0.12,
      ),
      const _Layer('M120 0V60M195 0V60M270 0V60', line: _l),
      _Layer(
        '${_roundRect(102, 60, 36, 10, 3)} ${_roundRect(177, 60, 36, 10, 3)} '
        '${_roundRect(252, 60, 36, 10, 3)}',
        fill: _Tone.forest,
        line: _l,
      ),
      _Layer(_rect(40, 168, 310, 10), fill: _Tone.mid, line: _l),
      _Layer(
        '${_ellipse(92, 164, 18, 4)} ${_ellipse(144, 164, 18, 4)} '
        '${_ellipse(196, 164, 18, 4)} ${_ellipse(248, 164, 18, 4)} '
        '${_ellipse(300, 164, 18, 4)}',
        line: _l,
      ),
      const _Layer(
        'M86 160q6-8 12 0M138 160q6-10 12 0M190 160q6-8 12 0 '
        'M242 160q6-10 12 0M294 160q6-8 12 0',
        line: 0.16,
      ),
      _Layer(_rect(0, 178, 390, 122), fill: _Tone.dark),
      const _Layer('M0 178H390', line: _l),
      const _Layer('M0 232H390', line: 0.08),
    ],
    hangers: const [120, 195, 270],
  ),
  HeaderDrawingScene.terraceLights: _Scene([
    const _Layer('M0 226C120 218 270 218 390 226V300H0Z', fill: _Tone.mid),
    _Layer(
      [for (final p in _terraceBulbs) _circle(p.dx, p.dy + 7, 3)].join(' '),
      fill: _Tone.ink,
      fillOpacity: 0.32,
    ),
    const _Layer('M24 300V64M366 300V64', line: _l),
    _Layer(
      'M24 70Q195 140 366 70M24 104Q195 168 366 104 '
      '${[for (final p in _terraceBulbs) 'M${p.dx} ${p.dy}v4'].join()}',
      line: 0.18,
    ),
    const _Layer(
      'M100 240H140M120 240V280M110 280H130 '
      'M250 240H290M270 240V280M260 280H280',
      line: _l,
    ),
    const _Layer(
      'M88 280V256q0-8 8-8M152 280V256q0-8-8-8 '
      'M238 280V256q0-8 8-8M302 280V256q0-8-8-8',
      line: 0.16,
    ),
    const _Layer(
      'M120 234q3-5 0-10q-3 5 0 10Z M270 234q3-5 0-10q-3 5 0 10Z',
      fill: _Tone.ink,
      fillOpacity: 0.35,
    ),
  ], light: const _Light(318, 40, 16)),
  // A restaurant's front at night: awning, two lit windows, the door.
  HeaderDrawingScene.streetFront: _Scene([
    _Layer(_rect(60, 40, 270, 196), fill: _Tone.mid),
    _Layer(
      '${_rect(84, 112, 92, 84)} ${_rect(250, 112, 56, 84)}',
      fill: _Tone.ink,
      fillOpacity: 0.07,
    ),
    _Layer(_rect(60, 40, 270, 196), line: 0.16),
    const _Layer('M60 64H330', line: 0.1),
    _Layer(
      'M70 84H320L326 100'
      '${[for (var x = 320.0; x > 70; x -= 25) 'Q${x - 12.5} 110 ${x - 25} 100'].join()}'
      'L70 84Z',
      fill: _Tone.forest,
      line: _l,
    ),
    _Layer(
      '${_rect(84, 112, 92, 84)} ${_rect(250, 112, 56, 84)} '
      'M130 112V196M84 154H176M278 112V196',
      line: _l,
    ),
    _Layer(_rect(194, 124, 38, 112), fill: _Tone.dark, line: _l),
    _Layer(_circle(225, 182, 1.6), fill: _Tone.ink, fillOpacity: 0.4),
    _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
    const _Layer('M0 236H390M0 250H390', line: _l),
    const _Layer('M350 236V96M350 96q-14 0-14 14', line: _l),
    _Layer(_roundRect(330, 110, 12, 14, 3), fill: _Tone.forest, line: _l),
  ], light: const _Light(64, 22, 12)),
  // ---- Restaurants, 2026-12-02 -------------------------------------------
  // A chef's counter: stools along the bar, pendants pouring warm light.
  HeaderDrawingScene.chefsCounter: _Scene(
    [
      const _Layer(
        'M98 64L66 178H150L122 64Z M183 64L151 178H235L207 64Z '
        'M268 64L236 178H320L292 64Z',
        fill: _Tone.ink,
        fillOpacity: 0.05,
      ),
      _Layer(_rect(40, 92, 310, 4), fill: _Tone.mid),
      const _Layer('M40 92H350M40 96H350', line: 0.14),
      _Layer(
        [
          for (final x in [56.0, 92.0, 128.0, 262.0, 298.0, 326.0])
            _roundRect(x, 70, 10, 22, 2),
        ].join(' '),
        line: 0.12,
      ),
      _Layer(_rect(30, 178, 330, 58), fill: _Tone.mid),
      const _Layer('M22 178H368M30 186H360', line: _l),
      const _Layer('M110 0V46M195 0V46M280 0V46', line: _l),
      const _Layer(
        'M98 64L104 46H116L122 64Z M183 64L189 46H201L207 64Z '
        'M268 64L274 46H286L292 64Z',
        fill: _Tone.forest,
        line: _l,
      ),
      _Layer(
        '${_ellipse(110, 64, 12, 3)} ${_ellipse(195, 64, 12, 3)} '
        '${_ellipse(280, 64, 12, 3)}',
        fill: _Tone.ink,
        fillOpacity: 0.3,
      ),
      _Layer(
        '${_ellipse(150, 172, 22, 5)} ${_ellipse(240, 172, 22, 5)}',
        line: _l,
      ),
      const _Layer('M140 168q10-12 20 0M230 168q10-12 20 0', line: 0.16),
      _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
      const _Layer('M0 236H390', line: _l),
      _Layer(
        [
          for (final x in [92.0, 166.0, 240.0, 314.0])
            '${_ellipse(x, 246, 18, 4)} M$x 250V290M${x - 12} 290H${x + 12}',
        ].join(' '),
        line: _l,
      ),
    ],
    hangers: const [110, 195, 280],
  ),
  // A wall of bottles in their niches, a small table and two glasses.
  HeaderDrawingScene.wineWall: _Scene([
    _Layer(_rect(40, 36, 310, 200), fill: _Tone.mid),
    _Layer(
      [
        for (var row = 0; row < 5; row++)
          for (var col = 0; col < 9; col++)
            _rect(52.0 + col * 33, 48.0 + row * 34, 22, 26),
      ].join(' '),
      line: 0.1,
    ),
    _Layer(
      [
        for (var row = 0; row < 5; row++)
          for (var col = 0; col < 9; col++)
            if ((row * 7 + col * 3) % 4 != 0)
              _circle(63.0 + col * 33, 61.0 + row * 34, 5),
      ].join(' '),
      line: 0.16,
    ),
    _Layer(_rect(40, 36, 310, 200), line: _l),
    _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
    const _Layer('M0 236H390', line: _l),
    _Layer(_ellipse(195, 214, 70, 8), fill: _Tone.forest, line: _l),
    const _Layer('M195 222V266M172 266H218', line: _l),
    const _Layer(
      'M168 178c-1 14 2 22 9 24c7-2 10-10 9-24Z '
      'M204 178c-1 14 2 22 9 24c7-2 10-10 9-24Z',
      line: _l,
    ),
    const _Layer(
      'M169 192c2 4 5 9 8 10c4-1 7-6 8-10Z M205 192c2 4 5 9 8 10c4-1 7-6 8-10Z',
      fill: _Tone.ink,
      fillOpacity: 0.3,
    ),
    const _Layer('M177 202V212M213 202V212M170 212H184M206 212H220', line: _l),
  ]),
  // An open fire under a hearth, a grill over it, logs stacked beside.
  HeaderDrawingScene.openFire: _Scene([
    _Layer(_rect(0, 0, 390, 236), fill: _Tone.mid, fillOpacity: 0.5),
    const _Layer(
      'M110 236V120Q110 76 195 76Q280 76 280 120V236Z',
      fill: _Tone.dark,
    ),
    const _Layer(
      'M96 236V116Q96 62 195 62Q294 62 294 116V236 '
      'M110 236V120Q110 76 195 76Q280 76 280 120V236 M84 62H306M90 54H300',
      line: _l,
    ),
    const _Layer(
      'M160 206C150 182 168 170 172 150C182 168 178 178 188 186'
      'C190 168 198 156 196 136C214 160 222 176 214 198'
      'C222 190 226 180 226 170C238 190 236 204 228 214Z',
      fill: _Tone.ink,
      fillOpacity: 0.32,
    ),
    const _Layer(
      'M176 206C172 192 182 184 184 172C192 186 192 196 198 200'
      'C202 190 206 184 206 176C214 190 214 202 210 210Z',
      fill: _Tone.ink,
      fillOpacity: 0.3,
    ),
    const _Layer('M140 176H250M140 176V182M250 176V182', line: _l),
    _Layer(
      [for (var x = 150.0; x <= 240; x += 12) 'M$x 172V180'].join(),
      line: 0.16,
    ),
    _Layer(
      '${_roundRect(150, 212, 90, 10, 5)} ${_roundRect(160, 204, 70, 9, 4)}',
      fill: _Tone.forest,
      line: _l,
    ),
    _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
    const _Layer('M0 236H390', line: _l),
    _Layer(
      [
        for (final (x, y) in [(318.0, 226.0), (338.0, 226.0), (328.0, 210.0)])
          _circle(x, y, 10),
      ].join(' '),
      fill: _Tone.forest,
      line: _l,
    ),
  ]),
  // A chandelier over a row of tables, each with its candle.
  HeaderDrawingScene.chandelierRoom: _Scene(
    [
      _Layer(
        '${_rect(64, 46, 52, 150)} ${_rect(169, 46, 52, 150)} '
        '${_rect(274, 46, 52, 150)}',
        fill: _Tone.mid,
      ),
      const _Layer(
        'M64 196V46H116V196M169 196V46H221V196M274 196V46H326V196 '
        'M90 46V196M195 46V196M300 46V196M64 120H116M169 120H221M274 120H326',
        line: 0.12,
      ),
      const _Layer('M195 0V52', line: _l),
      const _Layer(
        'M151 80Q195 104 239 80M163 92Q195 110 227 92M195 52L151 80M195 52L239 80'
        'M195 52V110',
        line: _l,
      ),
      _Layer(
        [
          for (final (x, y) in [
            (151.0, 80.0),
            (173.0, 89.0),
            (195.0, 92.0),
            (217.0, 89.0),
            (239.0, 80.0),
            (163.0, 92.0),
            (227.0, 92.0),
          ])
            'M$x ${y}q3-5 0-10q-3 5 0 10Z',
        ].join(' '),
        fill: _Tone.ink,
        fillOpacity: 0.36,
      ),
      _Layer(_rect(0, 228, 390, 72), fill: _Tone.dark),
      const _Layer('M0 228H390', line: _l),
      _Layer(
        [
          for (final x in [78.0, 195.0, 312.0]) ...[
            _ellipse(x, 214, 40, 6),
            'M$x 220V262M${x - 14} 262H${x + 14}',
          ],
        ].join(' '),
        line: _l,
      ),
      _Layer(
        [
          for (final x in [78.0, 195.0, 312.0]) 'M$x 208q3-6 0-12q-3 6 0 12Z',
        ].join(' '),
        fill: _Tone.ink,
        fillOpacity: 0.36,
      ),
    ],
    hangers: const [195],
  ),
  // A table for two by a tall window, the night and its moon outside.
  HeaderDrawingScene.tableForTwo: _Scene([
    const _Layer('M120 236V96A75 75 0 0 1 270 96V236Z', fill: _Tone.dark),
    _Layer(_circle(232, 86, 14), fill: _Tone.ink, fillOpacity: 0.12),
    const _Layer(
      'M120 236V96A75 75 0 0 1 270 96V236 M195 21V236M120 140H270',
      line: _l,
    ),
    const _Layer('M106 236V92A89 89 0 0 1 284 92V236', line: 0.1),
    _Layer(_rect(0, 236, 390, 64), fill: _Tone.mid),
    const _Layer('M0 236H390', line: _l),
    _Layer(_ellipse(195, 224, 56, 7), fill: _Tone.forest, line: _l),
    const _Layer('M195 231V280M178 280H212', line: _l),
    const _Layer('M195 214V202', line: _l),
    const _Layer(
      'M195 200q4-7 0-14q-4 7 0 14Z',
      fill: _Tone.ink,
      fillOpacity: 0.42,
    ),
    const _Layer(
      'M164 206c-1 8 1 12 5 13c4-1 6-5 5-13Z M216 206c-1 8 1 12 5 13c4-1 6-5 5-13Z '
      'M169 219V224M221 219V224',
      line: _l,
    ),
    const _Layer(
      'M112 290V230q0-12 12-12M278 290V230q0-12-12-12 M100 250H138M252 250H290',
      line: 0.18,
    ),
  ]),
  // An imperial staircase: one flight up to the landing under a tall
  // window, the banisters curling out at the foot, a chandelier above.
  HeaderDrawingScene.grandStaircase: _Scene(
    [
      _Layer(_rect(40, 30, 310, 206), fill: _Tone.mid),
      const _Layer('M165 120V70A30 30 0 0 1 225 70V120Z', fill: _Tone.dark),
      const _Layer(
        'M165 120V70A30 30 0 0 1 225 70V120Z M195 40V120M165 88H225',
        line: _l,
      ),
      const _Layer('M150 130L96 236H294L240 130Z', fill: _Tone.forest),
      const _Layer('M110 130H280M150 130L96 236M240 130L294 236', line: _l),
      _Layer(
        [
          for (var i = 1; i < 8; i++)
            'M${150 - i * 6.75} ${130 + i * 13.25}H${240 + i * 6.75}',
        ].join(),
        line: 0.14,
      ),
      const _Layer(
        'M150 112L96 218Q84 236 66 232M240 112L294 218Q306 236 324 232'
        'M150 112V130M240 112V130M110 112H150M240 112H280',
        line: _l,
      ),
      _Layer('${_circle(66, 232, 5)} ${_circle(324, 232, 5)}', line: _l),
      const _Layer(
        'M195 0V12M171 22Q195 34 219 22M195 12L171 22M195 12L219 22',
        line: _l,
      ),
      _Layer(
        [
          for (final x in [171.0, 183.0, 195.0, 207.0, 219.0])
            'M$x ${x == 195 ? 30 : 24}q2.5-4 0-8q-2.5 4 0 8Z',
        ].join(' '),
        fill: _Tone.ink,
        fillOpacity: 0.36,
      ),
      _Layer(_rect(0, 236, 390, 64), fill: _Tone.dark),
      const _Layer('M0 236H390', line: _l),
    ],
    hangers: const [195],
  ),
  // A pool at dusk: the water with its ladder, a parasol between two
  // loungers on the deck in front.
  HeaderDrawingScene.poolside: _Scene([
    const _Layer('M0 140Q100 128 200 138T390 134', line: 0.12),
    _Layer(_rect(0, 150, 390, 150), fill: _Tone.mid),
    const _Layer('M0 150H390', line: 0.14),
    _Layer(_roundRect(60, 164, 270, 44, 6), fill: _Tone.forest),
    _Layer(_roundRect(60, 164, 270, 44, 6), line: _l),
    const _Layer(
      'M86 178h26M140 190h34M206 178h30M262 192h28M104 198h18M176 202h22',
      line: 0.3,
    ),
    const _Layer(
      'M86 178h26M140 190h34M206 178h30M262 192h28',
      fill: _Tone.ink,
      fillOpacity: 0.2,
    ),
    const _Layer(
      'M300 150V176M312 150V176M300 156H312M300 164H312M300 150q6-8 12 0',
      line: _l,
    ),
    const _Layer(
      'M92 252H158L172 232M92 252V262M152 252V262 '
      'M298 252H232L218 232M298 252V262M238 252V262',
      line: _l,
    ),
    const _Layer('M154 222Q195 196 236 222Z', fill: _Tone.forest, line: _l),
    const _Layer('M195 210V266M186 266H204', line: _l),
    _Layer(_rect(0, 266, 390, 34), fill: _Tone.dark),
    const _Layer('M0 266H390', line: 0.12),
  ], light: const _Light(282, 70, 16)),
  // French doors open onto a balcony, hills and water beyond.
  HeaderDrawingScene.balconyView: _Scene([
    _Layer(_rect(0, 0, 390, 300), fill: _Tone.mid, fillOpacity: 0.6),
    _Layer(_rect(100, 40, 190, 210), fill: _Tone.dark),
    const _Layer(
      'M100 170Q150 140 200 156T290 146V250H100Z',
      fill: _Tone.forest,
    ),
    const _Layer('M100 196Q190 186 290 196', line: 0.12),
    _Layer(_circle(236, 92, 13), fill: _Tone.ink, fillOpacity: 0.12),
    _Layer(_rect(100, 40, 190, 210), line: _l),
    const _Layer(
      'M100 40L62 56V266L100 250 M290 40L328 56V266L290 250',
      fill: _Tone.mid,
      line: _l,
    ),
    const _Layer(
      'M70 110L94 100M70 170L94 160M320 110L296 100M320 170L296 160',
      line: 0.14,
    ),
    const _Layer('M84 214H306M84 250H306', line: _l),
    _Layer(
      [for (var x = 96.0; x <= 296; x += 14) 'M$x 214V250'].join(),
      line: 0.16,
    ),
    _Layer(_rect(0, 266, 390, 34), fill: _Tone.dark),
    const _Layer('M0 266H390', line: _l),
  ]),
  // A chalet below the peaks, its windows lit, pines around it.
  HeaderDrawingScene.mountainChalet: _Scene([
    const _Layer(
      'M0 170L80 70L140 130L210 40L300 130L340 96L390 150V300H0Z',
      fill: _Tone.mid,
    ),
    const _Layer(
      'M0 170L80 70L140 130L210 40L300 130L340 96L390 150',
      line: 0.14,
    ),
    const _Layer('M66 88L80 70L96 90M196 58L210 40L226 60', line: 0.2),
    const _Layer('M0 236Q195 212 390 236V300H0Z', fill: _Tone.dark),
    const _Layer('M140 236V176L195 136L250 176V236Z', fill: _Tone.forest),
    const _Layer(
      'M126 186L195 132L264 186M140 236V176M250 236V176M140 236H250',
      line: _l,
    ),
    _Layer(
      '${_rect(156, 192, 22, 22)} ${_rect(212, 192, 22, 22)} '
      '${_rect(184, 160, 22, 18)}',
      fill: _Tone.ink,
      fillOpacity: 0.16,
    ),
    _Layer(
      '${_rect(156, 192, 22, 22)} ${_rect(212, 192, 22, 22)} '
      '${_rect(184, 160, 22, 18)} M167 192V214M223 192V214M195 160V178',
      line: _l,
    ),
    const _Layer('M232 152V132H242V160', line: _l),
    const _Layer(
      'M58 236L76 184L94 236Z M86 236L100 198L114 236Z '
      'M296 236L314 180L332 236Z M324 236L338 200L352 236Z',
      fill: _Tone.mid,
      line: _l,
    ),
  ], light: const _Light(290, 52, 13)),
  // The reception desk: a rack of keys behind it, the bell, a lamp.
  HeaderDrawingScene.reception: _Scene([
    _Layer(_rect(90, 40, 210, 120), fill: _Tone.mid),
    _Layer(
      [
        for (var row = 0; row < 4; row++)
          for (var col = 0; col < 7; col++)
            _rect(100.0 + col * 28, 50.0 + row * 27, 22, 21),
      ].join(' '),
      line: 0.1,
    ),
    _Layer(
      [
        for (var row = 0; row < 4; row++)
          for (var col = 0; col < 7; col++)
            if ((row * 5 + col * 2) % 3 != 0)
              'M${111.0 + col * 28} ${54.0 + row * 27}v9 '
                  '${_circle(111.0 + col * 28, 66.0 + row * 27, 3)}',
      ].join(' '),
      line: 0.2,
    ),
    _Layer(_rect(90, 40, 210, 120), line: _l),
    _Layer(_rect(40, 184, 310, 62), fill: _Tone.forest),
    const _Layer('M30 184H360M40 184V246M350 184V246M40 192H350', line: _l),
    const _Layer('M150 184q12-14 24 0Z', fill: _Tone.forest, line: _l),
    const _Layer('M162 170V166', line: _l),
    const _Layer('M282 184V150M270 150L276 132H288L294 150Z', line: _l),
    const _Layer(
      'M270 150L276 132H288L294 150Z',
      fill: _Tone.ink,
      fillOpacity: 0.3,
    ),
    _Layer(_rect(0, 246, 390, 54), fill: _Tone.dark),
    const _Layer('M0 246H390', line: _l),
  ]),
  HeaderDrawingScene.party: _Scene([
    const _Layer('${_rooftops}V300H0Z', fill: _Tone.mid),
    _Layer(
      '${_circle(127, 119, 11)} ${_circle(229, 127, 11)} ${_circle(178, 166, 11)}',
      fill: _Tone.ink,
      fillOpacity: 0.05,
    ),
    _Layer(
      [for (final p in _bulbs) _circle(p.dx, p.dy + 7, 3)].join(' '),
      fill: _Tone.ink,
      fillOpacity: 0.32,
    ),
    const _Layer(_rooftops, line: 0.12),
    const _Layer('M24 300V70M366 300V80', line: _l),
    _Layer(
      'M24 76Q195 160 366 86M24 118Q195 196 366 128 '
      '${[for (final p in _bulbs) 'M${p.dx} ${p.dy}v4'].join()}',
      line: 0.18,
    ),
  ]),
  HeaderDrawingScene.vineyardRows: _Scene([
    const _Layer(
      'M0 170C80 130 170 140 250 165C310 182 350 175 390 160V300H0Z',
      fill: _Tone.forest,
    ),
    const _Layer(
      'M0 215C90 185 200 190 290 210C340 221 370 218 390 212V300H0Z',
      fill: _Tone.mid,
    ),
    const _Layer(
      'M-10 300L120 178M30 300L150 182M70 300L180 186M110 300L210 190'
      'M150 300L240 194M190 300L268 199M230 300L296 204M270 300L322 208'
      'M310 300L348 212M350 300L372 214',
      line: 0.18,
    ),
  ], light: const _Light(318, 78, 22)),
  HeaderDrawingScene.vineyardHouse: _Scene([
    const _Layer(
      'M0 190C70 150 150 132 230 140C300 148 350 170 390 182V300H0Z',
      fill: _Tone.forest,
    ),
    const _Layer('M0 236C100 214 220 218 390 240V300H0Z', fill: _Tone.mid),
    const _Layer(
      'M0 205C80 168 160 154 240 160C310 168 350 188 390 198'
      'M0 220C90 188 170 176 250 182C320 190 360 206 390 214'
      'M0 234C100 206 180 198 260 204C330 210 365 222 390 228',
      line: 0.14,
    ),
    const _Layer(
      'M0 258C110 238 230 242 390 262M0 278C120 258 240 262 390 282'
      'M0 296C130 278 250 282 390 300'
      'M290 300C250 262 270 220 236 190C220 172 214 156 210 140',
      line: 0.12,
    ),
    _Layer(
      '${_rect(176, 112, 52, 26)} ${_rect(150, 100, 18, 38)}',
      fill: _Tone.mid,
      line: _l,
    ),
    const _Layer('M170 112L202 94L234 112M146 100L159 88L172 100', line: _l),
    _Layer(
      '${_rect(186, 120, 6, 8)} ${_rect(200, 120, 6, 8)} '
      '${_rect(214, 120, 6, 8)} ${_rect(156, 108, 6, 8)}',
      line: 0.16,
    ),
    _Layer(
      '${_ellipse(250, 125, 5, 18)} ${_ellipse(262, 127, 5, 18)} '
      '${_ellipse(274, 129, 5, 18)} ${_ellipse(120, 129, 5, 18)}',
      fill: _Tone.mid,
      line: _l,
    ),
  ], light: const _Light(318, 62, 18)),
  HeaderDrawingScene.vineyardCellar: _Scene([
    const _Layer('M40 250V140A155 120 0 0 1 350 140V250Z', fill: _Tone.mid),
    const _Layer('M120 250V160A75 65 0 0 1 270 160V250Z', fill: _Tone.forest),
    _Layer(_circle(195, 168, 24), fill: _Tone.ink, fillOpacity: 0.06),
    _Layer(_rect(0, 250, 390, 50), fill: _Tone.dark),
    const _Layer('M40 250V140A155 120 0 0 1 350 140V250M0 250H390', line: _l),
    const _Layer('M80 250V150A115 90 0 0 1 310 150V250', line: 0.14),
    const _Layer('M120 250V160A75 65 0 0 1 270 160V250', line: 0.16),
    const _Layer('M150 250V168A45 42 0 0 1 240 168V250', line: 0.12),
    const _Layer(
      'M40 250L-20 300M120 250L80 300M270 250L310 300M350 250L410 300'
      'M195 250V300',
      line: 0.08,
    ),
    _Layer(
      [for (final b in _barrels) _circle(b.dx, b.dy, 24)].join(' '),
      fill: _Tone.forest,
      line: _l,
    ),
    _Layer(
      [for (final b in _barrels) _circle(b.dx, b.dy, 16)].join(' '),
      line: 0.12,
    ),
    _Layer(
      [for (final b in _barrels) _circle(b.dx, b.dy, 3)].join(' '),
      line: 0.16,
    ),
  ]),
  HeaderDrawingScene.train: _Scene([
    const _Layer(
      'M0 200L60 146L104 176L170 114L236 168L300 130L390 188V300H0Z',
      fill: _Tone.forest,
    ),
    _Layer(_rect(0, 196, 390, 104), fill: _Tone.mid),
    const _Layer('$_viaductArches Z', fill: _Tone.ground),
    const _Layer(
      'M0 200L60 146L104 176L170 114L236 168L300 130L390 188',
      line: 0.12,
    ),
    const _Layer('M0 196H390', line: _l),
    const _Layer('M0 204H390', line: 0.16),
    const _Layer(_viaductArches, line: 0.16),
    _Layer(_roundRect(40, 146, 300, 44, 6), fill: _Tone.forest, line: _l),
    const _Layer('M44 146Q190 132 336 146', line: _l),
    _Layer(
      [for (var x = 58.0; x <= 298; x += 30) _rect(x, 156, 20, 14)].join(' '),
      line: 0.18,
    ),
    const _Layer('M40 176H340', line: 0.14),
    _Layer('${_rect(46, 154, 6, 28)} ${_rect(328, 154, 6, 28)}', line: 0.16),
    _Layer(
      '${_circle(80, 192, 6)} ${_circle(100, 192, 6)} '
      '${_circle(280, 192, 6)} ${_circle(300, 192, 6)}',
      fill: _Tone.mid,
      line: _l,
    ),
  ], light: const _Light(66, 62, 18)),
  HeaderDrawingScene.sailingYacht: _Scene([
    _Layer(_rect(0, 206, 390, 94), fill: _Tone.mid),
    // Gaff mainsail, foresail and jib, set from two masts.
    const _Layer(
      'M196 190V80L148 96L120 190Z M256 190V100L218 112L206 190Z '
      'M262 98L368 178L300 190Z',
      fill: _Tone.mid,
      line: _l,
    ),
    const _Layer('M64 194L84 220H300L330 190Z', fill: _Tone.forest, line: _l),
    _Layer(_rect(96, 182, 40, 12), fill: _Tone.mid, line: _l),
    const _Layer(
      'M200 196V70M260 196V92M330 190L372 176'
      'M200 70L212 74L200 78',
      line: _l,
    ),
    const _Layer('M70 198H326', line: 0.16),
    const _Layer('M200 70L84 196M260 92L330 190', line: 0.1),
    _Layer(
      [
        for (final x in const [102.0, 112.0, 122.0]) _rect(x, 186, 6, 5),
      ].join(' '),
      line: 0.16,
    ),
    const _Layer('M0 206H390', line: 0.16),
    const _Layer('M290 216H322M294 226H318M298 236H314', line: 0.14),
    const _Layer(
      'M40 224H120M230 232H280M20 248H150M200 262H370M60 280H210',
      line: 0.1,
    ),
    const _Layer('M90 226H290', line: 0.08),
  ], light: const _Light(306, 64, 20)),
  HeaderDrawingScene.ship: _Scene([
    _Layer(_rect(0, 206, 390, 94), fill: _Tone.mid),
    _Layer(
      '${_rect(120, 160, 150, 28)} ${_rect(150, 140, 90, 20)}',
      fill: _Tone.mid,
    ),
    const _Layer('M58 188L78 214H316L340 186Z', fill: _Tone.forest, line: _l),
    _Layer(_rect(196, 116, 18, 24), fill: _Tone.forest),
    const _Layer('M0 206H390M64 196H332', line: 0.16),
    _Layer(
      [for (var x = 100.5; x <= 300.5; x += 25) _circle(x, 203, 2.5)].join(' '),
      line: 0.2,
    ),
    const _Layer(
      'M120 188V160h150v28M150 160V140h90v20M196 140V116h18v24'
      'M132 160V118M132 128H146',
      line: _l,
    ),
    _Layer(
      [
        for (final x in const [
          134.0,
          150.0,
          166.0,
          182.0,
          198.0,
          214.0,
          230.0,
          246.0,
        ])
          _rect(x, 168, 10, 8),
      ].join(' '),
      line: 0.14,
    ),
    const _Layer('M160 146h70', line: 0.16),
    const _Layer('M290 216H322M294 226H318M298 236H314', line: 0.14),
    const _Layer(
      'M40 224H120M230 232H280M20 248H150M200 262H370M60 280H210',
      line: 0.1,
    ),
    const _Layer('M96 220H300', line: 0.08),
  ], light: const _Light(306, 64, 20)),
};

const String _viaductArches =
    'M7 300V238A25 25 0 0 1 57 238V300 M71 300V238A25 25 0 0 1 121 238V300 '
    'M135 300V238A25 25 0 0 1 185 238V300 M199 300V238A25 25 0 0 1 249 238V300 '
    'M263 300V238A25 25 0 0 1 313 238V300 M327 300V238A25 25 0 0 1 377 238V300';

// Barrel ends in the cellar: two on the floor and one on top, each side.
const List<Offset> _barrels = [
  Offset(70, 226),
  Offset(118, 226),
  Offset(94, 186),
  Offset(272, 226),
  Offset(320, 226),
  Offset(296, 186),
];

const String _arches =
    'M74 222V110A31 31 0 0 1 136 110V222Z M164 222V110A31 31 0 0 1 226 110V222Z '
    'M254 222V110A31 31 0 0 1 316 110V222Z';

const String _rooftops =
    'M0 240H40V222H70V232H110V214L124 204L138 214V236H190V226H230V240'
    'H260V218H300V228H340V210H360V240H390';

// Where each bulb's drop hangs from the two strings of lights.
// Bulbs along the terrace's two strings (quadratic curves from the posts).
final List<Offset> _terraceBulbs = [
  for (final (y0, cy) in const [(70.0, 140.0), (104.0, 168.0)])
    for (var i = 1; i < 10; i++)
      Offset(_q(i / 10, 24, 195, 366), _q(i / 10, y0, cy, y0)),
];

double _q(double t, double a, double b, double c) =>
    (1 - t) * (1 - t) * a + 2 * (1 - t) * t * b + t * t * c;

const List<Offset> _bulbs = [
  Offset(58, 91),
  Offset(92, 103),
  Offset(127, 112),
  Offset(161, 118),
  Offset(195, 121),
  Offset(229, 120),
  Offset(263, 116),
  Offset(298, 109),
  Offset(332, 99),
  Offset(75, 138),
  Offset(127, 152),
  Offset(178, 159),
  Offset(229, 159),
  Offset(281, 153),
  Offset(332, 140),
];

String _glass(double x) =>
    'M${x - 15} 120c-2 28 3 48 15 52c12-4 17-24 15-52'
    'M$x 172V210M${x - 13} 214q13-6 26 0';
