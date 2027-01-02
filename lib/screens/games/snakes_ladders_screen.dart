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
  bool _boardFlipped = false; // Turn board 180° for player sitting opposite
  bool _autoTurn = false;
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
    final delay = widget.store.settings.reducedMotion ? 260 : 540;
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
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 48));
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
      if (_autoTurn && next.winnerSeat == null) {
        _boardFlipped = next.currentSeat.isOdd;
      }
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
      _boardFlipped = false;
    });
    _persist();
    _scheduleBotIfNeeded();
  }

  void _openMenu() {
    final s = widget.store.strings;
    final current = _state.seats[_state.currentSeat];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.screen_rotation_alt_rounded),
                  title: Text(s.autoTurnBoard),
                  value: _autoTurn,
                  onChanged: (v) {
                    setSheetState(() => _autoTurn = v);
                    setState(() {
                      _autoTurn = v;
                      if (v) _boardFlipped = _state.currentSeat.isOdd;
                    });
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.rotate_90_degrees_cw_rounded),
                  title: Text(s.turnBoard),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _boardFlipped = !_boardFlipped);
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
            tooltip: s.turnBoard,
            onPressed: () {
              AudioService.instance.hapticSelection();
              setState(() => _boardFlipped = !_boardFlipped);
            },
            icon: Icon(
              Icons.screen_rotation_alt_rounded,
              color: _boardFlipped ? c.accent : c.ink,
            ),
          ),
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
                // Player progress pills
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
                              width: i == _state.currentSeat && !res.isOver
                                  ? 1.8
                                  : 1,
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
                                '${_state.positions[i]}/100',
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

                // Main rotatable detailed Snakes & Ladders board
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: AnimatedRotation(
                          turns: _boardFlipped ? 0.5 : 0.0,
                          duration: Duration(
                            milliseconds:
                                widget.store.settings.reducedMotion ? 80 : 340,
                          ),
                          curve: Curves.easeOutCubic,
                          child: LayoutBuilder(
                            builder: (context, box) {
                              return _SnakesBoardWidget(
                                side: box.maxWidth,
                                positions: _state.positions,
                                flipped: _boardFlipped,
                                reducedMotion:
                                    widget.store.settings.reducedMotion,
                              );
                            },
                          ),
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
    required this.flipped,
    required this.reducedMotion,
  });

  final double side;
  final List<int> positions;
  final bool flipped;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final pad = side * 0.03;
    final boardSide = side - pad * 2;
    final cell = boardSide / 10;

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
        borderRadius: BorderRadius.circular(18),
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
                  // Cleanly spaced start bay along bottom margin below square 1.
                  cx = cell * (0.28 + i * 0.42);
                  cy = boardSide - cell * 0.22;
                } else {
                  final pos = SnakesLaddersBoard.squareToCell(sq);
                  final peers = [
                    for (var j = 0; j < positions.length; j++)
                      if (positions[j] == sq) j,
                  ];
                  final k = peers.indexOf(i);
                  final off = peers.length > 1
                      ? (k - (peers.length - 1) / 2) * cell * 0.24
                      : 0.0;
                  cx = (pos.col + 0.5) * cell + off;
                  cy = (pos.row + 0.5) * cell +
                      (peers.length > 2 ? (k.isEven ? -4 : 4) : 0);
                }
                final tokenSz = sq <= 0 ? cell * 0.46 : cell * 0.64;
                return AnimatedPositioned(
                  key: ValueKey('sl_tok_$i'),
                  duration: Duration(milliseconds: reducedMotion ? 100 : 320),
                  curve: Curves.easeOutCubic,
                  left: (cx - tokenSz / 2).clamp(2, boardSide - tokenSz - 2),
                  top: (cy - tokenSz / 2).clamp(2, boardSide - tokenSz - 2),
                  width: tokenSz,
                  height: tokenSz,
                  child: Transform.rotate(
                    angle: flipped ? pi : 0.0,
                    child: _GlossyBoardToken(
                      color: c.seatColor(i),
                      shape: BaithakColors.seatShape(i),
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

class _GlossyBoardToken extends StatelessWidget {
  const _GlossyBoardToken({required this.color, required this.shape});

  final Color color;
  final TokenShape shape;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GlossyTokenPainter(color: color, shape: shape),
    );
  }
}

class _GlossyTokenPainter extends CustomPainter {
  const _GlossyTokenPainter({required this.color, required this.shape});

  final Color color;
  final TokenShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;
    canvas.drawCircle(
      c + Offset(0, r * 0.14),
      r,
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFFDF9));
    final innerR = r * 0.80;
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            Color.lerp(color, Colors.white, 0.28)!,
            color,
            Color.lerp(color, Colors.black, 0.2)!,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: innerR)),
    );
    // Tiny shape dot
    final p = Paint()..color = Colors.white.withValues(alpha: 0.85);
    final sr = innerR * 0.36;
    switch (shape) {
      case TokenShape.circle:
        canvas.drawCircle(c, sr, p);
      case TokenShape.diamond:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - sr * 1.1)
            ..lineTo(c.dx + sr * 1.1, c.dy)
            ..lineTo(c.dx, c.dy + sr * 1.1)
            ..lineTo(c.dx - sr * 1.1, c.dy)
            ..close(),
          p,
        );
      case TokenShape.triangle:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - sr * 1.1)
            ..lineTo(c.dx + sr, c.dy + sr * 0.85)
            ..lineTo(c.dx - sr, c.dy + sr * 0.85)
            ..close(),
          p,
        );
      case TokenShape.square:
        canvas.drawRect(
            Rect.fromCenter(center: c, width: sr * 1.7, height: sr * 1.7), p);
    }
  }

  @override
  bool shouldRepaint(covariant _GlossyTokenPainter old) =>
      old.color != color || old.shape != shape;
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

    // 1. Ludo King-inspired rich festive heritage 5-tint grid
    final tilePalette = [
      const Color(0xFFFAF4E8), // warm ivory
      const Color(0xFFF3E2C7), // soft saffron cream
      const Color(0xFFE0EBDF), // soft sage mint
      const Color(0xFFF5DDD4), // soft terracotta blush
      const Color(0xFFDDE6EF), // soft slate sky
    ];
    final borderPaint = Paint()
      ..color = colors.woodDark.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (var sq = 1; sq <= 100; sq++) {
      final pos = SnakesLaddersBoard.squareToCell(sq);
      final rect = Rect.fromLTWH(pos.col * cell, pos.row * cell, cell, cell);
      Color bg = tilePalette[(pos.col + pos.row * 2) % tilePalette.length];
      if (sq == 100) bg = const Color(0xFFF2CF7E);
      if (sq == 1) bg = const Color(0xFFD7E8D8);

      canvas.drawRect(rect, Paint()..color = bg);
      // Subtle top bevel for tactile tile depth
      canvas.drawLine(
        rect.topLeft,
        rect.topRight,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1.0,
      );
      canvas.drawRect(rect, borderPaint);

      // Crown emblem inside Square 100
      if (sq == 100) {
        final cc = Offset(rect.center.dx, rect.center.dy + cell * 0.12);
        final cw = cell * 0.48;
        final ch = cell * 0.34;
        final crown = Path()
          ..moveTo(cc.dx - cw / 2, cc.dy + ch / 2)
          ..lineTo(cc.dx - cw / 2, cc.dy - ch / 3)
          ..lineTo(cc.dx - cw / 5, cc.dy)
          ..lineTo(cc.dx, cc.dy - ch / 1.8)
          ..lineTo(cc.dx + cw / 5, cc.dy)
          ..lineTo(cc.dx + cw / 2, cc.dy - ch / 3)
          ..lineTo(cc.dx + cw / 2, cc.dy + ch / 2)
          ..close();
        canvas.drawPath(crown, Paint()..color = const Color(0xFFB87914));
        canvas.drawPath(
          crown,
          Paint()
            ..color = const Color(0xFF6B4206)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }

      // Square numeral badge
      final isSpecial = sq == 1 || sq == 100;
      final tp = TextPainter(
        text: TextSpan(
          text: '$sq',
          style: TextStyle(
            fontFamily: BaithakTheme.sansFont,
            fontSize: cell * (isSpecial ? 0.25 : 0.23),
            fontWeight: isSpecial ? FontWeight.w800 : FontWeight.w600,
            color: colors.woodDark.withValues(alpha: isSpecial ? 0.95 : 0.72),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(rect.left + 3.5, rect.top + 2.5));
    }

    // 2. Detailed wooden ladders with shaded rails, bevel rungs & brass pegs
    for (final entry in SnakesLaddersBoard.ladders.entries) {
      final a = _centerOf(entry.key, cell);
      final b = _centerOf(entry.value, cell);
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      final len = sqrt(dx * dx + dy * dy);
      if (len < 1) continue;
      final nx = -dy / len * cell * 0.19;
      final ny = dx / len * cell * 0.19;

      // Ground drop shadow
      final shadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..strokeWidth = cell * 0.11
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          a + Offset(nx + 2.5, ny + 3), b + Offset(nx + 2.5, ny + 3), shadowPaint);
      canvas.drawLine(
          a + Offset(-nx + 2.5, -ny + 3), b + Offset(-nx + 2.5, -ny + 3), shadowPaint);

      // Rungs first so rails overlap cleanly
      final rungCount = max(3, (len / (cell * 0.48)).round());
      for (var r = 1; r < rungCount; r++) {
        final t = r / rungCount;
        final mid = Offset(a.dx + dx * t, a.dy + dy * t);
        canvas.drawLine(
          mid + Offset(nx, ny),
          mid - Offset(nx, ny),
          Paint()
            ..color = const Color(0xFF7D5328)
            ..strokeWidth = cell * 0.08
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          mid + Offset(nx, ny - 0.6),
          mid - Offset(nx, ny + 0.6),
          Paint()
            ..color = const Color(0xFFD9B27C)
            ..strokeWidth = cell * 0.032
            ..strokeCap = StrokeCap.round,
        );
      }

      // Twin wood-grain rails
      final railOuter = Paint()
        ..color = const Color(0xFF5A3718)
        ..strokeWidth = cell * 0.11
        ..strokeCap = StrokeCap.round;
      final railInner = Paint()
        ..color = const Color(0xFFC28E52)
        ..strokeWidth = cell * 0.055
        ..strokeCap = StrokeCap.round;
      for (final sign in const [-1.0, 1.0]) {
        final p1 = a + Offset(nx * sign, ny * sign);
        final p2 = b + Offset(nx * sign, ny * sign);
        canvas.drawLine(p1, p2, railOuter);
        canvas.drawLine(p1, p2, railInner);
      }
    }

    // 3. Expressive tapered illustrated snakes with scales, eyes & forked tongue
    final snakeStyles = [
      (body: const Color(0xFFB8432A), stripe: const Color(0xFFF2C17D)), // coral-terracotta
      (body: const Color(0xFF396B52), stripe: const Color(0xFFD6E3A1)), // emerald-sage
      (body: const Color(0xFF8C3B5D), stripe: const Color(0xFFF0C6D4)), // heritage plum
      (body: const Color(0xFF475C85), stripe: const Color(0xFFC2D7EE)), // indigo slate
    ];

    var sIdx = 0;
    for (final entry in SnakesLaddersBoard.snakes.entries) {
      final head = _centerOf(entry.key, cell);
      final tail = _centerOf(entry.value, cell);
      final style = snakeStyles[sIdx % snakeStyles.length];
      final dx = tail.dx - head.dx;
      final dy = tail.dy - head.dy;
      final len = sqrt(dx * dx + dy * dy);
      if (len < 1) continue;
      final px = -dy / len;
      final py = dx / len;
      final sideSign = sIdx.isEven ? 1.0 : -1.0;
      final amp = min(len * 0.22, cell * 0.92);

      // Sample smooth tapered snake spine along cubic Bezier
      final c1 = Offset(head.dx + dx * 0.28 + px * amp * sideSign,
          head.dy + dy * 0.28 + py * amp * sideSign);
      final c2 = Offset(head.dx + dx * 0.72 - px * amp * sideSign,
          head.dy + dy * 0.72 - py * amp * sideSign);

      Offset bezier(double t) {
        final u = 1 - t;
        return Offset(
          u * u * u * head.dx +
              3 * u * u * t * c1.dx +
              3 * u * t * t * c2.dx +
              t * t * t * tail.dx,
          u * u * u * head.dy +
              3 * u * u * t * c1.dy +
              3 * u * t * t * c2.dy +
              t * t * t * tail.dy,
        );
      }

      const steps = 28;
      // Soft drop shadow along whole spine
      final fullPath = Path()..moveTo(head.dx, head.dy);
      for (var i = 1; i <= steps; i++) {
        final pt = bezier(i / steps);
        fullPath.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        fullPath.shift(const Offset(2, 3)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.21
          ..strokeCap = StrokeCap.round,
      );

      // Tapered segmented body (thick neck -> pointed tail)
      for (var i = 0; i < steps; i++) {
        final t0 = i / steps;
        final t1 = (i + 1) / steps;
        final p0 = bezier(t0);
        final p1 = bezier(t1);
        final width = cell * (0.25 * (1 - t0 * 0.78));
        canvas.drawLine(
          p0,
          p1,
          Paint()
            ..color = style.body
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
        if (i.isEven && i > 1 && i < steps - 2) {
          canvas.drawCircle(
            p0,
            width * 0.24,
            Paint()..color = style.stripe.withValues(alpha: 0.85),
          );
        }
      }

      // Expressive snake head oriented along tangent toward tail/away
      final neck = bezier(0.08);
      final headAngle = atan2(head.dy - neck.dy, head.dx - neck.dx);
      canvas.save();
      canvas.translate(head.dx, head.dy);
      canvas.rotate(headAngle);

      // Forked red tongue
      final tongue = Path()
        ..moveTo(cell * 0.14, 0)
        ..lineTo(cell * 0.29, 0)
        ..lineTo(cell * 0.36, -cell * 0.06)
        ..moveTo(cell * 0.29, 0)
        ..lineTo(cell * 0.36, cell * 0.06);
      canvas.drawPath(
        tongue,
        Paint()
          ..color = const Color(0xFFD93829)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );

      // Rounded triangular viper/python head
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset.zero, width: cell * 0.38, height: cell * 0.29),
        Paint()..color = style.body,
      );
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset.zero, width: cell * 0.38, height: cell * 0.29),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      // Expressive eyes
      for (final ey in const [-0.075, 0.075]) {
        canvas.drawCircle(
          Offset(cell * 0.05, ey * cell),
          cell * 0.052,
          Paint()..color = const Color(0xFFFFF8E8),
        );
        canvas.drawCircle(
          Offset(cell * 0.065, ey * cell),
          cell * 0.026,
          Paint()..color = const Color(0xFF1A1410),
        );
      }
      canvas.restore();
      sIdx++;
    }
  }

  @override
  bool shouldRepaint(covariant _SnakesBoardPainter old) =>
      old.colors != colors;
}
