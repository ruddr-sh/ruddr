import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/code_grammar.dart';
import 'package:ruddr_flutter/src/model/code_symbols.dart';

// A long JSON file of a benchmark's results (A163), every word of it made
// up, in the shape of the one the owner opened: 80,781 lines, 5,265 pairs
// of brackets, 11 deep, its longest line 654 characters; and its symbols
// as a JSON language server gives them, one for each property and each
// item of an array.

/// The bench's results: its lines, and its symbols.
abstract final class BenchJson {
  /// How many lines it has.
  static const count = 80781;

  /// The objects and the array its samples stand in, the outermost first,
  /// each opening on its own line under the file's own object.
  static const _levels = [
    'results',
    'sync',
    'offline',
    'device',
    'phase',
    'pass',
    'round',
    'batch',
    'samples',
  ];

  /// Each sample's properties but its last, `sample`, which says which it
  /// is; the first [_extra] samples have one more, [_more].
  static const _measures = [
    'durationMs',
    'rows',
    'bytes',
    'retries',
    'queued',
    'sent',
    'acked',
    'conflicts',
    'merged',
    'dropped',
    'peakMb',
    'cpu',
  ];
  static const _more = 'gcMs';
  static const _samples = 5255;
  static const _extra = 1935;

  /// Its samples' indent.
  static final _pad = '  ' * (_levels.length + 1);

  /// Its lines.
  static final lines = _linesOf();

  /// Its text, its lines joined, as git reads it.
  static final text = lines.join('\n');

  /// Its line 2, the longest, which names the bench.
  static final line2 = '  "benchmark": "${'x' * 636}",';

  /// Its last sample's last line, which says which it is, and its line's
  /// number, from 1: line 80,770.
  static final lastSample = lines[lastSampleLine - 1];
  static final lastSampleLine =
      lines.lastIndexWhere((line) => line.contains('"sample"')) + 1;

  static List<String> _linesOf() {
    final lines = ['{', line2];
    for (final (at, name) in _levels.indexed) {
      final opens = at == _levels.length - 1 ? '[' : '{';
      lines.add('${'  ' * (at + 1)}"$name": $opens');
    }
    for (var sample = 0; sample < _samples; sample++) {
      lines.add('$_pad{');
      for (final (at, name) in [
        ..._measures,
        if (sample < _extra) _more,
      ].indexed) {
        lines.add('$_pad  "$name": ${sample * 7 + at}.${at + 1},');
      }
      lines.add('$_pad  "sample": $sample');
      lines.add(sample == _samples - 1 ? '$_pad}' : '$_pad},');
    }
    for (var at = _levels.length - 1; at >= 0; at--) {
      lines.add('${'  ' * (at + 1)}${at == _levels.length - 1 ? ']' : '}'}');
    }
    lines.add('}');
    return List.unmodifiable(lines);
  }

  /// Its symbols, as a JSON server reads them: the bench's name, then each
  /// level, each sample by its index in its array, and each property of
  /// each sample, a number's.
  static final symbols = _symbolsOf();

  static List<CodeSymbol> _symbolsOf() {
    // Each sample's lines from its `{`, the first sample's line 12.
    var line = 3 + _levels.length;
    final samples = <CodeSymbol>[];
    for (var sample = 0; sample < _samples; sample++) {
      final from = line;
      final names = [..._measures, if (sample < _extra) _more, 'sample'];
      final properties = [
        for (final (at, name) in names.indexed)
          _property(name, from + 1 + at, kind: 16),
      ];
      line = from + names.length + 2;
      samples.add(
        CodeSymbol(
          name: '$sample',
          kind: 2,
          line: from,
          endLine: line - 1,
          nameLine: from,
          nameStart: _pad.length,
          start: _pad.length,
          end: _pad.length + 1,
          children: properties,
        ),
      );
    }
    var children = samples;
    for (var at = _levels.length - 1; at >= 0; at--) {
      final indent = 2 * (at + 1);
      children = [
        CodeSymbol(
          name: _levels[at],
          kind: at == _levels.length - 1 ? 18 : 2,
          line: 3 + at,
          endLine: count - 1 - at,
          nameLine: 3 + at,
          nameStart: indent + 1,
          nameLength: _levels[at].length,
          start: indent,
          end: indent + 1,
          children: children,
        ),
      ];
    }
    return List.unmodifiable([
      _property('benchmark', 2, kind: 15),
      ...children,
    ]);
  }

  /// The property [name] on [line], of [kind] as LSP numbers them.
  static CodeSymbol _property(String name, int line, {required int kind}) {
    final text = lines[line - 1];
    final start = text.indexOf('"');
    return CodeSymbol(
      name: name,
      kind: kind,
      line: line,
      endLine: line,
      nameLine: line,
      nameStart: start + 1,
      nameLength: name.length,
      start: start,
      end: text.length,
    );
  }
}

/// [text]'s colours as the JSON grammar reads them, read now, on the
/// grammar's own thread: a text this long is read there, which a test's
/// clock can't wait for, and kept, so the app reads them from memory.
Future<void> readJsonColours(WidgetTester tester, String text) async {
  await tester.runAsync(() => CodeGrammar.shared.readSoon(text, 'json'));
}
