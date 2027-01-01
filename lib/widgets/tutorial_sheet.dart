import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/strings.dart';
import '../theme/baithak_theme.dart';
import 'editorial_widgets.dart';

/// Short 3-step interactive tutorial sheet per game.
void showTutorialSheet({
  required BuildContext context,
  required S strings,
  required GameId game,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _TutorialSheetBody(strings: strings, game: game),
  );
}

class _TutorialSheetBody extends StatefulWidget {
  const _TutorialSheetBody({required this.strings, required this.game});

  final S strings;
  final GameId game;

  @override
  State<_TutorialSheetBody> createState() => _TutorialSheetBodyState();
}

class _TutorialSheetBodyState extends State<_TutorialSheetBody> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final steps = widget.strings.tutorialSteps(widget.game);
    final current = steps[_step];
    final isLast = _step == steps.length - 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: c.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.strings.gameName(widget.game), style: context.bt.labelMedium),
          const SizedBox(height: 4),
          Text(current.title, style: context.bt.headlineMedium),
          const SizedBox(height: 14),
          GameBoardPreview(game: widget.game, height: 112),
          const SizedBox(height: 16),
          Text(current.body, style: context.bt.bodyLarge),
          const SizedBox(height: 22),
          Row(
            children: [
              Row(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(right: 6),
                      width: i == _step ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _step ? c.accent : c.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              if (_step > 0)
                TextButton(
                  onPressed: () => setState(() => _step--),
                  child: Text(widget.strings.undo),
                ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: () {
                  if (isLast) {
                    Navigator.of(context).pop();
                  } else {
                    setState(() => _step++);
                  }
                },
                child: Text(
                  isLast
                      ? widget.strings.close
                      : widget.strings.t('Next', 'अगला'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
