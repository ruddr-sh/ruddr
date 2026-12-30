import 'dart:async';
import 'dart:convert';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;

void main() {
  group(
    'Given two paired apps on a server still waiting for hc’s first snapshot,',
    () {
      late FakeHcCore core;
      late FakeHcClient held;
      late Client current;
      late Client older;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        core.holdSubscribeReply = true;
        final subscribing = core.nextSubscriber();
        final server = await StartedServer.start(
          environment: {'HC_SOCKET': core.socketPath},
        );
        addTearDown(server.stop);
        held = await untilDone(subscribing, 'hc asked to subscribe');
        final token = await server.appToken;
        final host = 'http://127.0.0.1:${server.port}/';
        current = Client(host)..authKeyProvider = PairedKey(token);
        older = Client(host)..authKeyProvider = PairedKey(token);
        addTearDown(current.close);
        addTearDown(older.close);
      });

      group(
        'when the current app opens the list twice and the older app opens it without arguments, followed by hc’s answer,',
        () {
          late ChatListEvent first;
          late ChatListEvent second;
          late ChatListEvent legacy;
          late ChatListEvent firstRows;
          late ChatListEvent secondRows;
          late List<AgentDescriptor> descriptors;

          setUpAll(() async {
            final firstList = StreamIterator(
              current.chats.watchList(agents: true),
            );
            final secondList = StreamIterator(
              current.chats.watchList(agents: true),
            );
            addTearDown(firstList.cancel);
            addTearDown(secondList.cancel);
            final oldList = older
                .callStreamingServerEndpoint<
                  Stream<ChatListEvent>,
                  ChatListEvent
                >('chats', 'watchList', {}, {})
                .first
                .timeout(hangAfter);
            final open = await Future.wait([
              firstList.moveNext(),
              secondList.moveNext(),
            ]).timeout(hangAfter);
            if (open.contains(false)) {
              throw StateError('A list ended before hc answered');
            }
            first = firstList.current;
            second = secondList.current;
            descriptors = await current.agents.descriptors().timeout(hangAfter);

            core.holdSubscribeReply = false;
            held.drop();
            final listed = await Future.wait([
              firstList.moveNext(),
              secondList.moveNext(),
            ]).timeout(hangAfter);
            if (listed.contains(false)) {
              throw StateError('A list ended before sending its rows');
            }
            firstRows = firstList.current;
            secondRows = secondList.current;
            legacy = await oldList;
          });

          test(
            'then both current watches receive the descriptors before hc answers.',
            () {
              expect(
                [
                  for (final event in [first, second])
                    (event.kind, jsonEncode(event.agents)),
                ],
                [
                  (ChatListEventKind.agents, jsonEncode(descriptors)),
                  (ChatListEventKind.agents, jsonEncode(descriptors)),
                ],
              );
            },
          );

          test(
            'then the older app receives a snapshot as its first event.',
            () {
              expect(
                (legacy.kind, legacy.agents),
                (ChatListEventKind.snapshot, null),
              );
            },
          );

          test('then the two current watches receive their snapshots.', () {
            expect(
              [firstRows.kind, secondRows.kind],
              [ChatListEventKind.snapshot, ChatListEventKind.snapshot],
            );
          });
        },
      );
    },
  );
}
