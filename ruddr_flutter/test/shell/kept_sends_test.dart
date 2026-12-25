import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/kept_sends.dart';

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
    draft: 7,
  ),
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

/// Everything [send] holds, in words.
String _told(KeptSend send) => switch (send.to) {
  final ToChat to =>
    '${send.sendId} ${send.at} "${send.words}" '
        '${send.images.map((image) => '${image.name} ${image.bytes}')} '
        '${send.chips} to ${to.chat.value} ${to.thread?.value} '
        '"${to.shown}" ${to.goal?.loop} ${to.goal?.everySeconds} '
        '${to.keepsDraft} ${to.draft}',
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
