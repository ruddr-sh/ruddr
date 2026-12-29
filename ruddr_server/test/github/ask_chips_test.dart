import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/picks.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// What you pick in the box of an ask, an issue's or a PR's review's, for a
/// chat or for a new one, and in its Draft asks, reaches the agent in that
/// agent's own form, as a message's in its chat does (S757; shortcuts.md,
/// What the agent gets). GitHub is a stand-in, with made-up work of
/// harbor-dev/harbor.
void main() {
  withServerpod(
    'What you pick in an ask\'s box',
    (builder, endpoints) {
      final at = DateTime.utc(2026, 12, 2, 12);

      /// Harbor, served to the app's calls, with an idle Claude, Codex and
      /// Antigravity chat (mechanics only).
      Future<
        ({
          HarborPulls harbor,
          Teammate claude,
          Teammate codex,
          Teammate antigravity,
        })
      >
      harborServed() async {
        final harbor = await harborPulls(
          builder,
          roles: await teamRoles(),
          typesNotes: true,
        );
        RuddrServices.decisions = harbor.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        Future<Teammate> chat(AgentKind kind) =>
            idleChatOf(harbor.world.chats, kind, cwd: harbor.checkout);
        return (
          harbor: harbor,
          claude: await chat(AgentKind.claude),
          codex: await chat(AgentKind.codex),
          antigravity: await chat(AgentKind.antigravity),
        );
      }

      /// The first message typed into [agent]'s terminal that holds [words],
      /// without the zero-width space Claude's empty lines are typed with
      /// (mechanics only).
      Future<String> typedWith(
        HarborPulls harbor,
        AgentView agent,
        String words,
      ) async {
        List<String> typed() => [
          for (final text in harbor.world.typedInto(agent.id))
            if (text.contains(words)) text.replaceAll('\u200b', ''),
        ];
        await until(
          () => typed().isNotEmpty,
          what: 'the ask typed into ${agent.id}',
        );
        return typed().first;
      }

      group(
        'Given harbor\'s issues #5, #6 and #7, and a Claude, a Codex and an Antigravity chat,',
        () {
          late HarborPulls harbor;
          late Teammate claude;
          late Teammate codex;
          late Teammate antigravity;

          setUp(() async {
            (:harbor, :claude, :codex, :antigravity) = await harborServed();
            for (final number in [5, 6, 7]) {
              final issue = issueShape(
                repository: HarborPulls.repository,
                number: number,
                title: 'Dredge channel $number',
                author: 'mira',
                association: 'MEMBER',
                at: at,
                updated: at,
                comments: 0,
                body: 'It silts up by June.',
                state: 'open',
              );
              harbor
                ..putRepoIssue(issue, comments: const [])
                ..putIssue(issue, comments: const [], modified: at);
            }
            await harbor.watchIssues();
          });

          test(
            'when you give each chat one with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final (number, chat) in [
                (5, claude),
                (6, codex),
                (7, antigravity),
              ]) {
                await endpoints.issues.giveTo(
                  asOwner(builder),
                  harbor.projectId,
                  number,
                  chat.chatId,
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await typedWith(harbor, claude.agent, 'Dredge channel 5'),
                await typedWith(harbor, codex.agent, 'Dredge channel 6'),
                await typedWith(harbor, antigravity.agent, 'Dredge channel 7'),
              ];

              expect(given, [
                startsWith(
                  'Use /test on @"docs/my notes.md"\n\n<ruddr-ask>\n#5 · ',
                ),
                startsWith(
                  'Use \$test on docs/my notes.md\n\n<ruddr-ask>\n#6 · ',
                ),
                startsWith(
                  'Use /test on docs/my notes.md\n\n<ruddr-ask>\n#7 · ',
                ),
              ]);
            },
          );

          test(
            'when you Start a new Claude, Codex and Antigravity chat on one each with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final (number, kind) in [
                (5, AgentKind.claude),
                (6, AgentKind.codex),
                (7, AgentKind.antigravity),
              ]) {
                await endpoints.issues.startCoordinator(
                  asOwner(builder),
                  harbor.projectId,
                  number,
                  LaunchRequest(
                    kind: kind,
                    cwd: '',
                    task: words,
                    chips: [
                      skillPicked(words, 'test'),
                      filePicked(words, 'docs/my notes.md'),
                    ],
                  ),
                );
              }
              final given = <String>[];
              for (final number in [5, 6, 7]) {
                final started = await _startedOn(harbor, number);
                harbor.world.chats.terminals.status(started.id, 'idle');
                given.add(
                  await typedWith(harbor, started, 'Dredge channel $number'),
                );
              }

              expect(given, [
                startsWith(
                  'Use /test on @"docs/my notes.md"\n\n<ruddr-ask>\n#5 · ',
                ),
                startsWith(
                  'Use \$test on docs/my notes.md\n\n<ruddr-ask>\n#6 · ',
                ),
                startsWith(
                  'Use /test on docs/my notes.md\n\n<ruddr-ask>\n#7 · ',
                ),
              ]);
            },
          );

          test(
            'when each chat has one, and you ask each for a Draft reply with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final (number, chat) in [
                (5, claude),
                (6, codex),
                (7, antigravity),
              ]) {
                await harbor.world.reviews.giveIssueTo(
                  harbor.projectId,
                  number,
                  chat.chatId,
                  'Look at it.',
                );
                await endpoints.issues.askDraft(
                  asOwner(builder),
                  harbor.projectId,
                  number,
                  null,
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await harbor.world.nextWatch(claude),
                await harbor.world.nextWatch(codex),
                await harbor.world.nextWatch(antigravity),
              ];

              expect(given, [
                contains('“Use /test on @"docs/my notes.md"”'),
                contains('“Use \$test on docs/my notes.md”'),
                contains('“Use /test on docs/my notes.md”'),
              ]);
            },
          );

          test(
            'when Claude has one with your note "Which month?" on it, and you ask for a Draft reply in its thread with "compact it", the command compact picked, '
            'then it\'s refused, an ask taking no command.',
            () async {
              const words = 'compact it';
              final noted = await endpoints.issues.noteTo(
                asOwner(builder),
                harbor.projectId,
                5,
                claude.chatId,
                'issue',
                'Which month?',
              );
              final refused = await failureOf(
                () => endpoints.issues.askDraft(
                  asOwner(builder),
                  harbor.projectId,
                  5,
                  noted.id,
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );

              expect(
                (refused as AgentException?)?.message,
                'a note takes no command: its words reach the agent inside it',
              );
            },
          );

          test(
            'when Codex has one with your note "Which month?" on it, and you ask for a Draft reply in its thread with "Use test", the skill picked, '
            'then Codex gets it in its own form.',
            () async {
              const words = 'Use test';
              final noted = await endpoints.issues.noteTo(
                asOwner(builder),
                harbor.projectId,
                6,
                codex.chatId,
                'issue',
                'Which month?',
              );
              // The issue, with that note on it.
              await harbor.world.nextWatch(codex);
              await endpoints.issues.askDraft(
                asOwner(builder),
                harbor.projectId,
                6,
                noted.id,
                words,
                chips: [skillPicked(words, 'test')],
              );
              final given = await harbor.world.nextWatch(codex);

              expect(given, contains('“Use \$test”'));
            },
          );
        },
      );

      group(
        'Given harbor\'s PRs #11, #12 and #13, each one\'s review open, its notes at once, and a Claude, a Codex and an Antigravity chat,',
        () {
          late HarborPulls harbor;
          late Teammate claude;
          late Teammate codex;
          late Teammate antigravity;
          late int eleven;
          late int twelve;
          late int thirteen;

          setUp(() async {
            (:harbor, :claude, :codex, :antigravity) = await harborServed();
            await harbor.put([
              for (final number in [11, 12, 13])
                HarborPull(
                  number,
                  title: 'Moor ferry $number',
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  at: at,
                  writes: const {'lib/ferry.dart': 'moor\nrow\n'},
                ),
            ], updated: at);
            Future<int> opened(int number) async =>
                (await harbor.world.reviews.openPull(
                  harbor.projectId,
                  number,
                )).id!;
            eleven = await opened(11);
            twelve = await opened(12);
            thirteen = await opened(13);
            for (final pageId in [eleven, twelve, thirteen]) {
              await harbor.world.pages.setNotes(pageId, PageNotes.atOnce);
            }
          });

          test(
            'when you give each chat one with " Use test on docs/my notes.md ", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = ' Use test on docs/my notes.md ';
              for (final (pageId, chat) in [
                (eleven, claude),
                (twelve, codex),
                (thirteen, antigravity),
              ]) {
                await endpoints.reviews.giveTo(
                  asOwner(builder),
                  pageId,
                  chat.chatId,
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await typedWith(harbor, claude.agent, '/pull/11'),
                await typedWith(harbor, codex.agent, '/pull/12'),
                await typedWith(harbor, antigravity.agent, '/pull/13'),
              ];

              expect(given, [
                startsWith(
                  'Use /test on @"docs/my notes.md"\n\n<ruddr-ask>\nhttps://',
                ),
                startsWith(
                  'Use \$test on docs/my notes.md\n\n<ruddr-ask>\nhttps://',
                ),
                startsWith(
                  'Use /test on docs/my notes.md\n\n<ruddr-ask>\nhttps://',
                ),
              ]);
            },
          );

          test(
            'when you Start a Claude, a Codex and an Antigravity reviewer on one each with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              final given = <String>[];
              for (final (pageId, kind) in [
                (eleven, AgentKind.claude),
                (twelve, AgentKind.codex),
                (thirteen, AgentKind.antigravity),
              ]) {
                final started = await endpoints.reviews.startReviewer(
                  asOwner(builder),
                  pageId,
                  LaunchRequest(
                    kind: kind,
                    cwd: '',
                    task: words,
                    chips: [
                      skillPicked(words, 'test'),
                      filePicked(words, 'docs/my notes.md'),
                    ],
                  ),
                );
                harbor.world.chats.terminals.status(started.id, 'idle');
                given.add(await typedWith(harbor, started, '/pull/'));
              }

              expect(given, [
                startsWith(
                  'Use /test on @"docs/my notes.md"\n\n<ruddr-ask>\nhttps://',
                ),
                startsWith(
                  'Use \$test on docs/my notes.md\n\n<ruddr-ask>\nhttps://',
                ),
                startsWith(
                  'Use /test on docs/my notes.md\n\n<ruddr-ask>\nhttps://',
                ),
              ]);
            },
          );

          test(
            'when each chat has one, and you ask each for its summary with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final (pageId, chat) in [
                (eleven, claude),
                (twelve, codex),
                (thirteen, antigravity),
              ]) {
                await harbor.world.reviews.giveTo(
                  pageId,
                  chat.chatId,
                  'Look at it.',
                );
                await endpoints.reviews.askSummary(
                  asOwner(builder),
                  pageId,
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await harbor.world.nextWatch(claude),
                await harbor.world.nextWatch(codex),
                await harbor.world.nextWatch(antigravity),
              ];

              expect(given, [
                contains('“Use /test on @"docs/my notes.md"”'),
                contains('“Use \$test on docs/my notes.md”'),
                contains('“Use /test on docs/my notes.md”'),
              ]);
            },
          );

          test(
            'when Claude has one, and you ask it for its summary with "compact it", the command compact picked, '
            'then it\'s refused, an ask taking no command.',
            () async {
              const words = 'compact it';
              await harbor.world.reviews.giveTo(
                eleven,
                claude.chatId,
                'Look at it.',
              );
              final refused = await failureOf(
                () => endpoints.reviews.askSummary(
                  asOwner(builder),
                  eleven,
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );

              expect(
                (refused as AgentException?)?.message,
                'a note takes no command: its words reach the agent inside it',
              );
            },
          );

          test(
            'when Claude has one with your comment on its lib/ferry.dart:1, and you ask it for a Draft comment in its thread with "compact it", the command compact picked, '
            'then it\'s refused, an ask taking no command.',
            () async {
              const words = 'compact it';
              await harbor.world.reviews.giveTo(
                eleven,
                claude.chatId,
                'Look at it.',
              );
              await harbor.world.reviews.commentOnLines(
                eleven,
                'lib/ferry.dart:1',
                harbor.heads[11],
                'Name this.',
              );
              final refused = await failureOf(
                () => endpoints.reviews.askDraft(
                  asOwner(builder),
                  eleven,
                  'n1',
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );

              expect(
                (refused as AgentException?)?.message,
                'a note takes no command: its words reach the agent inside it',
              );
            },
          );

          test(
            'when each chat has one with your comment on its lib/ferry.dart:1, and you ask each for a Draft comment in its thread with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final (number, pageId, chat) in [
                (11, eleven, claude),
                (12, twelve, codex),
                (13, thirteen, antigravity),
              ]) {
                await harbor.world.reviews.giveTo(
                  pageId,
                  chat.chatId,
                  'Look at it.',
                );
                await harbor.world.reviews.commentOnLines(
                  pageId,
                  'lib/ferry.dart:1',
                  harbor.heads[number],
                  'Name this.',
                );
                await endpoints.reviews.askDraft(
                  asOwner(builder),
                  pageId,
                  'n1',
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await harbor.world.nextWatch(claude),
                await harbor.world.nextWatch(codex),
                await harbor.world.nextWatch(antigravity),
              ];

              expect(given, [
                contains('“Use /test on @"docs/my notes.md"”'),
                contains('“Use \$test on docs/my notes.md”'),
                contains('“Use /test on docs/my notes.md”'),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The agent Start started on harbor's issue [number], once it's in
/// (mechanics only).
Future<AgentView> _startedOn(HarborPulls harbor, int number) async {
  final chats = harbor.world.chats;
  AgentView? started() => chats.agents.agents.values
      .where(
        (agent) =>
            harbor.world.reviews.issuesOfChat(agent.chatId).contains(number),
      )
      .firstOrNull;
  await until(() => started() != null, what: 'the chat started on #$number');
  return started()!;
}
