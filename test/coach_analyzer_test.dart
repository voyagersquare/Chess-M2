import 'package:flutter_test/flutter_test.dart';
import 'package:chess_m2/core/chess_position.dart';
import 'package:chess_m2/core/chess_types.dart';
import 'package:chess_m2/engine/coach_analyzer.dart';
import 'package:chess_m2/engine/engine_models.dart';

void main() {
  test('winChanceWhite and moveAccuracy follow expected bounds', () {
    expect(CoachAnalyzer.winChanceWhite(0), closeTo(50.0, 0.2));
    expect(CoachAnalyzer.winChanceWhite(500), greaterThan(80.0));
    expect(CoachAnalyzer.winChanceWhite(-500), lessThan(20.0));
    expect(CoachAnalyzer.winChanceWhite(9990), 100.0);
    expect(CoachAnalyzer.moveAccuracy(0.0), closeTo(100.0, 0.01));
    expect(CoachAnalyzer.moveAccuracy(25.0), lessThan(40.0));
  });

  test('move classification distinguishes best, inaccuracy, mistake, blunder', () {
    expect(
      CoachAnalyzer.classifyMove(
        winPctLoss: 0,
        isBestMove: true,
        isSacrifice: false,
        evalAfterFromMoverCp: 50,
      ),
      MoveClassification.best,
    );
    expect(
      CoachAnalyzer.classifyMove(
        winPctLoss: 8,
        isBestMove: false,
        isSacrifice: false,
        evalAfterFromMoverCp: 0,
      ),
      MoveClassification.inaccuracy,
    );
    expect(
      CoachAnalyzer.classifyMove(
        winPctLoss: 15,
        isBestMove: false,
        isSacrifice: false,
        evalAfterFromMoverCp: -100,
      ),
      MoveClassification.mistake,
    );
    expect(
      CoachAnalyzer.classifyMove(
        winPctLoss: 30,
        isBestMove: false,
        isSacrifice: false,
        evalAfterFromMoverCp: -400,
      ),
      MoveClassification.blunder,
    );
  });

  test('hanging piece detection finds undefended queen', () {
    final pos = ChessPosition.fromFen('4k3/8/8/3q4/8/2N5/8/4K3 w - - 0 1');
    final hanging = CoachAnalyzer.findHangingPieces(pos, Side.black);
    expect(hanging, isNotEmpty);
    expect(hanging.first.piece.type, PieceType.queen);
  });
}
