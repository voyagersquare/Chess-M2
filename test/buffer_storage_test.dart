import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_m2/data/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('in-app PGN/FEN buffer persists, deduplicates, orders newest-first, and clears', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService.instance;
    await storage.init();
    await storage.clearBuffer();

    expect(storage.buffer.value, isEmpty);
    expect(storage.latestBufferEntry, isNull);

    const fen1 = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';
    const pgn1 = '[White "Ti"]\n[Black "Stockfish 19"]\n[Result "1-0"]\n\n1. e4 e5 2. Nf3 Nc6 1-0';
    const fen2 = 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2';

    await storage.saveToBuffer(type: 'fen', content: fen1, label: 'Početni e4');
    await storage.saveToBuffer(type: 'pgn', content: pgn1, label: 'Ti vs SF19');
    await storage.saveToBuffer(type: 'fen', content: fen2, label: 'Poslije e5');

    expect(storage.buffer.value.length, 3);
    expect(storage.latestBufferEntry?.content, fen2);
    expect(storage.latestFenEntry?.content, fen2);
    expect(storage.latestPgnEntry?.content, pgn1);

    // Re-saving identical FEN promotes it to top without duplicating
    await storage.saveToBuffer(type: 'fen', content: fen1, label: 'Početni e4 opet');
    expect(storage.buffer.value.length, 3);
    expect(storage.latestFenEntry?.content, fen1);
    expect(storage.latestFenEntry?.label, 'Početni e4 opet');

    // Re-initializing from SharedPreferences preserves entries
    await storage.init();
    expect(storage.buffer.value.length, 3);
    expect(storage.latestBufferEntry?.content, fen1);

    // Delete single entry
    final toRemove = storage.latestPgnEntry!.id;
    await storage.deleteBufferEntry(toRemove);
    expect(storage.buffer.value.length, 2);
    expect(storage.latestPgnEntry, isNull);

    // Clear all
    await storage.clearBuffer();
    expect(storage.buffer.value, isEmpty);
  });
}
