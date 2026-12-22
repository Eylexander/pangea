import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'question.dart';
import 'store.dart';
import 'ui.dart';
import 'world.dart';

/// What a question of the daily run is about, and the game it's borrowed from.
enum Ask {
  flag(Mode.flags),
  capital(Mode.capitals),
  shape(Mode.shapes),
  border(Mode.neighbors),
  people(Mode.higher);

  const Ask(this.mode);
  final Mode mode;
}

/// One question: what's shown ([subject]), four [options], and the right one.
class RunQuestion {
  const RunQuestion(this.ask, this.subject, this.options, this.answer);
  final Ask ask;
  final Country subject, answer;
  final List<Country> options;

  String get title => switch (ask) {
    Ask.flag => tr('Whose flag is this?', 'À quel pays est ce drapeau ?'),
    Ask.capital => tr('What is the capital?', 'Quelle est la capitale ?'),
    Ask.shape => tr('Which country is this?', 'Quel est ce pays ?'),
    Ask.border => tr('Which one is a neighbor?', 'Lequel est un voisin ?'),
    Ask.people => tr('Which has the most people?', 'Lequel est le plus peuplé ?'),
  };
}

/// The five questions of a [day], the same on every phone: they only depend on the day. Difficulty and language
/// play no part, and the day's mystery country never shows up.
List<RunQuestion> dailyRun(int day) {
  final world = World.instance, rnd = math.Random(day * 7919 + 2027);
  final mystery = Store.dailyCountry(day);
  final pool = world.pool(null, Difficulty.normal).where((c) => c != mystery).toList();
  final used = <Country>{};
  Country draw(bool Function(Country) ok) {
    final from = pool.where((c) => !used.contains(c) && ok(c)).toList();
    final c = from[rnd.nextInt(from.length)];
    used.add(c);
    return c;
  }

  /// [answer] with three others, from its continent when it has enough.
  List<Country> among(Country answer, bool Function(Country) ok) {
    final others = pool.where((c) => c != answer && ok(c)).toList()..shuffle(rnd);
    final near = others.where((c) => c.region == answer.region), far = others.where((c) => c.region != answer.region);
    return [answer, ...near.followedBy(far).take(3)]..shuffle(rnd);
  }

  RunQuestion make(Ask ask) {
    switch (ask) {
      case Ask.border:
        // A neighbor next door: France also borders Brazil, through French Guiana, but that would be a trap.
        List<Country> near(Country c) => [
          for (final n in world.neighbors(c))
            if (pool.contains(n) && !used.contains(n) && haversineKm(c.lat, c.lon, n.lat, n.lon) < 3000) n,
        ];
        final subject = draw((c) => near(c).isNotEmpty);
        final neighbors = near(subject);
        final answer = neighbors[rnd.nextInt(neighbors.length)];
        used.add(answer);
        return RunQuestion(
          ask,
          subject,
          among(answer, (c) => c != subject && !world.neighbors(subject).contains(c)),
          answer,
        );
      case Ask.people:
        // Clear winners only: 30 % ahead of each of the others.
        final answer = draw((c) => pool.where((o) => o.population * 1.3 < c.population).length >= 12);
        return RunQuestion(ask, answer, among(answer, (c) => c.population * 1.3 < answer.population), answer);
      default:
        final c = draw((c) => ask != Ask.shape || c.hasShape);
        return RunQuestion(ask, c, among(c, (o) => (ask != Ask.shape || o.hasShape) && o.capitalEn != c.capitalEn), c);
    }
  }

  return [for (final ask in Ask.values) make(ask)];
}

/// The text copied by "Share": right and wrong, no names.
String runShareText(int day, List<bool> marks) =>
    'Pangea run #$day ${marks.where((m) => m).length}/${marks.length}\n${marks.map((m) => m ? '🟩' : '🟥').join()}';

/// Whether each of the answers given so far on [day] was right.
List<bool> runMarks(int day) {
  final questions = dailyRun(day);
  return [for (final (i, id) in Store.instance.runPicks(day).indexed) questions[i].answer.id == id];
}

/// The daily run: five questions, one try each. Left half way, it resumes where it was.
class RunPage extends StatefulWidget {
  const RunPage({super.key, required this.day});
  final int day;

  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> {
  late final _questions = dailyRun(widget.day);
  late final _picks = Store.instance.runPicks(widget.day);
  late var _index = _picks.length;
  Country? _picked;
  var _shake = 0, _celebrate = false;

  bool get _over => _index >= _questions.length;
  List<bool> get _marks => [for (final (i, id) in _picks.indexed) _questions[i].answer.id == id];

  void _answer(Country c) {
    if (_picked != null) return;
    final q = _questions[_index], right = c == q.answer;
    _picks.add(c.id);
    // Counts in the game it comes from: a flag missed here comes back in Flags.
    Store.instance
      ..record(q.ask.mode.name, q.answer, right)
      ..saveRun(widget.day, _picks, right: _picks.length == _questions.length ? _marks.where((m) => m).length : null);
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() {
      _picked = c;
      if (!right) _shake++;
    });
  }

  void _next() => setState(() {
    _index++;
    _picked = null;
    _celebrate = _over && _marks.every((m) => m);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Stack(
        children: [
          Column(
            children: [
              GameBar(title: Mode.run.title, subtitle: '#${widget.day}', trailing: RunDots(_marks)),
              Expanded(child: _over ? _ending(context) : _question(context, _questions[_index])),
            ],
          ),
          if (_celebrate) const Positioned.fill(child: Confetti()),
        ],
      ),
    ),
  );

  Widget _question(BuildContext context, RunQuestion q) {
    String label(Country c) => switch (q.ask) {
      Ask.capital => c.capital,
      Ask.people when _picked != null => '${c.name}, ${fmtPopulation(c.population)}',
      Ask.border || Ask.people => '${c.flag}  ${c.name}',
      _ => c.name,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
      child: Column(
        children: [
          Text(q.title, textAlign: TextAlign.center, style: display(22)),
          const SizedBox(height: 12),
          Expanded(
            child: Shake(
              trigger: _shake,
              child: Container(
                width: double.infinity,
                decoration: panel(context, radius: 28),
                padding: const EdgeInsets.all(20),
                child: q.ask == Ask.people
                    ? Icon(Icons.groups_rounded, size: 96, color: q.ask.mode.color)
                    : QuestionPrompt(
                        q.ask.mode,
                        q.subject,
                        ask: q.ask == Ask.border ? tr('Shares a border with', 'A une frontière avec') : null,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final o in q.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OptionCard(
                label: label(o),
                state: OptionState.of(o, picked: _picked, answer: q.answer),
                onTap: () => _answer(o),
              ),
            ),
          const SizedBox(height: 4),
          BigButton(
            _picked == null
                ? tr('Pick an answer', 'Choisis une réponse')
                : _index + 1 < _questions.length
                ? tr('Next', 'Suivant')
                : tr('See my score', 'Voir mon score'),
            color: Mode.run.color,
            onTap: _picked == null ? null : _next,
          ),
        ],
      ),
    );
  }

  Widget _ending(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final marks = _marks, right = marks.where((m) => m).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(
          tr('$right of ${marks.length}', '$right sur ${marks.length}'),
          textAlign: TextAlign.center,
          style: display(56, color: Mode.run.color),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Next run in ${untilTomorrow()}', 'Prochain dans ${untilTomorrow()}'),
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 20),
        RowsPanel([
          for (final (i, q) in _questions.indexed)
            ListTile(
              onTap: () => showCountry(context, q.answer),
              leading: Text(q.answer.flag, style: const TextStyle(fontSize: 28)),
              title: Text(q.answer.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(switch (q.ask) {
                Ask.capital => q.answer.capital,
                Ask.border => tr('Borders ${q.subject.name}', 'Voisin : ${q.subject.name}'),
                Ask.people => fmtPopulation(q.answer.population),
                _ => q.ask.mode.title,
              }),
              trailing: Icon(
                marks[i] ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: marks[i] ? good : bad,
              ),
            ),
        ]),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: BigButton(
                tr('Share', 'Partager'),
                icon: Icons.ios_share_rounded,
                color: Mode.run.color,
                onTap: () => copyResult(context, runShareText(widget.day, marks)),
              ),
            ),
            const SizedBox(width: 10),
            IconSquare(Icons.home_rounded, tooltip: tr('Home', 'Accueil'), onTap: () => Navigator.pop(context)),
          ],
        ),
      ],
    );
  }
}

/// The run at a glance: a green or red dot per answer, hollow for those to come.
class RunDots extends StatelessWidget {
  const RunDots(this.marks, {super.key, this.onColor = false, this.size = 12});
  final List<bool> marks;

  /// On a colored card: white dots, crossed out by transparency when wrong.
  final bool onColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final line = onColor ? Colors.white : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < Ask.values.length; i++)
          Container(
            width: size,
            height: size,
            margin: EdgeInsets.only(left: i == 0 ? 0 : size / 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i >= marks.length
                  ? null
                  : onColor
                  ? Colors.white.withValues(alpha: marks[i] ? 1 : 0.35)
                  : (marks[i] ? good : bad),
              border: i >= marks.length ? Border.all(color: line.withValues(alpha: 0.6), width: 1.5) : null,
            ),
          ),
      ],
    );
  }
}
