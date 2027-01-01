import 'common.dart';

/// Ludo rule variants and house rules toggled before a match.
class LudoRules {
  const LudoRules({
    this.isQuickMode = false,
    this.teamMode = false,
    this.threeSixesForfeit = true,
    this.safeStarsEnabled = true,
    this.requireSixToExit = true,
  });

  /// Quick mode uses 2 tokens per player (and starts 1 token out on the start
  /// square) for lively 5-minute matches.
  final bool isQuickMode;
  final bool teamMode; // 2 v 2 partnership mode (requires 4 seats)
  final bool threeSixesForfeit;
  final bool safeStarsEnabled;
  final bool requireSixToExit;

  int get tokensPerPlayer => isQuickMode ? 2 : 4;

  Map<String, dynamic> toJson() => {
        'isQuickMode': isQuickMode,
        'teamMode': teamMode,
        'threeSixesForfeit': threeSixesForfeit,
        'safeStarsEnabled': safeStarsEnabled,
        'requireSixToExit': requireSixToExit,
      };

  factory LudoRules.fromJson(Map<String, dynamic> json) {
    return LudoRules(
      isQuickMode: json['isQuickMode'] as bool? ?? false,
      teamMode: json['teamMode'] as bool? ?? false,
      threeSixesForfeit: json['threeSixesForfeit'] as bool? ?? true,
      safeStarsEnabled: json['safeStarsEnabled'] as bool? ?? true,
      requireSixToExit: json['requireSixToExit'] as bool? ?? true,
    );
  }
}

/// Geometry helper for the standard 15x15 Ludo board.
/// Seat color indices map clockwise starting bottom-left:
/// - color 0 (Terracotta / Red): bottom-left, start ring index 0
/// - color 1 (Sage / Green): top-left, start ring index 13
/// - color 2 (Ochre / Yellow): top-right, start ring index 26
/// - color 3 (Slate Blue): bottom-right, start ring index 39
class LudoBoard {
  const LudoBoard._();

  static const int mainTrackLength = 52;
  static const int homeLaneStart = 51; // progress 0..50 on main ring, 51..55 home lane, 56 finished
  static const int finishProgress = 56;

  /// Starting ring square index for each of the 4 colors (0..3).
  static const List<int> startRingIndices = [0, 13, 26, 39];

  /// Classic 8 safe squares on the 52-square main ring:
  /// 4 colored starts + 4 star squares (8 squares after each start).
  static const Set<int> safeRingIndices = {0, 8, 13, 21, 26, 34, 39, 47};

  static bool isSafeRingIndex(int ringIndex, {bool starsEnabled = true}) {
    if (!starsEnabled) return startRingIndices.contains(ringIndex);
    return safeRingIndices.contains(ringIndex);
  }

  /// For a 2-player game, seat opposite corners (0 & 2) for balanced play.
  static List<int> colorsForPlayerCount(int count) {
    if (count == 2) return const [0, 2];
    if (count == 3) return const [0, 1, 2];
    return const [0, 1, 2, 3];
  }

  /// Converts a token progress (-1 = base, 0..50 = ring, 51..55 = home stretch, 56 = home)
  /// to a global ring index (0..51), or null if not on the shared ring.
  static int? toRingIndex(int colorIndex, int progress) {
    if (progress < 0 || progress > 50) return null;
    return (startRingIndices[colorIndex] + progress) % mainTrackLength;
  }

  /// Exact 52-square clockwise outer track coordinates on the 15x15 grid.
  /// (col, row) where (0,0) is top-left and (14,14) is bottom-right.
  static const List<(int, int)> mainTrackCells = [
    // Color 0 start -> going UP left-bottom column (index 0..4)
    (6, 13), (6, 12), (6, 11), (6, 10), (6, 9),
    // Turn LEFT along bottom of left arm (index 5..10)
    (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8),
    // UP middle left edge (index 11)
    (0, 7),
    // Turn RIGHT along top of left arm (index 12..17)
    (0, 6), (1, 6), (2, 6), (3, 6), (4, 6), (5, 6),
    // Wait: color 1 start at (1,6) is index 13!
    // Turn UP left edge of top arm (index 18..23)
    (6, 5), (6, 4), (6, 3), (6, 2), (6, 1), (6, 0),
    // RIGHT middle top edge (index 24)
    (7, 0),
    // Turn DOWN right edge of top arm (index 25..30)
    (8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (8, 5),
    // Color 2 start at (8,1) is index 26!
    // Turn RIGHT along top of right arm (index 31..36)
    (9, 6), (10, 6), (11, 6), (12, 6), (13, 6), (14, 6),
    // DOWN middle right edge (index 37)
    (14, 7),
    // Turn LEFT along bottom of right arm (index 38..43)
    (14, 8), (13, 8), (12, 8), (11, 8), (10, 8), (9, 8),
    // Color 3 start at (13,8) is index 39!
    // Turn DOWN right edge of bottom arm (index 44..49)
    (8, 9), (8, 10), (8, 11), (8, 12), (8, 13), (8, 14),
    // LEFT middle bottom edge (index 50)
    (7, 14),
    // Index 51: corner before color 0 start
    (6, 14),
  ];

  /// 5-cell colored home stretch leading to center (progress 51..55).
  static const List<List<(int, int)>> homeStretchCells = [
    [(7, 13), (7, 12), (7, 11), (7, 10), (7, 9)], // Color 0 (bottom)
    [(1, 7), (2, 7), (3, 7), (4, 7), (5, 7)], // Color 1 (left)
    [(7, 1), (7, 2), (7, 3), (7, 4), (7, 5)], // Color 2 (top)
    [(13, 7), (12, 7), (11, 7), (10, 7), (9, 7)], // Color 3 (right)
  ];

  /// 4 base slots inside each corner yard.
  static const List<List<(double, double)>> baseSlotCoords = [
    [(2.1, 11.1), (3.9, 11.1), (2.1, 12.9), (3.9, 12.9)], // Bottom-left (0)
    [(2.1, 2.1), (3.9, 2.1), (2.1, 3.9), (3.9, 3.9)], // Top-left (1)
    [(11.1, 2.1), (12.9, 2.1), (11.1, 3.9), (12.9, 3.9)], // Top-right (2)
    [(11.1, 11.1), (12.9, 11.1), (11.1, 12.9), (12.9, 12.9)], // Bottom-right (3)
  ];

  /// Final resting positions around center home triangle.
  static const List<List<(double, double)>> homeGoalCoords = [
    [(7.0, 8.2), (7.5, 8.2), (6.5, 8.2), (7.0, 7.8)], // Bottom (0)
    [(5.8, 7.0), (5.8, 7.5), (5.8, 6.5), (6.2, 7.0)], // Left (1)
    [(7.0, 5.8), (7.5, 5.8), (6.5, 5.8), (7.0, 6.2)], // Top (2)
    [(8.2, 7.0), (8.2, 7.5), (8.2, 6.5), (7.8, 7.0)], // Right (3)
  ];

  /// Returns center coordinate in grid units (0..15) for any token.
  static (double, double) tokenGridCoord({
    required int colorIndex,
    required int tokenIndex,
    required int progress,
  }) {
    if (progress < 0) {
      return baseSlotCoords[colorIndex][tokenIndex % 4];
    }
    if (progress <= 50) {
      final ring = toRingIndex(colorIndex, progress)!;
      final cell = mainTrackCells[ring];
      return (cell.$1 + 0.5, cell.$2 + 0.5);
    }
    if (progress <= 55) {
      final cell = homeStretchCells[colorIndex][progress - 51];
      return (cell.$1 + 0.5, cell.$2 + 0.5);
    }
    return homeGoalCoords[colorIndex][tokenIndex % 4];
  }
}

/// Move representing a single token choice for the current pending die roll.
class LudoMove {
  const LudoMove({
    required this.tokenIndex,
    required this.dieValue,
    this.isPass = false,
  });

  final int tokenIndex;
  final int dieValue;
  final bool isPass;

  @override
  bool operator ==(Object other) =>
      other is LudoMove &&
      other.tokenIndex == tokenIndex &&
      other.dieValue == dieValue &&
      other.isPass == isPass;

  @override
  int get hashCode => Object.hash(tokenIndex, dieValue, isPass);

  Map<String, dynamic> toJson() => {
        'tokenIndex': tokenIndex,
        'dieValue': dieValue,
        'isPass': isPass,
      };

  factory LudoMove.fromJson(Map<String, dynamic> json) => LudoMove(
        tokenIndex: json['tokenIndex'] as int,
        dieValue: json['dieValue'] as int,
        isPass: json['isPass'] as bool? ?? false,
      );
}

/// Event emitted after applying a Ludo move for animations & calm feedback.
class LudoLastEvent {
  const LudoLastEvent({
    required this.seatIndex,
    required this.tokenIndex,
    required this.dieValue,
    required this.capturedCount,
    required this.reachedHome,
    required this.forfeitedThreeSixes,
    required this.extraTurn,
    required this.passed,
    required this.exitedBase,
  });

  final int seatIndex;
  final int tokenIndex;
  final int dieValue;
  final int capturedCount;
  final bool reachedHome;
  final bool forfeitedThreeSixes;
  final bool extraTurn;
  final bool passed;
  final bool exitedBase;

  Map<String, dynamic> toJson() => {
        'seatIndex': seatIndex,
        'tokenIndex': tokenIndex,
        'dieValue': dieValue,
        'capturedCount': capturedCount,
        'reachedHome': reachedHome,
        'forfeitedThreeSixes': forfeitedThreeSixes,
        'extraTurn': extraTurn,
        'passed': passed,
        'exitedBase': exitedBase,
      };

  factory LudoLastEvent.fromJson(Map<String, dynamic> json) => LudoLastEvent(
        seatIndex: json['seatIndex'] as int,
        tokenIndex: json['tokenIndex'] as int,
        dieValue: json['dieValue'] as int,
        capturedCount: json['capturedCount'] as int? ?? 0,
        reachedHome: json['reachedHome'] as bool? ?? false,
        forfeitedThreeSixes: json['forfeitedThreeSixes'] as bool? ?? false,
        extraTurn: json['extraTurn'] as bool? ?? false,
        passed: json['passed'] as bool? ?? false,
        exitedBase: json['exitedBase'] as bool? ?? false,
      );
}

/// Immutable state for a Ludo match.
class LudoState {
  const LudoState({
    required this.seats,
    required this.seatColors,
    required this.tokens,
    required this.currentSeat,
    required this.turnNumber,
    required this.consecutiveSixes,
    required this.rules,
    required this.diceHistory,
    this.pendingRoll,
    this.winnerSeat,
    this.winnerTeam,
    this.lastEvent,
  });

  final List<SeatConfig> seats;
  final List<int> seatColors; // board color slot 0..3 for each seat
  final List<List<int>> tokens; // -1 = base, 0..55 = track/stretch, 56 = home
  final int currentSeat;
  final int turnNumber;
  final int consecutiveSixes;
  final LudoRules rules;
  final List<DiceRollRecord> diceHistory;
  final int? pendingRoll;
  final int? winnerSeat;
  final int? winnerTeam;
  final LudoLastEvent? lastEvent;

  factory LudoState.initial({
    required List<SeatConfig> seats,
    LudoRules rules = const LudoRules(),
  }) {
    assert(seats.length >= 2 && seats.length <= 4);
    final colors = LudoBoard.colorsForPlayerCount(seats.length);
    final count = rules.tokensPerPlayer;
    final tokenLists = List.generate(seats.length, (_) {
      final list = List<int>.filled(count, -1);
      // In Quick mode, start one token already on the starting square.
      if (rules.isQuickMode) {
        list[0] = 0;
      }
      return List<int>.unmodifiable(list);
    });
    // Ensure team assignments for 2v2: seats (0, 2) vs (1, 3) (opposite corners).
    final normalizedSeats = rules.teamMode && seats.length == 4
        ? [
            seats[0].copyWith(team: 0),
            seats[1].copyWith(team: 1),
            seats[2].copyWith(team: 0),
            seats[3].copyWith(team: 1),
          ]
        : [
            for (var i = 0; i < seats.length; i++) seats[i].copyWith(team: i),
          ];

    return LudoState(
      seats: List.unmodifiable(normalizedSeats),
      seatColors: List.unmodifiable(colors),
      tokens: List.unmodifiable(tokenLists),
      currentSeat: 0,
      turnNumber: 1,
      consecutiveSixes: 0,
      rules: rules,
      diceHistory: const [],
    );
  }

  LudoState copyWith({
    List<SeatConfig>? seats,
    List<int>? seatColors,
    List<List<int>>? tokens,
    int? currentSeat,
    int? turnNumber,
    int? consecutiveSixes,
    LudoRules? rules,
    List<DiceRollRecord>? diceHistory,
    int? pendingRoll,
    bool clearPendingRoll = false,
    int? winnerSeat,
    int? winnerTeam,
    LudoLastEvent? lastEvent,
  }) {
    return LudoState(
      seats: seats ?? this.seats,
      seatColors: seatColors ?? this.seatColors,
      tokens: tokens ?? this.tokens,
      currentSeat: currentSeat ?? this.currentSeat,
      turnNumber: turnNumber ?? this.turnNumber,
      consecutiveSixes: consecutiveSixes ?? this.consecutiveSixes,
      rules: rules ?? this.rules,
      diceHistory: diceHistory ?? this.diceHistory,
      pendingRoll: clearPendingRoll ? null : (pendingRoll ?? this.pendingRoll),
      winnerSeat: winnerSeat ?? this.winnerSeat,
      winnerTeam: winnerTeam ?? this.winnerTeam,
      lastEvent: lastEvent ?? this.lastEvent,
    );
  }

  bool isPlayerFinished(int seatIndex) =>
      tokens[seatIndex].every((p) => p == LudoBoard.finishProgress);

  int finishedCount(int seatIndex) =>
      tokens[seatIndex].where((p) => p == LudoBoard.finishProgress).length;

  Map<String, dynamic> toJson() => {
        'seats': seats.map((s) => s.toJson()).toList(),
        'seatColors': seatColors,
        'tokens': tokens,
        'currentSeat': currentSeat,
        'turnNumber': turnNumber,
        'consecutiveSixes': consecutiveSixes,
        'rules': rules.toJson(),
        'diceHistory': diceHistory.map((d) => d.toJson()).toList(),
        'pendingRoll': pendingRoll,
        'winnerSeat': winnerSeat,
        'winnerTeam': winnerTeam,
        'lastEvent': lastEvent?.toJson(),
      };

  factory LudoState.fromJson(Map<String, dynamic> json) {
    return LudoState(
      seats: (json['seats'] as List)
          .map((e) => SeatConfig.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      seatColors: (json['seatColors'] as List).cast<int>(),
      tokens: (json['tokens'] as List)
          .map((row) => List<int>.unmodifiable((row as List).cast<int>()))
          .toList(),
      currentSeat: json['currentSeat'] as int,
      turnNumber: json['turnNumber'] as int,
      consecutiveSixes: json['consecutiveSixes'] as int? ?? 0,
      rules: LudoRules.fromJson(
          Map<String, dynamic>.from(json['rules'] as Map? ?? const {})),
      diceHistory: (json['diceHistory'] as List? ?? const [])
          .map((e) =>
              DiceRollRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      pendingRoll: json['pendingRoll'] as int?,
      winnerSeat: json['winnerSeat'] as int?,
      winnerTeam: json['winnerTeam'] as int?,
      lastEvent: json['lastEvent'] != null
          ? LudoLastEvent.fromJson(
              Map<String, dynamic>.from(json['lastEvent'] as Map))
          : null,
    );
  }
}

/// Pure Dart Ludo game engine implementing all PRD rules.
class LudoEngine implements GameEngine<LudoState, LudoMove> {
  const LudoEngine();

  bool _isGameOver(LudoState state) =>
      state.winnerSeat != null || state.winnerTeam != null;

  /// Records a fair die roll BEFORE showing or moving, so closing the app
  /// cannot reroll. Handles three-sixes forfeit cleanly if enabled.
  LudoState recordRoll(LudoState state, int value) {
    assert(value >= 1 && value <= 6);
    if (_isGameOver(state) || state.pendingRoll != null) return state;

    final seat = state.seats[state.currentSeat];
    final nextSixes = value == 6 ? state.consecutiveSixes + 1 : 0;
    final forfeit = state.rules.threeSixesForfeit && nextSixes >= 3;

    final record = DiceRollRecord(
      turnNumber: state.turnNumber,
      seatIndex: seat.index,
      playerName: seat.name,
      isComputer: seat.isComputer,
      value: value,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      note: forfeit ? 'three_sixes_forfeit' : null,
    );
    final updatedHistory =
        List<DiceRollRecord>.unmodifiable([...state.diceHistory, record]);

    if (forfeit) {
      return state.copyWith(
        diceHistory: updatedHistory,
        consecutiveSixes: 0,
        currentSeat: (state.currentSeat + 1) % state.seats.length,
        turnNumber: state.turnNumber + 1,
        clearPendingRoll: true,
        lastEvent: LudoLastEvent(
          seatIndex: state.currentSeat,
          tokenIndex: -1,
          dieValue: value,
          capturedCount: 0,
          reachedHome: false,
          forfeitedThreeSixes: true,
          extraTurn: false,
          passed: true,
          exitedBase: false,
        ),
      );
    }

    return state.copyWith(
      diceHistory: updatedHistory,
      pendingRoll: value,
      consecutiveSixes: nextSixes,
    );
  }

  /// Returns whether a token at [progress] can legally move with [die].
  bool canMoveToken(LudoState state, int tokenIndex, int die) {
    final progress = state.tokens[state.currentSeat][tokenIndex];
    if (progress == LudoBoard.finishProgress) return false;
    if (progress < 0) {
      return !state.rules.requireSixToExit || die == 6;
    }
    return progress + die <= LudoBoard.finishProgress;
  }

  @override
  List<LudoMove> legalMoves(LudoState state) {
    if (_isGameOver(state)) return const [];
    final die = state.pendingRoll;
    if (die == null) return const [];

    final moves = <LudoMove>[];
    final playerTokens = state.tokens[state.currentSeat];
    for (var i = 0; i < playerTokens.length; i++) {
      if (canMoveToken(state, i, die)) {
        moves.add(LudoMove(tokenIndex: i, dieValue: die));
      }
    }

    // If no token can move, return a single pass move.
    if (moves.isEmpty) {
      return [LudoMove(tokenIndex: -1, dieValue: die, isPass: true)];
    }
    return moves;
  }

  @override
  LudoState apply(LudoState state, LudoMove move) {
    if (_isGameOver(state)) return state;
    final die = move.dieValue;

    if (move.isPass) {
      final extraTurn = false;
      return state.copyWith(
        currentSeat: (state.currentSeat + 1) % state.seats.length,
        turnNumber: state.turnNumber + 1,
        consecutiveSixes: 0,
        clearPendingRoll: true,
        lastEvent: LudoLastEvent(
          seatIndex: state.currentSeat,
          tokenIndex: -1,
          dieValue: die,
          capturedCount: 0,
          reachedHome: false,
          forfeitedThreeSixes: false,
          extraTurn: extraTurn,
          passed: true,
          exitedBase: false,
        ),
      );
    }

    final seatIdx = state.currentSeat;
    final seatColor = state.seatColors[seatIdx];
    final seatTeam = state.seats[seatIdx].team;

    final nextTokens =
        state.tokens.map((row) => List<int>.from(row)).toList();
    final oldProgress = nextTokens[seatIdx][move.tokenIndex];
    final exitedBase = oldProgress < 0;
    final newProgress = exitedBase ? 0 : oldProgress + die;
    nextTokens[seatIdx][move.tokenIndex] = newProgress;

    final reachedHome = newProgress == LudoBoard.finishProgress;
    int capturedCount = 0;

    // Check captures on non-safe main ring squares.
    final destRing = LudoBoard.toRingIndex(seatColor, newProgress);
    if (destRing != null &&
        !LudoBoard.isSafeRingIndex(destRing,
            starsEnabled: state.rules.safeStarsEnabled)) {
      for (var otherSeat = 0; otherSeat < state.seats.length; otherSeat++) {
        if (otherSeat == seatIdx) continue;
        // In 2v2 team mode, teammates do not capture each other.
        if (state.rules.teamMode && state.seats[otherSeat].team == seatTeam) {
          continue;
        }
        final otherColor = state.seatColors[otherSeat];
        for (var t = 0; t < nextTokens[otherSeat].length; t++) {
          final otherRing =
              LudoBoard.toRingIndex(otherColor, nextTokens[otherSeat][t]);
          if (otherRing == destRing) {
            nextTokens[otherSeat][t] = -1;
            capturedCount++;
          }
        }
      }
    }

    // Check win condition.
    int? winnerSeat;
    int? winnerTeam;
    final currentFinished =
        nextTokens[seatIdx].every((p) => p == LudoBoard.finishProgress);
    if (state.rules.teamMode && state.seats.length == 4) {
      final teamFinished = [
        for (var i = 0; i < state.seats.length; i++)
          if (state.seats[i].team == seatTeam) i,
      ].every((idx) =>
          nextTokens[idx].every((p) => p == LudoBoard.finishProgress));
      if (teamFinished) {
        winnerTeam = seatTeam;
        winnerSeat = seatIdx;
      }
    } else if (currentFinished) {
      winnerSeat = seatIdx;
    }

    // Extra turn granted on 6, capture, or reaching home.
    final gameWon = winnerSeat != null || winnerTeam != null;
    final extraTurn =
        !gameWon && (die == 6 || capturedCount > 0 || reachedHome);

    // Annotate dice history with notable events.
    final history = List<DiceRollRecord>.from(state.diceHistory);
    if (history.isNotEmpty) {
      final last = history.last;
      if (last.seatIndex == state.seats[seatIdx].index && last.value == die) {
        final note = capturedCount > 0
            ? 'capture'
            : (reachedHome ? 'home' : (exitedBase ? 'exit' : last.note));
        if (note != null && note != last.note) {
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

    final nextSeat = extraTurn ? seatIdx : (seatIdx + 1) % state.seats.length;
    final nextSixes = extraTurn ? state.consecutiveSixes : 0;

    return state.copyWith(
      tokens: List.unmodifiable(nextTokens.map(List<int>.unmodifiable)),
      currentSeat: nextSeat,
      turnNumber: extraTurn ? state.turnNumber : state.turnNumber + 1,
      consecutiveSixes: nextSixes,
      diceHistory: List.unmodifiable(history),
      clearPendingRoll: true,
      winnerSeat: winnerSeat,
      winnerTeam: winnerTeam,
      lastEvent: LudoLastEvent(
        seatIndex: seatIdx,
        tokenIndex: move.tokenIndex,
        dieValue: die,
        capturedCount: capturedCount,
        reachedHome: reachedHome,
        forfeitedThreeSixes: false,
        extraTurn: extraTurn,
        passed: false,
        exitedBase: exitedBase,
      ),
    );
  }

  @override
  GameResult result(LudoState state) {
    if (!_isGameOver(state)) return GameResult.ongoing;
    return GameResult(
      isOver: true,
      winnerSeat: state.winnerSeat,
      winnerTeam: state.winnerTeam,
      reason: state.winnerTeam != null ? 'team_home' : 'all_home',
    );
  }
}
