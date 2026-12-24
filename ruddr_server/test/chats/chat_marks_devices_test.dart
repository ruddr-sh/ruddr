import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/holding_app.dart';
import 'support/model_world.dart';

/// What an app holds as it comes back (S643) is its device's own: another
/// device's marks are none of its, a view that needs more history filled
/// brings the chat whole again, a connection lost halfway goes on from the
/// chats it brought, a map that only grew comes from where it grew, and an
/// app from before takes no mark. The chats and their words are made up.
void main() {
  /// Your message "Question n." and its reply "Answer n.", for n from
  /// [from] to [to], a minute apart from 09:00.
  List<String> turnsOfYours(int from, int to) => [
    for (var turn = from; turn <= to; turn++) ...[
      claudePrompt(
        'p$turn',
        'Question $turn.',
        DateTime.utc(2026, 12, 23, 9, turn),
      ),
      claudeReply(
        'r$turn',
        'Answer $turn.',
        DateTime.utc(2026, 12, 23, 9, turn, 30),
        tokens: 1000,
      ),
    ],
  ];

  /// A device of [form]'s largest view of a chat, [height] high, whose
  /// bubble of one line is 20 high.
  ChatView viewOf(String form, {required double height}) => ChatView(
    form: form,
    height: height,
    textWidth: 400,
    lineHeight: 10,
    glyphWidth: 10,
    bubbleExtra: 10,
    rowHeight: 10,
    cardHeight: 50,
  );

  /// Pages of two items, each read in windows of a line or so.
  TranscriptPager twoItemPages(TranscriptAdapter adapter) => TranscriptPager(
    adapter: adapter,
    minItems: 2,
    window: 400,
    firstWindow: 400,
  );

  /// Appends turns [from] to [to] ([turnsOfYours]) to [chat]'s record, and
  /// waits for its row to read the last.
  Future<void> goesOn(
    ModelWorld world,
    Teammate chat, {
    required int from,
    required int to,
  }) async {
    final path = (await world.chats.transcripts.transcriptsOf(
      chat.chatId,
    )).last.path;
    await appendLines(path, turnsOfYours(from, to));
    await until(
      () => world.chats.list.rowOf(chat.chatId)?.latestMessage == 'Answer $to.',
      what: 'the row to read "Answer $to."',
    );
  }

  withServerpod(
    'What an app holds as it comes back',
    (sessionBuilder, _) {
      group(
        'Given a phone and a desktop with different views, each gone away holding atlas,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp phone;
          late HoldingApp desktop;

          setUp(() async {
            world = await ModelWorld.start(sessionBuilder);
            atlas = await world.chatWith(
              'atlas',
              turnsOfYours(1, 20),
              last: 'Answer 20.',
            );
            phone = HoldingApp(view: viewOf('phone', height: 90));
            desktop = HoldingApp(view: viewOf('desktop', height: 100));
            // Each opened once before, so that both views fill the chat.
            for (final app in [desktop, phone, desktop, phone]) {
              app.opens(world);
              await app.caughtUp();
              await app.leaves();
            }
          });

          test(
            'when each comes back naming the other\'s marks, '
            'then atlas comes whole to both, every part of it.',
            () async {
              final (phones, desktops) = (
                {...phone.markOf},
                {...desktop.markOf},
              );

              phone.opens(world, naming: desktops);
              desktop.opens(world, naming: phones);
              await phone.caughtUp();
              await desktop.caughtUp();

              expect(
                [
                  for (final app in [phone, desktop])
                    [
                      app.answerFor(atlas.chatId).kind,
                      app.asHeldOf(atlas.chatId),
                    ],
                ],
                everyElement([ChatModelEventKind.model, <ChatModelPart>{}]),
              );
            },
          );

          test(
            'when each comes back naming its own, '
            'then atlas is as each holds it.',
            () async {
              phone.opens(world);
              desktop.opens(world);
              await phone.caughtUp();
              await desktop.caughtUp();

              expect(
                [
                  for (final app in [phone, desktop])
                    app.answerFor(atlas.chatId).kind,
                ],
                everyElement(ChatModelEventKind.held),
              );
            },
          );
        },
      );

      group(
        'Given a phone gone away holding atlas filled for its view, five bubbles high,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp phone;

          setUp(() async {
            world = await ModelWorld.start(
              sessionBuilder,
              pager: twoItemPages,
            );
            atlas = await world.chatWith(
              'atlas',
              turnsOfYours(1, 20),
              last: 'Answer 20.',
            );
            world.chats.warming.start();
            await world.chats.warming.warmed;
            phone = HoldingApp(view: viewOf('phone', height: 100));
            // Opened once before, as its first view fills the chat anew.
            for (var opening = 0; opening < 2; opening++) {
              phone.opens(world);
              await phone.caughtUp();
              await world.chats.warming.caughtUp;
              await phone.leaves();
            }
          });

          test(
            'when a desktop fifteen bubbles high connects meanwhile, and the phone comes back, '
            'then atlas comes whole, filled for the desktop.',
            () async {
              final before = phone.chats[atlas.chatId]!.turn.items.length;
              final desktop = world.watch(
                view: viewOf('desktop', height: 300),
              );
              await world.wholeModelOf(desktop, atlas.chatId);
              await world.chats.warming.caughtUp;

              phone.opens(world);
              await phone.caughtUp();

              expect(
                [
                  phone.answerFor(atlas.chatId).kind,
                  phone.chats[atlas.chatId]!.turn.items.length > before,
                ],
                [ChatModelEventKind.model, true],
              );
            },
          );
        },
      );

      group(
        'Given an app whose connection went once atlas came with its records, harbor still to come,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late Teammate harbor;
          late HoldingApp app;

          setUp(() async {
            final harborWaits = Completer<void>();
            var builds = 0;
            world = await ModelWorld.start(
              sessionBuilder,
              buildsAtOnce: 1,
              buildPace: () async {
                if (++builds == 2) {
                  await untilDone(harborWaits.future, 'the app to go away');
                }
              },
            );
            harbor = await world.chatWith(
              'harbor',
              turnsOfYours(1, 2),
              last: 'Answer 2.',
            );
            atlas = await world.chatWith(
              'atlas',
              turnsOfYours(1, 3),
              last: 'Answer 3.',
            );
            // Shown, so that atlas comes first, whatever other chats are there.
            await world.chats.list.seen(atlas.chatId, shows: true);
            app = HoldingApp()..opens(world);
            await app.until(
              () =>
                  app.onWayOf(atlas.chatId)?.difference({
                    ChatModelPart.map,
                  }).isEmpty ??
                  false,
              what: 'atlas to come but its map',
            );
            await app.leaves();
            harborWaits.complete();
          });

          test(
            'when it comes back, '
            'then atlas is as it holds it but its map, which comes, and harbor comes whole.',
            () async {
              app.opens(world);
              await app.caughtUp();

              expect(
                [
                  app.answerFor(atlas.chatId).kind,
                  app.asHeldOf(atlas.chatId),
                  app.kindsOf(atlas.chatId).contains(ChatModelEventKind.map),
                  app.answerFor(harbor.chatId).kind,
                ],
                [
                  ChatModelEventKind.held,
                  {ChatModelPart.state, ChatModelPart.threads},
                  true,
                  ChatModelEventKind.model,
                ],
              );
            },
          );
        },
      );

      group(
        'Given an app that went away holding atlas, its map of eight turns cut in several stretches,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp app;

          setUp(() async {
            world = await ModelWorld.start(
              sessionBuilder,
              pager: twoItemPages,
            );
            atlas = await world.chatWith(
              'atlas',
              turnsOfYours(1, 8),
              last: 'Answer 8.',
            );
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
          });

          test(
            'when four more turns come meanwhile, and it comes back, '
            'then its map comes from its newest stretch then on alone, and it holds it whole.',
            () async {
              final held = app.chats[atlas.chatId]!.map.stretches.length;
              await goesOn(world, atlas, from: 9, to: 12);

              app.opens(world);
              await app.caughtUp();

              final maps = [for (final event in app.told) ?event.map];
              final anew = await app.heldAnew(world);

              expect(held, greaterThan(2));
              expect([for (final map in maps) map.first], [held - 1]);
              expect(app.everything, anew);
            },
          );
        },
      );

      group(
        'Given an app gone away holding atlas, which it had scrolled up to the card of shell/p1 "Which way?", above its turn,',
        () {
          late ModelWorld world;
          late Teammate atlas;
          late HoldingApp app;

          setUp(() async {
            var now = DateTime.utc(2026, 12, 23, 9, 1, 45);
            world = await ModelWorld.start(
              sessionBuilder,
              now: () => now,
              pager: twoItemPages,
            );
            atlas = await world.chatWith(
              'atlas',
              turnsOfYours(1, 1),
              last: 'Answer 1.',
            );
            await world.world.decisions.open(
              atlas.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
            );
            now = DateTime.utc(2026, 12, 23, 9, 30);
            await goesOn(world, atlas, from: 2, to: 5);
            app = HoldingApp(app: 1)..opens(world);
            await app.caughtUp();
            String? before = app.chats[atlas.chatId]!.turn.before;
            while (before != null &&
                app.chats[atlas.chatId]!.decisions.isEmpty) {
              final cursor = before;
              final page = await world.models.historyBefore(
                atlas.chatId,
                cursor,
                app: 1,
              );
              if (page.follows!.isNotEmpty) {
                await app.until(
                  () => app.told.any((event) => event.before == cursor),
                  what: 'the page\'s records',
                );
              }
              before = page.before;
            }
            await app.leaves();
          });

          test(
            'when it comes back, '
            'then atlas comes whole, and holds shell/p1 no more, as its turn doesn\'t.',
            () async {
              final before = app.chats[atlas.chatId]!.decisions.length;

              app.opens(world);
              await app.caughtUp();

              expect(
                [
                  before,
                  app.answerFor(atlas.chatId).kind,
                  app.chats[atlas.chatId]!.decisions,
                ],
                [1, ChatModelEventKind.model, <ChatDecision>[]],
              );
            },
          );
        },
      );

      group('Given an app from before, which names nothing it holds,', () {
        late ModelWorld world;
        late Teammate atlas;
        late HoldingApp app;

        setUp(() async {
          world = await ModelWorld.start(sessionBuilder);
          atlas = await world.chatWith(
            'atlas',
            turnsOfYours(1, 2),
            last: 'Answer 2.',
          );
          app = HoldingApp(marks: false);
        });

        test(
          'when it opens, hears "Answer 3.", goes away and comes back, '
          'then it hears no mark and no word of what it holds, and atlas comes whole.',
          () async {
            app.opens(world);
            await app.caughtUp();
            await goesOn(world, atlas, from: 3, to: 3);
            await app.until(
              () =>
                  app.chats[atlas.chatId]!.turn.items.last.text == 'Answer 3.',
              what: 'the app to take "Answer 3."',
            );
            final first = [...app.told];
            await app.leaves();
            app.opens(world);
            await app.caughtUp();

            expect(
              [
                for (final event in [...first, ...app.told])
                  if (event.mark != null ||
                      event.asHeld != null ||
                      event.kind == ChatModelEventKind.held)
                    event.kind,
              ],
              isEmpty,
            );
            expect(app.answerFor(atlas.chatId).model, isNotNull);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
