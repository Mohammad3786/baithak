import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../storage/baithak_store.dart';
import '../theme/baithak_theme.dart';
import '../widgets/editorial_widgets.dart';

/// Local-only personal stats and recent match history screen.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.store});

  final BaithakStore store;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final c = context.bc;
        final s = store.strings;
        final games = GameId.values;

        return Scaffold(
          appBar: AppBar(title: Text(s.statsAndHistory)),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                  children: [
                    Text(s.personalStats, style: context.bt.headlineMedium),
                    const SizedBox(height: 4),
                    Text(s.storedLocally, style: context.bt.bodyMedium),
                    const SizedBox(height: 16),

                    for (final g in games) ...[
                      _GameStatCard(game: g, store: store),
                      const SizedBox(height: 12),
                    ],

                    const SizedBox(height: 18),
                    Text(s.recentMatches, style: context.bt.headlineMedium),
                    const SizedBox(height: 12),

                    if (store.history.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.border),
                        ),
                        child: Center(
                          child: Text(
                            s.noMatchesYet,
                            style: context.bt.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.border),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: store.history.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: c.border),
                          itemBuilder: (_, idx) {
                            final h = store.history[idx];
                            final date = DateTime.fromMillisecondsSinceEpoch(
                                h.finishedAtMs);
                            final dateStr =
                                '${date.day}/${date.month}/${date.year}';
                            return ListTile(
                              title: Row(
                                children: [
                                  Text(s.gameName(h.game),
                                      style: context.bt.titleSmall),
                                  if (h.botLevel != null) ...[
                                    const SizedBox(width: 8),
                                    QuietChip(
                                      label: s.levelLabel(
                                          BotLevel.fromTier(h.botLevel!)),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Text(
                                '${h.seats.join(' · ')}  ·  $dateStr',
                                style: context.bt.bodySmall,
                              ),
                              trailing: Text(
                                h.isDraw ? s.draw : h.winnerLabel,
                                style: context.bt.labelMedium?.copyWith(
                                  color: h.isDraw ? c.inkMuted : c.accent,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GameStatCard extends StatelessWidget {
  const _GameStatCard({required this.game, required this.store});

  final GameId game;
  final BaithakStore store;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = store.strings;
    final buckets = store.stats.values.where((b) => b.game == game).toList()
      ..sort((a, b) => a.level.compareTo(b.level));
    final totalPlayed = buckets.fold<int>(0, (sum, b) => sum + b.played);
    final totalWon = buckets.fold<int>(0, (sum, b) => sum + b.won);
    final rate = totalPlayed == 0 ? 0 : ((totalWon * 100) / totalPlayed).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(s.gameName(game), style: context.bt.titleMedium),
                    if (game == GameId.chess) ...[
                      const SizedBox(width: 8),
                      QuietChip(
                        icon: Icons.emoji_events_outlined,
                        label: '${s.rating} ${store.chessRating}',
                        color: c.accent,
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${s.played}: $totalPlayed  ·  ${s.won}: $totalWon  ·  $rate%',
                style: context.bt.bodySmall,
              ),
            ],
          ),
          if (buckets.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final b in buckets)
                  QuietChip(
                    label:
                        '${b.level == 0 ? s.person : s.levelLabel(BotLevel.fromTier(b.level))}: ${b.won}/${b.played}',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
