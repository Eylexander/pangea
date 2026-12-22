import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pangea/home.dart';
import 'package:pangea/main.dart';
import 'package:pangea/stamps.dart';
import 'package:pangea/store.dart';
import 'package:pangea/ui.dart';
import 'package:pangea/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(World.load);

  // Any overflow fails the test.
  for (final (size, scale, lang) in [
    (const Size(412, 892), 1.0, 'en'),
    (const Size(320, 568), 1.0, 'fr'),
    (const Size(360, 740), 1.6, 'fr'),
  ]) {
    testWidgets('Home and stamps fit $size, text x$scale, $lang', (tester) async {
      SharedPreferences.setMockInitialValues({
        'language': lang,
        'region': 'Europe',
        'best.flags.Europe.normal': 12400,
        'trips.perfect': 3,
        'known': ['FRA', 'DEU', 'BRA'],
      });
      await Store.load();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(const PangeaApp());
      await tester.pumpAndSettle();
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pump();
      }
      expect(find.text(Mode.closeup.title), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: StampsPage()));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a stamp earned in a game is shown back on Home', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en', 'region': 'Europe', 'stamps.seen': <String>[]});
    await Store.load();
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Home()));
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    Store.instance.tripDone(perfect: true);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('New stamp'), findsOneWidget);
    expect(find.text('Shortest way'), findsOneWidget);
  });
}
