import 'package:ruddr_server/src/agents/agent_machine.dart' show Stopped;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeReply,
        claudeTaskStarted,
        claudeTurnEnd,
        codexLeftRunning,
        codexReply,
        codexSessionMeta,
        codexTurnEnd;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';

/// docs/notes.md: its heading and a paragraph, three lines.
const notes = '# Notes\n\nThe sled brakes on ice.\n';

/// The words you saved in a page go in at its agent's rest as a routine's run
/// does (S896): beside a command it left running, which may never end, such as
/// a server, whichever agent runs it, and never into one its usage limit
/// stopped.
void main() {
  withServerpod(
    'The words you save in a page whose agent left a command running',
    (sessionBuilder, endpoints) {
      late DecisionWorld world;
      late Teammate coordinator;

      /// docs/notes.md opened as its page on "notes" by a coordinator on
      /// [kind], at v1. Returns the page's id (mechanics only).
      Future<int> notesOpenOn(AgentKind kind) async {
        world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
        RuddrServices.decisions = world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        final repository = await gitRepository(name: 'app');
        coordinator = await coordinatorIn(
          world.chats,
          kind: kind,
          cwd: repository,
        );
        await writeIn(repository, 'docs/notes.md', notes);
        await world.pages.open(
          coordinator.token,
          file: '$repository/docs/notes.md',
          topic: 'notes',
        );
        return (await world.pageRowsOf(coordinator)).single.id!;
      }

      /// The coordinator's agent wrote [lines] in its session [session], the
      /// last of them its turn's end, hc saying it works, with [msg]: waits for
      /// its record to have that end and what it left running (mechanics only).
      Future<void> turnEnded(
        List<String> lines, {
        required String session,
        String? msg,
      }) async {
        await world.recordFor(coordinator, lines, session: session);
        world.chats.terminals.status(
          coordinator.agent.id,
          'working',
          msg: msg,
        );
        await until(
          () {
            final live = world.chats.agents
                .recordOf(coordinator.chatId)
                ?.liveTerminal;
            return live != null &&
                live.status == AgentState.working &&
                live.shells == (msg != null) &&
                live.endedAt != null &&
                live.tasks.isNotEmpty;
          },
          what: 'its turn ended with a command running',
        );
      }

      /// Saves line 3 of page [pageId]'s v1 as [words].
      Future<void> saveLine3(int pageId, String words) => endpoints.pages.save(
        asOwner(sessionBuilder),
        pageId,
        1,
        [
          MarkdownChange(from: 3, to: 3, lines: [words]),
        ],
      );

      group(
        'Given docs/notes.md opened by its coordinator, a Claude, as its page on "notes", its last turn ended with `npm run dev` running, hc saying "1 shell still running",',
        () {
          late int pageId;

          setUp(() async {
            pageId = await notesOpenOn(AgentKind.claude);
            final at = DateTime.now().toUtc();
            await turnEnded(
              [
                claudeBackgroundCall('server', 'npm run dev', at),
                claudeTaskStarted('server', at),
                claudeReply('reply', 'It runs.', at, tokens: 20000),
                claudeTurnEnd('end', at),
              ],
              session: 's896-server',
              msg: '1 shell still running',
            );
          });

          test(
            'when you save line 3 as "The sled brakes on snow.", '
            'then its agent is told of it, the server running on.',
            () async {
              await saveLine3(pageId, 'The sled brakes on snow.');
              final told = await world.nextWatch(coordinator);

              expect(
                (
                  told,
                  world.chats.agents
                      .backgroundRunning(coordinator.chatId)
                      .single,
                ),
                (
                  'notes page v2 · the owner saved docs/notes.md where they '
                      'read it:\n'
                      '  line 3 of v1, now line 3:\n'
                      '  - The sled brakes on ice.\n'
                      '  + The sled brakes on snow.',
                  'npm run dev',
                ),
              );
            },
          );
        },
      );

      group(
        'Given docs/notes.md opened by its coordinator, a Claude, as its page on "notes", its last turn ended with its own tests, `dart test`, running, hc saying "1 shell still running",',
        () {
          late int pageId;

          setUp(() async {
            pageId = await notesOpenOn(AgentKind.claude);
            final at = DateTime.now().toUtc();
            await turnEnded(
              [
                claudeBackgroundCall('tests', 'dart test', at),
                claudeTaskStarted('tests', at),
                claudeReply('reply', 'They run.', at, tokens: 20000),
                claudeTurnEnd('end', at),
              ],
              session: 's896-tests',
              msg: '1 shell still running',
            );
          });

          test(
            'when you save line 3 as "The sled brakes on snow.", '
            'then its agent is told of it, its tests running on.',
            () async {
              await saveLine3(pageId, 'The sled brakes on snow.');
              final told = await world.nextWatch(coordinator);

              expect(
                (
                  told,
                  world.chats.agents
                      .backgroundRunning(coordinator.chatId)
                      .single,
                ),
                (
                  'notes page v2 · the owner saved docs/notes.md where they '
                      'read it:\n'
                      '  line 3 of v1, now line 3:\n'
                      '  - The sled brakes on ice.\n'
                      '  + The sled brakes on snow.',
                  'dart test',
                ),
              );
            },
          );
        },
      );

      group(
        'Given docs/notes.md opened by its coordinator, a Codex, as its page on "notes", its last turn ended with `npm run dev` running, hc calling it at work still,',
        () {
          late int pageId;

          setUp(() async {
            pageId = await notesOpenOn(AgentKind.codex);
            final at = DateTime.now().toUtc();
            await turnEnded([
              codexSessionMeta('s896-codex', at),
              ...codexLeftRunning(7, 'npm run dev', at),
              codexReply('reply', 'It runs.', at),
              codexTurnEnd(at),
            ], session: 's896-codex');
          });

          test(
            'when you save line 3 as "The sled brakes on snow.", '
            'then its agent is told of it, the server running on.',
            () async {
              await saveLine3(pageId, 'The sled brakes on snow.');
              final told = await world.nextWatch(coordinator);

              expect(
                (
                  told,
                  world.chats.agents
                      .backgroundRunning(coordinator.chatId)
                      .single,
                ),
                (
                  'notes page v2 · the owner saved docs/notes.md where they '
                      'read it:\n'
                      '  line 3 of v1, now line 3:\n'
                      '  - The sled brakes on ice.\n'
                      '  + The sled brakes on snow.',
                  'npm run dev',
                ),
              );
            },
          );
        },
      );

      group(
        'Given docs/notes.md opened by its coordinator, a Claude, as its page on "notes", its usage limit having stopped it, its tries given up,',
        () {
          late int pageId;

          setUp(() async {
            pageId = await notesOpenOn(AgentKind.claude);
            final path = await world.resting(
              coordinator,
              session: 's896-limit',
            );
            await world.working(coordinator, path, 'Check the notes.');
            final now = DateTime.now().toUtc();
            final agents = world.chats.agents;
            await agents.turnFailed(
              coordinator.chatId,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: now,
                lastAt: now,
                attempt: 0,
              ),
            );
            await world.chats.report(coordinator.agent.id, 'idle');
            await agents.giveUp(coordinator.chatId);
            await until(
              () => agents.recordOf(coordinator.chatId)?.stand is Stopped,
              what: 'its tries given up',
            );
          });

          test(
            'when you save line 3 as "The sled brakes on snow.", '
            'then its agent is owed nothing yet, the line kept for when it goes on.',
            () async {
              await saveLine3(pageId, 'The sled brakes on snow.');
              final kept = await SaveLine.db.find(
                sessionBuilder.build(),
                where: (t) => t.chatId.equals(coordinator.chatId),
              );

              expect(world.saves.owes(coordinator.chatId), isFalse);
              expect([for (final line in kept) line.toldAt], [null]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
