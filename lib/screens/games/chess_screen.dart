import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../services/audio_service.dart';
import '../../storage/baithak_store.dart';
import '../../theme/baithak_theme.dart';
import '../../widgets/editorial_widgets.dart';
import '../../widgets/tutorial_sheet.dart';

/// Isolate-friendly top-level workers for Chess AI search (native platforms).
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

class _BoardStylePalette {
  const _BoardStylePalette({
    required this.name,
    required this.light,
    required this.dark,
    required this.frame,
  });

  final String name;
  final Color light;
  final Color dark;
  final Color frame;

  static const presets = [
    _BoardStylePalette(
      name: 'Walnut',
      light: Color(0xFFF3E7CE),
      dark: Color(0xFFA8774E),
      frame: Color(0xFF4F3423),
    ),
    _BoardStylePalette(
      name: 'Classic',
      light: Color(0xFFEEEED2),
      dark: Color(0xFF769656),
      frame: Color(0xFF394A2A),
    ),
    _BoardStylePalette(
      name: 'Slate',
      light: Color(0xFFE7EDF3),
      dark: Color(0xFF6B8199),
      frame: Color(0xFF2E3A47),
    ),
  ];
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
  int _evalCp = 0; // White's perspective centipawns for live Eval Bar
  int? _lastRatingDelta;
  int? _postMatchRating;
  Timer? _clockTimer;
  final _moveTapeController = ScrollController();

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    if (_state.isTwoHumans && _state.rules.flipBoardInPassAndPlay) {
      _flipped = !_state.isWhiteTurn;
    } else if (_state.seats[0].isComputer && !_state.seats[1].isComputer) {
      _flipped = true;
    }
    _evalCp = ChessBot.evaluateWhiteCentipawns(_state.fen);
    _persist();
    _startClockIfNeeded();
    _scheduleBotIfNeeded();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _moveTapeController.dispose();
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

  Future<void> _checkGameOver() async {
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

    // Update personal Elo rating when playing a single computer opponent.
    final humanCount = _state.seats.where((st) => !st.isComputer).length;
    final botSeat = _state.seats.cast<SeatConfig?>().firstWhere(
          (st) => st!.isComputer,
          orElse: () => null,
        );
    if (humanCount == 1 && botSeat != null) {
      final score = res.isDraw ? 0.5 : (humanWon ? 1.0 : 0.0);
      final delta = await widget.store.updateChessRating(
        opponentRating: ChessBot.eloForLevel(botSeat.level),
        score: score,
      );
      if (mounted) {
        setState(() {
          _lastRatingDelta = delta;
          _postMatchRating = widget.store.chessRating;
        });
      }
    }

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
      _evalCp = ChessBot.evaluateWhiteCentipawns(next.fen);
      if (_state.isTwoHumans && _state.rules.flipBoardInPassAndPlay) {
        _flipped = !_state.isWhiteTurn;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_moveTapeController.hasClients) {
        _moveTapeController.animateTo(
          _moveTapeController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });

    _persist();
    _checkGameOver();
    _scheduleBotIfNeeded();
  }

  Future<void> _onSquareTap(String sq) async {
    if (_botThinking || _engine.result(_state).isOver) return;
    if (_state.seats[_state.currentSeat].isComputer) return;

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
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: ctx.bc.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ctx.bc.border),
                  ),
                  padding: const EdgeInsets.all(6),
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
    final next = _engine.undo(_state, plies: plies);
    setState(() {
      _state = next;
      _selectedSquare = null;
      _legalFromSelected = const [];
      _hintMove = null;
      _recordedWin = false;
      _lastRatingDelta = null;
      _evalCp = ChessBot.evaluateWhiteCentipawns(next.fen);
      if (_state.isTwoHumans && _state.rules.flipBoardInPassAndPlay) {
        _flipped = !_state.isWhiteTurn;
      }
    });
    _persist();
  }

  void _cycleBoardStyle() {
    AudioService.instance.hapticSelection();
    final next = (widget.store.settings.chessBoardStyle + 1) %
        _BoardStylePalette.presets.length;
    widget.store
        .updateSettings(widget.store.settings.copyWith(chessBoardStyle: next));
    setState(() {});
  }

  void _restart() {
    _clockTimer?.cancel();
    _recordedWin = false;
    final next = ChessState.initial(seats: _state.seats, rules: _state.rules);
    setState(() {
      _state = next;
      _selectedSquare = null;
      _legalFromSelected = const [];
      _hintMove = null;
      _botThinking = false;
      _lastRatingDelta = null;
      _evalCp = ChessBot.evaluateWhiteCentipawns(next.fen);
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

  void _showMoveHistorySheet() {
    final s = widget.store.strings;
    final moves = _state.moveHistorySan;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.moveList, style: ctx.bt.headlineSmall),
              const SizedBox(height: 12),
              if (moves.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                      child: Text(s.noMovesYet, style: ctx.bt.bodyMedium)),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: (moves.length / 2).ceil(),
                    itemBuilder: (_, i) {
                      final w = moves[i * 2];
                      final b = (i * 2 + 1 < moves.length)
                          ? moves[i * 2 + 1]
                          : '';
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        color: i.isEven ? ctx.bc.surface : Colors.transparent,
                        child: Row(
                          children: [
                            SizedBox(
                                width: 34,
                                child: Text('${i + 1}.',
                                    style: ctx.bt.labelSmall)),
                            Expanded(
                                child: Text(w, style: ctx.bt.titleSmall)),
                            Expanded(
                                child: Text(b, style: ctx.bt.titleSmall)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtClock(int ms) {
    final totalSec = (ms / 1000).ceil().clamp(0, 99999);
    final min = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  String _fmtEval(int cp) {
    if (cp.abs() >= 9000) return cp > 0 ? '+M' : '-M';
    final v = cp / 100.0;
    return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}';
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
    final style = _BoardStylePalette
        .presets[widget.store.settings.chessBoardStyle % _BoardStylePalette.presets.length];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: Text('${s.boardTheme}: ${style.name}'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _cycleBoardStyle();
                },
              ),
              ListTile(
                leading: const Icon(Icons.format_list_numbered_rounded),
                title: Text(s.moveList),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showMoveHistorySheet();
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

  String _ratingForSeat(SeatConfig seat) {
    if (seat.isComputer) return '${ChessBot.eloForLevel(seat.level)}';
    return '${widget.store.chessRating}';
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
    final palette = _BoardStylePalette.presets[
        widget.store.settings.chessBoardStyle %
            _BoardStylePalette.presets.length];

    final topSeatIdx = _flipped ? 0 : 1;
    final bottomSeatIdx = _flipped ? 1 : 0;

    // White advantage normalized 0.05..0.95 for live eval bar
    final whiteShare = (0.5 + (_evalCp.clamp(-900, 900) / 1800.0)).clamp(0.05, 0.95);
    final evalAtTop = _flipped ? whiteShare : (1.0 - whiteShare);

    final outcomeSub = _lastRatingDelta != null && _postMatchRating != null
        ? '${_reasonLabel(res.reason)} · ${s.rating}: $_postMatchRating (${_lastRatingDelta! >= 0 ? '+' : ''}$_lastRatingDelta)'
        : _reasonLabel(res.reason);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(s.gameName(GameId.chess),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            QuietChip(
              icon: Icons.emoji_events_outlined,
              label: '${widget.store.chessRating}',
              color: c.accent,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.boardTheme,
            onPressed: _cycleBoardStyle,
            icon: const Icon(Icons.palette_outlined),
          ),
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
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                // Scrollable live SAN move tape (Chess.com style!)
                SizedBox(
                  height: 30,
                  child: _state.moveHistorySan.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _evalCp.abs() < 20
                                  ? s.evalEqual
                                  : (_evalCp > 0 ? s.evalWhite : s.evalBlack),
                              style: context.bt.labelSmall,
                            ),
                          ),
                        )
                      : GestureDetector(
                          onTap: _showMoveHistorySheet,
                          child: ListView.builder(
                            controller: _moveTapeController,
                            scrollDirection: Axis.horizontal,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: (_state.moveHistorySan.length / 2).ceil(),
                            itemBuilder: (_, i) {
                              final w = _state.moveHistorySan[i * 2];
                              final b = (i * 2 + 1 < _state.moveHistorySan.length)
                                  ? _state.moveHistorySan[i * 2 + 1]
                                  : '';
                              return Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: c.border),
                                ),
                                child: Text(
                                  '${i + 1}. $w${b.isNotEmpty ? ' $b' : ''}',
                                  style: context.bt.labelSmall?.copyWith(
                                    color: c.ink,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),

                // Top player bar with rating & captured piece silhouettes
                _ChessPlayerBar(
                  seat: _state.seats[topSeatIdx],
                  ratingText: _ratingForSeat(_state.seats[topSeatIdx]),
                  isWhite: topSeatIdx == 0,
                  isActive: _state.currentSeat == topSeatIdx && !res.isOver,
                  thinking: _botThinking && _state.currentSeat == topSeatIdx,
                  clock: _state.rules.timeControl.isTimed
                      ? _fmtClock(topSeatIdx == 0
                          ? _state.whiteClockMs
                          : _state.blackClockMs)
                      : null,
                  capturedPieces: topSeatIdx == 0
                      ? captured.whiteCaptured
                      : captured.blackCaptured,
                  materialAdvantage: topSeatIdx == 0
                      ? captured.advantage
                      : -captured.advantage,
                  computerLabel: s.computer,
                  thinkingLabel: s.thinking,
                ),

                // Main board row with live Evaluation Bar
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: AspectRatio(
                        aspectRatio: 1.075,
                        child: Row(
                          children: [
                            // Live Evaluation Bar (Lichess / Chess.com style)
                            Container(
                              width: 22,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF282320),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: c.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                children: [
                                  Column(
                                    children: [
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 350),
                                        curve: Curves.easeOutCubic,
                                        height: 0,
                                      ),
                                      Expanded(
                                        flex: (evalAtTop * 100).round().clamp(5, 95),
                                        child: Container(
                                          color: _flipped
                                              ? const Color(0xFFF6EFE2)
                                              : const Color(0xFF2E2824),
                                        ),
                                      ),
                                      Expanded(
                                        flex: ((1 - evalAtTop) * 100)
                                            .round()
                                            .clamp(5, 95),
                                        child: Container(
                                          color: _flipped
                                              ? const Color(0xFF2E2824)
                                              : const Color(0xFFF6EFE2),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Positioned(
                                    bottom: _evalCp >= 0 ? 4 : null,
                                    top: _evalCp < 0 ? 4 : null,
                                    left: 0,
                                    right: 0,
                                    child: Text(
                                      _fmtEval(_evalCp),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 7.5,
                                        fontWeight: FontWeight.w800,
                                        color: _evalCp >= 0
                                            ? const Color(0xFF26211D)
                                            : const Color(0xFFF6EFE2),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Wooden-framed 8x8 Chess board
                            Expanded(
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: palette.frame,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.22),
                                        blurRadius: 18,
                                        offset: const Offset(0, 7),
                                      ),
                                    ],
                                  ),
                                  padding: const EdgeInsets.all(7),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: GridView.builder(
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 8,
                                      ),
                                      itemCount: 64,
                                      itemBuilder: (context, idx) {
                                        final vr = idx ~/ 8;
                                        final vc = idx % 8;
                                        final rank =
                                            _flipped ? (vr + 1) : (8 - vr);
                                        final fileIdx =
                                            _flipped ? (7 - vc) : vc;
                                        const files = 'abcdefgh';
                                        final sq = '${files[fileIdx]}$rank';
                                        final isLight = (fileIdx + rank).isOdd;

                                        final isSelected =
                                            _selectedSquare == sq;
                                        final isLast =
                                            sq == _state.lastMoveFrom ||
                                                sq == _state.lastMoveTo;
                                        final isHint = _hintMove != null &&
                                            (sq == _hintMove!.from ||
                                                sq == _hintMove!.to);
                                        final isCheckSq = sq == checkKingSq;
                                        final isTarget = _legalFromSelected
                                            .any((m) => m.to == sq);
                                        final piece = pieceMap[sq];

                                        Color bg = isLight
                                            ? palette.light
                                            : palette.dark;
                                        if (isLast) {
                                          bg = Color.lerp(
                                              bg,
                                              const Color(0xFFF6E06B),
                                              0.42)!;
                                        }
                                        if (isSelected) {
                                          bg = Color.lerp(
                                              bg, const Color(0xFF81B64C), 0.55)!;
                                        }
                                        if (isHint) {
                                          bg = Color.lerp(bg, c.slate, 0.50)!;
                                        }
                                        if (isCheckSq) {
                                          bg = Color.lerp(bg, c.danger, 0.65)!;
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
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: isLight
                                                            ? palette.dark
                                                            : palette.light,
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
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: isLight
                                                            ? palette.dark
                                                            : palette.light,
                                                      ),
                                                    ),
                                                  ),
                                                if (piece != null)
                                                  Positioned.fill(
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.all(
                                                              3.0),
                                                      child: CustomPaint(
                                                        painter:
                                                            _ChessPiecePainter(
                                                          type: piece.type,
                                                          isWhite:
                                                              piece.isWhite,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                if (isTarget)
                                                  Center(
                                                    child: piece == null
                                                        ? Container(
                                                            width: 14,
                                                            height: 14,
                                                            decoration:
                                                                BoxDecoration(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                      alpha:
                                                                          0.22),
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                          )
                                                        : Container(
                                                            margin:
                                                                const EdgeInsets
                                                                    .all(2),
                                                            decoration:
                                                                BoxDecoration(
                                                              border:
                                                                  Border.all(
                                                                color: Colors
                                                                    .black
                                                                    .withValues(
                                                                        alpha:
                                                                            0.28),
                                                                width: 3.5,
                                                              ),
                                                              shape: BoxShape
                                                                  .circle,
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
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom player bar
                _ChessPlayerBar(
                  seat: _state.seats[bottomSeatIdx],
                  ratingText: _ratingForSeat(_state.seats[bottomSeatIdx]),
                  isWhite: bottomSeatIdx == 0,
                  isActive: _state.currentSeat == bottomSeatIdx && !res.isOver,
                  thinking: _botThinking && _state.currentSeat == bottomSeatIdx,
                  clock: _state.rules.timeControl.isTimed
                      ? _fmtClock(bottomSeatIdx == 0
                          ? _state.whiteClockMs
                          : _state.blackClockMs)
                      : null,
                  capturedPieces: bottomSeatIdx == 0
                      ? captured.whiteCaptured
                      : captured.blackCaptured,
                  materialAdvantage: bottomSeatIdx == 0
                      ? captured.advantage
                      : -captured.advantage,
                  computerLabel: s.computer,
                  thinkingLabel: s.thinking,
                ),

                // End card or calm control strip
                if (res.isOver)
                  OutcomeCard(
                    title: res.isDraw
                        ? s.draw
                        : '${_state.seats[res.winnerSeat ?? 0].name} ${s.wonMatch}',
                    subtitle: outcomeSub,
                    playAgainLabel: s.playAgain,
                    homeLabel: s.backHome,
                    onPlayAgain: _restart,
                    onHome: () => Navigator.of(context).pop(),
                  )
                else
                  Container(
                    margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                        TextButton.icon(
                          onPressed: _showMoveHistorySheet,
                          icon: const Icon(Icons.format_list_numbered_rounded,
                              size: 18),
                          label: Text(s.moves),
                        ),
                        const Spacer(),
                        if (inCheckNow)
                          QuietChip(
                            label: s.check,
                            color: c.danger,
                            icon: Icons.warning_amber_rounded,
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
    required this.ratingText,
    required this.isWhite,
    required this.isActive,
    required this.thinking,
    required this.clock,
    required this.capturedPieces,
    required this.materialAdvantage,
    required this.computerLabel,
    required this.thinkingLabel,
  });

  final SeatConfig seat;
  final String ratingText;
  final bool isWhite;
  final bool isActive;
  final bool thinking;
  final String? clock;
  final List<String> capturedPieces;
  final int materialAdvantage;
  final String computerLabel;
  final String thinkingLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? c.surfaceElevated : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? c.accent : c.border,
            width: isActive ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isWhite
                    ? const Color(0xFFFAF5EC)
                    : const Color(0xFF28201B),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: c.woodMid, width: 1.2),
              ),
              child: CustomPaint(
                painter: _ChessPiecePainter(
                  type: 'k',
                  isWhite: isWhite,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          seat.name,
                          style: context.bt.titleSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '($ratingText)',
                        style: context.bt.labelSmall?.copyWith(
                          color: c.inkFaint,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (seat.isComputer) ...[
                        const SizedBox(width: 5),
                        Icon(Icons.smart_toy_outlined,
                            size: 12, color: c.inkFaint),
                      ],
                      if (thinking) ...[
                        const SizedBox(width: 6),
                        Text(thinkingLabel, style: context.bt.labelSmall),
                      ],
                    ],
                  ),
                  if (capturedPieces.isNotEmpty || materialAdvantage > 0)
                    SizedBox(
                      height: 15,
                      child: Row(
                        children: [
                          for (final p in capturedPieces.take(8))
                            Padding(
                              padding: const EdgeInsets.only(right: 1),
                              child: SizedBox(
                                width: 13,
                                height: 13,
                                child: CustomPaint(
                                  painter: _ChessPiecePainter(
                                    type: p,
                                    isWhite: !isWhite,
                                  ),
                                ),
                              ),
                            ),
                          if (capturedPieces.length > 8)
                            Text('…', style: context.bt.labelSmall),
                          if (materialAdvantage > 0) ...[
                            const SizedBox(width: 4),
                            Text(
                              '+$materialAdvantage',
                              style: context.bt.labelSmall?.copyWith(
                                color: c.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (clock != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

/// Sculpted Staunton-inspired vector chess pieces with rich shading & character.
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
    final rect = Offset.zero & size;

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isWhite
            ? const [Color(0xFFFFFDF8), Color(0xFFF3EAD8), Color(0xFFDCCDB1)]
            : const [Color(0xFF4F4640), Color(0xFF2B2420), Color(0xFF171311)],
      ).createShader(rect);

    final stroke = Paint()
      ..color = isWhite ? const Color(0xFF3E2D20) : const Color(0xFFDCCBB0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.044).clamp(0.9, 2.0)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final accent = Paint()
      ..color = isWhite
          ? const Color(0xFF3E2D20).withValues(alpha: 0.35)
          : const Color(0xFFDCCBB0).withValues(alpha: 0.38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.032).clamp(0.7, 1.4);

    final shadow = Paint()..color = Colors.black.withValues(alpha: 0.22);

    void drawBody(Path p) {
      canvas.drawPath(p.shift(Offset(0, h * 0.032)), shadow);
      canvas.drawPath(p, fill);
      canvas.drawPath(p, stroke);
    }

    switch (type) {
      case 'p': // Sculpted Pawn with collar ring
        final base = Path()
          ..moveTo(w * 0.22, h * 0.89)
          ..quadraticBezierTo(w * 0.5, h * 0.94, w * 0.78, h * 0.89)
          ..lineTo(w * 0.72, h * 0.76)
          ..quadraticBezierTo(w * 0.60, h * 0.66, w * 0.58, h * 0.49)
          ..lineTo(w * 0.42, h * 0.49)
          ..quadraticBezierTo(w * 0.40, h * 0.66, w * 0.28, h * 0.76)
          ..close();
        drawBody(base);
        // Neck collar
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(w * 0.5, h * 0.48),
                width: w * 0.30,
                height: h * 0.07),
            Radius.circular(w * 0.04),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(w * 0.5, h * 0.48),
                width: w * 0.30,
                height: h * 0.07),
            Radius.circular(w * 0.04),
          ),
          stroke,
        );
        canvas.drawCircle(Offset(w * 0.5, h * 0.30), w * 0.175, fill);
        canvas.drawCircle(Offset(w * 0.5, h * 0.30), w * 0.175, stroke);
        canvas.drawLine(
            Offset(w * 0.30, h * 0.80), Offset(w * 0.70, h * 0.80), accent);

      case 'r': // Detailed Rook with battlements & stone band
        final p = Path()
          ..moveTo(w * 0.18, h * 0.89)
          ..lineTo(w * 0.82, h * 0.89)
          ..lineTo(w * 0.76, h * 0.75)
          ..lineTo(w * 0.70, h * 0.70)
          ..lineTo(w * 0.67, h * 0.37)
          ..lineTo(w * 0.77, h * 0.29)
          ..lineTo(w * 0.77, h * 0.14)
          ..lineTo(w * 0.63, h * 0.14)
          ..lineTo(w * 0.63, h * 0.24)
          ..lineTo(w * 0.55, h * 0.24)
          ..lineTo(w * 0.55, h * 0.14)
          ..lineTo(w * 0.45, h * 0.14)
          ..lineTo(w * 0.45, h * 0.24)
          ..lineTo(w * 0.37, h * 0.24)
          ..lineTo(w * 0.37, h * 0.14)
          ..lineTo(w * 0.23, h * 0.14)
          ..lineTo(w * 0.23, h * 0.29)
          ..lineTo(w * 0.33, h * 0.37)
          ..lineTo(w * 0.30, h * 0.70)
          ..lineTo(w * 0.24, h * 0.75)
          ..close();
        drawBody(p);
        canvas.drawLine(
            Offset(w * 0.34, h * 0.38), Offset(w * 0.66, h * 0.38), accent);
        canvas.drawLine(
            Offset(w * 0.28, h * 0.74), Offset(w * 0.72, h * 0.74), accent);
        canvas.drawRect(
          Rect.fromCenter(
              center: Offset(w * 0.5, h * 0.54),
              width: w * 0.14,
              height: h * 0.14),
          accent,
        );

      case 'n': // Expressive Staunton Knight with ear, mane, eye & muzzle
        final p = Path()
          ..moveTo(w * 0.20, h * 0.89)
          ..lineTo(w * 0.80, h * 0.89)
          ..lineTo(w * 0.76, h * 0.73)
          ..quadraticBezierTo(w * 0.80, h * 0.32, w * 0.58, h * 0.18)
          ..lineTo(w * 0.52, h * 0.09) // pointed ear
          ..lineTo(w * 0.44, h * 0.18)
          ..lineTo(w * 0.35, h * 0.14) // crest tuft
          ..lineTo(w * 0.36, h * 0.24)
          ..quadraticBezierTo(w * 0.20, h * 0.36, w * 0.18, h * 0.47)
          ..quadraticBezierTo(w * 0.20, h * 0.55, w * 0.28, h * 0.54)
          ..lineTo(w * 0.44, h * 0.47)
          ..quadraticBezierTo(w * 0.42, h * 0.63, w * 0.25, h * 0.75)
          ..close();
        drawBody(p);
        // Eye
        canvas.drawCircle(
          Offset(w * 0.41, h * 0.31),
          w * 0.036,
          Paint()
            ..color =
                isWhite ? const Color(0xFF3E2D20) : const Color(0xFFDCCBB0),
        );
        // Nostril
        canvas.drawCircle(
          Offset(w * 0.24, h * 0.46),
          w * 0.022,
          Paint()
            ..color =
                isWhite ? const Color(0xFF3E2D20) : const Color(0xFFDCCBB0),
        );
        // Mane curve accent
        canvas.drawArc(
          Rect.fromLTWH(w * 0.38, h * 0.22, w * 0.30, h * 0.48),
          -0.9,
          1.7,
          false,
          accent,
        );
        canvas.drawLine(
            Offset(w * 0.26, h * 0.80), Offset(w * 0.74, h * 0.80), accent);

      case 'b': // Sculpted Bishop with collar, mitre slit & finial
        final p = Path()
          ..moveTo(w * 0.20, h * 0.89)
          ..quadraticBezierTo(w * 0.5, h * 0.94, w * 0.80, h * 0.89)
          ..lineTo(w * 0.72, h * 0.74)
          ..lineTo(w * 0.63, h * 0.64)
          ..quadraticBezierTo(w * 0.76, h * 0.42, w * 0.50, h * 0.19)
          ..quadraticBezierTo(w * 0.24, h * 0.42, w * 0.37, h * 0.64)
          ..lineTo(w * 0.28, h * 0.74)
          ..close();
        drawBody(p);
        canvas.drawCircle(Offset(w * 0.5, h * 0.13), w * 0.072, fill);
        canvas.drawCircle(Offset(w * 0.5, h * 0.13), w * 0.072, stroke);
        // Mitre slit
        canvas.drawLine(
          Offset(w * 0.45, h * 0.45),
          Offset(w * 0.59, h * 0.34),
          stroke,
        );
        canvas.drawLine(
            Offset(w * 0.36, h * 0.64), Offset(w * 0.64, h * 0.64), accent);
        canvas.drawLine(
            Offset(w * 0.26, h * 0.80), Offset(w * 0.74, h * 0.80), accent);

      case 'q': // Regal Queen with 5-point coronet & jewels
        final p = Path()
          ..moveTo(w * 0.19, h * 0.89)
          ..lineTo(w * 0.81, h * 0.89)
          ..lineTo(w * 0.74, h * 0.70)
          ..lineTo(w * 0.87, h * 0.29)
          ..lineTo(w * 0.68, h * 0.47)
          ..lineTo(w * 0.64, h * 0.21)
          ..lineTo(w * 0.50, h * 0.43)
          ..lineTo(w * 0.36, h * 0.21)
          ..lineTo(w * 0.32, h * 0.47)
          ..lineTo(w * 0.13, h * 0.29)
          ..lineTo(w * 0.26, h * 0.70)
          ..close();
        drawBody(p);
        for (final pt in const [
          (0.13, 0.26),
          (0.36, 0.18),
          (0.50, 0.14),
          (0.64, 0.18),
          (0.87, 0.26),
        ]) {
          canvas.drawCircle(Offset(w * pt.$1, h * pt.$2), w * 0.048, fill);
          canvas.drawCircle(Offset(w * pt.$1, h * pt.$2), w * 0.048, stroke);
        }
        canvas.drawLine(
            Offset(w * 0.28, h * 0.72), Offset(w * 0.72, h * 0.72), accent);
        canvas.drawLine(
            Offset(w * 0.24, h * 0.81), Offset(w * 0.76, h * 0.81), accent);

      case 'k': // Regal King with broad crown, center spine & cross finial
        final p = Path()
          ..moveTo(w * 0.19, h * 0.89)
          ..lineTo(w * 0.81, h * 0.89)
          ..lineTo(w * 0.74, h * 0.70)
          ..quadraticBezierTo(w * 0.84, h * 0.36, w * 0.50, h * 0.32)
          ..quadraticBezierTo(w * 0.16, h * 0.36, w * 0.26, h * 0.70)
          ..close();
        drawBody(p);
        // Center imperial ridge
        canvas.drawLine(
            Offset(w * 0.50, h * 0.33), Offset(w * 0.50, h * 0.69), accent);
        canvas.drawLine(
            Offset(w * 0.28, h * 0.72), Offset(w * 0.72, h * 0.72), accent);
        canvas.drawLine(
            Offset(w * 0.24, h * 0.81), Offset(w * 0.76, h * 0.81), accent);
        // Cross finial
        final cross = Paint()
          ..color = isWhite ? const Color(0xFF3E2D20) : const Color(0xFFDCCBB0)
          ..strokeWidth = (w * 0.068).clamp(1.4, 2.8)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
            Offset(w * 0.50, h * 0.09), Offset(w * 0.50, h * 0.32), cross);
        canvas.drawLine(
            Offset(w * 0.37, h * 0.19), Offset(w * 0.63, h * 0.19), cross);
    }
  }

  @override
  bool shouldRepaint(covariant _ChessPiecePainter old) =>
      old.type != type || old.isWhite != isWhite;
}
