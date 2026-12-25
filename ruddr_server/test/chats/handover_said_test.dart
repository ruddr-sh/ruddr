import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/said_files.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A moved chat's next agent reads what was said (S656; other-agents.md,
/// *A chat moves to another agent*; design page 112, `#gets-a`;
/// handover/p1 A and p2 A): Ruddr's file of it is written as another agent
/// is picked and topped up as the message that moves the chat goes, each
/// agent's under its own name, and the note names it with its size; going
/// back, the agent's own session goes on after the others', in its place
/// on every page, told the line of that file where what it missed begins.

/// The chat's thread as its pages hold it, oldest first: each move's line
/// as its two agents, your messages as yours, and each other item by its
/// kind and words.
List<String> threadOf(List<ChatItem> items) => [
  for (final item in items)
    switch (item) {
      ChatItem(kind: ChatItemKind.switchedAgent, :final agentSwitch?) =>
        '${agentSwitch.from.name} → ${agentSwitch.to.name}',
      ChatItem(kind: ChatItemKind.userText, :final text) => 'You: $text',
      ChatItem(:final kind, :final text) => '${kind.name}: $text',
    },
];

/// Chat [chatId]'s pages read back one by one from its newest, each
/// page's items, the oldest page first.
Future<List<List<ChatItem>>> pagesBack(PauseWorld world, int chatId) async {
  final pages = <List<ChatItem>>[];
  String? before;
  do {
    final page = await world.transcripts.page(chatId, before: before);
    pages.insert(0, page.items);
    before = page.before;
  } while (before != null);
  return pages;
}

/// [text], a said file, with each heading's time left out, as
/// `**Claude**` for `**Claude, 14:02**`: what a test can know of it.
String untimed(String text) => text.replaceAllMapped(
  RegExp(
    r'^\*\*(.+?), (?:\d+ [A-Z][a-z]+, )?\d\d:\d\d(.*)\*\*$',
    multiLine: true,
  ),
  (match) => '**${match[1]}${match[2]}**',
);

/// The line of chat [chatId]'s said file that [note], typed into an agent
/// getting the chat back, says what it missed starts at.
int missedFrom(String note) =>
    int.parse(RegExp(r'starts at line (\d+) of:').firstMatch(note)![1]!);

/// Claude in a chat of [world], on session [session], its transcript
/// holding its "Ready." turn, then your "Review the routing." and its
/// "Two findings.", that turn ended, idle.
Future<AgentView> claudeReviewing(PauseWorld world, String session) {
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 4));
  return claudeIn(
    world,
    session: session,
    state: 'idle',
    lines: [
      claudePrompt('ask-$session', 'Review the routing.', at),
      claudeReply('found-$session', 'Two findings.', at, tokens: 10),
      claudeTurnEnd('reviewed-$session', at),
    ],
  );
}

/// [world]'s server started again on the same hc, chat [chatId]'s
/// transcript of [session] naming no agent, as every one made before
/// transcripts named theirs does (S648): the new server's world.
Future<PauseWorld> restartedNamingNoWriter(
  TestSessionBuilder builder,
  PauseWorld world,
  int chatId,
  String session,
) async {
  await world.close();
  final db = builder.build();
  final row = await ChatTranscript.db.findFirstRow(
    db,
    where: (t) => t.chatId.equals(chatId) & t.sessionId.equals(session),
  );
  await ChatTranscript.db.updateRow(
    db,
    row!.copyWith(agent: null),
    columns: (t) => [t.agent],
  );
  return PauseWorld.start(
    builder,
    core: world.core,
    terminals: world.terminals,
    roles: await teamRoles(),
    models: await listing(handoverModels),
    said: true,
  );
}

void main() {
  withServerpod(
    'A moved chat\'s next agent reads what was said',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a chat on Claude, its pages two items each, where you said "Review the routing." and Claude "Two findings.", moved to Codex with "Look again.", which said "One more finding.", each session labelled as its agent starts,',
        () {
          late PauseWorld world;
          late AgentView codex;
          late int chatId;
          late String claudeFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, minItems: 2),
              said: true,
            );
            final claude = await claudeReviewing(world, 's656-a');
            chatId = claude.chatId;
            claudeFile = transcriptOf(world, claude);
            codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              reply: 'One more finding.',
              session: 's656-b',
              path: await newTranscript('s656-b'),
              labelledNow: true,
            );
          });

          group(
            'when Claude is picked again and "Back to you." sent, Claude saying "Welcome back.",',
            () {
              late String note;
              late String said;
              late List<List<ChatItem>> pages;

              setUpAll(() async {
                final claudeBack = await moveTo(
                  world,
                  chatId,
                  left: codex,
                  kind: AgentKind.claude,
                  message: 'Back to you.',
                  reply: 'Welcome back.',
                  session: 's656-a',
                  path: claudeFile,
                  labelledNow: true,
                );
                note = world.typedInto(claudeBack.id).single;
                said = await File(
                  world.saidFiles!.pathOf(chatId),
                ).readAsString();
                await until(
                  () async => threadOf([
                    ...(await world.transcripts.page(chatId)).items,
                  ]).contains('assistantText: Welcome back.'),
                  what: 'Claude\'s answer on its newest page',
                );
                pages = await pagesBack(world, chatId);
              });

              test(
                'then its pages, read back one by one, hold each item once, in order: Claude\'s, the line to Codex, Codex\'s, the line back to Claude, and Claude\'s again.',
                () {
                  expect(threadOf([for (final page in pages) ...page]), [
                    'assistantText: Ready.',
                    'You: Review the routing.',
                    'assistantText: Two findings.',
                    'claude → codex',
                    'You: Look again.',
                    'assistantText: One more finding.',
                    'codex → claude',
                    'You: Back to you.',
                    'assistantText: Welcome back.',
                  ]);
                },
              );

              test(
                'then its file of what was said holds it whole, Claude\'s words under Claude and Codex\'s under Codex, the move between them a line of Ruddr\'s.',
                () {
                  expect(
                    untimed(said),
                    '**Claude**\n'
                    'Ready.\n'
                    '\n'
                    '**You**\n'
                    'Review the routing.\n'
                    '\n'
                    '**Claude**\n'
                    'Two findings.\n'
                    '\n'
                    '- Ruddr: Switched from Claude to Codex\n'
                    '\n'
                    '**You**\n'
                    'Look again.\n'
                    '\n'
                    '**Codex**\n'
                    'One more finding.\n'
                    '\n'
                    '- Ruddr: Switched from Codex to Claude · Haiku\n',
                  );
                },
              );

              test(
                'then Claude\'s note says what it missed starts on the line after its "Two findings.", the move to Codex the first words from there.',
                () {
                  final lines = said.split('\n');
                  final from = missedFrom(note);

                  expect(
                    (
                      before: lines[from - 2],
                      first: lines
                          .skip(from - 1)
                          .firstWhere((line) => line.isNotEmpty),
                    ),
                    (
                      before: 'Two findings.',
                      first: '- Ruddr: Switched from Claude to Codex',
                    ),
                  );
                },
              );

              test(
                'then Claude\'s note names that file, its size, and Codex\'s own transcript.',
                () {
                  final size =
                      (File(
                                world.saidFiles!.pathOf(chatId),
                              ).lengthSync() /
                              1024)
                          .round();

                  expect(
                    note,
                    allOf(
                      contains(
                        'What was said since you left starts at line '
                        '${missedFrom(note)} of:\n'
                        '  ${world.saidFiles!.pathOf(chatId)}  '
                        '${size < 1 ? 1 : size} KB\n'
                        'Read from there to its end.\n',
                      ),
                      contains(
                        'Codex\'s own transcript, with every command\'s '
                        'output:\n',
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude where you said "Review the routing." and Claude "Two findings.", its file of what was said never written,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              said: true,
            );
            claude = await claudeReviewing(world, 's656-c');
          });

          group(
            'when Codex is picked and "Look again." sent at once,',
            () {
              late String note;
              late String said;

              setUpAll(() async {
                final chatId = claude.chatId;
                await world.agents.pickAgent(
                  chatId,
                  NextAgent(agentKind: AgentKind.codex),
                );
                await world.agents.sendToChat(chatId, 'Look again.');
                final codex = await movedAgentIn(
                  world,
                  chatId,
                  left: claude,
                  session: 's656-d',
                  path: await newTranscript('s656-d'),
                );
                await until(
                  () => world.typedInto(codex.id).isNotEmpty,
                  what: 'its first message',
                );
                note = world.typedInto(codex.id).single;
                said = await File(
                  world.saidFiles!.pathOf(chatId),
                ).readAsString();
              });

              test(
                'then the file holds what Claude and you said whole, each once, then the move\'s line.',
                () {
                  expect(
                    untimed(said),
                    '**Claude**\n'
                    'Ready.\n'
                    '\n'
                    '**You**\n'
                    'Review the routing.\n'
                    '\n'
                    '**Claude**\n'
                    'Two findings.\n'
                    '\n'
                    '- Ruddr: Switched from Claude to Codex\n',
                  );
                },
              );

              test(
                'then Codex\'s note names the file and its size, to read from its end.',
                () {
                  expect(
                    note,
                    contains(
                      'What was said, with each command and each file it '
                      'changed:\n'
                      '  ${world.saidFiles!.pathOf(claude.chatId)}  1 KB\n'
                      'Read its end first, then what you need of the rest.\n',
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude, its pages two items each, where you said "Review the routing." and Claude "Two findings.", moved to Codex with "Look again.", which said "One more finding.", and back to Claude with "Back to you.", which said "Welcome back.", each session labelled as its agent starts,',
        () {
          late PauseWorld world;
          late AgentView claudeBack;
          late int chatId;
          late String codexFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, minItems: 2),
              said: true,
            );
            final claude = await claudeReviewing(world, 's656-e');
            chatId = claude.chatId;
            final claudeFile = transcriptOf(world, claude);
            codexFile = await newTranscript('s656-f');
            final codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              reply: 'One more finding.',
              session: 's656-f',
              path: codexFile,
              labelledNow: true,
            );
            claudeBack = await moveTo(
              world,
              chatId,
              left: codex,
              kind: AgentKind.claude,
              message: 'Back to you.',
              reply: 'Welcome back.',
              session: 's656-e',
              path: claudeFile,
              labelledNow: true,
            );
          });

          group(
            'when Codex is picked again and "Third." sent, Codex saying "Last one.",',
            () {
              late String note;
              late String said;
              late List<List<ChatItem>> pages;

              setUpAll(() async {
                final codexBack = await moveTo(
                  world,
                  chatId,
                  left: claudeBack,
                  kind: AgentKind.codex,
                  message: 'Third.',
                  reply: 'Last one.',
                  session: 's656-f',
                  path: codexFile,
                  labelledNow: true,
                );
                note = world.typedInto(codexBack.id).single;
                said = await File(
                  world.saidFiles!.pathOf(chatId),
                ).readAsString();
                await until(
                  () async => threadOf([
                    ...(await world.transcripts.page(chatId)).items,
                  ]).contains('assistantText: Last one.'),
                  what: 'Codex\'s answer on its newest page',
                );
                pages = await pagesBack(world, chatId);
              });

              test(
                'then its pages, read back one by one, hold each item once, in order, each agent\'s between the lines of its moves.',
                () {
                  expect(threadOf([for (final page in pages) ...page]), [
                    'assistantText: Ready.',
                    'You: Review the routing.',
                    'assistantText: Two findings.',
                    'claude → codex',
                    'You: Look again.',
                    'assistantText: One more finding.',
                    'codex → claude',
                    'You: Back to you.',
                    'assistantText: Welcome back.',
                    'claude → codex',
                    'You: Third.',
                    'assistantText: Last one.',
                  ]);
                },
              );

              test(
                'then Codex\'s note says what it missed starts on the line after its "One more finding.", the move back to Claude the first words from there.',
                () {
                  final lines = said.split('\n');
                  final from = missedFrom(note);

                  expect(
                    (
                      before: lines[from - 2],
                      first: lines
                          .skip(from - 1)
                          .firstWhere((line) => line.isNotEmpty),
                    ),
                    (
                      before: 'One more finding.',
                      first: '- Ruddr: Switched from Codex to Claude · Haiku',
                    ),
                  );
                },
              );

              test(
                'then its file holds what came since, Claude\'s "Back to you." and "Welcome back." under their names.',
                () {
                  expect(
                    untimed(said),
                    endsWith(
                      '- Ruddr: Switched from Codex to Claude · Haiku\n'
                      '\n'
                      '**You**\n'
                      'Back to you.\n'
                      '\n'
                      '**Claude**\n'
                      'Welcome back.\n'
                      '\n'
                      '- Ruddr: Switched from Claude to Codex\n',
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude where you said "Review the routing." and Claude "Two findings.", then your thread "Release notes" asked "Shall the notes list the fixes?" and Claude answered "They do, under Fixed." in it,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late ThreadService threads;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            threads = ThreadService(
              directory: (await scratchFolder()).path,
              withSession: <T>(action) => action(builder.build()),
              agents: world.agents,
              transcripts: world.transcripts,
              team: world.team,
              list: world.list,
            );
            // Before the chat's tail, as `run` starts them: its lines are
            // its threads' from then on.
            await threads.start();
            addTearDown(threads.close);
            claude = await claudeReviewing(world, 's656-t');
            await threads.begin(
              claude.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            final at = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, claude), [
              claudePrompt(
                'asked-in-t1',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                at,
              ),
              claudeReply(
                'answered-in-t1',
                'They do, under Fixed.',
                at,
                tokens: 10,
              ),
              claudeTurnEnd('ended-t1', at),
            ]);
            await until(
              () async => (await threads.page(
                threads.threadsOf(claude.chatId).single.id!,
              )).items.any((item) => item.text == 'They do, under Fixed.'),
              what: 'Claude\'s answer in its thread',
            );
          });

          group(
            'when it moves to Codex with "Look again.", Codex saying "One more finding.", and its said file is written then,',
            () {
              late String said;

              setUpAll(() async {
                await moveTo(
                  world,
                  claude.chatId,
                  left: claude,
                  kind: AgentKind.codex,
                  message: 'Look again.',
                  reply: 'One more finding.',
                  session: 's656-t-codex',
                  path: await newTranscript('s656-t-codex'),
                  labelledNow: true,
                );
                await until(
                  () async => threadOf(
                    (await world.transcripts.page(claude.chatId)).items,
                  ).contains('assistantText: One more finding.'),
                  what: 'Codex\'s answer on the chat\'s newest page',
                );
                final files = SaidFiles(
                  directory: (await scratchFolder()).path,
                  transcripts: world.transcripts,
                  threadsOf: threads.threadsOf,
                  threadPage: threads.page,
                );
                await files.write(claude.chatId);
                said = await File(files.pathOf(claude.chatId)).readAsString();
              });

              test(
                'then Claude\'s words stand under Claude, in the thread as in the chat, and Codex\'s under Codex.',
                () {
                  expect(
                    untimed(said),
                    '**Claude**\n'
                    'Ready.\n'
                    '\n'
                    '**You**\n'
                    'Review the routing.\n'
                    '\n'
                    '**Claude**\n'
                    'Two findings.\n'
                    '\n'
                    '**You, in the thread *Release notes***\n'
                    'Shall the notes list the fixes?\n'
                    '\n'
                    '**Claude, in the thread *Release notes***\n'
                    'They do, under Fixed.\n'
                    '\n'
                    '- Ruddr: Switched from Claude to Codex\n'
                    '\n'
                    '**You**\n'
                    'Look again.\n'
                    '\n'
                    '**Codex**\n'
                    'One more finding.\n',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude from before transcripts named their agent, where you said "Review the routing." and Claude "Two findings.",',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              said: true,
            );
            claude = await claudeReviewing(world, 's656-g');
            world = await restartedNamingNoWriter(
              builder,
              world,
              claude.chatId,
              's656-g',
            );
          });

          test(
            'when Codex is picked and "Look again." sent, Codex saying "One more finding.", then its pages hold what Claude wrote, the line to Codex, and what Codex wrote.',
            () async {
              await moveTo(
                world,
                claude.chatId,
                left: claude,
                kind: AgentKind.codex,
                message: 'Look again.',
                reply: 'One more finding.',
                session: 's656-h',
                path: await newTranscript('s656-h'),
                labelledNow: true,
              );
              await until(
                () async => threadOf([
                  ...(await world.transcripts.page(claude.chatId)).items,
                ]).contains('assistantText: One more finding.'),
                what: 'Codex\'s answer on its newest page',
              );
              final pages = await pagesBack(world, claude.chatId);

              expect(threadOf([for (final page in pages) ...page]), [
                'assistantText: Ready.',
                'You: Review the routing.',
                'assistantText: Two findings.',
                'claude → codex',
                'You: Look again.',
                'assistantText: One more finding.',
              ]);
            },
          );
        },
      );

      group(
        'Given a chat on Claude from before transcripts named their agent, where Claude said "Two findings.", moved to Codex with "Look again.", which said "One more finding.",',
        () {
          late PauseWorld world;
          late AgentView codex;
          late int chatId;
          late String claudeFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              said: true,
            );
            final claude = await claudeReviewing(world, 's656-i');
            chatId = claude.chatId;
            claudeFile = transcriptOf(world, claude);
            world = await restartedNamingNoWriter(
              builder,
              world,
              chatId,
              's656-i',
            );
            codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              reply: 'One more finding.',
              session: 's656-j',
              path: await newTranscript('s656-j'),
              labelledNow: true,
            );
          });

          test(
            'when Claude is picked again and "Back to you." sent, Claude saying "Welcome back.", then its pages hold each agent\'s words in order, between the lines of its moves.',
            () async {
              await moveTo(
                world,
                chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Back to you.',
                reply: 'Welcome back.',
                session: 's656-i',
                path: claudeFile,
                labelledNow: true,
              );
              await until(
                () async => threadOf([
                  ...(await world.transcripts.page(chatId)).items,
                ]).contains('assistantText: Welcome back.'),
                what: 'Claude\'s answer on its newest page',
              );
              final pages = await pagesBack(world, chatId);

              expect(threadOf([for (final page in pages) ...page]), [
                'assistantText: Ready.',
                'You: Review the routing.',
                'assistantText: Two findings.',
                'claude → codex',
                'You: Look again.',
                'assistantText: One more finding.',
                'codex → claude',
                'You: Back to you.',
                'assistantText: Welcome back.',
              ]);
            },
          );
        },
      );

      group(
        'Given a chat moved from Claude to Codex, Claude\'s transcript still naming no agent after the move, where Claude said "Two findings." and Codex "One more finding.",',
        () {
          late PauseWorld world;
          late AgentView codex;
          late int chatId;
          late String claudeFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              said: true,
            );
            final claude = await claudeReviewing(world, 's656-k');
            chatId = claude.chatId;
            claudeFile = transcriptOf(world, claude);
            codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              reply: 'One more finding.',
              session: 's656-l',
              path: await newTranscript('s656-l'),
              labelledNow: true,
            );
            world = await restartedNamingNoWriter(
              builder,
              world,
              chatId,
              's656-k',
            );
          });

          test(
            'when Claude is picked again and "Back to you." sent, Claude saying "Welcome back.", then its pages hold each agent\'s words in order, between the lines of its moves.',
            () async {
              await moveTo(
                world,
                chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Back to you.',
                reply: 'Welcome back.',
                session: 's656-k',
                path: claudeFile,
                labelledNow: true,
              );
              await until(
                () async => threadOf([
                  ...(await world.transcripts.page(chatId)).items,
                ]).contains('assistantText: Welcome back.'),
                what: 'Claude\'s answer on its newest page',
              );
              final pages = await pagesBack(world, chatId);

              expect(threadOf([for (final page in pages) ...page]), [
                'assistantText: Ready.',
                'You: Review the routing.',
                'assistantText: Two findings.',
                'claude → codex',
                'You: Look again.',
                'assistantText: One more finding.',
                'codex → claude',
                'You: Back to you.',
                'assistantText: Welcome back.',
              ]);
            },
          );
        },
      );
    },
  );
}
