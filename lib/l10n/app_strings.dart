class AppStrings {
  final bool hr;
  const AppStrings(this.hr);

  // Navigation
  String get navPlay => hr ? 'Igraj' : 'Play';
  String get navAnalyze => hr ? 'Analiza' : 'Analyze';
  String get navTraining => hr ? 'Trening' : 'Train';
  String get navHistory => hr ? 'Partije' : 'History';
  String get navSettings => hr ? 'Postavke' : 'Settings';

  // Common
  String get white => hr ? 'Bijeli' : 'White';
  String get black => hr ? 'Crni' : 'Black';
  String get random => hr ? 'Nasumično' : 'Random';
  String get cancel => hr ? 'Odustani' : 'Cancel';
  String get close => hr ? 'Zatvori' : 'Close';
  String get copy => hr ? 'Kopiraj' : 'Copy';
  String get share => hr ? 'Podijeli' : 'Share';
  String get copied => hr ? 'Kopirano!' : 'Copied!';
  String get start => hr ? 'Pokreni' : 'Start';
  String get ok => 'OK';
  String get delete => hr ? 'Obriši' : 'Delete';

  // Game setup
  String get newGame => hr ? 'Nova partija' : 'New Game';
  String get vsEngine => hr ? 'Protiv Stockfisha 19' : 'Vs Stockfish 19';
  String get passAndPlay => hr ? '2 igrača (isti uređaj)' : 'Pass & Play (2 Players)';
  String get variant => hr ? 'Varijanta' : 'Variant';
  String get standard => hr ? 'Klasični šah' : 'Standard';
  String get chess960 => 'Chess960 (Fischer)';
  String get playAs => hr ? 'Igraj kao' : 'Play as';
  String get strength => hr ? 'Jačina motora' : 'Engine strength';
  String get maxStrength => hr ? 'MAKS (3650+ Elo)' : 'MAX (3650+ Elo)';
  String get timeControl => hr ? 'Vremenska kontrola' : 'Time control';
  String get unlimited => hr ? 'Bez sata' : 'Unlimited';

  // Board actions
  String get flip => hr ? 'Okreni' : 'Flip';
  String get hint => hr ? 'Savjet' : 'Hint';
  String get undo => hr ? 'Vrati' : 'Undo';
  String get resign => hr ? 'Predaj' : 'Resign';
  String get draw => hr ? 'Remi' : 'Draw';
  String get review => hr ? 'Pregled' : 'Review';
  String get thinking => hr ? 'Razmišlja...' : 'Thinking...';
  String get confirmResign => hr ? 'Predati trenutnu partiju?' : 'Resign current game?';
  String get yourTurn => hr ? 'Tvoj potez' : 'Your turn';
  String get check => hr ? 'Šah!' : 'Check!';
  String get promoteTo => hr ? 'Promocija figure' : 'Promote pawn to';

  // Outcomes
  String get checkmate => hr ? 'Šah-mat!' : 'Checkmate!';
  String get stalemate => hr ? 'Pat — Remi' : 'Stalemate — Draw';
  String get repetition => hr ? 'Trostruko ponavljanje — Remi' : 'Threefold Repetition — Draw';
  String get fiftyMove => hr ? 'Pravilo 50 poteza — Remi' : '50-Move Rule — Draw';
  String get insufficient => hr ? 'Nedovoljno materijala — Remi' : 'Insufficient Material — Draw';
  String get resigned => hr ? 'Predaja' : 'Resignation';
  String get timeout => hr ? 'Isteklo vrijeme' : 'Time out';
  String get drawAgreed => hr ? 'Dogovoreni remi' : 'Draw agreed';
  String get youWin => hr ? 'Pobjeda!' : 'You Win!';
  String get youLose => hr ? 'Poraz' : 'Defeat';
  String get drawResult => hr ? 'Remi' : 'Draw';

  // Coach & Analysis
  String get coach => hr ? 'Trener (besplatno)' : 'Coach (Free)';
  String get multiPvLines => hr ? 'Top 3 poteza (Multi-PV)' : 'Top 3 Lines (Multi-PV)';
  String get runReview => hr ? 'Analiziraj partiju' : 'Review Game';
  String get analyzingGame => hr ? 'Stockfish 19 analizira...' : 'Stockfish 19 analyzing...';
  String get accuracy => hr ? 'Točnost' : 'Accuracy';
  String get turningPoints => hr ? 'Ključni trenuci' : 'Turning Points';
  String get importFenPgn => hr ? 'Uvezi FEN / PGN' : 'Import FEN / PGN';
  String get exportFen => hr ? 'Izvezi FEN' : 'Export FEN';
  String get exportPgn => hr ? 'Izvezi PGN' : 'Export PGN';
  String get pasteHint => hr
      ? 'Zalijepi FEN poziciju ili PGN zapis partije...'
      : 'Paste a FEN position or PGN game record...';
  String get loadPosition => hr ? 'Učitaj' : 'Load';
  String get playFromHere => hr ? 'Igraj odavde' : 'Play from here';
  String get clearArrows => hr ? 'Očisti strelice' : 'Clear arrows';

  // Training
  String get tacticalPuzzles => hr ? 'Taktički zadaci' : 'Tactical Puzzles';
  String get tacticalPuzzlesDesc => hr
      ? 'Beskonačni zadaci: vilice, vezivanja, matovi i žrtve.'
      : 'Unlimited puzzles: forks, pins, mates & sacrifices.';
  String get puzzleRush => hr ? 'Puzzle Rush' : 'Puzzle Rush';
  String get puzzleRushDesc => hr
      ? 'Utrka s vremenom! Riješi što više zadataka prije 3 greške.'
      : 'Race the clock! Solve as many puzzles before 3 strikes.';
  String get boardVision => hr ? 'Vizija ploče' : 'Board Vision';
  String get boardVisionDesc => hr
      ? 'Vježbaj brzo prepoznavanje koordinata (a1–h8).'
      : 'Drill fast square coordinate recognition (a1–h8).';
  String get openingExplorer => hr ? 'Istraživač otvaranja' : 'Opening Explorer';
  String get openingExplorerDesc => hr
      ? 'ECO baza najpoznatijih otvaranja, planova i WDL statistika.'
      : 'ECO database of classic openings, plans & WDL stats.';
  String get puzzleSolved => hr ? 'Točno! Bravo!' : 'Correct! Well done!';
  String get puzzleWrong => hr ? 'Pokušaj ponovo!' : 'Try again!';
  String get nextPuzzle => hr ? 'Sljedeći' : 'Next';
  String get showSolution => hr ? 'Rješenje' : 'Solution';
  String get strikes => hr ? 'Greške' : 'Strikes';
  String get score => hr ? 'Rezultat' : 'Score';
  String get best => hr ? 'Rekord' : 'Best';
  String get rating => hr ? 'Rejting' : 'Rating';

  // History
  String get noSavedGames => hr
      ? 'Još nema spremljenih partija.\nOdigraj partiju da se automatski spremi!'
      : 'No saved games yet.\nFinish a game to save it automatically!';
  String get openInReview => hr ? 'Otvori u analizi' : 'Open in Review';

  // Settings
  String get engineSection => hr ? 'Stockfish 19 motor' : 'Stockfish 19 Engine';
  String get appearanceSection => hr ? 'Izgled i ploča' : 'Appearance & Board';
  String get gameplaySection => hr ? 'Igra i zvuk' : 'Gameplay & Audio';
  String get aboutSection => hr ? 'O aplikaciji i licence' : 'About & Licenses';
  String get boardTheme => hr ? 'Tema ploče' : 'Board Theme';
  String get pieceStyle => hr ? 'Stil figura' : 'Piece Style';
  String get showCoords => hr ? 'Prikaži koordinate (a–h, 1–8)' : 'Show coordinates (a–h, 1–8)';
  String get showLegal => hr ? 'Prikaži dozvoljene poteze' : 'Show legal move dots';
  String get showArrows => hr ? 'Prikaži strelice motora i prijetnji' : 'Show engine & threat arrows';
  String get liveCoach => hr ? 'Live Coach i upozorenja na greške' : 'Live Coach & Blunder Alerts';
  String get showMultiPv => hr ? 'Prikaži Top 3 linije (Multi-PV)' : 'Show Top 3 lines (Multi-PV)';
  String get soundEffects => hr ? 'Zvučni efekti' : 'Sound Effects';
  String get haptics => hr ? 'Vibracija (haptika)' : 'Haptic Feedback';
  String get language => hr ? 'Jezik / Language' : 'Language / Jezik';
  String get threads => hr ? 'CPU niti (Threads)' : 'CPU Threads';
  String get hashSize => hr ? 'Hash memorija (MB)' : 'Hash Memory (MB)';
}
