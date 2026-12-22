import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'map.dart';
import 'store.dart';
import 'ui.dart';
import 'world.dart';

/// Something worth collecting. Computed from what the store remembers, so past progress counts.
class Stamp {
  const Stamp(this.id, this.name, this.how, this.color, this.count, this.goal, {this.region, this.icon, this.number});
  final String id, name, how;
  final Color color;
  final int count, goal;

  /// What's printed on it: a continent, an icon or a number.
  final Region? region;
  final IconData? icon;
  final String? number;

  bool get earned => count >= goal;
}

/// Every stamp, with how far along it is.
List<Stamp> allStamps(Store s) {
  final world = World.instance, known = s.known;
  Stamp found(int goal, String name) => Stamp(
    'found.$goal',
    name,
    tr('Find $goal countries', 'Trouve $goal pays'),
    const Color(0xFF17536F),
    known.length,
    goal,
    number: '$goal',
  );
  return [
    for (final r in Region.values)
      Stamp(
        'region.${r.key}',
        r.label,
        tr('Find every country', 'Trouve tous les pays'),
        regionColor(r),
        world.inRegion(r).where((c) => known.contains(c.id)).length,
        world.inRegion(r).length,
        region: r,
      ),
    found(25, tr('Setting off', 'Le départ')),
    found(100, tr('Well traveled', 'Grand voyageur')),
    found(world.countries.length, tr('The whole world', 'Le monde entier')),
    Stamp(
      'trip',
      tr('Shortest way', 'Au plus court'),
      tr('Finish a perfect road trip', 'Réussis un trajet parfait'),
      Mode.route.color,
      s.tripsPerfect,
      1,
      icon: Mode.route.icon,
    ),
    Stamp(
      'streak',
      tr('A full week', 'Une semaine'),
      tr('Solve 7 mystery countries in a row', 'Trouve 7 pays mystère de suite'),
      Mode.daily.color,
      s.bestStreak,
      7,
      icon: Icons.local_fire_department_rounded,
    ),
    Stamp(
      'run',
      tr('Five for five', 'Cinq sur cinq'),
      tr('Finish a perfect daily run', 'Réussis un tour du jour parfait'),
      Mode.run.color,
      s.runsPerfect,
      1,
      icon: Mode.run.icon,
    ),
    Stamp(
      'higher',
      tr('Ten in a row', 'Dix de suite'),
      tr('Reach 10 in Higher or lower', 'Atteins 10 dans Plus ou moins'),
      Mode.higher.color,
      s.bestEver(Mode.higher.name),
      10,
      icon: Mode.higher.icon,
    ),
  ];
}

final _lands = <Region, Path>{};

/// A continent's countries, in projected coordinates.
Path _land(Region r) => _lands.putIfAbsent(r, () {
  final path = Path();
  for (final c in World.instance.inRegion(r)) {
    path.addPath(countryPath(c), Offset.zero);
  }
  return path;
});

/// A postage stamp: perforated paper around a colored print. Not earned yet, only its outline.
class StampView extends StatelessWidget {
  const StampView(this.stamp, {super.key});
  final Stamp stamp;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ink = stamp.earned ? Colors.white : cs.onSurfaceVariant.withValues(alpha: 0.45);
    return AspectRatio(
      aspectRatio: 0.84,
      child: CustomPaint(
        painter: _StampPainter(stamp, ink, stamp.earned ? null : cs.outlineVariant),
        child: stamp.region != null
            ? null
            : FractionallySizedBox(
                widthFactor: 0.6,
                heightFactor: 0.5,
                child: FittedBox(
                  child: stamp.icon != null
                      ? Icon(stamp.icon, color: ink)
                      : Text(stamp.number!, style: display(40, color: ink)),
                ),
              ),
      ),
    );
  }
}

class _StampPainter extends CustomPainter {
  _StampPainter(this.stamp, this.ink, this.outline);
  final Stamp stamp;
  final Color ink;

  /// Set when the stamp isn't earned.
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    // Half circles bitten out of the edges, a whole number of them per side.
    final hole = size.width / 34;
    final holes = Path();
    void side(Offset from, Offset to) {
      final n = ((to - from).distance / (hole * 3.4)).round();
      for (var i = 0; i <= n; i++) {
        holes.addOval(Rect.fromCircle(center: Offset.lerp(from, to, i / n)!, radius: hole));
      }
    }

    final r = Offset.zero & size;
    side(r.topLeft, r.topRight);
    side(r.bottomLeft, r.bottomRight);
    side(r.topLeft, r.bottomLeft);
    side(r.topRight, r.bottomRight);
    final paper = Path.combine(PathOperation.difference, Path()..addRect(r), holes);
    final print = r.deflate(size.width * 0.09);
    if (outline case final line?) {
      canvas.drawPath(
        paper,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = line,
      );
    } else {
      canvas.drawPath(paper.shift(const Offset(0, 1.5)), Paint()..color = Colors.black.withValues(alpha: 0.14));
      canvas.drawPath(paper, Paint()..color = const Color(0xFFFDFDFB));
      canvas.drawPath(
        paper,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.black.withValues(alpha: 0.16),
      );
      canvas.drawRect(print, Paint()..color = stamp.color);
    }
    final region = stamp.region;
    if (region == null) return;
    final box = EqualEarth.rect(region.view);
    final k = math.min(print.width / box.width, print.height / box.height) * 0.94;
    canvas
      ..save()
      ..clipRect(print)
      ..translate(print.center.dx, print.center.dy)
      ..scale(k)
      ..translate(-box.center.dx, -box.center.dy)
      ..drawPath(_land(region), Paint()..color = ink)
      ..restore();
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.stamp.id != stamp.id || old.stamp.earned != stamp.earned || old.ink != ink || old.outline != outline;
}

/// The collection.
class StampsPage extends StatelessWidget {
  const StampsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stamps = allStamps(Store.instance);
    final earned = stamps.where((s) => s.earned).length;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            GameBar(
              title: tr('Stamps', 'Timbres'),
              subtitle: tr('$earned of ${stamps.length} collected', '$earned sur ${stamps.length}'),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: LayoutBuilder(
                  builder: (context, box) => Wrap(
                    spacing: 16,
                    runSpacing: 22,
                    children: [
                      for (final s in stamps)
                        SizedBox(
                          width: (box.maxWidth - 32) / 3,
                          child: Column(
                            children: [
                              StampView(s),
                              const SizedBox(height: 8),
                              Text(
                                s.name,
                                textAlign: TextAlign.center,
                                style: display(14, weight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.how,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, height: 1.3, color: cs.onSurfaceVariant),
                              ),
                              if (!s.earned && s.goal > 1)
                                Text('${s.count}/${s.goal}', style: display(13, weight: FontWeight.w700)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The stamps earned since the last time this was asked.
List<Stamp> takeNewStamps() {
  final store = Store.instance, seen = store.stampsSeen;
  final earned = allStamps(store).where((s) => s.earned).toList();
  store.stampsSeen = {...?seen, for (final s in earned) s.id};
  // Null: the first start with stamps. What was already earned is in the collection, no need to announce it all.
  return seen == null ? const [] : earned.where((s) => !seen.contains(s.id)).toList();
}

/// Shows off new stamps.
Future<void> showNewStamps(BuildContext context, List<Stamp> stamps) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            stamps.length == 1 ? tr('New stamp', 'Nouveau timbre') : tr('New stamps', 'Nouveaux timbres'),
            textAlign: TextAlign.center,
            style: display(26),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 18,
            children: [
              for (final s in stamps)
                SizedBox(
                  width: stamps.length == 1 ? 168 : 108,
                  child: Column(
                    children: [
                      TweenAnimationBuilder(
                        tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : 1.5, end: 1.0),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeInCubic,
                        builder: (context, v, child) => Transform.scale(scale: v, child: child),
                        child: StampView(s),
                      ),
                      const SizedBox(height: 10),
                      Text(s.name, textAlign: TextAlign.center, style: display(17)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          BigButton(
            tr('Add to my collection', 'Ajouter à ma collection'),
            color: Theme.of(context).colorScheme.onSurface,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  ),
);
