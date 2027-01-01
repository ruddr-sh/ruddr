import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/picture_calls.dart';
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_client/words_on_github.dart';
import 'package:test/test.dart';

import '../chats/support/pictures_kept.dart';
import '../server_start_test.dart';
import '../support/github_stand_in.dart';
import 'support/drawn_words.dart';

/// A device's call for a picture in words on GitHub (S1037; SPEC §12.2), answered
/// by a server of its own that reads GitHub's stand-in.
void main() {
  group(
    'Given issue #7 on GitHub whose words hold a photo of 1600 by 1200, put up there, and a server signed in,',
    () {
      const words = GitHubWords.opening('harbor-dev/harbor', 7);
      const id = '5052e2fe-4bb2-4d9a-b7b2-1c1fa37b797d';
      const address = 'https://github.com/user-attachments/assets/$id';
      final photo = photoOf(1600, 1200);
      late StartedServer server;
      late PictureCalls device;

      setUpAll(() async {
        final gitHub = await GitHubStandIn.start();
        addTearDown(gitHub.close);
        await gitHub.put('/repos/harbor-dev/harbor/issues/7', {
          'number': 7,
          'body_html': drawnPicture(gitHub.putPicture('11-$id.jpg', photo)),
        });
        server = await StartedServer.start(
          environment: gitHub.environment,
          programs: {'gh': gitHub.gh},
        );
        addTearDown(server.stop);
        final client = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(await server.appToken);
        device = PictureCalls(() => client);
        addTearDown(() {
          device.close();
          client.close();
        });
      });

      group('when a device shows it where 420 by 420 fit,', () {
        late GitHubPictureRead shown;

        setUpAll(() async {
          shown = await device.readGitHub(
            words,
            address,
            width: 420,
            height: 420,
          );
        });

        test('then it comes at 420 by 315, whole inside them.', () {
          final image = img.decodeImage(shown.bytes)!;

          expect((image.width, image.height), (420, 315));
        });

        test(
          'then it says how large the whole one is, its key, and that it lasts.',
          () {
            expect(
              (shown.whole, shown.key, shown.lasts),
              ((width: 1600, height: 1200), pictureKey(photo), true),
            );
          },
        );

        test('then the server keeps it apart from the images you send.', () {
          expect(
            (
              filesUnder('${server.folder}/github-pictures').length,
              Directory(server.images).existsSync() &&
                  filesUnder(server.images).isNotEmpty,
            ),
            (1, false),
          );
        });
      });

      test(
        'when a device opens it whole, '
        'then it comes byte for byte.',
        () async {
          final whole = await device.readGitHub(words, address);

          expect(whole.bytes, photo);
        },
      );

      test(
        'when a device shows one those words don\'t hold, '
        'then it\'s refused as not found, in words fit for you.',
        () async {
          final refused = await device
              .readGitHub(words, 'https://example.com/tide.png')
              .then<Object>((read) => read, onError: (Object error) => error);

          expect(
            refused,
            isA<AgentException>()
                .having((it) => it.kind, 'kind', AgentErrorKind.notFound)
                .having(
                  (it) => it.says,
                  'says',
                  'This picture is no longer in these words.',
                ),
          );
        },
      );
    },
  );
}
