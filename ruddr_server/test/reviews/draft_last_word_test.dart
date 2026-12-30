import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';
import 'support/work_events.dart';

/// A draft for GitHub is a word of whoever wrote it last (A717): its agent's
/// draft in a note's thread, one GitHub began too, waits on you, in its
/// project's Work and on its file, until you edit it, discard it or post it, whether you read its
/// thread or not; and one your Undo put back is as its thread stood before.
/// To a fake GitHub alone.
void main() {
  withServerpod('A draft\'s last word', (sessionBuilder, _) {
    group(
      'Given PR acme/rocket-sled#7\'s review opened and read by a device, and your note "Why 2?" on lib/sled.dart\'s line 2, where its agent drafted "Say why 2." for GitHub, unread,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.opened(pull.pageId);
          await pull.world.pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:2',
            element: '',
            address: pull.head,
            text: 'Why 2?',
          );
          await pull.world.pages.draft(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'Say why 2.',
          );
        });

        test(
          'when the app reads what waits on you, '
          'then the review does, and lib/sled.dart in it.',
          () async {
            expect(
              await _waitsNow(pull),
              (work: WorkWaits.answer, files: 'lib/sled.dart'),
            );
          },
        );

        test(
          'when you edit the draft, '
          'then nothing of the review waits on you.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why 2?');

            expect(await _waitsNow(pull), _nothing);
          },
        );

        test(
          'when you discard the draft, '
          'then nothing of the review waits on you.',
          () async {
            await pull.world.reviews.discardDraft(pull.pageId, 'n1');

            expect(await _waitsNow(pull), _nothing);
          },
        );

        test(
          'when you post the draft, '
          'then nothing of the review waits on you.',
          () async {
            final sheet = await pull.world.reviews.postSheet(pull.pageId);
            await pull.world.reviews.post(
              pull.pageId,
              ReviewVerdict.comment,
              '',
              sheet.stamp,
            );

            expect(await _waitsNow(pull), _nothing);
          },
        );

        test(
          'when you edit the draft, ask for it "Shorter.", and its agent drafts "Why 2?", '
          'then the review waits on you again, and lib/sled.dart in it.',
          () async {
            await pull.world.reviews.editDraft(
              pull.pageId,
              'n1',
              'Say why it is 2.',
            );
            await pull.world.reviews.askDraft(pull.pageId, 'n1', 'Shorter.');
            await pull.world.pages.draft(
              pull.first.token,
              '${PullOnGitHub.topic}/n1',
              'Why 2?',
            );

            expect(
              await _waitsNow(pull),
              (work: WorkWaits.answer, files: 'lib/sled.dart'),
            );
          },
        );

        test(
          'when you delete what you haven\'t posted there, and undo it, '
          'then the review waits on you as before, and the app is told the draft is its agent\'s word.',
          () async {
            await _deleteThenUndo(pull);

            expect(
              (waits: await _waitsNow(pull), last: await _lastDraft(pull)),
              (
                waits: (work: WorkWaits.answer, files: 'lib/sled.dart'),
                last: (text: 'Say why 2.', yours: null, yourWord: false),
              ),
            );
          },
        );

        test(
          'when you write "Not yet." under the draft, delete what you haven\'t posted there, and undo it, '
          'then the app is told the draft, its agent\'s, is your word, as the last one was.',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Not yet.');

            await _deleteThenUndo(pull);

            expect(
              await _lastDraft(pull),
              (text: 'Say why 2.', yours: null, yourWord: true),
            );
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review opened and read by a device, and rider\'s thread "Why 2?" on lib/sled.dart\'s line 2 on GitHub, where you asked for a draft first and its agent drafted "The hill needs it.", unread,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.opened(pull.pageId);
          await pull.world.reviews.noteOnGitHub(
            pull.pageId,
            101,
            '',
            draft: true,
          );
          await pull.world.pages.draft(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'The hill needs it.',
          );
        });

        test(
          'when the app reads what waits on you, '
          'then the review does, and lib/sled.dart in it.',
          () async {
            expect(
              await _waitsNow(pull),
              (work: WorkWaits.answer, files: 'lib/sled.dart'),
            );
          },
        );

        test(
          'when you edit the draft, '
          'then nothing of the review waits on you.',
          () async {
            await pull.world.reviews.editDraft(
              pull.pageId,
              'n1',
              'The hill is steep.',
            );

            expect(await _waitsNow(pull), _nothing);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Nothing of a review waiting on you ([_waitsNow]).
const _nothing = (work: null, files: '');

/// Why [pull]'s review waits on you, as its row of its project's Work says,
/// and which of its files do, as a device opening it reads them: in one
/// text, as two lists in records are never equal.
Future<({WorkWaits? work, String files})> _waitsNow(
  PullOnGitHub pull,
) async {
  final work = await followingWork(
    pull.world.reviews.work(pull.world.projectOf(pull.first)),
  );
  final key = 'pr:${pull.pageId}';
  await until(
    () => rowsHeld(work).containsKey(key),
    what: 'the review\'s row of Work',
  );
  final read = await untilDone(
    pull.world.reviews
        .get(pull.pageId)
        .firstWhere((event) => event.state != null),
    'the review\'s state',
  );
  return (
    work: rowsHeld(work)[key]!.waits,
    files: [
      for (final file in read.state!.files)
        if (file.group == ReviewGroup.waitingOnYou) file.key,
    ].join(', '),
  );
}

/// Deletes what [pull]'s review holds that you haven't posted, from its row
/// among them, then undoes it.
Future<void> _deleteThenUndo(PullOnGitHub pull) async {
  final reviews = pull.world.reviews;
  final kept = await untilDone(
    reviews
        .unposted(pull.world.projectOf(pull.first))
        .firstWhere((event) => event.rows?.isNotEmpty ?? false),
    'what you haven\'t posted',
  );
  final dropped = await reviews.dropUnposted(kept.rows!.single.key);
  await reviews.restoreUnposted(dropped);
}

/// The last draft of [pull]'s review's threads, as a device is told it.
Future<({String? text, bool? yours, bool? yourWord})> _lastDraft(
  PullOnGitHub pull,
) async {
  final page = await untilDone(
    pull.world.pages.get(pull.pageId).first,
    'the review\'s threads',
  );
  final draft = page.thread!.lastWhere(
    (entry) => entry.kind == PageEntryKind.draft,
  );
  return (text: draft.text, yours: draft.yours, yourWord: draft.yourWord);
}
