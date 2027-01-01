import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_api.dart' show ClientApi;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThreadId;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/picture.dart'
    show InChat, InGitHubWords;
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;

import '../support/local_servers.dart';

// What the server refuses says why, whatever was asked of it (A684): each call
// and each stream, through the app's own client over the loopback, gives the
// app the server's own reason, and whether a second try may help.

/// The app on a server that refuses the call at [path] with [refusal].
Future<({ServerBackend backend, ClientApi api})> _refusing(
  String path,
  wire.AgentException refusal,
) async {
  final server = await fakeRuddr(0, calls: {path: (_) => refusal});
  final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
  addTearDown(api.close);
  return (backend: ServerBackend(api), api: api);
}

/// The server's words for a chat it has no more.
final _gone = wire.AgentException(
  kind: wire.AgentErrorKind.notFound,
  message: 'no chat 2',
  says: 'This chat is no longer there.',
);

/// Its words for what git couldn't read now.
final _unread = wire.AgentException(
  kind: wire.AgentErrorKind.unavailable,
  message: 'lib/a.dart can\'t be read',
  says: 'lib/a.dart couldn\'t be read. Try again.',
);

/// A refusal that says [reason], which a second try may change where it
/// [passes].
Matcher _refused(String reason, {required bool passes}) => throwsA(
  isA<Refused>()
      .having((refused) => refused.reason, 'reason', reason)
      .having((refused) => refused.passes, 'passes', passes),
);

void main() {
  setUp(reachLoopback);

  test(
    'Given a call this app\'s backend knows nothing of, "quay.moor", which the server refuses as "No berth is free.", '
    'when the app asks it, '
    'then it fails with that reason.',
    () async {
      final (:api, backend: _) = await _refusing(
        '/quay/moor',
        wire.AgentException(
          kind: wire.AgentErrorKind.failed,
          message: 'full',
          says: 'No berth is free.',
        ),
      );

      final asked = api.client.callServerEndpoint<String>('quay', 'moor', {});

      await expectLater(asked, _refused('No berth is free.', passes: false));
    },
  );

  test('Given a server that has no chat 2 any more, '
      'when the app watches its terminals, '
      'then the watch fails with the server\'s reason.', () async {
    final server = await fakeRuddr(0, tells: {'terminals.watch': _gone});
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);

    final watched = ServerBackend(
      api,
    ).watchChatTerminals(const ChatId(2)).first;

    await expectLater(
      watched,
      _refused('This chat is no longer there.', passes: false),
    );
  });

  test('Given a server that has no chat 2 any more, '
      'when the app stages a message there, '
      'then it fails with the server\'s reason.', () async {
    final (:backend, api: _) = await _refusing('/chat/stage', _gone);

    final staged = backend.stage(
      const ChatId(2),
      'Both widths, please.',
      sendId: 'w1-9',
    );

    await expectLater(
      staged,
      _refused('This chat is no longer there.', passes: false),
    );
  });

  test('Given a server that has no chat 2 any more, '
      'when the app reads its links, '
      'then it fails with the server\'s reason.', () async {
    final (:backend, api: _) = await _refusing('/chat/links', _gone);

    final read = backend.links(const ChatId(2));

    await expectLater(
      read,
      _refused('This chat is no longer there.', passes: false),
    );
  });

  test('Given a server that has no chat 2 any more, '
      'when the app reads its older messages, '
      'then it fails with the server\'s reason.', () async {
    final (:backend, api: _) = await _refusing('/chat/history', _gone);

    final read = backend.history(const ChatId(2), 'older');

    await expectLater(
      read,
      _refused('This chat is no longer there.', passes: false),
    );
  });

  test('Given a server that keeps no picture quay any more, '
      'when the app reads it for chat 2, by the way of its own that its bytes come, '
      'then it fails with the server\'s reason.', () async {
    final (:api, backend: _) = await _refusing(
      '/pictureBytes/read',
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no picture quay',
        says: 'This picture is no longer there.',
      ),
    );

    final read = api.readPicture('quay', const InChat(ChatId(2)));

    await expectLater(
      read,
      _refused('This picture is no longer there.', passes: false),
    );
  });

  test(
    "Given a server that GitHub didn't send a picture of an issue's to, "
    'when the app reads it, '
    'then it fails with the server\'s reason, which trying again may change (A813).',
    () async {
      final (:api, backend: _) = await _refusing(
        '/pictureBytes/github',
        wire.AgentException(
          kind: wire.AgentErrorKind.failed,
          message: 'GitHub gave no picture: 502',
          says: "GitHub didn't send this picture.",
        ),
      );

      final read = api.readGitHubPicture(
        'https://github.com/user-attachments/assets/chart',
        InGitHubWords.at('https://github.com/harbor-dev/harbor/issues/6150')!,
      );

      await expectLater(
        read,
        _refused("GitHub didn't send this picture.", passes: true),
      );
    },
  );

  test('Given a server that has no thread 4 any more, '
      'when the app reads its older messages, '
      'then it fails with the server\'s reason.', () async {
    final (:backend, api: _) = await _refusing(
      '/threads/page',
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no thread 4',
        says: 'This thread is no longer there.',
      ),
    );

    final read = backend.threadPage(const ChatThreadId(4), before: 'older');

    await expectLater(
      read,
      _refused('This thread is no longer there.', passes: false),
    );
  });

  test(
    'Given a server whose roles\' folder can\'t be read now, '
    'when the app reads the roles, '
    'then it fails with the server\'s reason, and a second try may help.',
    () async {
      final (:backend, api: _) = await _refusing(
        '/roles/list',
        wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: 'roles not read',
          says: 'The roles couldn\'t be read. Try again.',
        ),
      );

      final read = backend.roles();

      await expectLater(
        read,
        _refused('The roles couldn\'t be read. Try again.', passes: true),
      );
    },
  );

  test(
    'Given a server whose team templates can\'t be read now, '
    'when the app reads the team templates, '
    'then it fails with the server\'s reason, and a second try may help.',
    () async {
      final (:backend, api: _) = await _refusing(
        '/roles/teams',
        wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: 'teams not read',
          says: 'The team templates couldn\'t be read. Try again.',
        ),
      );

      final read = backend.teams();

      await expectLater(
        read,
        _refused(
          'The team templates couldn\'t be read. Try again.',
          passes: true,
        ),
      );
    },
  );

  test(
    'Given a review whose lib/a.dart git can\'t read now, '
    'when the app asks where a word of it is defined, '
    'then it fails with the server\'s reason, and a second try may help.',
    () async {
      final (:backend, api: _) = await _refusing(
        '/reviews/definition',
        _unread,
      );

      final read = backend.reviewDefinition(
        const PageId(7),
        'lib/a.dart',
        CodeSide.head,
        3,
        4,
      );

      await expectLater(
        read,
        _refused('lib/a.dart couldn\'t be read. Try again.', passes: true),
      );
    },
  );

  test(
    'Given a review that holds no lib/a.dart any more, '
    'when the app asks where a word of it is defined, '
    'then it fails with the server\'s reason, which a second try can\'t change.',
    () async {
      final (:backend, api: _) = await _refusing(
        '/reviews/definition',
        wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'the review holds no file lib/a.dart',
          says: 'This review no longer has this file.',
        ),
      );

      final read = backend.reviewDefinition(
        const PageId(7),
        'lib/a.dart',
        CodeSide.head,
        3,
        4,
      );

      await expectLater(
        read,
        _refused('This review no longer has this file.', passes: false),
      );
    },
  );

  test(
    'Given a review whose lib/a.dart git can\'t read now, '
    'when the app reads its changes, '
    'then it fails with the server\'s reason, and a second try may help.',
    () async {
      final (:backend, api: _) = await _refusing('/reviews/changes', _unread);

      final read = backend.reviewChanges(const PageId(7), 'lib/a.dart');

      await expectLater(
        read,
        _refused('lib/a.dart couldn\'t be read. Try again.', passes: true),
      );
    },
  );
}
