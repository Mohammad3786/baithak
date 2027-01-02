import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../services/audio_service.dart';
import '../../storage/baithak_store.dart';
import '../../theme/baithak_theme.dart';
import '../../widgets/dice_history_sheet.dart';
import '../../widgets/editorial_widgets.dart';
import '../../widgets/tutorial_sheet.dart';

class LudoScreen extends StatefulWidget {
  const LudoScreen({
    super.key,
    required this.store,
    required this.matchId,
    required this.initialState,
  });

  final BaithakStore store;
  final String matchId;
  final LudoState initialState;

  @override
  State<LudoScreen> createState() => _LudoScreenState();
}

class _LudoScreenState extends State<LudoScreen> {
  static const _engine = LudoEngine();
  final _dice = SecureDice();
  final _bot = LudoBot();

  late LudoState _state;
  bool _rolling = false;
  bool _busy = false;
  bool _recordedWin = false;
  int _displayDie = 6;
  int _boardTurns = 0; // 0, 1, 2, 3 quarter turns
  String? _statusNote;
  Timer? _botTimer;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    if (_state.diceHistory.isNotEmpty) {
      _displayDie = _state.diceHistory.last.value;
    }
    _persist();
    _scheduleBotIfNeeded();
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    super.dispose();
  }

  void _persist() {
    final res = _engine.result(_state);
    if (res.isOver) return;
    final seat = _state.seats[_state.currentSeat];
    final s = widget.store.strings;
    widget.store.saveMatch(SavedMatch(
      id: widget.matchId,
      game: GameId.ludo,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      summary: '${s.turnShort} ${_state.turnNumber} · ${seat.name}',
      seats: _state.seats,
      stateJson: _state.toJson(),
    ));
  }

  void _checkGameOver() {
    final res = _engine.result(_state);
    if (!res.isOver || _recordedWin) return;
    _recordedWin = true;
    AudioService.instance.play(BaithakSound.victory);
    final s = widget.store.strings;
    final winnerSeat = _state.seats[res.winnerSeat ?? 0];
    final winnerLabel = res.winnerTeam != null
        ? '${s.team} ${res.winnerTeam == 0 ? 'A' : 'B'}'
        : winnerSeat.name;
    final humanWon = res.winnerTeam != null
        ? _state.seats.any((st) => st.team == res.winnerTeam && !st.isComputer)
        : !winnerSeat.isComputer;
    widget.store.recordCompletedMatch(
      matchId: widget.matchId,
      game: GameId.ludo,
      seats: _state.seats,
      winnerLabel: winnerLabel,
      humanWon: humanWon,
    );
  }

  void _scheduleBotIfNeeded() {
    _botTimer?.cancel();
    if (_engine.result(_state).isOver) return;
    final seat = _state.seats[_state.currentSeat];
    if (!seat.isComputer) return;

    final delay = widget.store.settings.reducedMotion ? 260 : 520;
    _botTimer = Timer(Duration(milliseconds: delay), () async {
      if (!mounted) return;
      if (_state.pendingRoll == null) {
        await _rollDie();
      } else {
        final move = _bot.chooseMove(_state, seat.level);
        await _applyMove(move);
      }
    });
  }

  Future<void> _rollDie() async {
    if (_busy || _rolling || _state.pendingRoll != null) return;
    if (_engine.result(_state).isOver) return;

    final s = widget.store.strings;
    final rolled = _dice.rollD6();
    // Save the roll BEFORE animating so closing cannot change it.
    _state = _engine.recordRoll(_state, rolled);
    _persist();

    setState(() {
      _rolling = true;
      _statusNote = null;
    });
    AudioService.instance.play(BaithakSound.diceRoll, volume: 0.65);
    AudioService.instance.hapticLight();

    if (!widget.store.settings.reducedMotion) {
      final rng = Random();
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 48));
        if (!mounted) return;
        setState(() => _displayDie = rng.nextInt(6) + 1);
      }
    }

    if (!mounted) return;
    setState(() {
      _displayDie = rolled;
      _rolling = false;
    });

    if (_state.lastEvent?.forfeitedThreeSixes == true &&
        _state.pendingRoll == null) {
      setState(() => _statusNote = s.threeSixes);
      _scheduleBotIfNeeded();
      return;
    }

    final moves = _engine.legalMoves(_state);
    if (moves.length == 1 && moves.first.isPass) {
      setState(() => _statusNote = s.noMovesPass);
      await Future<void>.delayed(
        Duration(milliseconds: widget.store.settings.reducedMotion ? 240 : 560),
      );
      if (!mounted) return;
      await _applyMove(moves.first);
      return;
    }

    final seat = _state.seats[_state.currentSeat];
    if (seat.isComputer) {
      _scheduleBotIfNeeded();
    } else if (moves.length == 1 && !moves.first.isPass) {
      await Future<void>.delayed(
        Duration(milliseconds: widget.store.settings.reducedMotion ? 160 : 320),
      );
      if (!mounted) return;
      await _applyMove(moves.first);
    } else {
      setState(() => _statusNote = s.tapToken);
    }
  }

  Future<void> _applyMove(LudoMove move) async {
    if (_busy || _engine.result(_state).isOver) return;
    _busy = true;
    final s = widget.store.strings;
    final next = _engine.apply(_state, move);
    setState(() {
      _state = next;
      _busy = false;
      final ev = next.lastEvent;
      if (ev == null) {
        _statusNote = null;
      } else if (ev.capturedCount > 0) {
        _statusNote = s.captured;
      } else if (ev.reachedHome) {
        _statusNote = s.reachedHome;
      } else if (ev.extraTurn) {
        _statusNote = s.extraTurn;
      } else if (ev.passed) {
        _statusNote = s.noMovesPass;
      } else {
        _statusNote = null;
      }
    });

    if (next.lastEvent?.capturedCount != null &&
        next.lastEvent!.capturedCount > 0) {
      AudioService.instance.play(BaithakSound.chessCapture, volume: 0.72);
      AudioService.instance.hapticMedium();
    } else if (next.lastEvent?.reachedHome == true) {
      AudioService.instance.play(BaithakSound.ladderUp, volume: 0.65);
      AudioService.instance.hapticMedium();
    } else if (!move.isPass) {
      AudioService.instance.play(BaithakSound.woodTap, volume: 0.65);
      AudioService.instance.hapticSelection();
    }

    _persist();
    _checkGameOver();
    _scheduleBotIfNeeded();
  }

  void _toggleSeatKind(int seatIdx) {
    final seats = List<SeatConfig>.from(_state.seats);
    final cur = seats[seatIdx];
    seats[seatIdx] = cur.copyWith(
      kind: cur.isComputer ? SeatKind.human : SeatKind.computer,
    );
    setState(() => _state = _state.copyWith(seats: List.unmodifiable(seats)));
    _persist();
    _scheduleBotIfNeeded();
  }

  void _restart() {
    _botTimer?.cancel();
    _recordedWin = false;
    setState(() {
      _state = LudoState.initial(seats: _state.seats, rules: _state.rules);
      _displayDie = 6;
      _statusNote = null;
      _rolling = false;
      _busy = false;
    });
    _persist();
    _scheduleBotIfNeeded();
  }

  void _openMenu() {
    final s = widget.store.strings;
    final current = _state.seats[_state.currentSeat];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.rotate_90_degrees_cw_rounded),
                title: Text(s.turnBoard),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _boardTurns = (_boardTurns + 1) % 4);
                },
              ),
              ListTile(
                leading: Icon(current.isComputer
                    ? Icons.person_outline
                    : Icons.smart_toy_outlined),
                title: Text(
                  '${current.isComputer ? s.handToPerson : s.handToComputer} (${current.name})',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _toggleSeatKind(_state.currentSeat);
                },
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text(s.diceHistory),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showDiceHistorySheet(
                    context: context,
                    strings: s,
                    history: _state.diceHistory,
                    seatColors: _state.seatColors,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(s.howToPlay),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showTutorialSheet(
                    context: context,
                    strings: s,
                    game: GameId.ludo,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.refresh_rounded),
                title: Text(s.restartMatch),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _restart();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Finds the seat index occupying a given board corner color (0..3), or null.
  int? _seatForColor(int colorIdx) {
    final idx = _state.seatColors.indexOf(colorIdx);
    return idx >= 0 ? idx : null;
  }

  Widget _cornerPodForColor(int colorIdx, {required bool alignRight}) {
    final seatIdx = _seatForColor(colorIdx);
    if (seatIdx == null) return const SizedBox(height: 62);
    final res = _engine.result(_state);
    final seat = _state.seats[seatIdx];
    final isActive = seatIdx == _state.currentSeat && !res.isOver;
    final canRoll = isActive &&
        !seat.isComputer &&
        _state.pendingRoll == null &&
        !_rolling;
    final s = widget.store.strings;
    return _CornerDicePod(
      seat: seat,
      colorIdx: colorIdx,
      isActive: isActive,
      alignRight: alignRight,
      homeCount: _state.finishedCount(seatIdx),
      totalTokens: _state.rules.tokensPerPlayer,
      dieValue: isActive ? _displayDie : 6,
      showDie: isActive,
      rolling: _rolling && isActive,
      canRoll: canRoll,
      computerLabel: s.computer,
      hintText: isActive
          ? (_statusNote ??
              (_rolling
                  ? s.rolling
                  : (seat.isComputer
                      ? s.thinking
                      : (_state.pendingRoll != null ? s.tapToken : s.rollDice))))
          : null,
      onRoll: canRoll ? _rollDie : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = widget.store.strings;
    final res = _engine.result(_state);
    final currentSeat = _state.seats[_state.currentSeat];
    final legalMoves = _engine.legalMoves(_state);
    final movableTokens = (!currentSeat.isComputer &&
            _state.pendingRoll != null &&
            !res.isOver)
        ? {
            for (final m in legalMoves)
              if (!m.isPass) m.tokenIndex,
          }
        : <int>{};

    // Map corner slots rotated by `_boardTurns` so corner dice pods always
    // stay next to their corresponding colored yards!
    // Default unrotated: top-left=1, top-right=2, bottom-left=0, bottom-right=3.
    const ring = [1, 2, 3, 0]; // clockwise from top-left
    int rotColor(int cornerIdx) => ring[(cornerIdx - _boardTurns + 4) % 4];
    final topLeftColor = rotColor(0);
    final topRightColor = rotColor(1);
    final bottomRightColor = rotColor(2);
    final bottomLeftColor = rotColor(3);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(s.gameName(GameId.ludo),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            QuietChip(label: s.saved, icon: Icons.check_rounded, color: c.sage),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.turnBoard,
            onPressed: () {
              AudioService.instance.hapticSelection();
              setState(() => _boardTurns = (_boardTurns + 1) % 4);
            },
            icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
          ),
          IconButton(
            tooltip: s.diceHistory,
            onPressed: () => showDiceHistorySheet(
              context: context,
              strings: s,
              history: _state.diceHistory,
              seatColors: _state.seatColors,
            ),
            icon: const Icon(Icons.casino_outlined),
          ),
          IconButton(
            tooltip: s.menu,
            onPressed: _openMenu,
            icon: const Icon(Icons.more_horiz_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                // Top corner player & dice pods (matches Ludo King side layout)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                  child: Row(
                    children: [
                      Expanded(
                          child: _cornerPodForColor(topLeftColor,
                              alignRight: false)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _cornerPodForColor(topRightColor,
                              alignRight: true)),
                    ],
                  ),
                ),

                // Main ornate wooden-framed Ludo board
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 2),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: AnimatedRotation(
                          turns: _boardTurns * 0.25,
                          duration: Duration(
                            milliseconds:
                                widget.store.settings.reducedMotion ? 80 : 320,
                          ),
                          curve: Curves.easeOutCubic,
                          child: LayoutBuilder(
                            builder: (context, box) {
                              return _LudoBoardWidget(
                                side: box.maxWidth,
                                state: _state,
                                boardTurns: _boardTurns,
                                movableTokens: movableTokens,
                                reducedMotion:
                                    widget.store.settings.reducedMotion,
                                onTapToken: (seatIdx, tokenIdx) {
                                  if (seatIdx != _state.currentSeat) return;
                                  if (!movableTokens.contains(tokenIdx)) return;
                                  _applyMove(LudoMove(
                                    tokenIndex: tokenIdx,
                                    dieValue: _state.pendingRoll!,
                                  ));
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // End-of-match card or Bottom corner player & dice pods
                if (res.isOver)
                  OutcomeCard(
                    title: res.winnerTeam != null
                        ? '${s.team} ${res.winnerTeam == 0 ? 'A' : 'B'} — ${s.teamWins}'
                        : '${_state.seats[res.winnerSeat ?? 0].name} ${s.wonMatch}',
                    subtitle: s.savedQuietly,
                    playAgainLabel: s.playAgain,
                    homeLabel: s.backHome,
                    onPlayAgain: _restart,
                    onHome: () => Navigator.of(context).pop(),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    child: Row(
                      children: [
                        Expanded(
                            child: _cornerPodForColor(bottomLeftColor,
                                alignRight: false)),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _cornerPodForColor(bottomRightColor,
                                alignRight: true)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ludo King-style corner pod hosting the active player's name, progress, and die!
class _CornerDicePod extends StatelessWidget {
  const _CornerDicePod({
    required this.seat,
    required this.colorIdx,
    required this.isActive,
    required this.alignRight,
    required this.homeCount,
    required this.totalTokens,
    required this.dieValue,
    required this.showDie,
    required this.rolling,
    required this.canRoll,
    required this.computerLabel,
    this.hintText,
    this.onRoll,
  });

  final SeatConfig seat;
  final int colorIdx;
  final bool isActive;
  final bool alignRight;
  final int homeCount;
  final int totalTokens;
  final int dieValue;
  final bool showDie;
  final bool rolling;
  final bool canRoll;
  final String computerLabel;
  final String? hintText;
  final VoidCallback? onRoll;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final col = c.seatColor(colorIdx);

    final dieWidget = showDie
        ? InkWell(
            onTap: canRoll ? onRoll : null,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: canRoll
                    ? [
                        BoxShadow(
                          color: col.withValues(alpha: 0.42),
                          blurRadius: 12,
                          spreadRadius: 1,
                        ),
                      ]
                    : const [],
              ),
              child: TactileDie(
                value: dieValue,
                size: 46,
                rolling: rolling,
                enabled: canRoll || rolling || seat.isComputer,
                accentColor: col,
                onTap: canRoll ? onRoll : null,
              ),
            ),
          )
        : Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: col.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: col.withValues(alpha: 0.3)),
            ),
            alignment: Alignment.center,
            child: Text(
              '$homeCount/$totalTokens',
              style: context.bt.labelMedium?.copyWith(color: col),
            ),
          );

    final info = Expanded(
      child: Column(
        crossAxisAlignment:
            alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment:
                alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!alignRight) ...[
                TokenGlyph(
                  color: col,
                  shape: BaithakColors.seatShape(colorIdx),
                  size: 16,
                  highlight: isActive,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  seat.name,
                  style: context.bt.titleSmall?.copyWith(
                    color: isActive ? c.ink : c.inkMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (seat.isComputer) ...[
                const SizedBox(width: 4),
                Icon(Icons.smart_toy_outlined, size: 12, color: c.inkFaint),
              ],
              if (alignRight) ...[
                const SizedBox(width: 6),
                TokenGlyph(
                  color: col,
                  shape: BaithakColors.seatShape(colorIdx),
                  size: 16,
                  highlight: isActive,
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            hintText ??
                (seat.isComputer
                    ? computerLabel
                    : '$homeCount/$totalTokens'),
            style: context.bt.labelSmall?.copyWith(
              color: isActive ? col : c.inkFaint,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: canRoll ? onRoll : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? c.surfaceElevated : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isActive ? col : c.border,
            width: isActive ? 2.0 : 1.0,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: col.withValues(alpha: 0.16),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Row(
          children: alignRight
              ? [dieWidget, const SizedBox(width: 10), info]
              : [info, const SizedBox(width: 10), dieWidget],
        ),
      ),
    );
  }
}

class _LudoBoardWidget extends StatelessWidget {
  const _LudoBoardWidget({
    required this.side,
    required this.state,
    required this.boardTurns,
    required this.movableTokens,
    required this.reducedMotion,
    required this.onTapToken,
  });

  final double side;
  final LudoState state;
  final int boardTurns;
  final Set<int> movableTokens;
  final bool reducedMotion;
  final void Function(int seatIdx, int tokenIdx) onTapToken;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final pad = side * 0.032;
    final boardSide = side - pad * 2;
    final cell = boardSide / 15;

    final cellBuckets = <String, List<(int, int)>>{};
    final tokenCoords = <(int, int), (double, double)>{};

    for (var sIdx = 0; sIdx < state.seats.length; sIdx++) {
      final colorIdx = state.seatColors[sIdx];
      for (var tIdx = 0; tIdx < state.tokens[sIdx].length; tIdx++) {
        final prog = state.tokens[sIdx][tIdx];
        final coord = LudoBoard.tokenGridCoord(
          colorIndex: colorIdx,
          tokenIndex: tIdx,
          progress: prog,
        );
        tokenCoords[(sIdx, tIdx)] = coord;
        final key = '${(coord.$1 * 2).round()}_${(coord.$2 * 2).round()}';
        cellBuckets.putIfAbsent(key, () => []).add((sIdx, tIdx));
      }
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(c.woodDark, c.woodMid, 0.35)!,
            c.woodDark,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      padding: EdgeInsets.all(pad),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: Size.square(boardSide),
              painter: _LudoBoardPainter(
                colors: c,
                starsEnabled: state.rules.safeStarsEnabled,
              ),
            ),
            for (final entry in cellBuckets.entries)
              for (var k = 0; k < entry.value.length; k++)
                Builder(builder: (_) {
                  final pair = entry.value[k];
                  final sIdx = pair.$1;
                  final tIdx = pair.$2;
                  final base = tokenCoords[pair]!;
                  final count = entry.value.length;
                  double ox = 0, oy = 0;
                  if (count > 1) {
                    final angle = (2 * pi * k) / count;
                    final radius = cell * 0.22;
                    ox = cos(angle) * radius;
                    oy = sin(angle) * radius;
                  }
                  final isMovable =
                      sIdx == state.currentSeat && movableTokens.contains(tIdx);
                  final tokenSize = count > 1 ? cell * 0.88 : cell * 1.06;
                  final left = base.$1 * cell + ox - tokenSize / 2;
                  final top = base.$2 * cell + oy - tokenSize / 2;
                  final colIdx = state.seatColors[sIdx];

                  return AnimatedPositioned(
                    key: ValueKey('ludo_${sIdx}_$tIdx'),
                    duration: Duration(milliseconds: reducedMotion ? 100 : 280),
                    curve: Curves.easeOutCubic,
                    left: left,
                    top: top,
                    width: tokenSize,
                    height: tokenSize,
                    child: Transform.rotate(
                      // Keep 3D pawn pins upright even when board turns!
                      angle: -boardTurns * pi / 2,
                      child: GestureDetector(
                        onTap: isMovable
                            ? () => onTapToken(sIdx, tIdx)
                            : null,
                        child: AnimatedScale(
                          scale: isMovable ? 1.18 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          child: _LudoPawnPin(
                            color: c.seatColor(colIdx),
                            shape: BaithakColors.seatShape(colIdx),
                            highlight: isMovable,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
          ],
        ),
      ),
    );
  }
}

/// Sculpted 3D Ludo King-inspired teardrop pawn token with color + shape emblem.
class _LudoPawnPin extends StatelessWidget {
  const _LudoPawnPin({
    required this.color,
    required this.shape,
    required this.highlight,
  });

  final Color color;
  final TokenShape shape;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LudoPawnPainter(
        color: color,
        shape: shape,
        highlight: highlight,
      ),
    );
  }
}

class _LudoPawnPainter extends CustomPainter {
  const _LudoPawnPainter({
    required this.color,
    required this.shape,
    required this.highlight,
  });

  final Color color;
  final TokenShape shape;
  final bool highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w / 2, h * 0.44);

    if (highlight) {
      canvas.drawCircle(
        Offset(w / 2, h * 0.56),
        w * 0.46,
        Paint()..color = color.withValues(alpha: 0.34),
      );
      canvas.drawCircle(
        Offset(w / 2, h * 0.56),
        w * 0.46,
        Paint()
          ..color = const Color(0xFFFFFDF9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    // Contact shadow on board
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, h * 0.80),
        width: w * 0.58,
        height: h * 0.24,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.26),
    );

    // Sculpted white/ivory pawn outer collar (classic Ludo King pin silhouette)
    final r = w * 0.31;
    final body = Path()
      ..moveTo(w / 2, h * 0.82)
      ..quadraticBezierTo(w / 2 - r * 1.18, h * 0.55, c.dx - r, c.dy)
      ..arcToPoint(
        Offset(c.dx + r, c.dy),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..quadraticBezierTo(w / 2 + r * 1.18, h * 0.55, w / 2, h * 0.82)
      ..close();

    canvas.drawPath(body, Paint()..color = const Color(0xFFFFFDF9));
    canvas.drawPath(
      body,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Colored glossy enamel medallion
    final medR = r * 0.78;
    canvas.drawCircle(
      c,
      medR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.32, -0.35),
          colors: [
            Color.lerp(color, Colors.white, 0.32)!,
            color,
            Color.lerp(color, Colors.black, 0.24)!,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: medR)),
    );

    // Crisp white inner shape dot for colorblind clarity
    final sym = medR * 0.36;
    final symPaint = Paint()..color = Colors.white.withValues(alpha: 0.88);
    switch (shape) {
      case TokenShape.circle:
        canvas.drawCircle(c, sym, symPaint);
      case TokenShape.diamond:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - sym * 1.15)
            ..lineTo(c.dx + sym * 1.1, c.dy)
            ..lineTo(c.dx, c.dy + sym * 1.15)
            ..lineTo(c.dx - sym * 1.1, c.dy)
            ..close(),
          symPaint,
        );
      case TokenShape.triangle:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - sym * 1.15)
            ..lineTo(c.dx + sym * 1.1, c.dy + sym * 0.85)
            ..lineTo(c.dx - sym * 1.1, c.dy + sym * 0.85)
            ..close(),
          symPaint,
        );
      case TokenShape.square:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: sym * 1.8, height: sym * 1.8),
            const Radius.circular(1.5),
          ),
          symPaint,
        );
    }

    // Specular glaze highlight
    canvas.drawCircle(
      Offset(c.dx - medR * 0.34, c.dy - medR * 0.34),
      medR * 0.22,
      Paint()..color = Colors.white.withValues(alpha: 0.50),
    );
  }

  @override
  bool shouldRepaint(covariant _LudoPawnPainter old) =>
      old.color != color || old.shape != shape || old.highlight != highlight;
}

class _LudoBoardPainter extends CustomPainter {
  const _LudoBoardPainter({
    required this.colors,
    required this.starsEnabled,
  });

  final BaithakColors colors;
  final bool starsEnabled;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 15;
    // Subtle warm ivory paper base
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.boardIvory,
            Color.lerp(colors.boardIvory, colors.boardWarm, 0.45)!,
          ],
        ).createShader(Offset.zero & size),
    );

    final linePaint = Paint()
      ..color = colors.woodDark.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    // 1. Track squares with light alternating tint
    for (var i = 0; i < LudoBoard.mainTrackCells.length; i++) {
      final sq = LudoBoard.mainTrackCells[i];
      final rect = Rect.fromLTWH(sq.$1 * cell, sq.$2 * cell, cell, cell);
      if (i.isOdd) {
        canvas.drawRect(
          rect,
          Paint()..color = colors.boardWarm.withValues(alpha: 0.35),
        );
      }
      canvas.drawRect(rect, linePaint);
    }

    // 2. Colored home stretches with directional chevrons
    const arrowDirs = [
      (0.0, -1.0), // bottom -> up
      (1.0, 0.0), // left -> right
      (0.0, 1.0), // top -> down
      (-1.0, 0.0), // right -> left
    ];
    for (var colorIdx = 0; colorIdx < 4; colorIdx++) {
      final col = colors.seatColor(colorIdx);
      final dir = arrowDirs[colorIdx];
      for (final sq in LudoBoard.homeStretchCells[colorIdx]) {
        final rect = Rect.fromLTWH(sq.$1 * cell, sq.$2 * cell, cell, cell);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Color.lerp(col, Colors.white, 0.14)!,
                col,
              ],
            ).createShader(rect),
        );
        canvas.drawRect(rect, linePaint);
        _drawChevron(canvas, rect.center, cell * 0.22, dir.$1, dir.$2,
            Colors.white.withValues(alpha: 0.52));
      }

      // Colored entry arrow cell just outside home stretch
      final entryCell = switch (colorIdx) {
        0 => (7, 14),
        1 => (0, 7),
        2 => (7, 0),
        _ => (14, 7),
      };
      final eRect = Rect.fromLTWH(
          entryCell.$1 * cell, entryCell.$2 * cell, cell, cell);
      canvas.drawRect(eRect, Paint()..color = col.withValues(alpha: 0.20));
      canvas.drawRect(eRect, linePaint);
      _drawChevron(canvas, eRect.center, cell * 0.27, dir.$1, dir.$2, col);

      // Colored start square with embossed star
      final startRing = LudoBoard.startRingIndices[colorIdx];
      final startCell = LudoBoard.mainTrackCells[startRing];
      final sRect =
          Rect.fromLTWH(startCell.$1 * cell, startCell.$2 * cell, cell, cell);
      canvas.drawRect(sRect, Paint()..color = col.withValues(alpha: 0.85));
      canvas.drawRect(sRect, linePaint);
      _drawStar(canvas, sRect.center, cell * 0.30, Colors.white.withValues(alpha: 0.92));
    }

    // 3. Safe star squares with rich embossed 8-point star
    if (starsEnabled) {
      for (final idx in const [8, 21, 34, 47]) {
        final sq = LudoBoard.mainTrackCells[idx];
        final r = Rect.fromLTWH(sq.$1 * cell, sq.$2 * cell, cell, cell);
        canvas.drawRect(
            r, Paint()..color = colors.ochre.withValues(alpha: 0.16));
        canvas.drawRect(r, linePaint);
        _drawStar(canvas, r.center, cell * 0.31, colors.woodMid);
        _drawStar(canvas, r.center, cell * 0.16, colors.ochre);
      }
    }

    // 4. Ornate double-framed corner yards
    void drawYard(int col, int row, int colorIdx) {
      final colr = colors.seatColor(colorIdx);
      final yardRect = Rect.fromLTWH(col * cell, row * cell, cell * 6, cell * 6);
      canvas.drawRect(
        yardRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(colr, Colors.white, 0.08)!,
              Color.lerp(colr, Colors.black, 0.12)!,
            ],
          ).createShader(yardRect),
      );
      canvas.drawRect(
        yardRect.deflate(1.2),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );

      // Recessed white/ivory inner tray
      final inner = yardRect.deflate(cell * 0.85);
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner.shift(const Offset(0, 2)),
            Radius.circular(cell * 0.65)),
        Paint()..color = Colors.black.withValues(alpha: 0.16),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(cell * 0.65)),
        Paint()..color = colors.boardIvory,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            inner.deflate(cell * 0.16), Radius.circular(cell * 0.52)),
        Paint()
          ..color = colr.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      // Sculpted pedestal rings for the 4 tokens
      for (final pt in LudoBoard.baseSlotCoords[colorIdx]) {
        final o = Offset(pt.$1 * cell, pt.$2 * cell);
        canvas.drawCircle(
          o,
          cell * 0.60,
          Paint()..color = colr.withValues(alpha: 0.18),
        );
        canvas.drawCircle(
          o,
          cell * 0.54,
          Paint()
            ..color = colr.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        canvas.drawCircle(
          o,
          cell * 0.36,
          Paint()..color = colors.boardIvory,
        );
      }
    }

    drawYard(0, 9, 0); // Bottom-left
    drawYard(0, 0, 1); // Top-left
    drawYard(9, 0, 2); // Top-right
    drawYard(9, 9, 3); // Bottom-right

    // 5. Gleaming center home crown diamond
    final center = Rect.fromLTWH(6 * cell, 6 * cell, 3 * cell, 3 * cell);
    final mid = center.center;
    void tri(Offset a, Offset b, Color colr) {
      final p = Path()
        ..moveTo(mid.dx, mid.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(colr, Colors.white, 0.15)!,
              Color.lerp(colr, Colors.black, 0.10)!,
            ],
          ).createShader(center),
      );
      canvas.drawPath(
        p,
        Paint()
          ..color = colors.boardIvory.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    tri(center.bottomLeft, center.bottomRight, colors.seatColor(0));
    tri(center.topLeft, center.bottomLeft, colors.seatColor(1));
    tri(center.topLeft, center.topRight, colors.seatColor(2));
    tri(center.topRight, center.bottomRight, colors.seatColor(3));

    // Center gold medallion & star emblem
    canvas.drawCircle(mid, cell * 0.56, Paint()..color = colors.boardIvory);
    canvas.drawCircle(
      mid,
      cell * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFE599), colors.ochre],
        ).createShader(Rect.fromCircle(center: mid, radius: cell * 0.48)),
    );
    _drawStar(canvas, mid, cell * 0.34, colors.woodDark);
  }

  void _drawChevron(
      Canvas canvas, Offset c, double r, double dx, double dy, Color color) {
    final angle = atan2(dy, dx);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final p = Path()
      ..moveTo(-r * 0.45, -r * 0.65)
      ..lineTo(r * 0.5, 0)
      ..lineTo(-r * 0.45, r * 0.65);
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  void _drawStar(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final rad = i.isEven ? r : r * 0.44;
      final a = i * pi / 4 - pi / 2;
      final pt = Offset(c.dx + cos(a) * rad, c.dy + sin(a) * rad);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LudoBoardPainter old) =>
      old.colors != colors || old.starsEnabled != starsEnabled;
}
