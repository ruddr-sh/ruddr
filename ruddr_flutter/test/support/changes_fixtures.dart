import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

import 'fixtures.dart';

/// The changes design page 13 draws, from this repository's own
/// changelog.d, and the builds a device ran them in.
abstract final class PageChanges {
  /// The running build's, which a Reopen brought (`.wn`'s first node).
  static const moves = Change(
    file: '20261112180501-L80.md',
    kind: ChangeKind.added,
    text:
        'Moves the chats to their place between Chats and Projects, '
        'instead of cross-fading the two lists.',
  );
  static const bold = Change(
    file: '20261112183318-L82.md',
    kind: ChangeKind.added,
    text: 'Draws a chat\'s name in bold while its row carries its dot.',
  );
  static const wraps = Change(
    file: '20261112172216-L79.md',
    kind: ChangeKind.fixed,
    text: 'Wraps a long inline code span with the words around it.',
  );

  /// The build before it's.
  static const age = Change(
    file: '20261112150002-L77.md',
    kind: ChangeKind.added,
    text:
        'Puts an entry\'s age after its words in the Needs you card, so Open '
        'page ends every row.',
  );
  static const crash = Change(
    file: '20261112151225-L76.md',
    kind: ChangeKind.fixed,
    text: 'Fixes the crash as the app quits or reopens.',
  );
  static const avatars = Change(
    file: '20261112143012-L74.md',
    kind: ChangeKind.fixed,
    text: 'Keeps the avatars moving when a page takes a click.',
  );

  /// The first build the device ran's.
  static const images = Change(
    file: '20261111180112-A59.md',
    kind: ChangeKind.added,
    text: 'Adds pasting or picking images into a message.',
  );
  static const working = Change(
    file: '20261111191545-L66.md',
    kind: ChangeKind.added,
    text:
        'Shows the working line alone above the composer, with its time and '
        'a stop.',
  );
  static const sharp = Change(
    file: '20261111201107-L65.md',
    kind: ChangeKind.fixed,
    text: 'Draws a page beside its threads sharp.',
  );

  /// The server's, which it runs at [server] and the device hears of as the
  /// app starts after the Reopen.
  static final approve = Change(
    file: '20261112175104-S86.md',
    kind: ChangeKind.added,
    text:
        'Lets a check ask for your go with Approve, where Done would mislead.',
    at: DateTime.utc(2026, 11, 12, 20, 51),
    server: true,
  );
  static final takeBack = Change(
    file: '20261112174303-S83.md',
    kind: ChangeKind.added,
    text: 'Lets an agent take back a page or a question it opened by mistake.',
    at: DateTime.utc(2026, 11, 12, 20, 43),
    server: true,
  );

  /// The build the server runs.
  static const server = '88be31aa1b2c3d4e5f60718293a4b5c6d7e8f904';

  /// What the server says it runs.
  static final serverRuns = ServerChanges(
    build: server,
    changes: [approve, takeBack],
  );

  /// The three builds, the newest first.
  static const running = '5ecfe92a1b2c3d4e5f60718293a4b5c6d7e8f901';
  static const before = 'be20b11a1b2c3d4e5f60718293a4b5c6d7e8f902';
  static const first = '7b0fc3ea1b2c3d4e5f60718293a4b5c6d7e8f903';

  /// The running build's entries, newest landing first, as its asset lists
  /// them: what it brought over the build before's, and theirs.
  static const own = [
    bold,
    moves,
    wraps,
    crash,
    age,
    avatars,
    sharp,
    working,
    images,
  ];

  /// The builds the device ran, as it kept them: the first at 20:26 the
  /// day before the page's drawing, the next at 12:45 on its day, and the
  /// running one at 14:20.
  static final ran = [
    RanBuild(
      build: first,
      firstRan: DateTime(2026, 11, 5, 20, 26),
      files: [
        for (final c in [sharp, working, images]) c.file,
      ],
    ),
    RanBuild(
      build: before,
      firstRan: DateTime(2026, 11, 6, 12, 45),
      files: [
        for (final c in [crash, age, avatars]) c.file,
      ],
    ),
    RanBuild(
      build: running,
      firstRan: ChatState.drawnAt.subtract(const Duration(minutes: 11)),
      files: [
        for (final c in [bold, moves, wraps]) c.file,
      ],
    ),
  ];

  /// The app as it starts after the Reopen that brought the running build,
  /// on a device that heard the server before: What's new shows what it
  /// brought, and what the server runs that the device hadn't heard of.
  static final afterReopen = KnownChanges(
    build: running,
    own: own,
    ran: ran,
    news: const [bold, moves, wraps],
    heardServer: true,
  );

  /// The app as it starts again on the same build: nothing to show.
  static final again = KnownChanges(build: running, own: own, ran: ran);

  /// The app as it starts again on the same build, on a device that heard
  /// the server before it ran what it runs now: What's new waits for it.
  static final againBeforeServer = KnownChanges(
    build: running,
    own: own,
    ran: ran,
    heardServer: true,
  );

  /// The app as it starts again on the same build, once it heard what the
  /// server runs: nothing to show.
  static final againHeard = KnownChanges(
    build: running,
    own: own,
    ran: [
      ...ran.take(2),
      RanBuild(
        build: running,
        firstRan: ran.last.firstRan,
        files: [...ran.last.files, approve.file, takeBack.file],
      ),
    ],
    heardServer: true,
  );
}
