import 'dart:async';

import 'package:flutter/material.dart';

import 'atlas.dart';
import 'closeup.dart';
import 'globe.dart';
import 'guess.dart';
import 'higher.dart';
import 'map.dart';
import 'neighbors.dart';
import 'pin.dart';
import 'route.dart';
import 'run.dart';
import 'rush.dart';
import 'settings.dart';
import 'stamps.dart';
import 'store.dart';
import 'ui.dart';
import 'world.dart';

/// The globe with the countries found, today's two games, then all the others.
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  static const _games = [
    Mode.flags,
    Mode.capitals,
    Mode.shapes,
    Mode.pin,
    Mode.route,
    Mode.neighbors,
    Mode.higher,
    Mode.closeup,
  ];
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _waitForMidnight();
  }

  /// Today's games change at midnight, even with the app left open.
  void _waitForMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1, 0, 0, 1).difference(now), () {
      if (!mounted) return;
      setState(() {});
      _waitForMidnight();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    setState(() {});
    _waitForMidnight();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    setState(() {}); // the countdowns
    final stamps = takeNewStamps();
    if (stamps.isNotEmpty) showNewStamps(context, stamps);
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Scaffold(
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final region = store.region, day = Store.today();
          return SafeArea(
            bottom: false,
            child: ListView(
              padding: EdgeInsets.only(top: 8, bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 20, right: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text('Pangea', style: display(32))),
                      Tooltip(
                        message: tr('Mystery country streak', 'Série du pays mystère'),
                        child: Pill('${store.streak}', icon: Icons.local_fire_department_rounded),
                      ),
                      IconButton(
                        onPressed: () => _go(const SettingsPage()),
                        icon: const Icon(Icons.tune_rounded),
                        tooltip: tr('Settings', 'Réglages'),
                      ),
                    ],
                  ),
                ),
                _HomeGlobe(region: region, known: store.known, onTap: () => _go(const AtlasPage())),
                _Found(onAtlas: () => _go(const AtlasPage()), onStamps: () => _go(const StampsPage())),
                const SizedBox(height: 16),
                RegionPicker(value: region, onChanged: (r) => store.region = r),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _mystery(day)),
                        const SizedBox(width: 12),
                        Expanded(child: _run(day)),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(tr('Games', 'Jeux'), style: display(22)),
                      Segmented(
                        values: Difficulty.values,
                        label: (d) => d.label,
                        selected: store.difficulty,
                        onChanged: (d) => store.difficulty = d,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: RowsPanel([
                    for (final m in _games)
                      _GameRow(
                        m,
                        best: m == Mode.route ? store.tripsPerfect : store.best(m.name, region),
                        onTap: () => _go(switch (m) {
                          Mode.pin => PinPage(region: region),
                          Mode.route => RoutePage(region: region),
                          Mode.neighbors => NeighborsPage(region: region),
                          Mode.higher => HigherPage(region: region),
                          Mode.closeup => CloseupPage(region: region),
                          _ => RushPage(mode: m, region: region),
                        }),
                      ),
                  ]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _mystery(int day) {
    final target = Store.dailyCountry(day), guesses = Store.instance.dailyGuesses(day);
    final won = guesses.isNotEmpty && guesses.last == target.id;
    final done = won || guesses.length >= maxGuesses;
    return _Today(
      Mode.daily,
      status: done
          ? (won ? tr('Found in ${guesses.length}', 'Trouvé en ${guesses.length}') : tr('Missed', 'Raté'))
          : guesses.isEmpty
          ? tr('Play', 'Jouer')
          : tr('Guess ${guesses.length + 1} of $maxGuesses', 'Essai ${guesses.length + 1} sur $maxGuesses'),
      done: done,
      onTap: () => _go(GuessPage(day: day)),
      child: done
          ? Text(target.flag, style: const TextStyle(fontSize: 56))
          : ShapeView(target, color: Colors.white, alignment: Alignment.centerLeft),
    );
  }

  Widget _run(int day) {
    final marks = runMarks(day), total = Ask.values.length, done = marks.length == total;
    final right = marks.where((m) => m).length;
    return _Today(
      Mode.run,
      status: done
          ? tr('$right of $total', '$right sur $total')
          : marks.isEmpty
          ? tr('Play', 'Jouer')
          : tr('Question ${marks.length + 1} of $total', 'Question ${marks.length + 1} sur $total'),
      done: done,
      onTap: () => _go(RunPage(day: day)),
      child: FittedBox(fit: BoxFit.scaleDown, child: RunDots(marks, onColor: true, size: 15)),
    );
  }
}

/// The globe, facing the continent being played, or turning when it's the whole world. Tapped, it opens the Atlas.
class _HomeGlobe extends StatefulWidget {
  const _HomeGlobe({required this.region, required this.known, required this.onTap});
  final Region? region;
  final Set<String> known;
  final VoidCallback onTap;

  @override
  State<_HomeGlobe> createState() => _HomeGlobeState();
}

class _HomeGlobeState extends State<_HomeGlobe> {
  final _globe = GlobalKey<GlobeState>();

  @override
  void initState() {
    super.initState();
    if (widget.region != null) _face(animate: false);
  }

  @override
  void didUpdateWidget(_HomeGlobe old) {
    super.didUpdateWidget(old);
    if (old.region != widget.region) _face(animate: !MediaQuery.disableAnimationsOf(context));
  }

  void _face({required bool animate}) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final r = widget.region, globe = _globe.currentState;
    // Turned toward the continent without zooming in: it stays a whole globe.
    r == null
        ? globe?.lookAt(globe.facing.$1, 18, animate: animate)
        : globe?.lookAt(r.view.center.dx, r.view.center.dy, zoom: 1, animate: animate);
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: Mode.atlas.title,
    child: GestureDetector(
      onTap: widget.onTap,
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 1.06,
          child: Globe(
            key: _globe,
            spin: widget.region == null && !MediaQuery.disableAnimationsOf(context) ? 5 : 0,
            interactive: false,
            look: const (15, 18),
            fill: (c) => atlasFill(context, c, widget.known),
          ),
        ),
      ),
    ),
  );
}

/// How much of the world has been found: one bar per continent, as long as its number of countries.
class _Found extends StatelessWidget {
  const _Found({required this.onAtlas, required this.onStamps});
  final VoidCallback onAtlas, onStamps;

  @override
  Widget build(BuildContext context) {
    final world = World.instance, known = Store.instance.known;
    final stamps = allStamps(Store.instance);
    Widget link(IconData icon, String text, VoidCallback onTap) => Bouncy(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text(text, style: display(15, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            children: [
              link(
                Mode.atlas.icon,
                tr(
                  '${known.length} of ${world.countries.length} found',
                  '${known.length} trouvés sur ${world.countries.length}',
                ),
                onAtlas,
              ),
              link(
                Icons.collections_bookmark_rounded,
                tr(
                  '${stamps.where((s) => s.earned).length} of ${stamps.length} stamps',
                  '${stamps.where((s) => s.earned).length} timbres sur ${stamps.length}',
                ),
                onStamps,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              for (final (i, r) in Region.values.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  flex: world.inRegion(r).length,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      semanticsLabel: r.label,
                      minHeight: 8,
                      value: world.inRegion(r).where((c) => known.contains(c.id)).length / world.inRegion(r).length,
                      color: regionColor(r),
                      backgroundColor: tint(context, regionColor(r), 0.24),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// One of today's games: a block of its color.
class _Today extends StatelessWidget {
  const _Today(this.mode, {required this.status, required this.done, required this.onTap, required this.child});
  final Mode mode;
  final String status;
  final bool done;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // A shade deeper than the accent, so white text reads on it.
    final color = Color.lerp(mode.color, Colors.black, 0.2)!;
    return Bouncy(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(22)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 84,
              child: Align(alignment: Alignment.centerLeft, child: child),
            ),
            const SizedBox(height: 12),
            Text(mode.title, style: display(19, color: Colors.white)),
            const SizedBox(height: 3),
            Text(
              done ? tr('Next in ${untilTomorrow()}', 'Prochain dans ${untilTomorrow()}') : mode.hint,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, height: 1.3),
            ),
            const Spacer(),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: done ? Colors.white.withValues(alpha: 0.18) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                status,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: done ? Colors.white : color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow(this.mode, {required this.best, required this.onTap});
  final Mode mode;
  final int best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            ModeBadge(mode, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mode.title, style: display(16.5, weight: FontWeight.w700)),
                  const SizedBox(height: 1),
                  Text(
                    mode.hint,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (best == 0)
              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(fmtInt(best), style: display(17)),
                  Text(
                    mode == Mode.route ? tr('perfect', best > 1 ? 'parfaits' : 'parfait') : tr('best', 'record'),
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
