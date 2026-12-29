import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'new_chat_roles_test.dart' show HeldRoles;
import 'new_chat_roles_test.dart' show choose, openRoles;
import 'new_chat_test.dart' as fresh;

/// The first launch waits for an explicit result; later launches run normally.
class FirstStartWaits extends HeldRoles {
  FirstStartWaits({super.chats, super.roleFiles});

  final firstStart = Completer<ChatId>();
  var _attempted = false;

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) {
    if (!_attempted) {
      _attempted = true;
      return firstStart.future;
    }

    return super.launch(
      kind: kind,
      folder: folder,
      task: task,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      images: images,
      name: name,
      chips: chips,
      sendId: sendId,
    );
  }
}

/// Each roles request can finish independently of the others.
class RolesReplies extends FakeBackend {
  RolesReplies({super.chats});

  final requests = <Completer<List<Role>>>[];

  @override
  Future<List<Role>> roles({ProjectId? project}) {
    final request = Completer<List<Role>>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  testWidgets(
    'Given a new chat chosen as its coordinator, starting before its coordinator role on Codex arrives, '
    'when the role arrives and that start fails before the message is retried, '
    'then the retry starts its coordinator on Codex.',
    (tester) async {
      final backend = FirstStartWaits(
        chats: ChatState.atRest,
        roleFiles: const [Role(name: 'coordinator', agent: AgentKind.codex)],
      );
      await pumpApp(tester, backend: backend);
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await settle(tester);
      await openRoles(tester);
      await choose(tester, 'Coordinator');
      await fresh.sendFromComposer(tester, 'Coordinate the change.');
      await deliver(tester);

      backend.letThrough();
      await deliver(tester);
      backend.firstStart.completeError(
        const Refused("couldn't start the agent"),
      );
      await deliver(tester);
      final notSent = find
          .text("Not sent · couldn't start the agent")
          .evaluate()
          .length;
      await ctrlEnter(tester);
      await deliver(tester);

      expect(notSent, 1);
      expect(
        backend.launched.map((launch) => (launch.$1, launch.$3, launch.$5)),
        [(AgentKind.codex, 'Coordinate the change.', 'coordinator')],
      );
    },
  );

  testWidgets(
    'Given a new chat whose predecessor left with its roles request pending, '
    'when this chat gets a Codex coordinator, chosen from the roles on its card, before the older request returns no roles, '
    'then its first message still starts this chat as its Codex coordinator.',
    (tester) async {
      final backend = RolesReplies(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await settle(tester);
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await settle(tester);

      backend.requests.last.complete(const [
        Role(name: 'coordinator', agent: AgentKind.codex),
      ]);
      await deliver(tester);
      await openRoles(tester);
      await choose(tester, 'Coordinator');
      backend.requests.first.complete(const []);
      await deliver(tester);
      await fresh.sendFromComposer(tester, 'Coordinate this chat.');
      await deliver(tester);

      expect(
        backend.launched.map((launch) => (launch.$1, launch.$3, launch.$5)),
        [(AgentKind.codex, 'Coordinate this chat.', 'coordinator')],
      );
    },
  );
}
