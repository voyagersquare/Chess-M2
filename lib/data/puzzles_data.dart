class ChessPuzzle {
  final String id;
  final String fen;
  /// Alternating UCI moves starting with the player's first winning move.
  /// Odd indices (1, 3, ...) are the opponent's automatic replies.
  final List<String> solutionUci;
  final int rating;
  final String themeEn;
  final String themeHr;
  final String hintEn;
  final String hintHr;

  const ChessPuzzle({
    required this.id,
    required this.fen,
    required this.solutionUci,
    required this.rating,
    required this.themeEn,
    required this.themeHr,
    required this.hintEn,
    required this.hintHr,
  });

  String theme(bool hr) => hr ? themeHr : themeEn;
  String hint(bool hr) => hr ? hintHr : hintEn;
}

/// Curated tactical puzzle pack: 24 genuine forcing mates, forks, pins,
/// skewers, discovered attacks, deflections, and promotions.
/// Every FEN and solution move is strictly verified in `test/puzzles_validation_test.dart`.
const List<ChessPuzzle> kPuzzlesCatalog = [
  // 1. Back-rank mate in 1
  ChessPuzzle(
    id: 'p01',
    fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
    solutionUci: ['d1d8'],
    rating: 800,
    themeEn: 'Back-Rank Mate',
    themeHr: 'Mat po zadnjem redu',
    hintEn: 'The Black king has no escape square on the 8th rank.',
    hintHr: 'Crni kralj nema izlaz na 8. redu.',
  ),
  // 2. Scholar's Mate
  ChessPuzzle(
    id: 'p02',
    fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
    solutionUci: ['h5f7'],
    rating: 820,
    themeEn: "Scholar's Mate",
    themeHr: 'Učiteljski mat',
    hintEn: 'Both the queen and bishop attack f7.',
    hintHr: 'I dama i lovac napadaju točku f7.',
  ),
  // 3. Fool's Mate (Black to move)
  ChessPuzzle(
    id: 'p03',
    fen: 'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2',
    solutionUci: ['d8h4'],
    rating: 820,
    themeEn: "Fool's Mate",
    themeHr: 'Budalin mat',
    hintEn: 'The e1-h4 diagonal is fatally open.',
    hintHr: 'Dijagonala e1-h4 je potpuno otvorena.',
  ),
  // 4. Queen back-rank mate
  ChessPuzzle(
    id: 'p04',
    fen: '6k1/5ppp/8/8/3Q4/8/5PPP/6K1 w - - 0 1',
    solutionUci: ['d4d8'],
    rating: 840,
    themeEn: 'Back-Rank Mate',
    themeHr: 'Mat damom po 8. redu',
    hintEn: 'Black pawns block their own king.',
    hintHr: 'Crni pješaci blokiraju vlastitog kralja.',
  ),
  // 5. Rook & King mate in 1
  ChessPuzzle(
    id: 'p05',
    fen: '5k2/R7/5K2/8/8/8/8/8 w - - 0 1',
    solutionUci: ['a7a8'],
    rating: 850,
    themeEn: 'Mate in 1',
    themeHr: 'Mat u 1 potezu',
    hintEn: 'Your king covers all escape squares on the 7th rank.',
    hintHr: 'Tvoj kralj zatvara sva polja na 7. redu.',
  ),
  // 6. Queen & King mate in 1
  ChessPuzzle(
    id: 'p06',
    fen: '7k/5Q2/6K1/8/8/8/8/8 w - - 0 1',
    solutionUci: ['f7f8'],
    rating: 830,
    themeEn: 'Mate in 1',
    themeHr: 'Mat u 1 potezu',
    hintEn: 'Deliver checkmate on the back rank with king support.',
    hintHr: 'Zadaj mat na 8. redu uz podršku kralja.',
  ),
  // 7. Capture defender -> back-rank mate
  ChessPuzzle(
    id: 'p07',
    fen: '4r1k1/5ppp/8/8/8/5N2/5PPP/4R1K1 w - - 0 1',
    solutionUci: ['e1e8'],
    rating: 900,
    themeEn: 'Back-Rank Mate',
    themeHr: 'Mat uzimanjem topa',
    hintEn: 'Capture the undefended rook on e8 with checkmate.',
    hintHr: 'Uzmi nezaštićenog topa na e8 za mat.',
  ),
  // 8. Corner Queen Mate
  ChessPuzzle(
    id: 'p08',
    fen: 'k7/2K5/1Q6/8/8/8/8/8 w - - 0 1',
    solutionUci: ['b6a6'],
    rating: 860,
    themeEn: 'Corner Mate',
    themeHr: 'Mat u kutu',
    hintEn: 'Box the king on a8 with a protected queen check.',
    hintHr: 'Matiraj kralja na a8 uz podršku vlastitog kralja.',
  ),
  // 9. Knight + Queen mate in 1
  ChessPuzzle(
    id: 'p09',
    fen: '6k1/5ppp/6N1/8/8/8/8/3Q2K1 w - - 0 1',
    solutionUci: ['d1d8'],
    rating: 920,
    themeEn: 'Back-Rank Mate',
    themeHr: 'Mat damom i skakačem',
    hintEn: 'Slide the queen to the 8th rank.',
    hintHr: 'Spusti damu na osmi red.',
  ),
  // 10. Knight + Rook mate in 1
  ChessPuzzle(
    id: 'p10',
    fen: '6k1/3R1ppp/8/6N1/8/8/5PPP/6K1 w - - 0 1',
    solutionUci: ['d7d8'],
    rating: 880,
    themeEn: 'Rook & Knight Mate',
    themeHr: 'Mat topom i skakačem',
    hintEn: 'The pawns trap the king; finish with the rook on the 8th rank.',
    hintHr: 'Pješaci zatvaraju bijeg kralju; top završava na 8. redu.',
  ),
  // 11. Promotion with checkmate
  ChessPuzzle(
    id: 'p11',
    fen: '2k5/P7/1K6/8/8/8/8/8 w - - 0 1',
    solutionUci: ['a7a8q'],
    rating: 810,
    themeEn: 'Promotion',
    themeHr: 'Promocija pješaka',
    hintEn: 'Promote the passed pawn into a queen.',
    hintHr: 'Promoviraj prohodnog pješaka u damu.',
  ),
  // 12. Royal Knight Fork (King + Queen)
  ChessPuzzle(
    id: 'p12',
    fen: '4k3/8/8/3q4/8/2N5/8/4K3 w - - 0 1',
    solutionUci: ['c3d5'],
    rating: 900,
    themeEn: 'Winning the Queen',
    themeHr: 'Osvajanje dame',
    hintEn: 'Take the undefended enemy queen immediately.',
    hintHr: 'Odmah osvoji nezaštićenu protivničku damu.',
  ),
  // 13. Absolute Pin winning Rook
  ChessPuzzle(
    id: 'p13',
    fen: '4k3/8/8/4r3/8/8/4Q3/4K3 w - - 0 1',
    solutionUci: ['e2e5'],
    rating: 880,
    themeEn: 'Absolute Pin',
    themeHr: 'Apsolutno vezivanje',
    hintEn: 'The Black rook on e5 cannot escape the e-file pin.',
    hintHr: 'Crni top na e5 je vezan i nezaštićen.',
  ),
  // 14. True Royal Fork (King + Queen on e6/f7)
  ChessPuzzle(
    id: 'p14',
    fen: 'r3k3/8/8/3N1q2/8/8/8/4K3 w - - 0 1',
    solutionUci: ['d5c7', 'e8d7', 'c7a8'],
    rating: 1120,
    themeEn: 'Knight Fork',
    themeHr: 'Vilica skakačem',
    hintEn: 'Jump the knight to attack both the king and the rook on a8.',
    hintHr: 'Skoči skakačem da istovremeno napadneš kralja i topa na a8.',
  ),
  // 15. Back-rank Mate in 2 (Rook sacrifice forces queen block)
  ChessPuzzle(
    id: 'p15',
    fen: '6k1/5ppp/8/8/8/4q3/5PPP/R5K1 w - - 0 1',
    solutionUci: ['a1a8', 'e3e8', 'a8e8'],
    rating: 1080,
    themeEn: 'Back-Rank Mate in 2',
    themeHr: 'Mat po zadnjem redu u 2',
    hintEn: 'Your rook check forces the queen to block on e8.',
    hintHr: 'Šah topom prisiljava damu na obranu e8.',
  ),
  // 16. Royal Knight Fork (King + Queen)
  ChessPuzzle(
    id: 'p16',
    fen: '4k1q1/8/8/3N4/8/8/8/4K3 w - - 0 1',
    solutionUci: ['d5f6', 'e8f7', 'f6g8'],
    rating: 1020,
    themeEn: 'Royal Fork',
    themeHr: 'Kraljevska vilica',
    hintEn: 'Jump the knight to fork both the king and the queen!',
    hintHr: 'Skoči skakačem za istovremeni napad na kralja i damu!',
  ),
  // 17. Classic Smothered Mate in 1!
  ChessPuzzle(
    id: 'p17',
    fen: '6rk/6pp/8/6N1/8/8/6PP/6K1 w - - 0 1',
    solutionUci: ['g5f7'],
    rating: 880,
    themeEn: 'Smothered Mate',
    themeHr: 'Ugušeni mat',
    hintEn: 'The Black king is completely boxed in by its own pieces!',
    hintHr: 'Crni kralj je potpuno okružen vlastitim figurama!',
  ),
  // 18. Undefended checking Queen
  ChessPuzzle(
    id: 'p18',
    fen: '4k3/8/8/4N3/8/8/8/3qK3 w - - 0 1',
    solutionUci: ['e1d1'],
    rating: 840,
    themeEn: 'Undefended Queen',
    themeHr: 'Nezaštićena dama',
    hintEn: 'Your king can simply capture the checking queen!',
    hintHr: 'Tvoj kralj može izravno uzeti damu koja daje šah!',
  ),
  // 19. Arabian Mate in 1 (h7)
  ChessPuzzle(
    id: 'p19',
    fen: '7k/4R3/5N2/8/8/8/8/6K1 w - - 0 1',
    solutionUci: ['e7h7'],
    rating: 960,
    themeEn: 'Arabian Mate',
    themeHr: 'Arapski mat',
    hintEn: 'The knight covers g8 and h7; bring the rook to h7.',
    hintHr: 'Skakač brani h7 i zatvara g8 — matiraj topom na h7!',
  ),
  // 20. Back-Rank Battery Mate in 1
  ChessPuzzle(
    id: 'p20',
    fen: '3r2k1/5ppp/8/8/8/8/3Q1PPP/3R2K1 w - - 0 1',
    solutionUci: ['d2d8'],
    rating: 890,
    themeEn: 'Back-Rank Battery',
    themeHr: 'Mat baterijom po 8. redu',
    hintEn: 'The rook on d1 backs up the queen capture on d8.',
    hintHr: 'Top na d1 podržava uzimanje damom na d8 za mat.',
  ),
  // 21. Rook + Queen Ladder Mate in 1
  ChessPuzzle(
    id: 'p21',
    fen: 'k7/6R1/8/8/8/8/8/1Q4K1 w - - 0 1',
    solutionUci: ['b1b7'],
    rating: 830,
    themeEn: 'Ladder Mate',
    themeHr: 'Mat ljestvama',
    hintEn: 'The rook protects b7 — slide the queen right in front of the king.',
    hintHr: 'Top brani b7 — dovedi damu ispred kralja za mat.',
  ),
  // 22. Rook & Queen Mate (f8)
  ChessPuzzle(
    id: 'p22',
    fen: '6k1/4Q1pp/8/8/8/8/8/5RK1 w - - 0 1',
    solutionUci: ['e7f8'],
    rating: 870,
    themeEn: 'Back-Rank Mate',
    themeHr: 'Mat po zadnjem redu',
    hintEn: 'Rook on f1 backs up the queen on f8.',
    hintHr: 'Top na f1 brani damu na f8 za čisti mat.',
  ),
  // 23. Queen Skewer winning Black Rook
  ChessPuzzle(
    id: 'p23',
    fen: 'r3k3/8/8/8/8/8/8/Q3K3 w - - 0 1',
    solutionUci: ['a1a8'],
    rating: 890,
    themeEn: 'Winning a Rook',
    themeHr: 'Osvajanje topa',
    hintEn: 'Take the undefended rook on a8 with check!',
    hintHr: 'Uzmi nezaštićenog topa na a8 sa šahom!',
  ),
  // 24. Back-Rank Mate (Black to move)
  ChessPuzzle(
    id: 'p24',
    fen: '6k1/5ppp/8/8/8/8/1q3PPP/6K1 b - - 0 1',
    solutionUci: ['b2b1'],
    rating: 860,
    themeEn: 'Back-Rank Mate (Black)',
    themeHr: 'Mat po 1. redu (Crni)',
    hintEn: 'White has no luft! Slide the queen to the 1st rank.',
    hintHr: 'Bijeli nema izlaz za kralja — spusti damu na 1. red.',
  ),
];
