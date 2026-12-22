import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pangea/run.dart';
import 'package:pangea/stamps.dart';
import 'package:pangea/store.dart';
import 'package:pangea/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> fresh([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues({'language': 'en', ...values});
  await Store.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(World.load);
  setUp(fresh);

  test('two years of daily runs: four fair options, one right answer', () {
    for (var day = 1; day <= 730; day++) {
      final questions = dailyRun(day), mystery = Store.dailyCountry(day);
      expect(questions.map((q) => q.ask), Ask.values);
      for (final q in questions) {
        expect(q.options.toSet(), hasLength(4), reason: 'day $day ${q.ask}');
        expect(q.options, contains(q.answer));
        expect({q.subject, ...q.options}, isNot(contains(mystery)));
        final others = q.options.where((c) => c != q.answer);
        if (q.ask == Ask.border) {
          expect(q.subject.neighborIds, contains(q.answer.id));
          expect(others.any((c) => q.subject.neighborIds.contains(c.id) || c == q.subject), isFalse);
        }
        if (q.ask == Ask.people) {
          expect(others.every((c) => c.population * 1.3 < q.answer.population), isTrue);
        }
        if (q.ask == Ask.shape) expect(q.options.every((c) => c.hasShape), isTrue);
      }
      expect(questions.map((q) => q.answer).toSet(), hasLength(5));
    }
  });

  test('the run ignores language and difficulty', () async {
    List<String> ids() => [for (final q in dailyRun(400)) ...q.options.map((c) => c.id)];
    final before = ids();
    await fresh({'language': 'fr', 'difficulty': 'easy'});
    expect(ids(), before);
  });

  test('the shared run has no names', () {
    expect(runShareText(12, [true, true, false, true, true]), 'Pangea run #12 4/5\n🟩🟩🟥🟩🟩');
  });

  testWidgets('a run left half way resumes at the next question', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final q = dailyRun(356);
    Store.instance.saveRun(356, [q[0].answer.id, q[1].answer.id]);
    await tester.pumpWidget(const MaterialApp(home: RunPage(day: 356)));
    expect(find.text(q[2].title), findsOneWidget);
    for (var i = 2; i < 5; i++) {
      final label = find.textContaining(q[i].answer.name).last;
      await tester.tap(label);
      await tester.pumpAndSettle();
      await tester.tap(find.text(i < 4 ? 'Next' : 'See my score'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
    expect(find.text('5 of 5'), findsOneWidget);
    expect(Store.instance.runsPerfect, 1);
    expect(Store.instance.runPicks(356), hasLength(5));
    expect(Store.instance.runPicks(357), isEmpty);
  });

  test('stamps: past progress is kept quiet, new ones are announced once', () async {
    await fresh({'trips.perfect': 2, 'best.higher.World.easy': 12});
    expect(allStamps(Store.instance).where((s) => s.earned).map((s) => s.id), ['trip', 'higher']);
    expect(takeNewStamps(), isEmpty);
    Store.instance.saveRun(1, ['a', 'b', 'c', 'd', 'e'], right: 5);
    expect(takeNewStamps().map((s) => s.id), ['run']);
    expect(takeNewStamps(), isEmpty);
  });

  test('stamps earned after a reset are announced', () async {
    await fresh({'trips.perfect': 2});
    takeNewStamps();
    await Store.instance.resetProgress();
    Store.instance.tripDone(perfect: true);
    expect(takeNewStamps().map((s) => s.id), ['trip']);
  });

  test('a continent stamp needs every one of its countries', () async {
    final oceania = World.instance.inRegion(Region.oceania).map((c) => c.id).toList();
    Stamp stamp() => allStamps(Store.instance).firstWhere((s) => s.region == Region.oceania);
    await fresh({'known': oceania.skip(1).toList()});
    expect(stamp().earned, isFalse);
    await fresh({'known': oceania});
    expect(stamp().earned, isTrue);
  });

  test('racing a record: its trace, or a steady pace for older records', () async {
    await fresh({'best.flags.World': 6000});
    final s = Store.instance;
    expect(s.pace('capitals', null, Difficulty.hard), isNull);
    expect(s.pace('flags', null, Difficulty.hard)!.at(30), 3000);
    final trace = [for (var i = 0; i <= 60; i++) i < 40 ? 0 : 7000];
    expect(s.submit('flags', null, Difficulty.hard, 7000, trace: trace), isTrue);
    expect(s.pace('flags', null, Difficulty.hard)!.at(39), 0);
    expect(s.pace('flags', null, Difficulty.hard)!.at(60), 7000);
    expect(s.bestEver('flags'), 7000);
  });
}
