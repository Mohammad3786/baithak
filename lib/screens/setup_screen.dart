import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/strings.dart';
import '../services/audio_service.dart';
import '../storage/baithak_store.dart';
import '../theme/baithak_theme.dart';
import '../widgets/editorial_widgets.dart';
import '../widgets/tutorial_sheet.dart';

/// Clean, fast pre-match setup: seats (Person / Computer), levels, and house rules.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.game,
    required this.store,
    required this.onStartLudo,
    required this.onStartCarrom,
    required this.onStartChess,
    required this.onStartSnakes,
  });

  final GameId game;
  final BaithakStore store;
  final void Function(List<SeatConfig> seats, LudoRules rules) onStartLudo;
  final void Function(List<SeatConfig> seats, CarromRules rules) onStartCarrom;
  final void Function(List<SeatConfig> seats, ChessRules rules) onStartChess;
  final void Function(List<SeatConfig> seats, SnakesLaddersRules rules)
      onStartSnakes;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _playerCount = 2;
  bool _teamMode = false;
  late List<TextEditingController> _nameControllers;
  late List<SeatKind> _kinds;
  late List<BotLevel> _levels;

  // Game-specific toggles
  bool _ludoQuick = false;
  bool _threeSixes = true;
  bool _safeStars = true;
  bool _sixToExit = true;
  CarromMode _carromMode = CarromMode.classic;
  int _carromTarget = 120;
  ChessTimeControl _chessClock = ChessTimeControl.untimed;
  bool _chessFlip = true;
  bool _snakesExtraSix = false;

  @override
  void initState() {
    super.initState();
    final hi = widget.store.settings.language == AppLanguage.hi;
    final defaultNames = hi
        ? ['खिलाड़ी 1', 'खिलाड़ी 2', 'खिलाड़ी 3', 'खिलाड़ी 4']
        : ['Player 1', 'Player 2', 'Player 3', 'Player 4'];

    _nameControllers = [
      for (var i = 0; i < 4; i++) TextEditingController(text: defaultNames[i]),
    ];
    _kinds = [
      SeatKind.human,
      SeatKind.computer,
      SeatKind.computer,
      SeatKind.computer,
    ];
    _levels = List.filled(4, BotLevel.medium);

    if (widget.game == GameId.ludo) {
      _playerCount = 2;
    } else if (widget.game == GameId.snakesLadders) {
      _playerCount = 2;
    } else {
      _playerCount = 2;
    }
  }

  @override
  void dispose() {
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  List<int> _playerCountOptions() {
    switch (widget.game) {
      case GameId.ludo:
        return [2, 3, 4];
      case GameId.carrom:
        return [2, 4];
      case GameId.chess:
        return [2];
      case GameId.snakesLadders:
        return [2, 3, 4];
    }
  }

  List<BotLevel> _botLevelOptions() {
    if (widget.game == GameId.chess) return BotLevel.values;
    return [BotLevel.easy, BotLevel.medium, BotLevel.hard];
  }

  void _start() {
    AudioService.instance.play(BaithakSound.woodTap, volume: 0.55);
    AudioService.instance.hapticMedium();
    final s = widget.store.strings;
    final seats = <SeatConfig>[];
    for (var i = 0; i < _playerCount; i++) {
      final rawName = _nameControllers[i].text.trim();
      final fallback = _kinds[i] == SeatKind.computer
          ? '${s.computer} ${i + 1}'
          : '${s.person} ${i + 1}';
      seats.add(SeatConfig(
        index: i,
        name: rawName.isEmpty ? fallback : rawName,
        kind: _kinds[i],
        level: _levels[i],
        team: (_teamMode || (widget.game == GameId.carrom && _playerCount == 4))
            ? (i.isEven ? 0 : 1)
            : i,
      ));
    }

    Navigator.of(context).pop();
    switch (widget.game) {
      case GameId.ludo:
        widget.onStartLudo(
          seats,
          LudoRules(
            isQuickMode: _ludoQuick,
            teamMode: _teamMode && _playerCount == 4,
            threeSixesForfeit: _threeSixes,
            safeStarsEnabled: _safeStars,
            requireSixToExit: _sixToExit,
          ),
        );
      case GameId.carrom:
        widget.onStartCarrom(
          seats,
          CarromRules(
            mode: _carromMode,
            teamMode: _playerCount == 4,
            targetScore: _carromTarget,
          ),
        );
      case GameId.chess:
        widget.onStartChess(
          seats,
          ChessRules(
            timeControl: _chessClock,
            flipBoardInPassAndPlay: _chessFlip,
          ),
        );
      case GameId.snakesLadders:
        widget.onStartSnakes(
          seats,
          SnakesLaddersRules(extraTurnOnSix: _snakesExtraSix),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final s = widget.store.strings;
    final countOpts = _playerCountOptions();
    final seatColors = widget.game == GameId.ludo
        ? LudoBoard.colorsForPlayerCount(_playerCount)
        : [0, 1, 2, 3];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.gameName(widget.game)),
        actions: [
          TextButton.icon(
            onPressed: () => showTutorialSheet(
              context: context,
              strings: s,
              game: widget.game,
            ),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: Text(s.howToPlay),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      GameBoardPreview(game: widget.game, height: 120),
                      const SizedBox(height: 18),
                      Text(s.matchSetup, style: context.bt.headlineMedium),
                      const SizedBox(height: 4),
                      Text(s.gameSubtitle(widget.game),
                          style: context.bt.bodyMedium),
                      const SizedBox(height: 20),

                      // Player count selector
                      if (countOpts.length > 1) ...[
                        Text(s.players, style: context.bt.titleSmall),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final n in countOpts)
                              _ChoicePill(
                                label: (widget.game == GameId.carrom && n == 4)
                                    ? s.teams2v2
                                    : '$n ${s.players}',
                                selected: _playerCount == n &&
                                    !(widget.game == GameId.ludo &&
                                        n == 4 &&
                                        _teamMode),
                                onTap: () {
                                  AudioService.instance.hapticSelection();
                                  setState(() {
                                    _playerCount = n;
                                    _teamMode = (widget.game == GameId.carrom && n == 4);
                                  });
                                },
                              ),
                            if (widget.game == GameId.ludo)
                              _ChoicePill(
                                label: s.teams2v2,
                                selected: _playerCount == 4 && _teamMode,
                                onTap: () {
                                  AudioService.instance.hapticSelection();
                                  setState(() {
                                    _playerCount = 4;
                                    _teamMode = true;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 22),
                      ],

                      // Seat configuration cards
                      for (var i = 0; i < _playerCount; i++) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.surfaceElevated,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  if (widget.game == GameId.chess)
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: i == 0
                                            ? const Color(0xFFFAF5EC)
                                            : const Color(0xFF28221D),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: c.woodMid, width: 1.4),
                                      ),
                                    )
                                  else
                                    TokenGlyph(
                                      color: c.seatColor(seatColors[i]),
                                      shape:
                                          BaithakColors.seatShape(seatColors[i]),
                                      size: 24,
                                    ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextField(
                                      controller: _nameControllers[i],
                                      style: context.bt.bodyLarge,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: widget.game == GameId.chess
                                            ? (i == 0 ? s.white : s.black)
                                            : '${s.person} ${i + 1}',
                                        border: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                vertical: 6),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _KindToggle(
                                    isComputer: _kinds[i] == SeatKind.computer,
                                    personLabel: s.person,
                                    computerLabel: s.computer,
                                    onChanged: (isBot) {
                                      AudioService.instance.hapticSelection();
                                      setState(() {
                                        _kinds[i] = isBot
                                            ? SeatKind.computer
                                            : SeatKind.human;
                                      });
                                    },
                                  ),
                                ],
                              ),
                              if (_kinds[i] == SeatKind.computer &&
                                  widget.game != GameId.snakesLadders) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final lvl in _botLevelOptions())
                                        _MiniChip(
                                          label: widget.game == GameId.chess
                                              ? '${s.levelLabel(lvl)} · ${ChessBot.eloForLevel(lvl)}'
                                              : s.levelLabel(lvl),
                                          selected: _levels[i] == lvl,
                                          onTap: () {
                                            AudioService.instance
                                                .hapticSelection();
                                            setState(() => _levels[i] = lvl);
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                              if ((_teamMode ||
                                      (widget.game == GameId.carrom &&
                                          _playerCount == 4)) &&
                                  widget.game != GameId.chess) ...[
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${s.team} ${i.isEven ? 'A' : 'B'}',
                                    style: context.bt.labelSmall,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),
                      Text(s.houseRules, style: context.bt.titleSmall),
                      const SizedBox(height: 10),
                      _buildHouseRules(s, c),
                    ],
                  ),
                ),

                // Sticky bottom start button
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  decoration: BoxDecoration(
                    color: c.bg,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _start,
                      child: Text(s.startMatch),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHouseRules(dynamic s, BaithakColors c) {
    final children = <Widget>[];
    switch (widget.game) {
      case GameId.ludo:
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 10,
              children: [
                _ChoicePill(
                  label: s.classic,
                  selected: !_ludoQuick,
                  onTap: () => setState(() => _ludoQuick = false),
                ),
                _ChoicePill(
                  label: s.quick,
                  selected: _ludoQuick,
                  onTap: () => setState(() => _ludoQuick = true),
                ),
              ],
            ),
          ),
        );
        children.addAll([
          _RuleSwitch(
            title: s.sixToExit,
            value: _sixToExit,
            onChanged: (v) => setState(() => _sixToExit = v),
          ),
          _RuleSwitch(
            title: s.threeSixesForfeit,
            value: _threeSixes,
            onChanged: (v) => setState(() => _threeSixes = v),
          ),
          _RuleSwitch(
            title: s.safeStars,
            value: _safeStars,
            onChanged: (v) => setState(() => _safeStars = v),
          ),
        ]);
      case GameId.carrom:
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 10,
              children: [
                _ChoicePill(
                  label: s.classic,
                  selected: _carromMode == CarromMode.classic,
                  onTap: () => setState(() => _carromMode = CarromMode.classic),
                ),
                _ChoicePill(
                  label: s.freestyle,
                  selected: _carromMode == CarromMode.freestyle,
                  onTap: () =>
                      setState(() => _carromMode = CarromMode.freestyle),
                ),
              ],
            ),
          ),
        );
        if (_carromMode == CarromMode.freestyle) {
          children.add(
            Wrap(
              spacing: 8,
              children: [
                for (final pts in [80, 120, 160])
                  _ChoicePill(
                    label: '$pts',
                    selected: _carromTarget == pts,
                    onTap: () => setState(() => _carromTarget = pts),
                  ),
              ],
            ),
          );
        }
      case GameId.chess:
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tc in ChessTimeControl.presets)
                  _ChoicePill(
                    label: tc.isTimed ? tc.label : s.untimed,
                    selected: _chessClock.label == tc.label,
                    onTap: () => setState(() => _chessClock = tc),
                  ),
              ],
            ),
          ),
        );
        children.add(
          _RuleSwitch(
            title: s.flipBoard,
            value: _chessFlip,
            onChanged: (v) => setState(() => _chessFlip = v),
          ),
        );
      case GameId.snakesLadders:
        children.add(
          _RuleSwitch(
            title: s.extraTurnOnSix,
            value: _snakesExtraSix,
            onChanged: (v) => setState(() => _snakesExtraSix = v),
          ),
        );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.ink : c.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? c.ink : c.border),
        ),
        child: Text(
          label,
          style: context.bt.labelMedium?.copyWith(
            color: selected ? c.bg : c.ink,
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? c.accent : c.border),
        ),
        child: Text(
          label,
          style: context.bt.labelSmall?.copyWith(
            color: selected ? c.accent : c.inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _KindToggle extends StatelessWidget {
  const _KindToggle({
    required this.isComputer,
    required this.personLabel,
    required this.computerLabel,
    required this.onChanged,
  });

  final bool isComputer;
  final String personLabel;
  final String computerLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _seg(context, personLabel, !isComputer, () => onChanged(false), c),
          _seg(context, computerLabel, isComputer, () => onChanged(true), c),
        ],
      ),
    );
  }

  Widget _seg(BuildContext context, String text, bool active,
      VoidCallback onTap, BaithakColors c) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? c.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: active ? Border.all(color: c.border) : null,
        ),
        child: Text(
          text,
          style: context.bt.labelSmall?.copyWith(
            color: active ? c.ink : c.inkFaint,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _RuleSwitch extends StatelessWidget {
  const _RuleSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.bt.bodyLarge)),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
