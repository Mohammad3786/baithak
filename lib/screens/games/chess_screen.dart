import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../services/audio_service.dart';
import '../../storage/baithak_store.dart';
import '../../theme/baithak_theme.dart';
import '../../widgets/editorial_widgets.dart';
import '../../widgets/tutorial_sheet.dart';

/// Isolate-friendly top-level worker for Chess AI search (native platforms).
Map<String, dynamic>? _computeChessMove(Map<String, dynamic> args) {
  final state = ChessState.fromJson(
    Map<String, dynamic>.from(args['state'] as Map),
  );
  final level = BotLevel.fromTier(args['level'] as int);
  final move = ChessBot().chooseMove(state, level);
  return move?.toJson();
}

Map<String, dynamic>? _computeChessHint(Map<String, dynamic> args) {
  final state = ChessState.fromJson(
    Map<String, dynamic>.from(args['state'] as Map),
  );
  final move = ChessBot().suggestHint(state);
  return move?.toJson();
}

class ChessScreen extends StatefulWidget {
  const ChessScreen({
    super.key,
    required this.store,
    required this.matchId,
    required this.initialState,
  });

  final BaithakStore store;
  final String matchId;
  final ChessState initialState;

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  static const _engine = ChessEngine();

  late ChessState _state;
  String? _selectedSquare;
  List<ChessMove> _legalFromSelected = const [];
  ChessMove? _hintMove;
  bool _flipped = false;
  bool _botThinking = false;
  bool _recordedWin = false;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    if (_state.isTwoHumans && _state.rules.flipBoardInPassAndPlay) {
      _flipped = !_state.isWhiteTurn;
    } else if (_state.seats[0].isComputer && !_state.seats[1].isComputer) {
      _flipped = true;
    }
    _persist();
    _startClockIfNeeded();
    _scheduleBotIfNeeded();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  void _startClockIfNeeded() {
    _clockTimer?.cancel();
    if (!_state.rules.timeControl.isTimed) return;
    _clockTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (_engine.result(_state).isOver || _state.moveHistoryUci.isEmpty) return;
      setState(() {
        if (_state.isWhiteTurn) {
          final next = (_state.whiteClockMs - 250).clamp(0, 1 << 30);
          _state = _state.copyWith(
            whiteClockMs: next,
            timeoutWinnerSeat: next == 0 ? 1 : null,
          );
        } else {
          final next = (_state.blackClockMs - 250).clamp(0, 1 << 30);
          _state = _state.copyWith(
            blackClockMs: next,
            timeoutWinnerSeat: next == 0 ? 0 : null,
          );
        }
      });
      _checkGameOver();
    });
  }

  void _persist() {
    if (_engine.result(_state).isOver) return;
    final seat = _state.seats[_state.currentSeat];
    final s = widget.store.strings;
    final moveCount = (_state.moveHistorySan.length / 2).ceil();
    widget.store.saveMatch(SavedMatch(
      id: widget.matchId,
      game: GameId.chess,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      summary: '${s.moves}: $moveCount · ${seat.name}',
      seats: _state.seats,
      stateJson: _state.toJson(),
    ));
  }

  void _checkGameOver() {
    final res = _engine.result(_state);
    if (!res.isOver || _recordedWin) return;
    _recordedWin = true;
    _clockTimer?.cancel();
    AudioService.instance.play(BaithakSound.victory);

    final s = widget.store.strings;
    final winnerSeat = res.winnerSeat;
    final winnerLabel =
        res.isDraw ? s.draw : _state.seats[winnerSeat ?? 0].name;
    final humanWon = !res.isDraw &&
        winnerSeat != null &&
        !_state.seats[winnerSeat].isComputer;

    widget.store.recordCompletedMatch(
      matchId: widget.matchId,
      game: GameId.chess,
      seats: _state.seats,
      winnerLabel: winnerLabel,
      humanWon: humanWon,
      isDraw: res.isDraw,
    );
  }

  void _scheduleBotIfNeeded() {
    if (_engine.result(_state).isOver || _botThinking) return;
    final seat = _state.seats[_state.currentSeat];
    if (!seat.isComputer) return;

    setState(() => _botThinking = true);
    Future<void>.delayed(
      Duration(milliseconds: widget.store.settings.reducedMotion ? 100 : 280),
      () async {
        if (!mounted) return;
        final snap = _state;
        Map<String, dynamic>? moveJson;
        if (kIsWeb) {
          // Safe async fallback on Web (no isolate spawning).
          moveJson = ChessBot().chooseMove(snap, seat.level)?.toJson();
        } else {
          moveJson = await compute(_computeChessMove, {
            'state': snap.toJson(),
            'level': seat.level.tier,
          });
        }
        if (!mounted || _state.fen != snap.fen) {
          if (mounted) setState(() => _botThinking = false);
          return;
        }
        setState(() => _botThinking = false);
        if (moveJson != null) {
          _applyMove(ChessMove.fromJson(moveJson));
        }
      },
    );
  }

  void _applyMove(ChessMove move) {
    final beforePieces = _engine.pieces(_state);
    final isCapture = beforePieces.containsKey(move.to) ||
        (move.san?.contains('x') ?? false);
    final next = _engine.apply(_state, move);
    if (next.fen == _state.fen) return;

    final nowCheck = _engine.inCheck(next);
    if (nowCheck) {
      AudioService.instance.play(BaithakSound.chessCheck, volume: 0.65);
      AudioService.instance.hapticMedium();
    } else if (isCapture) {
      AudioService.instance.play(BaithakSound.chessCapture, volume: 0.72);
      AudioService.instance.hapticMedium();
    } else {
      AudioService.instance.play(BaithakSound.chessMove, volume: 0.68);
      AudioService.instance.hapticLight();
    }

    setState(() {
      _state = next;
      _selectedSquare = null;
      _legalFromSelected = const [];
      _hintMove = null;
      if (_state.isTwoHumans && _state.rules.flipBoardInPassAndPlay) {
        _flipped = !_state.isWhiteTurn;
      }
    });

    _persist();
    _checkGameOver();
    _scheduleBotIfNeeded();
  }

  Future<void> _onSquareTap(String sq) async {
    if (_botThinking || _engine.result(_state).isOver) return;
    if (_state.seats[_state.currentSeat].isComputer) return;

    // Check if tapping a destination for the selected piece.
    final matching = _legalFromSelected.where((m) => m.to == sq).toList();
    if (matching.isNotEmpty) {
      if (matching.length > 1 || matching.first.promotion != null) {
        final piece = await _pickPromotion();
        if (!mounted || piece == null) return;
        final chosen = matching.firstWhere(
          (m) => m.promotion == piece,
          orElse: () => matching.first,
        );
        _applyMove(chosen);
      } else {
        _applyMove(matching.first);
      }
      return;
    }

    // Otherwise select own piece on tapped square.
    final piece = _engine.pieces(_state)[sq];
    if (piece != null && piece.isWhite == _state.isWhiteTurn) {
      AudioService.instance.hapticSelection();
      setState(() {
        _selectedSquare = sq;
        _legalFromSelected = _engine.legalMovesFrom(_state, sq);
      });
    } else {
      setState(() {
        _selectedSquare = null;
        _legalFromSelected = const [];
      });
    }
  }

  Future<String?> _pickPromotion() async {
    final s = widget.store.strings;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.promotePawn),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final p in ['q', 'r', 'b', 'n'])
              InkWell(
                onTap: () => Navigator.of(ctx).pop(p),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: ctx.bc.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ctx.bc.border),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: CustomPaint(
                    painter: _ChessPiecePainter(
                      type: p,
                      isWhite: _state.isWhiteTurn,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestHint() async {
    if (_botThinking || _engine.result(_state).isOver) return;
    if (_state.seats[_state.currentSeat].isComputer) return;
    final snap = _state;
    Map<String, dynamic>? moveJson;
    if (kIsWeb) {
      moveJson = ChessBot().suggestHint(snap)?.toJson();
    } else {
      moveJson = await compute(_computeChessHint, {'state': snap.toJson()});
    }
    if (!mounted || moveJson == null || _state.fen != snap.fen) return;
    AudioService.instance.hapticSelection();
    setState(() => _hintMove = ChessMove.fromJson(moveJson!));
  }

  void _undo() {
    if (_botThinking || _state.moveHistoryUci.isEmpty) return;
    final vsBot = _state.seats.any((s) => s.isComputer);
    final plies = (vsBot && _state.moveHistoryUci.length >= 2) ? 2 : 1;
    setState(() {
      _state = _engine.undo(_state, plies: plies);
      _selectedSquare = null;
      _legalFromSelected = const [];
      _hintMove = null;
      _recordedWin = false;
      if (_state.isTwoHumans && _state.rules.flipBoardInPassAndPlay) {
        _flipped = !_state.isWhiteTurn;
      }
    });
    _persist();
  }

  void _restart() {
    _clockTimer?.cancel();
    _recordedWin = false;
    setState(() {
      _state = ChessState.initial(seats: _state.seats, rules: _state.rules);
      _selectedSquare = null;
      _legalFromSelected = const [];
      _hintMove = null;
      _botThinking = false;
      _flipped = _state.seats[0].isComputer && !_state.seats[1].isComputer;
    });
    _persist();
    _startClockIfNeeded();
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

  String _fmtClock(int ms) {
    final totalSec = (ms / 1000).ceil().clamp(0, 99999);
    final min = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  String _reasonLabel(String reason) {
    final s = widget.store.strings;
    switch (reason) {
      case 'checkmate':
        return s.checkmate;
      case 'stalemate':
        return s.stalemate;
      case 'repetition':
        return s.repetition;
      case 'insufficient_material':
        return s.insufficientMaterial;
      case 'fifty_move_rule':
        return s.fiftyMoveRule;
      case 'timeout':
        return s.timeout;
      case 'resignation':
        return s.resignation;
      default:
        return reason;
    }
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
              if (!_engine.result(_state).isOver)
                ListTile(
                  leading: Icon(Icons.flag_outlined, color: ctx.bc.danger),
                  title: Text(s.resign, style: TextStyle(color: ctx.bc.danger)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() {
                      _state =
                          _state.copyWith(resignedSeat: _state.currentSeat);
                    });
                    _checkGameOver();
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
                    game: GameId.chess,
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
    final pieceMap = _engine.pieces(_state);
    final inCheckNow = !res.isOver && _engine.inCheck(_state);
    final checkKingSq = inCheckNow
        ? _engine.kingSquare(_state, isWhite: _state.isWhiteTurn)
        : null;
    final captured = _engine.capturedPieces(_state);

    final topSeatIdx = _flipped ? 0 : 1;
    final bottomSeatIdx = _flipped ? 1 : 0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(s.gameName(GameId.chess),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            QuietChip(label: s.saved, icon: Icons.check_rounded, color: c.sage),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.flip,
            onPressed: () {
              AudioService.instance.hapticSelection();
              setState(() => _flipped = !_flipped);
            },
            icon: const Icon(Icons.screen_rotation_alt_rounded),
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
                // Top player bar
                _ChessPlayerBar(
                  seat: _state.seats[topSeatIdx],
                  isWhite: topSeatIdx == 0,
                  isActive: _state.currentSeat == topSeatIdx && !res.isOver,
                  thinking: _botThinking && _state.currentSeat == topSeatIdx,
                  clock: _state.rules.timeControl.isTimed
                      ? _fmtClock(topSeatIdx == 0
                          ? _state.whiteClockMs
                          : _state.blackClockMs)
                      : null,
                  capturedCount: (topSeatIdx == 0
                          ? captured.whiteCaptured
                          : captured.blackCaptured)
                      .length,
                  computerLabel: s.computer,
                  thinkingLabel: s.thinking,
                ),

                // Main wooden-framed 8x8 Chess board
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.woodDark,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: GridView.builder(
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 8,
                              ),
                              itemCount: 64,
                              itemBuilder: (context, idx) {
                                final vr = idx ~/ 8;
                                final vc = idx % 8;
                                final rank = _flipped ? (vr + 1) : (8 - vr);
                                final fileIdx = _flipped ? (7 - vc) : vc;
                                const files = 'abcdefgh';
                                final sq = '${files[fileIdx]}$rank';
                                final isLight = (fileIdx + rank).isOdd;

                                final isSelected = _selectedSquare == sq;
                                final isLast = sq == _state.lastMoveFrom ||
                                    sq == _state.lastMoveTo;
                                final isHint = _hintMove != null &&
                                    (sq == _hintMove!.from ||
                                        sq == _hintMove!.to);
                                final isCheckSq = sq == checkKingSq;
                                final isTarget = _legalFromSelected
                                    .any((m) => m.to == sq);
                                final piece = pieceMap[sq];

                                Color bg = isLight
                                    ? c.boardIvory
                                    : Color.lerp(c.woodMid, c.woodLight, 0.25)!;
                                if (isLast) {
                                  bg = Color.lerp(bg, c.ochre, 0.34)!;
                                }
                                if (isSelected) {
                                  bg = Color.lerp(bg, c.sage, 0.45)!;
                                }
                                if (isHint) {
                                  bg = Color.lerp(bg, c.slate, 0.42)!;
                                }
                                if (isCheckSq) {
                                  bg = Color.lerp(bg, c.danger, 0.58)!;
                                }

                                return GestureDetector(
                                  onTap: () => _onSquareTap(sq),
                                  child: Container(
                                    color: bg,
                                    child: Stack(
                                      children: [
                                        if (vc == 0)
                                          Positioned(
                                            top: 2,
                                            left: 3,
                                            child: Text(
                                              '$rank',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w600,
                                                color: isLight
                                                    ? c.woodDark
                                                        .withValues(alpha: 0.55)
                                                    : c.boardIvory
                                                        .withValues(alpha: 0.72),
                                              ),
                                            ),
                                          ),
                                        if (vr == 7)
                                          Positioned(
                                            bottom: 1,
                                            right: 3,
                                            child: Text(
                                              files[fileIdx],
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w600,
                                                color: isLight
                                                    ? c.woodDark
                                                        .withValues(alpha: 0.55)
                                                    : c.boardIvory
                                                        .withValues(alpha: 0.72),
                                              ),
                                            ),
                                          ),
                                        if (piece != null)
                                          Positioned.fill(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.all(4.5),
                                              child: CustomPaint(
                                                painter: _ChessPiecePainter(
                                                  type: piece.type,
                                                  isWhite: piece.isWhite,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (isTarget)
                                          Center(
                                            child: piece == null
                                                ? Container(
                                                    width: 13,
                                                    height: 13,
                                                    decoration: BoxDecoration(
                                                      color: c.ink.withValues(
                                                          alpha: 0.24),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  )
                                                : Container(
                                                    decoration: BoxDecoration(
                                                      border: Border.all(
                                                        color: c.ink.withValues(
                                                            alpha: 0.36),
                                                        width: 3,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom player bar
                _ChessPlayerBar(
                  seat: _state.seats[bottomSeatIdx],
                  isWhite: bottomSeatIdx == 0,
                  isActive: _state.currentSeat == bottomSeatIdx && !res.isOver,
                  thinking: _botThinking && _state.currentSeat == bottomSeatIdx,
                  clock: _state.rules.timeControl.isTimed
                      ? _fmtClock(bottomSeatIdx == 0
                          ? _state.whiteClockMs
                          : _state.blackClockMs)
                      : null,
                  capturedCount: (bottomSeatIdx == 0
                          ? captured.whiteCaptured
                          : captured.blackCaptured)
                      .length,
                  computerLabel: s.computer,
                  thinkingLabel: s.thinking,
                ),

                // End card or calm control strip
                if (res.isOver)
                  OutcomeCard(
                    title: res.isDraw
                        ? s.draw
                        : '${_state.seats[res.winnerSeat ?? 0].name} ${s.wonMatch}',
                    subtitle: _reasonLabel(res.reason),
                    playAgainLabel: s.playAgain,
                    homeLabel: s.backHome,
                    onPlayAgain: _restart,
                    onHome: () => Navigator.of(context).pop(),
                  )
                else
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        TextButton.icon(
                          onPressed:
                              _state.moveHistoryUci.isNotEmpty && !_botThinking
                                  ? _undo
                                  : null,
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: Text(s.undo),
                        ),
                        TextButton.icon(
                          onPressed: !_botThinking &&
                                  !_state.seats[_state.currentSeat].isComputer
                              ? _requestHint
                              : null,
                          icon: const Icon(Icons.lightbulb_outline_rounded,
                              size: 18),
                          label: Text(s.hint),
                        ),
                        const Spacer(),
                        if (inCheckNow)
                          QuietChip(
                            label: s.check,
                            color: c.danger,
                            icon: Icons.warning_amber_rounded,
                          )
                        else
                          Flexible(
                            child: Text(
                              _state.moveHistorySan.isEmpty
                                  ? s.noMovesYet
                                  : _state.moveHistorySan
                                      .sublist(
                                          (_state.moveHistorySan.length - 4)
                                              .clamp(
                                                  0,
                                                  _state.moveHistorySan.length))
                                      .join(' '),
                              style: context.bt.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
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

class _ChessPlayerBar extends StatelessWidget {
  const _ChessPlayerBar({
    required this.seat,
    required this.isWhite,
    required this.isActive,
    required this.thinking,
    required this.clock,
    required this.capturedCount,
    required this.computerLabel,
    required this.thinkingLabel,
  });

  final SeatConfig seat;
  final bool isWhite;
  final bool isActive;
  final bool thinking;
  final String? clock;
  final int capturedCount;
  final String computerLabel;
  final String thinkingLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? c.surfaceElevated : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? c.accent : c.border,
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: isWhite
                    ? const Color(0xFFFAF5EC)
                    : const Color(0xFF28201B),
                shape: BoxShape.circle,
                border: Border.all(color: c.woodMid, width: 1.4),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      seat.name,
                      style: context.bt.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (seat.isComputer) ...[
                    const SizedBox(width: 6),
                    QuietChip(label: computerLabel),
                  ],
                  if (thinking) ...[
                    const SizedBox(width: 8),
                    Text(thinkingLabel, style: context.bt.bodySmall),
                  ],
                ],
              ),
            ),
            if (capturedCount > 0)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text('+$capturedCount', style: context.bt.labelSmall),
              ),
            if (clock != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive ? c.ink : c.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  clock!,
                  style: context.bt.labelMedium?.copyWith(
                    color: isActive ? c.bg : c.inkMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Crisp custom vector Staunton-inspired chess pieces (zero OS glyph variance).
class _ChessPiecePainter extends CustomPainter {
  const _ChessPiecePainter({
    required this.type,
    required this.isWhite,
  });

  final String type;
  final bool isWhite;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = isWhite ? const Color(0xFFFCF8F0) : const Color(0xFF2B231E);
    final stroke = Paint()
      ..color = isWhite ? const Color(0xFF423226) : const Color(0xFFE0D2BD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.048).clamp(1.2, 2.2)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final shadow = Paint()..color = Colors.black.withValues(alpha: 0.16);
    void drawBody(Path p) {
      canvas.drawPath(p.shift(Offset(0, h * 0.03)), shadow);
      canvas.drawPath(p, fill);
      canvas.drawPath(p, stroke);
    }

    switch (type) {
      case 'p': // Pawn
        final base = Path()
          ..moveTo(w * 0.24, h * 0.88)
          ..lineTo(w * 0.76, h * 0.88)
          ..lineTo(w * 0.66, h * 0.72)
          ..lineTo(w * 0.58, h * 0.48)
          ..lineTo(w * 0.42, h * 0.48)
          ..lineTo(w * 0.34, h * 0.72)
          ..close();
        drawBody(base);
        canvas.drawCircle(Offset(w * 0.5, h * 0.32), w * 0.17, fill);
        canvas.drawCircle(Offset(w * 0.5, h * 0.32), w * 0.17, stroke);

      case 'r': // Rook
        final p = Path()
          ..moveTo(w * 0.20, h * 0.88)
          ..lineTo(w * 0.80, h * 0.88)
          ..lineTo(w * 0.72, h * 0.74)
          ..lineTo(w * 0.68, h * 0.38)
          ..lineTo(w * 0.76, h * 0.30)
          ..lineTo(w * 0.76, h * 0.16)
          ..lineTo(w * 0.63, h * 0.16)
          ..lineTo(w * 0.63, h * 0.25)
          ..lineTo(w * 0.55, h * 0.25)
          ..lineTo(w * 0.55, h * 0.16)
          ..lineTo(w * 0.45, h * 0.16)
          ..lineTo(w * 0.45, h * 0.25)
          ..lineTo(w * 0.37, h * 0.25)
          ..lineTo(w * 0.37, h * 0.16)
          ..lineTo(w * 0.24, h * 0.16)
          ..lineTo(w * 0.24, h * 0.30)
          ..lineTo(w * 0.32, h * 0.38)
          ..lineTo(w * 0.28, h * 0.74)
          ..close();
        drawBody(p);

      case 'n': // Knight
        final p = Path()
          ..moveTo(w * 0.22, h * 0.88)
          ..lineTo(w * 0.80, h * 0.88)
          ..lineTo(w * 0.74, h * 0.68)
          ..quadraticBezierTo(w * 0.78, h * 0.34, w * 0.58, h * 0.20)
          ..lineTo(w * 0.50, h * 0.10)
          ..lineTo(w * 0.42, h * 0.22)
          ..lineTo(w * 0.22, h * 0.42)
          ..lineTo(w * 0.27, h * 0.53)
          ..lineTo(w * 0.44, h * 0.46)
          ..quadraticBezierTo(w * 0.36, h * 0.66, w * 0.22, h * 0.88)
          ..close();
        drawBody(p);
        canvas.drawCircle(
          Offset(w * 0.43, h * 0.32),
          w * 0.04,
          Paint()
            ..color =
                isWhite ? const Color(0xFF423226) : const Color(0xFFE0D2BD),
        );

      case 'b': // Bishop
        final p = Path()
          ..moveTo(w * 0.22, h * 0.88)
          ..lineTo(w * 0.78, h * 0.88)
          ..lineTo(w * 0.66, h * 0.72)
          ..quadraticBezierTo(w * 0.74, h * 0.44, w * 0.50, h * 0.20)
          ..quadraticBezierTo(w * 0.26, h * 0.44, w * 0.34, h * 0.72)
          ..close();
        drawBody(p);
        canvas.drawCircle(Offset(w * 0.5, h * 0.16), w * 0.075, fill);
        canvas.drawCircle(Offset(w * 0.5, h * 0.16), w * 0.075, stroke);
        // Diagonal mitre slit
        canvas.drawLine(
          Offset(w * 0.44, h * 0.46),
          Offset(w * 0.58, h * 0.36),
          stroke,
        );

      case 'q': // Queen
        final p = Path()
          ..moveTo(w * 0.20, h * 0.88)
          ..lineTo(w * 0.80, h * 0.88)
          ..lineTo(w * 0.74, h * 0.68)
          ..lineTo(w * 0.84, h * 0.30)
          ..lineTo(w * 0.64, h * 0.46)
          ..lineTo(w * 0.50, h * 0.20)
          ..lineTo(w * 0.36, h * 0.46)
          ..lineTo(w * 0.16, h * 0.30)
          ..lineTo(w * 0.26, h * 0.68)
          ..close();
        drawBody(p);
        for (final pt in const [(0.16, 0.26), (0.50, 0.16), (0.84, 0.26)]) {
          canvas.drawCircle(Offset(w * pt.$1, h * pt.$2), w * 0.06, fill);
          canvas.drawCircle(Offset(w * pt.$1, h * pt.$2), w * 0.06, stroke);
        }

      case 'k': // King
        final p = Path()
          ..moveTo(w * 0.20, h * 0.88)
          ..lineTo(w * 0.80, h * 0.88)
          ..lineTo(w * 0.72, h * 0.68)
          ..quadraticBezierTo(w * 0.80, h * 0.38, w * 0.50, h * 0.32)
          ..quadraticBezierTo(w * 0.20, h * 0.38, w * 0.28, h * 0.68)
          ..close();
        drawBody(p);
        // Cross finial
        canvas.drawLine(
          Offset(w * 0.50, h * 0.10),
          Offset(w * 0.50, h * 0.32),
          stroke..strokeWidth = (w * 0.065).clamp(1.6, 2.8),
        );
        canvas.drawLine(
          Offset(w * 0.38, h * 0.20),
          Offset(w * 0.62, h * 0.20),
          stroke..strokeWidth = (w * 0.065).clamp(1.6, 2.8),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _ChessPiecePainter old) =>
      old.type != type || old.isWhite != isWhite;
}
