import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;

import 'cut_off.dart' show SendsOnDevice, closeWindow, cutOffStart;
import 'motion.dart' show settle;
import 'pull_asks.dart';
import 'pull_requests.dart'
    show pressRowLong, startOnHarbor, startOnHarborPhone, tapInRowMenu;

// An ask you give an agent, or an answer you report, that nothing answered as
// Ruddr closed (A646), on both devices.

const _pc = 'Studio-PC';

/// What the box says of words your PC may have.
const notAnswered =
    'Not sent · Ruddr closed before $_pc answered. '
    'You can send it again: it counts once.';

/// What an issue's box says of your first note there, which your PC may have.
const noteNotAnswered =
    'Not sent · Ruddr closed before $_pc answered. '
    'Check the issue before you send it again.';

/// Harbor with its PR #5602, whose review no chat holds, on a PC called
/// Studio-PC.
FakeBackend harborOnStudioPc() =>
    HarborAsk.backend()..machine = const Machine(host: _pc, name: _pc);

/// One device of yours, on harbor, whose Ruddr asks from PR #5602's row: what
/// it keeps stays on it as you quit.
final class Asks {
  Asks(this.server, {this.onPhone = false});

  final FakeBackend server;
  final bool onPhone;
  final _device = SendsOnDevice();

  /// Opens Ruddr, and Ask an agent's sheet on the PR's row.
  Future<void> opensAsk(WidgetTester tester) async {
    final overrides = cutOffStart(server, sends: _device);
    if (onPhone) {
      await startOnHarborPhone(tester, server, overrides: overrides);
      await settle(tester);
      await pressRowLong(tester, HarborAsk.pull.number);
      await tapInRowMenu(tester, 'Ask an agent');
    } else {
      await startOnHarbor(tester, server, overrides: overrides);
      await settle(tester);
      await askFromRow(tester, HarborAsk.pull.number);
    }
  }

  Future<void> quits(WidgetTester tester) => closeWindow(tester);
}

/// What Ask an agent's box holds, and whether it says that your PC may have
/// it.
({String words, bool says}) askHolds(WidgetTester tester) => (
  words: tester
      .widget<EditableText>(inAskSheet(find.byType(EditableText)).first)
      .controller
      .text,
  says: inAskSheet(find.textContaining(notAnswered)).evaluate().isNotEmpty,
);

/// Writes [words] in Ask an agent's box, in place of what it holds.
Future<void> writesAsk(WidgetTester tester, String words) async {
  await tester.enterText(inAskSheet(find.byType(EditableText)).first, words);
  await tester.pump();
}

/// How often the server was asked, and under how many ids.
({int asked, int ids}) askedOf(FakeBackend server) =>
    (asked: server.noteSendIds.length, ids: server.noteSendIds.toSet().length);
