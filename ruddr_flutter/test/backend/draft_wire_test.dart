import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard;

void main() {
  group("Given Search's thread followed,", () {
    late FakeApi api;
    late List<ThreadChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchThread(ChatState.search.id));
      await pumpEventQueue();
    });

    test("when its stream starts with the chat's draft, "
        'then the thread hears it, with its number.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          draft: wire.ChatDraft(
            text: 'From the phone.',
            at: DateTime.utc(2026, 11, 9, 14, 2),
            version: 4,
          ),
        ),
      );

      expect(
        (changes.single.draft?.text, changes.single.draft?.version),
        ('From the phone.', 4),
      );
    });

    test('when another device writes its draft, '
        'then the thread hears the new one, with its number.', () async {
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.draft,
          draft: wire.ChatDraft(
            text: 'From the phone.',
            at: DateTime.utc(2026, 11, 9, 14, 2),
            version: 5,
          ),
        ),
      );

      expect(
        (changes.last.draft?.text, changes.last.draft?.version),
        ('From the phone.', 5),
      );
    });
  });

  group('Given Search, whose draft the server last numbered 4,', () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()..draftVersions[2] = 4;
    });

    test('when you write its draft, '
        "then it goes to Search's chat.", () async {
      await backendOver(api).setDraft(ChatState.search.id, 'Both widths');

      expect(api.calls, [
        ['setDraft', 2, 'Both widths'],
      ]);
    });

    test(
      'when you write its draft, '
      'then the answer is the draft the server stored, numbered 5.',
      () async {
        final stored = await backendOver(
          api,
        ).setDraft(ChatState.search.id, 'Both widths');

        expect((stored.text, stored.version), ('Both widths', 5));
      },
    );
  });

  group(
    'Given words this device held, typed 20 minutes ago over the draft numbered 4,',
    () {
      const typed = (ago: Duration(minutes: 20), over: 4);
      late FakeApi api;

      setUp(() {
        api = FakeApi();
      });

      test(
        "when they're written as Search's draft, "
        'then the server is told when they were typed, and over which.',
        () async {
          await backendOver(
            api,
          ).setDraft(ChatState.search.id, 'Both widths', typed: typed);

          expect(api.draftsTyped, [(const Duration(minutes: 20), 4)]);
        },
      );

      test(
        "when they're written in a decision's note, "
        'then the server is told when they were typed, and over which.',
        () async {
          await backendOver(api).setBoxDraft(
            const DraftPlace(DraftPlaceKind.decision, 42),
            const BoxDraft(text: 'Both widths'),
            typed: typed,
          );

          expect(api.draftsTyped, [(const Duration(minutes: 20), 4)]);
        },
      );

      test(
        "when they're written in issue #5's box, "
        'then the server is told when they were typed, and over which.',
        () async {
          await backendOver(
            api,
          ).setIssueDraft(const ProjectId(1), 5, 'Both widths', typed: typed);

          expect(api.draftsTyped, [(const Duration(minutes: 20), 4)]);
        },
      );
    },
  );
}
