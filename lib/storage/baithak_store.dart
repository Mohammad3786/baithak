import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';
import '../services/audio_service.dart';

/// User preferences stored locally on device.
class AppSettings {
  const AppSettings({
    this.language = AppLanguage.en,
    this.themeMode = ThemeMode.light,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.reducedMotion = false,
    this.chessBoardStyle = 0,
  });

  final AppLanguage language;
  final ThemeMode themeMode;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool reducedMotion;
  final int chessBoardStyle; // 0 = Walnut, 1 = Tournament Green, 2 = Slate

  AppSettings copyWith({
    AppLanguage? language,
    ThemeMode? themeMode,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? reducedMotion,
    int? chessBoardStyle,
  }) {
    return AppSettings(
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      chessBoardStyle: chessBoardStyle ?? this.chessBoardStyle,
    );
  }

  Map<String, dynamic> toJson() => {
        'language': language.name,
        'themeMode': themeMode.name,
        'soundEnabled': soundEnabled,
        'hapticsEnabled': hapticsEnabled,
        'reducedMotion': reducedMotion,
        'chessBoardStyle': chessBoardStyle,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      language: AppLanguage.values.byName(json['language'] as String? ?? 'en'),
      themeMode: ThemeMode.values.byName(json['themeMode'] as String? ?? 'light'),
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      reducedMotion: json['reducedMotion'] as bool? ?? false,
      chessBoardStyle: json['chessBoardStyle'] as int? ?? 0,
    );
  }
}

/// Active match autosaved after every roll and move.
class SavedMatch {
  const SavedMatch({
    required this.id,
    required this.game,
    required this.updatedAtMs,
    required this.summary,
    required this.seats,
    required this.stateJson,
  });

  final String id;
  final GameId game;
  final int updatedAtMs;
  final String summary; // e.g. "Turn 12 · Asha vs Computer"
  final List<SeatConfig> seats;
  final Map<String, dynamic> stateJson;

  Map<String, dynamic> toJson() => {
        'id': id,
        'game': game.name,
        'updatedAtMs': updatedAtMs,
        'summary': summary,
        'seats': seats.map((s) => s.toJson()).toList(),
        'stateJson': stateJson,
      };

  factory SavedMatch.fromJson(Map<String, dynamic> json) {
    return SavedMatch(
      id: json['id'] as String,
      game: GameId.values.byName(json['game'] as String),
      updatedAtMs: json['updatedAtMs'] as int? ?? 0,
      summary: json['summary'] as String? ?? '',
      seats: (json['seats'] as List? ?? const [])
          .map((e) => SeatConfig.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      stateJson: Map<String, dynamic>.from(json['stateJson'] as Map? ?? const {}),
    );
  }
}

/// Finished match record stored in local history.
class MatchHistoryEntry {
  const MatchHistoryEntry({
    required this.id,
    required this.game,
    required this.finishedAtMs,
    required this.seats,
    required this.winnerLabel,
    required this.isDraw,
    required this.botLevel,
  });

  final String id;
  final GameId game;
  final int finishedAtMs;
  final List<String> seats;
  final String winnerLabel;
  final bool isDraw;
  final int? botLevel;

  Map<String, dynamic> toJson() => {
        'id': id,
        'game': game.name,
        'finishedAtMs': finishedAtMs,
        'seats': seats,
        'winnerLabel': winnerLabel,
        'isDraw': isDraw,
        'botLevel': botLevel,
      };

  factory MatchHistoryEntry.fromJson(Map<String, dynamic> json) {
    return MatchHistoryEntry(
      id: json['id'] as String,
      game: GameId.values.byName(json['game'] as String),
      finishedAtMs: json['finishedAtMs'] as int? ?? 0,
      seats: (json['seats'] as List? ?? const []).cast<String>(),
      winnerLabel: json['winnerLabel'] as String? ?? '',
      isDraw: json['isDraw'] as bool? ?? false,
      botLevel: json['botLevel'] as int?,
    );
  }
}

/// Aggregated stat bucket keyed by (game, level).
class GameStatBucket {
  const GameStatBucket({
    required this.game,
    required this.level, // 0 = pass-and-play, 1..5 = computer tier
    this.played = 0,
    this.won = 0,
  });

  final GameId game;
  final int level;
  final int played;
  final int won;

  String get key => '${game.name}_$level';

  GameStatBucket increment({required bool didWin}) => GameStatBucket(
        game: game,
        level: level,
        played: played + 1,
        won: won + (didWin ? 1 : 0),
      );

  Map<String, dynamic> toJson() => {
        'game': game.name,
        'level': level,
        'played': played,
        'won': won,
      };

  factory GameStatBucket.fromJson(Map<String, dynamic> json) => GameStatBucket(
        game: GameId.values.byName(json['game'] as String),
        level: json['level'] as int? ?? 0,
        played: json['played'] as int? ?? 0,
        won: json['won'] as int? ?? 0,
      );
}

/// Local-only persistence controller built on SharedPreferences.
/// Zero network requests; works identically on Android, Linux, and Web.
class BaithakStore extends ChangeNotifier {
  static const _kSettings = 'baithak_settings_v1';
  static const _kSavedMatches = 'baithak_saved_matches_v1';
  static const _kHistory = 'baithak_history_v1';
  static const _kStats = 'baithak_stats_v1';
  static const _kChessRating = 'baithak_chess_rating_v1';

  SharedPreferences? _prefs;

  AppSettings settings = const AppSettings();
  List<SavedMatch> savedMatches = [];
  List<MatchHistoryEntry> history = [];
  Map<String, GameStatBucket> stats = {};
  int chessRating = 1000;

  S get strings => S(settings.language);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _load();
    AudioService.instance.soundEnabled = settings.soundEnabled;
    AudioService.instance.hapticsEnabled = settings.hapticsEnabled;
    notifyListeners();
  }

  void _load() {
    final p = _prefs;
    if (p == null) return;
    chessRating = p.getInt(_kChessRating) ?? 1000;

    final settingsStr = p.getString(_kSettings);
    if (settingsStr != null) {
      try {
        settings = AppSettings.fromJson(
            Map<String, dynamic>.from(jsonDecode(settingsStr) as Map));
      } catch (_) {}
    }

    final savedStr = p.getString(_kSavedMatches);
    if (savedStr != null) {
      try {
        final list = jsonDecode(savedStr) as List;
        savedMatches = list
            .map((e) => SavedMatch.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList()
          ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
      } catch (_) {
        savedMatches = [];
      }
    }

    final histStr = p.getString(_kHistory);
    if (histStr != null) {
      try {
        final list = jsonDecode(histStr) as List;
        history = list
            .map((e) =>
                MatchHistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList()
          ..sort((a, b) => b.finishedAtMs.compareTo(a.finishedAtMs));
      } catch (_) {
        history = [];
      }
    }

    final statsStr = p.getString(_kStats);
    if (statsStr != null) {
      try {
        final map = jsonDecode(statsStr) as Map;
        stats = {
          for (final entry in map.entries)
            entry.key as String: GameStatBucket.fromJson(
                Map<String, dynamic>.from(entry.value as Map)),
        };
      } catch (_) {
        stats = {};
      }
    }
  }

  Future<void> updateSettings(AppSettings next) async {
    settings = next;
    AudioService.instance.soundEnabled = next.soundEnabled;
    AudioService.instance.hapticsEnabled = next.hapticsEnabled;
    notifyListeners();
    await _prefs?.setString(_kSettings, jsonEncode(next.toJson()));
  }

  Future<void> saveMatch(SavedMatch match) async {
    savedMatches.removeWhere((m) => m.id == match.id);
    // Keep at most one active resume slot per match ID, newest first (cap 8).
    savedMatches.insert(0, match);
    if (savedMatches.length > 8) {
      savedMatches = savedMatches.sublist(0, 8);
    }
    notifyListeners();
    await _prefs?.setString(
      _kSavedMatches,
      jsonEncode(savedMatches.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> removeSavedMatch(String id) async {
    savedMatches.removeWhere((m) => m.id == id);
    notifyListeners();
    await _prefs?.setString(
      _kSavedMatches,
      jsonEncode(savedMatches.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> recordCompletedMatch({
    required String matchId,
    required GameId game,
    required List<SeatConfig> seats,
    required String winnerLabel,
    required bool humanWon,
    bool isDraw = false,
  }) async {
    // Remove from Resume list once finished.
    savedMatches.removeWhere((m) => m.id == matchId);
    final botSeat = seats.cast<SeatConfig?>().firstWhere(
          (s) => s!.isComputer,
          orElse: () => null,
        );
    final levelKey = botSeat?.level.tier ?? 0;

    final entry = MatchHistoryEntry(
      id: matchId,
      game: game,
      finishedAtMs: DateTime.now().millisecondsSinceEpoch,
      seats: seats.map((s) => s.name).toList(),
      winnerLabel: winnerLabel,
      isDraw: isDraw,
      botLevel: botSeat?.level.tier,
    );
    history.insert(0, entry);
    if (history.length > 60) history = history.sublist(0, 60);

    final bucketKey = '${game.name}_$levelKey';
    final existing =
        stats[bucketKey] ?? GameStatBucket(game: game, level: levelKey);
    stats[bucketKey] = existing.increment(didWin: humanWon && !isDraw);

    notifyListeners();
    await Future.wait([
      _prefs?.setString(
            _kSavedMatches,
            jsonEncode(savedMatches.map((m) => m.toJson()).toList()),
          ) ??
          Future.value(),
      _prefs?.setString(
            _kHistory,
            jsonEncode(history.map((h) => h.toJson()).toList()),
          ) ??
          Future.value(),
      _prefs?.setString(
            _kStats,
            jsonEncode(stats.map((k, v) => MapEntry(k, v.toJson()))),
          ) ??
          Future.value(),
    ]);
  }

  Future<int> updateChessRating({
    required int opponentRating,
    required double score, // 1.0 = win, 0.5 = draw, 0.0 = loss
  }) async {
    final prev = chessRating;
    chessRating = ChessBot.updateElo(
      currentRating: prev,
      opponentRating: opponentRating,
      score: score,
    );
    notifyListeners();
    await _prefs?.setInt(_kChessRating, chessRating);
    return chessRating - prev;
  }

  Future<void> resetAll() async {
    savedMatches = [];
    history = [];
    stats = {};
    chessRating = 1000;
    settings = const AppSettings();
    AudioService.instance.soundEnabled = true;
    AudioService.instance.hapticsEnabled = true;
    notifyListeners();
    await _prefs?.clear();
  }
}
