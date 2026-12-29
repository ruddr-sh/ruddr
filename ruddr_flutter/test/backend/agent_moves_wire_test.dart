import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoLineRow;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/agent_card_test.dart' show openCard;
import '../shell/brought_in_history_test.dart'
    show openRetryFix, transcriptLine;
import '../shell/next_agent_test.dart'
    show closeCard, footOf, switchLineOf, takeOverWith;
import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import '../support/retry_fix.dart' show retryFix;
import '../support/wire_fixtures.dart';

// A chat moved to another agent, as the server's wire says it (S650, S656;
// A458; other-agents.md, *A chat moves to another agent*): each agent's
// descriptor says it takes a chat over, the chat's row names the agent
// that waits, a pick asks the server for it, and the chat's line parts
// what each agent wrote.

/// When Retry fix's chat was made.
final _made = DateTime.utc(2026, 12, 23, 13);

/// When the server moved it to Codex.
final _movedAt = DateTime.utc(2026, 12, 23, 14, 20);

/// Retry fix's row on [kind]'s agent running [runsOn], [next] waiting to
/// take it over, as the server lists it.
wire.ChatListRow _retryFixOn(
  wire.AgentKind kind,
  wire.RunsOn runsOn, {
  wire.NextAgent? next,
}) => retryFixRow(
  kind: kind,
).copyWith(createdAt: _made, runsOn: runsOn, nextAgent: next);

/// The server's lists: Claude's Haiku to Fable at low to max, and Codex's
/// luna to astra at low to xhigh, its own sol · high.
List<wire.AgentModels> get _lists => [
  wire.AgentModels(
    agent: wire.AgentKind.claude,
    models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
    efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
  ),
  wire.AgentModels(
    agent: wire.AgentKind.codex,
    models: ['luna', 'terra', 'sol', 'astra'],
    efforts: ['low', 'medium', 'high', 'xhigh'],
    own: wire.RunsOn(model: 'sol', effort: 'high'),
  ),
];

/// The server's registry, its Claude and Codex each taking a chat over.
List<wire.AgentDescriptor> get _takingOver => [
  for (final agent in HandoverPage.takingOver(FakeAgents.all).all)
    wireDescriptorOf(agent),
];

/// Each of [api]'s asks for another agent, as the server got it: its
/// chat, then its next agent as the wire carries it.
List<List<Object?>> _agentPicks(FakeApi api) => [
  for (final call in api.calls)
    if (call case ['pickAgent', final chat, final wire.NextAgent next])
      [chat, next.toJson()],
];

/// The move's line in the server's records: Claude to Codex, on sol ·
/// high.
wire.ChatItem _switchLine() => wire.ChatItem(
  id: 'handover:1',
  kind: wire.ChatItemKind.switchedAgent,
  truncated: false,
  running: false,
  queued: false,
  agentSwitch: wire.AgentSwitch(
    from: wire.AgentKind.claude,
    to: wire.AgentKind.codex,
    runsOn: wire.RunsOn(model: 'sol', effort: 'high'),
  ),
  at: _movedAt,
);

void main() {
  test("Given Claude's descriptor on the wire saying it takes a chat over, "
      'when the app reads it, '
      'then Claude takes a chat over.', () {
    final agents = agentsOf([
      wire.AgentDescriptor(
        kind: wire.AgentKind.claude,
        name: 'Claude',
        program: 'Claude Code',
        mark: '<svg/>',
        can: [wire.AgentCan.takesOver],
        compactsWhenIdle: true,
      ),
    ]);

    expect(agents.all.single.can, {AgentCan.takesOver});
  });

  test(
    "Given Retry fix's row on Claude, Codex waiting to take it over on sol · high in reviewer, on no subscription, "
    'when the app maps it, '
    'then the chat has Codex waiting, on sol · high, in reviewer.',
    () {
      final chat = chatOf(
        _retryFixOn(
          wire.AgentKind.claude,
          wire.RunsOn(model: 'Opus', effort: 'high'),
          next: wire.NextAgent(
            agentKind: wire.AgentKind.codex,
            runsOn: wire.RunsOn(model: 'sol', effort: 'high'),
            role: 'reviewer',
          ),
        ),
      );

      expect(
        chat.nextAgent,
        const NextAgent(
          AgentKind.codex,
          runsOn: RunsOn('sol', 'high'),
          role: 'reviewer',
        ),
      );
    },
  );

  test(
    "Given Retry fix's row on Claude, Codex waiting to take it over on astra, its effort unknown, "
    'when the app maps it, '
    'then the chat has Codex waiting on astra by its id, with no effort.',
    () {
      final chat = chatOf(
        _retryFixOn(
          wire.AgentKind.claude,
          wire.RunsOn(model: 'Opus', effort: 'high'),
          next: wire.NextAgent(
            agentKind: wire.AgentKind.codex,
            model: 'astra',
            modelId: 'gpt-astra',
          ),
        ),
      );

      expect(
        chat.nextAgent,
        const NextAgent(
          AgentKind.codex,
          runsOn: StartsOn(model: 'astra', id: 'gpt-astra'),
          role: null,
        ),
      );
    },
  );

  test("Given the server's line of a move from Claude to Codex on sol · high, "
      'when the app maps it, '
      'then it is a switch from Claude to Codex, on sol · high.', () {
    final item = itemOf(_switchLine());

    expect(
      switch (item) {
        AgentSwitch(:final from, :final to, :final runsOn) => (
          from,
          to,
          runsOn,
        ),
        _ => item,
      },
      (AgentKind.claude, AgentKind.codex, const RunsOn('sol', 'high')),
    );
  });

  group('Given a backend over the wire,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi();
      backend = ServerBackend(api);
    });

    test(
      "when Codex is picked for Retry fix on astra · high by its tab's id, in reviewer, on Second, "
      'then the server is asked for Codex on that id at high, in reviewer, on Second.',
      () async {
        await backend.pickAgent(
          retryFix,
          const NextAgent(
            AgentKind.codex,
            runsOn: RunsOn('astra', 'high', id: 'gpt-astra'),
            role: 'reviewer',
            subscription: 'Second',
          ),
        );

        expect(_agentPicks(api), [
          [
            retryFix.value,
            wire.NextAgent(
              agentKind: wire.AgentKind.codex,
              runsOn: wire.RunsOn(model: 'gpt-astra', effort: 'high'),
              role: 'reviewer',
              subscription: 'Second',
            ).toJson(),
          ],
        ]);
      },
    );

    test(
      "when Codex is picked for Retry fix on astra alone by its tab's id, "
      'then the server is asked for Codex on that id, with no effort.',
      () async {
        await backend.pickAgent(
          retryFix,
          const NextAgent(
            AgentKind.codex,
            runsOn: StartsOn(model: 'astra', id: 'gpt-astra'),
            role: null,
          ),
        );

        expect(_agentPicks(api), [
          [
            retryFix.value,
            wire.NextAgent(
              agentKind: wire.AgentKind.codex,
              model: 'gpt-astra',
            ).toJson(),
          ],
        ]);
      },
    );

    test('when Codex is picked for Retry fix at high alone, '
        'then the server is asked for Codex at high, with no model.', () async {
      await backend.pickAgent(
        retryFix,
        const NextAgent(
          AgentKind.codex,
          runsOn: StartsOn(effort: 'high'),
          role: null,
        ),
      );

      expect(_agentPicks(api), [
        [
          retryFix.value,
          wire.NextAgent(
            agentKind: wire.AgentKind.codex,
            effort: 'high',
          ).toJson(),
        ],
      ]);
    });

    test(
      'when Codex is picked for Retry fix and the server refuses it with "Codex has no week left", '
      'then the pick is refused in those words.',
      () async {
        api.agentPickRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'Codex has no week left',
        );

        final refused = await backend
            .pickAgent(
              retryFix,
              const NextAgent(AgentKind.codex, runsOn: null, role: null),
            )
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          refused is Refused ? refused.reason : refused,
          'Codex has no week left.',
        );
      },
    );
  });

  group(
    "Given Retry fix open over the wire on Claude running Opus · high, on a server whose Claude and Codex take a chat over, Codex's own sol · high,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..agentDescriptors = _takingOver
          ..agentModels = _lists;
      });

      /// Opens Retry fix on Claude running Opus · high.
      Future<void> openOnClaude(WidgetTester tester) async {
        await openRetryFix(tester, api, createdAt: _made);
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.changed,
            row: _retryFixOn(
              wire.AgentKind.claude,
              wire.RunsOn(model: 'Opus', effort: 'high'),
            ),
          ),
        );
        await deliver(tester);
      }

      /// The server's row of Retry fix with Codex waiting on sol · high, as
      /// it tells it once Codex is picked.
      Future<void> codexWaits(WidgetTester tester) async {
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.changed,
            row: _retryFixOn(
              wire.AgentKind.claude,
              wire.RunsOn(model: 'Opus', effort: 'high'),
              next: wire.NextAgent(
                agentKind: wire.AgentKind.codex,
                runsOn: wire.RunsOn(model: 'sol', effort: 'high'),
              ),
            ),
          ),
        );
        await deliver(tester);
        await tester.pump(motionLimit);
      }

      testWidgets('when Codex is picked on its card, '
          'then the server is asked for Codex alone, in no role.', (
        tester,
      ) async {
        await openOnClaude(tester);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');

        expect(_agentPicks(api), [
          [
            retryFix.value,
            wire.NextAgent(agentKind: wire.AgentKind.codex).toJson(),
          ],
        ]);
      });

      testWidgets(
        "when Codex is picked on its card and the server's row names it waiting on sol · high, "
        "then its foot says Codex takes this chat over with your next message, and Claude's session stays.",
        (tester) async {
          await openOnClaude(tester);
          await openCard(tester);

          await takeOverWith(tester, 'Codex');
          await codexWaits(tester);

          expect(
            footOf(tester),
            'Codex takes this chat over with your next message. '
            "Claude's session stays, for when you go back.",
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, your message sent, and the server tells the chat on Codex with its line and your message, '
        'then a line says Switched from Claude to Codex, Codex as code, · sol, high, above your message.',
        (tester) async {
          await openOnClaude(tester);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await codexWaits(tester);
          await closeCard(tester);

          await sendFromComposer(tester, 'Look at it once more.');
          await deliver(tester);
          api.send(
            wire.ChatListEvent(
              kind: wire.ChatListEventKind.changed,
              row: _retryFixOn(
                wire.AgentKind.codex,
                wire.RunsOn(model: 'sol', effort: 'high'),
              ),
            ),
          );
          api.chats[retryFix.value]!.last.add(
            wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              items: [
                _switchLine(),
                transcriptLine(
                  'look',
                  wire.ChatItemKind.userText,
                  _movedAt.add(const Duration(seconds: 2)),
                  'Look at it once more.',
                ),
              ],
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (
              line: switchLineOf(tester),
              above:
                  tester
                      .getRect(
                        find.byWidgetPredicate(
                          (widget) =>
                              widget is InfoLineRow &&
                              widget.glyph == Glyphs.swap,
                        ),
                      )
                      .bottom <=
                  tester.getRect(find.text('Look at it once more.')).top,
            ),
            (
              line: 'Switched from Claude to Codex [Codex] · sol, high',
              above: true,
            ),
          );
        },
      );
    },
  );
}
