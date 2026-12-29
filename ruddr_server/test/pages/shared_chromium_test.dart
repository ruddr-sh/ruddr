import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/pages/page_shot.dart' show ShotFault;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import 'support/picture_colours.dart';
import 'support/shots.dart';

/// The one browser the pages' shots and pictures share (S810): what comes
/// together is drawn in it, up to three at once, each apart from the others,
/// what the app asks for first; it stops 20 s after the last, and one that
/// ends or hangs takes only its own with it.
void main() {
  group(
    'Given a page drawn blue in the light and yellow in the dark, and red once a cookie says it was open before,',
    () {
      late Shots shots;

      setUpAll(() async {
        shots = await Shots.of({
          'strip.html': strip(
            light: 'blue',
            dark: 'yellow',
            rest: '''<script>
  if (document.cookie.includes('opened')) document.querySelector('.box').style.background = 'red';
  document.cookie = 'opened=1; path=/';
</script>''',
          ),
        });
      });

      group(
        'when two agents shoot it at once, one light and one dark, and a third light after them,',
        () {
          late List<Uint8List> taken;
          late int browsers;

          setUpAll(() async {
            final both = await Future.wait([
              shots.shot('strip.html', dark: false),
              shots.shot('strip.html', dark: true),
            ]);
            taken = [...both, await shots.shot('strip.html', dark: false)];
            browsers = shots.browsers.length;
          });

          test(
            'then each shows its own theme, and none that another opened it.',
            () {
              expect(
                [for (final shot in taken) pngColourAt(shot, 100, 50)],
                ['blue', 'yellow', 'blue'],
              );
            },
          );

          test('then one browser drew them all.', () {
            expect(browsers, 1);
          });
        },
      );
    },
  );

  group(
    'Given a page with a state built and none named gone,',
    () {
      late Shots shots;

      setUpAll(() async {
        shots = await Shots.of({'strip.html': strip(light: 'blue')});
      });

      test(
        'when built, gone and built are shot at once, '
        'then gone is refused, and both others are taken.',
        () async {
          final came = await Future.wait([
            for (final state in ['built', 'gone', 'built'])
              shots
                  .shot('strip.html', address: 'strip-$state')
                  .then<Object>(
                    (shot) => pngColourAt(shot, 100, 50),
                    onError: (Object fault) => '$fault',
                  ),
          ]);

          expect(came, [
            'blue',
            'its section strip has no state gone: its states are built',
            'blue',
          ]);
        },
      );
    },
  );

  group(
    'Given a page whose script never ends beside one that draws blue, and 15 s for each,',
    () {
      late Shots shots;

      setUpAll(() async {
        shots = await Shots.of({
          'hangs.html': strip(rest: '<script>while (true) {}</script>'),
          'strip.html': strip(light: 'blue'),
        }, deadline: const Duration(seconds: 15));
      });

      group(
        'when both are shot at once, and the one that draws again after,',
        () {
          late List<Object> came;
          late List<int> hungIn;
          late List<String> hungProfile;
          late List<int> left;
          late List<String> leftProfiles;

          setUpAll(() async {
            final hangs = shots
                .shot('hangs.html')
                .then<Object>((_) => 'drawn', onError: (Object fault) => fault);
            final beside = pngColourAt(await shots.shot('strip.html'), 100, 50);
            hungIn = shots.browsers;
            hungProfile = shots.profiles;
            final hung = await hangs;
            final after = pngColourAt(await shots.shot('strip.html'), 100, 50);
            came = [beside, '${hung.runtimeType}', after];
            await until(
              () => !shots.profiles.contains(hungProfile.single),
              what: 'the browser it hung in to go',
            );
            left = shots.browsers;
            leftProfiles = shots.profiles;
          });

          test('then only the one that hangs runs out of its time.', () {
            expect(came, ['blue', 'TimeoutException', 'blue']);
          });

          test('then the browser it hung in is gone, its profile too.', () {
            expect(left, isNot(contains(hungIn.single)));
            expect(leftProfiles, isNot(contains(hungProfile.single)));
          });
        },
      );
    },
  );

  group(
    'Given a page shot, on a clock of the test\'s own,',
    () {
      late FakeClock clock;
      late Shots shots;

      setUp(() async {
        clock = FakeClock(DateTime.utc(2026, 12, 27, 6));
        shots = await Shots.of({
          'strip.html': strip(light: 'blue'),
        }, timer: clock.timer);
        await shots.shot('strip.html');
      });

      test(
        'when 19 s pass, another is shot, and 19 s pass again, '
        'then the same browser still runs.',
        () async {
          final first = shots.browsers;
          clock.moveTo(clock.now().add(const Duration(seconds: 19)));
          await shots.shot('strip.html');
          clock.moveTo(clock.now().add(const Duration(seconds: 19)));

          expect(first, hasLength(1));
          expect(shots.browsers, first);
        },
      );

      test(
        'when 20 s pass, '
        'then no browser runs, and none left its profile.',
        () async {
          clock.moveTo(clock.now().add(const Duration(seconds: 20)));
          await until(
            () => shots.profiles.isEmpty,
            what: 'the browser\'s profile to go',
          );

          expect(shots.browsers, isEmpty);
        },
      );
    },
  );

  group(
    'Given three shots being drawn, each waiting for an image of its page\'s, and four more waiting for their turn,',
    () {
      late Shots shots;
      late List<Future<Uint8List>> waiting;

      setUpAll(() async {
        String holding(String name) => strip(rest: '<img src="held:$name">');
        shots = await Shots.of({
          for (var i = 1; i <= 7; i++) '$i.html': holding('$i'),
          'v1/files/index.html': holding('picture'),
        });
        waiting = [for (var i = 1; i <= 7; i++) shots.shot('$i.html')];
        await until(
          () => shots.asked.length == 3,
          what: 'three shots to be drawn',
        );
      });

      test(
        'when the app asks for a version\'s picture, and the first shot is done, '
        'then the picture is drawn next.',
        () async {
          final picture = shots.pictures.of(
            '${shots.folder}/v1',
            'index.html',
            dark: false,
          );
          shots.letGo('1');
          await untilDone(waiting.first, 'the first shot');
          await until(
            () => shots.asked.length == 4,
            what: 'the next to be drawn',
          );
          final next = shots.asked.last;
          for (final name in ['picture', for (var i = 2; i <= 7; i++) '$i']) {
            shots.letGo(name);
          }
          await untilDone(
            Future.wait([picture, ...waiting]),
            'the picture and every shot',
          );

          expect(next, 'picture');
        },
      );
    },
  );

  group(
    'Given a shot and a version\'s picture being drawn in one browser, each waiting for an image of its page\'s,',
    () {
      late Shots shots;
      late Future<Object> shot;
      late Future<Uint8List?> picture;

      setUpAll(() async {
        shots = await Shots.of({
          'strip.html': strip(rest: '<img src="held:shot">'),
          'v1/files/index.html':
              '${pageIn(light: 'yellow', dark: 'black')}<img src="held:picture">',
        });
        shot = shots
            .shot('strip.html')
            .then<Object>((_) => 'drawn', onError: (Object fault) => fault);
        picture = shots.pictures.of(
          '${shots.folder}/v1',
          'index.html',
          dark: false,
        );
        await until(
          () => shots.asked.toSet().length == 2,
          what: 'both to be drawn',
        );
      });

      group('when the browser is killed, and the images are let go,', () {
        late Object said;
        late Uint8List? kept;

        setUpAll(() async {
          Process.killPid(shots.browsers.single, ProcessSignal.sigkill);
          said = await shot;
          shots
            ..letGo('shot')
            ..letGo('picture');
          kept = await picture;
        });

        test('then the shot says why, to be shot again.', () {
          expect(
            said,
            isA<ShotFault>().having(
              (fault) => fault.message,
              'message',
              'Chromium ended before it was drawn: shoot it again',
            ),
          );
        });

        test('then the picture is drawn in another browser.', () {
          expect(colourOf(kept!), 'yellow');
        });
      });
    },
  );
}
