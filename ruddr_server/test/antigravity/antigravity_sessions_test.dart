import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// Where Antigravity keeps its conversations (S259): each one's steps in
/// its brain, and the folder each ran in in its conversations' cache,
/// read from its home, never written.
void main() {
  const conversation = 'c0ffee00-0000-4000-8000-000000000259';

  group(
    'Given Antigravity\'s home holding conversation $conversation\'s steps, and its cache naming it ran in /work/ruddr and /work/other,',
    () {
      late AntigravitySessions sessions;
      late String steps;

      setUpAll(() async {
        final home = (await scratchFolder()).path;
        steps = antigravityTranscriptOf(home, conversation);
        await File(steps).create(recursive: true);
        await File('$home/cache/conversation_metadata.json').create(
          recursive: true,
        );
        await File('$home/cache/conversation_metadata.json').writeAsString(
          jsonEncode({
            'conversations': {
              conversation: {
                'summary': {
                  'ID': conversation,
                  'WorkspaceURIs': ['file:///work/ruddr', 'file:///work/other'],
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
        'then it is the first its cache names.',
        () async {
          expect(await sessions.folderOf(conversation), '/work/ruddr');
        },
      );

      test(
        'when the folder of a conversation its cache doesn\'t name is asked for, '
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
}
