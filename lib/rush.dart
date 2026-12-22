import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'question.dart';
import 'store.dart';
import 'ui.dart';
import 'world.dart';

/// 60 seconds of four-choice questions: a flag, a country's capital, or an outline.
/// Every third right answer in a row raises the multiplier (up to x5); a miss costs 3 seconds and the combo.
class RushPage extends StatefulWidget {
  const RushPage({super.key, required this.mode, required this.region});
  final Mode mode;
  final Region? region;

  @override
  State<RushPage> createState() => RushPageState();
}

class RushPageState extends State<RushPage> with SingleTickerProviderStateMixin {
  static const seconds = 60, penalty = 3;
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: seconds),
  );
  final _rnd = math.Random();
  late final List<Country> _pool;
  final _difficulty = Store.instance.difficulty;
  final _recent = <String>[];
  final _mistakes = <Country>[];

  late Country target;
  late List<Country> options;
  Country? _picked;
  var _score = 0, _right = 0, _combo = 0, _shake = 0;
  var _over = false, _record = false;
  Timer? _next;

  /// The score at each second of this game, kept if it's a record, and of the best game so far.
  final _trace = List.filled(seconds + 1, 0);
  late Pace? _best;

  Mode get mode => widget.mode;
  int get _multiplier => math.min(5, 1 + _combo ~/ 3);

  @override
  void initState() {
    super.initState();
    _pool = World.instance.pool(widget.region, _difficulty).where((c) => mode != Mode.shapes || c.hasShape).toList();
    _clock.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    _start();
  }

  void _start() {
    _next?.cancel(); // a miss that ended the last game was about to ask another question
    _score = _right = _combo = 0;
    _over = _record = false;
    _mistakes.clear();
    _trace.fillRange(0, _trace.length, 0);
    _best = Store.instance.pace(mode.name, widget.region, _difficulty);
    _ask();
    _clock.forward(from: 0);
  }

  void _ask() {
    _picked = null;
    target = Store.instance.pick(mode.name, _pool, _rnd, recent: _recent);
    _recent.add(target.id);
    if (_recent.length > math.min(15, _pool.length ~/ 2)) _recent.removeAt(0);
    // Wrong options from the same region when possible: Niger vs Nigeria teaches more than Niger vs Japan.
    final near = World.instance.pool(target.region, _difficulty).where((c) => c != target).toList()..shuffle(_rnd);
    final far = World.instance.countries.where((c) => c != target).toList()..shuffle(_rnd);
    final options = <Country>[target];
    for (final c in [...near, ...far]) {
      if (options.length == 4) break;
      if (mode == Mode.shapes && !c.hasShape) continue;
      if (options.any((o) => o == c || (mode == Mode.capitals && o.capital == c.capital))) continue;
      options.add(c);
    }
    this.options = options..shuffle(_rnd);
  }

  void answer(Country c) {
    if (_picked != null || _over) return;
    final right = c == target;
    Store.instance.record(mode.name, target, right);
    setState(() {
      _picked = c;
      if (right) {
        _right++;
        _score += 100 * _multiplier;
        _trace.fillRange((_clock.value * seconds).ceil(), _trace.length, _score);
        _combo++;
        HapticFeedback.lightImpact();
      } else {
        _combo = 0;
        _shake++;
        if (!_mistakes.contains(target)) _mistakes.add(target);
        // Setting the value stops the clock; forward() resumes it for the time left.
        _clock.value = math.min(1, _clock.value + penalty / seconds);
        if (_clock.value < 1) _clock.forward();
        HapticFeedback.heavyImpact();
      }
    });
    _next = Timer(Duration(milliseconds: right ? 450 : 1300), () {
      if (mounted && !_over) setState(_ask);
    });
  }

  void _finish() {
    if (_over) return;
    _next?.cancel();
    setState(() {
      _over = true;
      _record = Store.instance.submit(mode.name, widget.region, _difficulty, _score, trace: _trace);
    });
    HapticFeedback.mediumImpact();
  }

  @override
  void dispose() {
    _next?.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final where = widget.region?.label ?? tr('World', 'Monde');
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            GameBar(
              title: mode.title,
              subtitle: '$where · ${_difficulty.label}',
              trailing: _over ? null : _ScoreBadge(score: _score, multiplier: _multiplier, color: mode.color),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _over
                    ? Results(
                        key: const ValueKey('results'),
                        mode: mode,
                        title: tr("Time's up", 'Temps écoulé'),
                        score: _score,
                        record: _record,
                        best: Store.instance.best(mode.name, widget.region, _difficulty),
                        summary: tr(
                          '$_right right answers · ${_mistakes.length} to review',
                          '$_right bonnes réponses · ${_mistakes.length} à revoir',
                        ),
                        mistakes: _mistakes,
                        onAgain: () => setState(_start),
                      )
                    : _question(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _question(BuildContext context) {
    return Padding(
      key: const ValueKey('play'),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _clock,
            builder: (context, _) => Column(
              children: [
                _TimeBar(1 - _clock.value, color: mode.color),
                if (_best case final best?) ...[
                  const SizedBox(height: 6),
                  _Race(_score - best.at((_clock.value * seconds).floor())),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Shake(
              trigger: _shake,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(
                    scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
                    child: child,
                  ),
                ),
                child: Container(
                  key: ValueKey(target.id + _recent.length.toString()),
                  width: double.infinity,
                  decoration: panel(context, radius: 28),
                  padding: const EdgeInsets.all(24),
                  child: QuestionPrompt(mode, target),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OptionCard(
                label: mode == Mode.capitals ? o.capital : o.name,
                state: OptionState.of(o, picked: _picked, answer: target),
                onTap: () => answer(o),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score, required this.multiplier, required this.color});
  final int score, multiplier;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: multiplier > 1
            ? Container(
                key: ValueKey(multiplier),
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
                decoration: BoxDecoration(color: tint(context, color, 0.16), borderRadius: BorderRadius.circular(99)),
                child: Row(
                  children: [
                    Icon(Icons.bolt_rounded, size: 16, color: color),
                    Text('x$multiplier', style: display(14, color: color)),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      ),
      TweenAnimationBuilder(
        tween: IntTween(end: score),
        duration: const Duration(milliseconds: 300),
        builder: (context, v, _) => Text(fmtInt(v), style: display(22)),
      ),
    ],
  );
}

/// How far ahead of the record game this one is, at the same second.
class _Race extends StatelessWidget {
  const _Race(this.lead);
  final int lead;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = fmtInt(lead.abs());
    final (icon, color, text) = lead > 0
        ? (Icons.arrow_drop_up_rounded, good, tr('$n ahead of your best', '$n d\'avance sur ton record'))
        : lead < 0
        ? (Icons.arrow_drop_down_rounded, cs.onSurfaceVariant, tr('$n behind your best', '$n de retard sur ton record'))
        : (Icons.drag_handle_rounded, cs.onSurfaceVariant, tr('Level with your best', 'À égalité avec ton record'));
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 2),
        Expanded(
          child: Text(
            text,
            style: display(13, color: color, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Time left: a thin bar in the game's color, red for the last quarter, and the seconds.
class _TimeBar extends StatelessWidget {
  const _TimeBar(this.left, {required this.color});
  final double left;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = left < 0.25 ? bad : color;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: left.clamp(0.0, 1.0),
              minHeight: 6,
              color: c,
              backgroundColor: cs.surfaceContainerHighest,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 34,
          child: Text(
            '${(left * RushPageState.seconds).ceil()}s',
            textAlign: TextAlign.end,
            style: display(14, color: left < 0.25 ? bad : cs.onSurfaceVariant, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
