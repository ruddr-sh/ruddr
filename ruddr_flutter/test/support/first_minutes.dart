import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/server_address.dart' show LocalServer;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/first_minutes.dart';
import 'package:ruddr_flutter/src/shell/startup.dart'
    show foundAtStart, serverFoundAtStartProvider;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import 'app.dart' show deliver;
import 'machine.dart' show showDesktop;
import 'motion.dart' show motionLimit;

// A first start's minutes as the tests start and read them (A401;
// startup.md, *The first minutes*): the server's machine as it reads what
// this machine lacks, what Ruddr adds and the agents' logins, and the
// words the view and its line stand with.

/// What the server couldn't find of [what], a tool's name, an agent's
/// command when [agent] names its agent.
MachineGap gapOf(String what, {AgentKind? agent}) => MachineGap(
  what: what,
  words: "There's no $what on your login shell's PATH.",
  agent: agent,
);

/// The registry's agents as the tests name them.
const antigravity = AgentKind('antigravity');
const grok = AgentKind('grok');

/// hc's gap, as the server reads it of a machine without it.
final hcGap = gapOf(MachineGap.hc);

/// The machine as a first start's server reads it: what it [missing],
/// what it's [adding], the agents [signedOut], those not known to be in or
/// out, [signInUnread], the kinds of account they
/// sign in with, [signInWays], and the one [signingIn], whether hc's core
/// answers, as it does unless told, and why its start failed, [coreFailure].
Machine readingWith({
  List<MachineGap> missing = const [],
  MachineAdding? adding,
  List<AgentKind> signedOut = const [],
  List<AgentSignInUnread> signInUnread = const [],
  List<AgentSignInWay> signInWays = const [],
  AgentKind? signingIn,
  bool coreAnswers = true,
  String? wslDistro,
  String? coreFailure,
}) => Machine(
  coreAnswers: coreAnswers,
  wslDistro: wslDistro,
  coreFailure: coreFailure,
  missing: missing,
  adding: adding,
  signedOut: signedOut,
  signInUnread: signInUnread,
  signInWays: signInWays,
  signingIn: signingIn,
);

/// The kinds of account Grok Build signs in with, as the server names
/// them, in its order.
const grokWays = [
  AgentSignInWay(agent: grok, id: 'cursor', name: 'Cursor account'),
  AgentSignInWay(agent: grok, id: 'grok', name: 'Grok account'),
];

/// A server the registry's four agents run on, holding [chats], none
/// unless given, that lists them and reads its machine only once the test
/// has it answer ([answerWith]), as a first start's isn't up yet.
FakeBackend notAnsweringYet({List<Chat> chats = const []}) =>
    FakeBackend(chats: chats, described: FakeAgents.registry)
      ..holdsChats = true
      ..firstReading = Completer<void>().future;

/// The app's look for its server as the window started, which found none.
final noServerFound = serverFoundAtStartProvider.overrideWithValue(false);

/// The app's look for this computer's server as it starts, which ends as
/// [look] does (A614): made in the test's body, as one made in its setUp ends
/// in a time that no pump moves.
Override lookingUntil(Completer<Uri?> look) {
  final local = LocalServer(
    find: () => look.future,
    fallback: Uri.parse('http://localhost:8740/'),
  );
  unawaited(local.firstLook());
  return serverFoundAtStartProvider.overrideWith(
    (ref) => foundAtStart(ref, local),
  );
}

/// What a computer new to Ruddr keeps of the builds that run on it, in
/// memory, from one start of Ruddr's to the next: whether a server answered
/// there among it.
class NewComputer extends BuildsFile {
  NewComputer() : super(File('builds.json'));

  var kept = const KeptBuilds();

  @override
  Future<KeptBuilds> read() async => kept;

  @override
  Future<void> write(KeptBuilds kept) async => this.kept = kept;

  /// What the release 1.0.0 knows as it starts here.
  Future<KnownChanges> starts() => KnownChanges.load(
    build: 'b7',
    asset: () async => jsonEncode([
      {
        'file': '1.0.0',
        'unit': '',
        'type': 'feat',
        'text': 'Your agents, in one place.',
        'commit': null,
        'at': null,
        'only': null,
        'version': '1.0.0',
        'release': 'line',
      },
    ]),
    kept: this,
    now: DateTime(2026, 12, 24),
    platform: defaultTargetPlatform,
  );
}

/// Starts the window on [backend] at a desktop drawing's size, or
/// [window]'s: where no server of Ruddr's has answered yet, unless [later],
/// or as [computer] keeps, which this start writes to as well, with any other
/// [overrides].
Future<void> startFirst(
  WidgetTester tester,
  FakeBackend backend, {
  bool later = false,
  NewComputer? computer,
  Size? window,
  List<Override> overrides = const [],
}) async {
  final known = computer == null
      ? KnownChanges(awaitsServer: !later)
      : await computer.starts();
  await showDesktop(
    tester,
    backend,
    window: window,
    overrides: [
      changesAtStartProvider.overrideWithValue(known),
      if (computer != null) buildsFileProvider.overrideWithValue(computer),
      ...overrides,
    ],
  );
}

/// The server answers: it lists its chats and reads its machine as
/// [machine], for the frames after to take both.
void answers(FakeBackend backend, Machine machine) {
  if (backend.holdsChats) backend.listChats();
  backend.machine = machine;
}

/// The server answers as [answers] has it, and the window takes it.
Future<void> answerWith(
  WidgetTester tester,
  FakeBackend backend,
  Machine machine,
) async {
  answers(backend, machine);
  await deliver(tester);
}

/// Lets what the backend or a click changed reach the view, and what that
/// starts run to its end: a stop's words cross-fading to the next, the line
/// filling, or a new chat opening in the view's place, a frame later.
Future<void> letItMove(WidgetTester tester) async {
  await deliver(tester);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The first minutes' view.
Finder get firstMinutes => find.byType(FirstMinutesView);

/// The first minutes' line.
Finder get firstLine => find.byType(FirstLine);

/// What the view says over its line, in order: its heading, its sentence,
/// then what it offers to press, a tile's name or a button's words.
List<String> firstSays(WidgetTester tester) => [
  for (final text
      in find
          .descendant(of: firstMinutes, matching: find.byType(Text))
          .evaluate())
    if (find
        .descendant(of: firstLine, matching: find.byWidget(text.widget))
        .evaluate()
        .isEmpty)
      switch (text.widget as Text) {
        Text(:final data?) => data,
        final rich => rich.textSpan!.toPlainText(),
      },
];

/// How the line stands: each stop's words, a done one's with its check,
/// " ✓", and the one it's at in ink, " ●".
List<String> lineStands(WidgetTester tester) {
  final ink = Palette.of(tester.element(firstLine)).ink;
  return [
    for (final text
        in find
            .descendant(of: firstLine, matching: find.byType(Text))
            .evaluate())
      [
        (text.widget as Text).data,
        if (find
            .descendant(
              of: find
                  .ancestor(
                    of: find.byWidget(text.widget),
                    matching: find.byType(Column),
                  )
                  .first,
              matching: find.byWidgetPredicate(
                (widget) => widget is Glyph && widget.data == Glyphs.check,
              ),
            )
            .evaluate()
            .isNotEmpty)
          ' ✓',
        if (DefaultTextStyle.of(text).style.color == ink) ' ●',
      ].join(),
  ];
}

/// How far each stop's dot stands from the line's track, its middle below
/// the track's, in the line's order.
List<double> dotsOffTrack(WidgetTester tester) {
  final track = tester
      .getCenter(
        find.descendant(of: firstLine, matching: find.byType(ClipRRect)),
      )
      .dy;
  final dots = find.descendant(
    of: firstLine,
    matching: find.byType(AnimatedContainer),
  );
  return [
    for (var index = 0; index < dots.evaluate().length; index++)
      tester.getCenter(dots.at(index)).dy - track,
  ];
}

/// The tile of [program], the agent the registry names so.
Finder tileOf(String program) => find.byWidgetPredicate(
  (widget) => widget is AgentTileView && widget.agent.program == program,
);

/// What [program]'s tile shows under its mark.
String tileSays(WidgetTester tester, String program) => tester
    .widget<Text>(
      find.descendant(of: tileOf(program), matching: find.byType(Text)),
    )
    .data!;

/// The view's button saying [words].
Finder firstButton(String words) =>
    find.descendant(of: firstMinutes, matching: find.text(words));
