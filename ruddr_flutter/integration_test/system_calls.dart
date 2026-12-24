// A405's check of a desktop's own notifications (platform.md, *A Mac's
// window* and *Linux's own*): the app that macos/check_calls.sh and
// linux/check_calls.sh build and drive, run when asked, never part of the
// app's suite or a land's check.
//
// It is the app itself in its own window, on the made-up chats and decisions
// the tests use, with the desktop's own notifications and presence. It opens
// on Search's chat. It says on its output, in lines that start `A405 `, what
// the driver can't see from outside, and takes what to do from its input, a
// line each:
//
//   call     has Observações's check call you, as the server's calls come,
//            each with an id of its own;
//   answer   settles the check, as your phone's answer does;
//   drawn    says so once its window, in sight, holds still with all it had
//            to show drawn;
//   state    says which chat and which decision are open, whether the
//            server was last told that the app is in front, and what the
//            desktop tells of you: the seconds since your last input and
//            whether the screen is locked.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/calls.dart' show inFront;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/linux_notifications.dart';
import 'package:ruddr_flutter/src/shell/linux_presence.dart';
import 'package:ruddr_flutter/src/shell/mac_notifications.dart';
import 'package:ruddr_flutter/src/shell/mac_presence.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';

import '../test/support/calls.dart' show CallsPage, callsBackend, shownAs;
import '../test/support/decision_fixtures.dart' show DecisionsPage;
import '../test/support/fixtures.dart' show ChatState;

void _say(String what) => stdout.writeln('A405 $what');

/// Ends once the window holds still and the machine has drawn it: one with no
/// graphics card draws a frame long after the app made it.
Future<void> _drawn() async {
  final binding = WidgetsBinding.instance;
  final drawn = StreamController<int>();
  void timed(List<FrameTiming> timings) => drawn.add(timings.last.frameNumber);
  binding.addTimingsCallback(timed);
  do {
    await binding.endOfFrame;
  } while (binding.hasScheduledFrame);
  final last = binding.platformDispatcher.frameData.frameNumber;
  await drawn.stream.firstWhere((frame) => frame >= last);
  binding.removeTimingsCallback(timed);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final frame = await DesktopFrame.start();
  final PcPresence presence = Platform.isMacOS
      ? MacPresence()
      : LinuxPresence();
  final SystemNotifications? notifications = Platform.isMacOS
      ? await MacNotifications.start(front: () => inFront(frame, presence))
      : LinuxNotifications();
  final backend = callsBackend();
  final app = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      windowFrameProvider.overrideWithValue(frame),
      systemNotificationsProvider.overrideWithValue(notifications),
      pcPresenceProvider.overrideWithValue(presence),
    ],
  );
  runApp(UncontrolledProviderScope(container: app, child: const RuddrApp()));
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await frame.show();
  app.read(openChatIdProvider.notifier).open(ChatState.search.id);
  _say('ready');

  var calls = 0;
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    switch (line) {
      case 'call':
        backend.call(
          shownAs(
            CallsPage.screenCheck,
            CallShow.notification,
            id: CallsPage.screenCheck.id + 100 * calls++,
          ),
        );
        _say('done');
      case 'answer':
        backend.decisions = DecisionsPage.decisionsWith(
          DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
        );
        _say('done');
      case 'drawn':
        await _drawn();
        _say('drawn');
      case 'state':
        await presence.refresh();
        final there = app.read(openChatIdProvider) == ChatState.observacoes.id;
        final check =
            app.read(sidePanelProvider).decision ==
            DecisionsPage.screenCheck.id;
        _say(
          'state chat=${there ? 'the-check' : 'another'} '
          'check=${check ? 'open' : 'closed'} '
          'front=${backend.places.last.front} '
          'idle=${(presence.idle ?? Duration.zero).inSeconds} '
          'locked=${presence.locked}',
        );
      default:
        _say('unknown $line');
    }
  }
}
