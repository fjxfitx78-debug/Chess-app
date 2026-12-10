import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the standard starting position has 20 legal moves', () {
    final count = Chess.initial.legalMoves.values.fold<int>(
      0,
      (total, squares) => total + squares.squares.length,
    );
    expect(count, 20);
  });

  test('UCI move parsing preserves promotion suffixes', () {
    expect(NormalMove.fromUci('e7e8q').uci, 'e7e8q');
  });

  test('the starting position is not terminal', () {
    expect(Chess.initial.isGameOver, isFalse);
  });
}
