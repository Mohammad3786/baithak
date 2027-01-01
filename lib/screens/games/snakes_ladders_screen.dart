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

class SnakesLaddersScreen extends StatefulWidget {
  const SnakesLaddersScreen({
    super.key,
    required this.store,
    required this.matchId,
    required this.initialState,
  });

  final BaithakStore store;
  final String matchId;
  final SnakesLaddersState initialState;

  @override
  State<SnakesLaddersScreen> createState() => _SnakesLaddersScreenState();
}

class _SnakesLaddersScreenState extends State<SnakesLaddersScreen> {
  static const _engine = SnakesLaddersEngine();
  final _dice = SecureDice();

  late SnakesLaddersState _state;
  int _displayDie = 6;
  bool _rolling = false;
  bool _recordedWin = false;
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
    if (_engine.result(_state).isOver) return;
    final seat = _state.seats[_state.currentSeat];
    final s = widget.store.strings;
    widget.store.saveMatch(SavedMatch(
      id: widget.matchId,
      game: GameId.snakesLadders,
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
    final winner = _state.seats[res.winnerSeat ?? 0];
    widget.store.recordCompletedMatch(
      matchId: widget.matchId,
      game: GameId.snakesLadders,
      seats: _state.seats,
      winnerLabel: winner.name,
      humanWon: !winner.isComputer,
    );
  }

  void _scheduleBotIfNeeded() {
    _botTimer?.cancel();
    if (_engine.result(_state).isOver) return;
    if (!_state.seats[_state.currentSeat].isComputer) return;
    final delay = widget.store.settings.reducedMotion ? 260 : 560;
    _botTimer = Timer(Duration(milliseconds: delay), () {
      if (mounted) _rollAndMove();
    });
  }

  Future<void> _rollAndMove() async {
    if (_rolling || _engine.result(_state).isOver) return;
    final s = widget.store.strings;

    final int rolled;
    if (_state.pendingRoll != null) {
      rolled = _state.pendingRoll!;
    } else {
      rolled = _dice.rollD6();
      _state = _engine.recordRoll(_state, rolled);
      _persist();
    }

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
    final next = _engine.apply(_state, SnakesLaddersMove(dieValue: rolled));
    final ev = next.lastEvent;

    String? note;
    if (ev != null) {
      if (ev.overshot) {
        note = s.exactNeeded;
      } else if (ev.climbedLadder) {
        note = '${s.climbedLadder} (${ev.landedSquare} → ${ev.finalSquare})';
        AudioService.instance.play(BaithakSound.ladderUp, volume: 0.68);
        AudioService.instance.hapticMedium();
      } else if (ev.bittenBySnake) {
        note = '${s.bittenBySnake} (${ev.landedSquare} → ${ev.finalSquare})';
        AudioService.instance.play(BaithakSound.snakeDown, volume: 0.65);
        AudioService.instance.hapticMedium();
      } else {
        AudioService.instance.play(BaithakSound.woodTap, volume: 0.58);
      }
      if (ev.extraTurn && note == null) note = s.extraTurn;
    }

    setState(() {
      _displayDie = rolled;
      _rolling = false;
      _state = next;
      _statusNote = note;
    });

    _persist();
    _checkGameOver();
    _scheduleBotIfNeeded();
  }

  void _toggleSeatKind(int idx) {
    final seats = List<SeatConfig>.from(_state.seats);
    final cur = seats[idx];
    seats[idx] = cur.copyWith(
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
      _state =
          SnakesLaddersState.initial(seats: _state.seats, rules: _state.rules);
      _displayDie = 6;
      _rolling = false;
      _statusNote = null;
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
                    seatColors: const [0, 1, 2, 3],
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
                    game: GameId.snakesLadders,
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
    final currentColor = c.seatColor(_state.currentSeat);
    final canRoll = !res.isOver && !currentSeat.isComputer && !_rolling;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(s.gameName(GameId.snakesLadders),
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
              seatColors: const [0, 1, 2, 3],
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
                // Player positions strip
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 0; i < _state.seats.length; i++)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: i == _state.currentSeat && !res.isOver
                                ? c.surfaceElevated
                                : c.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: i == _state.currentSeat && !res.isOver
                                  ? c.seatColor(i)
                                  : c.border,
                              width:
                                  i == _state.currentSeat && !res.isOver ? 1.6 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TokenGlyph(
                                color: c.seatColor(i),
                                shape: BaithakColors.seatShape(i),
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _state.seats[i].name,
                                style: context.bt.labelSmall
                                    ?.copyWith(color: c.ink),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${_state.positions[i]}',
                                style: context.bt.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: c.seatColor(i),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // Main board
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            return _SnakesBoardWidget(
                              side: box.maxWidth,
                              positions: _state.positions,
                              reducedMotion:
                                  widget.store.settings.reducedMotion,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                // Outcome or Roll bar
                if (res.isOver)
                  OutcomeCard(
                    title:
                        '${_state.seats[res.winnerSeat ?? 0].name} ${s.wonMatch}',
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
                          shape: BaithakColors.seatShape(_state.currentSeat),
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
                                            : '${s.square} ${_state.positions[_state.currentSeat]}')),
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
                          onTap: canRoll ? _rollAndMove : null,
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: canRoll ? _rollAndMove : null,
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

class _SnakesBoardWidget extends StatelessWidget {
  const _SnakesBoardWidget({
    required this.side,
    required this.positions,
    required this.reducedMotion,
  });

  final double side;
  final List<int> positions;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final pad = side * 0.025;
    final boardSide = side - pad * 2;
    final cell = boardSide / 10;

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
          children: [
            CustomPaint(
              size: Size.square(boardSide),
              painter: _SnakesBoardPainter(colors: c),
            ),
            for (var i = 0; i < positions.length; i++)
              Builder(builder: (_) {
                final sq = positions[i];
                final double cx, cy;
                if (sq <= 0) {
                  // Place unstarted tokens neatly spaced in the bottom margin below '1'.
                  cx = cell * (0.28 + i * 0.44);
                  cy = boardSide - cell * 0.16;
                } else {
                  final pos = SnakesLaddersBoard.squareToCell(sq);
                  // Fan out slightly if sharing square
                  final peers = [
                    for (var j = 0; j < positions.length; j++)
                      if (positions[j] == sq) j,
                  ];
                  final k = peers.indexOf(i);
                  final off = peers.length > 1
                      ? (k - (peers.length - 1) / 2) * cell * 0.24
                      : 0.0;
                  cx = (pos.col + 0.5) * cell + off;
                  cy = (pos.row + 0.5) * cell + (peers.length > 2 ? (k.isEven ? -4 : 4) : 0);
                }
                final tokenSz = sq <= 0 ? cell * 0.44 : cell * 0.58;
                return AnimatedPositioned(
                  key: ValueKey('sl_tok_$i'),
                  duration: Duration(milliseconds: reducedMotion ? 100 : 320),
                  curve: Curves.easeOutCubic,
                  left: (cx - tokenSz / 2).clamp(2, boardSide - tokenSz - 2),
                  top: (cy - tokenSz / 2).clamp(2, boardSide - tokenSz - 2),
                  width: tokenSz,
                  height: tokenSz,
                  child: TokenGlyph(
                    color: c.seatColor(i),
                    shape: BaithakColors.seatShape(i),
                    size: tokenSz,
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SnakesBoardPainter extends CustomPainter {
  const _SnakesBoardPainter({required this.colors});

  final BaithakColors colors;

  Offset _centerOf(int sq, double cell) {
    final pos = SnakesLaddersBoard.squareToCell(sq);
    return Offset((pos.col + 0.5) * cell, (pos.row + 0.5) * cell);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 10;

    // 1. Parchment checkerboard cells with serif numbers.
    final linePaint = Paint()
      ..color = colors.woodDark.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    for (var sq = 1; sq <= 100; sq++) {
      final pos = SnakesLaddersBoard.squareToCell(sq);
      final rect = Rect.fromLTWH(pos.col * cell, pos.row * cell, cell, cell);
      final isAlt = (pos.col + pos.row).isOdd;
      Color bg = isAlt ? colors.boardWarm : colors.boardIvory;
      if (sq == 100) bg = colors.ochre.withValues(alpha: 0.34);
      if (sq == 1) bg = colors.sage.withValues(alpha: 0.16);

      canvas.drawRect(rect, Paint()..color = bg);
      canvas.drawRect(rect, linePaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '$sq',
          style: TextStyle(
            fontFamily: BaithakTheme.sansFont,
            fontSize: cell * 0.25,
            fontWeight: sq == 100 || sq == 1 ? FontWeight.w700 : FontWeight.w500,
            color: colors.woodDark.withValues(alpha: sq == 100 || sq == 1 ? 0.92 : 0.68),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(rect.left + 3.5, rect.top + 2.5));
    }

    // 2. Wooden ladders (twin rails + rungs).
    for (final entry in SnakesLaddersBoard.ladders.entries) {
      final a = _centerOf(entry.key, cell);
      final b = _centerOf(entry.value, cell);
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      final len = sqrt(dx * dx + dy * dy);
      if (len < 1) continue;
      final nx = -dy / len * cell * 0.17;
      final ny = dx / len * cell * 0.17;

      // Ground shadow
      final shadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.13)
        ..strokeWidth = cell * 0.08
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          a + Offset(nx + 2, ny + 2), b + Offset(nx + 2, ny + 2), shadowPaint);
      canvas.drawLine(
          a + Offset(-nx + 2, -ny + 2), b + Offset(-nx + 2, -ny + 2), shadowPaint);

      // Rails
      final railPaint = Paint()
        ..color = colors.woodMid
        ..strokeWidth = cell * 0.08
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a + Offset(nx, ny), b + Offset(nx, ny), railPaint);
      canvas.drawLine(a - Offset(nx, ny), b - Offset(nx, ny), railPaint);

      // Rungs
      final rungCount = max(3, (len / (cell * 0.55)).round());
      final rungPaint = Paint()
        ..color = colors.woodDark
        ..strokeWidth = cell * 0.055
        ..strokeCap = StrokeCap.round;
      for (var r = 1; r < rungCount; r++) {
        final t = r / rungCount;
        final mid = Offset(a.dx + dx * t, a.dy + dy * t);
        canvas.drawLine(mid + Offset(nx, ny), mid - Offset(nx, ny), rungPaint);
      }
    }

    // 3. Stylized terracotta & sage snakes (gentle S-curves).
    var sIdx = 0;
    for (final entry in SnakesLaddersBoard.snakes.entries) {
      final head = _centerOf(entry.key, cell);
      final tail = _centerOf(entry.value, cell);
      final dx = tail.dx - head.dx;
      final dy = tail.dy - head.dy;
      final len = sqrt(dx * dx + dy * dy);
      if (len < 1) continue;
      final px = -dy / len;
      final py = dx / len;
      final bend = (sIdx.isEven ? 1 : -1) * min(len * 0.24, cell * 1.1);
      final c1 = Offset(head.dx + dx * 0.30 + px * bend, head.dy + dy * 0.30 + py * bend);
      final c2 = Offset(head.dx + dx * 0.70 - px * bend, head.dy + dy * 0.70 - py * bend);

      final path = Path()
        ..moveTo(head.dx, head.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, tail.dx, tail.dy);

      final bodyColor = sIdx.isEven ? colors.accent : colors.sage;
      // Soft shadow
      canvas.drawPath(
        path.shift(const Offset(1.5, 2)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.22
          ..strokeCap = StrokeCap.round,
      );
      // Main body
      canvas.drawPath(
        path,
        Paint()
          ..color = bodyColor.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.19
          ..strokeCap = StrokeCap.round,
      );
      // Subtle center stripe
      canvas.drawPath(
        path,
        Paint()
          ..color = colors.boardIvory.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.05
          ..strokeCap = StrokeCap.round,
      );
      // Head + eyes
      canvas.drawCircle(head, cell * 0.17, Paint()..color = bodyColor);
      canvas.drawCircle(
        head + Offset(-cell * 0.055, -cell * 0.045),
        cell * 0.036,
        Paint()..color = colors.boardIvory,
      );
      canvas.drawCircle(
        head + Offset(cell * 0.055, -cell * 0.045),
        cell * 0.036,
        Paint()..color = colors.boardIvory,
      );
      sIdx++;
    }
  }

  @override
  bool shouldRepaint(covariant _SnakesBoardPainter old) =>
      old.colors != colors;
}
