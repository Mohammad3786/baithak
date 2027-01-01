import 'common.dart';

/// Rules configuration for Snakes & Ladders.
class SnakesLaddersRules {
  const SnakesLaddersRules({
    this.extraTurnOnSix = false,
  });

  final bool extraTurnOnSix;

  Map<String, dynamic> toJson() => {
        'extraTurnOnSix': extraTurnOnSix,
      };

  factory SnakesLaddersRules.fromJson(Map<String, dynamic> json) {
    return SnakesLaddersRules(
      extraTurnOnSix: json['extraTurnOnSix'] as bool? ?? false,
    );
  }
}

/// Classic fixed jump table: ladders go up, snakes go down.
/// Carefully balanced for brisk, joyful family matches without deadlocks.
class SnakesLaddersBoard {
  const SnakesLaddersBoard._();

  static const int size = 100;

  static const Map<int, int> ladders = {
    4: 14,
    9: 31,
    20: 38,
    28: 84,
    40: 59,
    51: 67,
    63: 81,
    71: 91,
  };

  static const Map<int, int> snakes = {
    17: 7,
    54: 34,
    62: 19,
    64: 60,
    87: 24,
    93: 73,
    95: 75,
    99: 78,
  };

  static int resolveJump(int square) =>
      ladders[square] ?? snakes[square] ?? square;

  /// Converts 1..100 square into board (col, row) where row 0 is top (91..100)
  /// and row 9 is bottom (1..10), following boustrophedon (zig-zag) order.
  static ({int col, int row}) squareToCell(int square) {
    final idx = (square - 1).clamp(0, 99);
    final bottomRow = idx ~/ 10; // 0 = bottom, 9 = top
    final offset = idx % 10;
    final col = bottomRow.isEven ? offset : 9 - offset;
    final row = 9 - bottomRow;
    return (col: col, row: row);
  }
}

/// Represents a move in Snakes & Ladders (rolling the die).
class SnakesLaddersMove {
  const SnakesLaddersMove({required this.dieValue});
  final int dieValue;

  Map<String, dynamic> toJson() => {'dieValue': dieValue};
  factory SnakesLaddersMove.fromJson(Map<String, dynamic> json) =>
      SnakesLaddersMove(dieValue: json['dieValue'] as int);
}

/// Outcome metadata from the most recent move for smooth animations.
class SnakesLaddersLastEvent {
  const SnakesLaddersLastEvent({
    required this.seatIndex,
    required this.dieValue,
    required this.fromSquare,
    required this.landedSquare,
    required this.finalSquare,
    required this.overshot,
    required this.climbedLadder,
    required this.bittenBySnake,
    required this.extraTurn,
  });

  final int seatIndex;
  final int dieValue;
  final int fromSquare;
  final int landedSquare;
  final int finalSquare;
  final bool overshot;
  final bool climbedLadder;
  final bool bittenBySnake;
  final bool extraTurn;

  Map<String, dynamic> toJson() => {
        'seatIndex': seatIndex,
        'dieValue': dieValue,
        'fromSquare': fromSquare,
        'landedSquare': landedSquare,
        'finalSquare': finalSquare,
        'overshot': overshot,
        'climbedLadder': climbedLadder,
        'bittenBySnake': bittenBySnake,
        'extraTurn': extraTurn,
      };

  factory SnakesLaddersLastEvent.fromJson(Map<String, dynamic> json) =>
      SnakesLaddersLastEvent(
        seatIndex: json['seatIndex'] as int,
        dieValue: json['dieValue'] as int,
        fromSquare: json['fromSquare'] as int,
        landedSquare: json['landedSquare'] as int,
        finalSquare: json['finalSquare'] as int,
        overshot: json['overshot'] as bool? ?? false,
        climbedLadder: json['climbedLadder'] as bool? ?? false,
        bittenBySnake: json['bittenBySnake'] as bool? ?? false,
        extraTurn: json['extraTurn'] as bool? ?? false,
      );
}

/// Immutable state for Snakes & Ladders.
class SnakesLaddersState {
  const SnakesLaddersState({
    required this.seats,
    required this.positions,
    required this.currentSeat,
    required this.turnNumber,
    required this.rules,
    required this.diceHistory,
    this.pendingRoll,
    this.lastEvent,
    this.winnerSeat,
  });

  final List<SeatConfig> seats;
  final List<int> positions; // 0 = off board, 1..100 = square
  final int currentSeat;
  final int turnNumber;
  final SnakesLaddersRules rules;
  final List<DiceRollRecord> diceHistory;
  final int? pendingRoll;
  final SnakesLaddersLastEvent? lastEvent;
  final int? winnerSeat;

  factory SnakesLaddersState.initial({
    required List<SeatConfig> seats,
    SnakesLaddersRules rules = const SnakesLaddersRules(),
  }) {
    assert(seats.length >= 2 && seats.length <= 4);
    return SnakesLaddersState(
      seats: List.unmodifiable(seats),
      positions: List.unmodifiable(List.filled(seats.length, 0)),
      currentSeat: 0,
      turnNumber: 1,
      rules: rules,
      diceHistory: const [],
    );
  }

  SnakesLaddersState copyWith({
    List<SeatConfig>? seats,
    List<int>? positions,
    int? currentSeat,
    int? turnNumber,
    SnakesLaddersRules? rules,
    List<DiceRollRecord>? diceHistory,
    int? pendingRoll,
    bool clearPendingRoll = false,
    SnakesLaddersLastEvent? lastEvent,
    int? winnerSeat,
  }) {
    return SnakesLaddersState(
      seats: seats ?? this.seats,
      positions: positions ?? this.positions,
      currentSeat: currentSeat ?? this.currentSeat,
      turnNumber: turnNumber ?? this.turnNumber,
      rules: rules ?? this.rules,
      diceHistory: diceHistory ?? this.diceHistory,
      pendingRoll: clearPendingRoll ? null : (pendingRoll ?? this.pendingRoll),
      lastEvent: lastEvent ?? this.lastEvent,
      winnerSeat: winnerSeat ?? this.winnerSeat,
    );
  }

  Map<String, dynamic> toJson() => {
        'seats': seats.map((s) => s.toJson()).toList(),
        'positions': positions,
        'currentSeat': currentSeat,
        'turnNumber': turnNumber,
        'rules': rules.toJson(),
        'diceHistory': diceHistory.map((d) => d.toJson()).toList(),
        'pendingRoll': pendingRoll,
        'lastEvent': lastEvent?.toJson(),
        'winnerSeat': winnerSeat,
      };

  factory SnakesLaddersState.fromJson(Map<String, dynamic> json) {
    return SnakesLaddersState(
      seats: (json['seats'] as List)
          .map((e) => SeatConfig.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      positions: (json['positions'] as List).cast<int>(),
      currentSeat: json['currentSeat'] as int,
      turnNumber: json['turnNumber'] as int,
      rules: SnakesLaddersRules.fromJson(
          Map<String, dynamic>.from(json['rules'] as Map? ?? const {})),
      diceHistory: (json['diceHistory'] as List? ?? const [])
          .map((e) =>
              DiceRollRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      pendingRoll: json['pendingRoll'] as int?,
      lastEvent: json['lastEvent'] != null
          ? SnakesLaddersLastEvent.fromJson(
              Map<String, dynamic>.from(json['lastEvent'] as Map))
          : null,
      winnerSeat: json['winnerSeat'] as int?,
    );
  }
}

/// Pure Dart Snakes & Ladders game engine.
class SnakesLaddersEngine
    implements GameEngine<SnakesLaddersState, SnakesLaddersMove> {
  const SnakesLaddersEngine();

  @override
  List<SnakesLaddersMove> legalMoves(SnakesLaddersState state) {
    if (state.winnerSeat != null) return const [];
    final roll = state.pendingRoll;
    if (roll == null) return const [];
    return [SnakesLaddersMove(dieValue: roll)];
  }

  /// Stores a rolled die value before displaying or applying it so reopening
  /// the app cannot alter the roll.
  SnakesLaddersState recordRoll(SnakesLaddersState state, int value) {
    assert(value >= 1 && value <= 6);
    if (state.winnerSeat != null || state.pendingRoll != null) return state;
    final seat = state.seats[state.currentSeat];
    final record = DiceRollRecord(
      turnNumber: state.turnNumber,
      seatIndex: seat.index,
      playerName: seat.name,
      isComputer: seat.isComputer,
      value: value,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
    return state.copyWith(
      pendingRoll: value,
      diceHistory: List.unmodifiable([...state.diceHistory, record]),
    );
  }

  @override
  SnakesLaddersState apply(
      SnakesLaddersState state, SnakesLaddersMove move) {
    if (state.winnerSeat != null) return state;
    final die = move.dieValue;
    final from = state.positions[state.currentSeat];
    final candidate = from + die;

    // Exact roll required to finish on square 100.
    final overshot = candidate > SnakesLaddersBoard.size;
    final landed = overshot ? from : candidate;
    final jumped = overshot ? landed : SnakesLaddersBoard.resolveJump(landed);
    final climbed = jumped > landed;
    final bitten = jumped < landed;

    final nextPositions = List<int>.from(state.positions);
    nextPositions[state.currentSeat] = jumped;

    // Update note on the last dice record if a jump/overshoot happened.
    final history = List<DiceRollRecord>.from(state.diceHistory);
    if (history.isNotEmpty) {
      final last = history.last;
      if (last.seatIndex == state.seats[state.currentSeat].index &&
          last.value == die) {
        String? note;
        if (jumped == SnakesLaddersBoard.size) {
          note = 'finish';
        } else if (climbed) {
          note = 'ladder:$landed->$jumped';
        } else if (bitten) {
          note = 'snake:$landed->$jumped';
        } else if (overshot) {
          note = 'exact_needed';
        }
        if (note != null) {
          history[history.length - 1] = DiceRollRecord(
            turnNumber: last.turnNumber,
            seatIndex: last.seatIndex,
            playerName: last.playerName,
            isComputer: last.isComputer,
            value: last.value,
            timestampMs: last.timestampMs,
            note: note,
          );
        }
      }
    }

    final won = jumped == SnakesLaddersBoard.size;
    final extraTurn = !won && state.rules.extraTurnOnSix && die == 6;
    final nextSeat =
        (won || extraTurn) ? state.currentSeat : (state.currentSeat + 1) % state.seats.length;

    return state.copyWith(
      positions: List.unmodifiable(nextPositions),
      currentSeat: nextSeat,
      turnNumber: extraTurn ? state.turnNumber : state.turnNumber + 1,
      diceHistory: List.unmodifiable(history),
      clearPendingRoll: true,
      winnerSeat: won ? state.currentSeat : null,
      lastEvent: SnakesLaddersLastEvent(
        seatIndex: state.currentSeat,
        dieValue: die,
        fromSquare: from,
        landedSquare: landed,
        finalSquare: jumped,
        overshot: overshot,
        climbedLadder: climbed,
        bittenBySnake: bitten,
        extraTurn: extraTurn,
      ),
    );
  }

  @override
  GameResult result(SnakesLaddersState state) {
    if (state.winnerSeat == null) return GameResult.ongoing;
    return GameResult(
      isOver: true,
      winnerSeat: state.winnerSeat,
      reason: 'reached_100',
    );
  }
}
