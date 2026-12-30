import 'dart:isolate';

import 'package:ruddr_server/src/chats/chat_goals.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../support/cut_reads.dart';

/// A stop ends the long reads under way, and says so once for them all: a chat
/// whose goal one was for says nothing of it (S968). The stop is the process's
/// own, once, so this file holds no other read.
void main() {
  test(
    'Given a server that reads two chats\' goals, each from a long record it is in the middle of, '
    'when it stops, '
    'then its log says of neither that its goal could not be read.',
    () async {
      final said = <String>[];
      final goals = ChatGoals(
        read: (chatId) async => throw StateError(
          'read whole: ${await readApart(_never)}',
        ),
        log: said.add,
      );
      final reads = [goals.readNow(1), goals.readNow(2)];

      endsReadsHere(stopReadsApart);
      await Future.wait(reads);

      expect(said, isEmpty);
    },
  );
}

/// A read whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => ReceivePort('never').first;
