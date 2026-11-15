import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fixtures.dart';

// A colour tried on a project (A94; agents.md, *A project of your own*):
// its chats and the project drawn in it on this device, the chats' listing
// saying whether the server listed them all again as the backend's does.

/// Cyan's and orange's five shades, as a swatch tried gives them.
const cyan = ProjectPalette.of(Color(0xFF1C8DB5));
const orange = ProjectPalette.of(Color(0xFFE0773A));

/// A server that lists every chat again as the app first follows them, as
/// after it was reached.
class _ListedAgain extends FakeBackend {
  _ListedAgain() : super(chats: ChatState.chats, projects: Projects.all);

  @override
  Stream<List<Chat>> watchChats() =>
      Stream.value(ChatListing(ChatState.chats, resync: true));
}

/// The chats [container] shows, once the backend's first listing came.
Future<ProviderContainer> following(FakeBackend backend) async {
  final container = ProviderContainer(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  addTearDown(container.dispose);
  container
    ..listen(chatsProvider, (_, _) {})
    ..listen(projectsProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

void main() {
  group('Given the server listing every chat again, as the app reached it,', () {
    late ProviderContainer container;

    setUp(() async => container = await following(_ListedAgain()));

    test(
      'when cyan is tried on pebble_sync, '
      "then pebble_sync's chats are drawn in it, and the others as they were.",
      () {
        container
            .read(triedPaletteProvider.notifier)
            .tryOn(Projects.pebbleSync.id, cyan);

        expect(
          [
            for (final chat in container.read(chatsProvider).value!)
              '${chat.name}: ${chat.palette == cyan ? 'cyan' : 'its own'}',
          ],
          [
            'Retry fix: cyan',
            'Search: its own',
            'Design pages: its own',
            'Observações: its own',
            'Contagens: its own',
            'Triage: its own',
            'Cadernos: its own',
            'Home: its own',
          ],
        );
      },
    );

    test('when cyan is tried on pebble_sync, '
        'then the chats it draws say the server listed none again.', () {
      container
          .read(triedPaletteProvider.notifier)
          .tryOn(Projects.pebbleSync.id, cyan);

      final listed = container.read(chatsProvider).value;
      expect((listed as ChatListing).resync, isFalse);
    });

    test(
      'when cyan is tried on pebble_sync, and the try ends, '
      'then the chats say the server listed none again, Retry fix in its purple.',
      () {
        container.read(triedPaletteProvider.notifier)
          ..tryOn(Projects.pebbleSync.id, cyan)
          ..end(Projects.pebbleSync.id);

        final listed = container.read(chatsProvider).value!;
        expect(
          ((listed as ChatListing).resync, listed.first.palette),
          (false, ProjectPalette.purple),
        );
      },
    );

    test('when cyan is tried on pebble_sync, '
        'then the project is drawn in it, and the others as they were.', () {
      container
          .read(triedPaletteProvider.notifier)
          .tryOn(Projects.pebbleSync.id, cyan);

      expect(
        [
          for (final project in container.read(projectsProvider).value!)
            project.palette,
        ],
        [
          ProjectPalette.warm,
          ProjectPalette.green,
          ProjectPalette.teal,
          ProjectPalette.blue,
          cyan,
        ],
      );
    });
  });

  test('Given cyan tried on pebble_sync by one opening of its colour, '
      'when another opening tries orange there and the first ends its try, '
      'then orange stays tried.', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final first = Object();
    final again = Object();

    container.read(triedPaletteProvider.notifier)
      ..tryOn(Projects.pebbleSync.id, cyan, by: first)
      ..tryOn(Projects.pebbleSync.id, orange, by: again)
      ..end(Projects.pebbleSync.id, by: first);

    expect(container.read(triedPaletteProvider)?.palette, orange);
  });

  test('Given cyan tried on pebble_sync, '
      'when the app goes and the try ends after it, '
      'then ending it throws nothing.', () {
    final container = ProviderContainer();
    final tries = container.read(triedPaletteProvider.notifier)
      ..tryOn(Projects.pebbleSync.id, cyan);

    container.dispose();
    Object? thrown;
    try {
      tries.end(Projects.pebbleSync.id);
    } on Object catch (error) {
      thrown = error;
    }

    expect(thrown, isNull);
  });
}
