import 'package:chess/chess.dart' as ch;

import 'common.dart';

/// Time control options for Chess (untimed or clock in minutes + increment seconds).
class ChessTimeControl {
  const ChessTimeControl({
    required this.label,
    required this.initialSeconds,
    required this.incrementSeconds,
  });

  final String label;
  final int initialSeconds; // 0 means untimed
  final int incrementSeconds;

  bool get isTimed => initialSeconds > 0;

  static const untimed =
      ChessTimeControl(label: 'Untimed', initialSeconds: 0, incrementSeconds: 0);
  static const blitz3p2 =
      ChessTimeControl(label: '3 + 2', initialSeconds: 180, incrementSeconds: 2);
  static const rapid5 =
      ChessTimeControl(label: '5 + 0', initialSeconds: 300, incrementSeconds: 0);
  static const rapid10 =
      ChessTimeControl(label: '10 + 0', initialSeconds: 600, incrementSeconds: 0);
  static const classical15p10 =
      ChessTimeControl(label: '15 + 10', initialSeconds: 900, incrementSeconds: 10);

  static const List<ChessTimeControl> presets = [
    untimed,
    blitz3p2,
    rapid5,
    rapid10,
    classical15p10,
  ];

  Map<String, dynamic> toJson() => {
        'label': label,
        'initialSeconds': initialSeconds,
        'incrementSeconds': incrementSeconds,
      };

  factory ChessTimeControl.fromJson(Map<String, dynamic> json) =>
      ChessTimeControl(
        label: json['label'] as String? ?? 'Untimed',
        initialSeconds: json['initialSeconds'] as int? ?? 0,
        incrementSeconds: json['incrementSeconds'] as int? ?? 0,
      );
}

/// Rules configuration for a Chess match.
class ChessRules {
  const ChessRules({
    this.timeControl = ChessTimeControl.untimed,
    this.flipBoardInPassAndPlay = true,
  });

  final ChessTimeControl timeControl;
  final bool flipBoardInPassAndPlay;

  Map<String, dynamic> toJson() => {
        'timeControl': timeControl.toJson(),
        'flipBoardInPassAndPlay': flipBoardInPassAndPlay,
      };

  factory ChessRules.fromJson(Map<String, dynamic> json) => ChessRules(
        timeControl: ChessTimeControl.fromJson(
            Map<String, dynamic>.from(json['timeControl'] as Map? ?? const {})),
        flipBoardInPassAndPlay:
            json['flipBoardInPassAndPlay'] as bool? ?? true,
      );
}

/// Chess move represented by UCI squares and optional promotion piece.
class ChessMove {
  const ChessMove({
    required this.from,
    required this.to,
    this.promotion,
    this.san,
  });

  final String from; // e.g. 'e2'
  final String to; // e.g. 'e4'
  final String? promotion; // 'q', 'r', 'b', 'n'
  final String? san;

  String get uci => '$from$to${promotion ?? ''}';

  @override
  bool operator ==(Object other) =>
      other is ChessMove &&
      other.from == from &&
      other.to == to &&
      other.promotion == promotion;

  @override
  int get hashCode => Object.hash(from, to, promotion);

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        if (promotion != null) 'promotion': promotion,
        if (san != null) 'san': san,
      };

  factory ChessMove.fromJson(Map<String, dynamic> json) => ChessMove(
        from: json['from'] as String,
        to: json['to'] as String,
        promotion: json['promotion'] as String?,
        san: json['san'] as String?,
      );

  factory ChessMove.fromUci(String uci) {
    return ChessMove(
      from: uci.substring(0, 2),
      to: uci.substring(2, 4),
      promotion: uci.length > 4 ? uci.substring(4, 5).toLowerCase() : null,
    );
  }
}

/// Snapshot of a piece on the 8x8 board for clean UI rendering.
class ChessPieceView {
  const ChessPieceView({
    required this.square,
    required this.type, // 'p','n','b','r','q','k'
    required this.isWhite,
  });

  final String square;
  final String type;
  final bool isWhite;
}

/// Immutable state for a Chess match.
class ChessState {
  const ChessState({
    required this.seats,
    required this.fen,
    required this.rules,
    required this.moveHistoryUci,
    required this.moveHistorySan,
    required this.fenHistory,
    required this.whiteClockMs,
    required this.blackClockMs,
    this.lastMoveFrom,
    this.lastMoveTo,
    this.timeoutWinnerSeat,
    this.resignedSeat,
  });

  final List<SeatConfig> seats; // [0] = White, [1] = Black
  final String fen;
  final ChessRules rules;
  final List<String> moveHistoryUci;
  final List<String> moveHistorySan;
  final List<String> fenHistory; // Used for instant undo & repetition
  final int whiteClockMs;
  final int blackClockMs;
  final String? lastMoveFrom;
  final String? lastMoveTo;
  final int? timeoutWinnerSeat;
  final int? resignedSeat;

  static const String startFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  int get currentSeat => isWhiteTurn ? 0 : 1;

  bool get isWhiteTurn => fen.split(' ')[1] == 'w';

  bool get isTwoHumans => !seats[0].isComputer && !seats[1].isComputer;

  factory ChessState.initial({
    required List<SeatConfig> seats,
    ChessRules rules = const ChessRules(),
  }) {
    assert(seats.length == 2);
    final initMs = rules.timeControl.initialSeconds * 1000;
    return ChessState(
      seats: List.unmodifiable(seats),
      fen: startFen,
      rules: rules,
      moveHistoryUci: const [],
      moveHistorySan: const [],
      fenHistory: const [],
      whiteClockMs: initMs,
      blackClockMs: initMs,
    );
  }

  ChessState copyWith({
    List<SeatConfig>? seats,
    String? fen,
    ChessRules? rules,
    List<String>? moveHistoryUci,
    List<String>? moveHistorySan,
    List<String>? fenHistory,
    int? whiteClockMs,
    int? blackClockMs,
    String? lastMoveFrom,
    String? lastMoveTo,
    bool clearLastMove = false,
    int? timeoutWinnerSeat,
    int? resignedSeat,
  }) {
    return ChessState(
      seats: seats ?? this.seats,
      fen: fen ?? this.fen,
      rules: rules ?? this.rules,
      moveHistoryUci: moveHistoryUci ?? this.moveHistoryUci,
      moveHistorySan: moveHistorySan ?? this.moveHistorySan,
      fenHistory: fenHistory ?? this.fenHistory,
      whiteClockMs: whiteClockMs ?? this.whiteClockMs,
      blackClockMs: blackClockMs ?? this.blackClockMs,
      lastMoveFrom:
          clearLastMove ? null : (lastMoveFrom ?? this.lastMoveFrom),
      lastMoveTo: clearLastMove ? null : (lastMoveTo ?? this.lastMoveTo),
      timeoutWinnerSeat: timeoutWinnerSeat ?? this.timeoutWinnerSeat,
      resignedSeat: resignedSeat ?? this.resignedSeat,
    );
  }

  Map<String, dynamic> toJson() => {
        'seats': seats.map((s) => s.toJson()).toList(),
        'fen': fen,
        'rules': rules.toJson(),
        'moveHistoryUci': moveHistoryUci,
        'moveHistorySan': moveHistorySan,
        'fenHistory': fenHistory,
        'whiteClockMs': whiteClockMs,
        'blackClockMs': blackClockMs,
        'lastMoveFrom': lastMoveFrom,
        'lastMoveTo': lastMoveTo,
        'timeoutWinnerSeat': timeoutWinnerSeat,
        'resignedSeat': resignedSeat,
      };

  factory ChessState.fromJson(Map<String, dynamic> json) {
    return ChessState(
      seats: (json['seats'] as List)
          .map((e) => SeatConfig.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      fen: json['fen'] as String? ?? startFen,
      rules: ChessRules.fromJson(
          Map<String, dynamic>.from(json['rules'] as Map? ?? const {})),
      moveHistoryUci: (json['moveHistoryUci'] as List? ?? const []).cast<String>(),
      moveHistorySan: (json['moveHistorySan'] as List? ?? const []).cast<String>(),
      fenHistory: (json['fenHistory'] as List? ?? const []).cast<String>(),
      whiteClockMs: json['whiteClockMs'] as int? ?? 0,
      blackClockMs: json['blackClockMs'] as int? ?? 0,
      lastMoveFrom: json['lastMoveFrom'] as String?,
      lastMoveTo: json['lastMoveTo'] as String?,
      timeoutWinnerSeat: json['timeoutWinnerSeat'] as int?,
      resignedSeat: json['resignedSeat'] as int?,
    );
  }
}

/// Pure Dart FIDE Chess engine backed by the permissively licensed `chess` package (BSD/MIT).
class ChessEngine implements GameEngine<ChessState, ChessMove> {
  const ChessEngine();

  ch.Chess _loadBoard(ChessState state) {
    final board = ch.Chess();
    if (state.moveHistoryUci.isNotEmpty) {
      // Replay from start so 3-fold repetition history is 100% accurate.
      for (final uci in state.moveHistoryUci) {
        final m = ChessMove.fromUci(uci);
        board.move({
          'from': m.from,
          'to': m.to,
          if (m.promotion != null) 'promotion': m.promotion,
        });
      }
      if (board.fen == state.fen) return board;
    }
    final fallback = ch.Chess();
    fallback.load(state.fen);
    return fallback;
  }

  /// Parses pieces on the board into a clean map: square ('e4') -> ChessPieceView.
  Map<String, ChessPieceView> pieces(ChessState state) {
    final board = _loadBoard(state);
    final result = <String, ChessPieceView>{};
    const files = 'abcdefgh';
    for (var rank = 1; rank <= 8; rank++) {
      for (var f = 0; f < 8; f++) {
        final sq = '${files[f]}$rank';
        final p = board.get(sq);
        if (p != null) {
          result[sq] = ChessPieceView(
            square: sq,
            type: p.type.name.toLowerCase(),
            isWhite: p.color == ch.Color.WHITE,
          );
        }
      }
    }
    return result;
  }

  /// Returns true if the side to move is currently in check.
  bool inCheck(ChessState state) => _loadBoard(state).in_check;

  /// Returns the square of the current side's king (for highlighting check).
  String? kingSquare(ChessState state, {required bool isWhite}) {
    final all = pieces(state);
    for (final entry in all.entries) {
      if (entry.value.type == 'k' && entry.value.isWhite == isWhite) {
        return entry.key;
      }
    }
    return null;
  }

  /// Material captured by each side for calm scoreboard display.
  ({List<String> whiteCaptured, List<String> blackCaptured, int advantage})
      capturedPieces(ChessState state) {
    const startCounts = {'p': 8, 'n': 2, 'b': 2, 'r': 2, 'q': 1};
    const values = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9};
    final whiteOnBoard = <String, int>{};
    final blackOnBoard = <String, int>{};
    for (final p in pieces(state).values) {
      if (p.type == 'k') continue;
      if (p.isWhite) {
        whiteOnBoard[p.type] = (whiteOnBoard[p.type] ?? 0) + 1;
      } else {
        blackOnBoard[p.type] = (blackOnBoard[p.type] ?? 0) + 1;
      }
    }

    final whiteCaptured = <String>[]; // Black pieces captured by White
    final blackCaptured = <String>[]; // White pieces captured by Black
    int wVal = 0, bVal = 0;

    for (final entry in startCounts.entries) {
      final type = entry.key;
      final missingBlack =
          (entry.value - (blackOnBoard[type] ?? 0)).clamp(0, entry.value);
      final missingWhite =
          (entry.value - (whiteOnBoard[type] ?? 0)).clamp(0, entry.value);
      for (var i = 0; i < missingBlack; i++) {
        whiteCaptured.add(type);
        wVal += values[type]!;
      }
      for (var i = 0; i < missingWhite; i++) {
        blackCaptured.add(type);
        bVal += values[type]!;
      }
    }
    return (
      whiteCaptured: whiteCaptured,
      blackCaptured: blackCaptured,
      advantage: wVal - bVal,
    );
  }

  @override
  List<ChessMove> legalMoves(ChessState state) {
    if (state.timeoutWinnerSeat != null || state.resignedSeat != null) {
      return const [];
    }
    final board = _loadBoard(state);
    final raw = board.moves({'verbose': true});
    final out = <ChessMove>[];
    for (final item in raw) {
      final m = Map<String, dynamic>.from(item as Map);
      out.add(ChessMove(
        from: m['from'] as String,
        to: m['to'] as String,
        promotion: m['promotion'] as String?,
        san: m['san'] as String?,
      ));
    }
    return out;
  }

  /// Legal moves originating from a specific square (e.g. 'e2').
  List<ChessMove> legalMovesFrom(ChessState state, String square) =>
      legalMoves(state).where((m) => m.from == square).toList();

  /// Checks whether moving from [from] to [to] requires a pawn promotion choice.
  bool isPromotionMove(ChessState state, String from, String to) =>
      legalMoves(state)
          .any((m) => m.from == from && m.to == to && m.promotion != null);

  @override
  ChessState apply(ChessState state, ChessMove move) {
    if (state.timeoutWinnerSeat != null || state.resignedSeat != null) {
      return state;
    }
    final board = _loadBoard(state);
    final wasWhite = board.turn == ch.Color.WHITE;
    final ok = board.move({
      'from': move.from,
      'to': move.to,
      if (move.promotion != null) 'promotion': move.promotion,
    });
    if (!ok) return state;

    final histSan = board.getHistory({'verbose': true});
    final sanStr = histSan.isNotEmpty
        ? ((histSan.last as Map)['san'] as String? ?? move.uci)
        : move.uci;

    final incMs = state.rules.timeControl.isTimed
        ? state.rules.timeControl.incrementSeconds * 1000
        : 0;
    final nextWhiteClock =
        wasWhite ? state.whiteClockMs + incMs : state.whiteClockMs;
    final nextBlackClock =
        !wasWhite ? state.blackClockMs + incMs : state.blackClockMs;

    return state.copyWith(
      fen: board.fen,
      moveHistoryUci: List.unmodifiable([...state.moveHistoryUci, move.uci]),
      moveHistorySan: List.unmodifiable([...state.moveHistorySan, sanStr]),
      fenHistory: List.unmodifiable([...state.fenHistory, state.fen]),
      whiteClockMs: nextWhiteClock,
      blackClockMs: nextBlackClock,
      lastMoveFrom: move.from,
      lastMoveTo: move.to,
    );
  }

  /// Undoes 1 ply (pass-and-play) or 2 plies (vs computer, to return to human's turn).
  ChessState undo(ChessState state, {int plies = 1}) {
    if (state.moveHistoryUci.isEmpty) return state;
    final count = plies.clamp(1, state.moveHistoryUci.length);
    final targetLen = state.moveHistoryUci.length - count;
    final newUci = state.moveHistoryUci.sublist(0, targetLen);
    final newSan = state.moveHistorySan.sublist(0, targetLen);
    final newFens = state.fenHistory.sublist(0, targetLen);

    final board = ch.Chess();
    for (final uci in newUci) {
      final m = ChessMove.fromUci(uci);
      board.move({
        'from': m.from,
        'to': m.to,
        if (m.promotion != null) 'promotion': m.promotion,
      });
    }

    final prevMove = newUci.isNotEmpty ? ChessMove.fromUci(newUci.last) : null;
    return state.copyWith(
      fen: board.fen,
      moveHistoryUci: List.unmodifiable(newUci),
      moveHistorySan: List.unmodifiable(newSan),
      fenHistory: List.unmodifiable(newFens),
      lastMoveFrom: prevMove?.from,
      lastMoveTo: prevMove?.to,
      clearLastMove: prevMove == null,
    );
  }

  /// Standard recursive move-count (perft) utility for engine verification tests.
  int perft(String fen, int depth) {
    final board = ch.Chess();
    board.load(fen);
    return _perftNode(board, depth);
  }

  int _perftNode(ch.Chess board, int depth) {
    if (depth == 0) return 1;
    final moves = board.moves({'verbose': true});
    if (depth == 1) return moves.length;
    var nodes = 0;
    for (final m in moves) {
      board.move(m);
      nodes += _perftNode(board, depth - 1);
      board.undo_move();
    }
    return nodes;
  }

  @override
  GameResult result(ChessState state) {
    if (state.resignedSeat != null) {
      return GameResult(
        isOver: true,
        winnerSeat: 1 - state.resignedSeat!,
        reason: 'resignation',
      );
    }
    if (state.timeoutWinnerSeat != null) {
      return GameResult(
        isOver: true,
        winnerSeat: state.timeoutWinnerSeat,
        reason: 'timeout',
      );
    }
    final board = _loadBoard(state);
    if (!board.game_over) return GameResult.ongoing;
    if (board.in_checkmate) {
      final winnerSeat = board.turn == ch.Color.WHITE ? 1 : 0;
      return GameResult(
        isOver: true,
        winnerSeat: winnerSeat,
        reason: 'checkmate',
      );
    }
    String drawReason = 'draw';
    if (board.in_stalemate) {
      drawReason = 'stalemate';
    } else if (board.in_threefold_repetition) {
      drawReason = 'repetition';
    } else if (board.insufficient_material) {
      drawReason = 'insufficient_material';
    } else if (board.half_moves >= 100) {
      drawReason = 'fifty_move_rule';
    }
    return GameResult(isOver: true, isDraw: true, reason: drawReason);
  }
}
