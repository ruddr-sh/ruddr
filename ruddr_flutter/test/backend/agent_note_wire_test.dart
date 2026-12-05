import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'pages_test.dart' show pageEntryCame;
import 'server_backend_test.dart' show backendOver;

// Its agent's own note on a review's lines on the wire (S333; `ruddr note
// open`): an entry of the review's thread that starts its own thread, by
// the chat whose agent wrote it, its word you haven't read until you read
// it, closed by a resolve up to it and opened again by your words.

/// The review the server streams.
const review = 7;

/// Chat 3's agent's own note on the picker's lines 42 to 43, n2.
wire.PageEntry agentNote() => wire.PageEntry(
  id: 'n2',
  kind: wire.PageEntryKind.agentNote,
  at: DateTime.utc(2026, 11, 6, 14, 2),
  path: 'ruddr_flutter/lib/src/shell/picker.dart:42-43',
  element: '    if (model == state) return;\n    state = model;',
  address: 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2',
  text: 'A second pick of the same model keeps it again.',
  byChatId: 3,
);

/// The review's snapshot, its [thread] and its notes you haven't read,
/// [unread]; a review's has no version (S115).
wire.PageViewEvent reviewSnapshot(
  List<wire.PageEntry> thread, {
  List<String> unread = const [],
}) => wire.PageViewEvent(
  kind: wire.PageViewEventKind.snapshot,
  thread: thread,
  unread: unread,
);

void main() {
  group("Given a review's stream from the server,", () {
    late FakeApi api;
    late Heard<AgentPageView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchAgentPage(const PageId(review)));
    });

    test(
      "when its snapshot comes holding chat 3's agent's own note on lines 42 to 43, which you haven't read, "
      "then its view holds one thread, the agent's note on those lines by chat 3, marked.",
      () async {
        api.pageViews[review]!.last.add(
          reviewSnapshot([agentNote()], unread: ['n2']),
        );
        final view = await views.next;

        final note = view.notes.single;
        expect(
          (
            id: note.id,
            agents: note.agents,
            path: note.path,
            words: note.words,
            by: note.first.byChat,
            unread: note.unread,
          ),
          (
            id: 'n2',
            agents: true,
            path: 'ruddr_flutter/lib/src/shell/picker.dart:42-43',
            words: 'A second pick of the same model keeps it again.',
            by: const ChatId(3),
            unread: true,
          ),
        );
      },
    );

    test("when chat 3's agent's own note comes after its snapshot, "
        "then its view marks it as one you haven't read.", () async {
      api.pageViews[review]!.last.add(reviewSnapshot([]));
      await views.next;
      api.pageViews[review]!.last.add(pageEntryCame(agentNote()));
      final view = await views.next;

      expect(view.unread, {'n2'});
    });

    test(
      "when your read up to chat 3's agent's own note comes after its snapshot marking it, "
      'then its view no longer marks it.',
      () async {
        api.pageViews[review]!.last.add(
          reviewSnapshot([agentNote()], unread: ['n2']),
        );
        await views.next;
        api.pageViews[review]!.last.add(
          pageEntryCame(
            wire.PageEntry(
              kind: wire.PageEntryKind.read,
              at: DateTime.utc(2026, 11, 6, 14, 5),
              note: 'n2',
              upTo: 2,
            ),
          ),
        );
        final view = await views.next;

        expect(view.unread, isEmpty);
      },
    );

    test(
      "when your resolve up to chat 3's agent's own note comes after its snapshot, "
      'then its thread is resolved.',
      () async {
        api.pageViews[review]!.last.add(reviewSnapshot([agentNote()]));
        await views.next;
        api.pageViews[review]!.last.add(
          pageEntryCame(
            wire.PageEntry(
              kind: wire.PageEntryKind.resolve,
              at: DateTime.utc(2026, 11, 6, 14, 6),
              note: 'n2',
              upTo: 2,
              yours: true,
            ),
          ),
        );
        final view = await views.next;

        expect(view.notes.single.open, isFalse);
      },
    );

    test(
      "when your words in chat 3's agent's own note come after your resolve of it, "
      'then its thread is open again.',
      () async {
        api.pageViews[review]!.last.add(
          reviewSnapshot([
            agentNote(),
            wire.PageEntry(
              kind: wire.PageEntryKind.resolve,
              at: DateTime.utc(2026, 11, 6, 14, 6),
              note: 'n2',
              upTo: 2,
              yours: true,
            ),
          ]),
        );
        await views.next;
        api.pageViews[review]!.last.add(
          pageEntryCame(
            wire.PageEntry(
              id: 'n3',
              kind: wire.PageEntryKind.write,
              at: DateTime.utc(2026, 11, 6, 14, 8),
              note: 'n2',
              text: 'Keep it once, then.',
            ),
          ),
        );
        final view = await views.next;

        expect(view.notes.single.open, isTrue);
      },
    );
  });
}
