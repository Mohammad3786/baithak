import 'dart:math';

import 'common.dart';

/// Modes supported in version 1 Carrom.
enum CarromMode {
  classic, // White vs Black; Queen requires cover; foul returns a coin.
  freestyle, // Any coin pocketed scores points (White 10, Black 20, Queen 50).
}

/// Kind of physical disc on the Carrom board.
enum CarromDiscKind {
  striker,
  white,
  black,
  queen,
}

/// Rules configuration for a Carrom match.
class CarromRules {
  const CarromRules({
    this.mode = CarromMode.classic,
    this.teamMode = false,
    this.targetScore = 120, // Used in freestyle or multi-board play
  });

  final CarromMode mode;
  final bool teamMode; // 2 v 2 partnership mode (4 seats)
  final int targetScore;

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'teamMode': teamMode,
        'targetScore': targetScore,
      };

  factory CarromRules.fromJson(Map<String, dynamic> json) {
    return CarromRules(
      mode: CarromMode.values.byName(json['mode'] as String? ?? 'classic'),
      teamMode: json['teamMode'] as bool? ?? false,
      targetScore: json['targetScore'] as int? ?? 120,
    );
  }
}

/// Normalized 2D disc body on a [0, 1] x [0, 1] Carrom board surface.
class CarromDisc {
  const CarromDisc({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    this.vx = 0.0,
    this.vy = 0.0,
    required this.radius,
    required this.mass,
    this.pocketed = false,
  });

  final int id;
  final CarromDiscKind kind;
  final double x;
  final double y;
  final double vx;
  final double vy;
  final double radius;
  final double mass;
  final bool pocketed;

  CarromDisc copyWith({
    double? x,
    double? y,
    double? vx,
    double? vy,
    bool? pocketed,
  }) {
    return CarromDisc(
      id: id,
      kind: kind,
      x: x ?? this.x,
      y: y ?? this.y,
      vx: vx ?? this.vx,
      vy: vy ?? this.vy,
      radius: radius,
      mass: mass,
      pocketed: pocketed ?? this.pocketed,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'x': x,
        'y': y,
        'vx': vx,
        'vy': vy,
        'radius': radius,
        'mass': mass,
        'pocketed': pocketed,
      };

  factory CarromDisc.fromJson(Map<String, dynamic> json) => CarromDisc(
        id: json['id'] as int,
        kind: CarromDiscKind.values.byName(json['kind'] as String),
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        vx: (json['vx'] as num? ?? 0).toDouble(),
        vy: (json['vy'] as num? ?? 0).toDouble(),
        radius: (json['radius'] as num).toDouble(),
        mass: (json['mass'] as num).toDouble(),
        pocketed: json['pocketed'] as bool? ?? false,
      );
}

/// Geometry & physics constants calibrated for authentic wooden Carrom feel.
class CarromPhysics {
  const CarromPhysics._();

  // Normalized playing field [boardMin, boardMax] inside [0, 1].
  static const double boardMin = 0.06;
  static const double boardMax = 0.94;
  static const double boardSize = boardMax - boardMin; // 0.88

  static const double coinRadius = 0.0255;
  static const double strikerRadius = 0.032;
  static const double pocketRadius = 0.049;
  static const double coinMass = 1.0;
  static const double strikerMass = 2.6;

  // Baseline geometry (in [0, 1]).
  static const double baselineInset = 0.165;
  static const double baselineSpanMin = 0.23;
  static const double baselineSpanMax = 0.77;

  // Physics simulation parameters (fixed timestep).
  static const double dt = 1.0 / 120.0;
  static const int maxTicks = 120 * 7; // 7 seconds safety cap
  static const double frictionCoeff = 1.18; // Smooth boric-powdered plywood glide
  static const double airDrag = 0.28;
  static const double restitutionDisc = 0.91;
  static const double restitutionWall = 0.80;
  static const double minSpeed = 0.012;
  static const double maxShotSpeed = 2.35;

  /// Four corner pocket centers inside the wooden frame.
  static const List<(double, double)> pockets = [
    (boardMin + 0.032, boardMin + 0.032),
    (boardMax - 0.032, boardMin + 0.032),
    (boardMin + 0.032, boardMax - 0.032),
    (boardMax - 0.032, boardMax - 0.032),
  ];

  /// Returns baseline anchor (x, y) for a seat in 0..1 normalized position [t].
  /// Seat 0 sits bottom (facing up), seat 1 top (facing down) in 2-player.
  /// In 4-player (2v2): 0=bottom, 1=right, 2=top, 3=left.
  static (double x, double y) baselinePoint({
    required int seatIndex,
    required int seatCount,
    required double t, // 0..1 along baseline
  }) {
    final clamped = t.clamp(0.0, 1.0);
    final pos = baselineSpanMin + clamped * (baselineSpanMax - baselineSpanMin);
    if (seatCount == 2) {
      return seatIndex == 0
          ? (pos, 1.0 - baselineInset)
          : (pos, baselineInset);
    }
    switch (seatIndex % 4) {
      case 0:
        return (pos, 1.0 - baselineInset); // bottom
      case 1:
        return (1.0 - baselineInset, pos); // right
      case 2:
        return (pos, baselineInset); // top
      default:
        return (baselineInset, pos); // left
    }
  }

  /// Standard inward aim direction for each seat.
  static double defaultAimAngle(int seatIndex, int seatCount) {
    if (seatCount == 2) {
      return seatIndex == 0 ? -pi / 2 : pi / 2;
    }
    switch (seatIndex % 4) {
      case 0:
        return -pi / 2; // up
      case 1:
        return pi; // left
      case 2:
        return pi / 2; // down
      default:
        return 0.0; // right
    }
  }

  /// Classic concentric hexagonal rack: Red Queen in center, surrounded by
  /// alternating inner ring of 6 coins and outer ring of 12 coins.
  static List<CarromDisc> initialRack() {
    const cx = 0.5;
    const cy = 0.5;
    final r1 = coinRadius * 2.08;
    final r2 = coinRadius * 4.02;
    final discs = <CarromDisc>[];
    var id = 1;

    // Queen at center.
    discs.add(const CarromDisc(
      id: 0,
      kind: CarromDiscKind.queen,
      x: cx,
      y: cy,
      radius: coinRadius,
      mass: coinMass,
    ));

    // Inner ring of 6 (alternating white & black).
    for (var i = 0; i < 6; i++) {
      final a = i * (pi / 3) - pi / 2;
      discs.add(CarromDisc(
        id: id++,
        kind: i.isEven ? CarromDiscKind.white : CarromDiscKind.black,
        x: cx + cos(a) * r1,
        y: cy + sin(a) * r1,
        radius: coinRadius,
        mass: coinMass,
      ));
    }

    // Outer ring of 12 (6 white, 6 black).
    for (var i = 0; i < 12; i++) {
      final a = i * (pi / 6) - pi / 2;
      final isWhite = i % 2 == 0;
      discs.add(CarromDisc(
        id: id++,
        kind: isWhite ? CarromDiscKind.white : CarromDiscKind.black,
        x: cx + cos(a) * r2,
        y: cy + sin(a) * r2,
        radius: coinRadius,
        mass: coinMass,
      ));
    }

    return discs;
  }

  /// Simulates one striker shot step-by-step and returns the final discs,
  /// pocketed disc IDs in order, collision count, and optional sampled frames
  /// for silky 60fps UI replay.
  static CarromSimulationResult simulateShot({
    required List<CarromDisc> initialDiscs,
    required double strikerX,
    required double strikerY,
    required double angle,
    required double power, // 0.15..1.0
    bool recordFrames = false,
    int frameStride = 2, // 60 fps from 120 Hz physics
  }) {
    final p = power.clamp(0.08, 1.0);
    final speed = p * maxShotSpeed;

    final bodies = initialDiscs.map((d) => d.copyWith(vx: 0, vy: 0)).toList();
    bodies.add(CarromDisc(
      id: -1,
      kind: CarromDiscKind.striker,
      x: strikerX,
      y: strikerY,
      vx: cos(angle) * speed,
      vy: sin(angle) * speed,
      radius: strikerRadius,
      mass: strikerMass,
    ));

    final pocketedIds = <int>[];
    final pocketedKinds = <CarromDiscKind>[];
    int coinCollisions = 0;
    int wallBounces = 0;
    final frames = <List<CarromDisc>>[];

    if (recordFrames) {
      frames.add(List.unmodifiable(bodies));
    }

    for (var tick = 0; tick < maxTicks; tick++) {
      bool anyMoving = false;

      // 1. Integrate velocities & positions with smooth kinetic friction.
      for (var i = 0; i < bodies.length; i++) {
        final b = bodies[i];
        if (b.pocketed) continue;

        final spd = sqrt(b.vx * b.vx + b.vy * b.vy);
        if (spd < minSpeed) {
          if (b.vx != 0 || b.vy != 0) {
            bodies[i] = b.copyWith(vx: 0, vy: 0);
          }
          continue;
        }

        anyMoving = true;
        final decel = (frictionCoeff + airDrag * spd) * dt;
        final newSpd = max(0.0, spd - decel);
        final scale = spd > 0 ? newSpd / spd : 0.0;
        var nvx = b.vx * scale;
        var nvy = b.vy * scale;
        var nx = b.x + nvx * dt;
        var ny = b.y + nvy * dt;

        // Cushion collisions.
        final minP = boardMin + b.radius;
        final maxP = boardMax - b.radius;
        if (nx < minP) {
          nx = minP;
          nvx = -nvx * restitutionWall;
          if (spd > 0.12) wallBounces++;
        } else if (nx > maxP) {
          nx = maxP;
          nvx = -nvx * restitutionWall;
          if (spd > 0.12) wallBounces++;
        }
        if (ny < minP) {
          ny = minP;
          nvy = -nvy * restitutionWall;
          if (spd > 0.12) wallBounces++;
        } else if (ny > maxP) {
          ny = maxP;
          nvy = -nvy * restitutionWall;
          if (spd > 0.12) wallBounces++;
        }

        bodies[i] = b.copyWith(x: nx, y: ny, vx: nvx, vy: nvy);
      }

      // 2. Disc-disc elastic collisions (positional correction + impulse).
      for (var i = 0; i < bodies.length; i++) {
        final a = bodies[i];
        if (a.pocketed) continue;
        for (var j = i + 1; j < bodies.length; j++) {
          final b = bodies[j];
          if (b.pocketed) continue;

          final dx = b.x - a.x;
          final dy = b.y - a.y;
          final distSq = dx * dx + dy * dy;
          final minDist = a.radius + b.radius;
          if (distSq >= minDist * minDist || distSq < 1e-12) continue;

          final dist = sqrt(distSq);
          final nx = dx / dist;
          final ny = dy / dist;
          final overlap = minDist - dist;

          final invMa = 1.0 / a.mass;
          final invMb = 1.0 / b.mass;
          final invMSum = invMa + invMb;

          // Separate overlapping discs proportionally to inverse mass.
          final ax = a.x - nx * overlap * (invMa / invMSum);
          final ay = a.y - ny * overlap * (invMa / invMSum);
          final bx = b.x + nx * overlap * (invMb / invMSum);
          final by = b.y + ny * overlap * (invMb / invMSum);

          final rvx = b.vx - a.vx;
          final rvy = b.vy - a.vy;
          final velAlongNormal = rvx * nx + rvy * ny;

          double avx = a.vx, avy = a.vy, bvx = b.vx, bvy = b.vy;
          if (velAlongNormal < 0) {
            final jImpulse =
                -(1.0 + restitutionDisc) * velAlongNormal / invMSum;
            final ix = jImpulse * nx;
            final iy = jImpulse * ny;
            avx -= ix * invMa;
            avy -= iy * invMa;
            bvx += ix * invMb;
            bvy += iy * invMb;
            if (velAlongNormal < -0.08) coinCollisions++;
          }

          bodies[i] = a.copyWith(x: ax, y: ay, vx: avx, vy: avy);
          bodies[j] = b.copyWith(x: bx, y: by, vx: bvx, vy: bvy);
        }
      }

      // 3. Pocket capture check.
      for (var i = 0; i < bodies.length; i++) {
        final b = bodies[i];
        if (b.pocketed) continue;
        final captureR = pocketRadius - b.radius * 0.25;
        for (final pocket in pockets) {
          final dx = b.x - pocket.$1;
          final dy = b.y - pocket.$2;
          if (dx * dx + dy * dy <= captureR * captureR) {
            bodies[i] = b.copyWith(
              x: pocket.$1,
              y: pocket.$2,
              vx: 0,
              vy: 0,
              pocketed: true,
            );
            pocketedIds.add(b.id);
            pocketedKinds.add(b.kind);
            break;
          }
        }
      }

      if (recordFrames && tick % frameStride == 0) {
        frames.add(List.unmodifiable(bodies));
      }

      if (!anyMoving) break;
    }

    // Separate striker out of the resting discs list.
    final strikerPocketed = pocketedKinds.contains(CarromDiscKind.striker);
    final finalDiscs = bodies
        .where((b) => b.kind != CarromDiscKind.striker)
        .map((b) => b.copyWith(vx: 0, vy: 0))
        .toList();

    return CarromSimulationResult(
      finalDiscs: List.unmodifiable(finalDiscs),
      pocketedIds: List.unmodifiable(pocketedIds),
      pocketedKinds: List.unmodifiable(pocketedKinds),
      strikerPocketed: strikerPocketed,
      coinCollisions: coinCollisions,
      wallBounces: wallBounces,
      frames: frames,
    );
  }
}

/// Output from a simulated Carrom shot.
class CarromSimulationResult {
  const CarromSimulationResult({
    required this.finalDiscs,
    required this.pocketedIds,
    required this.pocketedKinds,
    required this.strikerPocketed,
    required this.coinCollisions,
    required this.wallBounces,
    required this.frames,
  });

  final List<CarromDisc> finalDiscs;
  final List<int> pocketedIds;
  final List<CarromDiscKind> pocketedKinds;
  final bool strikerPocketed;
  final int coinCollisions;
  final int wallBounces;
  final List<List<CarromDisc>> frames;
}

/// Represents a Carrom striker shot move.
class CarromShotMove {
  const CarromShotMove({
    required this.baselineT,
    required this.angle,
    required this.power,
  });

  final double baselineT; // 0..1 along current seat's baseline
  final double angle; // radians
  final double power; // 0.12..1.0

  Map<String, dynamic> toJson() => {
        'baselineT': baselineT,
        'angle': angle,
        'power': power,
      };

  factory CarromShotMove.fromJson(Map<String, dynamic> json) => CarromShotMove(
        baselineT: (json['baselineT'] as num).toDouble(),
        angle: (json['angle'] as num).toDouble(),
        power: (json['power'] as num).toDouble(),
      );
}

/// Last shot summary shown calmly in the UI.
class CarromLastEvent {
  const CarromLastEvent({
    required this.seatIndex,
    required this.foul,
    required this.pocketedWhite,
    required this.pocketedBlack,
    required this.pocketedQueen,
    required this.coveredQueen,
    required this.returnedQueen,
    required this.extraTurn,
    required this.coinReturnedPenalty,
  });

  final int seatIndex;
  final bool foul;
  final int pocketedWhite;
  final int pocketedBlack;
  final bool pocketedQueen;
  final bool coveredQueen;
  final bool returnedQueen;
  final bool extraTurn;
  final bool coinReturnedPenalty;

  Map<String, dynamic> toJson() => {
        'seatIndex': seatIndex,
        'foul': foul,
        'pocketedWhite': pocketedWhite,
        'pocketedBlack': pocketedBlack,
        'pocketedQueen': pocketedQueen,
        'coveredQueen': coveredQueen,
        'returnedQueen': returnedQueen,
        'extraTurn': extraTurn,
        'coinReturnedPenalty': coinReturnedPenalty,
      };

  factory CarromLastEvent.fromJson(Map<String, dynamic> json) =>
      CarromLastEvent(
        seatIndex: json['seatIndex'] as int,
        foul: json['foul'] as bool? ?? false,
        pocketedWhite: json['pocketedWhite'] as int? ?? 0,
        pocketedBlack: json['pocketedBlack'] as int? ?? 0,
        pocketedQueen: json['pocketedQueen'] as bool? ?? false,
        coveredQueen: json['coveredQueen'] as bool? ?? false,
        returnedQueen: json['returnedQueen'] as bool? ?? false,
        extraTurn: json['extraTurn'] as bool? ?? false,
        coinReturnedPenalty: json['coinReturnedPenalty'] as bool? ?? false,
      );
}

/// Immutable state for a Carrom match.
class CarromState {
  const CarromState({
    required this.seats,
    required this.discs,
    required this.currentSeat,
    required this.turnNumber,
    required this.rules,
    required this.teamScores,
    required this.queenPendingTeam,
    required this.queenClaimedByTeam,
    this.winnerTeam,
    this.winnerSeat,
    this.lastEvent,
  });

  final List<SeatConfig> seats;
  final List<CarromDisc> discs;
  final int currentSeat;
  final int turnNumber;
  final CarromRules rules;
  final List<int> teamScores; // [team0Score, team1Score]
  final int? queenPendingTeam; // Team needing to cover Queen on next shot
  final int? queenClaimedByTeam; // Team that successfully covered Queen
  final int? winnerTeam;
  final int? winnerSeat;
  final CarromLastEvent? lastEvent;

  int get currentTeam => seats[currentSeat].team;

  /// In Classic mode, Team 0 owns White coins and Team 1 owns Black coins.
  CarromDiscKind coinKindForTeam(int team) =>
      team == 0 ? CarromDiscKind.white : CarromDiscKind.black;

  int remainingCoins(CarromDiscKind kind) =>
      discs.where((d) => !d.pocketed && d.kind == kind).length;

  int pocketedCoins(CarromDiscKind kind) =>
      discs.where((d) => d.pocketed && d.kind == kind).length;

  bool get isQueenOnBoard =>
      discs.any((d) => d.kind == CarromDiscKind.queen && !d.pocketed);

  factory CarromState.initial({
    required List<SeatConfig> seats,
    CarromRules rules = const CarromRules(),
  }) {
    assert(seats.length == 2 || seats.length == 4);
    final normalizedSeats = seats.length == 4
        ? [
            seats[0].copyWith(team: 0),
            seats[1].copyWith(team: 1),
            seats[2].copyWith(team: 0),
            seats[3].copyWith(team: 1),
          ]
        : [
            seats[0].copyWith(team: 0),
            seats[1].copyWith(team: 1),
          ];

    return CarromState(
      seats: List.unmodifiable(normalizedSeats),
      discs: List.unmodifiable(CarromPhysics.initialRack()),
      currentSeat: 0,
      turnNumber: 1,
      rules: rules,
      teamScores: const [0, 0],
      queenPendingTeam: null,
      queenClaimedByTeam: null,
    );
  }

  CarromState copyWith({
    List<SeatConfig>? seats,
    List<CarromDisc>? discs,
    int? currentSeat,
    int? turnNumber,
    CarromRules? rules,
    List<int>? teamScores,
    int? queenPendingTeam,
    bool clearQueenPending = false,
    int? queenClaimedByTeam,
    bool clearQueenClaimed = false,
    int? winnerTeam,
    int? winnerSeat,
    CarromLastEvent? lastEvent,
  }) {
    return CarromState(
      seats: seats ?? this.seats,
      discs: discs ?? this.discs,
      currentSeat: currentSeat ?? this.currentSeat,
      turnNumber: turnNumber ?? this.turnNumber,
      rules: rules ?? this.rules,
      teamScores: teamScores ?? this.teamScores,
      queenPendingTeam: clearQueenPending
          ? null
          : (queenPendingTeam ?? this.queenPendingTeam),
      queenClaimedByTeam: clearQueenClaimed
          ? null
          : (queenClaimedByTeam ?? this.queenClaimedByTeam),
      winnerTeam: winnerTeam ?? this.winnerTeam,
      winnerSeat: winnerSeat ?? this.winnerSeat,
      lastEvent: lastEvent ?? this.lastEvent,
    );
  }

  Map<String, dynamic> toJson() => {
        'seats': seats.map((s) => s.toJson()).toList(),
        'discs': discs.map((d) => d.toJson()).toList(),
        'currentSeat': currentSeat,
        'turnNumber': turnNumber,
        'rules': rules.toJson(),
        'teamScores': teamScores,
        'queenPendingTeam': queenPendingTeam,
        'queenClaimedByTeam': queenClaimedByTeam,
        'winnerTeam': winnerTeam,
        'winnerSeat': winnerSeat,
        'lastEvent': lastEvent?.toJson(),
      };

  factory CarromState.fromJson(Map<String, dynamic> json) {
    return CarromState(
      seats: (json['seats'] as List)
          .map((e) => SeatConfig.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      discs: (json['discs'] as List)
          .map((e) => CarromDisc.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      currentSeat: json['currentSeat'] as int,
      turnNumber: json['turnNumber'] as int,
      rules: CarromRules.fromJson(
          Map<String, dynamic>.from(json['rules'] as Map? ?? const {})),
      teamScores: (json['teamScores'] as List? ?? const [0, 0]).cast<int>(),
      queenPendingTeam: json['queenPendingTeam'] as int?,
      queenClaimedByTeam: json['queenClaimedByTeam'] as int?,
      winnerTeam: json['winnerTeam'] as int?,
      winnerSeat: json['winnerSeat'] as int?,
      lastEvent: json['lastEvent'] != null
          ? CarromLastEvent.fromJson(
              Map<String, dynamic>.from(json['lastEvent'] as Map))
          : null,
    );
  }
}

/// Pure Dart Carrom game engine with Classic (Queen + cover) and Freestyle modes.
class CarromEngine implements GameEngine<CarromState, CarromShotMove> {
  const CarromEngine();

  /// Returns a valid non-overlapping striker placement closest to [baselineT].
  double resolveStrikerT(CarromState state, double baselineT) {
    final desired = baselineT.clamp(0.0, 1.0);
    if (_isStrikerClear(state, desired)) return desired;
    // Search outward for nearest valid clear position.
    for (var step = 1; step <= 40; step++) {
      final delta = step * 0.025;
      if (desired + delta <= 1.0 && _isStrikerClear(state, desired + delta)) {
        return desired + delta;
      }
      if (desired - delta >= 0.0 && _isStrikerClear(state, desired - delta)) {
        return desired - delta;
      }
    }
    return desired;
  }

  bool _isStrikerClear(CarromState state, double t) {
    final pos = CarromPhysics.baselinePoint(
      seatIndex: state.currentSeat,
      seatCount: state.seats.length,
      t: t,
    );
    for (final d in state.discs) {
      if (d.pocketed) continue;
      final dx = d.x - pos.$1;
      final dy = d.y - pos.$2;
      final minD = CarromPhysics.strikerRadius + d.radius - 0.002;
      if (dx * dx + dy * dy < minD * minD) return false;
    }
    return true;
  }

  /// Places a returned coin near the board center without overlapping others.
  List<CarromDisc> _returnDiscToCenter(
      List<CarromDisc> discs, CarromDiscKind kind) {
    final idx = discs.indexWhere((d) => d.pocketed && d.kind == kind);
    if (idx < 0) return discs;

    const cx = 0.5;
    const cy = 0.5;
    double tx = cx, ty = cy;
    bool overlaps(double x, double y) {
      for (final d in discs) {
        if (d.pocketed) continue;
        final dx = d.x - x;
        final dy = d.y - y;
        final minD = d.radius + CarromPhysics.coinRadius + 0.002;
        if (dx * dx + dy * dy < minD * minD) return true;
      }
      return false;
    }

    if (overlaps(tx, ty)) {
      var found = false;
      for (var ring = 1; ring <= 8 && !found; ring++) {
        final r = ring * CarromPhysics.coinRadius * 2.15;
        for (var i = 0; i < 12; i++) {
          final a = i * (pi / 6);
          final x = (cx + cos(a) * r)
              .clamp(CarromPhysics.boardMin + 0.08, CarromPhysics.boardMax - 0.08);
          final y = (cy + sin(a) * r)
              .clamp(CarromPhysics.boardMin + 0.08, CarromPhysics.boardMax - 0.08);
          if (!overlaps(x, y)) {
            tx = x;
            ty = y;
            found = true;
            break;
          }
        }
      }
    }

    final updated = List<CarromDisc>.from(discs);
    updated[idx] = updated[idx].copyWith(x: tx, y: ty, vx: 0, vy: 0, pocketed: false);
    return updated;
  }

  @override
  List<CarromShotMove> legalMoves(CarromState state) {
    if (state.winnerTeam != null) return const [];
    // Representative discrete moves for the uniform interface.
    final baseAngle =
        CarromPhysics.defaultAimAngle(state.currentSeat, state.seats.length);
    return [
      for (final t in const [0.15, 0.35, 0.5, 0.65, 0.85])
        for (final da in const [-0.5, -0.25, 0.0, 0.25, 0.5])
          CarromShotMove(baselineT: t, angle: baseAngle + da, power: 0.72),
    ];
  }

  /// Applies a shot using the physics simulation and returns both the new state
  /// and the simulation result (including animation frames).
  (CarromState, CarromSimulationResult) applyWithSimulation(
    CarromState state,
    CarromShotMove move, {
    bool recordFrames = false,
  }) {
    final safeT = resolveStrikerT(state, move.baselineT);
    final pos = CarromPhysics.baselinePoint(
      seatIndex: state.currentSeat,
      seatCount: state.seats.length,
      t: safeT,
    );

    final sim = CarromPhysics.simulateShot(
      initialDiscs: state.discs,
      strikerX: pos.$1,
      strikerY: pos.$2,
      angle: move.angle,
      power: move.power,
      recordFrames: recordFrames,
    );

    final nextState = resolveAfterSimulation(state, sim);
    return (nextState, sim);
  }

  /// Pure rule resolution after a physics simulation finishes.
  CarromState resolveAfterSimulation(
    CarromState state,
    CarromSimulationResult sim,
  ) {
    if (state.winnerTeam != null) return state;

    final team = state.currentTeam;
    final opponentTeam = 1 - team;
    final myKind = state.coinKindForTeam(team);
    final scores = List<int>.from(state.teamScores);

    var discs = List<CarromDisc>.from(sim.finalDiscs);
    final pocketedWhite =
        sim.pocketedKinds.where((k) => k == CarromDiscKind.white).length;
    final pocketedBlack =
        sim.pocketedKinds.where((k) => k == CarromDiscKind.black).length;
    final pocketedQueen = sim.pocketedKinds.contains(CarromDiscKind.queen);
    final myCoinsPocketed =
        team == 0 ? pocketedWhite : pocketedBlack;
    final foul = sim.strikerPocketed;

    int? nextQueenPending = state.queenPendingTeam;
    int? nextQueenClaimed = state.queenClaimedByTeam;
    bool coveredQueen = false;
    bool returnedQueen = false;
    bool coinReturnedPenalty = false;

    if (state.rules.mode == CarromMode.classic) {
      // Handle Queen pocket & cover logic.
      if (pocketedQueen && !foul) {
        if (myCoinsPocketed > 0) {
          // Covered in the very same shot!
          nextQueenClaimed = team;
          nextQueenPending = null;
          coveredQueen = true;
          scores[team] += 50;
        } else {
          // Must cover on the immediately following shot.
          nextQueenPending = team;
        }
      } else if (nextQueenPending == team) {
        if (!foul && myCoinsPocketed > 0) {
          nextQueenClaimed = team;
          nextQueenPending = null;
          coveredQueen = true;
          scores[team] += 50;
        } else {
          // Failed to cover — return Queen to center.
          discs = _returnDiscToCenter(discs, CarromDiscKind.queen);
          nextQueenPending = null;
          returnedQueen = true;
        }
      }

      if (foul) {
        if (pocketedQueen) {
          discs = _returnDiscToCenter(discs, CarromDiscKind.queen);
          returnedQueen = true;
        }
        // Return one of the offending team's pocketed coins if available.
        final prevLen = discs.where((d) => !d.pocketed && d.kind == myKind).length;
        discs = _returnDiscToCenter(discs, myKind);
        final afterLen = discs.where((d) => !d.pocketed && d.kind == myKind).length;
        coinReturnedPenalty = afterLen > prevLen;
      }

      scores[0] += pocketedWhite * 10;
      scores[1] += pocketedBlack * 10;
    } else {
      // Freestyle mode: any pocketed coin scores for the active team.
      if (pocketedQueen && !foul) {
        if (pocketedWhite + pocketedBlack > 0) {
          nextQueenClaimed = team;
          nextQueenPending = null;
          coveredQueen = true;
          scores[team] += 50;
        } else {
          nextQueenPending = team;
        }
      } else if (nextQueenPending == team) {
        if (!foul && (pocketedWhite + pocketedBlack > 0)) {
          nextQueenClaimed = team;
          nextQueenPending = null;
          coveredQueen = true;
          scores[team] += 50;
        } else {
          discs = _returnDiscToCenter(discs, CarromDiscKind.queen);
          nextQueenPending = null;
          returnedQueen = true;
        }
      }

      if (foul) {
        if (pocketedQueen) {
          discs = _returnDiscToCenter(discs, CarromDiscKind.queen);
          returnedQueen = true;
        }
        // Foul returns a coin (preferring higher-value black if pocketed, else white).
        final before = discs.where((d) => !d.pocketed).length;
        final tryWhite = _returnDiscToCenter(discs, CarromDiscKind.white);
        if (tryWhite.where((d) => !d.pocketed).length > before) {
          discs = tryWhite;
          coinReturnedPenalty = true;
        } else {
          final tryBlack = _returnDiscToCenter(discs, CarromDiscKind.black);
          if (tryBlack.where((d) => !d.pocketed).length > before) {
            discs = tryBlack;
            coinReturnedPenalty = true;
          }
        }
        scores[team] = max(0, scores[team] - 10);
      } else {
        scores[team] += pocketedWhite * 10 + pocketedBlack * 20;
      }
    }

    // Extra turn logic.
    final scoredOwn = state.rules.mode == CarromMode.classic
        ? (myCoinsPocketed > 0 || pocketedQueen)
        : (pocketedWhite > 0 || pocketedBlack > 0 || pocketedQueen);
    final extraTurn = !foul && scoredOwn;

    // Check win condition.
    int? winnerTeam;
    int? winnerSeat;
    final whiteLeft =
        discs.where((d) => !d.pocketed && d.kind == CarromDiscKind.white).length;
    final blackLeft =
        discs.where((d) => !d.pocketed && d.kind == CarromDiscKind.black).length;
    final queenLeft =
        discs.where((d) => !d.pocketed && d.kind == CarromDiscKind.queen).length;

    if (state.rules.mode == CarromMode.classic) {
      if (whiteLeft == 0 && queenLeft == 0) {
        winnerTeam = 0;
        winnerSeat = state.seats.indexWhere((s) => s.team == 0);
      } else if (blackLeft == 0 && queenLeft == 0) {
        winnerTeam = 1;
        winnerSeat = state.seats.indexWhere((s) => s.team == 1);
      } else if (whiteLeft == 0 && queenLeft > 0) {
        // Rare edge: all white gone while queen still on board -> opponent wins
        winnerTeam = opponentTeam == 0 ? 0 : 1;
        winnerSeat = state.seats.indexWhere((s) => s.team == winnerTeam);
      } else if (blackLeft == 0 && queenLeft > 0) {
        winnerTeam = 0;
        winnerSeat = state.seats.indexWhere((s) => s.team == 0);
      }
    } else {
      if (scores[team] >= state.rules.targetScore ||
          (whiteLeft == 0 && blackLeft == 0 && queenLeft == 0)) {
        winnerTeam = scores[0] >= scores[1] ? 0 : 1;
        winnerSeat = state.seats.indexWhere((s) => s.team == winnerTeam);
      }
    }

    final nextSeat = (winnerTeam != null || extraTurn)
        ? state.currentSeat
        : (state.currentSeat + 1) % state.seats.length;

    return state.copyWith(
      discs: List.unmodifiable(discs),
      currentSeat: nextSeat,
      turnNumber: extraTurn ? state.turnNumber : state.turnNumber + 1,
      teamScores: List.unmodifiable(scores),
      queenPendingTeam: nextQueenPending,
      clearQueenPending: nextQueenPending == null,
      queenClaimedByTeam: nextQueenClaimed,
      clearQueenClaimed: nextQueenClaimed == null,
      winnerTeam: winnerTeam,
      winnerSeat: winnerSeat,
      lastEvent: CarromLastEvent(
        seatIndex: state.currentSeat,
        foul: foul,
        pocketedWhite: pocketedWhite,
        pocketedBlack: pocketedBlack,
        pocketedQueen: pocketedQueen,
        coveredQueen: coveredQueen,
        returnedQueen: returnedQueen,
        extraTurn: extraTurn && winnerTeam == null,
        coinReturnedPenalty: coinReturnedPenalty,
      ),
    );
  }

  @override
  CarromState apply(CarromState state, CarromShotMove move) =>
      applyWithSimulation(state, move).$1;

  @override
  GameResult result(CarromState state) {
    if (state.winnerTeam == null) return GameResult.ongoing;
    return GameResult(
      isOver: true,
      winnerSeat: state.winnerSeat,
      winnerTeam: state.winnerTeam,
      reason: state.rules.mode == CarromMode.classic ? 'board_cleared' : 'target_score',
    );
  }
}
