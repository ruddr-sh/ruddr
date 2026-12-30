import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard;

void main() {
  group("Given the chats' models followed,", () {
    late FakeApi api;
    late List<ChatModelChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchModels());
      await pumpEventQueue();
    });

    test("when Search's model comes with its draft, "
        'then the app hears it, with its number.', () async {
      await api.tellModel(
        wireModelOf(2, turn: wire.ChatTurn(items: [])).copyWith(
          draft: wire.ChatDraft(
            text: 'From the phone.',
            at: DateTime.utc(2026, 11, 9, 14, 2),
            version: 4,
          ),
        ),
      );

      final draft = (changes.single as ChatModelWhole).model.draft;
      expect((draft?.text, draft?.version), ('From the phone.', 4));
    });

    test('when another device writes its draft, '
        'then the app hears the new one, with its number.', () async {
      await api.tellModel(wireModelOf(2, turn: wire.ChatTurn(items: [])));

      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.draft,
          chatId: 2,
          draft: wire.ChatDraft(
            text: 'From the phone.',
            at: DateTime.utc(2026, 11, 9, 14, 2),
            version: 5,
          ),
        ),
      );

      final draft = threadChangesIn(changes).single.draft;
      expect((draft?.text, draft?.version), ('From the phone.', 5));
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
    'Given words the desktop held, typed 20 minutes ago over the draft numbered 4, its seventh write,',
    () {
      const typed = (
        ago: Duration(minutes: 20),
        over: 4,
        write: DraftWrite('desktop', 7),
      );
      const told = (Duration(minutes: 20), 4, 'desktop 7');
      late FakeApi api;

      setUp(() {
        api = FakeApi();
      });

      test(
        "when they're written as Search's draft, "
        'then the server is told when they were typed, over which, and which write they are.',
        () async {
          await backendOver(
            api,
          ).setDraft(ChatState.search.id, 'Both widths', typed: typed);

          expect(api.draftsTyped, [told]);
        },
      );

      test(
        "when they're written as Search's draft, and the server stores them, "
        "then its answer says they're the desktop's seventh write.",
        () async {
          final stored = await backendOver(
            api,
          ).setDraft(ChatState.search.id, 'Both widths', typed: typed);

          expect(stored.write, const DraftWrite('desktop', 7));
        },
      );

      test(
        "when they're written in a decision's note, "
        'then the server is told when they were typed, over which, and which write they are.',
        () async {
          await backendOver(api).setBoxDraft(
            const DraftPlace(DraftPlaceKind.decision, 42),
            const BoxDraft(text: 'Both widths'),
            typed: typed,
          );

          expect(api.draftsTyped, [told]);
        },
      );

      test(
        "when they're written in issue #5's box, "
        'then the server is told when they were typed, over which, and which write they are.',
        () async {
          await backendOver(
            api,
          ).setIssueDraft(const ProjectId(1), 5, 'Both widths', typed: typed);

          expect(api.draftsTyped, [told]);
        },
      );

      test(
        "when they're written as a note's title, "
        'then the server is told when they were typed, over which, and which write they are.',
        () async {
          await backendOver(
            api,
          ).setNoteTitle('n1', const ProjectId(1), 'Both widths', typed: typed);

          expect(api.draftsTyped, [told]);
        },
      );

      test(
        "when they're written as a note's words, "
        'then the server is told when they were typed, over which, and which write they are.',
        () async {
          await backendOver(api).setNoteWords(
            'n1',
            const ProjectId(1),
            const BoxDraft(text: 'Both widths'),
            typed: typed,
          );

          expect(api.draftsTyped, [told]);
        },
      );
    },
  );
}
