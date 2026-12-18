import 'dart:io';

import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Where Ruddr's plugin keeps its rules in a chat's folder of rules.
const _rules = '.agents/plugins/ruddr/rules/AGENTS.md';

/// The ruddr skill as it reaches an agent (S514): the server reads it from
/// its hooks as it starts, and writes it into the folder of rules of an
/// agent that reads one, as Antigravity (S337), holding its Reviews rule:
/// a change the owner asks you to review has its review opened first, and
/// each point is a note on its lines.
void main() {
  withServerpod(
    'The ruddr skill an agent is given',
    (sessionBuilder, _) {
      group(
        'Given a server whose skills are read from the hooks of this checkout, as it reads its own as it starts,',
        () {
          late ChatWorld world;

          setUpAll(() async {
            final hooks = '${Directory.current.path}/hooks';
            world = await ChatWorld.start(
              sessionBuilder,
              hooksDirectory: hooks,
              taughtSkills: await TaughtSkills.read(hooks),
            );
          });

          group('when an Antigravity chat is launched,', () {
            late String? rules;

            setUpAll(() async {
              final agent = await world.launch(kind: AgentKind.antigravity);
              rules = world.rulesOf(agent.chatId)[_rules];
            });

            test(
              'then its folder of rules holds the Reviews rule: a change the owner asks it to review has its review opened first, each point a note on its lines, what to change and why, a summary or that all is well on the review itself, and its chat says only that it\'s open and how many notes (S514).',
              () {
                expect(
                  rules,
                  contains(
                    'To review it, open its review first, then each point is a note\n'
                    'on its lines, what to change and why:\n'
                    '`ruddr note open <topic> --on <path>:<first>-<last> [--at <commit>]`; a summary, or that all is\n'
                    'well, `--on review`. Your chat says only that it\'s open and how many notes; you answer the owner\'s\n'
                    'in their threads.',
                  ),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
