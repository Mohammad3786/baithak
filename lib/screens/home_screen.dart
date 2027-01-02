import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/strings.dart';
import '../services/audio_service.dart';
import '../storage/baithak_store.dart';
import '../theme/baithak_theme.dart';
import '../widgets/editorial_widgets.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'stats_screen.dart';

/// Editorial, calm Home screen: masthead, Resume row, four large game cards.
/// Zero pop-ups, zero clutter. A new player reaches any game in 2 taps.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.onResumeMatch,
    required this.onStartLudo,
    required this.onStartCarrom,
    required this.onStartChess,
    required this.onStartSnakes,
  });

  final BaithakStore store;
  final void Function(SavedMatch match) onResumeMatch;
  final void Function(List<SeatConfig> seats, LudoRules rules) onStartLudo;
  final void Function(List<SeatConfig> seats, CarromRules rules) onStartCarrom;
  final void Function(List<SeatConfig> seats, ChessRules rules) onStartChess;
  final void Function(List<SeatConfig> seats, SnakesLaddersRules rules)
      onStartSnakes;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = store.strings;
    final saved = store.savedMatches;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1020),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Calm editorial masthead
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(13),
                                child: Image.asset(
                                  'assets/images/baithak_logo.png',
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.appName,
                                        style: context.bt.displayLarge),
                                    const SizedBox(height: 2),
                                    Text(s.tagline,
                                        style: context.bt.bodyMedium,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Quick EN / हिं toggle right in reach
                            InkWell(
                              onTap: () {
                                AudioService.instance.hapticSelection();
                                final nextLang = s.hi
                                    ? AppLanguage.en
                                    : AppLanguage.hi;
                                store.updateSettings(
                                  store.settings.copyWith(language: nextLang),
                                );
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                height: 44,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.border),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  s.hi ? 'EN' : 'हिं',
                                  style: context.bt.labelMedium
                                      ?.copyWith(color: c.ink),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: s.statsAndHistory,
                              onPressed: () {
                                AudioService.instance.hapticSelection();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => StatsScreen(store: store),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.bar_chart_rounded),
                              style: IconButton.styleFrom(
                                backgroundColor: c.surface,
                                minimumSize: const Size(44, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: c.border),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: s.settings,
                              onPressed: () {
                                AudioService.instance.hapticSelection();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => SettingsScreen(store: store),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.tune_rounded),
                              style: IconButton.styleFrom(
                                backgroundColor: c.surface,
                                minimumSize: const Size(44, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: c.border),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Resume row (only shown when autosaved matches exist)
                if (saved.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 10, 22, 8),
                      child: Row(
                        children: [
                          Text(s.resume, style: context.bt.titleMedium),
                          const SizedBox(width: 8),
                          Text(
                            '· ${s.savedQuietly}',
                            style: context.bt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 90,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        scrollDirection: Axis.horizontal,
                        itemCount: saved.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (ctx, idx) {
                          final m = saved[idx];
                          return _ResumeCard(
                            match: m,
                            store: store,
                            onTap: () {
                              AudioService.instance.hapticLight();
                              onResumeMatch(m);
                            },
                            onDiscard: () {
                              AudioService.instance.hapticSelection();
                              store.removeSavedMatch(m.id);
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ],

                // Section label
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 10),
                    child: Text(s.chooseGame, style: context.bt.titleMedium),
                  ),
                ),

                // Four large tactile game cards
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.crossAxisExtent >= 600;
                      final crossCount = wide ? 2 : 1;
                      final games = const [
                        GameId.ludo,
                        GameId.carrom,
                        GameId.chess,
                        GameId.snakesLadders,
                      ];
                      if (!wide) {
                        return SliverList.separated(
                          itemCount: games.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (ctx, i) => _GameCard(
                            game: games[i],
                            store: store,
                            compact: false,
                            onTap: () => _openSetup(context, games[i]),
                          ),
                        );
                      }
                      return SliverGrid.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.78,
                        ),
                        itemCount: games.length,
                        itemBuilder: (ctx, i) => _GameCard(
                          game: games[i],
                          store: store,
                          compact: crossCount == 2,
                          onTap: () => _openSetup(context, games[i]),
                        ),
                      );
                    },
                  ),
                ),

                // Subtle trust footer
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
                    child: Center(
                      child: QuietChip(
                        icon: Icons.verified_user_outlined,
                        label: s.offlineBadge,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSetup(BuildContext context, GameId game) {
    AudioService.instance.hapticLight();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SetupScreen(
          game: game,
          store: store,
          onStartLudo: onStartLudo,
          onStartCarrom: onStartCarrom,
          onStartChess: onStartChess,
          onStartSnakes: onStartSnakes,
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({
    required this.match,
    required this.store,
    required this.onTap,
    required this.onDiscard,
  });

  final SavedMatch match;
  final BaithakStore store;
  final VoidCallback onTap;
  final VoidCallback onDiscard;

  String _localizedSummary() {
    final s = store.strings;
    try {
      final seatList = match.seats;
      if (match.game == GameId.chess) {
        final hist = match.stateJson['moveHistorySan'] as List? ?? const [];
        final count = (hist.length / 2).ceil();
        final fen = match.stateJson['fen'] as String? ?? '';
        final isWhite = fen.split(' ').length > 1 ? fen.split(' ')[1] == 'w' : true;
        final curName = seatList.isNotEmpty
            ? seatList[(isWhite ? 0 : 1).clamp(0, seatList.length - 1)].name
            : '';
        return '${s.moves}: $count · $curName';
      }
      final turn = match.stateJson['turnNumber'] as int? ?? 1;
      final curIdx = match.stateJson['currentSeat'] as int? ?? 0;
      final curName =
          seatList.isNotEmpty ? seatList[curIdx.clamp(0, seatList.length - 1)].name : '';
      return '${s.turnShort} $turn · $curName';
    } catch (_) {
      return match.summary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = store.strings;
    return Material(
      color: c.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 260,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border, width: 1),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: GameBoardPreview(game: match.game, height: 64),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.gameName(match.game),
                      style: context.bt.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _localizedSummary(),
                      style: context.bt.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${s.continueGame} →',
                      style: context.bt.labelSmall?.copyWith(
                        color: c.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: s.discard,
                onPressed: onDiscard,
                icon: Icon(Icons.close_rounded, size: 18, color: c.inkFaint),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatefulWidget {
  const _GameCard({
    required this.game,
    required this.store,
    required this.compact,
    required this.onTap,
  });

  final GameId game;
  final BaithakStore store;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<_GameCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = widget.store.strings;
    final reduced = widget.store.settings.reducedMotion;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: (_hovered && !reduced) ? 1.012 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: Material(
          color: c.surfaceElevated,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(22),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _hovered ? c.accent.withValues(alpha: 0.55) : c.border,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: _hovered ? 0.08 : 0.03),
                    blurRadius: _hovered ? 18 : 10,
                    offset: Offset(0, _hovered ? 6 : 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.compact)
                    Expanded(
                      child: GameBoardPreview(game: widget.game, height: 150),
                    )
                  else
                    GameBoardPreview(game: widget.game, height: 136),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.gameName(widget.game),
                              style: context.bt.headlineMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.gameSubtitle(widget.game),
                              style: context.bt.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _hovered ? c.accent : c.accentSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 20,
                          color: _hovered ? c.onAccent : c.accent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
