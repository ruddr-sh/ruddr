import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// A Codex chat's row carries what names its live line (S336; chat.md, *One
/// machine decides it*, 2 to 4), as its live tail's one machine decides it:
/// its step, beside the state its status carries; and its command from the
/// same record of the commands its agent left running, so that the row and
/// the line name the same one (design page 60, case J). The step carries
/// the call it names, so the words and the call come on one stream, in the
/// order the agent wrote them (case I). Back from an Allow? or a question,
/// the line starts again from there (*Its next step*, 4 and 5). An app from
/// before reads the items' marks and the status's words, which the same
/// machine fills. Each scenario plays the Codex kit's probe rollouts: S58's
/// background_commands.jsonl (`bc`) and L220's progress_notes.jsonl (`pn`).
void main() {
  /// Line [number] of S58's probe rollout, counting from 1.
  String bc(int number) =>
      fixtureLines('codex/background_commands.jsonl')[number - 1];

  /// Lines [from] to [to] of S58's probe rollout.
  List<String> bcs(int from, int to) => [
    for (var number = from; number <= to; number++) bc(number),
  ];

  /// Lines [from] to [to] of L220's probe rollout, counting from 1.
  List<String> pns(int from, int to) =>
      fixtureLines('codex/progress_notes.jsonl').sublist(from - 1, to);

  /// [line], its timestamp [at] instead, as a later moment of its turn.
  String movedTo(String line, String at) =>
      line.replaceFirst(RegExp(r'"timestamp":"[^"]*"'), '"timestamp":"$at"');

  const sleep15 = 'sleep 15; echo probe-done';
  const sleep10 = 'sleep 10; echo waited';
  const call10 = 'call_58dfd6bb0c8f4717b8687dc01676d7f8';
  const poll10 = 'call_54b03d5297bd43f1a482c53df0164abf';
  const callLs = 'call_7e675acd3d9b4730a972f424a8802ce2';
  const note14 = 'I’ll call the probe server’s echo tool with `hello`.';

  withServerpod(
    'What names a Codex chat\'s live line, on its row',
    (sessionBuilder, _) {
      /// A live Codex chat in [world], hc reporting it working, whose
      /// transcript holds [lines]; returns its agent and its transcript.
      Future<(AgentView, String)> codexAt(
        ChatWorld world,
        List<String> lines,
      ) async {
        final agent = await world.launch(kind: AgentKind.codex);
        final path = await world.recordFor(agent, const [], session: 's-1');
        world.terminals.status(agent.id, 'working');
        await appendLines(path, lines);
        return (agent, path);
      }

      /// [world]'s server started again on the same hc, once chat
      /// [chatId]'s row takes the step its tail names as it reads its open
      /// turn back.
      Future<ChatWorld> startedAgain(ChatWorld world, int chatId) async {
        await world.close();
        late Future<ChatStep?> stepTold;
        final after = await ChatWorld.start(
          sessionBuilder,
          core: world.core,
          terminals: world.terminals,
          beforeRows: (after) async {
            stepTold = after.list.tailEvents
                .firstWhere(
                  (told) => told.chatId == chatId && told.event is TailWords,
                )
                .then((told) => (told.event as TailWords).step);
          },
        );
        final told = await untilDone(
          stepTold,
          'its tail to name its line again',
        );
        await rowRead(
          after.list,
          chatId,
          (row) => row.step?.kind == told?.kind,
        );
        return after;
      }

      group(
        'Given a live Codex chat hc reports working, `sleep 10; echo waited` left running, session 9292, then `sleep 15; echo probe-done` left running after it, at 21:06:51.3, session 81943 (bc 1 to 17, 39, 41, and 18 and 20 moved after them), '
        'and its row naming `sleep 15; echo probe-done`, the newest,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            // Before the probe's lines: what its process left running is what
            // came since.
            world.terminals.createdAt = DateTime.utc(2026, 11, 10, 21);
            (agent, path) = await codexAt(world, [
              ...bcs(1, 17),
              bc(39),
              bc(41),
              movedTo(bc(18), '2026-11-10T21:06:51.300Z'),
              movedTo(bc(20), '2026-11-10T21:06:51.500Z'),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.runningCommand == sleep15,
            );
          });

          test(
            'when its poll of session 9292 comes (bc 45), '
            'then its row names `sleep 10; echo waited`, since its call, as its line\'s step does, case J.',
            () async {
              await appendLines(path, [bc(45)]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.waits,
              );

              final row = world.list.rowOf(agent.chatId)!;
              expect(
                (row.runningCommand, row.runningSince, row.step?.text),
                (sleep10, DateTime.utc(2026, 11, 10, 21, 6, 49, 846), sleep10),
              );
            },
          );

          test(
            'when its poll of session 9292 comes (bc 45), '
            'then the first row told whose step waits names that command by its id among those its agent left running (S975).',
            () async {
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.background?.length == 2,
              );
              final rows = rowsTold(world.list, agent.chatId);

              await appendLines(path, [bc(45)]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.waits,
              );

              final first = rows.firstWhere(
                (row) => row.step?.kind == ChatStepKind.waits,
              );
              expect(
                (
                  first.step?.runId,
                  first.background
                      ?.where((run) => run.id == first.step?.runId)
                      .singleOrNull
                      ?.words,
                ),
                ('9292', sleep10),
              );
            },
          );

          test(
            'when its poll of session 9292 comes and that command ends (bc 45 to 47), '
            'then its row names it nowhere: its list has it no more, and its step no id (S975).',
            () async {
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.background?.length == 2,
              );
              await appendLines(path, bcs(45, 47));
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.background?.length == 1,
              );

              final row = world.list.rowOf(agent.chatId)!;
              expect(
                (row.step?.runId, row.background?.single.words),
                (null, sleep15),
              );
            },
          );

          test(
            'when its poll of session 9292 comes (bc 45), '
            'then the first row told whose step names the poll names `sleep 10; echo waited` as its command too, case J.',
            () async {
              final rows = rowsTold(world.list, agent.chatId);

              await appendLines(path, [bc(45)]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.waits,
              );

              final first = rows.firstWhere(
                (row) => row.step?.kind == ChatStepKind.waits,
              );
              expect(
                (first.step?.text, first.runningCommand),
                (sleep10, sleep10),
              );
            },
          );

          test(
            'when its poll of session 9292 and the poll\'s own output come (bc 45 and 48), '
            'then its row still names `sleep 10; echo waited`, as its line\'s step does, case A.',
            () async {
              await appendLines(path, [bc(45), bc(48)]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) =>
                    row.step?.item?.id == poll10 &&
                    row.step?.item?.running == false,
              );

              final row = world.list.rowOf(agent.chatId)!;
              expect(
                (row.runningCommand, row.step?.kind, row.step?.text),
                (sleep10, ChatStepKind.waits, sleep10),
              );
            },
          );

          test(
            'when its poll of session 9292 comes (bc 45), '
            'then the poll\'s item it tells waits on `sleep 10; echo waited`, no step, as an app from before draws it.',
            () async {
              final told = world.list.tailEvents
                  .expand(
                    (told) => switch (told.event) {
                      TailItems(:final items) => items,
                      _ => const <ChatItem>[],
                    },
                  )
                  .firstWhere((item) => item.id == poll10);

              await appendLines(path, [bc(45)]);

              final poll = await told;
              expect((poll.waitsOn, poll.noStep), (sleep10, true));
            },
          );

          test(
            'when its poll of session 9292 comes (bc 45), '
            'then the poll\'s item it tells marks `sleep 10; echo waited` as code, as its exec call marks its words (S426).',
            () async {
              final told = world.list.tailEvents
                  .expand(
                    (told) => switch (told.event) {
                      TailItems(:final items) => items,
                      _ => const <ChatItem>[],
                    },
                  )
                  .firstWhere((item) => item.id == poll10);

              await appendLines(path, [bc(45)]);

              final poll = await told;
              expect((poll.waitsOn, poll.waitsOnCode), (sleep10, true));
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, its turn at its first note (pn 1 to 14), and its row saying that note\'s words,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await codexAt(world, pns(1, 14));
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.status?.message == note14,
            );
          });

          test(
            'when the call of `sleep 10; echo waited` starts (bc 39), '
            'then the first row told without the note\'s words names that call in its step, running, case I.',
            () async {
              final rows = rowsTold(world.list, agent.chatId);

              await appendLines(path, [bc(39)]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.message == null,
              );

              final first = rows.firstWhere(
                (row) => row.status?.message == null,
              );
              expect(
                (
                  first.step?.kind,
                  first.step?.text,
                  first.step?.item?.id,
                  first.step?.item?.running,
                ),
                (ChatStepKind.call, sleep10, call10, true),
              );
            },
          );

          test(
            'when hc reports it blocked on a question, '
            'then its row carries no step, nothing naming its line while it waits.',
            () async {
              world.terminals.status(agent.id, 'blocked', kind: 'question');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.state == AgentState.blocked,
              );

              expect(world.list.rowOf(agent.chatId)!.step, isNull);
            },
          );

          test(
            'when hc reports it blocked on a question, then working again once you answer, '
            'then its row says Working, no words, its line starting again from its return.',
            () async {
              world.terminals.status(agent.id, 'blocked', kind: 'question');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.state == AgentState.blocked,
              );
              world.terminals.status(agent.id, 'working');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.state == AgentState.working,
              );

              final row = world.list.rowOf(agent.chatId)!;
              expect(
                (row.step?.kind, row.status?.message),
                (ChatStepKind.working, null),
              );
            },
          );

          test(
            'when hc reports it blocked on a question, then working again once you answer, and the server starts again on the same hc, '
            'then its row says Working, no words, as its line did before the server started again.',
            () async {
              world.terminals.status(agent.id, 'blocked', kind: 'question');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.state == AgentState.blocked,
              );
              world.terminals.status(agent.id, 'working');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.working,
              );
              final after = await startedAgain(world, agent.chatId);

              final row = after.list.rowOf(agent.chatId)!;
              expect(
                (row.step?.kind, row.status?.message),
                (ChatStepKind.working, null),
              );
            },
          );

          test(
            'when hc reports it blocked on a question, then working again since 17:45:50 once you answer, Codex thinking after it (bc 43 moved to 17:45:50.5), and the server starts again on the same hc, '
            'then its row says Thinking, as its line did before the server started again.',
            () async {
              world.terminals.status(agent.id, 'blocked', kind: 'question');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.state == AgentState.blocked,
              );
              world.terminals.status(
                agent.id,
                'working',
                since: DateTime.utc(2026, 11, 25, 17, 45, 50),
              );
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.working,
              );
              await appendLines(path, [
                movedTo(bc(43), '2026-11-25T17:45:50.500Z'),
              ]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.thinking,
              );
              final after = await startedAgain(world, agent.chatId);

              expect(
                after.list.rowOf(agent.chatId)!.step?.kind,
                ChatStepKind.thinking,
              );
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, the call of `sleep 10; echo waited` running after a note (pn 1 to 14, and bc 39 moved to 17:45:45), and its row\'s step naming that call,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await codexAt(world, [
              ...pns(1, 14),
              movedTo(bc(39), '2026-11-25T17:45:45.000Z'),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.step?.item?.id == call10,
            );
          });

          test(
            'when hc reports it blocked on a permission, then working again since 17:45:50 once you allow it, the call\'s output naming session 9292 after it (bc 41 moved to 17:45:50.5), and the server starts again on the same hc, '
            'then its row\'s step names that call, ended, as its line did before the server started again.',
            () async {
              world.terminals.status(agent.id, 'blocked', kind: 'permission');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.status?.state == AgentState.blocked,
              );
              world.terminals.status(
                agent.id,
                'working',
                since: DateTime.utc(2026, 11, 25, 17, 45, 50),
              );
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.item?.running == true,
              );
              await appendLines(path, [
                movedTo(bc(41), '2026-11-25T17:45:50.500Z'),
              ]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.item?.running == false,
              );
              final after = await startedAgain(world, agent.chatId);

              final step = after.list.rowOf(agent.chatId)!.step!;
              expect(
                (step.kind, step.text, step.item?.id, step.item?.running),
                (ChatStepKind.call, sleep10, call10, false),
              );
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, the call of `ls` running after a note (pn 1 to 14 and 36), and its row\'s step naming that call,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, _) = await codexAt(world, [
              ...pns(1, 14),
              pns(36, 36).single,
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.step?.item?.id == callLs,
            );
          });

          test(
            'when hc reports it blocked on a permission, then working again once you allow it, '
            'then its row\'s step names the call it allowed, still running.',
            () async {
              world.terminals.status(agent.id, 'blocked', kind: 'permission');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step == null,
              );
              world.terminals.status(agent.id, 'working');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step != null,
              );

              final step = world.list.rowOf(agent.chatId)!.step!;
              expect(
                (step.kind, step.text, step.item?.id, step.item?.running),
                (ChatStepKind.call, 'ls', callLs, true),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
