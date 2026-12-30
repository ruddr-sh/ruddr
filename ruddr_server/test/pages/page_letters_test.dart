import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/app_letters.dart';
import 'support/picture_colours.dart';

/// Where the kit loaded its letters before A633, at Google.
const _atGoogle =
    'https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600'
    '&family=JetBrains+Mono:wght@400;500&display=swap';

/// A page that loads its letters by [import], as the kit's base does, and
/// says how it drew: its ground is yellow once Geist's three weights and
/// JetBrains Mono's two came, each as a file it loaded, with nothing asked
/// outside the address that serves it, and blue otherwise.
String _pageOfLetters({required String import}) =>
    '''<!doctype html>
<title>Letters</title>
<style>
@import url("$import");
</style>
<script>
addEventListener('load', async () => {
  const came = await Promise.all([
    '400 15px Geist', '500 15px Geist', '600 15px Geist',
    '400 13px "JetBrains Mono"', '500 13px "JetBrains Mono"',
  ].map((font) => document.fonts.load(font)));
  const outside = performance.getEntriesByType('resource')
    .some((asked) => !asked.name.startsWith(location.origin));
  document.documentElement.style.background =
    came.every((faces) => faces.length > 0) && !outside ? 'yellow' : 'blue';
});
</script>
''';

/// The addresses outside Ruddr that [page] loads something by.
List<String> _outsideOf(String page) => [
  for (final load in RegExp(
    r'(?:src|href)="(https?:[^"]+)"|url\("(https?:[^"]+)"\)',
  ).allMatches(page))
    load[1] ?? load[2]!,
];

/// The app's letters in a page Ruddr draws (A633; pages.md, The kit), a
/// Markdown file's or one from the kit: from Ruddr itself, never from
/// Google, in the server's pictures of it too. An app from before that has
/// none of its own, and finds them where it always did.
void main() {
  withServerpod(
    'The letters of a page Ruddr draws',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given notes.md, and lands.html from page new, each opened as a page,',
        () {
          late DecisionWorld world;
          late int notes;
          late int lands;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'notes.md', '# Notes\n\nWords.\n');
            await world.pages.create(coordinator.token, topic: 'lands');
            for (final (file, topic) in [
              ('notes.md', 'notes'),
              ('.ruddr/pages/lands.html', 'lands'),
            ]) {
              await world.pages.open(
                coordinator.token,
                file: '$repository/$file',
                topic: topic,
              );
            }
            final rows = await world.pageRowsOf(coordinator);
            notes = rows.singleWhere((row) => row.topic == 'notes').id!;
            lands = rows.singleWhere((row) => row.topic == 'lands').id!;
          });

          /// What the endpoint gives an app of [page]'s [file].
          Future<String> read(int page, String file, {bool? hasLetters}) async {
            final bytes = await endpoints.pages.file(
              asOwner(sessionBuilder),
              page,
              1,
              file,
              hasLetters: hasLetters,
            );
            return utf8.decode(Uint8List.sublistView(bytes));
          }

          test(
            'when an app that has the letters asks for both and for the kit, '
            'then none of them loads anything from outside.',
            () async {
              final drawn = [
                await read(notes, 'notes.md.html', hasLetters: true),
                await read(lands, '.ruddr/pages/lands.html', hasLetters: true),
                await endpoints.pages.kit(
                  asOwner(sessionBuilder),
                  hasLetters: true,
                ),
              ];

              expect(
                [for (final page in drawn) _outsideOf(page)],
                [
                  isEmpty,
                  isEmpty,
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when an app from before A633 asks for both and for the kit, '
            'then each loads its letters from Google, as it always did.',
            () async {
              final drawn = [
                await read(notes, 'notes.md.html'),
                await read(lands, '.ruddr/pages/lands.html'),
                await endpoints.pages.kit(asOwner(sessionBuilder)),
              ];

              expect(
                [for (final page in drawn) _outsideOf(page)],
                [
                  [_atGoogle.replaceAll('&', '&amp;')],
                  [_atGoogle],
                  [_atGoogle],
                ],
              );
            },
          );
        },
      );

      group(
        "Given now.html, which loads its letters as the kit does, and before.html, as it did before A633, both opened as pages, pictured by this machine's Chromium,",
        () {
          late DecisionWorld world;
          late Map<String, int> pages;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              pictures: letteredPictures,
            );
            final repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(repository);
            for (final (topic, import) in [
              ('now', kitFonts),
              ('before', _atGoogle),
            ]) {
              await writeIn(
                repository,
                '$topic.html',
                _pageOfLetters(import: import),
              );
              await world.pages.open(
                coordinator.token,
                file: '$repository/$topic.html',
                topic: topic,
              );
            }
            pages = {
              for (final row in await world.pageRowsOf(coordinator))
                row.topic: row.id!,
            };
          });

          Future<String> groundIn(String topic) async => groundOf(
            bytesOf(
              (await world.pages.picture(pages[topic]!, 1, dark: false))!,
            ),
          );

          test(
            "when the app asks for now.html's picture, "
            "then it's drawn in the app's letters, nothing asked outside.",
            () async {
              expect(await groundIn('now'), 'yellow');
            },
          );

          test(
            "when the app asks for before.html's picture, "
            "then it's drawn in the app's letters too, nothing asked outside.",
            () async {
              expect(await groundIn('before'), 'yellow');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
