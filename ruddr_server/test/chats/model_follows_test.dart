import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart' show MapKeeper;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show commitIn, writeIn;
import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show commitChanges;
import '../state/support/held_folders.dart';
import '../support/sessions.dart' show asOwner;
import '../team/support/team_support.dart'
    show Teammate, gitRepository, startIn, teamRoles;
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';
import 'support/held_records.dart';
import 'support/noting_git.dart';

/// A chat's model is sent as soon as its turn's items are read
/// (chat-open/p1 A, 2026-12-17), on the desktop's stream and the phone's
/// alike: no record, map or state its read waits for holds it, nor one of
/// them another, and each comes after it as its own change, then a
/// `follows` that says it came. A page of history comes with its items
/// before its cards' records, which the stream of the app that read it
/// brings, then a `follows` keyed by the cursor its call took. A record
/// that changes while it's read reaches each app once, at its latest, and
/// is on its way till then. The chats, the decisions and their words are
/// made up.
void main() {
  /// What git is run with to read the commits linked to decisions.
  const commitsRead = '--no-walk=unsorted';

  /// How long a when waits for what comes while the records' reads are
  /// held: less than a test's bound, so what waits for them fails in it.
  const whileHeld = Duration(seconds: 30);

  /// Your message "Draw it." at 09:00 and its reply "Drawn." a minute
  /// later.
  final drawn = [
    claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 17, 9)),
    claudeReply(
      'r1',
      'Drawn.',
      DateTime.utc(2026, 12, 17, 9, 1),
      tokens: 1000,
    ),
  ];

  /// The decision shell/p1, asking "Which way?", its options A, the
  /// recommendation, and B.
  const whichWay = '# Which way?\n## A. Left {rec}\n## B. Right';

  /// The decision shell/p2, asking "Which size?", its options A, the
  /// recommendation, and B.
  const whichSize = '# Which size?\n## A. Small {rec}\n## B. Large';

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

  /// What [stream] told of chat [chatId] after its latest model, in
  /// order: each event [line] says, and `came` where its model's `follows`
  /// first left [part] out, or, for a [key] given, `came for` it where the
  /// `follows` of the page of history read with that cursor, or of the fill
  /// read for that key, did.
  List<String> toldAfter(
    ModelStream stream,
    int chatId,
    ChatModelPart part,
    String? Function(ChatModelEvent event) line, {
    String? key,
  }) {
    final model = stream.events.lastIndexWhere(
      (event) => event.model?.chatId == chatId,
    );
    final told = <String>[];
    var came = false;
    for (final event in stream.events.skip(model + 1)) {
      if (event.chatId != chatId) continue;
      if (event.kind != ChatModelEventKind.follows) {
        if (line(event) case final said?) told.add(said);
      } else if (key != null && (event.before == key || event.fillKey == key)) {
        told.add('came for $key');
      } else if (key == null &&
          event.before == null &&
          event.fillKey == null &&
          !came &&
          !event.follows!.contains(part)) {
        came = true;
        told.add('came');
      }
    }
    return told;
  }

  /// A decision's event, as its question and its state.
  String? decisionLine(ChatModelEvent event) => switch (event.decision) {
    final held? => '${held.decision.question} ${held.decision.state.name}',
    null => null,
  };

  /// A state's change, as its kind and its blocks' titles.
  String? stateLine(ChatModelEvent event) => switch (event.stateChange) {
    final change? => [
      change.kind.name,
      for (final block in change.blocks ?? <StateBlockView>[]) block.title,
    ].join(' '),
    null => null,
  };

  /// Pages of two items, each read in windows of a line or so.
  TranscriptPager twoItemPages(TranscriptAdapter adapter) => TranscriptPager(
    adapter: adapter,
    minItems: 2,
    window: 400,
    firstWindow: 400,
  );

  /// Three more turns of [chat]'s, your "Step 2." to "Step 4." and their
  /// replies "Done 2." to "Done 4.", from 09:10 on.
  Future<void> threeMoreTurns(ModelWorld world, Teammate chat) async {
    final path = (await world.chats.transcripts.transcriptsOf(
      chat.chatId,
    )).last.path;
    await appendLines(path, [
      for (final (index, minute) in [10, 20, 30].indexed) ...[
        claudePrompt(
          'p${index + 2}',
          'Step ${index + 2}.',
          DateTime.utc(2026, 12, 17, 9, minute),
        ),
        claudeReply(
          'r${index + 2}',
          'Done ${index + 2}.',
          DateTime.utc(2026, 12, 17, 9, minute + 1),
          tokens: 1000,
        ),
      ],
    ]);
    await until(
      () => world.chats.list.rowOf(chat.chatId)?.latestMessage == 'Done 4.',
      what: 'the row to read "Done 4."',
    );
  }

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
          DateTime.utc(2026, 12, 17, 10, step),
        ),
        claudeReply(
          'r$step',
          'Done $step.',
          DateTime.utc(2026, 12, 17, 10, step, 30),
          tokens: 1000,
        ),
      ],
    ]);
    await until(
      () => world.chats.list.rowOf(chat.chatId)?.latestMessage == 'Done 9.',
      what: 'the row to read "Done 9."',
    );
  }

  /// What [stream] told of chat [chatId] from its [from]th event on.
  Iterable<ChatModelEvent> toldSince(
    ModelStream stream,
    int chatId,
    int from,
  ) => stream.events.skip(from).where((event) => event.chatId == chatId);

  /// Whether the last `follows` [told] names of the chat's model, the
  /// model's own or an event's, leaves its records out: none on their way
  /// (S523).
  bool recordsIn(Iterable<ChatModelEvent> told) =>
      !(told
              .where(
                (event) =>
                    event.follows != null &&
                    event.before == null &&
                    event.fillKey == null,
              )
              .lastOrNull
              ?.follows!
              .contains(ChatModelPart.records) ??
          false);

  /// What [told] says of decisions after its first event, in order: each
  /// decision's line, and `came` where a `follows` first leaves the
  /// model's records out.
  List<String> decisionsThenCame(List<ChatModelEvent> told) => [
    for (final event in told.skip(1))
      if (decisionLine(event) case final line?)
        line
      else if (event.kind == ChatModelEventKind.follows &&
          event.before == null &&
          event.fillKey == null &&
          !event.follows!.contains(ChatModelPart.records))
        'came',
  ];

  /// The pages of history above the turn [stream] holds of chat [chatId],
  /// each read by [read] with its cursor, to the one that holds a
  /// decision's card: that one, and the cursor it was read with.
  Future<(ChatHistory, String)> pageWithCard(
    ModelStream stream,
    int chatId,
    Future<ChatHistory> Function(String before) read,
  ) async {
    var before = (await stream.modelOf(chatId)).turn.before;
    while (before != null) {
      final at = before;
      final page = await untilDone(read(at), 'the page before $at');
      if (page.items.any((item) => item.kind == ChatItemKind.decisionCard)) {
        return (page, at);
      }
      before = page.before;
    }
    throw StateError('no page holds the card');
  }

  /// What a model holds of its records and of the card of a decision in
  /// [items]: the decisions on its cards, the decisions it holds, and
  /// whether its records are on their way.
  List<Object?> recordsOf(
    List<ChatItem> items,
    List<ChatDecision> decisions,
    List<ChatModelPart>? follows,
  ) => [
    [
      for (final item in items)
        if (item.kind == ChatItemKind.decisionCard) item.decisionId != null,
    ],
    decisions.length,
    follows?.contains(ChatModelPart.records),
  ];

  withServerpod(
    'A chat\'s model sent before its parts',
    (sessionBuilder, endpoints) {
      group(
        'Given a chat whose turn holds the card of its decision shell/p1 "Which way?", waiting on you, '
        'and a server whose streams\' reads of that decision wait while a gate is shut,',
        () {
          late HeldRecords held;
          var holding = false;
          int? heldId;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) =>
                  holding && !page && id == heldId,
            );
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: held.pace,
            );
            addTearDown(held.open);
            chat = await world.chatWith('app', drawn, last: 'Drawn.');
            await world.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
            heldId = (await world.world.rowsOf(chat)).single.id;
          });

          group(
            'when the desktop and the phone open their streams, '
            'and the gate opens once both models came,',
            () {
              late ModelStream desktop;
              late ModelStream phone;
              late ChatModel desktopModel;
              late ChatModel phoneModel;

              setUpAll(() async {
                holding = true;
                desktop = world.watch(view: viewOf('desktop'), app: 1);
                phone = world.watch(view: viewOf('phone'), app: 2);
                await untilDone(held.reached, 'a read of "Which way?"');
                desktopModel = await desktop.modelSentOf(chat.chatId);
                phoneModel = await phone.modelSentOf(chat.chatId);
                held.open();
                await desktop.modelOf(chat.chatId);
                await phone.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s model holds the card of shell/p1 and no record, its records on their way.',
                () {
                  expect(
                    recordsOf(
                      desktopModel.turn.items,
                      desktopModel.decisions,
                      desktopModel.follows,
                    ),
                    [
                      [true],
                      0,
                      true,
                    ],
                  );
                },
              );

              test(
                'then the phone\'s model holds the card of shell/p1 and no record, its records on their way.',
                () {
                  expect(
                    recordsOf(
                      phoneModel.turn.items,
                      phoneModel.decisions,
                      phoneModel.follows,
                    ),
                    [
                      [true],
                      0,
                      true,
                    ],
                  );
                },
              );

              test(
                'then the desktop\'s stream tells "Which way?" after its model, then that its records came.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ),
                    ['Which way? waiting', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which way?" after its model, then that its records came.',
                () {
                  expect(
                    toldAfter(
                      phone,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ),
                    ['Which way? waiting', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat with its plan "Planned" in its state, its map kept in a folder, '
        'and a server whose reads of its kept map and of its state wait while their gates are shut,',
        () {
          late HeldFiles maps;
          late HeldFolders states;
          var holding = false;
          String? mapFile;
          String? stateFolder;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            final kept = (await scratchFolder()).path;
            maps = HeldFiles((path) => holding && path == mapFile);
            states = HeldFolders(
              (path) =>
                  holding &&
                  stateFolder != null &&
                  path.startsWith('$stateFolder/'),
            );
            addTearDown(maps.open);
            addTearDown(states.open);
            world = await ModelWorld.start(
              sessionBuilder,
              maps: MapKeeper(directory: kept),
            );
            chat = await world.chatWith('app', drawn, last: 'Drawn.');
            await world.state.set(
              chat.token,
              'plan',
              title: 'Plan',
              markdown: 'Planned',
            );
            mapFile = '$kept/${chat.chatId}.json';
            stateFolder =
                '${world.world.directory}/state/'
                '${world.chats.agents.chat(chat.chatId)!.projectId}/${chat.chatId}';
          });

          group(
            'when the desktop and the phone open their streams, '
            'and the gates open once both models came,',
            () {
              late ModelStream desktop;
              late ModelStream phone;
              late ChatModel desktopModel;
              late ChatModel phoneModel;

              setUpAll(() async {
                holding = true;
                desktop = maps.run(
                  () => states.run(
                    () => world.watch(view: viewOf('desktop'), app: 1),
                  ),
                );
                phone = maps.run(
                  () => states.run(
                    () => world.watch(view: viewOf('phone'), app: 2),
                  ),
                );
                await untilDone(maps.reached, 'a read of the kept map');
                await untilDone(states.reached, 'a read of the state');
                desktopModel = await desktop.modelSentOf(chat.chatId);
                phoneModel = await phone.modelSentOf(chat.chatId);
                maps.open();
                states.open();
                await desktop.modelOf(chat.chatId);
                await phone.modelOf(chat.chatId);
              });

              /// What [model] holds of its map and its state, and which of
              /// them are on their way.
              List<Object?> partsOf(ChatModel model) => [
                model.map.stretches.length,
                model.state.blocks.length,
                [
                  for (final part in model.follows!)
                    if (part == ChatModelPart.map ||
                        part == ChatModelPart.state)
                      part,
                ],
              ];

              /// A map's event, as the stretch it's from and whether it
              /// holds any.
              String? mapLine(ChatModelEvent event) => switch (event.map) {
                final map? =>
                  'from ${map.first}, '
                      '${map.stretches.isEmpty ? 'empty' : 'stretches'}',
                null => null,
              };

              test(
                'then the desktop\'s model holds no map and no state, both on their way.',
                () {
                  expect(partsOf(desktopModel), [
                    0,
                    0,
                    [ChatModelPart.map, ChatModelPart.state],
                  ]);
                },
              );

              test(
                'then the phone\'s model holds no map and no state, both on their way.',
                () {
                  expect(partsOf(phoneModel), [
                    0,
                    0,
                    [ChatModelPart.map, ChatModelPart.state],
                  ]);
                },
              );

              test(
                'then the desktop\'s stream tells its map whole after its model, then that it came.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      chat.chatId,
                      ChatModelPart.map,
                      mapLine,
                    ),
                    ['from 0, stretches', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells its map whole after its model, then that it came.',
                () {
                  expect(
                    toldAfter(phone, chat.chatId, ChatModelPart.map, mapLine),
                    ['from 0, stretches', 'came'],
                  );
                },
              );

              test(
                'then the desktop\'s stream tells its state whole, with its plan, after its model, then that it came.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      chat.chatId,
                      ChatModelPart.state,
                      stateLine,
                    ),
                    ['snapshot Plan', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells its state whole, with its plan, after its model, then that it came.',
                () {
                  expect(
                    toldAfter(
                      phone,
                      chat.chatId,
                      ChatModelPart.state,
                      stateLine,
                    ),
                    ['snapshot Plan', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat whose turn holds the cards of its decisions shell/p1 "Which way?" and shell/p2 "Which size?", both waiting on you, '
        'and a server whose streams\' reads of shell/p1 wait while a gate is shut,',
        () {
          late HeldRecords held;
          var holding = false;
          int? heldId;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) =>
                  holding && !page && id == heldId,
            );
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: held.pace,
            );
            addTearDown(held.open);
            chat = await world.chatWith('app', drawn, last: 'Drawn.');
            await world.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
            heldId = (await world.world.rowsOf(chat)).single.id;
            await world.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichSize,
            );
          });

          group(
            'when the desktop and the phone open their streams, '
            'and the gate opens once both told "Which size?",',
            () {
              late ModelStream desktop;
              late ModelStream phone;

              /// What [stream] told of the chat's decisions after its
              /// model, and where its records came.
              List<String> decisionsTold(ModelStream stream) => toldAfter(
                stream,
                chat.chatId,
                ChatModelPart.records,
                decisionLine,
              );

              setUpAll(() async {
                holding = true;
                desktop = world.watch(view: viewOf('desktop'), app: 1);
                phone = world.watch(view: viewOf('phone'), app: 2);
                await untilDone(held.reached, 'a read of "Which way?"');
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) =>
                        decisionsTold(stream).contains('Which size? waiting'),
                    what: '"Which size?" told',
                  );
                }
                held.open();
                await desktop.modelOf(chat.chatId);
                await phone.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s stream tells "Which size?", then "Which way?", then that its records came.',
                () {
                  expect(
                    decisionsTold(desktop),
                    ['Which size? waiting', 'Which way? waiting', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which size?", then "Which way?", then that its records came.',
                () {
                  expect(
                    decisionsTold(phone),
                    ['Which size? waiting', 'Which way? waiting', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app", its turn holding the cards of its decisions shell/p1 "Which way?", linked to the commit "Speed the parser", and shell/p2 "Which size?", both waiting on you, '
        'and its server started again, its git waiting at "Speed the parser" while held, as the server reads the commits linked to its decisions as it starts (S527),',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            git = await NotingGit.make();
            addTearDown(git.open);
            final first = await ModelWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await first.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            for (final markdown in [whichWay, whichSize]) {
              await first.world.decisions.open(
                chat.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
              );
            }
            final speed = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await first.world.decisions.link(chat.token, 'shell/p1', [speed]);
            await first.close();
            await git.hold(speed);
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              git: git.path,
            );
          });

          group(
            'when the desktop and the phone open their streams, '
            'and git goes on once both told "Which size?",',
            () {
              late ModelStream desktop;
              late ModelStream phone;

              /// What [stream] told of the chat's decisions after its
              /// model, and where its records came.
              List<String> decisionsTold(ModelStream stream) => toldAfter(
                stream,
                chat.chatId,
                ChatModelPart.records,
                decisionLine,
              );

              setUpAll(() async {
                desktop = world.watch(view: viewOf('desktop'), app: 1);
                phone = world.watch(view: viewOf('phone'), app: 2);
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) =>
                        decisionsTold(stream).contains('Which size? waiting'),
                    what: '"Which size?" told',
                  );
                }
                await git.open();
                await desktop.modelOf(chat.chatId);
                await phone.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s stream tells "Which size?", then "Which way?", then that its records came.',
                () {
                  expect(
                    decisionsTold(desktop),
                    ['Which size? waiting', 'Which way? waiting', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which size?", then "Which way?", then that its records came.',
                () {
                  expect(
                    decisionsTold(phone),
                    ['Which size? waiting', 'Which way? waiting', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat with its plan "Planned" in its state, '
        'and a server whose reads of that state, and its streams\' of a decision shell/p1, each wait while a gate of their own is shut,',
        () {
          late HeldFolders states;
          late HeldRecords decisions;
          var holding = false;
          String? stateFolder;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            states = HeldFolders(
              (path) =>
                  holding &&
                  stateFolder != null &&
                  path.startsWith('$stateFolder/'),
            );
            // The chat's one decision, shell/p1, opened as the streams hold
            // the chat.
            decisions = HeldRecords(({required page, required id}) => !page);
            addTearDown(states.open);
            addTearDown(decisions.open);
            world = await ModelWorld.start(
              sessionBuilder,
              recordPace: decisions.pace,
            );
            chat = await world.chatWith('app', drawn, last: 'Drawn.');
            await world.state.set(
              chat.token,
              'plan',
              title: 'Plan',
              markdown: 'Planned',
            );
            final project = world.chats.agents.chat(chat.chatId)!.projectId;
            stateFolder =
                '${world.world.directory}/state/$project/${chat.chatId}';
          });

          group(
            'when the desktop and the phone open their streams, '
            'and the chat opens shell/p1 "Which way?" once both models came, '
            'and the state\'s gate opens while the decision\'s is shut, '
            'and the decision\'s once both told the state,',
            () {
              late ModelStream desktop;
              late ModelStream phone;

              /// What [stream] told of the chat's state and decisions after
              /// its model, and where its state came.
              List<String> told(ModelStream stream) => toldAfter(
                stream,
                chat.chatId,
                ChatModelPart.state,
                (event) => stateLine(event) ?? decisionLine(event),
              );

              setUpAll(() async {
                holding = true;
                desktop = states.run(
                  () => world.watch(view: viewOf('desktop'), app: 1),
                );
                phone = states.run(
                  () => world.watch(view: viewOf('phone'), app: 2),
                );
                await untilDone(states.reached, 'a read of the state');
                await desktop.modelSentOf(chat.chatId);
                await phone.modelSentOf(chat.chatId);
                await untilDone(
                  world.world.decisions.open(
                    chat.token,
                    topic: 'shell',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: whichWay,
                  ),
                  'shell/p1 opened',
                );
                await untilDone(decisions.reached, 'a read of "Which way?"');
                states.open();
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) => told(stream).contains('snapshot Plan'),
                    what: 'the state told',
                  );
                }
                decisions.open();
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) => told(stream).contains('Which way? waiting'),
                    what: '"Which way?" told',
                  );
                }
              });

              test(
                'then the desktop\'s stream tells its state whole, then that it came, then "Which way?".',
                () {
                  expect(
                    told(desktop),
                    ['snapshot Plan', 'came', 'Which way? waiting'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells its state whole, then that it came, then "Which way?".',
                () {
                  expect(
                    told(phone),
                    ['snapshot Plan', 'came', 'Which way? waiting'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat whose history above its turn holds the card of its decision shell/p1 "Which way?", settled on A, '
        'and its pages two items long, '
        'and a server whose streams\' reads of that decision wait while a gate is shut once the streams of the desktop and the phone, each a paired app, hold the chat,',
        () {
          late HeldRecords held;
          var holding = false;
          int? heldId;
          late ModelWorld world;
          late Teammate chat;
          late ModelStream desktop;
          late ModelStream phone;

          setUpAll(() async {
            var now = DateTime.utc(2026, 12, 17, 9, 2);
            held = HeldRecords(
              ({required page, required id}) =>
                  holding && !page && id == heldId,
            );
            world = await ModelWorld.start(
              sessionBuilder,
              now: () => now,
              pager: twoItemPages,
              recordPace: held.pace,
            );
            addTearDown(held.open);
            RuddrServices.chatModels = world.models;
            addTearDown(() => RuddrServices.chatModels = null);
            chat = await world.chatWith('app', drawn, last: 'Drawn.');
            await world.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
            now = DateTime.utc(2026, 12, 17, 9, 3);
            await world.world.decisions.settle(chat.token, 'shell/p1', ['A']);
            heldId = (await world.world.rowsOf(chat)).single.id;
            await threeMoreTurns(world, chat);
            desktop = ModelStream(
              endpoints.chats.watchModels(
                asOwner(sessionBuilder, app: 1),
                viewOf('desktop'),
              ),
            );
            phone = ModelStream(
              endpoints.chats.watchModels(
                asOwner(sessionBuilder, app: 2),
                viewOf('phone'),
              ),
            );
            await desktop.modelOf(chat.chatId);
            await phone.modelOf(chat.chatId);
            holding = true;
          });

          group(
            'when the desktop and the phone each read the history above the turn to the decision\'s card, '
            'and the gate opens once both pages came,',
            () {
              late ChatHistory desktopPage;
              late ChatHistory phonePage;
              late String cursor;

              /// The page of the chat's history before a cursor, as the paired
              /// app [app] reads it.
              Future<ChatHistory> Function(String before) readBy(int app) =>
                  (before) => endpoints.chat.history(
                    asOwner(sessionBuilder, app: app),
                    chat.chatId,
                    before,
                  );

              setUpAll(() async {
                (desktopPage, cursor) = await pageWithCard(
                  desktop,
                  chat.chatId,
                  readBy(1),
                );
                (phonePage, _) = await pageWithCard(
                  phone,
                  chat.chatId,
                  readBy(2),
                );
                held.open();
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) => toldAfter(
                      stream,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                      key: cursor,
                    ).contains('came for $cursor'),
                    what: 'the page\'s records',
                  );
                }
              });

              test(
                'then the desktop\'s page holds the card of shell/p1 and no record, its records on their way.',
                () {
                  expect(
                    recordsOf(
                      desktopPage.items,
                      desktopPage.decisions,
                      desktopPage.follows,
                    ),
                    [
                      [true],
                      0,
                      true,
                    ],
                  );
                },
              );

              test(
                'then the phone\'s page holds the card of shell/p1 and no record, its records on their way.',
                () {
                  expect(
                    recordsOf(
                      phonePage.items,
                      phonePage.decisions,
                      phonePage.follows,
                    ),
                    [
                      [true],
                      0,
                      true,
                    ],
                  );
                },
              );

              test(
                'then the desktop\'s stream tells "Which way?" once, then that the page read with its cursor has its records.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                      key: cursor,
                    ),
                    ['Which way? settled', 'came for $cursor'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which way?" once, then that the page read with its cursor has its records.',
                () {
                  expect(
                    toldAfter(
                      phone,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                      key: cursor,
                    ),
                    ['Which way? settled', 'came for $cursor'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app", whose history above its turn holds the card of its decision shell/p1 "Which way?", waiting on you and linked to the commit "Speed the parser", '
        'and its pages two items long, '
        'and its server started again, its git holding the read of the commits linked to its decisions, which the server reads as it starts (S527), '
        'and the desktop\'s and the phone\'s streams holding the chat,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late int decisionId;
          late ModelStream desktop;
          late ModelStream phone;

          setUpAll(() async {
            git = await NotingGit.make();
            addTearDown(git.open);
            final first = await ModelWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 12, 17, 9, 2),
              pager: twoItemPages,
            );
            final repository = await gitRepository(name: 'app');
            chat = await first.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            await first.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
            final speed = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await first.world.decisions.link(chat.token, 'shell/p1', [speed]);
            decisionId = (await first.world.rowsOf(chat)).single.id!;
            await threeMoreTurns(first, chat);
            await first.close();
            await git.hold(commitsRead);
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              now: () => DateTime.utc(2026, 12, 17, 9, 2),
              git: git.path,
              pager: twoItemPages,
            );
            desktop = world.watch(view: viewOf('desktop'), app: 1);
            phone = world.watch(view: viewOf('phone'), app: 2);
            await desktop.modelOf(chat.chatId);
            await phone.modelOf(chat.chatId);
          });

          group(
            'when the desktop and the phone each read the history above the turn to the decision\'s card, '
            'and shell/p1 is settled on B, so built, while git holds that read, which their reads of shell/p1 wait for, '
            'and git goes on once it is,',
            () {
              late String cursor;

              /// What [stream] told of the chat's decisions after its
              /// model, and where the records of the page read with
              /// [cursor] came.
              List<String> decisionsTold(ModelStream stream) => toldAfter(
                stream,
                chat.chatId,
                ChatModelPart.records,
                decisionLine,
                key: cursor,
              );

              setUpAll(() async {
                (_, cursor) = await pageWithCard(
                  desktop,
                  chat.chatId,
                  (at) => world.models.historyBefore(chat.chatId, at, app: 1),
                );
                await pageWithCard(
                  phone,
                  chat.chatId,
                  (at) => world.models.historyBefore(chat.chatId, at, app: 2),
                );
                await until(
                  () => world.logLines.contains(
                    'decision $decisionId waits for the read of it under way',
                  ),
                  what: 'both streams\' reads of "Which way?"',
                );
                await untilDone(
                  world.world.decisions.settle(chat.token, 'shell/p1', ['B']),
                  'shell/p1 settled',
                );
                await git.open();
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) => decisionsTold(stream).contains('came for $cursor'),
                    what: 'the page\'s records',
                  );
                }
              });

              test(
                'then the desktop\'s stream tells "Which way?" once, built, then that the page read with its cursor has its records.',
                () {
                  expect(
                    decisionsTold(desktop),
                    ['Which way? built', 'came for $cursor'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which way?" once, built, then that the page read with its cursor has its records.',
                () {
                  expect(
                    decisionsTold(phone),
                    ['Which way? built', 'came for $cursor'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat whose turn holds the card of its decision shell/p1 "Which way?", waiting on you, '
        'and a server whose looks at that decision\'s thread\'s file wait while a gate is shut,',
        () {
          late HeldFiles held;
          var holding = false;
          String? thread;
          late ModelWorld world;
          late Teammate chat;
          late int decisionId;

          setUpAll(() async {
            held = HeldFiles((path) => holding && path == thread);
            world = await held.run(() => ModelWorld.start(sessionBuilder));
            addTearDown(held.open);
            chat = await world.chatWith('app', drawn, last: 'Drawn.');
            await world.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
            final way = (await world.world.rowsOf(chat)).single;
            decisionId = way.id!;
            thread = '${world.world.directory}/${way.folder}/thread.jsonl';
          });

          group(
            'when shell/p1 is being settled on B, its settling waiting at its thread\'s file, '
            'and the desktop and the phone open their streams, whose reads of it wait for it, '
            'and the gate opens once both models came,',
            () {
              late ModelStream desktop;
              late ModelStream phone;

              setUpAll(() async {
                holding = true;
                final settling = held.run(
                  () => world.world.decisions.settle(
                    chat.token,
                    'shell/p1',
                    ['B'],
                  ),
                );
                await untilDone(held.reached, 'the settling at its thread');
                desktop = world.watch(view: viewOf('desktop'), app: 1);
                phone = world.watch(view: viewOf('phone'), app: 2);
                await desktop.modelSentOf(chat.chatId);
                await phone.modelSentOf(chat.chatId);
                // One stream's read of it is under way, the other's behind.
                await until(
                  () => world.logLines.contains(
                    'decision $decisionId waits for the read of it under way',
                  ),
                  what: 'both streams\' reads of "Which way?"',
                );
                held.open();
                await untilDone(settling, 'shell/p1 settled');
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) => toldAfter(
                      stream,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ).toSet().containsAll(['Which way? settled', 'came']),
                    what: 'shell/p1 settled and the records in',
                  );
                }
              });

              test(
                'then the desktop\'s stream tells "Which way?" once, settled, then that its records came.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ),
                    ['Which way? settled', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which way?" once, settled, then that its records came.',
                () {
                  expect(
                    toldAfter(
                      phone,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ),
                    ['Which way? settled', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app", its turn holding the card of its decision shell/p1 "Which way?", waiting on you and linked to the commit "Speed the parser", '
        'and its server started again, its git holding the read of the commits linked to its decisions, which the server reads as it starts (S527),',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late int decisionId;

          setUpAll(() async {
            git = await NotingGit.make();
            addTearDown(git.open);
            final first = await ModelWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await first.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            await first.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
            final speed = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await first.world.decisions.link(chat.token, 'shell/p1', [speed]);
            decisionId = (await first.world.rowsOf(chat)).single.id!;
            await first.close();
            await git.hold(commitsRead);
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              git: git.path,
            );
          });

          group(
            'when the desktop and the phone open their streams, '
            'and shell/p1 is settled on B, so built, while git holds that read, which their reads of shell/p1 wait for, '
            'and git goes on once it is,',
            () {
              late ModelStream desktop;
              late ModelStream phone;

              setUpAll(() async {
                desktop = world.watch(view: viewOf('desktop'), app: 1);
                phone = world.watch(view: viewOf('phone'), app: 2);
                await desktop.modelSentOf(chat.chatId);
                await phone.modelSentOf(chat.chatId);
                await until(
                  () => world.logLines.contains(
                    'decision $decisionId waits for the read of it under way',
                  ),
                  what: 'both streams\' reads of "Which way?"',
                );
                await untilDone(
                  world.world.decisions.settle(chat.token, 'shell/p1', ['B']),
                  'shell/p1 settled',
                );
                await git.open();
                await desktop.modelOf(chat.chatId);
                await phone.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s stream tells "Which way?" once, built, then that its records came.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ),
                    ['Which way? built', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which way?" once, built, then that its records came.',
                () {
                  expect(
                    toldAfter(
                      phone,
                      chat.chatId,
                      ChatModelPart.records,
                      decisionLine,
                    ),
                    ['Which way? built', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app", its turn holding the cards of the review of its work and of its decision shell/p1 "Which way?", waiting on you, '
        'and a server whose git waits while held,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            git = await NotingGit.make();
            world = await ModelWorld.start(sessionBuilder, git: git.path);
            final repository = await gitRepository(name: 'app');
            for (final (message, branch, at, text) in [
              (
                'chore: Lay the parser out',
                'main',
                '2026-12-17T08:00:00Z',
                'one',
              ),
              ('feat: Speed the parser', 'fast', '2026-12-17T08:30:00Z', 'two'),
            ]) {
              await commitChanges(
                repository,
                message,
                branch: branch,
                at: at,
                files: {'lib/parser.txt': text},
              );
            }
            chat = await world.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            await world.world.reviews.openForChat(chat.chatId);
            await world.world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
            );
          });

          group(
            'when the desktop and the phone open their streams, '
            'and git, which holds their reads of the review, goes on once both told "Which way?",',
            () {
              late ModelStream desktop;
              late ModelStream phone;

              /// What [stream] told of the chat's decision and review after
              /// its latest model, and where its records came.
              List<String> recordsTold(ModelStream stream) => toldAfter(
                stream,
                chat.chatId,
                ChatModelPart.records,
                (event) => event.page?.page.kind == PageKind.review
                    ? 'the review'
                    : decisionLine(event),
              );

              setUpAll(() async {
                // Every call of git from here waits, as its card's reads do.
                await git.hold(' ');
                final before = git.noted.length;
                desktop = world.watch(view: viewOf('desktop'), app: 1);
                phone = world.watch(view: viewOf('phone'), app: 2);
                await desktop.modelSentOf(chat.chatId);
                await phone.modelSentOf(chat.chatId);
                await until(
                  () => git.noted.length > before,
                  what: 'a read of the review held at git',
                );
                for (final stream in [desktop, phone]) {
                  await stream.until(
                    (_) => recordsTold(stream).contains('Which way? waiting'),
                    what: '"Which way?" told',
                  );
                }
                await git.open();
                await desktop.modelOf(chat.chatId);
                await phone.modelOf(chat.chatId);
              });

              test(
                'then the desktop\'s stream tells "Which way?", then the review, then that its records came.',
                () {
                  expect(
                    recordsTold(desktop),
                    ['Which way? waiting', 'the review', 'came'],
                  );
                },
              );

              test(
                'then the phone\'s stream tells "Which way?", then the review, then that its records came.',
                () {
                  expect(
                    recordsTold(phone),
                    ['Which way? waiting', 'the review', 'came'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a member of a coordinator, whose record holds two turns of yours, '
        'and its page design opened after them and dropped, which its chat holds no more, '
        'then your message "Run the tests.", one call and its reply "Running.", '
        'and a server whose streams\' reads of that page wait while a gate is shut once the stream of the desktop, a paired app, holds the member,',
        () {
          late HeldRecords held;
          var holding = false;
          int? heldId;
          late ModelWorld world;
          late Teammate member;
          late ModelStream desktop;

          /// 09:00 on 17 December, [minute] minutes and [second] seconds on.
          DateTime at(int minute, int second) =>
              DateTime.utc(2026, 12, 17, 9, minute, second);

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) => holding && page && id == heldId,
            );
            final roles = await teamRoles();
            world = await ModelWorld.start(
              sessionBuilder,
              roles: roles,
              now: () => at(2, 45),
              pager: (adapter) => TranscriptPager(
                adapter: adapter,
                minItems: 2,
                window: 512,
                firstWindow: 512,
              ),
              recordPace: held.pace,
            );
            addTearDown(held.open);
            RuddrServices.chatModels = world.models;
            addTearDown(() => RuddrServices.chatModels = null);
            final coordinator = await world.world.coordinatorOf('app');
            member = await startIn(world.chats, coordinator, 'implementer');
            await world.world.recordFor(member, [
              claudePrompt('p1', 'Question 1.', at(1, 0)),
              claudeReply('r1', 'Answer 1.', at(1, 30), tokens: 1000),
              claudePrompt('p2', 'Question 2.', at(2, 0)),
              claudeReply('r2', 'Answer 2.', at(2, 30), tokens: 1000),
              claudePrompt('p3', 'Run the tests.', at(3, 0)),
              claudeToolUse('c3', 'Bash', {'command': 'make test'}, at(3, 10)),
              claudeOutput('o3', 'c3', 'ok', at(3, 20)),
              claudeReply('r3', 'Running.', at(3, 30), tokens: 1000),
            ], session: 'member-session');
            await until(
              () =>
                  world.chats.list.rowOf(member.chatId)?.latestMessage ==
                  'Running.',
              what: 'the member\'s row to read "Running."',
            );
            final folder = world.chats.agents.agentOf(member.chatId)!.cwd;
            await writeIn(folder, 'design.html', '<p>design</p>');
            await world.world.decisions.pages.open(
              member.token,
              file: '$folder/design.html',
              topic: 'design',
            );
            final design = (await world.world.pageRowsOf(member)).single;
            await world.world.decisions.pages.drop(
              member.token,
              topic: 'design',
            );
            heldId = design.id;
            desktop = ModelStream(
              endpoints.chats.watchModels(
                asOwner(sessionBuilder, app: 1),
                viewOf('desktop'),
              ),
            );
            await desktop.modelOf(member.chatId);
            holding = true;
          });

          group(
            'when the desktop reads the member\'s fill for the key its turn names, '
            'and the gate opens once the fill came,',
            () {
              late ChatHistory fill;
              late String key;

              /// A page's event, as its topic.
              String? pageLine(ChatModelEvent event) => event.page?.page.topic;

              setUpAll(() async {
                key = (await desktop.modelOf(member.chatId)).turn.fillKey!;
                fill = await untilDone(
                  endpoints.chat.fill(
                    asOwner(sessionBuilder, app: 1),
                    member.chatId,
                    key,
                  ),
                  'the member\'s fill',
                );
                held.open();
                await desktop.until(
                  (_) => toldAfter(
                    desktop,
                    member.chatId,
                    ChatModelPart.records,
                    pageLine,
                    key: key,
                  ).contains('came for $key'),
                  what: 'the fill\'s records',
                );
              });

              test(
                'then the fill holds the card of design and no record, its records on their way.',
                () {
                  expect(
                    [
                      [
                        for (final item in fill.items)
                          if (item.kind == ChatItemKind.pageCard)
                            item.pageId != null,
                      ],
                      fill.pages.length,
                      fill.follows?.contains(ChatModelPart.records),
                    ],
                    [
                      [true],
                      0,
                      true,
                    ],
                  );
                },
              );

              test(
                'then the desktop\'s stream tells design once, then that the fill read for that key has its records.',
                () {
                  expect(
                    toldAfter(
                      desktop,
                      member.chatId,
                      ChatModelPart.records,
                      pageLine,
                      key: key,
                    ),
                    ['design', 'came for $key'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?", waiting on you and linked to the commit "Speed the parser", has its card above eight turns of yours since, '
        'and its pages two items each, its streams\' reads of decisions waiting while a gate is shut, '
        'and the desktop\'s stream holding its model for a view 100 high, the card above its turn, '
        'and the server\'s warming done, then held before each chat it fills again,',
        () {
          late HeldRecords held;
          var holding = false;
          late ModelWorld world;
          late Teammate chat;
          late ModelStream desktop;
          late Completer<void> warmingHeld;

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) => holding && !page,
            );
            addTearDown(held.open);
            warmingHeld = Completer<void>()..complete();
            addTearDown(() {
              if (!warmingHeld.isCompleted) warmingHeld.complete();
            });
            world = await ModelWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 12, 17, 9, 2),
              recordPace: held.pace,
              pager: twoItemPages,
              warmingPace: () => warmingHeld.future,
            );
            final repository = await gitRepository(name: 'app');
            chat = await world.chatWith(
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
              markdown: whichWay,
            );
            final commit = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await world.world.decisions.link(chat.token, 'shell/p1', [commit]);
            await eightMoreTurns(world, chat);
            desktop = world.watch(view: viewOf('desktop'), app: 1);
            await world.wholeModelOf(desktop, chat.chatId);
            world.chats.warming.start();
            await untilDone(world.chats.warming.warmed, 'the warming done');
            warmingHeld = Completer<void>();
          });

          group(
            'when the streams\' reads of decisions wait at the gate, '
            'and the phone opens its stream for a view 720 high, '
            'and the warming goes on, filling the desktop\'s turn again to hold the card, '
            'and the gate opens once that turn came to the desktop,',
            () {
              late List<ChatModelEvent> fromTurn;

              setUpAll(() async {
                bool holdsCard(ChatModelEvent event) =>
                    event.turn?.items.any(
                      (item) => item.kind == ChatItemKind.decisionCard,
                    ) ??
                    false;
                final from = desktop.events.length;
                Iterable<ChatModelEvent> since() =>
                    toldSince(desktop, chat.chatId, from);
                holding = true;
                final phone = world.watch(
                  view: viewOf('phone').copyWith(height: 720),
                  app: 2,
                );
                await phone.modelSentOf(chat.chatId);
                warmingHeld.complete();
                await untilDone(
                  world.chats.warming.caughtUp,
                  'the warming caught up',
                );
                await untilDone(held.reached, 'a read of a decision held');
                await until(
                  () => since().any(holdsCard),
                  within: whileHeld,
                  what:
                      'the desktop\'s turn holding the card, its records held',
                );
                held.open();
                await desktop.until(
                  (_) =>
                      since().any((event) => decisionLine(event) != null) &&
                      recordsIn(since()),
                  what: 'the desktop\'s records in',
                );
                fromTurn = since()
                    .skipWhile((event) => !holdsCard(event))
                    .toList();
              });

              test(
                'then the desktop\'s turn holding the card names its records on their way.',
                () {
                  expect(fromTurn.first.follows, [ChatModelPart.records]);
                },
              );

              test(
                'then the desktop\'s stream tells "Which way?" after that turn, then that its records came.',
                () {
                  expect(decisionsThenCame(fromTurn), [
                    'Which way? waiting',
                    'came',
                  ]);
                },
              );
            },
          );
        },
      );
      group(
        'Given a chat in the git repository "app" whose decision shell/p1 "Which way?", waiting on you and linked to the commit "Speed the parser", has its card above eight turns of yours since, '
        'and its pages two items each, its streams\' reads of decisions waiting while a gate is shut, '
        'and the desktop\'s stream holding its model for a view 100 high, the card above its turn,',
        () {
          late HeldRecords held;
          var holding = false;
          late ModelWorld world;
          late Teammate chat;
          late ModelStream desktop;

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) => holding && !page,
            );
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 12, 17, 9, 2),
              recordPace: held.pace,
              pager: twoItemPages,
            );
            final repository = await gitRepository(name: 'app');
            chat = await world.chatWith(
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
              markdown: whichWay,
            );
            final commit = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await world.world.decisions.link(chat.token, 'shell/p1', [commit]);
            await eightMoreTurns(world, chat);
            desktop = world.watch(view: viewOf('desktop'), app: 1);
            await world.wholeModelOf(desktop, chat.chatId);
          });

          group(
            'when the streams\' reads of decisions wait at the gate, '
            'and its agent patches shell/p1\'s option B, '
            'and the gate opens once the patch\'s line came to the desktop,',
            () {
              late List<ChatModelEvent> fromLine;

              setUpAll(() async {
                bool holdsLine(ChatModelEvent event) =>
                    event.items?.any(
                      (item) => item.kind == ChatItemKind.decisionLine,
                    ) ??
                    false;
                final from = desktop.events.length;
                Iterable<ChatModelEvent> since() =>
                    toldSince(desktop, chat.chatId, from);
                holding = true;
                final patched = world.world.decisions.patch(
                  chat.token,
                  'shell/p1',
                  'B',
                  '## B. Right, by the river',
                );
                await untilDone(held.reached, 'a read of a decision held');
                await until(
                  () => since().any(holdsLine),
                  within: whileHeld,
                  what: 'the desktop\'s line of shell/p1, its records held',
                );
                held.open();
                await untilDone(patched, 'shell/p1 patched');
                await desktop.until(
                  (_) =>
                      since().any((event) => decisionLine(event) != null) &&
                      recordsIn(since()),
                  what: 'the desktop\'s records in',
                );
                fromLine = since()
                    .skipWhile((event) => !holdsLine(event))
                    .toList();
              });

              test(
                'then the desktop\'s items holding the line of shell/p1 name its records on their way.',
                () {
                  expect(fromLine.first.follows, [ChatModelPart.records]);
                },
              );

              test(
                'then the desktop\'s stream tells "Which way?" after those items, then that its records came.',
                () {
                  expect(decisionsThenCame(fromLine), [
                    'Which way? waiting',
                    'came',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given two chats in the git repository "app", the second\'s page design open with its question design/p1 "Which way?", waiting on you and linked to the commit "Speed the parser", '
        'and the streams\' reads of decisions waiting while a gate is shut, '
        'and the desktop\'s stream holding the first chat\'s model,',
        () {
          late HeldRecords held;
          var holding = false;
          late ModelWorld world;
          late String repository;
          late Teammate chat;
          late ModelStream desktop;

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) => holding && !page,
            );
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 12, 17, 9, 2),
              recordPace: held.pace,
            );
            repository = await gitRepository(name: 'app');
            chat = await world.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            final second = await world.world.coordinatorBeside(chat);
            await writeIn(repository, 'design/index.html', '<p>design</p>');
            await world.world.pages.open(
              second.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            await world.world.decisions.open(
              second.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
              pageOn: '#rules',
            );
            final commit = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await world.world.decisions.link(second.token, 'design/p1', [
              commit,
            ]);
            desktop = world.watch(view: viewOf('desktop'), app: 1);
            await world.wholeModelOf(desktop, chat.chatId);
          });

          group(
            'when the streams\' reads of decisions wait at the gate, '
            'and the first chat\'s agent opens design, which comes to its chat with its question, '
            'and the gate opens once design came to the desktop,',
            () {
              late List<ChatModelPart>? namedAtPage;
              late List<ChatModelEvent> fromPage;

              setUpAll(() async {
                bool isDesign(ChatModelEvent event) =>
                    event.page?.page.topic == 'design';
                final from = desktop.events.length;
                Iterable<ChatModelEvent> since() =>
                    toldSince(desktop, chat.chatId, from);
                holding = true;
                final opened = world.world.pages.open(
                  chat.token,
                  file: '$repository/design/index.html',
                  topic: 'design',
                );
                await untilDone(held.reached, 'a read of a decision held');
                await until(
                  () => since().any(isDesign),
                  within: whileHeld,
                  what: 'the desktop\'s design, its records held',
                );
                held.open();
                await untilDone(opened, 'design opened');
                await desktop.until(
                  (_) =>
                      since().any((event) => decisionLine(event) != null) &&
                      recordsIn(since()),
                  what: 'the desktop\'s records in',
                );
                final told = since().toList();
                final at = told.indexWhere(isDesign);
                // What the desktop heard on their way as design came: its
                // own `follows`, or that of the items holding its card.
                namedAtPage = told
                    .take(at + 1)
                    .where(
                      (event) =>
                          event.follows != null &&
                          event.before == null &&
                          event.fillKey == null,
                    )
                    .lastOrNull
                    ?.follows;
                fromPage = told.skip(at).toList();
              });

              test(
                'then the desktop\'s stream tells design while its records are on their way.',
                () {
                  expect(namedAtPage, [ChatModelPart.records]);
                },
              );

              test(
                'then the desktop\'s stream tells "Which way?" after design, then that its records came.',
                () {
                  expect(decisionsThenCame(fromPage), [
                    'Which way? waiting',
                    'came',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given two chats in the git repository "app", the first\'s page design taken by the second, its question design/p1 "Which way?" waiting on you and linked to the commit "Speed the parser", '
        'and eight turns of the first chat\'s since, its pages two items each, its streams\' reads of decisions waiting while a gate is shut, '
        'and the desktop\'s stream holding both chats\' models,',
        () {
          late HeldRecords held;
          var holding = false;
          late ModelWorld world;
          late String repository;
          late Teammate first;
          late ModelStream desktop;

          setUpAll(() async {
            held = HeldRecords(
              ({required page, required id}) => holding && !page,
            );
            addTearDown(held.open);
            world = await ModelWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 12, 17, 9, 2),
              recordPace: held.pace,
              pager: twoItemPages,
            );
            repository = await gitRepository(name: 'app');
            first = await world.chatWith(
              'app',
              drawn,
              last: 'Drawn.',
              repository: repository,
            );
            final second = await world.world.coordinatorBeside(first);
            await writeIn(repository, 'design/index.html', '<p>design</p>');
            await world.world.pages.open(
              first.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            await world.world.decisions.open(
              first.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: whichWay,
              pageOn: '#rules',
            );
            final commit = await commitIn(
              repository,
              'Speed the parser',
              branch: 'main',
            );
            await world.world.decisions.link(first.token, 'design/p1', [
              commit,
            ]);
            await world.world.pages.open(
              second.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            await eightMoreTurns(world, first);
            desktop = world.watch(view: viewOf('desktop'), app: 1);
            await world.wholeModelOf(desktop, first.chatId);
            await world.wholeModelOf(desktop, second.chatId);
          });

          group(
            'when the streams\' reads of decisions wait at the gate, '
            'and the desktop\'s app reads the first chat\'s history back to the page holding design\'s card, '
            'and the first chat\'s agent opens design again, taking it back, '
            'and the gate opens once design came to the desktop,',
            () {
              late List<ChatModelEvent> fromPage;

              setUpAll(() async {
                bool isDesign(ChatModelEvent event) =>
                    event.page?.page.topic == 'design' &&
                    event.page?.page.chatId == first.chatId;
                final from = desktop.events.length;
                Iterable<ChatModelEvent> since() =>
                    toldSince(desktop, first.chatId, from);
                holding = true;
                var before = (await desktop.modelOf(first.chatId)).turn.before;
                while (before != null) {
                  final page = await untilDone(
                    world.models.historyBefore(first.chatId, before, app: 1),
                    'the page before $before',
                  );
                  if (page.items.any((item) => item.pageId != null)) break;
                  before = page.before;
                }
                await untilDone(held.reached, 'a read of a decision held');
                final opened = world.world.pages.open(
                  first.token,
                  file: '$repository/design/index.html',
                  topic: 'design',
                );
                await until(
                  () => since().any(isDesign),
                  within: whileHeld,
                  what: 'the desktop\'s design, its records held',
                );
                held.open();
                await untilDone(opened, 'design opened');
                await desktop.until(
                  (_) =>
                      since().any((event) => decisionLine(event) != null) &&
                      recordsIn(since()),
                  what: 'the desktop\'s records in',
                );
                fromPage = since()
                    .skipWhile((event) => !isDesign(event))
                    .toList();
              });

              test(
                'then the desktop\'s stream tells "Which way?" after design, then that its records came.',
                () {
                  expect(decisionsThenCame(fromPage), [
                    'Which way? waiting',
                    'came',
                  ]);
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
