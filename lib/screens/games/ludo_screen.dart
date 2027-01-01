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
        ? _state.seats
            .any((st) => st.team == res.winnerTeam && !st.isComputer)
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
    // Persist the roll BEFORE animating so reopening cannot alter it.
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
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 52));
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
        Duration(milliseconds: widget.store.settings.reducedMotion ? 240 : 600),
      );
      if (!mounted) return;
      await _applyMove(moves.first);
      return;
    }

    final seat = _state.seats[_state.currentSeat];
    if (seat.isComputer) {
      _scheduleBotIfNeeded();
    } else if (moves.length == 1 && !moves.first.isPass) {
      // Snappy UX: auto-move when only one token can legally move.
      await Future<void>.delayed(
        Duration(milliseconds: widget.store.settings.reducedMotion ? 160 : 340),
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
      AudioService.instance.play(BaithakSound.chessCapture, volume: 0.7);
      AudioService.instance.hapticMedium();
    } else if (next.lastEvent?.reachedHome == true) {
      AudioService.instance.play(BaithakSound.ladderUp, volume: 0.6);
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

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = widget.store.strings;
    final res = _engine.result(_state);
    final currentSeat = _state.seats[_state.currentSeat];
    final currentColorIdx = _state.seatColors[_state.currentSeat];
    final currentColor = c.seatColor(currentColorIdx);
    final legalMoves = _engine.legalMoves(_state);
    final movableTokens = (!currentSeat.isComputer &&
            _state.pendingRoll != null &&
            !res.isOver)
        ? {
            for (final m in legalMoves)
              if (!m.isPass) m.tokenIndex,
          }
        : <int>{};

    final canRoll = !res.isOver &&
        !currentSeat.isComputer &&
        _state.pendingRoll == null &&
        !_rolling;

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
            constraints: const BoxConstraints(maxWidth: 660),
            child: Column(
              children: [
                // Compact seat strip showing color + shape + progress
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 0; i < _state.seats.length; i++)
                        _SeatBadge(
                          seat: _state.seats[i],
                          colorIdx: _state.seatColors[i],
                          isActive: i == _state.currentSeat && !res.isOver,
                          homeCount: _state.finishedCount(i),
                          totalTokens: _state.rules.tokensPerPlayer,
                          computerLabel: s.computer,
                        ),
                    ],
                  ),
                ),

                // Main wooden-framed Ludo board
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final side = box.maxWidth;
                            return _LudoBoardWidget(
                              side: side,
                              state: _state,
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

                // End-of-match card or tactile Dice dock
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
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        TokenGlyph(
                          color: currentColor,
                          shape: BaithakColors.seatShape(currentColorIdx),
                          size: 26,
                          highlight: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      currentSeat.name,
                                      style: context.bt.titleMedium,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (currentSeat.isComputer) ...[
                                    const SizedBox(width: 6),
                                    QuietChip(label: s.computer),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _statusNote ??
                                    (_rolling
                                        ? s.rolling
                                        : (currentSeat.isComputer
                                            ? s.thinking
                                            : (_state.pendingRoll != null
                                                ? s.tapToken
                                                : s.yourTurn))),
                                style: context.bt.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        TactileDie(
                          value: _displayDie,
                          size: 56,
                          rolling: _rolling,
                          enabled: !currentSeat.isComputer,
                          accentColor: currentColor,
                          onTap: canRoll ? _rollDie : null,
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: canRoll ? _rollDie : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: currentColor,
                            minimumSize: const Size(78, 52),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: Text(s.rollDice),
                        ),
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

class _SeatBadge extends StatelessWidget {
  const _SeatBadge({
    required this.seat,
    required this.colorIdx,
    required this.isActive,
    required this.homeCount,
    required this.totalTokens,
    required this.computerLabel,
  });

  final SeatConfig seat;
  final int colorIdx;
  final bool isActive;
  final int homeCount;
  final int totalTokens;
  final String computerLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final col = c.seatColor(colorIdx);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? c.surfaceElevated : c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? col : c.border,
          width: isActive ? 1.6 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TokenGlyph(
            color: col,
            shape: BaithakColors.seatShape(colorIdx),
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(seat.name, style: context.bt.labelSmall?.copyWith(color: c.ink)),
          if (seat.isComputer) ...[
            const SizedBox(width: 4),
            Icon(Icons.smart_toy_outlined, size: 12, color: c.inkFaint),
          ],
          const SizedBox(width: 6),
          Text('$homeCount/$totalTokens', style: context.bt.labelSmall),
        ],
      ),
    );
  }
}

class _LudoBoardWidget extends StatelessWidget {
  const _LudoBoardWidget({
    required this.side,
    required this.state,
    required this.movableTokens,
    required this.reducedMotion,
    required this.onTapToken,
  });

  final double side;
  final LudoState state;
  final Set<int> movableTokens;
  final bool reducedMotion;
  final void Function(int seatIdx, int tokenIdx) onTapToken;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final pad = side * 0.025;
    final boardSide = side - pad * 2;
    final cell = boardSide / 15;

    // Group tokens sharing the same grid cell so they fan out cleanly.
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
        color: c.woodDark,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(pad),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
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
                    final radius = cell * 0.21;
                    ox = cos(angle) * radius;
                    oy = sin(angle) * radius;
                  }
                  final isMovable = sIdx == state.currentSeat &&
                      movableTokens.contains(tIdx);
                  final tokenSize =
                      count > 1 ? cell * 0.80 : cell * 0.94;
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
                    child: GestureDetector(
                      onTap: isMovable
                          ? () => onTapToken(sIdx, tIdx)
                          : null,
                      child: Center(
                        child: AnimatedScale(
                          scale: isMovable ? 1.15 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          child: TokenGlyph(
                            color: c.seatColor(colIdx),
                            shape: BaithakColors.seatShape(colIdx),
                            size: tokenSize * 0.92,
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
    // Warm ivory base
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.boardIvory);

    // Subtle track cell borders
    final linePaint = Paint()
      ..color = colors.woodDark.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (final sq in LudoBoard.mainTrackCells) {
      canvas.drawRect(
        Rect.fromLTWH(sq.$1 * cell, sq.$2 * cell, cell, cell),
        linePaint,
      );
    }

    // Colored home stretches
    for (var colorIdx = 0; colorIdx < 4; colorIdx++) {
      final col = colors.seatColor(colorIdx);
      for (final sq in LudoBoard.homeStretchCells[colorIdx]) {
        final rect = Rect.fromLTWH(sq.$1 * cell, sq.$2 * cell, cell, cell);
        canvas.drawRect(rect, Paint()..color = col.withValues(alpha: 0.28));
        canvas.drawRect(rect, linePaint);
      }
      // Colored start square
      final startRing = LudoBoard.startRingIndices[colorIdx];
      final startCell = LudoBoard.mainTrackCells[startRing];
      final sRect =
          Rect.fromLTWH(startCell.$1 * cell, startCell.$2 * cell, cell, cell);
      canvas.drawRect(sRect, Paint()..color = col.withValues(alpha: 0.38));
      canvas.drawRect(sRect, linePaint);
      _drawStar(canvas, sRect.center, cell * 0.28, col);
    }

    // Safe star squares
    if (starsEnabled) {
      for (final idx in const [8, 21, 34, 47]) {
        final sq = LudoBoard.mainTrackCells[idx];
        final r = Rect.fromLTWH(sq.$1 * cell, sq.$2 * cell, cell, cell);
        canvas.drawRect(r, Paint()..color = colors.boardWarm.withValues(alpha: 0.75));
        canvas.drawRect(r, linePaint);
        _drawStar(canvas, r.center, cell * 0.27, colors.woodMid);
      }
    }

    // Four corner yards
    void drawYard(int col, int row, int colorIdx) {
      final colr = colors.seatColor(colorIdx);
      final yardRect = Rect.fromLTWH(col * cell, row * cell, cell * 6, cell * 6);
      canvas.drawRect(yardRect, Paint()..color = colr.withValues(alpha: 0.22));
      canvas.drawRect(
        yardRect,
        Paint()
          ..color = colr.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );

      final inner = yardRect.deflate(cell * 0.85);
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(cell * 0.5)),
        Paint()..color = colors.boardIvory,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(cell * 0.5)),
        Paint()
          ..color = colr.withValues(alpha: 0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      for (final pt in LudoBoard.baseSlotCoords[colorIdx]) {
        final o = Offset(pt.$1 * cell, pt.$2 * cell);
        canvas.drawCircle(
          o,
          cell * 0.56,
          Paint()..color = colr.withValues(alpha: 0.16),
        );
        canvas.drawCircle(
          o,
          cell * 0.56,
          Paint()
            ..color = colr.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }
    }

    drawYard(0, 9, 0); // Bottom-left
    drawYard(0, 0, 1); // Top-left
    drawYard(9, 0, 2); // Top-right
    drawYard(9, 9, 3); // Bottom-right

    // Center home triangles
    final center = Rect.fromLTWH(6 * cell, 6 * cell, 3 * cell, 3 * cell);
    final mid = center.center;
    void tri(Offset a, Offset b, Color colr) {
      final p = Path()
        ..moveTo(mid.dx, mid.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.drawPath(p, Paint()..color = colr.withValues(alpha: 0.88));
      canvas.drawPath(
        p,
        Paint()
          ..color = colors.boardIvory.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    tri(center.bottomLeft, center.bottomRight, colors.seatColor(0));
    tri(center.topLeft, center.bottomLeft, colors.seatColor(1));
    tri(center.topLeft, center.topRight, colors.seatColor(2));
    tri(center.topRight, center.bottomRight, colors.seatColor(3));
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
    canvas.drawPath(p, Paint()..color = color.withValues(alpha: 0.8));
  }

  @override
  bool shouldRepaint(covariant _LudoBoardPainter old) =>
      old.colors != colors || old.starsEnabled != starsEnabled;
}
