import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../services/audio_service.dart';
import '../../storage/baithak_store.dart';
import '../../theme/baithak_theme.dart';
import '../../widgets/editorial_widgets.dart';
import '../../widgets/tutorial_sheet.dart';

class CarromScreen extends StatefulWidget {
  const CarromScreen({
    super.key,
    required this.store,
    required this.matchId,
    required this.initialState,
  });

  final BaithakStore store;
  final String matchId;
  final CarromState initialState;

  @override
  State<CarromScreen> createState() => _CarromScreenState();
}

class _CarromScreenState extends State<CarromScreen> {
  static const _engine = CarromEngine();
  final _bot = CarromBot();

  late CarromState _state;
  double _baselineT = 0.5;
  bool _animating = false;
  bool _botThinking = false;
  bool _recordedWin = false;
  int _boardTurns = 0; // 0, 1, 2, 3 quarter turns (90° each)
  bool _autoTurn = false;
  List<CarromDisc>? _animBodies;
  Timer? _animTimer;
  Timer? _botTimer;
  String? _notice;

  // Aiming drag gesture state (in unrotated normalized board space)
  bool _aiming = false;
  double _aimAngle = -pi / 2;
  double _aimPower = 0.0;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    _baselineT = _engine.resolveStrikerT(_state, 0.5);
    _aimAngle =
        CarromPhysics.defaultAimAngle(_state.currentSeat, _state.seats.length);
    _persist();
    _scheduleBotIfNeeded();
  }

  @override
  void dispose() {
    _animTimer?.cancel();
    _botTimer?.cancel();
    super.dispose();
  }

  /// Rotates a point around the board center by [turns] * 90° clockwise.
  Offset _toBoardLocal(Offset screenLocal, double side) {
    final cx = side / 2;
    final cy = side / 2;
    final dx = screenLocal.dx - cx;
    final dy = screenLocal.dy - cy;
    // Inverse rotation by -_boardTurns * 90°
    final angle = -_boardTurns * (pi / 2);
    final cosA = cos(angle);
    final sinA = sin(angle);
    return Offset(cx + dx * cosA - dy * sinA, cy + dx * sinA + dy * cosA);
  }

  /// Returns how many clockwise quarter-turns put [seatIdx] at the bottom edge.
  int _turnsForSeatAtBottom(int seatIdx) {
    final count = _state.seats.length;
    if (count == 2) {
      return seatIdx == 0 ? 0 : 2;
    }
    // 4-player baselines: 0=bottom, 1=right, 2=top, 3=left
    switch (seatIdx % 4) {
      case 0:
        return 0;
      case 1:
        return 1;
      case 2:
        return 2;
      default:
        return 3;
    }
  }

  void _persist() {
    if (_engine.result(_state).isOver) return;
    final seat = _state.seats[_state.currentSeat];
    final s = widget.store.strings;
    widget.store.saveMatch(SavedMatch(
      id: widget.matchId,
      game: GameId.carrom,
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
    final winnerLabel = _state.seats.length == 4
        ? '${s.team} ${res.winnerTeam == 0 ? 'A' : 'B'}'
        : _state.seats[res.winnerSeat ?? 0].name;
    final humanWon = _state.seats
        .any((st) => st.team == res.winnerTeam && !st.isComputer);
    widget.store.recordCompletedMatch(
      matchId: widget.matchId,
      game: GameId.carrom,
      seats: _state.seats,
      winnerLabel: winnerLabel,
      humanWon: humanWon,
    );
  }

  void _scheduleBotIfNeeded() {
    _botTimer?.cancel();
    if (_engine.result(_state).isOver || _animating) return;
    final seat = _state.seats[_state.currentSeat];
    if (!seat.isComputer) return;

    setState(() => _botThinking = true);
    _botTimer = Timer(
      Duration(milliseconds: widget.store.settings.reducedMotion ? 320 : 620),
      () async {
        if (!mounted) return;
        final shot = _bot.chooseShot(_state, seat.level);
        if (!mounted) return;
        setState(() {
          _botThinking = false;
          _baselineT = shot.baselineT;
        });
        await Future<void>.delayed(
          Duration(
              milliseconds: widget.store.settings.reducedMotion ? 120 : 280),
        );
        if (!mounted) return;
        _executeShot(shot);
      },
    );
  }

  void _executeShot(CarromShotMove move) {
    if (_animating || _engine.result(_state).isOver) return;
    final (nextState, sim) =
        _engine.applyWithSimulation(_state, move, recordFrames: true);

    AudioService.instance.play(BaithakSound.carromFlick, volume: 0.72);
    AudioService.instance.hapticMedium();

    final prevState = _state;
    _state = nextState;
    _persist();

    final frames = sim.frames;
    final reduced = widget.store.settings.reducedMotion;
    if (frames.isEmpty || reduced) {
      _finishShot(sim, prevState);
      return;
    }

    setState(() {
      _animating = true;
      _aiming = false;
      _aimPower = 0;
      _animBodies = frames.first;
    });

    if (sim.coinCollisions > 0) {
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (mounted) {
          AudioService.instance.play(BaithakSound.carromClack, volume: 0.55);
        }
      });
    }
    if (sim.pocketedKinds.isNotEmpty) {
      Future<void>.delayed(const Duration(milliseconds: 240), () {
        if (mounted) {
          AudioService.instance.play(BaithakSound.carromPocket, volume: 0.7);
          AudioService.instance.hapticLight();
        }
      });
    }

    var idx = 0;
    _animTimer?.cancel();
    _animTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      idx++;
      if (idx >= frames.length) {
        timer.cancel();
        _finishShot(sim, prevState);
      } else {
        setState(() => _animBodies = frames[idx]);
      }
    });
  }

  void _finishShot(CarromSimulationResult sim, CarromState prevState) {
    final s = widget.store.strings;
    final ev = _state.lastEvent;
    String? notice;
    if (ev != null) {
      if (ev.foul) {
        notice = s.foulNotice;
      } else if (ev.coveredQueen) {
        notice = s.queenCovered;
      } else if (ev.returnedQueen) {
        notice = s.queenReturned;
      } else if (_state.queenPendingTeam == _state.currentTeam) {
        notice = s.coverQueenNotice;
      } else if (ev.extraTurn) {
        notice = s.extraTurn;
      }
    }

    setState(() {
      _animating = false;
      _animBodies = null;
      _notice = notice;
      _baselineT = _engine.resolveStrikerT(_state, 0.5);
      _aimAngle = CarromPhysics.defaultAimAngle(
        _state.currentSeat,
        _state.seats.length,
      );
      _aimPower = 0;
      if (_autoTurn && _engine.result(_state).isOver == false) {
        _boardTurns = _turnsForSeatAtBottom(_state.currentSeat);
      }
    });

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

  void _rotateBoard() {
    AudioService.instance.hapticSelection();
    final step = _state.seats.length == 2 ? 2 : 1;
    setState(() => _boardTurns = (_boardTurns + step) % 4);
  }

  void _restart() {
    _animTimer?.cancel();
    _botTimer?.cancel();
    _recordedWin = false;
    setState(() {
      _state = CarromState.initial(seats: _state.seats, rules: _state.rules);
      _animating = false;
      _animBodies = null;
      _botThinking = false;
      _notice = null;
      _baselineT = _engine.resolveStrikerT(_state, 0.5);
      _aimPower = 0;
      _aiming = false;
      _boardTurns = 0;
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
                      if (v) {
                        _boardTurns =
                            _turnsForSeatAtBottom(_state.currentSeat);
                      }
                    });
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.rotate_90_degrees_cw_rounded),
                  title: Text(s.turnBoard),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _rotateBoard();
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
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(s.howToPlay),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    showTutorialSheet(
                      context: context,
                      strings: s,
                      game: GameId.carrom,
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
    final canShoot = !res.isOver && !currentSeat.isComputer && !_animating;

    final whiteLeft = _state.remainingCoins(CarromDiscKind.white);
    final blackLeft = _state.remainingCoins(CarromDiscKind.black);
    final queenLeft = _state.isQueenOnBoard;

    final strikerNorm = CarromPhysics.baselinePoint(
      seatIndex: _state.currentSeat,
      seatCount: _state.seats.length,
      t: _baselineT,
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(s.gameName(GameId.carrom),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            QuietChip(label: s.saved, icon: Icons.check_rounded, color: c.sage),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.turnBoard,
            onPressed: _rotateBoard,
            icon: Icon(
              Icons.rotate_90_degrees_cw_rounded,
              color: _boardTurns != 0 ? c.accent : c.ink,
            ),
          ),
          IconButton(
            tooltip: s.howToPlay,
            onPressed: () => showTutorialSheet(
              context: context,
              strings: s,
              game: GameId.carrom,
            ),
            icon: const Icon(Icons.menu_book_outlined),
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
                // Scoreboard
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ScoreTeamPill(
                          label: _state.seats.length == 4
                              ? '${s.team} A'
                              : _state.seats[0].name,
                          value: _state.rules.mode == CarromMode.classic
                              ? '$whiteLeft ${s.t('left', 'बाक़ी')}'
                              : '${_state.teamScores[0]}',
                          isWhiteCoin: true,
                          active: _state.currentTeam == 0 && !res.isOver,
                          isComputer: _state.seats.length == 2 &&
                              _state.seats[0].isComputer,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: queenLeft
                                    ? c.accent
                                    : (_state.queenPendingTeam != null
                                        ? c.ochre
                                        : c.border),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: c.woodDark, width: 1.2),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(s.queenLabel, style: context.bt.labelSmall),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _ScoreTeamPill(
                          label: _state.seats.length == 4
                              ? '${s.team} B'
                              : _state.seats[1].name,
                          value: _state.rules.mode == CarromMode.classic
                              ? '$blackLeft ${s.t('left', 'बाक़ी')}'
                              : '${_state.teamScores[1]}',
                          isWhiteCoin: false,
                          active: _state.currentTeam == 1 && !res.isOver,
                          isComputer: _state.seats.length == 2 &&
                              _state.seats[1].isComputer,
                        ),
                      ),
                    ],
                  ),
                ),

                // Rotatable Carrom board with accurate inverse-rotated aiming
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final side = box.maxWidth;
                            return GestureDetector(
                              onPanStart: canShoot
                                  ? (details) {
                                      final local = _toBoardLocal(
                                          details.localPosition, side);
                                      final sx = strikerNorm.$1 * side;
                                      final sy = strikerNorm.$2 * side;
                                      final dist = (local - Offset(sx, sy))
                                          .distance;
                                      if (dist <= side * 0.14) {
                                        setState(() {
                                          _aiming = true;
                                          _aimPower = 0.08;
                                        });
                                      }
                                    }
                                  : null,
                              onPanUpdate: canShoot
                                  ? (details) {
                                      if (!_aiming) return;
                                      final local = _toBoardLocal(
                                          details.localPosition, side);
                                      final sx = strikerNorm.$1 * side;
                                      final sy = strikerNorm.$2 * side;
                                      final dx = sx - local.dx;
                                      final dy = sy - local.dy;
                                      final dragDist =
                                          sqrt(dx * dx + dy * dy);
                                      if (dragDist > 4) {
                                        setState(() {
                                          _aimAngle = atan2(dy, dx);
                                          _aimPower = (dragDist / (side * 0.24))
                                              .clamp(0.08, 1.0);
                                        });
                                      }
                                    }
                                  : null,
                              onPanEnd: canShoot
                                  ? (_) {
                                      if (!_aiming) return;
                                      final p = _aimPower;
                                      final a = _aimAngle;
                                      setState(() {
                                        _aiming = false;
                                        _aimPower = 0;
                                      });
                                      if (p >= 0.16) {
                                        _executeShot(CarromShotMove(
                                          baselineT: _baselineT,
                                          angle: a,
                                          power: p,
                                        ));
                                      }
                                    }
                                  : null,
                              child: AnimatedRotation(
                                turns: _boardTurns * 0.25,
                                duration: Duration(
                                  milliseconds: widget
                                          .store.settings.reducedMotion
                                      ? 80
                                      : 320,
                                ),
                                curve: Curves.easeOutCubic,
                                child: CustomPaint(
                                  size: Size.square(side),
                                  painter: _CarromBoardPainter(
                                    colors: c,
                                    discs: _animBodies ?? _state.discs,
                                    showStriker: !_animating && !res.isOver,
                                    strikerX: strikerNorm.$1,
                                    strikerY: strikerNorm.$2,
                                    aiming: _aiming,
                                    aimAngle: _aimAngle,
                                    aimPower: _aimPower,
                                    activeSeat: _state.currentSeat,
                                    seatCount: _state.seats.length,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                // End card or Baseline slider control dock
                if (res.isOver)
                  OutcomeCard(
                    title: _state.seats.length == 4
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
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _notice ??
                                    (_botThinking
                                        ? '${currentSeat.name} · ${s.thinking}'
                                        : (_aiming
                                            ? '${s.power}: ${(_aimPower * 100).round()}%'
                                            : '${currentSeat.name} — ${s.dragStrikerHint}')),
                                style: context.bt.bodySmall?.copyWith(
                                  color: _state.lastEvent?.foul == true &&
                                          _notice == s.foulNotice
                                      ? c.danger
                                      : c.inkMuted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (currentSeat.isComputer)
                              QuietChip(label: s.computer),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.swap_horiz_rounded,
                                size: 18, color: c.inkFaint),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: c.accent,
                                  inactiveTrackColor: c.surfaceMuted,
                                  thumbColor: c.woodDark,
                                  overlayColor:
                                      c.accent.withValues(alpha: 0.14),
                                ),
                                child: Slider(
                                  value: _baselineT,
                                  onChanged: canShoot
                                      ? (v) {
                                          final resolved =
                                              _engine.resolveStrikerT(
                                                  _state, v);
                                          setState(() => _baselineT = resolved);
                                        }
                                      : null,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: s.resetStriker,
                              onPressed: canShoot
                                  ? () => setState(() => _baselineT =
                                      _engine.resolveStrikerT(_state, 0.5))
                                  : null,
                              icon: const Icon(Icons.center_focus_strong_rounded,
                                  size: 20),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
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

class _ScoreTeamPill extends StatelessWidget {
  const _ScoreTeamPill({
    required this.label,
    required this.value,
    required this.isWhiteCoin,
    required this.active,
    required this.isComputer,
  });

  final String label;
  final String value;
  final bool isWhiteCoin;
  final bool active;
  final bool isComputer;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: active ? c.surfaceElevated : c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? c.accent : c.border,
          width: active ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: isWhiteCoin
                  ? const Color(0xFFF6EFE0)
                  : const Color(0xFF28221D),
              shape: BoxShape.circle,
              border: Border.all(color: c.woodMid, width: 1.4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        style: context.bt.labelSmall?.copyWith(color: c.ink),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isComputer) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.smart_toy_outlined,
                          size: 11, color: c.inkFaint),
                    ],
                  ],
                ),
                Text(value, style: context.bt.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CarromBoardPainter extends CustomPainter {
  const _CarromBoardPainter({
    required this.colors,
    required this.discs,
    required this.showStriker,
    required this.strikerX,
    required this.strikerY,
    required this.aiming,
    required this.aimAngle,
    required this.aimPower,
    required this.activeSeat,
    required this.seatCount,
  });

  final BaithakColors colors;
  final List<CarromDisc> discs;
  final bool showStriker;
  final double strikerX;
  final double strikerY;
  final bool aiming;
  final double aimAngle;
  final double aimPower;
  final int activeSeat;
  final int seatCount;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final outerRect = Rect.fromLTWH(0, 0, s, s);

    // Outer polished teak/walnut frame with subtle bevel
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, Radius.circular(s * 0.045)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(colors.woodDark, colors.woodMid, 0.38)!,
            colors.woodDark,
          ],
        ).createShader(outerRect),
    );

    // Inner birch/ivory playing surface
    final inner = Rect.fromLTRB(
      CarromPhysics.boardMin * s,
      CarromPhysics.boardMin * s,
      CarromPhysics.boardMax * s,
      CarromPhysics.boardMax * s,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(inner, Radius.circular(s * 0.025)),
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.78,
          colors: [
            colors.boardIvory,
            Color.lerp(colors.boardIvory, colors.woodLight, 0.42)!,
          ],
        ).createShader(inner),
    );

    final inkLine = Paint()
      ..color = colors.woodDark.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.003;
    final redLine = Paint()
      ..color = colors.accent.withValues(alpha: 0.74)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.0034;

    // Corner pockets with recessed rim
    for (final p in CarromPhysics.pockets) {
      final pt = Offset(p.$1 * s, p.$2 * s);
      final pr = CarromPhysics.pocketRadius * s;
      canvas.drawCircle(
          pt, pr * 1.10, Paint()..color = colors.woodDark.withValues(alpha: 0.36));
      canvas.drawCircle(pt, pr, Paint()..color = const Color(0xFF1A1410));
    }

    // Center mandala rose (extends cleanly beyond 19-coin break rack)
    final center = Offset(0.5 * s, 0.5 * s);
    final mr = s * 0.165;
    canvas.drawCircle(center, mr, inkLine);
    canvas.drawCircle(center, mr * 0.90, redLine);
    canvas.drawCircle(center, mr * 0.72, inkLine);
    canvas.drawCircle(
        center, mr * 0.24, Paint()..color = colors.accent.withValues(alpha: 0.25));
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final petal = Path()
        ..moveTo(center.dx, center.dy)
        ..quadraticBezierTo(
          center.dx + cos(a - 0.18) * mr * 0.68,
          center.dy + sin(a - 0.18) * mr * 0.68,
          center.dx + cos(a) * mr * 0.97,
          center.dy + sin(a) * mr * 0.97,
        )
        ..quadraticBezierTo(
          center.dx + cos(a + 0.18) * mr * 0.68,
          center.dy + sin(a + 0.18) * mr * 0.68,
          center.dx,
          center.dy,
        );
      canvas.drawPath(
        petal,
        Paint()
          ..color = (i.isEven ? colors.accent : colors.woodDark)
              .withValues(alpha: 0.22),
      );
    }

    // Diagonal aiming guide arrows toward the 4 pockets
    for (final p in CarromPhysics.pockets) {
      final dir = Offset(p.$1 - 0.5, p.$2 - 0.5);
      final len = dir.distance;
      final ux = dir.dx / len;
      final uy = dir.dy / len;
      final start = Offset((0.5 + ux * 0.22) * s, (0.5 + uy * 0.22) * s);
      final end = Offset((p.$1 - ux * 0.085) * s, (p.$2 - uy * 0.085) * s);
      canvas.drawLine(start, end, inkLine);
    }

    // 4 baselines with classic red end circles
    void drawBaseline(bool horizontal, double fixedCoord) {
      final a = CarromPhysics.baselineSpanMin * s;
      final b = CarromPhysics.baselineSpanMax * s;
      final f = fixedCoord * s;
      final off = s * 0.022;
      if (horizontal) {
        canvas.drawLine(Offset(a, f - off), Offset(b, f - off), inkLine);
        canvas.drawLine(Offset(a, f + off), Offset(b, f + off), inkLine);
        canvas.drawCircle(Offset(a, f), off,
            Paint()..color = colors.accent.withValues(alpha: 0.85));
        canvas.drawCircle(Offset(b, f), off,
            Paint()..color = colors.accent.withValues(alpha: 0.85));
      } else {
        canvas.drawLine(Offset(f - off, a), Offset(f - off, b), inkLine);
        canvas.drawLine(Offset(f + off, a), Offset(f + off, b), inkLine);
        canvas.drawCircle(Offset(f, a), off,
            Paint()..color = colors.accent.withValues(alpha: 0.85));
        canvas.drawCircle(Offset(f, b), off,
            Paint()..color = colors.accent.withValues(alpha: 0.85));
      }
    }

    drawBaseline(true, 1.0 - CarromPhysics.baselineInset);
    drawBaseline(true, CarromPhysics.baselineInset);
    drawBaseline(false, CarromPhysics.baselineInset);
    drawBaseline(false, 1.0 - CarromPhysics.baselineInset);

    // Highlight active baseline softly
    final p0 = CarromPhysics.baselinePoint(
      seatIndex: activeSeat,
      seatCount: seatCount,
      t: 0,
    );
    final p1 = CarromPhysics.baselinePoint(
      seatIndex: activeSeat,
      seatCount: seatCount,
      t: 1,
    );
    canvas.drawLine(
      Offset(p0.$1 * s, p0.$2 * s),
      Offset(p1.$1 * s, p1.$2 * s),
      Paint()
        ..color = colors.ochre.withValues(alpha: 0.28)
        ..strokeWidth = s * 0.044
        ..strokeCap = StrokeCap.round,
    );

    // Aiming dotted sightline + pull ring when dragging
    if (showStriker && aiming && aimPower >= 0.08) {
      final origin = Offset(strikerX * s, strikerY * s);
      final guideLen = s * (0.14 + aimPower * 0.30);
      final dotPaint = Paint()..color = colors.accent.withValues(alpha: 0.82);
      for (var d = 1; d <= 10; d++) {
        final dist = guideLen * (d / 10);
        canvas.drawCircle(
          Offset(origin.dx + cos(aimAngle) * dist,
              origin.dy + sin(aimAngle) * dist),
          s * (0.0082 - d * 0.00035),
          dotPaint,
        );
      }
      canvas.drawCircle(
        origin,
        CarromPhysics.strikerRadius * s * (1.25 + aimPower * 1.15),
        Paint()
          ..color = colors.accent.withValues(alpha: 0.38 + aimPower * 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    for (final d in discs) {
      if (d.pocketed) continue;
      _paintDisc(canvas, d, s);
    }

    if (showStriker) {
      _paintDisc(
        canvas,
        CarromDisc(
          id: -1,
          kind: CarromDiscKind.striker,
          x: strikerX,
          y: strikerY,
          radius: CarromPhysics.strikerRadius,
          mass: CarromPhysics.strikerMass,
        ),
        s,
      );
    }
  }

  void _paintDisc(Canvas canvas, CarromDisc d, double s) {
    final c = Offset(d.x * s, d.y * s);
    final r = d.radius * s;

    canvas.drawCircle(
      c + Offset(0, r * 0.16),
      r * 0.98,
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    switch (d.kind) {
      case CarromDiscKind.white:
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.25, -0.25),
              colors: const [Color(0xFFFFFDF8), Color(0xFFE0D1B4)],
            ).createShader(Rect.fromCircle(center: c, radius: r)),
        );
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = const Color(0xFF8B6E4E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
        canvas.drawCircle(
          c,
          r * 0.62,
          Paint()
            ..color = const Color(0xFFB39B76)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      case CarromDiscKind.black:
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.3),
              colors: const [Color(0xFF4A4038), Color(0xFF1F1A16)],
            ).createShader(Rect.fromCircle(center: c, radius: r)),
        );
        canvas.drawCircle(
          c,
          r * 0.62,
          Paint()
            ..color = const Color(0xFF7D6E60)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      case CarromDiscKind.queen:
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.28, -0.28),
              colors: [
                const Color(0xFFE06E50),
                colors.accent,
                const Color(0xFF8A2E1A),
              ],
            ).createShader(Rect.fromCircle(center: c, radius: r)),
        );
        canvas.drawCircle(
          c,
          r * 0.6,
          Paint()
            ..color = const Color(0xFFFBE7C6).withValues(alpha: 0.72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        canvas.drawCircle(c, r * 0.19, Paint()..color = const Color(0xFFFBE7C6));
      case CarromDiscKind.striker:
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.25, -0.25),
              colors: [
                const Color(0xFFFFF4DC),
                colors.ochre,
                const Color(0xFF8A5E1B),
              ],
            ).createShader(Rect.fromCircle(center: c, radius: r)),
        );
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = colors.woodDark
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        canvas.drawCircle(
          c,
          r * 0.56,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.78)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        canvas.drawCircle(c, r * 0.18, Paint()..color = colors.accent);
    }
  }

  @override
  bool shouldRepaint(covariant _CarromBoardPainter old) => true;
}
