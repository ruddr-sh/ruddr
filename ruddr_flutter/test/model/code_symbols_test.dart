import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/code_symbols.dart';

import '../support/bench_json.dart';

// The symbols around a line of a file (A152), as the path bar names them
// and the code keeps them over its top line: found among each level's by
// their first lines (A164), however many stand side by side, the last of
// them holding it, as before.

void main() {
  test(
    "Given the bench's symbols, its 5,255 samples side by side under its nine levels, "
    'when the symbols around its line 80,770 are read, '
    "then they are its nine levels, its last sample and that sample's sample, the outermost first.",
    () {
      final around = symbolsAround(BenchJson.symbols, BenchJson.lastSampleLine);

      expect(
        [for (final symbol in around) symbol.name],
        [
          'results',
          'sync',
          'offline',
          'device',
          'phase',
          'pass',
          'round',
          'batch',
          'samples',
          '5254',
          'sample',
        ],
      );
    },
  );

  test('Given a on line 4 from its column 0 to 10, and b on it from 12 to 20, '
      'when the symbols around line 4 at its column 5 are read, '
      'then a alone holds it.', () {
    final around = symbolsAround(
      const [
        CodeSymbol(
          name: 'a',
          kind: 13,
          line: 4,
          endLine: 4,
          nameLine: 4,
          nameStart: 6,
          end: 10,
        ),
        CodeSymbol(
          name: 'b',
          kind: 13,
          line: 4,
          endLine: 4,
          nameLine: 4,
          nameStart: 18,
          start: 12,
          end: 20,
        ),
      ],
      4,
      column: 5,
    );

    expect([for (final symbol in around) symbol.name], ['a']);
  });

  test('Given outer on lines 1 to 100, and inner beside it on lines 10 to 20, '
      'when the symbols around line 50 are read, '
      'then outer holds it.', () {
    final around = symbolsAround(const [
      CodeSymbol(
        name: 'outer',
        kind: 12,
        line: 1,
        endLine: 100,
        nameLine: 1,
        nameStart: 5,
      ),
      CodeSymbol(
        name: 'inner',
        kind: 12,
        line: 10,
        endLine: 20,
        nameLine: 10,
        nameStart: 5,
      ),
    ], 50);

    expect([for (final symbol in around) symbol.name], ['outer']);
  });

  test('Given later on lines 10 to 20, listed before earlier on lines 1 to 5, '
      'when the symbols around line 3 are read, '
      'then earlier holds it.', () {
    final around = symbolsAround(const [
      CodeSymbol(
        name: 'later',
        kind: 12,
        line: 10,
        endLine: 20,
        nameLine: 10,
        nameStart: 5,
      ),
      CodeSymbol(
        name: 'earlier',
        kind: 12,
        line: 1,
        endLine: 5,
        nameLine: 1,
        nameStart: 5,
      ),
    ], 3);

    expect([for (final symbol in around) symbol.name], ['earlier']);
  });
}
