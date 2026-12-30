import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart'
    show commitIn, pngSized, writeIn;
import '../github/support/harbor_pulls.dart' show HarborPulls;
import '../github/support/pull_shapes.dart' show reviewCommentShape;
import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/mooring_review.dart'
    show harborWithMooring, mooringUpdated, mooringUrl, noteOnDock;
import '../reviews/support/review_repos.dart' show commitChanges, numberedLines;
import '../state/support/files_read.dart';
import '../state/support/held_folders.dart';
import '../support/sessions.dart' show asOwner;
import '../team/support/team_support.dart' show Teammate, gitRepository;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';
import 'support/noting_git.dart';

/// Each decision's and page's standing is held where it changes, and a
/// stream sends what a card reads (S527; chat-open/p2 A, 2026-12-19): the
/// server reads each record's files as it starts, and changes what it holds
/// at each write, so no stream, page of history, project's list or chat's
/// lines reads them again, and no write waits on a read. A stream that
/// names cards gets each record as its card reads it, then what moved of
/// it alone; one that names none, an app's from before, gets each whole,
/// as it moves too. The chats, the decisions, the pages and their words
/// are made up.
void main() {
  /// What git is run with to read the commits linked to decisions.
  const commitsRead = '--no-walk=unsorted';

  /// How long a when waits for what a held read would hold back: less than
  /// a held call or look waits before it goes on by itself, so what waits
  /// for one never comes in it.
  const whileHeld = Duration(seconds: 30);

  /// Your message "Draw it." at 09:00 and its reply "Drawn." a minute
  /// later.
  final drawn = [
    claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 19, 9)),
    claudeReply('r1', 'Drawn.', DateTime.utc(2026, 12, 19, 9, 1), tokens: 1000),
  ];

  /// The decision shell/p1, asking "Which way?", its options A, "Left",
  /// the recommendation, by the hill, and B, "Right", by the river.
  const whichWay =
      '# Which way?\n'
      '## A. Left {rec}\n'
      'By the hill.\n'
      '## B. Right\n'
      'By the river.';

  /// Pages of two items, each read in windows of a line or so.
  TranscriptPager twoItemPages(TranscriptAdapter adapter) => TranscriptPager(
    adapter: adapter,
    minItems: 2,
    window: 400,
    firstWindow: 400,
  );

  /// Eight more turns of [chat]'s, your "Step 2." to "Step 9." and their
  /// replies "Done 2." to "Done 9.", from 10:02 on.
  Future<void> eightMoreTurns(ModelWorld world, Teammate chat) async {
    final path = (await world.chats.transcripts.transcriptsOf(
      chat.chatId,
    )).last.path;
    await appendLines(path, [
      for (var step = 2; step <= 9; step++) ...[
        claudePrompt(
          'p$step',
          'Step $step.',
          DateTime.utc(2026, 12, 19, 10, step),
        ),
        claudeReply(
          'r$step',
          'Done $step.',
          DateTime.utc(2026, 12, 19, 10, step, 30),
          tokens: 1000,
        ),
      ],
    ]);
    await until(
      () => world.chats.list.rowOf(chat.chatId)?.latestMessage == 'Done 9.',
      what: 'the row to read "Done 9."',
    );
  }

  /// A device of [form]'s largest view of a chat.
  ChatView viewOf(String form) => ChatView(
    form: form,
    height: 100,
    textWidth: 400,
    lineHeight: 10,
    glyphWidth: 10,
    bubbleExtra: 10,
    rowHeight: 10,
    cardHeight: 50,
  );

  /// Chat "app" in the git repository "app" whose decision shell/p1 asks
  /// [markdown], linked to a commit [subject] on main, and whose page
  /// design, at v1, holds your note [note] on its rules, started by
  /// [world]'s server (mechanics only): the chat, its repository, and
  /// shell/p1's and design's rows' ids.
  Future<({Teammate chat, String repository, int decisionId, int pageId})>
  sceneIn(
    ModelWorld world, {
    required String markdown,
    required String subject,
    required String note,
  }) async {
    final repository = await gitRepository(name: 'app');
    final chat = await world.chatWith(
      'app',
      drawn,
      last: 'Drawn.',
      repository: repository,
    );
    await world.world.decisions.open(
      chat.token,
      topic: 'shell',
      kind: DecisionKind.one,
      waits: true,
      markdown: markdown,
    );
    await world.world.decisions.link(chat.token, 'shell/p1', [
      await commitIn(repository, subject, branch: 'main'),
    ]);
    await writeIn(repository, 'design/index.html', '<p>design</p>');
    await world.world.pages.open(
      chat.token,
      file: '$repository/design/index.html',
      topic: 'design',
    );
    final pageId = (await world.world.pageRowsOf(chat)).single.id!;
    await world.world.pages.note(
      pageId,
      version: 1,
      path: '#rules',
      element: 'Rules',
      text: note,
    );
    return (
      chat: chat,
      repository: repository,
      decisionId: (await world.world.rowsOf(chat)).single.id!,
      pageId: pageId,
    );
  }

  /// The desktop's and the phone's streams, naming cards, and an old
  /// app's, naming none, opened by [world] as apps 1, 2 and 3 (mechanics
  /// only), once each holds chat [chatId]'s model whole.
  Future<({ModelStream desktop, ModelStream phone, ModelStream old})> streamsOf(
    ModelWorld world,
    int chatId,
  ) async {
    final desktop = world.watch(view: viewOf('desktop'), app: 1, cards: true);
    final phone = world.watch(view: viewOf('phone'), app: 2, cards: true);
    final old = world.watch(view: viewOf('desktop'), app: 3);
    for (final stream in [desktop, phone, old]) {
      await stream.modelOf(chatId);
    }
    return (desktop: desktop, phone: phone, old: old);
  }

  /// Decision [decisionId] as [stream]'s device last had it whole or as
  /// its card: its latest `decision` event's.
  ChatDecision? decisionIn(ModelStream stream, int decisionId) => [
    for (final event in stream.events)
      if (event.decision case final held? when held.decision.id == decisionId)
        held,
  ].lastOrNull;

  /// Page [pageId] as [stream]'s device last had it whole or as its card.
  ChatPageState? pageIn(ModelStream stream, int pageId) => [
    for (final event in stream.events)
      if (event.page case final held? when held.page.id == pageId) held,
  ].lastOrNull;

  /// [version]'s blocks, each as its id, its title and its words.
  List<String> blocksOf(DecisionVersion version) => [
    for (final block in version.blocks)
      '${block.id} ${block.title} ${block.text}',
  ];

  /// What [stream] told from its [from]th event on, in order.
  List<ChatModelEvent> since(ModelStream stream, int from) =>
      stream.events.skip(from).toList();

  /// [entries], each as its kind, its id and its words.
  List<String> entriesOf(Iterable<Object> entries) => [
    for (final entry in entries)
      switch (entry) {
        DecisionEntry(:final kind, :final id, :final text) =>
          '${kind.name} $id $text',
        PageEntry(:final kind, :final id, :final text, :final element) =>
          '${kind.name} $id $text $element',
        _ => '$entry',
      },
  ];

  /// What the decisionMoved events of [told] carry, in order: their rows'
  /// states, their versions' blocks, and their entries; and how many of
  /// [told] were a decision whole.
  ({
    List<String?> rows,
    List<List<String>> versions,
    List<String> entries,
    int whole,
  })
  decisionMovesIn(List<ChatModelEvent> told) => (
    rows: [
      for (final event in told)
        if (event.decisionMove?.decision case final row?) row.state.name,
    ],
    versions: [
      for (final event in told)
        if (event.decisionMove?.version case final version?) blocksOf(version),
    ],
    entries: entriesOf([
      for (final event in told) ...?event.decisionMove?.entries,
    ]),
    whole: told.where((event) => event.decision != null).length,
  );

  /// What the pageMoved events of [told] carry, in order: their rows'
  /// latest versions and their entries; and how many of [told] were a page
  /// whole.
  ({List<int> rows, List<String> entries, int whole}) pageMovesIn(
    List<ChatModelEvent> told,
  ) => (
    rows: [
      for (final event in told)
        if (event.pageMove?.page case final row?) row.latestVersion,
    ],
    entries: entriesOf([for (final event in told) ...?event.pageMove?.entries]),
    whole: told.where((event) => event.page != null).length,
  );

  withServerpod(
    'A record held where it changes, and its card on the stream',
    (sessionBuilder, endpoints) {
      group('Given a chat in the git repository "app" whose decision shell/p1 "Which way?", its options "Left", by the hill, and "Right", by the river, is linked to the commit "Speed the parser", '
          'and whose page design holds your note "Wider",', () {
        late ModelWorld world;
        late ({Teammate chat, String repository, int decisionId, int pageId})
        scene;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          scene = await sceneIn(
            world,
            markdown: whichWay,
            subject: 'Speed the parser',
            note: 'Wider',
          );
        });

        group(
          'when the desktop\'s and the phone\'s streams open naming cards, and an old app\'s naming none,',
          () {
            late ({ModelStream desktop, ModelStream phone, ModelStream old})
            streams;
            late FilesRead read;

            setUpAll(() async {
              read = FilesRead();
              streams = await read.run(
                () => streamsOf(world, scene.chat.chatId),
              );
            });

            test(
              'then the desktop\'s stream holds shell/p1 as its card reads it: its question and its options\' titles, none of their words, and no commits.',
              () {
                final card = decisionIn(streams.desktop, scene.decisionId)!;
                expect(
                  {
                    'blocks': blocksOf(card.version),
                    'commits': card.version.commits,
                  },
                  {
                    'blocks': [
                      'q null Which way?',
                      'ctx null ',
                      'A Left ',
                      'B Right ',
                    ],
                    'commits': null,
                  },
                );
              },
            );

            test(
              'then the phone\'s stream holds shell/p1 and design as the desktop\'s does.',
              () {
                expect(
                  {
                    'decision': decisionIn(
                      streams.phone,
                      scene.decisionId,
                    )?.toJson(),
                    'page': pageIn(streams.phone, scene.pageId)?.toJson(),
                  },
                  {
                    'decision': decisionIn(
                      streams.desktop,
                      scene.decisionId,
                    )?.toJson(),
                    'page': pageIn(streams.desktop, scene.pageId)?.toJson(),
                  },
                );
              },
            );

            test(
              'then the old app\'s stream holds shell/p1 whole, its options\' words and its commit.',
              () {
                final whole = decisionIn(streams.old, scene.decisionId)!;
                expect(
                  {
                    'blocks': blocksOf(whole.version),
                    'commits': [
                      for (final commit in whole.version.commits!)
                        commit.subject,
                    ],
                  },
                  {
                    'blocks': [
                      'q null Which way?',
                      'ctx null ',
                      'A Left By the hill.',
                      'B Right By the river.',
                    ],
                    'commits': ['Speed the parser'],
                  },
                );
              },
            );

            test(
              'then the desktop\'s stream holds design as its card reads it: your note\'s kind and id, none of its words, and no version.',
              () {
                final card = pageIn(streams.desktop, scene.pageId)!;
                expect(
                  {'thread': entriesOf(card.thread), 'version': card.version},
                  {
                    'thread': ['note n1 null null'],
                    'version': null,
                  },
                );
              },
            );

            test(
              'then the old app\'s stream holds design whole, your note\'s words and its version.',
              () {
                final whole = pageIn(streams.old, scene.pageId)!;
                expect(
                  {
                    'thread': entriesOf(whole.thread),
                    'version': whole.version?.version,
                  },
                  {
                    'thread': ['note n1 Wider Rules'],
                    'version': 1,
                  },
                );
              },
            );

            test(
              'then none of the three streams read a file of the decisions\' or the pages\' folders.',
              () {
                expect(
                  {
                    'decisions': read.inFolder(
                      '${world.world.directory}/decisions',
                    ),
                    'pages': read.inFolder('${world.world.directory}/pages'),
                  },
                  {'decisions': 0, 'pages': 0},
                );
              },
            );
          },
        );
      });

      group('Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider", '
          'and the desktop\'s and the phone\'s streams holding its model, naming cards, and an old app\'s naming none,', () {
        late ModelWorld world;
        late ({Teammate chat, String repository, int decisionId, int pageId})
        scene;
        late ({ModelStream desktop, ModelStream phone, ModelStream old})
        streams;

        setUp(() async {
          world = await ModelWorld.start(sessionBuilder);
          scene = await sceneIn(
            world,
            markdown: whichWay,
            subject: 'Speed the parser',
            note: 'Wider',
          );
          streams = await streamsOf(world, scene.chat.chatId);
        });

        test(
          'when you note "Docked" on shell/p1\'s A, '
          'then the desktop\'s and the phone\'s streams tell your note alone of it, none of its words, and no version, while the old app\'s tells shell/p1 whole, your note\'s words in its thread.',
          () async {
            final from = (
              desktop: streams.desktop.events.length,
              phone: streams.phone.events.length,
              old: streams.old.events.length,
            );

            await world.world.decisions.note(
              scene.decisionId,
              version: 1,
              pin: 'A',
              text: 'Docked',
            );
            for (final stream in [streams.desktop, streams.phone]) {
              await stream.until(
                (events) =>
                    events.any((event) => event.decisionMove?.entries != null),
                what: 'shell/p1\'s note on a card stream',
              );
            }
            await streams.old.until(
              (_) =>
                  decisionIn(streams.old, scene.decisionId)!.thread.length == 2,
              what: 'shell/p1 whole with your note on the old app\'s',
            );

            final desktop = decisionMovesIn(
              since(streams.desktop, from.desktop),
            );
            expect(
              {
                'desktop': {
                  'versions': desktop.versions,
                  'entries': desktop.entries,
                  'whole': desktop.whole,
                },
                'phone': decisionMovesIn(
                  since(streams.phone, from.phone),
                ).entries,
                'old': entriesOf(
                  decisionIn(streams.old, scene.decisionId)!.thread,
                ).last,
              },
              {
                'desktop': {
                  'versions': <List<String>>[],
                  'entries': ['note n1 null'],
                  'whole': 0,
                },
                'phone': ['note n1 null'],
                'old': 'note n1 Docked',
              },
            );
          },
        );

        test(
          'when its agent patches shell/p1\'s B as "Right, by the river", along the bank, '
          'then the desktop\'s stream tells its version as its card reads it, B\'s new title and none of its words, and the patch alone, while the old app\'s tells B\'s words.',
          () async {
            final from = streams.desktop.events.length;

            await world.world.decisions.patch(
              scene.chat.token,
              'shell/p1',
              'B',
              '## B. Right, by the river\nAlong the bank.',
            );
            await streams.desktop.until(
              (events) => events
                  .skip(from)
                  .any((event) => event.decisionMove?.version != null),
              what: 'shell/p1\'s version on the desktop\'s',
            );
            await streams.old.until(
              (_) =>
                  decisionIn(streams.old, scene.decisionId)!.version.version ==
                  2,
              what: 'shell/p1 at v2 on the old app\'s',
            );

            final desktop = decisionMovesIn(since(streams.desktop, from));
            expect(
              {
                'desktop': {
                  'versions': desktop.versions,
                  'entries': desktop.entries,
                  'whole': desktop.whole,
                },
                'old': blocksOf(
                  decisionIn(streams.old, scene.decisionId)!.version,
                ).last,
              },
              {
                'desktop': {
                  'versions': [
                    [
                      'q null Which way?',
                      'ctx null ',
                      'A Left ',
                      'B Right, by the river ',
                    ],
                  ],
                  'entries': ['patch null null'],
                  'whole': 0,
                },
                'old': 'B Right, by the river Along the bank.',
              },
            );
          },
        );

        test(
          'when its agent captures b.desktop.2560.light.png for shell/p1, '
          'then the desktop\'s stream tells its version with the capture\'s name alone.',
          () async {
            final from = streams.desktop.events.length;

            await world.world.decisions.addCaptures(
              scene.chat.token,
              'shell/p1',
              [
                await pngSized(
                  'b.desktop.2560.light.png',
                  width: 2560,
                  height: 1600,
                ),
              ],
            );
            await streams.desktop.until(
              (events) => events
                  .skip(from)
                  .any((event) => event.decisionMove?.version != null),
              what: 'shell/p1\'s captures on the desktop\'s',
            );

            expect(
              [
                for (final event in since(streams.desktop, from))
                  if (event.decisionMove?.version case final version?)
                    [version.captures, version.captureSizes],
              ],
              [
                [
                  ['b.desktop.2560.light.png'],
                  null,
                ],
              ],
            );
          },
        );

        test(
          'when its agent links the commit "Trim the lines" to shell/p1, '
          'then the desktop\'s stream tells its row counting two commits and the link alone, no version, while the old app\'s tells both commits.',
          () async {
            final from = streams.desktop.events.length;

            await world.world.decisions.link(scene.chat.token, 'shell/p1', [
              await commitIn(
                scene.repository,
                'Trim the lines',
                branch: 'main',
              ),
            ]);
            await streams.desktop.until(
              (events) => events
                  .skip(from)
                  .any((event) => event.decisionMove?.decision?.commits == 2),
              what: 'shell/p1\'s row on the desktop\'s',
            );
            await streams.old.until(
              (_) =>
                  decisionIn(
                    streams.old,
                    scene.decisionId,
                  )!.version.commits!.length ==
                  2,
              what: 'shell/p1\'s two commits on the old app\'s',
            );

            final desktop = decisionMovesIn(since(streams.desktop, from));
            expect(
              {
                'desktop': {
                  'versions': desktop.versions,
                  'entries': desktop.entries,
                  'whole': desktop.whole,
                },
                'old': [
                  for (final commit in decisionIn(
                    streams.old,
                    scene.decisionId,
                  )!.version.commits!)
                    commit.subject,
                ],
              },
              {
                'desktop': {
                  'versions': <List<String>>[],
                  'entries': ['link null null'],
                  'whole': 0,
                },
                'old': ['Speed the parser', 'Trim the lines'],
              },
            );
          },
        );

        test(
          'when its agent settles shell/p1 on A, '
          'then the desktop\'s stream tells its row built, its commit on main, and the settle alone.',
          () async {
            final from = streams.desktop.events.length;

            await world.world.decisions.settle(scene.chat.token, 'shell/p1', [
              'A',
            ]);
            await streams.desktop.until(
              (events) => events
                  .skip(from)
                  .any(
                    (event) =>
                        event.decisionMove?.decision?.state ==
                        DecisionState.built,
                  ),
              what: 'shell/p1 built on the desktop\'s',
            );

            final desktop = decisionMovesIn(since(streams.desktop, from));
            expect(
              {
                'state': desktop.rows.last,
                'entries': desktop.entries,
                'whole': desktop.whole,
              },
              {
                'state': 'built',
                'entries': ['settle null null'],
                'whole': 0,
              },
            );
          },
        );

        test(
          'when its agent replies "Wider now." to your note on design, '
          'then the desktop\'s stream tells the reply alone of design, none of its words, while the old app\'s tells design whole, the reply\'s words in its thread.',
          () async {
            final from = (
              desktop: streams.desktop.events.length,
              old: streams.old.events.length,
            );

            await world.world.pages.reply(
              scene.chat.token,
              'design/n1',
              'Wider now.',
            );
            await streams.desktop.until(
              (events) => events
                  .skip(from.desktop)
                  .any((event) => event.pageMove?.entries != null),
              what: 'design\'s reply on the desktop\'s',
            );
            await streams.old.until(
              (_) => pageIn(streams.old, scene.pageId)!.thread.length == 2,
              what: 'design whole with the reply on the old app\'s',
            );

            final desktop = pageMovesIn(since(streams.desktop, from.desktop));
            expect(
              {
                'desktop': {'entries': desktop.entries, 'whole': desktop.whole},
                'old': entriesOf(
                  pageIn(streams.old, scene.pageId)!.thread,
                ).last,
              },
              {
                'desktop': {
                  'entries': ['reply n2 null null'],
                  'whole': 0,
                },
                'old': 'reply n2 Wider now. null',
              },
            );
          },
        );

        test(
          'when its agent publishes design\'s v2, '
          'then the desktop\'s stream tells design\'s row at v2 and its version\'s entry alone, while the old app\'s tells design whole at v2.',
          () async {
            final from = streams.desktop.events.length;

            await writeIn(
              scene.repository,
              'design/index.html',
              '<p>design, v2</p>',
            );
            await world.world.pages.publish(scene.chat.token, topic: 'design');
            await streams.desktop.until(
              (events) => events
                  .skip(from)
                  .any((event) => event.pageMove?.page?.latestVersion == 2),
              what: 'design at v2 on the desktop\'s',
            );
            await streams.old.until(
              (_) => pageIn(streams.old, scene.pageId)!.version?.version == 2,
              what: 'design at v2 on the old app\'s',
            );

            final desktop = pageMovesIn(since(streams.desktop, from));
            expect(
              {
                'rows': desktop.rows.toSet(),
                'entries': desktop.entries,
                'whole': desktop.whole,
              },
              {
                'rows': {2},
                'entries': ['version null null null'],
                'whole': 0,
              },
            );
          },
        );
      });

      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider", '
        'and each look at shell/p1\'s thread\'s file held from the desktop\'s stream,',
        () {
          late ModelWorld world;
          late ({Teammate chat, String repository, int decisionId, int pageId})
          scene;
          late HeldFiles held;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            scene = await sceneIn(
              world,
              markdown: whichWay,
              subject: 'Speed the parser',
              note: 'Wider',
            );
            final folder = (await world.world.rowsOf(scene.chat)).single.folder;
            held = HeldFiles((path) => path.endsWith('/$folder/thread.jsonl'));
            addTearDown(held.open);
          });

          group(
            'when the desktop\'s stream opens, and you note "Docked" on shell/p1\'s A once its record came or its read waits,',
            () {
              late DecisionEntry noted;

              setUpAll(() async {
                final desktop = held.run(
                  () => world.watch(view: viewOf('desktop'), app: 1),
                );
                await until(
                  () =>
                      held.waited > 0 ||
                      decisionIn(desktop, scene.decisionId) != null,
                  what: 'shell/p1 on the desktop\'s, or its read waiting',
                );
                noted = await untilDone(
                  world.world.decisions.note(
                    scene.decisionId,
                    version: 1,
                    pin: 'A',
                    text: 'Docked',
                  ),
                  'your note taken',
                  within: whileHeld,
                );
              });

              test(
                'then your note is taken as n1 while the looks are held.',
                () {
                  expect(
                    {'id': noted.id, 'text': noted.text},
                    {'id': 'n1', 'text': 'Docked'},
                  );
                },
              );
            },
          );
        },
      );

      group('Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider", '
          'and its server started again with a git that notes each call,', () {
        late NotingGit git;
        late ModelWorld world;
        late ({Teammate chat, String repository, int decisionId, int pageId})
        scene;
        late String speed;

        setUpAll(() async {
          git = await NotingGit.make();
          final first = await ModelWorld.start(sessionBuilder);
          scene = await sceneIn(
            first,
            markdown: whichWay,
            subject: 'Speed the parser',
            note: 'Wider',
          );
          speed = (await first.world.decisions.standing(
            scene.decisionId,
          ))!.version.commits!.single.sha;
          await first.close();
          world = await ModelWorld.start(
            sessionBuilder,
            after: first,
            git: git.path,
          );
        });

        group(
          'when two old apps\' streams open, a while apart, and its agent links the commit "Trim the lines" to shell/p1,',
          () {
            late String trim;
            late List<String> runs;
            late List<String?> subjects;

            setUpAll(() async {
              final one = world.watch(view: viewOf('desktop'), app: 1);
              await one.modelOf(scene.chat.chatId);
              final two = world.watch(view: viewOf('phone'), app: 2);
              await two.modelOf(scene.chat.chatId);
              trim = await commitIn(
                scene.repository,
                'Trim the lines',
                branch: 'main',
              );
              await world.world.decisions.link(scene.chat.token, 'shell/p1', [
                trim,
              ]);
              await two.until(
                (_) =>
                    decisionIn(
                      two,
                      scene.decisionId,
                    )!.version.commits!.length ==
                    2,
                what: 'shell/p1\'s two commits on the second stream',
              );
              runs = [
                for (final call in git.noted)
                  if (call.contains(commitsRead)) call,
              ];
              subjects = [
                for (final commit in decisionIn(
                  two,
                  scene.decisionId,
                )!.version.commits!)
                  commit.subject,
              ];
            });

            test(
              'then git read "Speed the parser" once, as the server started, and "Trim the lines" once, as it was linked.',
              () {
                expect(
                  [
                    for (final run in runs)
                      [
                        if (run.contains(speed)) 'Speed the parser',
                        if (run.contains(trim)) 'Trim the lines',
                      ],
                  ],
                  [
                    ['Speed the parser'],
                    ['Trim the lines'],
                  ],
                );
              },
            );

            test(
              'then the second stream holds shell/p1 with both commits\' subjects.',
              () {
                expect(subjects, ['Speed the parser', 'Trim the lines']);
              },
            );
          },
        );
      });

      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds twenty notes of yours, 5,000 characters each,',
        () {
          final long = ('Wider. ' * 715).trim();
          late ModelWorld world;
          late ({Teammate chat, String repository, int decisionId, int pageId})
          scene;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            scene = await sceneIn(
              world,
              markdown: whichWay,
              subject: 'Speed the parser',
              note: long,
            );
            for (var note = 2; note <= 20; note++) {
              await world.world.pages.note(
                scene.pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: long,
              );
            }
          });

          group(
            'when an app reads the chat by itself naming cards, an old app reads it naming none, and a device\'s stream that names cards brings it,',
            () {
              late ChatModel cards;
              late ChatModel old;
              late ModelStream stream;

              /// The records [model] holds: shell/p1 and design.
              ({ChatDecision decision, ChatPageState page}) recordsIn(
                ChatModel model,
              ) => (decision: model.decisions.single, page: model.pages.single);

              setUpAll(() async {
                final chatId = scene.chat.chatId;
                cards = await world.models.model(chatId, cards: true);
                old = await world.models.model(chatId);
                stream = world.watch(
                  view: viewOf('phone'),
                  app: 1,
                  cards: true,
                );
                await world.wholeModelOf(stream, chatId);
              });

              test(
                'then the read naming cards holds shell/p1 and design as the stream does.',
                () {
                  final read = recordsIn(cards);
                  expect(
                    (jsonEncode(read.decision), jsonEncode(read.page)),
                    (
                      jsonEncode(decisionIn(stream, scene.decisionId)),
                      jsonEncode(pageIn(stream, scene.pageId)),
                    ),
                  );
                },
              );

              test(
                'then the read naming cards takes less than a tenth of the old app\'s.',
                () {
                  expect(
                    jsonEncode(cards).length,
                    lessThan(jsonEncode(old).length / 10),
                  );
                },
              );

              test(
                'then the old app\'s read holds each note\'s words, and the commit shell/p1 is linked to.',
                () {
                  final read = recordsIn(old);
                  expect(
                    {
                      'notes': [
                        for (final entry in read.page.thread) entry.text,
                      ],
                      'commits': [
                        for (final commit in read.decision.version.commits!)
                          commit.subject,
                      ],
                    },
                    {
                      'notes': List.filled(20, long),
                      'commits': ['Speed the parser'],
                    },
                  );
                },
              );
            },
          );
        },
      );

      group('Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider", '
          'and eight turns of yours since, its pages two items each,', () {
        late ModelWorld world;
        late ({Teammate chat, String repository, int decisionId, int pageId})
        scene;
        late ModelStream desktop;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder, pager: twoItemPages);
          scene = await sceneIn(
            world,
            markdown: whichWay,
            subject: 'Speed the parser',
            note: 'Wider',
          );
          await eightMoreTurns(world, scene.chat);
          desktop = world.watch(view: viewOf('desktop'), app: 1, cards: true);
          await world.wholeModelOf(desktop, scene.chat.chatId);
        });

        group(
          'when the desktop\'s app reads the chat\'s history back to the page holding shell/p1\'s card,',
          () {
            late FilesRead read;
            late ChatDecision? card;

            setUpAll(() async {
              read = FilesRead();
              var before = (await desktop.modelOf(
                scene.chat.chatId,
              )).turn.before;
              await read.run(() async {
                while (before != null) {
                  final page = await untilDone(
                    world.models.historyBefore(
                      scene.chat.chatId,
                      before!,
                      app: 1,
                    ),
                    'the page before $before',
                  );
                  if (page.items.any(
                    (item) => item.decisionId == scene.decisionId,
                  )) {
                    break;
                  }
                  before = page.before;
                }
              });
              await desktop.until(
                (_) => decisionIn(desktop, scene.decisionId) != null,
                what: 'shell/p1 on the desktop\'s',
              );
              card = decisionIn(desktop, scene.decisionId);
            });

            test(
              'then the desktop\'s stream brings shell/p1 as its card reads it, none of its options\' words.',
              () {
                expect(blocksOf(card!.version), [
                  'q null Which way?',
                  'ctx null ',
                  'A Left ',
                  'B Right ',
                ]);
              },
            );

            test(
              'then reading it read no file of the decisions\' or the pages\' folders.',
              () {
                expect(
                  {
                    'decisions': read.inFolder(
                      '${world.world.directory}/decisions',
                    ),
                    'pages': read.inFolder('${world.world.directory}/pages'),
                  },
                  {'decisions': 0, 'pages': 0},
                );
              },
            );
          },
        );
      });

      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider", design/p1 "Which size?" asked on it,',
        () {
          late ModelWorld world;
          late ({Teammate chat, String repository, int decisionId, int pageId})
          scene;
          late int projectId;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            scene = await sceneIn(
              world,
              markdown: whichWay,
              subject: 'Speed the parser',
              note: 'Wider',
            );
            await world.world.decisions.open(
              scene.chat.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which size?\n## A. Small {rec}\nAt a glance.',
              pageOn: '#rules',
            );
            RuddrServices.chatList = world.chats.list;
            addTearDown(() => RuddrServices.chatList = null);
            projectId = world.world.projectOf(scene.chat);
          });

          /// What a watch of the project's kept list tells, from its
          /// snapshot, naming cards with [named]. Serverpod ends it after
          /// the test it opened for.
          Future<List<ArtifactsEvent>> watching({bool? named}) async {
            final told = <ArtifactsEvent>[];
            final watch = endpoints.projects
                .watchArtifacts(
                  asOwner(sessionBuilder),
                  projectId,
                  cards: named,
                )
                .listen(told.add);
            addTearDown(watch.cancel);
            await until(
              () => told.isNotEmpty,
              what: 'the kept list\'s snapshot',
            );
            return told;
          }

          group(
            'when its project\'s kept list is watched naming cards, and by an old app naming none,',
            () {
              late List<ArtifactsEvent> cards;
              late List<ArtifactsEvent> whole;

              setUpAll(() async {
                cards = await watching(named: true);
                whole = await watching();
              });

              test(
                'then the watch naming cards holds design as its card reads it, and its question with none of its options\' words.',
                () {
                  final snapshot = cards.first;
                  expect(
                    {
                      'thread': entriesOf(snapshot.pages!.single.thread),
                      'question': blocksOf(snapshot.questions!.single.version),
                    },
                    {
                      'thread': ['note n1 null null'],
                      'question': [
                        'q null Which size?',
                        'ctx null ',
                        'A Small ',
                      ],
                    },
                  );
                },
              );

              test(
                'then the old app\'s watch holds design whole, your note\'s words in its thread.',
                () {
                  expect(entriesOf(whole.first.pages!.single.thread), [
                    'note n1 Wider Rules',
                  ]);
                },
              );
            },
          );

          group(
            'when its project\'s kept list is watched naming cards, and by an old app naming none, '
            'and its agent replies "Wider now." to your note on design,',
            () {
              late List<ArtifactsEvent> told;
              late List<ArtifactsEvent> toldWhole;

              setUpAll(() async {
                final cards = await watching(named: true);
                final whole = await watching();
                final from = (cards: cards.length, whole: whole.length);
                await world.world.pages.reply(
                  scene.chat.token,
                  'design/n1',
                  'Wider now.',
                );
                await until(
                  () => cards
                      .skip(from.cards)
                      .any((event) => event.pageMove?.entries != null),
                  what: 'design\'s reply on the watch naming cards',
                );
                await until(
                  () =>
                      whole.skip(from.whole).any((event) => event.page != null),
                  what: 'design whole on the old app\'s watch',
                );
                told = cards.skip(from.cards).toList();
                toldWhole = whole.skip(from.whole).toList();
              });

              test(
                'then the watch naming cards tells the reply alone of design, none of its words.',
                () {
                  expect(
                    {
                      'entries': entriesOf([
                        for (final event in told) ...?event.pageMove?.entries,
                      ]),
                      'whole': told.where((event) => event.page != null).length,
                    },
                    {
                      'entries': ['reply n2 null null'],
                      'whole': 0,
                    },
                  );
                },
              );

              test(
                'then the old app\'s watch tells design whole, the reply\'s words in its thread.',
                () {
                  expect(
                    entriesOf(
                      toldWhole
                          .lastWhere((event) => event.page != null)
                          .page!
                          .thread,
                    ),
                    ['note n1 Wider Rules', 'reply n2 Wider now. null'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider",',
        () {
          late ModelWorld world;
          late ({Teammate chat, String repository, int decisionId, int pageId})
          scene;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            scene = await sceneIn(
              world,
              markdown: whichWay,
              subject: 'Speed the parser',
              note: 'Wider',
            );
          });

          group(
            'when you note "Docked" on shell/p1\'s A, and its chat\'s lines are read,',
            () {
              late FilesRead read;
              late List<ChatItem> lines;

              setUpAll(() async {
                await world.world.decisions.note(
                  scene.decisionId,
                  version: 1,
                  pin: 'A',
                  text: 'Docked',
                );
                read = FilesRead();
                lines = await read.run(
                  () => world.world.decisions.chatLinesOf(scene.chat.chatId),
                );
              });

              test(
                'then they hold shell/p1\'s card and your note\'s line on it, and design\'s card, your note there waiting to be sent.',
                () {
                  expect(
                    [for (final line in lines) line.id],
                    unorderedEquals([
                      'decision:${scene.decisionId}',
                      'decision:${scene.decisionId}:n1',
                      'page:${scene.pageId}',
                    ]),
                  );
                },
              );

              test('then reading them read no thread\'s file.', () {
                expect(read.inFolder(world.world.directory), 0);
              });
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?" is linked to the commit "Speed the parser", and whose page design holds your note "Wider", '
        'and design\'s thread\'s file then edited by hand, your note\'s words now "Narrower",',
        () {
          late ModelWorld world;
          late ({Teammate chat, String repository, int decisionId, int pageId})
          scene;

          setUp(() async {
            world = await ModelWorld.start(sessionBuilder);
            scene = await sceneIn(
              world,
              markdown: whichWay,
              subject: 'Speed the parser',
              note: 'Wider',
            );
            final folder = (await world.world.pageRowsOf(
              scene.chat,
            )).single.folder;
            final thread = File(
              '${world.world.directory}/$folder/thread.jsonl',
            );
            await thread.writeAsString(
              (await thread.readAsString()).replaceAll('"Wider"', '"Narrower"'),
            );
          });

          test(
            'when an old app\'s stream opens, '
            'then it holds your note as the server held it, "Wider".',
            () async {
              final old = world.watch(view: viewOf('desktop'), app: 1);

              await old.modelOf(scene.chat.chatId);

              expect(entriesOf(pageIn(old, scene.pageId)!.thread), [
                'note n1 Wider Rules',
              ]);
            },
          );

          test('when the server starts again, and an old app\'s stream opens, '
              'then it holds your note as edited, "Narrower".', () async {
            await world.close();
            final again = await ModelWorld.start(sessionBuilder, after: world);
            final old = again.watch(view: viewOf('desktop'), app: 1);

            await old.modelOf(scene.chat.chatId);

            expect(entriesOf(pageIn(old, scene.pageId)!.thread), [
              'note n1 Narrower Rules',
            ]);
          });
        },
      );

      group(
        'Given a chat whose page design asked design/p1 "Which size?" and design/p2 "Which tone?", eight turns of yours since, its pages two items each, '
        'then design/p1\'s A patched as "Smaller", both settled on A, and its server started again,',
        () {
          late ModelWorld world;
          late Teammate chat;
          late int pageId;
          late int size;
          late int tone;

          setUp(() async {
            var clock = DateTime.utc(2026, 12, 19, 9, 2);
            world = await ModelWorld.start(
              sessionBuilder,
              pager: twoItemPages,
              now: () => clock,
            );
            final scene = await sceneIn(
              world,
              markdown: whichWay,
              subject: 'Speed the parser',
              note: 'Wider',
            );
            (:chat, :pageId, repository: _, decisionId: _) = scene;
            Future<int> asks(String question) async {
              await world.world.decisions.open(
                chat.token,
                topic: 'design',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# $question\n## A. Small {rec}\nAt a glance.',
                pageOn: '#rules',
              );
              return (await world.world.rowsOf(chat)).last.id!;
            }

            size = await asks('Which size?');
            tone = await asks('Which tone?');
            await eightMoreTurns(world, chat);
            clock = DateTime.utc(2026, 12, 19, 11);
            await world.world.decisions.patch(
              chat.token,
              'design/p1',
              'A',
              '## A. Smaller\nAt a glance.',
            );
            await world.world.decisions.settle(chat.token, 'design/p1', ['A']);
            await world.world.decisions.settle(chat.token, 'design/p2', ['A']);
            await world.close();
            world = await ModelWorld.start(
              sessionBuilder,
              after: world,
              pager: twoItemPages,
            );
          });

          group(
            'when the desktop\'s stream opens, naming cards, and an old app\'s, naming none,',
            () {
              late ModelStream desktop;
              late ModelStream old;

              setUp(() async {
                desktop = world.watch(
                  view: viewOf('desktop'),
                  app: 1,
                  cards: true,
                );
                old = world.watch(view: viewOf('desktop'), app: 2);
                await world.wholeModelOf(desktop, chat.chatId);
                await world.wholeModelOf(old, chat.chatId);
              });

              test(
                'then the desktop\'s holds design/p1, which a line of its thread names, with its option\'s title, and design/p2 comes as it\'s opened.',
                () {
                  expect(
                    [
                      blocksOf(decisionIn(desktop, size)!.version),
                      decisionIn(desktop, tone),
                    ],
                    [
                      ['q null Which size?', 'ctx null ', 'A Smaller '],
                      null,
                    ],
                  );
                },
              );

              test(
                'then the old app\'s holds both, their options\' words with them.',
                () {
                  expect(
                    [
                      for (final question in [size, tone])
                        blocksOf(decisionIn(old, question)!.version).last,
                    ],
                    ['A Smaller At a glance.', 'A Small At a glance.'],
                  );
                },
              );

              test('then each holds design, both asked on it.', () {
                expect(
                  [
                    for (final stream in [desktop, old])
                      pageIn(stream, pageId)!.questions,
                  ],
                  [
                    [size, tone],
                    [size, tone],
                  ],
                );
              });
            },
          );

          test(
            'when you note "Warmer" on design/p2, the desktop\'s stream holding the chat, '
            'then it tells design/p2 as its card, with your note.',
            () async {
              final desktop = world.watch(
                view: viewOf('desktop'),
                app: 1,
                cards: true,
              );
              await world.wholeModelOf(desktop, chat.chatId);

              await world.world.decisions.note(
                tone,
                version: 1,
                pin: 'q',
                text: 'Warmer',
              );
              await desktop.until(
                (_) => decisionIn(desktop, tone) != null,
                what: 'design/p2 on the desktop\'s',
              );

              expect(entriesOf(decisionIn(desktop, tone)!.thread), [
                'settle null null',
                'note n1 null',
              ]);
            },
          );
        },
      );

      group(
        'Given a chat holding pages design and plan, a note you deleted on design kept with a time that can\'t be read, and its server started again,',
        () {
          late ModelWorld world;
          late Teammate chat;
          late int design;
          late int plan;

          setUpAll(() async {
            final before = await ModelWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await before.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            await writeIn(repository, 'design.html', '<p>Design</p>');
            await before.world.pages.open(
              chat.token,
              file: '$repository/design.html',
              topic: 'design',
            );
            await writeIn(repository, 'plan.html', '<p>Plan</p>');
            await before.world.pages.open(
              chat.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            final rows = await before.world.pageRowsOf(chat);
            design = rows.singleWhere((row) => row.topic == 'design').id!;
            plan = rows.singleWhere((row) => row.topic == 'plan').id!;
            await before.close();
            await File(
              '${before.world.pageFolderOf(chat, 'design')}/thread.jsonl',
            ).writeAsString(
              '{"kind":"note","at":"yesterday","id":"n1","text":"Fewer?"}\n'
              '{"kind":"delete","at":"2026-12-19T09:01:00.000Z","note":"n1","deletes":"n1"}\n',
              mode: FileMode.append,
            );
            world = await ModelWorld.start(sessionBuilder, after: before);
          });

          test(
            'when an old app\'s stream opens, naming no cards, '
            'then it holds the chat with plan, without design alone.',
            () async {
              final old = world.watch(view: viewOf('desktop'), app: 1);
              await old.modelOf(chat.chatId);

              expect(
                [pageIn(old, design), pageIn(old, plan)?.page.topic],
                [null, 'plan'],
              );
            },
          );
        },
      );

      group(
        'Given a chat holding the review of its own work, 6,000 findings in its thread, each resolved, and your note n6001 there, and its server started again,',
        () {
          late ModelWorld world;
          late Teammate chat;
          late int pageId;

          setUpAll(() async {
            final before = await ModelWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-19T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            chat = await before.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            await before.world.reviews.openFor(chat.token, null);
            final row = (await before.world.pageRowsOf(chat)).single;
            pageId = row.id!;
            await before.close();
            const at = '2026-12-19T09:01:00.000Z';
            // Nothing was written on it yet.
            final folder = Directory('${before.world.directory}/${row.folder}');
            await folder.create(recursive: true);
            await File('${folder.path}/thread.jsonl').writeAsString(
              [
                for (var n = 1; n <= 6000; n++) ...[
                  {
                    'kind': 'finding',
                    'at': at,
                    'id': 'n$n',
                    'path': 'lib/picker.dart:1',
                    'text': 'Line $n drifts.',
                    'by': 'app-reviewer',
                    'round': 1,
                  },
                  {'kind': 'resolve', 'at': at, 'note': 'n$n', 'upTo': 0},
                ],
                {
                  'kind': 'note',
                  'at': at,
                  'id': 'n6001',
                  'path': 'lib/picker.dart:1',
                  'text': 'Why here?',
                },
              ].map((line) => '${jsonEncode(line)}\n').join(),
            );
            world = await ModelWorld.start(sessionBuilder, after: before);
          });

          group(
            'when the desktop\'s stream opens, naming cards, and an old app\'s, naming none,',
            () {
              late ModelStream desktop;
              late ModelStream old;

              setUpAll(() async {
                desktop = world.watch(
                  view: viewOf('desktop'),
                  app: 1,
                  cards: true,
                );
                old = world.watch(view: viewOf('desktop'), app: 2);
                await desktop.modelOf(chat.chatId);
                await old.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s holds your note alone of its thread.',
                () {
                  expect(entriesOf(pageIn(desktop, pageId)!.thread), [
                    'note n6001 null null',
                  ]);
                },
              );

              test('then the old app\'s holds its thread whole.', () {
                expect(pageIn(old, pageId)!.thread, hasLength(12001));
              });
            },
          );
        },
      );

      group(
        'Given a chat holding the review of harbor\'s PR #11, with your note n1 "Why moor here?" on lib/dock.dart\'s line 1 and tove\'s thread on GitHub there, "Moored twice?", holding no note of yours, '
        'and the desktop\'s stream holding the chat\'s model, naming cards,',
        () {
          late HarborPulls harbor;
          late Teammate chat;
          late int pageId;
          late ModelStream desktop;

          setUpAll(() async {
            harbor = await harborWithMooring(sessionBuilder, models: true);
            harbor.github.putList(
              '${HarborPulls.api}/pulls/11/comments',
              [
                reviewCommentShape(
                  id: 101,
                  review: 41,
                  who: 'tove',
                  at: mooringUpdated,
                  body: 'Moored twice?',
                  path: 'lib/dock.dart',
                  line: 1,
                  commit: harbor.heads[11]!,
                  repository: HarborPulls.repository,
                  number: 11,
                ),
              ],
              modified: mooringUpdated.add(const Duration(minutes: 1)),
            );
            chat = await harbor.world.coordinatorInRepository(harbor.checkout);
            await harbor.world.reviews.openFor(chat.token, mooringUrl);
            pageId = (await harbor.world.pageRowsOf(chat)).single.id!;
            final read = await harbor.world.reviewViewing(pageId);
            await until(
              () => read.any((event) => event.kind == ReviewEventKind.github),
              what: 'tove\'s thread read',
            );
            await noteOnDock(harbor, pageId, 'Why moor here?');
            desktop = harbor.models!.watch(
              view: viewOf('desktop'),
              app: 1,
              cards: true,
            );
            await desktop.modelOf(chat.chatId);
          });

          group(
            'when you resolve tove\'s thread here, and the phone\'s stream opens, naming cards,',
            () {
              late List<PageEntry> moved;
              late ModelStream phone;

              setUpAll(() async {
                final from = desktop.events.length;
                List<PageEntry> told() => [
                  for (final event in since(desktop, from))
                    ...?event.pageMove?.entries,
                ];
                await harbor.world.reviews.resolveHere(pageId, 101);
                await desktop.until(
                  (_) => told().any(
                    (entry) => entry.kind == PageEntryKind.resolve,
                  ),
                  what: 'your resolve on the desktop\'s',
                );
                moved = told();
                phone = harbor.models!.watch(
                  view: viewOf('phone'),
                  app: 2,
                  cards: true,
                );
                await phone.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s stream tells the note n2 it began there as one with no words, then the resolve.',
                () {
                  expect(
                    [
                      for (final entry in moved)
                        (entry.kind, entry.id ?? entry.note, entry.text),
                    ],
                    [
                      (PageEntryKind.note, 'n2', ''),
                      (PageEntryKind.resolve, 'n2', null),
                    ],
                  );
                },
              );

              test(
                'then the phone\'s stream holds n1 with its words left out, and n2 as one with no words.',
                () {
                  expect(
                    [
                      for (final entry in pageIn(phone, pageId)!.thread)
                        if (entry.kind == PageEntryKind.note)
                          (entry.id, entry.text),
                    ],
                    [('n1', null), ('n2', '')],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
