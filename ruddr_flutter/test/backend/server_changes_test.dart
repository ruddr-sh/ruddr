import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';

import '../support/fake_api.dart';
import 'note_images_client_test.dart' show RecordingClient, backendOver;

void main() {
  test('Given the server running 88be31a, with S86, a feat, and S88, a fix '
      'not committed yet, '
      'when the app asks what it runs, '
      'then it is 88be31a, with S86 new and S88 fixed, each the server\'s, '
      'in the server\'s order.', () async {
    final api = FakeApi()
      ..serverChanges = wire.ServerChanges(
        build: '88be31a',
        changes: [
          wire.ServerChange(
            file: '20261112192552-S88.md',
            unit: 'S88',
            type: 'fix',
            text:
                'Reads a message another session sends mid-turn as that '
                'session\'s, not yours.',
          ),
          wire.ServerChange(
            file: '20261112175104-S86.md',
            unit: 'S86',
            type: 'feat',
            text: 'Lets a check name its one answer.',
            commit: '36de3c8',
            at: DateTime.utc(2026, 11, 12, 21, 56),
          ),
        ],
      );

    final runs = await ServerBackend(api).serverChanges();

    expect(runs.build, '88be31a');
    expect(runs.changes, [
      const Change(
        file: '20261112192552-S88.md',
        kind: ChangeKind.fixed,
        text:
            'Reads a message another session sends mid-turn as that '
            'session\'s, not yours.',
        server: true,
      ),
      Change(
        file: '20261112175104-S86.md',
        kind: ChangeKind.added,
        text: 'Lets a check name its one answer.',
        commit: '36de3c8',
        at: DateTime.utc(2026, 11, 12, 21, 56),
        server: true,
      ),
    ]);
  });

  test('Given the server saying it runs 1.1.0-14 (S590), '
      'when the app asks what it runs, '
      'then its version is 1.1.0-14.', () async {
    final api = FakeApi()
      ..serverChanges = wire.ServerChanges(
        build: '88be31a',
        version: '1.1.0-14',
        changes: [],
      );

    final runs = await ServerBackend(api).serverChanges();

    expect(runs.version, '1.1.0-14');
  });

  test('Given the server saying S89\'s change shows on the phone alone (S593), '
      'when the app asks what it runs, '
      'then the change is the phone\'s alone.', () async {
    final api = FakeApi()
      ..serverChanges = wire.ServerChanges(
        build: '88be31a',
        changes: [
          wire.ServerChange(
            file: '20261112191803-S89.md',
            unit: 'S89',
            type: 'fix',
            text: 'Sends the phone each note once.',
            only: 'phone',
          ),
        ],
      );

    final runs = await ServerBackend(api).serverChanges();

    expect(
      [for (final change in runs.changes) change.only],
      [ChangeOnly.phone],
    );
  });

  test('Given a server from before it said where a change shows, with S89\'s, '
      'when the app asks what it runs, '
      'then the change shows everywhere.', () async {
    final api = FakeApi()
      ..serverChanges = wire.ServerChanges.fromJson({
        '__className__': 'ServerChanges',
        'build': '88be31a',
        'changes': [
          {
            '__className__': 'ServerChange',
            'file': '20261112191803-S89.md',
            'unit': 'S89',
            'type': 'fix',
            'text': 'Sends the phone each note once.',
          },
        ],
      });

    final runs = await ServerBackend(api).serverChanges();

    expect([for (final change in runs.changes) change.only], [null]);
  });

  test('Given a server from before it said its version, running 88be31a, '
      'when the app asks what it runs, '
      'then it is 88be31a, of no version.', () async {
    final api = FakeApi()
      ..serverChanges = wire.ServerChanges.fromJson({
        '__className__': 'ServerChanges',
        'build': '88be31a',
        'changes': <Object?>[],
      });

    final runs = await ServerBackend(api).serverChanges();

    expect((runs.build, runs.version), ('88be31a', null));
  });

  test(
    "Given the server's generated client, its calls recorded, answering with what the server runs, marked m1, "
    'when the app asks what it runs twice, '
    'then changes.list is called naming no mark, then m1.',
    () async {
      final client = RecordingClient(
        wire.ServerChanges(build: '88be31a', changes: [], mark: 'm1'),
      );
      final backend = backendOver(client);

      await backend.serverChanges();
      await backend.serverChanges();

      expect(
        [
          for (final call in client.taken)
            (call.endpoint, call.method, call.args['held']),
        ],
        [('changes', 'list', null), ('changes', 'list', 'm1')],
      );
    },
  );
}
