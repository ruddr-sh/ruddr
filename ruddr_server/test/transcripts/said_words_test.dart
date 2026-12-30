import 'dart:convert';

import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/one_line.dart';
import 'package:ruddr_server/src/transcripts/said_words.dart';
import 'package:test/test.dart';

// The look through the words kept of what was said (S836), in their bytes:
// it finds what FindWords finds in the words themselves.

/// One thing said in a chat, [words], as its chat's kept words hold it, by
/// its item's [id] (mechanics only).
String keptLine(String words, {String id = 'r1'}) {
  final line = StringBuffer();
  KeptSaid(
    words: words,
    kind: ChatFoundKind.agent,
    itemId: id,
    at: DateTime.utc(2026, 12, 23, 15, 2),
    source: 0,
    offset: 4096,
  ).writeTo(line);
  return '$line';
}

/// The words of each of [said] that a look for [typed] finds, in the order
/// they're kept (mechanics only).
List<String> foundOf(String typed, List<String> said) {
  final bytes = utf8.encode([for (final each in said) keptLine(each)].join());
  final found = <String>[];
  SaidLook(FindWords.of(typed)).linesIn(
    bytes,
    0,
    bytes.length,
    (start, sign, end) => found.add(utf8.decode(bytes.sublist(start, sign))),
  );
  return found;
}

void main() {
  test(
    'Given "Where is the tide?" and "The harbor sleeps." kept, '
    'when "TIDE" is looked for, '
    'then the first alone is found.',
    () {
      final found = foundOf('TIDE', [
        'Where is the tide?',
        'The harbor sleeps.',
      ]);

      expect(found, ['Where is the tide?']);
    },
  );

  test(
    'Given "As observações da maré" kept, '
    'when "observacoes mare" is looked for, with no accent, '
    'then it is found.',
    () {
      final found = foundOf('observacoes mare', ['As observações da maré']);

      expect(found, ['As observações da maré']);
    },
  );

  test(
    'Given "The cafe opens." kept, '
    'when "café" is looked for, with its accent, '
    'then it is found.',
    () {
      final found = foundOf('café', ['The cafe opens.']);

      expect(found, ['The cafe opens.']);
    },
  );

  test(
    'Given "Voce\u0302 viu?" kept, its accent written after its letter, '
    'when "você" is looked for, '
    'then it is found.',
    () {
      final found = foundOf('você', ['Voce\u0302 viu?']);

      expect(found, ['Voce\u0302 viu?']);
    },
  );

  test(
    'Given "It is unhelpful." kept, '
    'when "help" is looked for, which stands within a word, '
    'then it is found.',
    () {
      final found = foundOf('help', ['It is unhelpful.']);

      expect(found, ['It is unhelpful.']);
    },
  );

  test(
    'Given "the tide is in" and "the harbor\'s own tide" kept, '
    'when "tide harbor" is looked for, '
    'then only the one that says both, in any order, is found.',
    () {
      final found = foundOf('tide harbor', [
        'the tide is in',
        "the harbor's own tide",
      ]);

      expect(found, ["the harbor's own tide"]);
    },
  );

  test(
    'Given "the tide is in" and "is the old tide in" kept, '
    'when "the tide" is looked for in quotes, '
    'then only the one that says them together is found.',
    () {
      final found = foundOf('"the tide"', [
        'the tide is in',
        'is the old tide in',
      ]);

      expect(found, ['the tide is in']);
    },
  );

  test(
    'Given "A boat 🚢 left" kept, '
    'when "🚢" is looked for, '
    'then it is found.',
    () {
      final found = foundOf('🚢', ['A boat 🚢 left', 'No boat left']);

      expect(found, ['A boat 🚢 left']);
    },
  );

  test(
    "Given a message's images kept, harbor.png and chart.png, "
    'when "harbor chart" is looked for, which neither name holds, '
    'then nothing is found.',
    () {
      final found = foundOf('harbor chart', ['harbor.png\x02chart.png']);

      expect(found, isEmpty);
    },
  );

  test(
    "Given a message's images kept, harbor.png, chart.png and old chart.png, "
    'when "chart old" is looked for, '
    'then the message is found, by the last name alone.',
    () {
      const names = 'harbor.png\x02chart.png\x02old chart.png';

      final found = foundOf('chart old', [names]);
      final words = KeptSaid.parse(
        keptLine(names).trimRight(),
      )?.heldBy(FindWords.of('chart old'));

      expect(found, [names]);
      expect(words, 'old chart.png');
    },
  );

  test(
    "Given an answer kept with its item's id, r1, "
    'when "r1" is looked for, '
    'then nothing is found.',
    () {
      final found = foundOf('r1', ['The tide is in.']);

      expect(found, isEmpty);
    },
  );

  test(
    'Given a mail kept, with who it came from, its words of three lines on one, '
    'when its line is read back, '
    'then it is the mail as it was kept.',
    () {
      final kept = KeptSaid(
        words: onOneLine('Check\n\nthe\tparser'),
        kind: ChatFoundKind.mailOut,
        itemId: 'm1',
        at: DateTime.utc(2026, 12, 23, 15, 2, 7, 123, 456),
        thread: 12,
      );
      final line = StringBuffer();
      kept.writeTo(line);

      final read = KeptSaid.parse('$line'.trimRight());

      expect(
        (read?.words, read?.kind, read?.itemId, read?.at, read?.thread),
        (
          'Check the parser',
          ChatFoundKind.mailOut,
          'm1',
          DateTime.utc(2026, 12, 23, 15, 2, 7, 123, 456),
          12,
        ),
      );
    },
  );
}
