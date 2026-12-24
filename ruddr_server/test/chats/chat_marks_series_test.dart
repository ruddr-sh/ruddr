import 'dart:math';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate, gitRepository;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/holding_app.dart';
import 'support/model_world.dart';

/// Whatever happened while an app was away, and whatever it heard before it
/// went, what it holds once it caught up is what an app that holds nothing
/// gets (S643; phone-open/p1, the owner, 2026-12-23: "With the current way,
/// we are sure that chats are always up-to-date"). The changes are drawn in
/// a series from a fixed seed, so a failure comes again, its wait naming
/// what was changed. The chats and their words are made up.
void main() {
  /// How many times the app goes away and comes back.
  const returns = 40;

  DateTime now() => DateTime.now().toUtc();

  withServerpod(
    'What an app holds after a series of changes',
    (sessionBuilder, _) {
      late ModelWorld world;
      late String repository;
      late Map<String, Teammate> chats;
      late int steps;

      /// Everything that happened to the chats, in order.
      late List<String> changes;

      /// The decisions opened, by their ids, each with its chat's name and
      /// its number, and those not settled yet.
      late Map<int, ({String chat, String id})> decisions;
      late Set<int> open;

      /// The pages open and the threads not resolved, by their chats.
      late List<({String chat, String topic})> pages;
      late List<int> threads;

      setUp(() async {
        steps = 0;
        changes = [];
        decisions = {};
        open = {};
        pages = [];
        threads = [];
        world = await ModelWorld.start(sessionBuilder);
        repository = await gitRepository(name: 'reef');
        chats = {};
        for (final name in ['atlas', 'harbor', 'tide']) {
          chats[name] = await world.chatWith(
            name,
            [
              claudePrompt('p0', 'Start $name.', now()),
              claudeReply('r0', 'Started.', now(), tokens: 1000),
            ],
            last: 'Started.',
            repository: name == 'atlas' ? repository : null,
          );
          await world.rests(chats[name]!);
        }
      });

      /// Makes one change [random] picks, in a chat it picks, and waits for
      /// the server to have it.
      Future<void> changeOne(Random random) async {
        final step = ++steps;
        final name = chats.keys.elementAt(random.nextInt(chats.length));
        final chat = chats[name]!;
        T? oneOf<T>(Iterable<T> all) =>
            all.isEmpty ? null : all.elementAt(random.nextInt(all.length));
        switch (random.nextInt(14)) {
          case 0 || 1 || 2:
            changes.add('$step: a turn in $name');
            final path = (await world.chats.transcripts.transcriptsOf(
              chat.chatId,
            )).last.path;
            await appendLines(path, [
              claudePrompt('p$step', 'Step $step.', now()),
              claudeReply('r$step', 'Done $step.', now(), tokens: 1000),
            ]);
            await until(
              () =>
                  world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                  'Done $step.',
              what: 'the row to read "Done $step."',
            );
          case 3:
            changes.add('$step: a decision opened in $name');
            await world.world.decisions.open(
              chat.token,
              topic: 'way$step',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Way $step?\n## A. Left {rec}\n## B. Right',
            );
            final row = (await world.world.rowsOf(
              chat,
            )).singleWhere((row) => row.topic == 'way$step');
            decisions[row.id!] = (chat: name, id: 'way$step/p1');
            open.add(row.id!);
          case 4:
            final id = oneOf(open);
            if (id == null) return;
            changes.add('$step: ${decisions[id]!.id} settled');
            await world.world.decisions.settle(
              chats[decisions[id]!.chat]!.token,
              decisions[id]!.id,
              ['A'],
            );
            open.remove(id);
          case 5:
            final id = oneOf(decisions.keys);
            if (id == null) return;
            changes.add('$step: ${decisions[id]!.id} seen');
            await world.world.decisions.seen(id, version: 1);
          case 6:
            final id = oneOf(open);
            if (id == null) return;
            changes.add('$step: a note on ${decisions[id]!.id}');
            await world.world.decisions.note(
              id,
              version: 1,
              pin: 'A',
              text: 'Note $step.',
            );
          case 7:
            changes.add('$step: a page opened in atlas');
            await writeIn(
              repository,
              'page$step/index.html',
              '<p>Page $step</p>',
            );
            await world.world.pages.open(
              chats['atlas']!.token,
              file: '$repository/page$step/index.html',
              topic: 'page$step',
            );
            pages.add((chat: 'atlas', topic: 'page$step'));
          case 8:
            final page = oneOf(pages);
            if (page == null) return;
            changes.add('$step: ${page.topic} dropped');
            await world.world.pages.drop(
              chats[page.chat]!.token,
              topic: page.topic,
            );
            pages.remove(page);
          case 9:
            changes.add('$step: the plan of $name');
            await world.state.set(
              chat.token,
              'plan',
              title: 'The plan',
              markdown: 'Plan $step',
            );
          case 10:
            changes.add('$step: a thread in $name');
            final thread = await world.threads.begin(
              chat.chatId,
              'Why $step?',
              topic: 'Thread $step',
            );
            threads.add(thread.id!);
          case 11:
            final thread = oneOf(threads);
            if (thread == null) return;
            changes.add('$step: thread $thread resolved');
            await world.threads.resolve(thread);
            threads.remove(thread);
          case 12:
            changes.add('$step: a draft in $name');
            await world.chats.agents.setDraft(chat.chatId, 'Draft $step');
          case 13:
            changes.add('$step: another device connects');
            final other = HoldingApp(
              view: ChatView(
                form: 'desktop',
                height: 100.0 * (1 + random.nextInt(4)),
                textWidth: 400,
                lineHeight: 10,
                glyphWidth: 10,
                bubbleExtra: 10,
                rowHeight: 10,
                cardHeight: 50,
              ),
            )..opens(world);
            await other.caughtUp();
        }
      }

      /// [app] holds what an app that opens for the first time gets, or this
      /// fails with what differs and what was changed till then.
      Future<void> holdsWhatIsThere(HoldingApp app) async {
        final anew = await app.heldAnew(world);
        expect(
          app.everything,
          anew,
          reason: 'after:\n${changes.join('\n')}',
        );
      }

      test(
        'Given an app that holds atlas, harbor and tide, '
        'when it goes away and comes back forty times, up to three changes made as it follows them and up to three while it\'s away each time, '
        'then each time, before it goes and once it\'s back, it holds what an app that opens for the first time gets, some chats as it held them and some whole.',
        () async {
          final random = Random(643);
          final app = HoldingApp()..opens(world);
          await app.caughtUp();
          var spared = 0;
          var whole = 0;
          for (var back = 1; back <= returns; back++) {
            changes.add('- followed, $back');
            for (var live = random.nextInt(4); live > 0; live--) {
              await changeOne(random);
            }
            await holdsWhatIsThere(app);
            await app.leaves();
            changes.add('- away');
            for (var away = random.nextInt(4); away > 0; away--) {
              await changeOne(random);
            }

            app.opens(world);
            await app.caughtUp();
            for (final event in app.told) {
              if (event.kind == ChatModelEventKind.held) spared++;
              if (event.kind == ChatModelEventKind.model) whole++;
            }
            await holdsWhatIsThere(app);
          }

          expect([spared, whole], everyElement(greaterThan(0)));
        },
        timeout: const Timeout(Duration(minutes: 5)),
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
