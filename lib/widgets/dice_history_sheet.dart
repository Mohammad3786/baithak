import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/strings.dart';
import '../theme/baithak_theme.dart';
import 'editorial_widgets.dart';

/// Displays the full transparent dice roll history + uniformity bar chart.
void showDiceHistorySheet({
  required BuildContext context,
  required S strings,
  required List<DiceRollRecord> history,
  required List<int> seatColors,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final c = ctx.bc;
      final counts = List<int>.filled(6, 0);
      for (final r in history) {
        if (r.value >= 1 && r.value <= 6) counts[r.value - 1]++;
      }
      final maxCount = counts.fold<int>(1, (a, b) => a > b ? a : b);

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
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
                Row(
                  children: [
                    Expanded(
                      child: Text(strings.diceHistory, style: ctx.bt.headlineMedium),
                    ),
                    QuietChip(
                      icon: Icons.verified_user_outlined,
                      label: '${history.length} ${strings.totalRolls}',
                      color: c.sage,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(strings.fairDiceNote, style: ctx.bt.bodyMedium),
                const SizedBox(height: 18),
                Text(strings.distribution, style: ctx.bt.titleSmall),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var face = 1; face <= 6; face++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              children: [
                                Text(
                                  '${counts[face - 1]}',
                                  style: ctx.bt.labelSmall?.copyWith(color: c.ink),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  height: 58 * (counts[face - 1] / maxCount) + 6,
                                  decoration: BoxDecoration(
                                    color: history.isEmpty
                                        ? c.border
                                        : c.accent.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text('$face', style: ctx.bt.titleSmall),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: history.isEmpty
                      ? Center(
                          child: Text(strings.noRollsYet, style: ctx.bt.bodyMedium),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: history.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: c.border),
                          itemBuilder: (_, idx) {
                            final r = history[history.length - 1 - idx];
                            final colorIdx = r.seatIndex < seatColors.length
                                ? seatColors[r.seatIndex]
                                : r.seatIndex;
                            final note = strings.diceNoteLabel(r.note);
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              leading: TokenGlyph(
                                color: c.seatColor(colorIdx),
                                shape: BaithakColors.seatShape(colorIdx),
                                size: 22,
                              ),
                              title: Row(
                                children: [
                                  Text(r.playerName, style: ctx.bt.titleSmall),
                                  if (r.isComputer) ...[
                                    const SizedBox(width: 6),
                                    QuietChip(label: strings.computer),
                                  ],
                                ],
                              ),
                              subtitle: Text(
                                '${strings.turnShort} ${r.turnNumber}${note.isNotEmpty ? ' · $note' : ''}',
                                style: ctx.bt.bodySmall,
                              ),
                              trailing: TactileDie(
                                value: r.value,
                                size: 36,
                                enabled: true,
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
