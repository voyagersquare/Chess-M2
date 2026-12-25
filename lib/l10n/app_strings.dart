class AppLanguageOption {
  final String code;
  final String label;
  const AppLanguageOption(this.code, this.label);
}

const List<AppLanguageOption> kSupportedLanguages = [
  AppLanguageOption('hr', 'Hrvatski'),
  AppLanguageOption('en', 'English'),
  AppLanguageOption('sr', 'Српски (ћирилица)'),
  AppLanguageOption('de', 'Deutsch'),
  AppLanguageOption('fr', 'Français'),
  AppLanguageOption('it', 'Italiano'),
  AppLanguageOption('es', 'Español'),
  AppLanguageOption('ru', 'Русский'),
  AppLanguageOption('cs', 'Čeština'),
  AppLanguageOption('pl', 'Polski'),
];

class AppStrings {
  final String code;

  AppStrings(dynamic lang)
      : code = lang is bool ? (lang ? 'hr' : 'en') : lang.toString();

  bool get hr => code == 'hr';

  String _t(Map<String, String> m) => m[code] ?? m['en'] ?? m['hr'] ?? '';

  // Navigation
  String get navPlay => _t({'hr': 'Igraj', 'en': 'Play', 'sr': 'Играј', 'de': 'Spielen', 'fr': 'Jouer', 'it': 'Gioca', 'es': 'Jugar', 'ru': 'Играть', 'cs': 'Hrát', 'pl': 'Graj'});
  String get navAnalyze => _t({'hr': 'Analiza', 'en': 'Analyze', 'sr': 'Анализа', 'de': 'Analyse', 'fr': 'Analyser', 'it': 'Analisi', 'es': 'Analizar', 'ru': 'Анализ', 'cs': 'Analýza', 'pl': 'Analiza'});
  String get navTraining => _t({'hr': 'Trening', 'en': 'Train', 'sr': 'Тренинг', 'de': 'Training', 'fr': 'Entraîn.', 'it': 'Allenam.', 'es': 'Entrenar', 'ru': 'Тренир.', 'cs': 'Trénink', 'pl': 'Trening'});
  String get navHistory => _t({'hr': 'Partije', 'en': 'History', 'sr': 'Партије', 'de': 'Partien', 'fr': 'Parties', 'it': 'Partite', 'es': 'Partidas', 'ru': 'Партии', 'cs': 'Partie', 'pl': 'Partie'});
  String get navSettings => _t({'hr': 'Postavke', 'en': 'Settings', 'sr': 'Подешавања', 'de': 'Einstell.', 'fr': 'Réglages', 'it': 'Impost.', 'es': 'Ajustes', 'ru': 'Настр.', 'cs': 'Nastav.', 'pl': 'Ustaw.'});

  // Common
  String get white => _t({'hr': 'Bijeli', 'en': 'White', 'sr': 'Бели', 'de': 'Weiß', 'fr': 'Blancs', 'it': 'Bianco', 'es': 'Blancas', 'ru': 'Белые', 'cs': 'Bílý', 'pl': 'Białe'});
  String get black => _t({'hr': 'Crni', 'en': 'Black', 'sr': 'Црни', 'de': 'Schwarz', 'fr': 'Noirs', 'it': 'Nero', 'es': 'Negras', 'ru': 'Чёрные', 'cs': 'Černý', 'pl': 'Czarne'});
  String get random => _t({'hr': 'Nasumično', 'en': 'Random', 'sr': 'Насумично', 'de': 'Zufall', 'fr': 'Aléatoire', 'it': 'Casuale', 'es': 'Aleatorio', 'ru': 'Случайно', 'cs': 'Náhodně', 'pl': 'Losowo'});
  String get cancel => _t({'hr': 'Odustani', 'en': 'Cancel', 'sr': 'Откажи', 'de': 'Abbrechen', 'fr': 'Annuler', 'it': 'Annulla', 'es': 'Cancelar', 'ru': 'Отмена', 'cs': 'Zrušit', 'pl': 'Anuluj'});
  String get close => _t({'hr': 'Zatvori', 'en': 'Close', 'sr': 'Затвори', 'de': 'Schließen', 'fr': 'Fermer', 'it': 'Chiudi', 'es': 'Cerrar', 'ru': 'Закрыть', 'cs': 'Zavřít', 'pl': 'Zamknij'});
  String get copy => _t({'hr': 'Kopiraj', 'en': 'Copy', 'sr': 'Копирај', 'de': 'Kopieren', 'fr': 'Copier', 'it': 'Copia', 'es': 'Copiar', 'ru': 'Копир.', 'cs': 'Kopírovat', 'pl': 'Kopiuj'});
  String get share => _t({'hr': 'Podijeli', 'en': 'Share', 'sr': 'Подели', 'de': 'Teilen', 'fr': 'Partager', 'it': 'Condividi', 'es': 'Compartir', 'ru': 'Поделиться', 'cs': 'Sdílet', 'pl': 'Udostępnij'});
  String get copied => _t({'hr': 'Kopirano!', 'en': 'Copied!', 'sr': 'Копирано!', 'de': 'Kopiert!', 'fr': 'Copié !', 'it': 'Copiato!', 'es': '¡Copiado!', 'ru': 'Скопировано!', 'cs': 'Zkopírováno!', 'pl': 'Skopiowano!'});
  String get start => _t({'hr': 'Pokreni', 'en': 'Start', 'sr': 'Покрени', 'de': 'Starten', 'fr': 'Démarrer', 'it': 'Inizia', 'es': 'Iniciar', 'ru': 'Начать', 'cs': 'Spustit', 'pl': 'Start'});
  String get ok => 'OK';
  String get delete => _t({'hr': 'Obriši', 'en': 'Delete', 'sr': 'Обриши', 'de': 'Löschen', 'fr': 'Supprimer', 'it': 'Elimina', 'es': 'Eliminar', 'ru': 'Удалить', 'cs': 'Smazat', 'pl': 'Usuń'});

  // Game setup
  String get newGame => _t({'hr': 'Nova partija', 'en': 'New Game', 'sr': 'Нова партија', 'de': 'Neue Partie', 'fr': 'Nouvelle partie', 'it': 'Nuova partita', 'es': 'Nueva partida', 'ru': 'Новая партия', 'cs': 'Nová partie', 'pl': 'Nowa partia'});
  String get vsEngine => _t({'hr': 'Protiv Stockfisha 19', 'en': 'Vs Stockfish 19', 'sr': 'Против Стокфиша 19', 'de': 'Gegen Stockfish 19', 'fr': 'Vs Stockfish 19', 'it': 'Vs Stockfish 19', 'es': 'Vs Stockfish 19', 'ru': 'Против Stockfish 19', 'cs': 'Proti Stockfish 19', 'pl': 'Vs Stockfish 19'});
  String get passAndPlay => _t({'hr': '2 igrača (isti uređaj)', 'en': 'Pass & Play (2P)', 'sr': '2 играча (исти уређај)', 'de': '2 Spieler (lokal)', 'fr': '2 joueurs (local)', 'it': '2 giocatori', 'es': '2 jugadores', 'ru': '2 игрока (локально)', 'cs': '2 hráči', 'pl': '2 graczy'});
  String get variant => _t({'hr': 'Varijanta', 'en': 'Variant', 'sr': 'Варијанта', 'de': 'Variante', 'fr': 'Variante', 'it': 'Variante', 'es': 'Variante', 'ru': 'Вариант', 'cs': 'Varianta', 'pl': 'Wariant'});
  String get standard => _t({'hr': 'Klasični šah', 'en': 'Standard', 'sr': 'Класични шах', 'de': 'Standard', 'fr': 'Standard', 'it': 'Standard', 'es': 'Estándar', 'ru': 'Классика', 'cs': 'Klasický', 'pl': 'Klasyczne'});
  String get chess960 => 'Chess960 (Fischer)';
  String get playAs => _t({'hr': 'Igraj kao', 'en': 'Play as', 'sr': 'Играј као', 'de': 'Spielen als', 'fr': 'Jouer avec', 'it': 'Gioca come', 'es': 'Jugar como', 'ru': 'Играть за', 'cs': 'Hrát za', 'pl': 'Graj jako'});
  String get strength => _t({'hr': 'Jačina motora', 'en': 'Engine strength', 'sr': 'Јачина мотора', 'de': 'Spielstärke', 'fr': 'Force moteur', 'it': 'Forza motore', 'es': 'Fuerza motor', 'ru': 'Сила движка', 'cs': 'Síla motoru', 'pl': 'Siła silnika'});
  String get maxStrength => _t({'hr': 'MAKS (3650+ Elo)', 'en': 'MAX (3650+ Elo)', 'sr': 'МАКС (3650+ Ело)', 'de': 'MAX (3650+ Elo)', 'fr': 'MAX (3650+ Elo)', 'it': 'MAX (3650+ Elo)', 'es': 'MÁX (3650+ Elo)', 'ru': 'МАКС (3650+ Elo)', 'cs': 'MAX (3650+ Elo)', 'pl': 'MAX (3650+ Elo)'});
  String get timeControl => _t({'hr': 'Vremenska kontrola', 'en': 'Time control', 'sr': 'Темпо игре', 'de': 'Bedenkzeit', 'fr': 'Cadence', 'it': 'Tempo', 'es': 'Control de tiempo', 'ru': 'Контроль времени', 'cs': 'Časové tempo', 'pl': 'Tempo gry'});
  String get unlimited => _t({'hr': 'Bez sata', 'en': 'Unlimited', 'sr': 'Без сата', 'de': 'Unbegrenzt', 'fr': 'Illimité', 'it': 'Illimitato', 'es': 'Ilimitado', 'ru': 'Без часов', 'cs': 'Bez času', 'pl': 'Bez zegara'});

  // Board actions
  String get flip => _t({'hr': 'Okreni', 'en': 'Flip', 'sr': 'Окрени', 'de': 'Drehen', 'fr': 'Tourner', 'it': 'Ruota', 'es': 'Girar', 'ru': 'Переверн.', 'cs': 'Otočit', 'pl': 'Obróć'});
  String get hint => _t({'hr': 'Savjet', 'en': 'Hint', 'sr': 'Савет', 'de': 'Tipp', 'fr': 'Indice', 'it': 'Sugger.', 'es': 'Pista', 'ru': 'Подсказка', 'cs': 'Nápověda', 'pl': 'Wskaz.'});
  String get undo => _t({'hr': 'Vrati', 'en': 'Undo', 'sr': 'Врати', 'de': 'Zurück', 'fr': 'Annuler', 'it': 'Annulla', 'es': 'Deshacer', 'ru': 'Назад', 'cs': 'Zpět', 'pl': 'Cofnij'});
  String get resign => _t({'hr': 'Predaj', 'en': 'Resign', 'sr': 'Предај', 'de': 'Aufgeben', 'fr': 'Abandon', 'it': 'Abbandona', 'es': 'Rendirse', 'ru': 'Сдаться', 'cs': 'Vzdát', 'pl': 'Poddaj'});
  String get draw => _t({'hr': 'Remi', 'en': 'Draw', 'sr': 'Реми', 'de': 'Remis', 'fr': 'Nulle', 'it': 'Patta', 'es': 'Tablas', 'ru': 'Ничья', 'cs': 'Remíza', 'pl': 'Remis'});
  String get review => _t({'hr': 'Pregled', 'en': 'Review', 'sr': 'Преглед', 'de': 'Bericht', 'fr': 'Bilan', 'it': 'Revisione', 'es': 'Revisión', 'ru': 'Обзор', 'cs': 'Rozbor', 'pl': 'Przegląd'});
  String get book => _t({'hr': 'Knjiga', 'en': 'Book', 'sr': 'Књига', 'de': 'Buch', 'fr': 'Livre', 'it': 'Libro', 'es': 'Libro', 'ru': 'Книга', 'cs': 'Kniha', 'pl': 'Księga'});
  String get famousGames => _t({'hr': 'Poznate partije', 'en': 'Famous Games', 'sr': 'Познате партије', 'de': 'Berühmte Partien', 'fr': 'Parties célèbres', 'it': 'Partite famose', 'es': 'Partidas famosas', 'ru': 'Знаменитые партии', 'cs': 'Slavné partie', 'pl': 'Słynne partie'});
  String get thinking => _t({'hr': 'Razmišlja...', 'en': 'Thinking...', 'sr': 'Размишља...', 'de': 'Denkt...', 'fr': 'Réfléchit...', 'it': 'Pensa...', 'es': 'Pensando...', 'ru': 'Думает...', 'cs': 'Přemýšlí...', 'pl': 'Myśli...'});
  String get confirmResign => _t({'hr': 'Predati trenutnu partiju?', 'en': 'Resign current game?', 'sr': 'Предати тренутну партију?', 'de': 'Aktuelle Partie aufgeben?', 'fr': 'Abandonner la partie ?', 'it': 'Abbandonare la partita?', 'es': '¿Rendirse en esta partida?', 'ru': 'Сдаться в текущей партии?', 'cs': 'Vzdát aktuální partii?', 'pl': 'Poddać bieżącą partię?'});
  String get yourTurn => _t({'hr': 'Tvoj potez', 'en': 'Your turn', 'sr': 'Твој потез', 'de': 'Dein Zug', 'fr': 'À toi', 'it': 'Tocca a te', 'es': 'Tu turno', 'ru': 'Ваш ход', 'cs': 'Jsi na tahu', 'pl': 'Twój ruch'});
  String get check => _t({'hr': 'Šah!', 'en': 'Check!', 'sr': 'Шах!', 'de': 'Schach!', 'fr': 'Échec !', 'it': 'Scacco!', 'es': '¡Jaque!', 'ru': 'Шах!', 'cs': 'Šach!', 'pl': 'Szach!'});
  String get promoteTo => _t({'hr': 'Promocija figure', 'en': 'Promote pawn to', 'sr': 'Промоција фигуре', 'de': 'Umwandeln in', 'fr': 'Promouvoir en', 'it': 'Promuovi a', 'es': 'Promover a', 'ru': 'Превратить в', 'cs': 'Proměnit v', 'pl': 'Promuj na'});

  // Outcomes
  String get checkmate => _t({'hr': 'Šah-mat!', 'en': 'Checkmate!', 'sr': 'Шах-мат!', 'de': 'Schachmatt!', 'fr': 'Échec et mat !', 'it': 'Scacco matto!', 'es': '¡Jaque mate!', 'ru': 'Мат!', 'cs': 'Mat!', 'pl': 'Mat!'});
  String get stalemate => _t({'hr': 'Pat — Remi', 'en': 'Stalemate — Draw', 'sr': 'Пат — Реми', 'de': 'Patt — Remis', 'fr': 'Pat — Nulle', 'it': 'Stallo — Patta', 'es': 'Ahogado — Tablas', 'ru': 'Пат — Ничья', 'cs': 'Pat — Remíza', 'pl': 'Pat — Remis'});
  String get repetition => _t({'hr': 'Trostruko ponavljanje', 'en': 'Threefold Repetition', 'sr': 'Троструко понављање', 'de': 'Dreifache Wiederholung', 'fr': 'Triple répétition', 'it': 'Tripla ripetizione', 'es': 'Triple repetición', 'ru': 'Троекратное повторение', 'cs': 'Trojnásobné opakování', 'pl': 'Powtórzenie pozycji'});
  String get fiftyMove => _t({'hr': 'Pravilo 50 poteza', 'en': '50-Move Rule', 'sr': 'Правило 50 потеза', 'de': '50-Züge-Regel', 'fr': 'Règle des 50 coups', 'it': 'Regola 50 mosse', 'es': 'Regla 50 jugadas', 'ru': 'Правило 50 ходов', 'cs': 'Pravidlo 50 tahů', 'pl': 'Reguła 50 ruchów'});
  String get insufficient => _t({'hr': 'Nedovoljno materijala', 'en': 'Insufficient Material', 'sr': 'Недовољно материјала', 'de': 'Ungenügend Material', 'fr': 'Matériel insuffisant', 'it': 'Materiale insufficiente', 'es': 'Material insuficiente', 'ru': 'Недостаточно материала', 'cs': 'Nedostatek materiálu', 'pl': 'Niewystarczający materiał'});
  String get resigned => _t({'hr': 'Predaja', 'en': 'Resignation', 'sr': 'Предаја', 'de': 'Aufgabe', 'fr': 'Abandon', 'it': 'Abbandono', 'es': 'Abandono', 'ru': 'Сдача', 'cs': 'Vzdání', 'pl': 'Poddanie'});
  String get timeout => _t({'hr': 'Isteklo vrijeme', 'en': 'Time out', 'sr': 'Истекло време', 'de': 'Zeitüberschreitung', 'fr': 'Temps écoulé', 'it': 'Tempo scaduto', 'es': 'Tiempo agotado', 'ru': 'Время вышло', 'cs': 'Čas vypršel', 'pl': 'Koniec czasu'});
  String get drawAgreed => _t({'hr': 'Dogovoreni remi', 'en': 'Draw agreed', 'sr': 'Договорени реми', 'de': 'Remis vereinbart', 'fr': 'Nulle convenue', 'it': 'Patta concordata', 'es': 'Tablas acordadas', 'ru': 'Ничья по соглашению', 'cs': 'Remíza dohodou', 'pl': 'Remis uzgodniony'});
  String get youWin => _t({'hr': 'Pobjeda!', 'en': 'You Win!', 'sr': 'Победа!', 'de': 'Gewonnen!', 'fr': 'Victoire !', 'it': 'Vittoria!', 'es': '¡Victoria!', 'ru': 'Победа!', 'cs': 'Výhra!', 'pl': 'Wygrana!'});
  String get youLose => _t({'hr': 'Poraz', 'en': 'Defeat', 'sr': 'Пораз', 'de': 'Niederlage', 'fr': 'Défaite', 'it': 'Sconfitta', 'es': 'Derrota', 'ru': 'Поражение', 'cs': 'Prohra', 'pl': 'Porażka'});
  String get drawResult => _t({'hr': 'Remi', 'en': 'Draw', 'sr': 'Реми', 'de': 'Remis', 'fr': 'Nulle', 'it': 'Patta', 'es': 'Tablas', 'ru': 'Ничья', 'cs': 'Remíza', 'pl': 'Remis'});

  // Coach & Analysis
  String get coach => _t({'hr': 'Trener (besplatno)', 'en': 'Coach (Free)', 'sr': 'Тренер (бесплатно)', 'de': 'Trainer (gratis)', 'fr': 'Coach (gratuit)', 'it': 'Coach (gratis)', 'es': 'Entrenador (gratis)', 'ru': 'Тренер (бесплатно)', 'cs': 'Trenér (zdarma)', 'pl': 'Trener (darmowy)'});
  String get multiPvLines => _t({'hr': 'Top 3 poteza (Multi-PV)', 'en': 'Top 3 Lines (Multi-PV)', 'sr': 'Топ 3 потеза (Multi-PV)', 'de': 'Top-3-Züge (Multi-PV)', 'fr': 'Top 3 coups (Multi-PV)', 'it': 'Top 3 mosse (Multi-PV)', 'es': 'Top 3 jugadas (Multi-PV)', 'ru': 'Топ 3 линии (Multi-PV)', 'cs': 'Top 3 tahy (Multi-PV)', 'pl': 'Top 3 linie (Multi-PV)'});
  String get runReview => _t({'hr': 'Analiziraj partiju', 'en': 'Review Game', 'sr': 'Анализирај партију', 'de': 'Partie analysieren', 'fr': 'Analyser la partie', 'it': 'Analizza partita', 'es': 'Analizar partida', 'ru': 'Анализ партии', 'cs': 'Analyzovat partii', 'pl': 'Analizuj partię'});
  String get analyzingGame => _t({'hr': 'Stockfish 19 analizira...', 'en': 'Stockfish 19 analyzing...', 'sr': 'Стокфиш 19 анализира...', 'de': 'Stockfish 19 analysiert...', 'fr': 'Stockfish 19 analyse...', 'it': 'Stockfish 19 analizza...', 'es': 'Stockfish 19 analizando...', 'ru': 'Stockfish 19 анализирует...', 'cs': 'Stockfish 19 analyzuje...', 'pl': 'Stockfish 19 analizuje...'});
  String get accuracy => _t({'hr': 'Točnost', 'en': 'Accuracy', 'sr': 'Тачност', 'de': 'Genauigkeit', 'fr': 'Précision', 'it': 'Precisione', 'es': 'Precisión', 'ru': 'Точность', 'cs': 'Přesnost', 'pl': 'Dokładność'});
  String get turningPoints => _t({'hr': 'Ključni trenuci', 'en': 'Turning Points', 'sr': 'Кључни тренуци', 'de': 'Wendepunkte', 'fr': 'Moments clés', 'it': 'Momenti chiave', 'es': 'Momentos clave', 'ru': 'Ключевые моменты', 'cs': 'Klíčové momenty', 'pl': 'Kluczowe momenty'});
  String get importFenPgn => _t({'hr': 'Uvezi FEN / PGN', 'en': 'Import FEN / PGN', 'sr': 'Увези FEN / PGN', 'de': 'FEN / PGN import.', 'fr': 'Importer FEN / PGN', 'it': 'Importa FEN / PGN', 'es': 'Importar FEN / PGN', 'ru': 'Импорт FEN / PGN', 'cs': 'Import FEN / PGN', 'pl': 'Import FEN / PGN'});
  String get exportFen => _t({'hr': 'Izvezi FEN', 'en': 'Export FEN', 'sr': 'Извези FEN', 'de': 'FEN exportieren', 'fr': 'Exporter FEN', 'it': 'Esporta FEN', 'es': 'Exportar FEN', 'ru': 'Экспорт FEN', 'cs': 'Export FEN', 'pl': 'Eksport FEN'});
  String get exportPgn => _t({'hr': 'Izvezi PGN', 'en': 'Export PGN', 'sr': 'Извези PGN', 'de': 'PGN exportieren', 'fr': 'Exporter PGN', 'it': 'Esporta PGN', 'es': 'Exportar PGN', 'ru': 'Экспорт PGN', 'cs': 'Export PGN', 'pl': 'Eksport PGN'});
  String get pasteHint => _t({'hr': 'Zalijepi FEN poziciju ili PGN zapis...', 'en': 'Paste a FEN position or PGN record...', 'sr': 'Налепи FEN позицију или PGN запис...', 'de': 'FEN-Stellung oder PGN einfügen...', 'fr': 'Collez un FEN ou PGN...', 'it': 'Incolla FEN o PGN...', 'es': 'Pega FEN o PGN...', 'ru': 'Вставьте FEN или PGN...', 'cs': 'Vložte FEN nebo PGN...', 'pl': 'Wklej FEN lub PGN...'});
  String get loadPosition => _t({'hr': 'Učitaj', 'en': 'Load', 'sr': 'Учитај', 'de': 'Laden', 'fr': 'Charger', 'it': 'Carica', 'es': 'Cargar', 'ru': 'Загрузить', 'cs': 'Načíst', 'pl': 'Wczytaj'});
  String get playFromHere => _t({'hr': 'Igraj odavde', 'en': 'Play from here', 'sr': 'Играј одавде', 'de': 'Ab hier spielen', 'fr': 'Jouer d\'ici', 'it': 'Gioca da qui', 'es': 'Jugar desde aquí', 'ru': 'Играть отсюда', 'cs': 'Hrát odtud', 'pl': 'Graj stąd'});
  String get clearArrows => _t({'hr': 'Očisti strelice', 'en': 'Clear arrows', 'sr': 'Очисти стрелице', 'de': 'Pfeile löschen', 'fr': 'Effacer flèches', 'it': 'Pulisci frecce', 'es': 'Borrar flechas', 'ru': 'Убрать стрелки', 'cs': 'Smazat šipky', 'pl': 'Usuń strzałki'});

  // Training
  String get tacticalPuzzles => _t({'hr': 'Taktički zadaci', 'en': 'Tactical Puzzles', 'sr': 'Тактички задаци', 'de': 'Taktikaufgaben', 'fr': 'Problèmes tactiques', 'it': 'Problemi tattici', 'es': 'Problemas tácticos', 'ru': 'Тактические задачи', 'cs': 'Taktické úlohy', 'pl': 'Zadania taktyczne'});
  String get tacticalPuzzlesDesc => _t({'hr': '1.000 pravih Lichess zagonetki: vilice, vezivanja, matovi.', 'en': '1,000 real Lichess puzzles: forks, pins, mates.', 'sr': '1.000 правих Lichess загонетки: виљушке, везивања, матови.', 'de': '1.000 echte Lichess-Aufgaben: Gabeln, Fesselungen, Matt.', 'fr': '1 000 problèmes Lichess : fourchettes, clouages, mats.', 'it': '1.000 problemi Lichess: forchette, inchiodature, matti.', 'es': '1.000 problemas Lichess: horquillas, clavadas, mates.', 'ru': '1 000 задач Lichess: вилки, связки, маты.', 'cs': '1 000 úloh Lichess: vidličky, vazby, maty.', 'pl': '1 000 zadań Lichess: widełki, związania, maty.'});
  String get puzzleRush => 'Puzzle Rush';
  String get puzzleRushDesc => _t({'hr': 'Utrka s vremenom! Riješi što više zadataka prije 3 greške.', 'en': 'Race the clock! Solve as many before 3 strikes.', 'sr': 'Трка с временом! Реши што више пре 3 грешке.', 'de': 'Gegen die Uhr! Löse so viele wie möglich vor 3 Fehlern.', 'fr': 'Course contre la montre ! Avant 3 erreurs.', 'it': 'Sfida il tempo! Prima di 3 errori.', 'es': '¡Contrarreloj! Resuelve antes de 3 fallos.', 'ru': 'Гонка со временем! Решите максимум до 3 ошибок.', 'cs': 'Závod s časem! Než uděláš 3 chyby.', 'pl': 'Wyścig z czasem! Zanim popełnisz 3 błędy.'});
  String get boardVision => _t({'hr': 'Vizija ploče', 'en': 'Board Vision', 'sr': 'Визија табле', 'de': 'Brett-Sehen', 'fr': 'Vision échiquier', 'it': 'Visione scacchiera', 'es': 'Visión tablero', 'ru': 'Видение доски', 'cs': 'Vidění šachovnice', 'pl': 'Wizja szachownicy'});
  String get boardVisionDesc => _t({'hr': 'Vježbaj brzo prepoznavanje koordinata (a1–h8).', 'en': 'Drill fast square coordinate recognition (a1–h8).', 'sr': 'Вежбај брзо препознавање координата (a1–h8).', 'de': 'Trainiere schnelles Koordinaten-Erkennen (a1–h8).', 'fr': 'Entraîne les coordonnées (a1–h8).', 'it': 'Allena le coordinate (a1–h8).', 'es': 'Practica las coordenadas (a1–h8).', 'ru': 'Тренировка координат (a1–h8).', 'cs': 'Trénink souřadnic (a1–h8).', 'pl': 'Ćwicz koordynaty (a1–h8).'});
  String get openingExplorer => _t({'hr': 'Istraživač otvaranja', 'en': 'Opening Explorer', 'sr': 'Истраживач отварања', 'de': 'Eröffnungs-Explorer', 'fr': 'Explorateur ouvertures', 'it': 'Esplora aperture', 'es': 'Explorador aperturas', 'ru': 'База дебютов', 'cs': 'Průzkumník zahájení', 'pl': 'Baza debiutów'});
  String get openingExplorerDesc => _t({'hr': 'Svih 3.865 ECO otvaranja (A–Z) + GM & Masters baze.', 'en': 'All 3,865 ECO openings (A–Z) + GM & Masters DBs.', 'sr': 'Свих 3.865 ECO отварања (A–Z) + GM & Masters базе.', 'de': 'Alle 3.865 ECO-Eröffnungen (A–Z) + GM & Masters.', 'fr': '3 865 ouvertures ECO (A–Z) + bases GM & Masters.', 'it': '3.865 aperture ECO (A–Z) + database GM & Masters.', 'es': '3.865 aperturas ECO (A–Z) + bases GM & Masters.', 'ru': '3 865 дебютов ECO (A–Z) + базы GM & Masters.', 'cs': '3 865 zahájení ECO (A–Z) + databáze GM & Masters.', 'pl': '3 865 debiutów ECO (A–Z) + bazy GM & Masters.'});
  String get puzzleSolved => _t({'hr': 'Točno! Bravo!', 'en': 'Correct! Well done!', 'sr': 'Тачно! Браво!', 'de': 'Richtig! Super!', 'fr': 'Exact ! Bravo !', 'it': 'Esatto! Bravo!', 'es': '¡Correcto! ¡Bien!', 'ru': 'Верно! Отлично!', 'cs': 'Správně! Výborně!', 'pl': 'Dobrze! Brawo!'});
  String get puzzleWrong => _t({'hr': 'Pokušaj ponovo!', 'en': 'Try again!', 'sr': 'Покушај поново!', 'de': 'Nochmal versuchen!', 'fr': 'Réessaie !', 'it': 'Riprova!', 'es': '¡Inténtalo de nuevo!', 'ru': 'Попробуйте снова!', 'cs': 'Zkus znovu!', 'pl': 'Spróbuj ponownie!'});
  String get nextPuzzle => _t({'hr': 'Sljedeći', 'en': 'Next', 'sr': 'Следећи', 'de': 'Nächste', 'fr': 'Suivant', 'it': 'Prossimo', 'es': 'Siguiente', 'ru': 'Следующая', 'cs': 'Další', 'pl': 'Następne'});
  String get showSolution => _t({'hr': 'Rješenje', 'en': 'Solution', 'sr': 'Решење', 'de': 'Lösung', 'fr': 'Solution', 'it': 'Soluzione', 'es': 'Solución', 'ru': 'Решение', 'cs': 'Řešení', 'pl': 'Rozwiązanie'});
  String get strikes => _t({'hr': 'Greške', 'en': 'Strikes', 'sr': 'Грешке', 'de': 'Fehler', 'fr': 'Erreurs', 'it': 'Errori', 'es': 'Fallos', 'ru': 'Ошибки', 'cs': 'Chyby', 'pl': 'Błędy'});
  String get score => _t({'hr': 'Rezultat', 'en': 'Score', 'sr': 'Резултат', 'de': 'Punkte', 'fr': 'Score', 'it': 'Punteggio', 'es': 'Puntos', 'ru': 'Счёт', 'cs': 'Skóre', 'pl': 'Wynik'});
  String get best => _t({'hr': 'Rekord', 'en': 'Best', 'sr': 'Рекорд', 'de': 'Bestwert', 'fr': 'Record', 'it': 'Record', 'es': 'Récord', 'ru': 'Рекорд', 'cs': 'Rekord', 'pl': 'Rekord'});
  String get rating => _t({'hr': 'Rejting', 'en': 'Rating', 'sr': 'Рејтинг', 'de': 'Wertung', 'fr': 'Classement', 'it': 'Punteggio Elo', 'es': 'Rating', 'ru': 'Рейтинг', 'cs': 'Rating', 'pl': 'Ranking'});

  // History
  String get noSavedGames => _t({'hr': 'Još nema spremljenih partija.\nOdigraj partiju da se automatski spremi!', 'en': 'No saved games yet.\nFinish a game to save it automatically!', 'sr': 'Још нема сачуваних партија.\nЗаврши партију да се аутоматски сачува!', 'de': 'Noch keine gespeicherten Partien.', 'fr': 'Aucune partie enregistrée.', 'it': 'Nessuna partita salvata.', 'es': 'Aún no hay partidas guardadas.', 'ru': 'Пока нет сохранённых партий.', 'cs': 'Zatím žádné uložené partie.', 'pl': 'Brak zapisanych partii.'});
  String get openInReview => _t({'hr': 'Otvori u analizi', 'en': 'Open in Review', 'sr': 'Отвори у анализи', 'de': 'In Analyse öffnen', 'fr': 'Ouvrir en analyse', 'it': 'Apri in analisi', 'es': 'Abrir en análisis', 'ru': 'Открыть в анализе', 'cs': 'Otevřít v analýze', 'pl': 'Otwórz w analizie'});

  // Settings
  String get engineSection => _t({'hr': 'Stockfish 19 motor', 'en': 'Stockfish 19 Engine', 'sr': 'Стокфиш 19 мотор', 'de': 'Stockfish 19 Motor', 'fr': 'Moteur Stockfish 19', 'it': 'Motore Stockfish 19', 'es': 'Motor Stockfish 19', 'ru': 'Движок Stockfish 19', 'cs': 'Motor Stockfish 19', 'pl': 'Silnik Stockfish 19'});
  String get appearanceSection => _t({'hr': 'Izgled i ploča', 'en': 'Appearance & Board', 'sr': 'Изглед и табла', 'de': 'Aussehen & Brett', 'fr': 'Apparence & Échiquier', 'it': 'Aspetto e scacchiera', 'es': 'Apariencia y tablero', 'ru': 'Внешний вид и доска', 'cs': 'Vzhled a deska', 'pl': 'Wygląd i szachownica'});
  String get gameplaySection => _t({'hr': 'Igra i zvuk', 'en': 'Gameplay & Audio', 'sr': 'Игра и звук', 'de': 'Spiel & Audio', 'fr': 'Jeu & Audio', 'it': 'Gioco e audio', 'es': 'Juego y audio', 'ru': 'Игра и звук', 'cs': 'Hra a zvuk', 'pl': 'Gra i dźwięk'});
  String get aboutSection => _t({'hr': 'O aplikaciji i licence', 'en': 'About & Licenses', 'sr': 'О апликацији и лиценце', 'de': 'Über & Lizenzen', 'fr': 'À propos & Licences', 'it': 'Info e licenze', 'es': 'Acerca y licencias', 'ru': 'О приложении и лицензии', 'cs': 'O aplikaci a licence', 'pl': 'O aplikacji i licencje'});
  String get boardTheme => _t({'hr': 'Tema ploče', 'en': 'Board Theme', 'sr': 'Тема табле', 'de': 'Brett-Design', 'fr': 'Thème échiquier', 'it': 'Tema scacchiera', 'es': 'Tema tablero', 'ru': 'Тема доски', 'cs': 'Motiv desky', 'pl': 'Motyw szachownicy'});
  String get pieceStyle => _t({'hr': 'Stil figura', 'en': 'Piece Style', 'sr': 'Стил фигура', 'de': 'Figurenstil', 'fr': 'Style pièces', 'it': 'Stile pezzi', 'es': 'Estilo piezas', 'ru': 'Стиль фигур', 'cs': 'Styl figur', 'pl': 'Styl figur'});
  String get showCoords => _t({'hr': 'Prikaži koordinate (a–h, 1–8)', 'en': 'Show coordinates (a–h, 1–8)', 'sr': 'Прикажи координате (a–h, 1–8)', 'de': 'Koordinaten anzeigen', 'fr': 'Afficher coordonnées', 'it': 'Mostra coordinate', 'es': 'Mostrar coordenadas', 'ru': 'Показывать координаты', 'cs': 'Zobrazit souřadnice', 'pl': 'Pokaż koordynaty'});
  String get showLegal => _t({'hr': 'Prikaži dozvoljene poteze', 'en': 'Show legal move dots', 'sr': 'Прикажи дозвољене потезе', 'de': 'Gültige Züge zeigen', 'fr': 'Coups légaux', 'it': 'Mosse legali', 'es': 'Movimientos legales', 'ru': 'Возможные ходы', 'cs': 'Povolené tahy', 'pl': 'Legalne ruchy'});
  String get showArrows => _t({'hr': 'Prikaži strelice motora i prijetnji', 'en': 'Show engine & threat arrows', 'sr': 'Прикажи стрелице мотора', 'de': 'Engine-Pfeile zeigen', 'fr': 'Flèches moteur', 'it': 'Frecce motore', 'es': 'Flechas del motor', 'ru': 'Стрелки движка', 'cs': 'Šipky motoru', 'pl': 'Strzałki silnika'});
  String get liveCoach => _t({'hr': 'Live Coach i upozorenja na greške', 'en': 'Live Coach & Blunder Alerts', 'sr': 'Live Coach и упозорења на грешке', 'de': 'Live-Coach & Fehler-Warnungen', 'fr': 'Coach en direct & alertes', 'it': 'Coach live e avvisi errori', 'es': 'Coach en vivo y alertas', 'ru': 'Тренер и предупреждения об ошибках', 'cs': 'Živý trenér a upozornění', 'pl': 'Trener na żywo i alerty'});
  String get showMultiPv => _t({'hr': 'Prikaži Top 3 linije (Multi-PV)', 'en': 'Show Top 3 lines (Multi-PV)', 'sr': 'Прикажи Топ 3 линије (Multi-PV)', 'de': 'Top-3-Linien zeigen', 'fr': 'Afficher Top 3 lignes', 'it': 'Mostra Top 3 linee', 'es': 'Mostrar Top 3 líneas', 'ru': 'Показывать Топ 3 линии', 'cs': 'Zobrazit Top 3 linie', 'pl': 'Pokaż Top 3 linie'});
  String get soundEffects => _t({'hr': 'Zvučni efekti', 'en': 'Sound Effects', 'sr': 'Звучни ефекти', 'de': 'Toneffekte', 'fr': 'Effets sonores', 'it': 'Effetti sonori', 'es': 'Efectos de sonido', 'ru': 'Звуковые эффекты', 'cs': 'Zvukové efekty', 'pl': 'Efekty dźwiękowe'});
  String get haptics => _t({'hr': 'Vibracija (haptika)', 'en': 'Haptic Feedback', 'sr': 'Вибрација (хаптика)', 'de': 'Haptik', 'fr': 'Vibrations', 'it': 'Vibrazione', 'es': 'Vibración', 'ru': 'Вибрация', 'cs': 'Vibrace', 'pl': 'Wibracje'});
  String get language => _t({'hr': 'Jezik / Language', 'en': 'Language', 'sr': 'Језик', 'de': 'Sprache', 'fr': 'Langue', 'it': 'Lingua', 'es': 'Idioma', 'ru': 'Язык', 'cs': 'Jazyk', 'pl': 'Język'});
  String get threads => _t({'hr': 'CPU niti (Threads)', 'en': 'CPU Threads', 'sr': 'CPU нити (Threads)', 'de': 'CPU-Threads', 'fr': 'Threads CPU', 'it': 'Thread CPU', 'es': 'Hilos CPU', 'ru': 'Потоки CPU', 'cs': 'Vlákna CPU', 'pl': 'Wątki CPU'});
  String get hashSize => _t({'hr': 'Hash memorija (MB)', 'en': 'Hash Memory (MB)', 'sr': 'Hash меморија (MB)', 'de': 'Hash-Speicher (MB)', 'fr': 'Mémoire Hash (Mo)', 'it': 'Memoria Hash (MB)', 'es': 'Memoria Hash (MB)', 'ru': 'Хэш-память (МБ)', 'cs': 'Hash paměť (MB)', 'pl': 'Pamięć Hash (MB)'});
}
