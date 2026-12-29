import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'app.dart' show deliver;
import 'fixtures.dart';
import 'machine_fixtures.dart';

// A disk that takes no writes, is full or soon is, as design page 128 draws
// it, on the shell page's day, 6 November, drawn at 14:31.

/// What's wrong with the disk, in each of the page's states.
abstract final class DiskState {
  /// It takes no writes since 14:20.
  static final refuses = DiskTrouble(
    kind: DiskTroubleKind.refuses,
    since: DateTime(2026, 11, 6, 14, 20),
  );

  /// It's full since 14:20.
  static final full = DiskTrouble(
    kind: DiskTroubleKind.full,
    since: DateTime(2026, 11, 6, 14, 20),
  );

  /// C:, which WSL's disk grows on, has 9 GB left.
  static final low = DiskTrouble(
    kind: DiskTroubleKind.low,
    since: DateTime(2026, 11, 6, 14, 20),
    drive: 'C:',
    left: 9 * MachinePage.gb,
    growsHere: true,
  );
}

/// The words of the disk's troubles where the app says them, as the page
/// draws them.
const diskRefusesWords = "Your PC's disk takes no writes";
const diskRefusesDetail = 'since 14:20 · nothing you send is kept';
const fromMemoryWords = "Shown from memory: the disk couldn't keep it";

/// What Search's agent said last, held in the server's memory alone while
/// [fromMemory], on the shell page's day at 14:25.
AgentMessage heldWords({required bool fromMemory}) => AgentMessage(
  id: 'held-1',
  at: DateTime(2026, 11, 6, 14, 25),
  text: "I can't go on: this PC's disk takes no writes.",
  fromMemory: fromMemory,
);

/// Tells the app the machine as it was with [trouble] its disk's, none for
/// null, as the server does as it begins, changes or is over.
Future<void> tellDisk(
  WidgetTester tester,
  FakeBackend backend,
  DiskTrouble? trouble,
) async {
  backend.machine = backend.machine.copyWith(diskTrouble: trouble);
  await deliver(tester);
}

/// Writes [items] into [chat]'s thread, in place of those with their ids,
/// and lets the window hear of them.
Future<void> tellThread(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  List<ThreadItem> items,
) async {
  backend.write(chat, items);
  await deliver(tester);
}

/// The chat these tests read.
final diskChat = ChatState.search.id;
