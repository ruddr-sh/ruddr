import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import '../hc/support/waits.dart';
import 'support/filling_disk.dart';
import 'support/subscriptions.dart';

/// Remove takes a subscription off the list first, then its login file: one
/// the disk refuses keeps both, and one cut in between leaves no login (S802).
void main() {
  final disk = FillingDisk();

  withServerpod(
    'A subscription removed as the disk fills',
    (builder, _) {
      setUp(disk.start);

      group('Given Codex\'s Second kept, its login file in a folder,', () {
        late Subscriptions subscriptions;
        late File login;
        late Future<void> Function() signsOut;

        setUp(() async {
          signsOut = () async {};
          subscriptions = await keptSubscriptions(
            builder,
            signOut: (_, _) => signsOut(),
          );
          login = File('${(await scratchFolder()).path}/second/auth.json');
          await login.create(recursive: true);
          await subscriptions.addLogin(AgentKind.codex, 'Second', login.path);
          // Room again before its rows are cleared.
          addTearDown(disk.hasRoom);
        });

        group('when it\'s removed on a full disk, which then has room,', () {
          late Object? refused;
          late List<String?> kept;

          setUp(() async {
            await disk.fills();
            refused = await subscriptions
                .remove(subscriptions.all.single.id!)
                .then<Object?>((_) => null, onError: (Object error) => error);
            await disk.hasRoom();
            kept = [
              for (final row in (await keptAgain(builder)).all) row.loginFile,
            ];
          });

          test('then it\'s refused, as the disk is full.', () {
            expect(
              refused,
              isA<AgentException>().having(
                (error) => error.message,
                'message',
                DiskWrites.refusal(full: true).message,
              ),
            );
          });

          test('then it\'s still listed, with its login.', () {
            expect((kept.single, login.existsSync()), (login.path, true));
          });
        });

        test(
          'when it\'s removed, and the disk fills before its login file goes, '
          'then neither is there once the server restarts with room.',
          () async {
            signsOut = disk.fills;
            await subscriptions.remove(subscriptions.all.single.id!);
            await disk.hasRoom();

            final after = await keptAgain(builder);

            expect((after.all.length, login.existsSync()), (0, false));
          },
        );

        test(
          'when it\'s removed, and the server stops before its login file goes, '
          'then the next start removes that file.',
          () async {
            final signingOut = Completer<void>();
            final finishSignOut = Completer<void>();
            signsOut = () {
              signingOut.complete();
              return finishSignOut.future;
            };
            final removing = subscriptions.remove(subscriptions.all.single.id!);
            final bool hasLoginAfterRestart;
            try {
              await untilDone(
                signingOut.future,
                'the subscription\'s sign-out',
              );
              await keptAgain(builder);
              hasLoginAfterRestart = login.existsSync();
            } finally {
              finishSignOut.complete();
              await removing;
            }

            expect(hasLoginAfterRestart, isFalse);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) => disk.under(database),
  );
}
