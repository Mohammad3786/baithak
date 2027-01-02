import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:crisp_chess_engine/crisp_chess_engine.dart';

import '../carrom_engine.dart';
import '../chess_engine.dart';
import '../common.dart';
import '../ludo_engine.dart';

/// Computer player for Ludo.
/// Evaluates capture, safety, base exit, home entry, escaping threats,
/// and (on Hard) simple dice-odds lookahead. Never sees future rolls.
class LudoBot {
  LudoBot({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;
  static const _engine = LudoEngine();

  LudoMove chooseMove(LudoState state, BotLevel level) {
    final moves = _engine.legalMoves(state);
    if (moves.length <= 1) return moves.first;

    if (level == BotLevel.easy && _rng.nextDouble() < 0.42) {
      return moves[_rng.nextInt(moves.length)];
    }

    LudoMove bestMove = moves.first;
    double bestScore = -1e9;

    for (final move in moves) {
      var score = _scoreMove(state, move, includeLookahead: level.tier >= 3);
      if (level == BotLevel.easy) {
        score += (_rng.nextDouble() - 0.5) * 45;
      } else if (level == BotLevel.medium) {
        score += (_rng.nextDouble() - 0.5) * 14;
      } else {
        score += (_rng.nextDouble() - 0.5) * 2;
      }
      if (score > bestScore) {
        bestScore = score;
        bestMove = move;
      }
    }

    return bestMove;
  }

  double _scoreMove(LudoState state, LudoMove move,
      {required bool includeLookahead}) {
    if (move.isPass) return -1000;
    final seatIdx = state.currentSeat;
    final myColor = state.seatColors[seatIdx];
    final oldProg = state.tokens[seatIdx][move.tokenIndex];
    final newProg = oldProg < 0 ? 0 : oldProg + move.dieValue;
    final after = _engine.apply(state, move);
    final ev = after.lastEvent!;

    double score = 0;

    // Big rewards for captures and reaching home.
    if (ev.reachedHome) score += 160;
    if (ev.capturedCount > 0) score += 120 * ev.capturedCount;
    if (ev.exitedBase) score += 62;

    // Entering protected home stretch is very valuable.
    if (oldProg <= 50 && newProg > 50) score += 55;

    // Progress reward (encourages advancing vulnerable advanced pieces).
    score += move.dieValue * 2.2 + newProg * 0.45;

    // Check safety of destination vs origin on the main ring.
    final destRing = LudoBoard.toRingIndex(myColor, newProg);
    final oldRing = LudoBoard.toRingIndex(myColor, oldProg);
    if (destRing != null) {
      final isSafe = LudoBoard.isSafeRingIndex(destRing,
          starsEnabled: state.rules.safeStarsEnabled);
      if (isSafe) {
        score += 24;
      } else if (includeLookahead) {
        final dangerAfter = _threatProbability(after, seatIdx, destRing);
        score -= dangerAfter * (28 + newProg * 0.6);
      }
    }
    if (oldRing != null && includeLookahead) {
      final oldSafe = LudoBoard.isSafeRingIndex(oldRing,
          starsEnabled: state.rules.safeStarsEnabled);
      if (!oldSafe) {
        final dangerBefore = _threatProbability(state, seatIdx, oldRing);
        score += dangerBefore * (22 + oldProg * 0.5);
      }
    }

    return score;
  }

  /// Estimates the chance an opponent lands on [ringIdx] in the next roll.
  double _threatProbability(LudoState state, int mySeat, int ringIdx) {
    final myTeam = state.seats[mySeat].team;
    int threats = 0;
    for (var s = 0; s < state.seats.length; s++) {
      if (s == mySeat) continue;
      if (state.rules.teamMode && state.seats[s].team == myTeam) continue;
      final otherColor = state.seatColors[s];
      for (final p in state.tokens[s]) {
        final otherRing = LudoBoard.toRingIndex(otherColor, p);
        if (otherRing == null) continue;
        final dist =
            (ringIdx - otherRing + LudoBoard.mainTrackLength) %
                LudoBoard.mainTrackLength;
        if (dist >= 1 && dist <= 6 && p + dist <= 50) {
          threats++;
        }
      }
    }
    return (threats / 6.0).clamp(0.0, 1.0);
  }
}

/// Computer player for Carrom.
/// Simulates candidate baseline placements, target coins, and powers, then
/// applies level-scaled aim and power error so Easy/Medium/Hard feel human.
class CarromBot {
  CarromBot({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;
  static const _engine = CarromEngine();

  CarromShotMove chooseShot(CarromState state, BotLevel level) {
    final seat = state.currentSeat;
    final seatCount = state.seats.length;
    final myTeam = state.currentTeam;
    final preferredKind = state.rules.mode == CarromMode.classic
        ? state.coinKindForTeam(myTeam)
        : null;

    // Collect target coins: prioritize queen if pending cover, else own coins.
    final candidates = state.discs.where((d) {
      if (d.pocketed) return false;
      if (state.queenPendingTeam == myTeam && preferredKind != null) {
        return d.kind == preferredKind;
      }
      if (state.queenPendingTeam == null &&
          d.kind == CarromDiscKind.queen &&
          state.remainingCoins(preferredKind ?? CarromDiscKind.white) <= 5) {
        return true;
      }
      if (preferredKind != null) return d.kind == preferredKind;
      return true;
    }).toList();

    final targetCoins = candidates.isNotEmpty
        ? candidates
        : state.discs.where((d) => !d.pocketed).toList();

    CarromShotMove bestMove = CarromShotMove(
      baselineT: 0.5,
      angle: CarromPhysics.defaultAimAngle(seat, seatCount),
      power: 0.72,
    );
    double bestScore = -1e9;

    // Try direct pocket-line shots from several baseline positions.
    const tSamples = [0.12, 0.30, 0.50, 0.70, 0.88];
    var evaluations = 0;
    final maxEvaluations = level == BotLevel.easy
        ? 14
        : (level == BotLevel.medium ? 24 : 36);

    // Shuffle targets lightly so play feels natural.
    final shuffled = List<CarromDisc>.from(targetCoins)..shuffle(_rng);

    for (final coin in shuffled) {
      if (evaluations >= maxEvaluations) break;
      // Pick the 2 closest pockets to this coin.
      final sortedPockets = List<(double, double)>.from(CarromPhysics.pockets)
        ..sort((a, b) {
          final da = (a.$1 - coin.x) * (a.$1 - coin.x) +
              (a.$2 - coin.y) * (a.$2 - coin.y);
          final db = (b.$1 - coin.x) * (b.$1 - coin.x) +
              (b.$2 - coin.y) * (b.$2 - coin.y);
          return da.compareTo(db);
        });

      for (final pocket in sortedPockets.take(2)) {
        if (evaluations >= maxEvaluations) break;
        final dxP = pocket.$1 - coin.x;
        final dyP = pocket.$2 - coin.y;
        final distP = sqrt(dxP * dxP + dyP * dyP);
        if (distP < 1e-4) continue;
        final ux = dxP / distP;
        final uy = dyP / distP;

        // Ghost striker position just behind the coin along pocket vector.
        final contactDist = CarromPhysics.coinRadius + CarromPhysics.strikerRadius;
        final ghostX = coin.x - ux * contactDist;
        final ghostY = coin.y - uy * contactDist;

        for (final rawT in tSamples) {
          if (evaluations >= maxEvaluations) break;
          final safeT = _engine.resolveStrikerT(state, rawT);
          final origin = CarromPhysics.baselinePoint(
            seatIndex: seat,
            seatCount: seatCount,
            t: safeT,
          );
          final sx = ghostX - origin.$1;
          final sy = ghostY - origin.$2;
          final distS = sqrt(sx * sx + sy * sy);
          if (distS < 0.08) continue;

          // Ensure the angle strikes somewhat forward along the pocket line (dot > 0.35).
          final dot = (sx / distS) * ux + (sy / distS) * uy;
          if (dot < 0.35) continue;

          final angle = atan2(sy, sx);
          final power = (0.58 + distS * 0.42).clamp(0.55, 0.96);

          evaluations++;
          final sim = CarromPhysics.simulateShot(
            initialDiscs: state.discs,
            strikerX: origin.$1,
            strikerY: origin.$2,
            angle: angle,
            power: power,
          );

          final score = _evaluateShot(state, sim, myTeam, preferredKind);
          if (score > bestScore) {
            bestScore = score;
            bestMove = CarromShotMove(
              baselineT: safeT,
              angle: angle,
              power: power,
            );
          }
        }
      }
    }

    // Fallback if no clean cut was found: nudge closest target coin cleanly.
    if (bestScore < -50 && targetCoins.isNotEmpty) {
      final coin = targetCoins.first;
      final safeT = _engine.resolveStrikerT(state, 0.5);
      final origin = CarromPhysics.baselinePoint(
        seatIndex: seat,
        seatCount: seatCount,
        t: safeT,
      );
      bestMove = CarromShotMove(
        baselineT: safeT,
        angle: atan2(coin.y - origin.$2, coin.x - origin.$1),
        power: 0.72,
      );
    }

    // Add human-like aim & power error based on bot difficulty level.
    final angleSigma = level == BotLevel.easy
        ? 0.095
        : (level == BotLevel.medium ? 0.038 : 0.012);
    final powerSigma = level == BotLevel.easy
        ? 0.14
        : (level == BotLevel.medium ? 0.06 : 0.025);

    return CarromShotMove(
      baselineT: bestMove.baselineT,
      angle: bestMove.angle + (_rng.nextDouble() * 2 - 1) * angleSigma,
      power: (bestMove.power + (_rng.nextDouble() * 2 - 1) * powerSigma)
          .clamp(0.35, 0.98),
    );
  }

  double _evaluateShot(
    CarromState state,
    CarromSimulationResult sim,
    int myTeam,
    CarromDiscKind? preferredKind,
  ) {
    double score = 0;
    if (sim.strikerPocketed) score -= 180;
    for (final k in sim.pocketedKinds) {
      if (k == CarromDiscKind.striker) continue;
      if (k == CarromDiscKind.queen) {
        score += 120;
      } else if (preferredKind == null || k == preferredKind) {
        score += 100;
      } else {
        score -= 45;
      }
    }
    if (sim.coinCollisions > 0) score += 8 + min(sim.coinCollisions, 4) * 2;
    return score;
  }
}

/// Computer player for Chess using the MIT-licensed `crisp_chess_engine`
/// alpha-beta search, with 5 calibrated levels capped under 2 seconds.
class ChessBot {
  ChessBot({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;
  static const _engine = ChessEngine();

  /// Approximate Elo rating label for each computer difficulty tier.
  static int eloForLevel(BotLevel level) {
    switch (level) {
      case BotLevel.easy:
        return 450;
      case BotLevel.medium:
        return 850;
      case BotLevel.hard:
        return 1250;
      case BotLevel.expert:
        return 1600;
      case BotLevel.master:
        return 1900;
    }
  }

  /// Standard Elo rating update (K=32).
  static int updateElo({
    required int currentRating,
    required int opponentRating,
    required double score, // 1.0 = win, 0.5 = draw, 0.0 = loss
    int kFactor = 32,
  }) {
    final expected = 1.0 / (1.0 + pow(10.0, (opponentRating - currentRating) / 400.0));
    final next = (currentRating + kFactor * (score - expected)).round();
    return next.clamp(100, 3000);
  }

  /// Returns static evaluation in centipawns from White's perspective
  /// (positive = White advantage, negative = Black advantage).
  static int evaluateWhiteCentipawns(String fen) {
    try {
      final board = ch.Chess();
      board.load(fen);
      if (board.in_checkmate) {
        return board.turn == ch.Color.WHITE ? -10000 : 10000;
      }
      if (board.in_draw || board.in_stalemate) return 0;
      final scoreSideToMove = evaluate(board);
      return board.turn == ch.Color.WHITE ? scoreSideToMove : -scoreSideToMove;
    } catch (_) {
      return 0;
    }
  }

  /// Computes a legal move for the given [level] in well under 2 seconds.
  ChessMove? chooseMove(ChessState state, BotLevel level) {
    final moves = _engine.legalMoves(state);
    if (moves.isEmpty) return null;
    if (moves.length == 1) return moves.first;

    // Level 1 (Easy): mostly light tactical intuition with frequent inaccuracies.
    if (level == BotLevel.easy) {
      if (_rng.nextDouble() < 0.60) {
        // Pick among random moves, slightly favoring captures/checks.
        final captures =
            moves.where((m) => (m.san ?? '').contains('x') || (m.san ?? '').contains('+')).toList();
        if (captures.isNotEmpty && _rng.nextDouble() < 0.5) {
          return captures[_rng.nextInt(captures.length)];
        }
        return moves[_rng.nextInt(moves.length)];
      }
      return _searchUci(state.fen, depth: 1, budgetMs: 220) ??
          moves[_rng.nextInt(moves.length)];
    }

    // Level 2 (Medium): fast shallow search with occasional variety.
    if (level == BotLevel.medium) {
      if (_rng.nextDouble() < 0.22) {
        return moves[_rng.nextInt(moves.length)];
      }
      return _searchUci(state.fen, depth: 2, budgetMs: 420) ?? moves.first;
    }

    // Level 3 (Hard): solid depth-3 search.
    if (level == BotLevel.hard) {
      return _searchUci(state.fen, depth: 3, budgetMs: 750) ?? moves.first;
    }

    // Level 4 (Expert): depth-4 search bounded at 1.2s.
    if (level == BotLevel.expert) {
      return _searchUci(state.fen, depth: 4, budgetMs: 1200) ?? moves.first;
    }

    // Level 5 (Master): iterative deepening up to depth 5 bounded at 1.8s.
    return _searchUci(state.fen, depth: 5, budgetMs: 1750) ?? moves.first;
  }

  /// Provides a strong hint move for the human player.
  ChessMove? suggestHint(ChessState state) {
    return _searchUci(state.fen, depth: 3, budgetMs: 650);
  }

  ChessMove? _searchUci(
    String fen, {
    required int depth,
    required int budgetMs,
  }) {
    try {
      final board = ch.Chess();
      board.load(fen);
      final res = AlphaBetaSearch(board).search(
        depth,
        timeBudget: Duration(milliseconds: budgetMs),
      );
      final uci = res?.bestMove;
      if (uci == null || uci.length < 4) return null;
      return ChessMove.fromUci(uci);
    } catch (_) {
      return null;
    }
  }
}
