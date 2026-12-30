import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../transcripts/support/counted_reads.dart';
import 'support/outside_homes.dart';

/// What Bring in's list and New project's folders read of the sessions in
/// the agents' homes (L594): each session's start once, however it grows,
/// and nothing of one they don't show. The sessions are made up, in scratch
/// homes, and the bytes read of them counted.
void main() {
  const nav = '5940a000-0000-4a1a-8a1a-000000000001';
  const pool = '5940a000-0000-4a1a-8a1a-000000000002';

  const mebibyte = 1024 * 1024;

  group(
    'Given a Claude session titled "Review the nav", its first message 100,000 letters long, and the sessions listed once,',
    () {
      late OutsideHomes homes;
      late OutsideSessions sessions;
      late String transcript;

      setUp(() async {
        homes = await OutsideHomes.create();
        transcript = await homes.claudeSession(
          nav,
          cwd: await homes.folder('nav'),
          firstMessage: 'a' * 100000,
          aiTitle: 'Review the nav',
        );
        sessions = homes.sessions;
        await sessions.all();
      });

      group('when it is written on and the sessions are listed again,', () {
        late CountedReads reads;
        late List<OutsideSession> listed;

        setUp(() async {
          await _append(transcript, {'type': 'progress', 'text': 'Building'});
          reads = CountedReads(listed: true);
          listed = await reads.run(sessions.all);
        });

        test('then its first message is not read again.', () {
          expect(reads.bytes, inExclusiveRange(0, 100000));
        });

        test('then it is listed by its title, "Review the nav".', () {
          expect(_titles(listed), {nav: 'Review the nav'});
        });
      });

      test(
        'when its agent titles it "Redraw the nav" and the sessions are listed again, '
        'then it is listed as "Redraw the nav".',
        () async {
          await homes.claudeRetitle(transcript, nav, 'Redraw the nav');

          expect(_titles(await sessions.all()), {nav: 'Redraw the nav'});
        },
      );

      test(
        'when its agent titles it "Redraw the nav", the sessions are listed for their folders alone, and then with their titles, '
        'then it is listed as "Redraw the nav".',
        () async {
          await homes.claudeRetitle(transcript, nav, 'Redraw the nav');
          await sessions.all(words: false);

          expect(_titles(await sessions.all()), {nav: 'Redraw the nav'});
        },
      );

      test(
        'when it is written anew, shorter, its first message "Draw the rail" and no title, and the sessions are listed again, '
        'then it is listed by its first message, "Draw the rail".',
        () async {
          await homes.claudeSession(
            nav,
            cwd: '${homes.root}/work/nav',
            firstMessage: 'Draw the rail',
          );

          expect(_titles(await sessions.all()), {nav: 'Draw the rail'});
        },
      );

      test(
        'when it is written anew, longer, run in the folder "rail" and titled "Draw the rail", and the sessions are listed again, '
        'then it is listed in "rail", as "Draw the rail".',
        () async {
          final rail = await homes.folder('rail');
          final lines = await File(
            await homes.claudeSession(
              pool,
              cwd: rail,
              firstMessage: 'b' * 200000,
              aiTitle: 'Draw the rail',
            ),
          ).readAsString();
          await File(transcript).writeAsString(lines);

          final listed = await sessions.all(held: (_) => {pool});

          expect(
            [for (final session in listed) (session.folder, session.title)],
            [(rail, 'Draw the rail')],
          );
        },
      );
    },
  );

  group(
    'Given a Codex session whose first message is 100,000 letters long, and the sessions listed once,',
    () {
      late OutsideSessions sessions;
      late String rollout;

      setUp(() async {
        final homes = await OutsideHomes.create();
        rollout = await homes.codexRollout(
          pool,
          cwd: await homes.folder('pool'),
          firstMessage: 'a' * 100000,
        );
        sessions = OutsideSessions(homes: {AgentKind.codex: homes.codex});
        await sessions.all();
      });

      group('when it is written on and the sessions are listed again,', () {
        late CountedReads reads;
        late List<OutsideSession> listed;

        setUp(() async {
          await _append(rollout, {'type': 'event_msg', 'payload': null});
          reads = CountedReads(listed: true);
          listed = await reads.run(sessions.all);
        });

        test('then its first message is not read again.', () {
          expect(reads.bytes, inExclusiveRange(0, 100000));
        });

        test('then it is listed by its first message.', () {
          expect(_titles(listed), {pool: '${'a' * 199}…'});
        });
      });
    },
  );

  test(
    'Given a Claude session listed before its first message was written, '
    'when "Draw the rail" is written as its first message and the sessions are listed again, '
    'then it is listed as "Draw the rail".',
    () async {
      final homes = await OutsideHomes.create();
      final folder = await homes.folder('rail');
      final transcript = await homes.claudeSession(
        nav,
        cwd: folder,
        firstMessage: null,
      );
      final sessions = homes.sessions;
      final before = _titles(await sessions.all());

      await _append(transcript, {
        'type': 'user',
        'uuid': '$nav-u2',
        'timestamp': '2026-11-07T08:00:03.000Z',
        'cwd': folder,
        'sessionId': nav,
        'message': {'role': 'user', 'content': 'Draw the rail'},
      });
      final after = _titles(await sessions.all());

      expect(
        [before, after],
        [
          {nav: null},
          {nav: 'Draw the rail'},
        ],
      );
    },
  );

  group('Given a Claude session with a mebibyte of output and no title,', () {
    late OutsideHomes homes;
    late OutsideSessions sessions;
    late CountedReads reads;

    setUp(() async {
      homes = await OutsideHomes.create();
      final transcript = await homes.claudeSession(
        nav,
        cwd: await homes.folder('nav'),
        firstMessage: 'Review the nav',
      );
      await homes.claudeOutput(transcript, mebibytes: 1);
      sessions = homes.sessions;
      reads = CountedReads(listed: true);
    });

    test(
      'when the sessions are listed while a chat holds it, '
      'then nothing of it is read.',
      () async {
        await reads.run(() => sessions.all(held: (_) => {nav}));

        expect(reads.ranges, isEmpty);
      },
    );

    test(
      'when the sessions are listed once its folder is gone, '
      'then its output is not read.',
      () async {
        await Directory('${homes.root}/work/nav').delete();

        await reads.run(sessions.all);

        expect(reads.bytes, inExclusiveRange(0, mebibyte));
      },
    );

    test(
      'when the sessions are listed for their folders alone, '
      'then its output is not read.',
      () async {
        await reads.run(() => sessions.all(words: false));

        expect(reads.bytes, inExclusiveRange(0, mebibyte));
      },
    );

    test(
      'when the sessions are listed for their folders alone and then with their titles, '
      'then it is listed by its first message, "Review the nav".',
      () async {
        await sessions.all(words: false);

        expect(_titles(await sessions.all()), {nav: 'Review the nav'});
      },
    );
  });
}

/// The title each of [sessions] is listed by, by its id.
Map<String, String?> _titles(List<OutsideSession> sessions) => {
  for (final session in sessions) session.id: session.title,
};

/// Appends [line] to the transcript at [path], as its agent does.
Future<void> _append(String path, Map<String, Object?> line) =>
    File(path).writeAsString('${jsonEncode(line)}\n', mode: FileMode.append);
