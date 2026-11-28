import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/fixtures.dart';
import 'background_command_test.dart' show stripTextsOf;
import 'team_test.dart' show openStrip, stripAvatarOf, withMember;

// A member's word in its team and its avatar read one status, its machine's
// (team-words/p1 A; shell.md, *An avatar moves while its agent works*): the
// word reads working only while its turn runs, and running only while a
// command it left runs, exactly when its avatar moves. At rest, it names
// what its machine says it does, a compaction the server typed or a switch
// at a limit, in the resting look; else the rest it is at. hc's working
// never shows over a still avatar.

void main() {
  group(
    "Given Search's reviewer compacting at rest on a /compact the server typed at 14:28, its machine at rest, while hc says it works,",
    () {
      final reviewer = TeamState.reviewer.copyWith(
        state: AgentState.working,
        word: 'working',
        machineAtWork: false,
        compactingSince: DateTime(2026, 11, 6, 14, 28),
      );
      final chats = withMember(TeamState.atRest, reviewer);

      testWidgets("when Search's strip opens, "
          "then the reviewer's row reads compacting.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripTextsOf(tester, 'reviewer')[2], 'compacting');
      });

      test('when its word shows, '
          'then it reads compacting, in the resting look.', () {
        expect(StatusWord.of(reviewer, ended: false), (
          'compacting',
          WordLook.resting,
        ));
      });

      testWidgets("when Search's strip opens, "
          "then the reviewer's avatar rests.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'reviewer').working, isFalse);
      });
    },
  );

  group(
    "Given Search's reviewer switching to its Second subscription at a usage limit since 14:30, its machine at rest, while hc says it works,",
    () {
      final reviewer = TeamState.reviewer.copyWith(
        state: AgentState.working,
        word: 'working',
        machineAtWork: false,
        interruption: Interruption(
          cause: InterruptionCause.usageLimit,
          since: DateTime(2026, 11, 6, 14, 30),
          switchingTo: 'Second',
        ),
      );
      final chats = withMember(TeamState.atRest, reviewer);

      testWidgets("when Search's strip opens, "
          "then the reviewer's row reads switching.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripTextsOf(tester, 'reviewer')[2], 'switching');
      });

      test('when its word shows, '
          'then it reads switching, in the resting look.', () {
        expect(StatusWord.of(reviewer, ended: false), (
          'switching',
          WordLook.resting,
        ));
      });

      testWidgets("when Search's strip opens, "
          "then the reviewer's avatar rests.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'reviewer').working, isFalse);
      });
    },
  );

  group(
    "Given Search's reviewer at rest as its machine tells it, with nothing running and nothing its machine names, while hc says it works,",
    () {
      final reviewer = TeamState.reviewer.copyWith(
        state: AgentState.working,
        word: 'working',
        machineAtWork: false,
      );
      final chats = withMember(TeamState.atRest, reviewer);

      testWidgets("when Search's strip opens, "
          "then the reviewer's row reads idle.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripTextsOf(tester, 'reviewer')[2], 'idle');
      });

      test('when its word shows, '
          'then it reads idle, in the resting look.', () {
        expect(StatusWord.of(reviewer, ended: false), (
          'idle',
          WordLook.resting,
        ));
      });

      testWidgets("when Search's strip opens, "
          "then the reviewer's avatar rests.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'reviewer').working, isFalse);
      });
    },
  );
}
