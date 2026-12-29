import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show KeptSendsFile;
import 'package:ruddr_flutter/src/shell/send_to.dart' show ToNewChat;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show BubbleView;

import 'app.dart';
import 'cut_off.dart';
import 'fixtures.dart';
import 'focus.dart' show chatRowOf;
import 'motion.dart';
import 'phone.dart' show setWindowSize;

// What you send in a new chat before its agent started (A635), on a device
// whose connection to the server goes and comes back.

/// Ruddr in a window of size [window], with any other [overrides]: what it
/// keeps on its device stays there as you quit it.
final class NewChatApart {
  NewChatApart(this.window, {this.overrides = const []});

  final Size window;
  final List<Override> overrides;
  final server = FakeBackend(chats: ChatState.atRest);
  final _device = SendsOnDevice();

  Future<void> opens(WidgetTester tester) async {
    setWindowSize(tester, window);
    await pumpApp(
      tester,
      backend: server,
      seeds: () => 'as56',
      overrides: [
        ...cutOffStart(server, sends: _device),
        ...overrides,
      ],
    );
    await settle(tester);
  }

  /// Opens a new chat with +, its box in the focus.
  Future<void> opensNewChat(WidgetTester tester) async {
    await opens(tester);
    await tapPlus(tester);
    await settle(tester);
  }

  /// Sends each of [messages] from the box, one after another.
  Future<void> sends(WidgetTester tester, List<String> messages) async {
    for (final words in messages) {
      await sendFromComposer(tester, words);
      await settle(tester);
    }
  }

  Future<void> quits(WidgetTester tester) => closeWindow(tester);

  /// Twenty-five hours go by with Ruddr closed.
  void waitsADay() => _device.waitADay();

  /// The connection is back.
  Future<void> isBack(WidgetTester tester) async {
    reachAgain(server);
    await deliver(tester);
    await settle(tester);
  }

  /// The server got the start this device keeps, and made its chat, its answer
  /// lost with the connection.
  Future<void> tookItsStart() async {
    final start = KeptSendsFile.decode(
      _device.holds!,
    ).sends.singleWhere((each) => each.to is ToNewChat);
    final to = start.to as ToNewChat;
    server.sendsUnreached = false;
    await server.launch(
      kind: to.kind,
      folder: to.folder,
      task: start.words,
      seed: to.seed,
      sendId: start.sendId,
    );
  }

  /// Opens Ruddr, which hears what the server runs, for what waits to go on,
  /// only once the chats are listed.
  Future<void> opensOnItsChats(WidgetTester tester) async {
    final runs = Completer<void>();
    server.serverChangesWait.add(runs.future);
    await opens(tester);
    runs.complete();
    await deliver(tester);
    await settle(tester);
  }

  /// Opens Ruddr, whose chats are listed only once what waits goes on.
  Future<void> opensBeforeItsChats(WidgetTester tester) async {
    server.holdsChats = true;
    await opens(tester);
    server.listChats();
    await deliver(tester);
    await settle(tester);
  }

  /// Opens the new chat from its row among the chats.
  Future<void> opensItsRow(WidgetTester tester) async {
    await tester.tap(chatRowOf('New chat'));
    await deliver(tester);
    await settle(tester);
  }

  /// What the server took, in order: what each chat it started was given, then
  /// what each message to one says.
  List<String> get took => [
    for (final (_, _, task, _, _) in server.launched) 'starts on $task',
    for (final (_, words) in server.sent) words,
  ];
}

/// Those of [messages] that your bubbles read, from the top down.
List<String> bubblesOf(WidgetTester tester, List<String> messages) {
  final at = [
    for (final words in messages)
      for (final each
          in find
              .descendant(
                of: find.byType(BubbleView),
                matching: find.text(words, findRichText: true),
              )
              .evaluate())
        (
          words,
          tester.getTopLeft(find.byElementPredicate((it) => it == each)).dy,
        ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (words, _) in at) words];
}
