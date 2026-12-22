import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'world.dart';

/// A calm two-tone map: neutral land on a soft ocean, hairline borders. Color is kept for what means something
/// (the answer, a pin, the countries found).
class MapPalette {
  const MapPalette._(this.ocean, this.land, this.border, this.territory, this.ink);

  final Color ocean, land, border, territory, ink;

  static const light = MapPalette._(
    Color(0xFFDCE6F2),
    Color(0xFFFFFFFF),
    Color(0xFFBCC7D6),
    Color(0xFFEEF1F6),
    Color(0xFF1A1D29),
  );
  static const dark = MapPalette._(
    Color(0xFF0B0F19),
    Color(0xFF1E2333),
    Color(0xFF363F57),
    Color(0xFF151A27),
    Color(0xFFE9ECF5),
  );

  static MapPalette of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// One color per continent, for the countries found in the Atlas.
Color regionColor(Region? r) => switch (r) {
  Region.africa => const Color(0xFFF29D0C),
  Region.americas => const Color(0xFFFF5B4A),
  Region.asia => const Color(0xFF0FA97A),
  Region.europe => const Color(0xFF2F7BFF),
  Region.oceania => const Color(0xFF7B5CFF),
  null => const Color(0xFF8A8FA3),
};

/// Maps projected coordinates (EqualEarth) onto the widget, letterboxed.
class _Frame {
  _Frame(this.size) : k = math.min(size.width / EqualEarth.world.width, size.height / EqualEarth.world.height) {
    o = Offset(size.width - EqualEarth.world.width * k, size.height - EqualEarth.world.height * k) / 2;
  }
  final Size size;
  final double k;
  late final Offset o;

  Offset toLocal(Offset projected) => o + (projected - EqualEarth.world.topLeft) * k;
  Offset fromLocal(Offset local) => (local - o) / k + EqualEarth.world.topLeft;
  Rect rectToLocal(Rect projected) => Rect.fromPoints(toLocal(projected.topLeft), toLocal(projected.bottomRight));
}

final _paths = <String, Path>{};

/// The country's outline in projected coordinates, built once.
Path countryPath(Country c) => _paths.putIfAbsent(c.id, () {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final poly in c.polygons) {
    for (final r in poly) {
      for (var i = 0; i < r.length; i += 2) {
        final p = EqualEarth.project(r[i], r[i + 1]);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
    }
  }
  return path;
});

/// The flat map. Only looked at and moved around: countries are tapped on the [Globe].
class WorldMap extends StatefulWidget {
  const WorldMap({super.key, this.fill, this.view});

  /// Color of each map unit; null uses the plain land color.
  final Color? Function(Country c)? fill;

  /// First view (lon/lat box); the whole world when null.
  final Rect? view;

  @override
  State<WorldMap> createState() => WorldMapState();
}

class WorldMapState extends State<WorldMap> with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  Animation<Matrix4>? _moveTween;
  _Frame? _frame;

  /// The last box asked for, applied again when the map changes size (the keyboard squeezes it).
  Rect? _focused;

  @override
  void initState() {
    super.initState();
    _move.addListener(() => _transform.value = _moveTween!.value);
  }

  @override
  void dispose() {
    _transform.dispose();
    _move.dispose();
    super.dispose();
  }

  /// Zooms onto a lon/lat box.
  void focus(Rect lonLat, {bool animate = true}) {
    _focused = lonLat;
    final frame = _frame;
    final area = Offset.zero & (frame?.size ?? Size.zero);
    // Squeezed to nothing (keyboard up): wait for a real size, see build().
    if (frame == null || area.width < 40 || area.height < 40) return;
    final r = frame.rectToLocal(EqualEarth.rect(lonLat));
    final s = math.min(area.width / math.max(r.width, 1), area.height / math.max(r.height, 1)).clamp(1.0, 300.0);
    var tx = area.center.dx - s * r.center.dx, ty = area.center.dy - s * r.center.dy;
    tx = tx.clamp(area.width - s * area.width, 0);
    ty = ty.clamp(area.height - s * area.height, 0);
    final target = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
    if (!animate) {
      _move.stop(); // or a move planned for the old size would land after this one
      _transform.value = target;
      return;
    }
    _moveTween = Matrix4Tween(
      begin: _transform.value.clone(),
      end: target,
    ).animate(CurvedAnimation(parent: _move, curve: Curves.easeInOutCubic));
    _move.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final palette = MapPalette.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final old = _frame;
        _frame = _Frame(box.biggest);
        if (old == null || old.size != box.biggest) {
          // Read once the frame is done: a focus() asked for during this frame (next round) wins over the old one.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final target = _focused ?? widget.view;
            if (target != null) focus(target, animate: false);
          });
        }
        return ColoredBox(
          color: palette.ocean,
          child: InteractiveViewer(
            transformationController: _transform,
            maxScale: 300, // Close-up starts very close
            boundaryMargin: const EdgeInsets.all(120),
            child: CustomPaint(size: box.biggest, painter: _MapPainter(_frame!, _transform, palette, widget.fill)),
          ),
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.frame, this.transform, this.palette, this.fill) : super(repaint: transform);

  final _Frame frame;
  final TransformationController transform;
  final MapPalette palette;
  final Color? Function(Country c)? fill;

  Color _colorOf(Country c) => fill?.call(c) ?? (c.quiz ? palette.land : palette.territory);

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = transform.value.getMaxScaleOnAxis();
    // One screen pixel, in projected units.
    final px = 1 / (frame.k * zoom);
    canvas.save();
    canvas.translate(frame.o.dx, frame.o.dy);
    canvas.scale(frame.k);
    canvas.translate(-EqualEarth.world.left, -EqualEarth.world.top);

    // Hairline borders, a touch heavier when zoomed in.
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (zoom < 3 ? 0.6 : 0.9) * px
      ..strokeJoin = StrokeJoin.round
      ..color = palette.border;
    final paint = Paint();
    final world = World.instance;
    for (final c in world.units) {
      final path = countryPath(c);
      canvas.drawPath(path, paint..color = _colorOf(c));
      canvas.drawPath(path, border);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.fill != fill || old.palette != palette || old.frame.size != frame.size;
}

final _shapes = <String, Path>{};

/// The country's main land (big parts and the islands next to them) seen from above, in a local plane.
Path shapePath(Country c) => _shapes.putIfAbsent(c.id, () {
  final k = math.cos(c.lat * math.pi / 180);
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final poly in c.polygons.take(c.mainCount)) {
    for (final r in poly) {
      for (var i = 0; i < r.length; i += 2) {
        final x = ((r[i] - c.lon + 540) % 360 - 180) * k, y = -r[i + 1];
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      path.close();
    }
  }
  return path;
});

/// A country's silhouette, flat.
class ShapeView extends StatelessWidget {
  const ShapeView(this.country, {super.key, required this.color, this.alignment = Alignment.center});

  final Country country;
  final Color color;

  /// Where the shape sits when the box is wider or taller.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ShapePainter(country, color, alignment), child: const SizedBox.expand());
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.country, this.color, this.alignment);

  final Country country;
  final Color color;
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    final src = shapePath(country);
    final b = src.getBounds();
    if (b.width == 0 && b.height == 0) return;
    final s = math.min(size.width / math.max(b.width, 1e-6), size.height / math.max(b.height, 1e-6)) * 0.9;
    final at = alignment.inscribe(b.size * s, Offset.zero & size).center;
    final m = Matrix4.identity()
      ..translateByDouble(at.dx, at.dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1)
      ..translateByDouble(-b.center.dx, -b.center.dy, 0, 1);
    canvas.drawPath(src.transform(m.storage), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.country != country || old.color != color || old.alignment != alignment;
}
