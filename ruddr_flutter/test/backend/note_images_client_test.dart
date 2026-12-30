import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show asRefused;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/images.dart';

// Your notes' images on a page and on its questions reach the server's
// endpoints whole (S191): through the backend, the app's API and the
// server's generated client, to the calls the server's pages.write,
// pages.note, pages.edit, decisions.note and decisions.edit take them by
// (S84), as do decisions.answer and state.ask (S192). The server's own
// tests go on from there (ruddr_server/test/pages/page_note_images_test.dart
// and ruddr_server/test/state/state_question_images_test.dart).

/// The server's generated client, as the app's API calls it, taking each
/// call to an endpoint itself, in [taken]: its endpoint, its method and its
/// arguments, in order, each answered with [answer]; and each streaming
/// call, in [streamed], each a stream that tells nothing (A199). It keeps
/// the pictures put up apart, in [putUps], as a server from before S795,
/// which gets their bytes by a call, and refuses one with none. No call
/// leaves it.
final class RecordingClient extends wire.Client {
  RecordingClient(this.answer) : super('http://127.0.0.1:9/');

  final Object answer;

  final taken =
      <({String endpoint, String method, Map<String, dynamic> args})>[];

  final streamed =
      <({String endpoint, String method, Map<String, dynamic> args})>[];

  /// The pictures put up, each kept as `picture-1` and on, in order.
  final putUps = <wire.ChatImage>[];

  /// The images a call's [args] carry, each by its name and the bytes kept
  /// under the id it goes by; null for none.
  List<List<Object>>? imagesIn(Map<String, dynamic> args) =>
      switch (args['images'] as List<wire.ChatImage>?) {
        final images? => [
          for (final image in images)
            [
              image.name,
              Uint8List.sublistView(
                putUps[int.parse(image.id!.split('-').last) - 1].bytes,
              ),
            ],
        ],
        null => null,
      };

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    switch ((endpoint, method)) {
      case ('pictures', 'begin'):
        throw wire.ServerpodClientNotFound();
      case ('drafts', 'putUp'):
        final image = args['image'] as wire.ChatImage;
        if (image.bytes.lengthInBytes == 0) {
          throw asRefused(
            wire.AgentException(
              kind: wire.AgentErrorKind.invalid,
              message: "It isn't an image",
            ),
          );
        }
        putUps.add(image);
        return 'picture-${putUps.length}' as T;
    }
    taken.add((endpoint: endpoint, method: method, args: _given(args)));
    return answer as T;
  }

  @override
  dynamic callStreamingServerEndpoint<T, G>(
    String endpoint,
    String method,
    Map<String, dynamic> args,
    Map<String, Stream> streams, {
    bool authenticated = true,
  }) {
    streamed.add((endpoint: endpoint, method: method, args: _given(args)));
    final quiet = StreamController<G>();
    addTearDown(quiet.close);
    return quiet.stream;
  }

  /// What the app gave of a call's [args]. The generated client fills in a
  /// null for each one left out, so without this a parameter the server adds
  /// would fail tests of calls that don't give it.
  Map<String, dynamic> _given(Map<String, dynamic> args) => {
    for (final MapEntry(:key, :value) in args.entries) key: ?value,
  };
}

/// The backend over the server's generated client [client], its calls
/// recorded.
ServerBackend backendOver(RecordingClient client) {
  addTearDown(client.close);
  return ServerBackend(ClientApi(client), wait: (_) => Duration.zero);
}

void main() {
  final screen = searchScreen();

  group(
    'Given the server answering with your write in n1 on the decisions page, carrying a screenshot it keeps,',
    () {
      late RecordingClient client;

      setUp(
        () => client = RecordingClient(
          wire.PageEntry(
            id: 'n4',
            kind: wire.PageEntryKind.write,
            at: DateTime.utc(2026, 11, 6, 14, 31),
            note: 'n1',
            text: 'Like this [image 1]',
            images: ['20261106T143100.000Z-search-today.png'],
          ),
        ),
      );

      test(
        'when Like this and a screenshot are written in n1, '
        'then pages.write is called with your words in n1 and the screenshot, by its name and bytes.',
        () async {
          await backendOver(client).writeInPageNote(
            const PageId(1),
            'n1',
            'Like this [image 1]',
            images: [YourImage(name: 'search-today.png', bytes: screen)],
          );

          final [call] = client.taken;
          expect(
            (
              call.endpoint,
              call.method,
              call.args['pageId'],
              call.args['note'],
            ),
            ('pages', 'write', 1, 'n1'),
          );
          expect(call.args['text'], 'Like this [image 1]');
          expect(client.imagesIn(call.args), [
            ['search-today.png', screen],
          ]);
        },
      );

      test(
        'when Like this and a screenshot are written in n1, '
        'then its entry names the screenshot by the id the server keeps it by.',
        () async {
          final entry = await backendOver(client).writeInPageNote(
            const PageId(1),
            'n1',
            'Like this [image 1]',
            images: [YourImage(name: 'search-today.png', bytes: screen)],
          );

          expect(entry.images, ['20261106T143100.000Z-search-today.png']);
        },
      );

      test(
        'when Like this alone is written in n1, '
        'then pages.write is called with no images, as before them.',
        () async {
          await backendOver(
            client,
          ).writeInPageNote(const PageId(1), 'n1', 'Like this');

          final [call] = client.taken;
          expect(
            (call.args['text'], client.imagesIn(call.args)),
            ('Like this', null),
          );
        },
      );
    },
  );

  test(
    'Given the server answering with your note on the decisions page, '
    'when your note on the rule is sent with a screenshot, '
    'then pages.note is called with your words and the screenshot, by its name and bytes.',
    () async {
      final client = RecordingClient(
        wire.PageEntry(
          id: 'n3',
          kind: wire.PageEntryKind.note,
          at: DateTime.utc(2026, 11, 6, 14, 2),
        ),
      );

      await backendOver(client).noteOnPage(
        const PageId(1),
        version: 2,
        path: '#rules > li:nth-child(3)',
        text: "Try it opens that option in the App tab, at the bar's state.",
        address: '#d-card',
        words: 'Too hard? [image 1]',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );

      final [call] = client.taken;
      expect(
        (call.endpoint, call.method, call.args['text']),
        ('pages', 'note', 'Too hard? [image 1]'),
      );
      expect(client.imagesIn(call.args), [
        ['search-today.png', screen],
      ]);
    },
  );

  test(
    'Given the server answering with your edit of n5 on the decisions page, '
    'when n5 is edited to And when, as here: with a screenshot, '
    'then pages.edit is called with n5, your words and the screenshot, by its name and bytes.',
    () async {
      final client = RecordingClient(
        wire.PageEntry(
          kind: wire.PageEntryKind.edit,
          at: DateTime.utc(2026, 11, 6, 17, 48),
          edits: 'n5',
        ),
      );

      await backendOver(client).editPageNote(
        const PageId(1),
        'n5',
        'And when, as here: [image 1]',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );

      final [call] = client.taken;
      expect(
        (call.endpoint, call.method, call.args['note'], call.args['text']),
        ('pages', 'edit', 'n5', 'And when, as here: [image 1]'),
      );
      expect(client.imagesIn(call.args), [
        ['search-today.png', screen],
      ]);
    },
  );

  group(
    "Given the server answering with your note on P9's question, carrying a screenshot it keeps,",
    () {
      late RecordingClient client;

      setUp(
        () => client = RecordingClient(
          wire.DecisionEntry(
            id: 'n2',
            kind: wire.DecisionEntryKind.note,
            at: DateTime.utc(2026, 11, 6, 14, 24),
            pin: 'q',
            version: 1,
            text: 'The overlay, yes [image 1]',
            images: ['20261106T142400.000Z-search-today.png'],
          ),
        ),
      );

      test(
        "when your note on P9's question is sent from the page with a screenshot, "
        'then decisions.note is called with your words and the screenshot, by its name and bytes.',
        () async {
          await backendOver(client).noteDecision(
            const DecisionId(9),
            version: 1,
            pin: 'q',
            text: 'The overlay, yes [image 1]',
            path: '#rule-tryit',
            element: 'Try it',
            address: '#d-card',
            pageVersion: 2,
            images: [YourImage(name: 'search-today.png', bytes: screen)],
          );

          final [call] = client.taken;
          expect(
            (call.endpoint, call.method, call.args['decisionId']),
            ('decisions', 'note', 9),
          );
          expect(call.args['text'], 'The overlay, yes [image 1]');
          expect(client.imagesIn(call.args), [
            ['search-today.png', screen],
          ]);
        },
      );

      test(
        "when your note on P9's question is sent from the page with a screenshot, "
        'then its entry names the screenshot by the id the server keeps it by.',
        () async {
          final entry = await backendOver(client).noteDecision(
            const DecisionId(9),
            version: 1,
            pin: 'q',
            text: 'The overlay, yes [image 1]',
            images: [YourImage(name: 'search-today.png', bytes: screen)],
          );

          expect(entry.images, ['20261106T142400.000Z-search-today.png']);
        },
      );
    },
  );

  test(
    "Given the server answering with your edit of P9's n2, "
    'when n2 is edited to Like this? with a screenshot, '
    'then decisions.edit is called with n2, your words and the screenshot, by its name and bytes.',
    () async {
      final client = RecordingClient(
        wire.DecisionEntry(
          kind: wire.DecisionEntryKind.edit,
          at: DateTime.utc(2026, 11, 6, 17, 48),
          edits: 'n2',
        ),
      );

      await backendOver(client).editDecisionNote(
        const DecisionId(9),
        'n2',
        'Like this? [image 1]',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );

      final [call] = client.taken;
      expect(
        (call.endpoint, call.method, call.args['note'], call.args['text']),
        ('decisions', 'edit', 'n2', 'Like this? [image 1]'),
      );
      expect(client.imagesIn(call.args), [
        ['search-today.png', screen],
      ]);
    },
  );

  test(
    'Given the server answering with your answer of A on P8, '
    'when your answer of A is given with Expand is enough. and a screenshot, '
    'then decisions.answer is called with A, your words and the screenshot, by its name and bytes.',
    () async {
      final client = RecordingClient(
        wire.DecisionEntry(
          id: 'n2',
          kind: wire.DecisionEntryKind.answer,
          at: DateTime.utc(2026, 11, 6, 14, 31),
          version: 1,
          options: ['A'],
          text: 'Expand is enough. [image 1]',
          images: ['20261106T143100.000Z-search-today.png'],
        ),
      );

      await backendOver(client).answerDecision(
        const DecisionId(8),
        version: 1,
        options: const ['A'],
        note: 'Expand is enough. [image 1]',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );

      final [call] = client.taken;
      expect(
        (
          call.endpoint,
          call.method,
          call.args['decisionId'],
          call.args['note'],
        ),
        ('decisions', 'answer', 8, 'Expand is enough. [image 1]'),
      );
      expect(call.args['options'], ['A']);
      expect(client.imagesIn(call.args), [
        ['search-today.png', screen],
      ]);
    },
  );

  group(
    "Given the server answering with your question on Round 2's s24, carrying a screenshot it keeps,",
    () {
      late RecordingClient client;

      setUp(
        () => client = RecordingClient(
          wire.StateEntry(
            id: 'q1',
            kind: wire.StateEntryKind.question,
            text: 'Why round 3? [image 1]',
            images: ['20261106T172000.000Z-search-today.png'],
            at: DateTime.utc(2026, 11, 6, 17, 20),
          ),
        ),
      );

      test(
        'when Why round 3? is asked on s24 with a screenshot, '
        'then state.ask is called with s24, your words and the screenshot, by its name and bytes.',
        () async {
          await backendOver(client).askState(
            const ChatId(80),
            's24',
            'Why round 3? [image 1]',
            images: [YourImage(name: 'search-today.png', bytes: screen)],
          );

          final [call] = client.taken;
          expect(
            (
              call.endpoint,
              call.method,
              call.args['chatId'],
              call.args['block'],
              call.args['text'],
            ),
            ('state', 'ask', 80, 's24', 'Why round 3? [image 1]'),
          );
          expect(client.imagesIn(call.args), [
            ['search-today.png', screen],
          ]);
        },
      );

      test(
        'when Why round 3? is asked on s24 with a screenshot, '
        'then its entry names the screenshot by the id the server keeps it by.',
        () async {
          final entry = await backendOver(client).askState(
            const ChatId(80),
            's24',
            'Why round 3? [image 1]',
            images: [YourImage(name: 'search-today.png', bytes: screen)],
          );

          expect(entry.images, ['20261106T172000.000Z-search-today.png']);
        },
      );

      test('when Why round 3? alone is asked on s24, '
          'then state.ask is called with no images, as before them.', () async {
        await backendOver(
          client,
        ).askState(const ChatId(80), 's24', 'Why round 3?');

        final [call] = client.taken;
        expect(
          (call.args['text'], client.imagesIn(call.args)),
          ('Why round 3?', null),
        );
      });
    },
  );
}
