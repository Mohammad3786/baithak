import 'dart:math';

/// Supported games in Baithak.
enum GameId {
  ludo,
  carrom,
  chess,
  snakesLadders,
}

/// Whether a seat is controlled by a person or the computer.
enum SeatKind {
  human,
  computer,
}

/// Difficulty tiers across games.
/// Ludo and Carrom use levels 1-3 (easy, medium, hard).
/// Chess uses all 5 levels (1-5).
/// Snakes & Ladders is pure luck regardless of level.
enum BotLevel {
  easy(1),
  medium(2),
  hard(3),
  expert(4),
  master(5);

  const BotLevel(this.tier);
  final int tier;

  static BotLevel fromTier(int tier) {
    return BotLevel.values.firstWhere(
      (l) => l.tier == tier,
      orElse: () => BotLevel.medium,
    );
  }
}

/// Distinct token shapes paired with colors for colorblind accessibility.
enum TokenShape {
  circle,
  diamond,
  triangle,
  square,
}

/// Configuration for a player seat at the table.
class SeatConfig {
  const SeatConfig({
    required this.index,
    required this.name,
    required this.kind,
    this.level = BotLevel.medium,
    this.team = 0,
  });

  final int index;
  final String name;
  final SeatKind kind;
  final BotLevel level;
  final int team;

  bool get isComputer => kind == SeatKind.computer;

  SeatConfig copyWith({
    int? index,
    String? name,
    SeatKind? kind,
    BotLevel? level,
    int? team,
  }) {
    return SeatConfig(
      index: index ?? this.index,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      level: level ?? this.level,
      team: team ?? this.team,
    );
  }

  Map<String, dynamic> toJson() => {
        'index': index,
        'name': name,
        'kind': kind.name,
        'level': level.tier,
        'team': team,
      };

  factory SeatConfig.fromJson(Map<String, dynamic> json) {
    return SeatConfig(
      index: json['index'] as int,
      name: json['name'] as String,
      kind: SeatKind.values.byName(json['kind'] as String),
      level: BotLevel.fromTier(json['level'] as int? ?? 2),
      team: json['team'] as int? ?? 0,
    );
  }
}

/// Result returned by every game engine.
class GameResult {
  const GameResult({
    required this.isOver,
    this.winnerSeat,
    this.winnerTeam,
    this.isDraw = false,
    this.reason = '',
  });

  static const ongoing = GameResult(isOver: false);

  final bool isOver;
  final int? winnerSeat;
  final int? winnerTeam;
  final bool isDraw;
  final String reason;

  Map<String, dynamic> toJson() => {
        'isOver': isOver,
        'winnerSeat': winnerSeat,
        'winnerTeam': winnerTeam,
        'isDraw': isDraw,
        'reason': reason,
      };

  factory GameResult.fromJson(Map<String, dynamic> json) {
    return GameResult(
      isOver: json['isOver'] as bool? ?? false,
      winnerSeat: json['winnerSeat'] as int?,
      winnerTeam: json['winnerTeam'] as int?,
      isDraw: json['isDraw'] as bool? ?? false,
      reason: json['reason'] as String? ?? '',
    );
  }
}

/// Uniform interface required by the TRD for every game engine.
abstract class GameEngine<S, M> {
  List<M> legalMoves(S state);
  S apply(S state, M move);
  GameResult result(S state);
}

/// Auditable dice roll record shown on the "Dice History" screen.
class DiceRollRecord {
  const DiceRollRecord({
    required this.turnNumber,
    required this.seatIndex,
    required this.playerName,
    required this.isComputer,
    required this.value,
    required this.timestampMs,
    this.note,
  });

  final int turnNumber;
  final int seatIndex;
  final String playerName;
  final bool isComputer;
  final int value;
  final int timestampMs;
  final String? note;

  Map<String, dynamic> toJson() => {
        'turnNumber': turnNumber,
        'seatIndex': seatIndex,
        'playerName': playerName,
        'isComputer': isComputer,
        'value': value,
        'timestampMs': timestampMs,
        if (note != null) 'note': note,
      };

  factory DiceRollRecord.fromJson(Map<String, dynamic> json) {
    return DiceRollRecord(
      turnNumber: json['turnNumber'] as int,
      seatIndex: json['seatIndex'] as int,
      playerName: json['playerName'] as String,
      isComputer: json['isComputer'] as bool? ?? false,
      value: json['value'] as int,
      timestampMs: json['timestampMs'] as int? ?? 0,
      note: json['note'] as String?,
    );
  }
}

/// Fair dice generator backed by the platform's cryptographic CSPRNG.
/// Zero adjustment for streak, seat, player type, or board position.
class SecureDice {
  SecureDice([Random? rng]) : _rng = rng ?? _defaultRng();

  final Random _rng;

  static Random _defaultRng() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }

  /// Uniform roll in [1, 6].
  int rollD6() => _rng.nextInt(6) + 1;
}

/// Helper to create a compact unique ID without external dependencies.
String generateMatchId(GameId game) {
  final ts = DateTime.now().millisecondsSinceEpoch;
  int rand;
  try {
    rand = Random.secure().nextInt(0xFFFF);
  } catch (_) {
    rand = Random().nextInt(0xFFFF);
  }
  return '${game.name}_${ts}_${rand.toRadixString(16)}';
}
