import 'package:flutter/material.dart';

import 'map.dart';
import 'ui.dart';
import 'world.dart';

/// What a four-choice question shows about [target]: its flag, its outline, or its name.
class QuestionPrompt extends StatelessWidget {
  const QuestionPrompt(this.mode, this.target, {super.key, this.ask});
  final Mode mode;
  final Country target;

  /// The line above the name; "Capital of" when left out.
  final String? ask;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return switch (mode) {
      // Emoji flags are bitmaps: past ~120 they only get blurrier.
      Mode.flags => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(target.flag, style: const TextStyle(fontSize: 116)),
        ),
      ),
      Mode.shapes => Padding(
        padding: const EdgeInsets.all(8),
        child: ShapeView(target, color: mode.color),
      ),
      _ => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ask ?? tr('Capital of', 'Capitale de'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Text(target.flag, style: const TextStyle(fontSize: 64)),
                const SizedBox(height: 8),
                Text(target.name, textAlign: TextAlign.center, style: display(30)),
              ],
            ),
          ),
        ),
      ),
    };
  }
}

enum OptionState {
  idle,
  right,
  wrong,
  dim;

  /// How [option] looks once [picked] was chosen (null: not answered yet).
  static OptionState of(Country option, {required Country? picked, required Country answer}) => picked == null
      ? idle
      : option == answer
      ? right
      : option == picked
      ? wrong
      : dim;
}

/// One of the four answers; green or red once answered.
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.label, required this.state, required this.onTap});
  final String label;
  final OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, border, fg, icon) = switch (state) {
      OptionState.right => (tint(context, good, 0.14), good, good, Icons.check_circle_rounded),
      OptionState.wrong => (tint(context, bad, 0.14), bad, bad, Icons.cancel_rounded),
      _ => (cs.surfaceContainerLowest, cs.outlineVariant, cs.onSurface, null),
    };
    return Bouncy(
      onTap: state == OptionState.idle ? onTap : null,
      child: AnimatedOpacity(
        opacity: state == OptionState.dim ? 0.45 : 1,
        duration: const Duration(milliseconds: 180),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 56),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: icon == null ? 1 : 1.5),
          ),
          alignment: Alignment.center,
          child: Row(
            children: [
              const SizedBox(width: 24),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: fg),
                ),
              ),
              SizedBox(width: 24, child: icon == null ? null : Icon(icon, color: fg, size: 22)),
            ],
          ),
        ),
      ),
    );
  }
}
