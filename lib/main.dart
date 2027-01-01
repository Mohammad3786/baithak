import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'l10n/strings.dart';
import 'screens/games/carrom_screen.dart';
import 'screens/games/chess_screen.dart';
import 'screens/games/ludo_screen.dart';
import 'screens/games/snakes_ladders_screen.dart';
import 'screens/home_screen.dart';
import 'services/audio_service.dart';
import 'storage/baithak_store.dart';
import 'theme/baithak_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AudioService.instance.init();
  final store = BaithakStore();
  await store.init();
  runApp(BaithakApp(store: store));
}

class BaithakApp extends StatelessWidget {
  const BaithakApp({super.key, required this.store});

  final BaithakStore store;

  void _openLudo(BuildContext context, String id, LudoState state) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LudoScreen(
          store: store,
          matchId: id,
          initialState: state,
        ),
      ),
    );
  }

  void _openCarrom(BuildContext context, String id, CarromState state) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CarromScreen(
          store: store,
          matchId: id,
          initialState: state,
        ),
      ),
    );
  }

  void _openChess(BuildContext context, String id, ChessState state) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChessScreen(
          store: store,
          matchId: id,
          initialState: state,
        ),
      ),
    );
  }

  void _openSnakes(
      BuildContext context, String id, SnakesLaddersState state) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SnakesLaddersScreen(
          store: store,
          matchId: id,
          initialState: state,
        ),
      ),
    );
  }

  void _resume(BuildContext context, SavedMatch match) {
    try {
      switch (match.game) {
        case GameId.ludo:
          _openLudo(context, match.id, LudoState.fromJson(match.stateJson));
        case GameId.carrom:
          _openCarrom(
              context, match.id, CarromState.fromJson(match.stateJson));
        case GameId.chess:
          _openChess(context, match.id, ChessState.fromJson(match.stateJson));
        case GameId.snakesLadders:
          _openSnakes(context, match.id,
              SnakesLaddersState.fromJson(match.stateJson));
      }
    } catch (_) {
      store.removeSavedMatch(match.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final isHindi = store.settings.language == AppLanguage.hi;
        return MaterialApp(
          title: 'Baithak',
          debugShowCheckedModeBanner: false,
          themeMode: store.settings.themeMode,
          theme: BaithakTheme.build(
            brightness: Brightness.light,
            isHindi: isHindi,
          ),
          darkTheme: BaithakTheme.build(
            brightness: Brightness.dark,
            isHindi: isHindi,
          ),
          home: Builder(
            builder: (navCtx) => HomeScreen(
              store: store,
              onResumeMatch: (m) => _resume(navCtx, m),
              onStartLudo: (seats, rules) => _openLudo(
                navCtx,
                generateMatchId(GameId.ludo),
                LudoState.initial(seats: seats, rules: rules),
              ),
              onStartCarrom: (seats, rules) => _openCarrom(
                navCtx,
                generateMatchId(GameId.carrom),
                CarromState.initial(seats: seats, rules: rules),
              ),
              onStartChess: (seats, rules) => _openChess(
                navCtx,
                generateMatchId(GameId.chess),
                ChessState.initial(seats: seats, rules: rules),
              ),
              onStartSnakes: (seats, rules) => _openSnakes(
                navCtx,
                generateMatchId(GameId.snakesLadders),
                SnakesLaddersState.initial(seats: seats, rules: rules),
              ),
            ),
          ),
        );
      },
    );
  }
}
