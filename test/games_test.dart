import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pangea/globe.dart';
import 'package:pangea/guess.dart';
import 'package:pangea/higher.dart';
import 'package:pangea/pin.dart';
import 'package:pangea/rush.dart';
import 'package:pangea/store.dart';
import 'package:pangea/ui.dart';
import 'package:pangea/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> fresh([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues({'language': 'en', ...values});
  await Store.load();
}

void phone(WidgetTester tester, [Size size = const Size(400, 850)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(World.load);
  setUp(fresh);
  Country c(String id) => World.instance.byId[id]!;

  testWidgets('the globe keeps its size when the keyboard squeezes it', (tester) async {
    phone(tester);
    Widget at(double h) => MaterialApp(
      home: Align(
        child: SizedBox(width: 400, height: h, child: const Globe()),
      ),
    );
    final canvas = find.descendant(of: find.byType(Globe), matching: find.byType(CustomPaint));
    await tester.pumpWidget(at(600));
    expect(canvas, paints..circle(radius: 184));
    await tester.pumpWidget(at(200));
    expect(canvas, paints..circle(radius: 184));
  });

  testWidgets('tapping a territory on the globe finds it', (tester) async {
    phone(tester);
    Country? hit;
    await tester.pumpWidget(
      MaterialApp(
        home: Globe(look: (c('GRL').lon, c('GRL').lat), onTap: (c) => hit = c),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(Globe)));
    expect(hit?.id, 'GRL');
  });

  test('French names sort without minding accents', () async {
    await fresh({'language': 'fr'});
    final names = [for (final c in byName(World.instance.countries)) c.name];
    expect(names.indexOf('Égypte'), lessThan(names.indexOf('Finlande')));
    expect(names.last, 'Zimbabwe');
  });

  test('Higher or lower never gets stuck on two countries', () {
    final pool = World.instance.pool(Region.oceania, Difficulty.hard), rnd = math.Random(1);
    final seen = <Country>[pool.first];
    var a = pool.first;
    final late = <Country>{};
    for (var i = 0; i < 200; i++) {
      final stat = Stat.values[i % 2];
      final b = challenger(pool, seen, a, stat, rnd);
      expect(b, isNot(a));
      expect((math.log(stat.of(b) / stat.of(a))).abs(), greaterThan(math.log(1.15)));
      if (i > 100) late.add(b);
      a = b;
    }
    expect(late.length, greaterThan(8));
  });

  test("Vatican's area reads as under 1 km²", () => expect(Stat.area.format(c('VAT')), '< 1 km²'));

  test('mystery free play follows the difficulty and skips the last one', () {
    final rnd = math.Random(3);
    var last = '';
    for (var i = 0; i < 100; i++) {
      final t = freePlay(Difficulty.easy, rnd, last: last);
      expect(t.level, 1);
      expect(t.hasShape, isTrue);
      expect(t.id, isNot(last));
      last = t.id;
    }
  });

  testWidgets('Pin it faces the continent again after Play again', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MaterialApp(home: PinPage(region: Region.oceania)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      await tester.tapAt(tester.getCenter(find.byType(Globe)));
      await tester.pump();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();
    final (lon, _) = tester.state<GlobeState>(find.byType(Globe)).facing;
    expect(lon.abs(), greaterThan(120));
  });

  testWidgets('a new Rush game keeps its first question after a last-second miss', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MaterialApp(home: RushPage(mode: Mode.capitals, region: null)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 58));
    final state = tester.state<RushPageState>(find.byType(RushPage));
    state.answer(state.options.firstWhere((o) => o != state.target)); // the 3 s penalty ends the game
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Play again'));
    await tester.pump();
    final first = state.target;
    await tester.pump(const Duration(milliseconds: 1500));
    expect(state.target, first);
    await tester.pumpWidget(const SizedBox());
  });
}
