import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/live_terminal.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, toldOf;

// A subscription's sign-in on the wire (S411; subscriptions.md, *Grok's
// subscriptions*): its terminal watched as a chat's terminal is, what its
// view tells sent and what it prints heard, but opened once, a drop ending
// it as the server ends the sign-in its stream's close leaves.

void main() {
  group(
    "Given a sign-in of Grok's watched through the server, from a view 45 by 30 that pressed Enter,",
    () {
      late FakeApi api;
      late List<TerminalEvent> events;
      late List<Object> errors;
      late Completer<void> ended;

      setUp(() async {
        api = FakeApi();
        events = [];
        errors = [];
        ended = Completer<void>();
        final watch = backendOver(api)
            .signInSubscription(
              const AgentKind('grok'),
              Stream.fromIterable([
                const TerminalViewSized(cols: 45, rows: 30),
                TerminalTyped(utf8.encode('\r')),
              ]),
            )
            .listen(events.add, onError: errors.add, onDone: ended.complete);
        addTearDown(watch.cancel);
        await pumpEventQueue();
      });

      group('when Grok prints its menu,', () {
        setUp(() async {
          api.signInWatches.single.events.add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.output,
              bytes: ByteData.sublistView(
                utf8.encode('Choose a sign-in method'),
              ),
            ),
          );
          await pumpEventQueue();
        });

        test('then the app hears it.', () {
          expect(events, [
            TerminalOutput(utf8.encode('Choose a sign-in method')),
          ]);
        });

        test(
          "then the server opened Grok's sign-in, told the view's size, then Enter.",
          () {
            expect(
              [
                for (final watch in api.signInWatches)
                  [watch.agent, ...watch.told.map(toldOf)],
              ],
              [
                [
                  wire.AgentKind.grok,
                  ['size', 45, 30],
                  ['input', '\r'],
                ],
              ],
            );
          },
        );
      });

      group("when the server's sign-in drops, as hc's connection went,", () {
        setUp(() async {
          api.signInWatches.single.events
            ..addError(
              wire.AgentException(
                kind: wire.AgentErrorKind.unavailable,
                message: 'hc is unavailable',
              ),
            )
            ..close();
          await ended.future.timeout(const Duration(seconds: 5));
        });

        test(
          "then the app's watch fails as refused, in the server's words.",
          () {
            expect(
              [for (final error in errors) (error as Refused).reason],
              ['hc is unavailable.'],
            );
          },
        );

        test('then the server is never asked for a sign-in again.', () {
          expect(
            [
              for (final call in api.calls)
                if (call.first == 'signInSubscription') call,
            ],
            [
              ['signInSubscription', wire.AgentKind.grok],
            ],
          );
        });
      });
    },
  );
}
