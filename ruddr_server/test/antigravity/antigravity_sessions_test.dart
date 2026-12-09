import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/antigravity_summaries.dart';

/// Where Antigravity keeps its conversations (S259): each one's steps in
/// its brain, and the folder each was started in in its summaries (S388),
/// read from its home, never written; its cache of them, which agy
/// writes only at a later launch, never read for it.
void main() {
  const conversation = 'c0ffee00-0000-4000-8000-000000000259';

  group(
    'Given Antigravity\'s home holding conversation $conversation\'s steps, its summaries naming it ran in /work/ruddr and /work/other, '
    'and its cache, from an earlier launch, naming /work/before,',
    () {
      late AntigravitySessions sessions;
      late String steps;

      setUpAll(() async {
        final home = (await scratchFolder()).path;
        steps = antigravityTranscriptOf(home, conversation);
        await File(steps).create(recursive: true);
        await antigravitySummary(
          home,
          conversation,
          folders: ['/work/ruddr', '/work/other'],
        );
        await File('$home/cache/conversation_metadata.json').create(
          recursive: true,
        );
        await File('$home/cache/conversation_metadata.json').writeAsString(
          jsonEncode({
            'conversations': {
              conversation: {
                'summary': {
                  'ID': conversation,
                  'WorkspaceURIs': ['file:///work/before'],
                },
              },
            },
          }),
        );
        sessions = AntigravitySessions(home, ProcReader());
      });

      test(
        'when its transcript is asked for, '
        'then it is its steps in its brain.',
        () async {
          expect(
            (await sessions.transcriptOf('/work/ruddr', conversation))?.path,
            steps,
          );
        },
      );

      test(
        'when its folder is asked for, '
        'then it is the first its summaries name.',
        () async {
          expect(await sessions.folderOf(conversation), '/work/ruddr');
        },
      );

      test(
        'when the folder of a conversation its summaries don\'t name is asked for, '
        'then it has none.',
        () async {
          expect(
            await sessions.folderOf('c0ffee00-0000-4000-8000-000000000260'),
            isNull,
          );
        },
      );
    },
  );

  test(
    'Given Antigravity\'s home holding conversation $conversation, run in /work/notes, '
    'and conversation c0ffee00-0000-4000-8000-00000000038c, whose summary names another host\'s folder, file://remotehost/work (S388), '
    'when its conversations are named, '
    'then $conversation is, in /work/notes, and the other isn\'t.',
    () async {
      final home = (await scratchFolder()).path;
      await antigravitySummary(home, conversation, folders: ['/work/notes']);
      await antigravitySummary(
        home,
        'c0ffee00-0000-4000-8000-00000000038c',
        uris: ['file://remotehost/work'],
      );

      final named = await AntigravitySessions(home, ProcReader()).named();

      expect(named, {conversation: (folder: '/work/notes', title: null)});
    },
  );

  test(
    'Given Antigravity\'s home holding no summaries, as before agy\'s first run, '
    'when its conversations are named, '
    'then there are none.',
    () async {
      final home = (await scratchFolder()).path;

      final named = await AntigravitySessions(home, ProcReader()).named();

      expect(named, isEmpty);
    },
  );
}
