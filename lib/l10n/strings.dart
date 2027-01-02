import 'package:game_core/game_core.dart';

/// App languages supported at launch per PRD.
enum AppLanguage {
  en,
  hi,
}

/// Complete English & Hindi copy for Baithak.
/// Plain, warm, calm tone: "Your game is saved."
class S {
  const S(this.lang);

  final AppLanguage lang;

  bool get hi => lang == AppLanguage.hi;

  String t(String en, String hindi) => hi ? hindi : en;

  // Brand & Home
  String get appName => t('Baithak', 'बैठक');
  String get tagline => t(
        'Four classics. Offline. No ads.',
        'चार क्लासिक खेल। ऑफ़लाइन। बिना विज्ञापन।',
      );
  String get resume => t('Resume', 'फिर से शुरू करें');
  String get chooseGame => t('Choose a game', 'कोई खेल चुनें');
  String get savedQuietly => t('Your game is saved.', 'आपका खेल सहेजा गया है।');
  String get offlineBadge => t('Offline · Fair dice · Free', 'ऑफ़लाइन · निष्पक्ष पासा · मुफ़्त');
  String get turnShort => t('Turn', 'बारी');
  String get statsAndHistory => t('Stats & history', 'आँकड़े और इतिहास');
  String get settings => t('Settings', 'सेटिंग्स');
  String get discard => t('Discard', 'हटाएँ');
  String get continueGame => t('Continue', 'जारी रखें');

  // Game names & descriptions
  String gameName(GameId id) {
    switch (id) {
      case GameId.ludo:
        return t('Ludo', 'लूडो');
      case GameId.carrom:
        return t('Carrom', 'कैरम');
      case GameId.chess:
        return t('Chess', 'शतरंज');
      case GameId.snakesLadders:
        return t('Snakes & Ladders', 'साँप-सीढ़ी');
    }
  }

  String gameSubtitle(GameId id) {
    switch (id) {
      case GameId.ludo:
        return t('2, 3, 4 or 2 v 2 · Fair dice', '2, 3, 4 या 2v2 · निष्पक्ष पासा');
      case GameId.carrom:
        return t('Classic & Freestyle · Real physics', 'क्लासिक व फ़्रीस्टाइल · असली फ़िज़िक्स');
      case GameId.chess:
        return t('Full FIDE rules · 5 levels', 'पूरे फ़ीडे नियम · 5 स्तर');
      case GameId.snakesLadders:
        return t('100 squares · Exact finish', '100 खाने · सटीक जीत');
    }
  }

  String gameTag(GameId id) {
    switch (id) {
      case GameId.ludo:
        return t('Classic & Quick', 'क्लासिक व क्विक');
      case GameId.carrom:
        return t('Queen & Cover', 'रानी व कवर');
      case GameId.chess:
        return t('Timed & Untimed', 'समयबद्ध व असीमित');
      case GameId.snakesLadders:
        return t('2 to 4 players', '2 से 4 खिलाड़ी');
    }
  }

  // Setup
  String get matchSetup => t('Set up your table', 'अपनी मेज़ सजाएँ');
  String get players => t('Players', 'खिलाड़ी');
  String get mode => t('Mode', 'मोड');
  String get houseRules => t('House rules', 'खेल के नियम');
  String get startMatch => t('Start match', 'खेल शुरू करें');
  String get person => t('Person', 'खिलाड़ी');
  String get computer => t('Computer', 'कंप्यूटर');
  String get team => t('Team', 'टीम');
  String get white => t('White', 'सफ़ेद');
  String get black => t('Black', 'काला');
  String get classic => t('Classic', 'क्लासिक');
  String get quick => t('Quick', 'क्विक');
  String get freestyle => t('Freestyle', 'फ़्रीस्टाइल');
  String get teams2v2 => t('2 v 2 Teams', '2 बनाम 2 टीम');
  String get threeSixesForfeit =>
      t('Three 6s forfeit the turn', 'लगातार तीन 6 पर बारी रद्द');
  String get safeStars => t('Star squares are safe', 'तारे वाले खाने सुरक्षित');
  String get sixToExit => t('6 needed to leave base', 'बाहर निकलने के लिए 6 ज़रूरी');
  String get extraTurnOnSix =>
      t('Extra turn on rolling a 6', '6 आने पर एक और बारी');
  String get flipBoard =>
      t('Flip board between turns', 'बारी के बाद बोर्ड घुमाएँ');
  String get timeControl => t('Clock', 'घड़ी');
  String get untimed => t('Untimed', 'असीमित');
  String get playerName => t('Name', 'नाम');
  String get targetPoints => t('Target score', 'लक्ष्य अंक');

  String levelLabel(BotLevel level) {
    switch (level) {
      case BotLevel.easy:
        return t('Easy', 'आसान');
      case BotLevel.medium:
        return t('Medium', 'मध्यम');
      case BotLevel.hard:
        return t('Hard', 'कठिन');
      case BotLevel.expert:
        return t('Expert', 'दक्ष');
      case BotLevel.master:
        return t('Master', 'मास्टर');
    }
  }

  // Common in-game
  String get menu => t('Menu', 'मेनू');
  String get backHome => t('Home', 'होम');
  String get diceHistory => t('Dice history', 'पासे का इतिहास');
  String get howToPlay => t('How to play', 'कैसे खेलें');
  String get handToComputer => t('Hand seat to computer', 'सीट कंप्यूटर को दें');
  String get handToPerson => t('Take seat back', 'सीट वापस लें');
  String get restartMatch => t('Restart match', 'खेल फिर से शुरू करें');
  String get resign => t('Resign', 'हार मानें');
  String get undo => t('Undo', 'पीछे');
  String get hint => t('Hint', 'संकेत');
  String get flip => t('Flip', 'पलटें');
  String get rollDice => t('Roll', 'पासा फेंकें');
  String get rolling => t('Rolling…', 'घूम रहा है…');
  String get thinking => t('Thinking…', 'सोच रहा है…');
  String get tapToken => t('Tap a highlighted token', 'चमकती गोटी चुनें');
  String get noMovesPass => t('No legal moves — passing turn', 'कोई चाल नहीं — बारी आगे');
  String get extraTurn => t('Extra turn', 'एक और बारी');
  String get captured => t('Captured a token', 'गोटी काटी गई');
  String get reachedHome => t('Token reached home', 'गोटी घर पहुँची');
  String get threeSixes => t('Three 6s — turn forfeited', 'तीन 6 — बारी रद्द');
  String get wonMatch => t('wins the match', 'ने खेल जीता');
  String get teamWins => t('Team wins', 'टीम की जीत');
  String get draw => t('Draw', 'ड्रॉ');
  String get playAgain => t('Play again', 'फिर खेलें');
  String get close => t('Close', 'बंद करें');
  String get cancel => t('Cancel', 'रद्द करें');
  String get confirm => t('Confirm', 'पक्का करें');
  String get saved => t('Saved', 'सहेजा गया');
  String get yourTurn => t('Your turn', 'आपकी बारी');

  // Carrom specific
  String get dragStrikerHint =>
      t('Slide along baseline, then pull back to flick', 'बेसलाइन पर खिसकाएँ, पीछे खींचकर मारें');
  String get coverQueenNotice =>
      t('Cover the Queen with one of your coins', 'अपनी एक गोटी से रानी कवर करें');
  String get foulNotice =>
      t('Foul — striker pocketed. One coin returned.', 'फ़ाउल — स्ट्राइकर गिरा। एक गोटी लौटाई गई।');
  String get queenCovered =>
      t('Queen covered! +50 points', 'रानी कवर हो गई! +50 अंक');
  String get queenReturned =>
      t('Queen not covered — returned to center', 'रानी कवर नहीं हुई — बीच में लौटी');
  String get queenLabel => t('Queen', 'रानी');
  String get power => t('Power', 'ताक़त');
  String get resetStriker => t('Center striker', 'स्ट्राइकर बीच में');
  String get turnBoard => t('Turn board', 'बोर्ड घुमाएँ');
  String get autoTurnBoard => t('Auto-turn board', 'अपने-आप बोर्ड घुमाएँ');

  // Chess specific
  String get check => t('Check', 'शह');
  String get checkmate => t('Checkmate', 'शह और मात');
  String get stalemate => t('Stalemate', 'गतिरोध (ड्रॉ)');
  String get repetition => t('Threefold repetition', 'तिहरा दोहराव');
  String get insufficientMaterial => t('Insufficient material', 'अपर्याप्त मोहरे');
  String get fiftyMoveRule => t('50-move rule', '50-चाल नियम');
  String get timeout => t('Time out', 'समय समाप्त');
  String get resignation => t('Resigned', 'हार मान ली');
  String get promotePawn => t('Promote pawn', 'प्यादा पदोन्नत करें');
  String get moves => t('Moves', 'चालें');
  String get noMovesYet => t('No moves yet', 'अभी कोई चाल नहीं');
  String get rating => t('Rating', 'रेटिंग');
  String get boardTheme => t('Board style', 'बोर्ड शैली');
  String get evalEqual => t('Equal position', 'बराबर स्थिति');
  String get evalWhite => t('White leads', 'सफ़ेद आगे');
  String get evalBlack => t('Black leads', 'काला आगे');
  String get newGame => t('New game', 'नया खेल');
  String get moveList => t('Move history', 'चालों की सूची');

  // Snakes & Ladders specific
  String get climbedLadder => t('Climbed a ladder', 'सीढ़ी चढ़ी');
  String get bittenBySnake => t('Slid down a snake', 'साँप ने काटा');
  String get exactNeeded =>
      t('Exact roll needed to finish on 100', '100 पर पहुँचने के लिए सटीक अंक चाहिए');
  String get square => t('Square', 'खाना');

  // Dice history
  String get fairDiceNote => t(
        'Every roll uses your device’s secure random generator and is saved before showing. No adjustments for streaks, seats, or position.',
        'हर पासा आपके डिवाइस के सुरक्षित रैंडम जनरेटर से चलता है और दिखाने से पहले सहेजा जाता है। किसी बारी या स्थिति के लिए कोई बदलाव नहीं।',
      );
  String get distribution => t('Roll distribution', 'अंकों का वितरण');
  String get noRollsYet => t('No rolls yet in this match.', 'इस खेल में अभी कोई पासा नहीं फेंका गया।');
  String get totalRolls => t('rolls', 'चालें');
  String diceNoteLabel(String? note) {
    if (note == null) return '';
    if (note == 'three_sixes_forfeit') return t('3rd 6 — forfeit', 'तीसरा 6 — रद्द');
    if (note == 'capture') return t('Captured', 'काटा');
    if (note == 'home') return t('Home', 'घर पहुँची');
    if (note == 'exit') return t('Left base', 'बाहर निकली');
    if (note == 'finish') return t('Reached 100', '100 पहुँचे');
    if (note == 'exact_needed') return t('Overshot', 'अधिक आया');
    if (note.startsWith('ladder:')) {
      return '${t('Ladder', 'सीढ़ी')} ${note.substring(7)}';
    }
    if (note.startsWith('snake:')) {
      return '${t('Snake', 'साँप')} ${note.substring(6)}';
    }
    return note;
  }

  // Stats & History
  String get personalStats => t('Personal stats', 'व्यक्तिगत आँकड़े');
  String get recentMatches => t('Recent matches', 'पिछले खेल');
  String get played => t('Played', 'खेले');
  String get won => t('Won', 'जीते');
  String get winRate => t('Win rate', 'जीत दर');
  String get noMatchesYet =>
      t('Finish a match to see your history here.', 'इतिहास देखने के लिए कोई खेल पूरा करें।');
  String get winnerLabel => t('Winner', 'विजेता');
  String get storedLocally =>
      t('Stored only on this device.', 'केवल इसी डिवाइस पर सहेजा गया है।');

  // Settings
  String get language => t('Language', 'भाषा');
  String get theme => t('Appearance', 'दिखावट');
  String get themeLight => t('Ivory', 'हाथीदाँत (हल्का)');
  String get themeDark => t('Charcoal', 'चारकोल (गहरा)');
  String get themeSystem => t('System', 'सिस्टम');
  String get sound => t('Sound', 'आवाज़');
  String get soundDesc => t('Wood, dice, and coin clicks', 'लकड़ी, पासा और गोटी की आवाज़');
  String get haptics => t('Light haptics', 'हल्का कंपन');
  String get hapticsDesc => t('Subtle tap on moves and rolls', 'चाल और पासे पर हल्का स्पर्श');
  String get reducedMotion => t('Reduced motion', 'कम एनीमेशन');
  String get reducedMotionDesc => t('Gentler, shorter transitions', 'शांत और छोटे बदलाव');
  String get privacyTitle => t('Privacy & fairness', 'गोपनीयता और निष्पक्षता');
  String get privacyBody => t(
        'Baithak has no accounts, no ads, no analytics, and makes zero network requests. Names typed for seats stay on this device.',
        'बैठक में कोई अकाउंट, विज्ञापन, या ट्रैकिंग नहीं है, और यह इंटरनेट का उपयोग नहीं करता। खिलाड़ियों के नाम इसी डिवाइस पर रहते हैं।',
      );
  String get resetAll => t('Reset all saved data', 'सारा डेटा मिटाएँ');
  String get resetConfirmTitle => t('Erase all saved data?', 'सारा सहेजा गया डेटा मिटाएँ?');
  String get resetConfirmBody => t(
        'This removes saved matches, match history, stats, and preferences on this device.',
        'इससे इस डिवाइस के सहेजे खेल, इतिहास, आँकड़े और सेटिंग्स हट जाएँगी।',
      );
  String get resetDone => t('All saved data erased.', 'सारा सहेजा गया डेटा मिटा दिया गया।');

  // Interactive Tutorials (3 calm steps per game)
  List<({String title, String body})> tutorialSteps(GameId id) {
    switch (id) {
      case GameId.ludo:
        return [
          (
            title: t('Roll to begin', 'पासा फेंककर शुरू करें'),
            body: t(
              'In Classic mode, roll a 6 to bring a token out of base. Every roll is fair and recorded in Dice History.',
              'क्लासिक मोड में गोटी बाहर निकालने के लिए 6 लाएँ। हर पासा निष्पक्ष है और इतिहास में दर्ज होता है।',
            ),
          ),
          (
            title: t('Stars keep you safe', 'तारे वाले खाने सुरक्षित हैं'),
            body: t(
              'Land on an opponent outside a safe square to send them home and earn an extra turn. Three 6s in a row forfeit the turn.',
              'सुरक्षित खाने के बाहर विरोधी की गोटी काटें और एक अतिरिक्त बारी पाएँ। लगातार तीन 6 आने पर बारी रद्द होती है।',
            ),
          ),
          (
            title: t('Race to center', 'केंद्र तक पहुँचें'),
            body: t(
              'Bring all your tokens around the ring and up your colored lane into the center to win. Each color also has a unique shape.',
              'अपनी सभी गोटियाँ रंगीन रास्ते से केंद्र में पहुँचाकर जीतें। आसानी के लिए हर रंग का अलग आकार भी है।',
            ),
          ),
        ];
      case GameId.carrom:
        return [
          (
            title: t('Place your striker', 'स्ट्राइकर रखें'),
            body: t(
              'Use the slider or drag the striker along your baseline to line up the cleanest angle to a coin and corner pocket.',
              'स्लाइडर या स्पर्श से अपनी बेसलाइन पर स्ट्राइकर को सबसे सही कोण पर रखें।',
            ),
          ),
          (
            title: t('Pull back to flick', 'पीछे खींचकर मारें'),
            body: t(
              'Drag backward anywhere on the striker to aim and set power, then release. All coins obey real 2D rigid-body physics.',
              'स्ट्राइकर को पीछे खींचकर निशाना और ताक़त चुनें, फिर छोड़ दें। सभी गोटियाँ असली फ़िज़िक्स से चलती हैं।',
            ),
          ),
          (
            title: t('Queen & fouls', 'रानी और फ़ाउल'),
            body: t(
              'In Classic, pocket the Queen and immediately cover it with one of your coins. Pocketing the striker is a foul and returns a coin.',
              'क्लासिक में रानी गिराकर तुरंत अपनी गोटी से कवर करें। स्ट्राइकर गिरना फ़ाउल है और एक गोटी वापस रखनी पड़ती है।',
            ),
          ),
        ];
      case GameId.chess:
        return [
          (
            title: t('Tap to move', 'छूकर चाल चलें'),
            body: t(
              'Tap any piece to see its legal squares. Castling, en passant, promotion, and all FIDE draw rules are fully enforced.',
              'किसी भी मोहरे को छूकर उसकी वैध चालें देखें। कैसलिंग, एन पासेंट, पदोन्नति और सभी फ़ीडे नियम लागू हैं।',
            ),
          ),
          (
            title: t('Play together or solo', 'साथ या अकेले खेलें'),
            body: t(
              'In pass-and-play, the board can gently flip after each move. Against the computer, pick from 5 calibrated levels.',
              'दो खिलाड़ियों के खेल में हर चाल के बाद बोर्ड घूम सकता है। कंप्यूटर के ख़िलाफ़ 5 संतुलित स्तर चुनें।',
            ),
          ),
          (
            title: t('Undo & hints', 'पीछे जाएँ और संकेत लें'),
            body: t(
              'Use Undo to explore ideas or Hint to highlight a strong reply calculated offline right on your device.',
              'गलती सुधारने के लिए पीछे जाएँ या अपने डिवाइस पर ऑफ़लाइन खोजा गया बेहतर संकेत देखें।',
            ),
          ),
        ];
      case GameId.snakesLadders:
        return [
          (
            title: t('Pure fair luck', 'पूरा निष्पक्ष खेल'),
            body: t(
              'Tap Roll on your turn. Computer seats use the exact same fair dice generator and never look ahead.',
              'अपनी बारी पर पासा फेंकें। कंप्यूटर भी वही निष्पक्ष पासा उपयोग करता है और आगे नहीं देख सकता।',
            ),
          ),
          (
            title: t('Ladders rise, snakes slide', 'सीढ़ी ऊपर, साँप नीचे'),
            body: t(
              'Landing at the foot of a wooden ladder carries you upward. Landing on a snake head slides you down to its tail.',
              'लकड़ी की सीढ़ी के नीचे रुकने पर आप ऊपर चढ़ जाते हैं। साँप के मुँह पर रुकने पर उसकी पूँछ तक फिसलते हैं।',
            ),
          ),
          (
            title: t('Exact roll to 100', '100 के लिए सटीक अंक'),
            body: t(
              'You must land exactly on square 100 to win. Overshooting keeps your token steady until your next turn.',
              'जीतने के लिए ठीक 100 पर पहुँचना ज़रूरी है। अधिक अंक आने पर आपकी गोटी वहीं रुकी रहती है।',
            ),
          ),
        ];
    }
  }
}
