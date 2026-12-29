import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/message_words.dart' show messageWordsOf;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/find_scan.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

// How a Find in a chat reads (S758): a line of a transcript is told by its
// bytes alone, before it's read, and what it finds is shown by the words
// round it.

/// Which of [lines], by their places, may hold [typed], as a transcript's
/// bytes tell it (mechanics only).
List<int> holding(String typed, List<String> lines) {
  final bytes = Uint8List.fromList(
    utf8.encode(lines.map((line) => '$line\n').join()),
  );
  final starts = <int>[];
  var start = 0;
  for (final line in lines) {
    starts.add(start);
    start += utf8.encode(line).length + 1;
  }
  return [
    for (final line in WordBytes(
      FindWords.of(typed),
    ).linesIn(bytes, 0, bytes.length))
      starts.indexOf(line.start),
  ];
}

/// The words [excerpt] marks (mechanics only).
List<String> marked(Excerpt excerpt) => [
  for (final (:start, :end) in excerpt.marks)
    excerpt.text.substring(start, end),
];

/// Each word the contract kit's transcripts of [agent] say, its message, its
/// agent's or a mail's as its page reads it, that a search would pass by:
/// its line isn't told by its bytes, or not as one that may say it
/// (mechanics only).
List<String> passedBy(AgentKind agent) {
  final adapter = adapterFor(agent);
  final folder = Directory('${Kit.named(agent.name).folder}/transcripts');
  final passed = <String>[];
  var said = 0;
  for (final file in folder.listSync().whereType<File>()) {
    if (!file.path.endsWith('.jsonl')) continue;
    for (final line in file.readAsLinesSync()) {
      final entry = adapter.parse(line);
      if (entry is! ItemEntry) continue;
      final bytes = Uint8List.fromList(utf8.encode('$line\n'));
      for (final item in [entry.item, ...entry.after]) {
        if (!_said.contains(item.kind)) continue;
        for (final word in messageWordsOf(item.text ?? '').split(_spaces)) {
          final words = FindWords.of(word);
          if (words.isEmpty) continue;
          said++;
          final told = WordBytes(words);
          if (adapter.maySay(line) &&
              (!told.tells ||
                  told.linesIn(bytes, 0, bytes.length).isNotEmpty)) {
            continue;
          }
          passed.add('${file.uri.pathSegments.last}: ${item.kind.name}: $word');
        }
      }
    }
  }
  // It read some: none passed by means something.
  expect(said, isPositive);
  return passed;
}

final _spaces = RegExp(r'\s+');

const _said = {
  ChatItemKind.userText,
  ChatItemKind.assistantText,
  ChatItemKind.progressNote,
  ChatItemKind.fromAgent,
  ChatItemKind.toAgent,
  ChatItemKind.startedAgent,
};

void main() {
  test(
    "Given Claude's recorded transcripts, "
    'when each word they say is looked for in the bytes of its line, '
    'then none is passed by.',
    () => expect(passedBy(AgentKind.claude), isEmpty),
  );

  test(
    "Given Codex's recorded transcripts, "
    'when each word they say is looked for in the bytes of its line, '
    'then none is passed by.',
    () => expect(passedBy(AgentKind.codex), isEmpty),
  );

  test(
    "Given Grok's recorded transcripts, "
    'when each word they say is looked for in the bytes of its line, '
    'then none is passed by.',
    () => expect(passedBy(AgentKind.grok), isEmpty),
  );

  test(
    "Given Antigravity's recorded transcripts, "
    'when each word they say is looked for in the bytes of its line, '
    'then none is passed by.',
    () => expect(passedBy(AgentKind.antigravity), isEmpty),
  );

  test(
    'Given lines that write "Observações" in UTF-8, as JSON escapes it, with its accents apart and in capitals, and one with none of it, '
    'when "observacoes" is looked for in their bytes, '
    'then each that writes it is told, and no other.',
    () {
      expect(
        holding('observacoes', [
          '{"text":"As Observações de maio"}',
          r'{"text":"As Observa\u00e7\u00f5es de maio"}',
          '{"text":"As Observac\u0327o\u0303es de maio"}',
          '{"text":"AS OBSERVAÇÕES"}',
          '{"text":"As observadas"}',
        ]),
        [0, 1, 2, 3],
      );
    },
  );

  test(
    "Given lines whose Markdown stands within a word, as **con**text, `con`text and con\\*text, "
    'when "context" is looked for in their bytes, '
    'then each is told.',
    () {
      expect(
        holding('context', [
          '{"text":"its **con**text"}',
          '{"text":"its `con`text"}',
          r'{"text":"its con\\*text"}',
        ]),
        [0, 1, 2],
      );
    },
  );

  test(
    'Given a line with two words apart, one with each alone, and one with both over a line break, '
    'when both are looked for in their bytes, '
    'then those that hold the two are told.',
    () {
      expect(
        holding('window context', [
          '{"text":"The context of a window"}',
          '{"text":"The context"}',
          '{"text":"A window"}',
          r'{"text":"A window\ncontext"}',
        ]),
        [0, 3],
      );
    },
  );

  test(
    'Given lines in Greek and Cyrillic, '
    'when a word of each is looked for in small letters without its accents, '
    'then its line is told.',
    () {
      const lines = ['{"text":"Η Αθήνα"}', '{"text":"Код Окна"}'];

      expect(holding('αθηνα', lines), [0]);
      expect(holding('окна', lines), [1]);
    },
  );

  test(
    'Given a text shorter than an excerpt, on three lines, '
    'when its excerpt is made for a word it holds, '
    'then it is the whole text on one line, the word marked.',
    () {
      final excerpt = excerptOf(
        'The ring\nis how full\n\nits context is.',
        FindWords.of('context'),
      );

      expect(excerpt.text, 'The ring is how full its context is.');
      expect(marked(excerpt), ['context']);
    },
  );

  group('Given a long text with a word in its middle,', () {
    late String text;

    setUp(() {
      text =
          '${List.filled(60, 'harbor').join(' ')} context '
          '${List.filled(60, 'tide').join(' ')}';
    });

    group('when its excerpt is made for that word,', () {
      late Excerpt excerpt;

      setUp(() {
        excerpt = excerptOf(text, FindWords.of('context'));
      });

      test('then it holds at most what an excerpt does.', () {
        expect(excerpt.text.length, lessThanOrEqualTo(excerptMost));
      });

      test('then it holds the word, marked, and words on each side.', () {
        expect(excerpt.text, contains('harbor context tide'));
        expect(marked(excerpt), ['context']);
      });

      test('then it is cut between two words, with … at each end.', () {
        expect(excerpt.text, matches(RegExp(r'^…(harbor )+context( tide)+…$')));
      });
    });
  });

  test(
    'Given a long text that ends with a word, '
    'when its excerpt is made for that word, '
    'then as much of what comes before it shows as fits, cut at its start alone.',
    () {
      final excerpt = excerptOf(
        '${List.filled(60, 'harbor').join(' ')} context',
        FindWords.of('context'),
      );

      expect(excerpt.text, matches(RegExp(r'^…(harbor )+context$')));
      expect(excerpt.text.length, lessThanOrEqualTo(excerptMost));
      expect(
        excerpt.text.length + 'harbor '.length,
        greaterThan(excerptMost),
      );
    },
  );

  test(
    'Given a text of one unbroken word far longer than an excerpt, '
    'when its excerpt is made for letters in its middle, '
    'then it is cut within the word, and still marks them.',
    () {
      final excerpt = excerptOf(
        '${'a' * 400}tide${'b' * 400}',
        FindWords.of('tide'),
      );

      expect(excerpt.text.length, lessThanOrEqualTo(excerptMost));
      expect(marked(excerpt), ['tide']);
    },
  );

  test(
    'Given a long text that ends with a phrase of 140 characters, '
    'when its excerpt is made for that phrase in quotes, '
    'then as much of it as shows is marked.',
    () {
      final phrase = List.filled(20, 'harbor').join(' ').padRight(140, 's');

      final excerpt = excerptOf(
        '${List.filled(60, 'tide').join(' ')} $phrase',
        FindWords.of('"$phrase"'),
      );

      final [shown] = marked(excerpt);
      expect(shown, startsWith('harbor harbor'));
      expect(phrase, startsWith(shown));
      expect(excerpt.text, endsWith('$shown…'));
    },
  );
}
