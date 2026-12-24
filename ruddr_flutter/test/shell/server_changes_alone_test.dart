import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

/// A change of the server's shows where its entry says alone, as one of the
/// app's does (S593; changelog.md, *Each part knows its own*).
void main() {
  group(
    'Given the server running S86 for every system, S89 for the phone alone and S91 for the desktop alone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          serverRuns: const ServerChanges(
            build: 's1',
            changes: [
              Change(
                file: '20261112175104-S86.md',
                kind: ChangeKind.added,
                text: 'Lets a check name its one answer.',
                server: true,
              ),
              Change(
                file: '20261112191803-S89.md',
                kind: ChangeKind.fixed,
                text: 'Sends the phone each note once.',
                only: ChangeOnly.phone,
                server: true,
              ),
              Change(
                file: '20261112210000-S91.md',
                kind: ChangeKind.fixed,
                text: 'Opens the sign-in in your browser.',
                only: ChangeOnly.desktop,
                server: true,
              ),
            ],
          ),
        );
      });

      test('when the app on Windows hears what it runs, '
          'then its changes are S86 and S91.', () async {
        final changes = await heardOn(TargetPlatform.windows, backend);

        expect(changes, ['20261112175104-S86.md', '20261112210000-S91.md']);
      });

      test('when the app on the phone hears what it runs, '
          'then its changes are S86 and S89.', () async {
        final changes = await heardOn(TargetPlatform.android, backend);

        expect(changes, ['20261112175104-S86.md', '20261112191803-S89.md']);
      });
    },
  );
}

/// The files of the changes the app lists on [platform] once it heard what
/// [backend]'s server runs.
Future<List<String>> heardOn(
  TargetPlatform platform,
  FakeBackend backend,
) async {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  container.listen(changesProvider, (_, _) {});
  await pumpEventQueue();
  return [
    for (final change in container.read(changesProvider).entries) change.file,
  ];
}
