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

  /// A unit's file of several entries, which the page doesn't draw: L54's
  /// three, two new and one fixed, each its own line.
  static const l54 = '20261111153955-L54.md';
  static const ctrlClick = Change(
    file: l54,
    kind: ChangeKind.added,
    text: 'Starts a note on a page\'s element with Ctrl+click.',
  );
  static const lighterOutline = Change(
    file: l54,
    kind: ChangeKind.added,
    text: 'Draws a page\'s hover outline lighter.',
  );
  static const nestedOutline = Change(
    file: l54,
    kind: ChangeKind.fixed,
    text: 'Never outlines a change inside another.',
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

  /// A server unit's file of several entries, which the page doesn't draw:
  /// S69's two, as the server lists them, and as an app carries them that
  /// landed with them.
  static const s69 = '20261111152830-S69.md';
  static final callNamed = Change(
    file: s69,
    kind: ChangeKind.added,
    text: 'Names a finished job\'s call on its notice to the agent.',
    at: DateTime.utc(2026, 11, 11, 18, 28),
    server: true,
  );
  static final jobAnswers = Change(
    file: s69,
    kind: ChangeKind.added,
    text: 'Lets a job an agent left running in your turn answer you.',
    at: DateTime.utc(2026, 11, 11, 18, 28),
    server: true,
  );
  static final ownCallNamed = Change(
    file: s69,
    kind: ChangeKind.added,
    text: 'Names a finished job\'s call on its notice to the agent.',
    at: DateTime.utc(2026, 11, 11, 18, 28),
  );
  static final ownJobAnswers = Change(
    file: s69,
    kind: ChangeKind.added,
    text: 'Lets a job an agent left running in your turn answer you.',
    at: DateTime.utc(2026, 11, 11, 18, 28),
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

  /// The app as it starts after the Reopen that brought the running build,
  /// which brought L54's three entries too, on a device that heard the
  /// server before: What's new shows them with the rest it brought.
  static final afterReopenWithL54 = KnownChanges(
    build: running,
    own: [
      bold,
      moves,
      ctrlClick,
      lighterOutline,
      nestedOutline,
      ...own.skip(2),
    ],
    ran: [
      ...ran.take(2),
      RanBuild(
        build: running,
        firstRan: ran.last.firstRan,
        files: [...ran.last.files, l54],
      ),
    ],
    news: const [bold, moves, ctrlClick, lighterOutline, nestedOutline, wraps],
    heardServer: true,
  );

  /// The app as it starts again on the same build, the build before it
  /// having brought L54's three entries too: nothing to show.
  static final againWithL54Before = KnownChanges(
    build: running,
    own: [
      ...own.take(6),
      ctrlClick,
      lighterOutline,
      nestedOutline,
      ...own.skip(6),
    ],
    ran: [
      ran.first,
      RanBuild(
        build: before,
        firstRan: ran[1].firstRan,
        files: [...ran[1].files, l54],
      ),
      ran.last,
    ],
  );

  /// The app as it starts again on the same build: nothing to show.
  static final again = KnownChanges(build: running, own: own, ran: ran);

  /// [again], each build's changes in the version given for it ([first],
  /// [before] and [running]'s), null for pending (L282).
  static KnownChanges againIn({
    required String? first,
    required String? before,
    required String? running,
  }) {
    final versions = {
      for (final (build, version) in [
        (ran[0], first),
        (ran[1], before),
        (ran[2], running),
      ])
        for (final file in build.files) file: version,
    };
    return KnownChanges(
      build: PageChanges.running,
      own: [for (final change in own) inVersion(change, versions[change.file])],
      ran: ran,
    );
  }

  /// The app running the build before, while the running build is
  /// installed, which brings the chats moving to their place and a chat's
  /// name in bold (`#d-staged`).
  static final staged = KnownChanges(
    build: before,
    own: [
      for (final change in own)
        if (change != moves && change != bold) change,
    ],
    ran: ran.take(2).toList(),
  );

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

  /// What the server says it runs once it runs S69's two entries too.
  static final serverRunsS69 = ServerChanges(
    build: server,
    changes: [approve, takeBack, callNamed, jobAnswers],
  );

  /// The app as it starts again on the same build, once it heard what the
  /// server runs, S69's two entries among it: nothing to show.
  static final againHeardS69 = KnownChanges(
    build: running,
    own: own,
    ran: [
      ...ran.take(2),
      RanBuild(
        build: running,
        firstRan: ran.last.firstRan,
        files: [...ran.last.files, approve.file, takeBack.file, s69],
      ),
    ],
    heardServer: true,
  );

  /// The app as it starts again on the same build, which carries S69's two
  /// entries too, as one that landed with them: nothing to show.
  static final againHeardCarryingS69 = KnownChanges(
    build: running,
    own: [...own, ownCallNamed, ownJobAnswers],
    ran: [
      ...ran.take(2),
      RanBuild(
        build: running,
        firstRan: ran.last.firstRan,
        files: [...ran.last.files, approve.file, takeBack.file, s69],
      ),
    ],
    heardServer: true,
  );
}

/// A device that ran many builds, each of which brought changes of its own,
/// every word made up: Changes as long as the app's own grows (A194).
abstract final class LongChanges {
  /// The commit of the [n]th build the device ran, from 0.
  static String build(int n) =>
      '${n.toRadixString(16).padLeft(7, '0')}a1b2c3d4e5f60718293a4b5c6d7e8f9';

  /// The sentence of the [n]th change the [b]th build brought, from 0.
  static String text(int b, int n) =>
      'Change $n of build $b, which the long list draws in its turn.';

  /// The file of the [n]th change the [b]th build brought, from 0.
  static String file(int b, int n) =>
      '202611${(b % 28 + 1).toString().padLeft(2, '0')}'
      '${n.toString().padLeft(6, '0')}-A${9000 + b}.md';

  /// The app as it starts again on the last of [builds] builds the device
  /// ran, a day apart, each of which brought [each] changes, the build
  /// before's landing before it: nothing to show until Changes opens.
  static KnownChanges again({required int builds, required int each}) =>
      _ran(builds: builds, each: each, news: false);

  /// The app as it starts after the Reopen that brought the last of
  /// [builds] builds the device ran, as [again] has them: What's new shows
  /// what the last brought.
  static KnownChanges afterReopen({required int builds, required int each}) =>
      _ran(builds: builds, each: each, news: true);

  static KnownChanges _ran({
    required int builds,
    required int each,
    required bool news,
  }) {
    final last = builds - 1;
    return KnownChanges(
      build: build(last),
      news: [
        if (news)
          for (var n = 0; n < each; n++)
            Change(
              file: file(last, n),
              kind: ChangeKind.added,
              text: text(last, n),
            ),
      ],
      heardServer: news,
      own: [
        for (var b = builds - 1; b >= 0; b--)
          for (var n = 0; n < each; n++)
            Change(file: file(b, n), kind: ChangeKind.added, text: text(b, n)),
      ],
      ran: [
        for (var b = 0; b < builds; b++)
          RanBuild(
            build: build(b),
            firstRan: DateTime(2026, 9, 1).add(Duration(days: b)),
            files: [for (var n = 0; n < each; n++) file(b, n)],
          ),
      ],
    );
  }
}

/// [change] as the changelog's [version] holds it; pending for null.
Change inVersion(Change change, String? version) => Change(
  file: change.file,
  kind: change.kind,
  text: change.text,
  commit: change.commit,
  at: change.at,
  only: change.only,
  server: change.server,
  version: version,
);
