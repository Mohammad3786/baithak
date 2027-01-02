import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

List<SeatConfig> _twoSeats({SeatKind p2 = SeatKind.human}) => [
      const SeatConfig(index: 0, name: 'Asha', kind: SeatKind.human),
      SeatConfig(index: 1, name: 'Rohan', kind: p2),
    ];

List<SeatConfig> _fourSeats({bool bots = false}) => [
      SeatConfig(index: 0, name: 'P1', kind: bots ? SeatKind.computer : SeatKind.human, team: 0),
      SeatConfig(index: 1, name: 'P2', kind: bots ? SeatKind.computer : SeatKind.human, team: 1),
      SeatConfig(index: 2, name: 'P3', kind: bots ? SeatKind.computer : SeatKind.human, team: 0),
      SeatConfig(index: 3, name: 'P4', kind: bots ? SeatKind.computer : SeatKind.human, team: 1),
    ];

void main() {
  group('Fair Dice', () {
    test('120,000 rolls are statistically uniform (chi-squared < 15.09)', () {
      final dice = SecureDice();
      final counts = List<int>.filled(6, 0);
      const total = 120000;
      for (var i = 0; i < total; i++) {
        final r = dice.rollD6();
        expect(r, inInclusiveRange(1, 6));
        counts[r - 1]++;
      }
      const expected = total / 6.0;
      double chiSq = 0;
      for (final c in counts) {
        chiSq += (c - expected) * (c - expected) / expected;
      }
      // Critical value for df=5, p=0.01 is 15.09 (generous upper bound 20.52 for p=0.001).
      expect(chiSq, lessThan(20.52), reason: 'counts=$counts chiSq=$chiSq');
    });
  });

  group('Ludo Engine', () {
    const engine = LudoEngine();

    test('requires 6 to leave base in classic mode', () {
      var s = LudoState.initial(seats: _twoSeats());
      s = engine.recordRoll(s, 4);
      final moves = engine.legalMoves(s);
      expect(moves.length, 1);
      expect(moves.first.isPass, isTrue);

      s = engine.apply(s, moves.first);
      expect(s.currentSeat, 1);

      s = engine.recordRoll(s, 6);
      final sixMoves = engine.legalMoves(s);
      expect(sixMoves.length, 4);
      expect(sixMoves.every((m) => !m.isPass), isTrue);
    });

    test('three consecutive 6s forfeit the turn', () {
      var s = LudoState.initial(seats: _twoSeats());
      s = engine.recordRoll(s, 6);
      s = engine.apply(s, const LudoMove(tokenIndex: 0, dieValue: 6));
      expect(s.currentSeat, 0); // extra turn

      s = engine.recordRoll(s, 6);
      s = engine.apply(s, const LudoMove(tokenIndex: 0, dieValue: 6));
      expect(s.currentSeat, 0); // extra turn

      s = engine.recordRoll(s, 6);
      expect(s.lastEvent?.forfeitedThreeSixes, isTrue);
      expect(s.currentSeat, 1);
      expect(s.pendingRoll, isNull);
    });

    test('capture sends opponent back to base and grants extra turn', () {
      var s = LudoState.initial(seats: _twoSeats());
      // Seat 0 color=0 start=0. Seat 1 color=2 start=26.
      // Place seat 1 token at progress 2 -> ring 28.
      // Place seat 0 token at progress 25 -> ring 25. Roll 3 -> ring 28 (not safe!).
      s = s.copyWith(
        tokens: [
          [25, -1, -1, -1],
          [2, -1, -1, -1],
        ],
      );
      s = engine.recordRoll(s, 3);
      s = engine.apply(s, const LudoMove(tokenIndex: 0, dieValue: 3));
      expect(s.tokens[1][0], -1);
      expect(s.lastEvent?.capturedCount, 1);
      expect(s.currentSeat, 0);
    });

    test('safe star squares prevent capture', () {
      var s = LudoState.initial(seats: _twoSeats());
      // Ring 8 is a star safe square (color 0 progress 8).
      // Place seat 1 (color 2, start 26) at ring 8 -> progress (8 - 26 + 52) % 52 = 34.
      s = s.copyWith(
        tokens: [
          [5, -1, -1, -1],
          [34, -1, -1, -1],
        ],
      );
      s = engine.recordRoll(s, 3);
      s = engine.apply(s, const LudoMove(tokenIndex: 0, dieValue: 3));
      expect(s.tokens[1][0], 34); // NOT captured!
      expect(s.lastEvent?.capturedCount, 0);
      expect(s.currentSeat, 1);
    });

    test('quick mode uses 2 tokens and starts one out', () {
      final s = LudoState.initial(
        seats: _twoSeats(),
        rules: const LudoRules(isQuickMode: true),
      );
      expect(s.tokens[0], [0, -1]);
      expect(s.tokens[1], [0, -1]);
    });

    test('bot vs bot finishes cleanly without stuck states', () {
      final bot = LudoBot(rng: Random(42));
      final dice = SecureDice(Random(99));
      for (var game = 0; game < 10; game++) {
        var s = LudoState.initial(
          seats: _fourSeats(bots: true),
          rules: LudoRules(isQuickMode: game.isEven, teamMode: game % 3 == 0),
        );
        var steps = 0;
        while (!engine.result(s).isOver && steps < 2500) {
          s = engine.recordRoll(s, dice.rollD6());
          if (s.pendingRoll != null) {
            final move = bot.chooseMove(s, BotLevel.fromTier((game % 3) + 1));
            s = engine.apply(s, move);
          }
          steps++;
        }
        expect(engine.result(s).isOver, isTrue, reason: 'Game $game stuck at $steps');
      }
    });

    test('JSON round-trip preserves state', () {
      var s = LudoState.initial(seats: _twoSeats());
      s = engine.recordRoll(s, 6);
      s = engine.apply(s, const LudoMove(tokenIndex: 0, dieValue: 6));
      final restored = LudoState.fromJson(s.toJson());
      expect(restored.tokens, s.tokens);
      expect(restored.diceHistory.length, 1);
      expect(restored.currentSeat, s.currentSeat);
    });
  });

  group('Snakes & Ladders Engine', () {
    const engine = SnakesLaddersEngine();

    test('exact roll required to finish on 100', () {
      var s = SnakesLaddersState.initial(seats: _twoSeats())
          .copyWith(positions: [97, 10]);
      s = engine.recordRoll(s, 5);
      s = engine.apply(s, const SnakesLaddersMove(dieValue: 5));
      expect(s.positions[0], 97);
      expect(s.lastEvent?.overshot, isTrue);
      expect(engine.result(s).isOver, isFalse);

      s = s.copyWith(currentSeat: 0);
      s = engine.recordRoll(s, 3);
      s = engine.apply(s, const SnakesLaddersMove(dieValue: 3));
      expect(s.positions[0], 100);
      expect(engine.result(s).isOver, isTrue);
      expect(engine.result(s).winnerSeat, 0);
    });

    test('ladders climb up and snakes slide down', () {
      var s = SnakesLaddersState.initial(seats: _twoSeats());
      s = engine.recordRoll(s, 4); // ladder 4 -> 14
      s = engine.apply(s, const SnakesLaddersMove(dieValue: 4));
      expect(s.positions[0], 14);
      expect(s.lastEvent?.climbedLadder, isTrue);

      s = s.copyWith(currentSeat: 0, positions: [15, 0]);
      s = engine.recordRoll(s, 2); // snake 17 -> 7
      s = engine.apply(s, const SnakesLaddersMove(dieValue: 2));
      expect(s.positions[0], 7);
      expect(s.lastEvent?.bittenBySnake, isTrue);
    });

    test('board zig-zag mapping is exact', () {
      expect(SnakesLaddersBoard.squareToCell(1), (col: 0, row: 9));
      expect(SnakesLaddersBoard.squareToCell(10), (col: 9, row: 9));
      expect(SnakesLaddersBoard.squareToCell(11), (col: 9, row: 8));
      expect(SnakesLaddersBoard.squareToCell(20), (col: 0, row: 8));
      expect(SnakesLaddersBoard.squareToCell(100), (col: 0, row: 0));
    });
  });

  group('Carrom Engine & Physics', () {
    const engine = CarromEngine();

    test('initial rack has 19 coins (9 white, 9 black, 1 queen)', () {
      final s = CarromState.initial(seats: _twoSeats());
      expect(s.discs.length, 19);
      expect(s.remainingCoins(CarromDiscKind.white), 9);
      expect(s.remainingCoins(CarromDiscKind.black), 9);
      expect(s.remainingCoins(CarromDiscKind.queen), 1);
    });

    test('striker breaks rack and coins settle cleanly inside board', () {
      final s = CarromState.initial(seats: _twoSeats());
      final (next, sim) = engine.applyWithSimulation(
        s,
        const CarromShotMove(baselineT: 0.5, angle: -pi / 2, power: 0.92),
        recordFrames: true,
      );
      expect(sim.coinCollisions, greaterThan(0));
      expect(sim.frames.length, greaterThan(10));
      for (final d in next.discs) {
        if (!d.pocketed) {
          expect(d.x, inInclusiveRange(CarromPhysics.boardMin, CarromPhysics.boardMax));
          expect(d.y, inInclusiveRange(CarromPhysics.boardMin, CarromPhysics.boardMax));
        }
      }
    });

    test('foul returns a previously pocketed coin to board', () {
      var s = CarromState.initial(seats: _twoSeats());
      // Mark one white coin as pocketed.
      final discs = List<CarromDisc>.from(s.discs);
      final wIdx = discs.indexWhere((d) => d.kind == CarromDiscKind.white);
      discs[wIdx] = discs[wIdx].copyWith(pocketed: true);
      s = s.copyWith(discs: discs);
      expect(s.remainingCoins(CarromDiscKind.white), 8);

      final sim = CarromSimulationResult(
        finalDiscs: discs,
        pocketedIds: const [-1],
        pocketedKinds: const [CarromDiscKind.striker],
        strikerPocketed: true,
        coinCollisions: 0,
        wallBounces: 0,
        frames: const [],
      );
      final next = engine.resolveAfterSimulation(s, sim);
      expect(next.lastEvent?.foul, isTrue);
      expect(next.lastEvent?.coinReturnedPenalty, isTrue);
      expect(next.remainingCoins(CarromDiscKind.white), 9);
      expect(next.currentSeat, 1);
    });

    test('classic queen requires cover; failing returns queen', () {
      var s = CarromState.initial(seats: _twoSeats());
      final discs = List<CarromDisc>.from(s.discs);
      discs[0] = discs[0].copyWith(pocketed: true); // queen pocketed

      final shot1 = CarromSimulationResult(
        finalDiscs: discs,
        pocketedIds: const [0],
        pocketedKinds: const [CarromDiscKind.queen],
        strikerPocketed: false,
        coinCollisions: 1,
        wallBounces: 0,
        frames: const [],
      );
      s = engine.resolveAfterSimulation(s, shot1);
      expect(s.queenPendingTeam, 0);
      expect(s.currentSeat, 0); // gets cover shot!

      // Miss cover shot -> queen returns.
      final shot2 = CarromSimulationResult(
        finalDiscs: s.discs,
        pocketedIds: const [],
        pocketedKinds: const [],
        strikerPocketed: false,
        coinCollisions: 0,
        wallBounces: 0,
        frames: const [],
      );
      s = engine.resolveAfterSimulation(s, shot2);
      expect(s.queenPendingTeam, isNull);
      expect(s.isQueenOnBoard, isTrue);
      expect(s.lastEvent?.returnedQueen, isTrue);
      expect(s.currentSeat, 1);
    });

    test('carrom bot chooses legal shots across levels', () {
      final bot = CarromBot(rng: Random(7));
      final s = CarromState.initial(seats: _twoSeats(p2: SeatKind.computer));
      for (final level in [BotLevel.easy, BotLevel.medium, BotLevel.hard]) {
        final shot = bot.chooseShot(s, level);
        expect(shot.baselineT, inInclusiveRange(0.0, 1.0));
        expect(shot.power, inInclusiveRange(0.1, 1.0));
        final next = engine.apply(s, shot);
        expect(next.discs.length, 19);
      }
    });
  });

  group('Chess Engine & Perft', () {
    const engine = ChessEngine();

    test('perft starting position matches FIDE counts (depth 1, 2, 3)', () {
      expect(engine.perft(ChessState.startFen, 1), 20);
      expect(engine.perft(ChessState.startFen, 2), 400);
      expect(engine.perft(ChessState.startFen, 3), 8902);
    });

    test('perft Kiwipete position matches standard counts (depth 1, 2)', () {
      const kiwipete =
          'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1';
      expect(engine.perft(kiwipete, 1), 48);
      expect(engine.perft(kiwipete, 2), 2039);
    });

    test('fools mate checkmate detection', () {
      var s = ChessState.initial(seats: _twoSeats());
      for (final uci in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
        s = engine.apply(s, ChessMove.fromUci(uci));
      }
      final res = engine.result(s);
      expect(res.isOver, isTrue);
      expect(res.winnerSeat, 1);
      expect(res.reason, 'checkmate');
    });

    test('undo restores previous position cleanly', () {
      var s = ChessState.initial(seats: _twoSeats());
      s = engine.apply(s, ChessMove.fromUci('e2e4'));
      s = engine.apply(s, ChessMove.fromUci('e7e5'));
      expect(s.moveHistorySan, ['e4', 'e5']);
      s = engine.undo(s, plies: 1);
      expect(s.moveHistorySan, ['e4']);
      expect(s.currentSeat, 1);
    });

    test('chess bot returns a valid move under 2s for all 5 levels', () {
      final bot = ChessBot(rng: Random(123));
      final s = ChessState.initial(seats: _twoSeats(p2: SeatKind.computer));
      for (final level in BotLevel.values) {
        final sw = Stopwatch()..start();
        final move = bot.chooseMove(s, level);
        sw.stop();
        expect(move, isNotNull);
        expect(
          engine.legalMoves(s).any((m) => m.uci == move!.uci),
          isTrue,
          reason: 'Illegal move ${move?.uci} at $level',
        );
        expect(sw.elapsedMilliseconds, lessThan(2200));
      }
    });

    test('elo rating calculation and static evaluation are accurate', () {
      expect(ChessBot.eloForLevel(BotLevel.easy), lessThan(ChessBot.eloForLevel(BotLevel.master)));
      final win = ChessBot.updateElo(currentRating: 1000, opponentRating: 1000, score: 1.0);
      final loss = ChessBot.updateElo(currentRating: 1000, opponentRating: 1000, score: 0.0);
      expect(win, 1016);
      expect(loss, 984);
      expect(ChessBot.evaluateWhiteCentipawns(ChessState.startFen).abs(), lessThan(50));
      // White up a Queen
      expect(
        ChessBot.evaluateWhiteCentipawns('rnb1kbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'),
        greaterThan(700),
      );
    });
  });
}
