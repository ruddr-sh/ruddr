import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import 'support/counted_reads.dart';
import 'support/fixtures.dart';

/// A page whose lines are read and parsed off the server's loop (S808) is the
/// one its file gives on it, wherever its windows fall.
void main() {
  late LinesAside aside;

  setUp(() {
    final reads = ReadsAside();
    addTearDown(reads.close);
    aside = LinesAside(reads.run, (_) => ClaudeAdapter.new);
  });

  /// The pages of [file] from its end to its start, the newest first, as
  /// [pager] makes them of an adapter: its lines read [aside] when given.
  Future<List<TranscriptPage>> pagesOf(
    TranscriptFile file,
    TranscriptPager Function(ClaudeAdapter adapter) pager, {
    LinesAside? aside,
  }) async {
    final made = pager(const ClaudeAdapter());
    final by = aside?.over(made.adapter) ?? made.adapter;
    final pages = <TranscriptPage>[];
    PagePosition? before;
    do {
      final page = await made.page(
        [file],
        before: before,
        aside: aside,
        adapterOf: (_) => by,
      );
      pages.add(page);
      before = page.before;
    } while (before != null);
    return pages;
  }

  /// The line of a message of yours that says [text].
  String prompt(String id, String text) => jsonEncode({
    'type': 'user',
    'uuid': id,
    'timestamp': '2026-12-27T08:00:00.000Z',
    'message': {'role': 'user', 'content': text},
  });

  /// What [pages] hold, and where each ends.
  List<Object?> held(List<TranscriptPage> pages) => [
    for (final page in pages)
      [
        for (final item in page.items) item.toJson(),
        page.before?.offset,
      ],
  ];

  test(
    'Given the main Claude transcript, '
    'when it is paged aside from its end to its start in windows of 512 bytes, its pages three items long, '
    'then each page is the one read on the loop.',
    () async {
      final path = '${(await scratchFolder()).path}/main.jsonl';
      await File(fixture('claude/main.jsonl')).copy(path);
      final file = TranscriptFile(
        key: 'main',
        path: path,
        agent: AgentKind.claude,
      );
      TranscriptPager pager(ClaudeAdapter adapter) => TranscriptPager(
        adapter: adapter,
        window: 512,
        minItems: 3,
        lookAhead: 1024,
      );

      final pages = await pagesOf(file, pager, aside: aside);

      expect(held(pages), held(await pagesOf(file, pager)));
    },
  );

  test(
    'Given a transcript of 400 messages, '
    'when it is paged aside from its end to its start in windows of 4 KiB, looking 2 KiB ahead, '
    'then each of its lines is read once, but for one cut in two by each go at the file (S945).',
    () async {
      final path = '${(await scratchFolder()).path}/s-1.jsonl';
      final lines = [
        for (var n = 100; n < 500; n++) prompt('u-$n', 'Message $n.'),
      ];
      await writeLines(path, lines);
      final reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
      var goes = 0;
      final onLoop = LinesAside(<R>(read) async {
        goes++;
        return read();
      }, (_) => ClaudeAdapter.new);

      await reads.run(
        () => pagesOf(
          TranscriptFile(
            key: 's-1',
            path: path,
            to: File(path).lengthSync(),
            agent: AgentKind.claude,
          ),
          (adapter) => TranscriptPager(
            adapter: adapter,
            window: 4096,
            minItems: 3,
            lookAhead: 2048,
          ),
          aside: onLoop,
        ),
      );

      final line = utf8.encode('${lines.first}\n').length;
      expect(
        reads.bytes,
        lessThanOrEqualTo(File(path).lengthSync() + goes * line),
      );
    },
  );

  group(
    'Given a transcript of "Before", a line longer than the largest window, and "After",',
    () {
      late TranscriptFile file;
      late int bigStart;

      setUp(() async {
        final first = prompt('u-1', 'Before');
        bigStart = utf8.encode(first).length + 1;
        file = TranscriptFile(
          key: 's-9',
          path: '${(await scratchFolder()).path}/s-9.jsonl',
          agent: AgentKind.claude,
        );
        await writeLines(file.path, [
          first,
          prompt('u-2', 'x' * 5000),
          prompt('u-3', 'After'),
        ]);
      });

      test(
        'when it is paged aside, '
        'then the long line is a tooLarge stub named by its offset, between the others.',
        () async {
          final pages = await pagesOf(
            file,
            (adapter) => TranscriptPager(
              adapter: adapter,
              window: 256,
              maxWindow: 1024,
              lookAhead: 512,
            ),
            aside: aside,
          );

          expect(
            [for (final item in pages.single.items) (item.kind, item.id)],
            [
              (ChatItemKind.userText, 'u-1'),
              (ChatItemKind.tooLarge, 's-9@$bigStart'),
              (ChatItemKind.userText, 'u-3'),
            ],
          );
        },
      );
    },
  );

  test(
    'Given a transcript of "Before", a line of over 3 MiB, and "After", the largest window 1 MiB, '
    'when it is paged aside, looking 64 KiB ahead, '
    'then the long line is a tooLarge stub named by its offset, between the others.',
    () async {
      const mib = 1024 * 1024;
      final first = prompt('u-1', 'Before');
      final file = TranscriptFile(
        key: 's-9',
        path: '${(await scratchFolder()).path}/s-9.jsonl',
        agent: AgentKind.claude,
      );
      await writeLines(file.path, [
        first,
        prompt('u-2', 'x' * (3 * mib)),
        prompt('u-3', 'After'),
      ]);

      final pages = await pagesOf(
        file,
        (adapter) => TranscriptPager(
          adapter: adapter,
          maxWindow: mib,
          lookAhead: 64 * 1024,
        ),
        aside: aside,
      );

      expect(
        [
          for (final page in pages.reversed)
            for (final item in page.items) (item.kind, item.id),
        ],
        [
          (ChatItemKind.userText, 'u-1'),
          (ChatItemKind.tooLarge, 's-9@${utf8.encode(first).length + 1}'),
          (ChatItemKind.userText, 'u-3'),
        ],
      );
    },
  );

  test(
    'Given a transcript whose file is gone, '
    'when it is paged aside, '
    'then its page is empty, and the chat starts there.',
    () async {
      final file = TranscriptFile(
        key: 'gone',
        path: '${(await scratchFolder()).path}/gone.jsonl',
        agent: AgentKind.claude,
      );

      final pages = await pagesOf(
        file,
        (adapter) => TranscriptPager(adapter: adapter),
        aside: aside,
      );

      expect(pages.single.items, isEmpty);
    },
  );
}
