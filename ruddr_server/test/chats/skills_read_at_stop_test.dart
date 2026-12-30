import 'dart:isolate';

import 'package:ruddr_server/src/chats/skill_lines.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../support/cut_reads.dart';

/// A stop ends the long reads under way, and says so once for them all: a chat
/// whose skills one was for says nothing of it (S968). The stop is the process's
/// own, once, so this file holds no other read.
void main() {
  test(
    'Given a server that looks at the skills a resting chat holds, in the middle of its long record, '
    'when the server stops, '
    'then its log does not say that they could not be read.',
    () async {
      final said = <String>[];
      final skills = SkillLines(hooksDirectory: 'hooks', log: said.add)
        ..held = (chatId) async => throw StateError(
          'read whole: ${await readApart(_never)}',
        );
      final look = skills.look(1);

      endsReadsHere(stopReadsApart);
      await look;

      expect(said, isEmpty);
    },
  );
}

/// A read whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => ReceivePort('never').first;
