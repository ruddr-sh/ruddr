import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesNoted;
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/kept_box_draft.dart';
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/send_to.dart';

// The file a device keeps what waits for the server in (A515; chat.md,
// *Your message shows as you send it*): there only while something does,
// and in no backup of a phone's, whose rules name its folder.

/// "/loop 5m Watch the build @README.md" to chat 4, with pasted-1432.png,
/// sent at 14:30 on 6 November 2026.
KeptSend _loopWithImage() => KeptSend(
  sendId: 'w1-4',
  at: DateTime(2026, 11, 6, 14, 30),
  words: '/loop 5m Watch the build @README.md',
  images: [
    YourImage(
      name: 'pasted-1432.png',
      bytes: Uint8List.fromList([137, 80, 78, 71]),
    ),
  ],
  chips: const [
    MessageChip(kind: ChipKind.file, start: 25, end: 35, value: 'README.md'),
  ],
  to: const ToChat(
    ChatId(4),
    shown: 'Watch the build @README.md',
    goal: GoalLine(step: GoalStep.started, loop: true, everySeconds: 300),
  ),
  box: DraftPlace.chat(const ChatId(4), ''),
  draft: 7,
);

/// "Both, please." to chat 4's thread 12, keeping its draft.
KeptSend _reply() => KeptSend(
  sendId: 'w1-5',
  at: DateTime(2026, 11, 6, 14, 31),
  words: 'Both, please.',
  to: const ToChat(
    ChatId(4),
    thread: ChatThreadId(12),
    shown: 'Both, please.',
    keepsDraft: true,
  ),
);

/// One of everything you send but a message, each with all it can carry.
final _everyKind = <SendTo>[
  const ToAnswer(
    DecisionId(8),
    chat: ChatId(4),
    version: 2,
    options: [TitledOption('A', 'Docked')],
    withNotes: true,
  ),
  const ToDecisionNote(DecisionId(8), chat: ChatId(4), version: 2, pin: 'B'),
  const ToDecisionEdit(DecisionId(8), 'n2'),
  const ToNewNote(
    PageId(3),
    version: 4,
    path: '#rules > p',
    text: 'One layer at a time',
    address: '#rules',
    quoted: QuotedWords(text: 'One layer', start: 0),
    via: NewNoteVia.comment,
  ),
  const ToPageNote(PageId(3), 'n4', PageWords.editDraft, gitHub: 501),
  const ToPageNote(
    PageId(3),
    'n4',
    PageWords.comment,
    under: 'It returns early.',
  ),
  const ToPageNote(PageId(3), 'n4', PageWords.resolve),
  const ToGitHubThread(
    PageId(3),
    501,
    OnGitHub.askDraft,
    path: 'lib/picker.dart:42-43',
  ),
  const ToIssue(ProjectId(5), 6150, on: PageId(9), version: 1, asksDraft: true),
  const ToFileLines(
    ProjectId(5),
    '/work/kestrel',
    path: 'lib/socket_path.dart',
    first: 7,
    last: 8,
    noted: FilesNoted(
      lines: ['  final session = name;', ''],
      marks: 'AbC1-_x2',
    ),
    topic: 'The session',
    chat: ChatId(4),
    named: ChatId(6),
  ),
  ToNewThread(
    const ChatId(4),
    title: 'Round 4',
    from: 'm12',
    fromAt: DateTime(2026, 11, 6, 14, 20),
    quoted: const QuotedWords(text: 'what waits', start: 31),
  ),
  const ToThreadResolve(ChatId(4), ChatThreadId(12)),
  const ToStateBlock(ChatId(4), 'S25'),
  const ToStage(ChatId(4), at: [8, null]),
  const ToReviewSummary(PageId(3)),
  const ToNewChat(
    kind: AgentKind.claude,
    folder: '/work/kestrel',
    seed: 'as56',
    role: 'reviewer',
    model: 'opus',
    effort: 'high',
    name: 'Search',
  ),
  const ToStartingChat('w1-6', shown: 'And the harbor.'),
  const ToIssueReply(ProjectId(5), 6150),
  const ToNewIssue(
    ProjectId(5),
    'n7',
    title: 'Keep the berths level',
    noted: '9f86d081',
    holdsPictures: true,
  ),
  const ToPress('{"to":4}'),
];

/// Everything [send] holds, in words.
String _told(KeptSend send) => switch (send.to) {
  final ToChat to =>
    '${send.sendId} ${send.at} "${send.words}" '
        '${send.images.map((image) => '${image.name} ${image.bytes}')} '
        '${send.chips} to ${to.chat.value} ${to.thread?.value} '
        '"${to.shown}" ${to.goal?.loop} ${to.goal?.everySeconds} '
        '${to.keepsDraft} ${send.box} ${send.draft}',
  _ => jsonEncode(send.toJson()),
};

void main() {
  late Directory folder;
  late KeptSendsFile file;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('sends-');
    file = KeptSendsFile(File('${folder.path}/unsent/sends.json'));
  });

  tearDown(() => folder.delete(recursive: true));

  test(
    'Given a loop with an image and a chip, and a reply in a thread, that wait for the server, '
    'when the device keeps them and reads them at its next start, '
    'then each is as it was sent, tied to its pairing.',
    () async {
      final sends = [_loopWithImage(), _reply()];

      file.keep(KeptSends('pairing-1', sends));
      await file.written;
      final read = await KeptSendsFile(file.file).read();

      expect(
        (read.pairing, read.sends.map(_told).join('\n')),
        ('pairing-1', sends.map(_told).join('\n')),
      );
    },
  );

  test('Given one of everything else you send that waits for the server, '
      'when the device keeps them and reads them at its next start, '
      'then each is as it was sent, with the box it was written in.', () async {
    final sends = [
      for (final (at, to) in _everyKind.indexed)
        KeptSend(
          sendId: 'w1-$at',
          at: DateTime(2026, 11, 6, 14, at),
          words: 'Both, please.',
          to: to,
          box: DraftPlace.page(const PageId(3), 'n4'),
          draft: 12,
          beside: '{"picks":["A"]}',
        ),
    ];

    file.keep(KeptSends('pairing-1', sends));
    await file.written;
    final read = await KeptSendsFile(file.file).read();

    expect(read.sends.map(_told).join('\n'), sends.map(_told).join('\n'));
  });

  test(
    "Given a message to chat 4 that a build before boxes kept, with its draft's number, "
    'when this build reads it, '
    "then its box is the chat's composer, by that number.",
    () {
      final kept = KeptSendsFile.encode(
        KeptSends('pairing-1', [
          KeptSend(
            sendId: 'w1-4',
            at: DateTime(2026, 11, 6, 14, 30),
            words: 'Watch the build',
            to: const ToChat(ChatId(4), shown: 'Watch the build'),
          ),
        ]),
      ).replaceFirst('"shown":', '"draft":7,"shown":');

      final read = KeptSendsFile.decode(kept).sends.single;

      expect((read.box, read.draft), (DraftPlace.chat(const ChatId(4), ''), 7));
    },
  );

  test('Given a reply the device keeps, '
      'when nothing waits any more, '
      "then there's no file.", () async {
    file.keep(KeptSends('pairing-1', [_reply()]));
    await file.written;
    final kept = file.file.existsSync();

    file.keep(const KeptSends('pairing-1', []));
    await file.written;

    expect((kept, file.file.existsSync()), (true, false));
  });

  test(
    'Given a new thread begun in chat 4, with its title, its picture and its chip, that the server does not have, '
    'when the device keeps it and reads it at its next start, '
    'then it is as you left it.',
    () async {
      final begun = KeptBoxDraft(
        place: DraftPlace.chat(const ChatId(4), 'thread'),
        at: DateTime.utc(2026, 11, 6, 14, 30),
        over: 7,
        draft: const BoxDraft(
          text: 'Look at  in #docs/belt.md',
          chips: [
            MessageChip(
              kind: ChipKind.file,
              start: 12,
              end: 25,
              value: 'docs/belt.md',
            ),
          ],
          title: 'Round 5',
          extra: '{"from":{"item":"i4"}}',
        ),
        pictures: [
          (
            image: YourImage(
              name: 'gauge.png',
              bytes: Uint8List.fromList([137, 80, 78, 71]),
            ),
            at: 8,
          ),
        ],
      );

      file.keep(KeptSends('pairing-1', const [], boxes: [begun]));
      await file.written;
      final read = await KeptSendsFile(file.file).read();

      final KeptBoxDraft(:place, :at, :over, :draft, :pictures) =
          read.boxes.single;
      expect(place, begun.place);
      expect((at.toUtc(), over, draft), (begun.at, 7, begun.draft));
      expect(pictures.single, begun.pictures.single);
    },
  );

  test(
    "Given an issue's box a note that went late took the draft numbered 4 of, with the server yet to let go of it, "
    'when the device keeps it and reads it at its next start, '
    'then it says so still (the coordinator on A622, round 2).',
    () async {
      file.keep(
        KeptSends(
          'pairing-1',
          const [],
          boxes: [
            KeptBoxDraft(
              place: DraftPlace.issue(const ProjectId(1), 5, null),
              at: DateTime.utc(2026, 11, 6, 14, 30),
              over: 4,
              went: 4,
              draft: BoxDraft.none,
            ),
          ],
        ),
      );
      await file.written;
      final read = await KeptSendsFile(file.file).read();

      expect(read.boxes.single.went, 4);
    },
  );

  test("Given a new chat's box with its role and agent picked, no word in it, "
      'when the device keeps it and reads it at its next start, '
      'then the picks are as you left them.', () async {
    const picks = NewChatDraft(
      project: ProjectId(2),
      folder: '/srv/atlas',
      kind: AgentKind.codex,
      kindChosen: true,
      role: 'reviewer',
      roleChosen: true,
      effort: 'high',
      seed: 'as56',
      name: 'Crates',
    );

    file.keep(
      KeptSends(
        'pairing-1',
        const [],
        boxes: [
          KeptBoxDraft(
            place: const DraftPlace.newChat('w1-7'),
            at: DateTime.utc(2026, 11, 6, 14, 30),
            draft: const BoxDraft(newChat: picks),
          ),
        ],
      ),
    );
    await file.written;
    final read = await KeptSendsFile(file.file).read();

    expect(read.boxes.single.draft.newChat, picks);
  });

  test('Given a file from a build before boxes were kept, '
      'when this build reads it, '
      'then its reply is there, and no box.', () {
    final kept = KeptSendsFile.encode(KeptSends('pairing-1', [_reply()]));

    final read = KeptSendsFile.decode(kept);

    expect(
      (kept.contains('boxes'), read.sends.length, read.boxes.length),
      (false, 1, 0),
    );
  });

  test('Given a file that was cut short, '
      'when the device reads it, '
      'then nothing waits.', () async {
    await file.file.parent.create();
    await file.file.writeAsString('{"pairing":"pairing-1","sends":[{"id"');

    final read = await file.read();

    expect((read.pairing, read.sends.length), (null, 0));
  });

  test('Given a send of a kind a later build keeps, beside a reply, '
      'when this build reads them, '
      'then the reply is there, and the other is left out.', () {
    final kept = KeptSendsFile.encode(KeptSends('pairing-1', [_reply()]))
        .replaceFirst(
          '"sends":[',
          '"sends":[{"id":"w1-9","at":"2026-11-06T14:30:00Z",'
              '"to":{"kind":"later"},"words":"B"},',
        );

    final read = KeptSendsFile.decode(kept);

    expect(read.sends.map(_told).join('\n'), _told(_reply()));
  });

  test(
    "Given a message kept, one of its box's writes unanswered, by a build that counted none, "
    'when a later build reads it, '
    'then it goes on, as it stood.',
    () {
      final kept = jsonDecode(KeptSendsFile.encode(KeptSends('p', [_reply()])));
      ((kept as Map)['sends'] as List).single['writing'] = 'a digest of words';

      final read = KeptSendsFile.decode(jsonEncode(kept));

      expect(read.sends.map(_told).join('\n'), _told(_reply()));
    },
  );

  test("Given Android's rules for its backups and its move to another phone, "
      'when they are read, '
      'then each leaves out the folder of what waits.', () {
    const rules = 'android/app/src/main/res/xml';
    const leftOut = '<exclude domain="file" path="ruddr/unsent"/>';

    final backup = File('$rules/backup_rules.xml').readAsStringSync();
    final extraction = File(
      '$rules/data_extraction_rules.xml',
    ).readAsStringSync();

    expect(
      (
        backup: leftOut.allMatches(backup).length,
        extraction: leftOut.allMatches(extraction).length,
        folder: KeptSendsFile.here()?.file.path.endsWith(
          'ruddr/unsent/sends.json',
        ),
      ),
      (backup: 1, extraction: 2, folder: true),
    );
  });
}
