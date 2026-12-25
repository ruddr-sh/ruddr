import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/shell/chat_area.dart'
    show ChatArea, NewChatProjectChip;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ProjectDecisions;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/reopen.dart' show ReopenButton;

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/chat_menu.dart';
import '../support/first_minutes.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/handed_view.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/semantics.dart';
import '../support/wait_faces.dart' show faceRead;

// Ruddr never opens on an empty chat area (L633; opens-on/p1 A). A new chat
// you never began opens again as any chat does, in the project it was in,
// however the last window ended: by you, a Reopen or a power cut. A computer
// with no chat yet opens on a new one, as its first start left it, after the
// first minutes and your running agents. Where the last chat is gone or
// archived, the window says what to do (L620). What you had written in the
// new chat comes back with its draft (A533).

/// What the window opened on in the chat's place: the project the new chat
/// there starts in, as its chip names it, or null with none; and the line
/// under Ruddr's face, empty with none.
typedef OpensOn = ({String? newChatIn, String says});

OpensOn opensOn(WidgetTester tester) => (
  newChatIn: tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(NewChatProjectChip),
          matching: find.byType(Text),
        ),
      )
      .firstOrNull
      ?.data,
  says: faceRead(tester, find.byType(ChatArea)).join(' '),
);

/// A server holding [chats] in atlas, harbor and tide, or [projects], every
/// agent signed in, with [folders] beside theirs on its machine, and with
/// agents of yours running outside Ruddr when [agentsRun].
FakeBackend serverWith(
  List<Chat> chats, {
  List<Project> projects = const [MadeUp.atlas, MadeUp.harbor, MadeUp.tide],
  Set<String> folders = const {},
  bool agentsRun = false,
}) => FakeBackend(
  chats: chats,
  projects: projects,
  folders: folders,
  found: agentsRun ? BringInPage.found : const [],
)..machine = readingWith();

/// A server with no chat yet, every agent signed in, that lists its projects,
/// tide among them, only once they [projectsCome].
class ProjectsLate extends FakeBackend {
  ProjectsLate() : super(projects: [MadeUp.atlas, MadeUp.tide], found: []) {
    machine = readingWith();
  }

  final projectsCome = Completer<void>();

  @override
  Stream<List<Project>> watchProjects() => Stream.fromFuture(
    projectsCome.future,
  ).asyncExpand((_) => super.watchProjects());
}

/// Clicks Reopen in the window running build b1, and gives what it hands the
/// next one.
Future<List<String>> clickReopen(
  WidgetTester tester,
  FakeInstall install,
) async {
  await tester.tap(find.byType(ReopenButton));
  await letPageSettle(tester);
  return install.starts.single;
}

/// A computer, where a first start goes on by itself: the tests' own
/// platform is a phone's, which never has one.
final linux = TargetPlatformVariant.only(TargetPlatform.linux);

void main() {
  readsSemantics();

  late FakeHandedView kept;
  late FakeInstall install;

  setUp(() {
    kept = FakeHandedView();
    install = FakeInstall(build: 'b2');
  });

  /// Starts Ruddr on [backend] as the last window left it, or as a Reopen
  /// handed it over in [args].
  Future<void> start(
    WidgetTester tester,
    FakeBackend backend, {
    List<String> args = const [],
  }) => startRuddr(
    tester,
    backend,
    kept: kept,
    args: args,
    overrides: runningBuild('b1', install: install),
  );

  group(
    "Given Map tiles in atlas the latest chat, and a new chat open that you never began, in harbor as you opened it from Docs pass,",
    () {
      late FakeBackend backend;

      setUp(() => backend = serverWith(MadeUp.chats));

      Future<void> standAtNewChat(WidgetTester tester) async {
        await start(tester, backend);
        await showChat(tester, MadeUp.docsPass.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
      }

      testWidgets('when Ruddr is closed and started again, '
          'then it opens on a new chat in harbor.', (tester) async {
        await standAtNewChat(tester);

        await closeRuddr(tester);
        await start(tester, backend);

        expect(opensOn(tester), (newChatIn: 'harbor', says: ''));
      });

      testWidgets('when Reopen is clicked and the app it starts comes up, '
          'then it opens on a new chat in harbor.', (tester) async {
        await standAtNewChat(tester);

        final args = await clickReopen(tester, install);
        await start(tester, backend, args: args);

        expect(opensOn(tester), (newChatIn: 'harbor', says: ''));
      });

      testWidgets(
        'when it rests, the power goes with no goodbye, and Ruddr is started again, '
        'then it opens on a new chat in harbor.',
        (tester) async {
          await standAtNewChat(tester);

          await letItRest(tester);
          await start(tester, backend);

          expect(opensOn(tester), (newChatIn: 'harbor', says: ''));
        },
      );

      testWidgets(
        'when Ruddr is closed, harbor deleted meanwhile with its chat, and Ruddr is started again, '
        "then it opens on a new chat in atlas, the latest chat's project.",
        (tester) async {
          await standAtNewChat(tester);

          await closeRuddr(tester);
          await start(
            tester,
            serverWith(
              [MadeUp.mapTiles, MadeUp.ship],
              projects: [MadeUp.atlas, MadeUp.tide],
            ),
          );

          expect(opensOn(tester), (newChatIn: 'atlas', says: ''));
        },
      );

      testWidgets(
        'when you click Ship 2.1, and Ruddr is closed and started again, '
        'then Ship 2.1 opens, with no new chat.',
        (tester) async {
          await standAtNewChat(tester);

          await showChat(tester, MadeUp.ship.id);
          await closeRuddr(tester);
          await start(tester, backend);

          expect(inChatArea('Ship 2.1'), findsOneWidget);
          expect(opensOn(tester), (newChatIn: null, says: ''));
        },
      );

      testWidgets(
        'when you send its first message, the power goes before its agent starts, and Ruddr is started again, '
        'then no new chat opens.',
        (tester) async {
          backend.launchesAfter = Completer<void>().future;
          await standAtNewChat(tester);

          await sendFromComposer(tester, 'Name the tides.');
          await letItRest(tester);
          await start(tester, backend);

          expect(opensOn(tester).newChatIn, isNull);
        },
      );

      testWidgets(
        'when Ruddr is closed and started again on a server still coming up, which answers 20 s later, '
        'then no frame says to choose a chat before the new chat opens.',
        (tester) async {
          await standAtNewChat(tester);
          await closeRuddr(tester);
          final late = SlowServer(
            chats: MadeUp.chats,
            projects: [MadeUp.atlas, MadeUp.harbor, MadeUp.tide],
          );
          await start(tester, late);
          await tester.pump(const Duration(seconds: 20));
          final before = opensOn(tester);

          late.comesUp();
          final said = await eachFrame(
            tester,
            motionLimit,
            () => opensOn(tester).says,
          );

          expect(before, (newChatIn: null, says: ''));
          expect(said.join(), '');
          expect(opensOn(tester).newChatIn, 'harbor');
        },
      );
    },
  );

  testWidgets(
    'Given Docs pass alone in the list, and a new chat open that you never began, in tide as Projects showed it, '
    'when Ruddr is closed and started again, '
    'then it opens on a new chat in tide.',
    (tester) async {
      final backend = serverWith([MadeUp.docsPass]);
      await start(tester, backend);
      await showProject(tester, MadeUp.tide.id);
      await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
      await tester.pump(motionLimit);

      await closeRuddr(tester);
      await start(tester, backend);

      expect(opensOn(tester), (newChatIn: 'tide', says: ''));
    },
    variant: linux,
  );

  testWidgets(
    'Given chats in the list, and a new chat left open in a folder of no project of yours, '
    'when Ruddr starts and you send its first message, '
    'then its agent starts in that folder.',
    (tester) async {
      final backend = serverWith(MadeUp.chats, folders: {'~/code/quay'});
      await start(
        tester,
        backend,
        args: ['--new-chat', '--new-chat-folder=~/code/quay'],
      );

      await sendFromComposer(tester, 'Name the tides.');
      await tester.pump();

      expect(backend.launched.single.$2, '~/code/quay');
    },
    variant: linux,
  );

  group('Given no chat yet, and no agent of yours running,', () {
    late FakeBackend backend;

    setUp(() => backend = serverWith([]));

    testWidgets('when Ruddr starts with nothing kept of a window before, '
        'then it opens on a new chat in No project.', (tester) async {
      await start(tester, backend);

      expect(opensOn(tester), (newChatIn: 'No project', says: ''));
    }, variant: linux);

    testWidgets(
      'when a new chat is opened in tide, and Ruddr is closed and started again, '
      'then it opens on a new chat in tide.',
      (tester) async {
        await start(tester, backend);
        await showProject(tester, MadeUp.tide.id);
        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await tester.pump(motionLimit);

        await closeRuddr(tester);
        await start(tester, backend);

        expect(opensOn(tester), (newChatIn: 'tide', says: ''));
      },
      variant: linux,
    );

    testWidgets(
      'when Ruddr starts, Reopen is clicked and the app it starts comes up, '
      'then it opens on a new chat.',
      (tester) async {
        await start(tester, backend);

        final args = await clickReopen(tester, install);
        await start(tester, backend, args: args);

        expect(opensOn(tester), (newChatIn: 'No project', says: ''));
      },
      variant: linux,
    );

    testWidgets(
      'when Ruddr starts, it rests, the power goes with no goodbye, and Ruddr is started again, '
      'then it opens on a new chat.',
      (tester) async {
        await start(tester, backend);

        await letItRest(tester);
        await start(tester, backend);

        expect(opensOn(tester), (newChatIn: 'No project', says: ''));
      },
      variant: linux,
    );

    testWidgets(
      'when Ruddr starts on a new chat left open in tide, and the server lists its projects last, '
      'then it opens on a new chat in tide.',
      (tester) async {
        final late = ProjectsLate();
        await start(
          tester,
          late,
          args: ['--new-chat', '--new-chat-project=${MadeUp.tide.id.value}'],
        );

        late.projectsCome.complete();
        await letPageSettle(tester);

        expect(opensOn(tester), (newChatIn: 'tide', says: ''));
      },
      variant: linux,
    );

    testWidgets("when Ruddr is closed on tide's Decisions and started again, "
        "then tide's Decisions show, with no new chat.", (tester) async {
      await start(tester, backend);
      await showProject(tester, MadeUp.tide.id, page: ProjectPage.decisions);

      await closeRuddr(tester);
      await start(tester, backend);

      expect(find.byType(ProjectDecisions), findsOneWidget);
      expect(opensOn(tester).newChatIn, isNull);
    }, variant: linux);

    testWidgets(
      'when Ruddr starts, and the server lists its chats before it reads its machine, '
      'then no frame says anything before the new chat opens.',
      (tester) async {
        final read = Completer<void>();
        backend.firstReading = read.future;
        await start(tester, backend);
        final before = opensOn(tester);

        read.complete();
        final said = await eachFrame(
          tester,
          motionLimit,
          () => opensOn(tester).says,
        );

        expect(before, (newChatIn: null, says: ''));
        expect(said.join(), '');
        expect(opensOn(tester).newChatIn, 'No project');
      },
      variant: linux,
    );

    testWidgets('when Ruddr starts with Claude signed out, '
        'then the first minutes ask you to sign in, with no new chat.', (
      tester,
    ) async {
      backend.machine = readingWith(signedOut: [...FakeAgents.registry.kinds]);

      await start(tester, backend);

      expect(firstSays(tester), isNotEmpty);
      expect(opensOn(tester).newChatIn, isNull);
    }, variant: linux);
  });

  testWidgets(
    'Given no chat yet, a new chat left open, and agents of yours running, '
    'when Ruddr starts, '
    'then your running agents show, with no new chat.',
    (tester) async {
      await start(
        tester,
        serverWith([], agentsRun: true),
        args: ['--new-chat'],
      );
      await letBringInCome(tester);

      expect(heading('Your running agents'), findsOneWidget);
      expect(opensOn(tester).newChatIn, isNull);
    },
    variant: linux,
  );

  group('Given Ship 2.1 and Docs pass, Ship 2.1 open,', () {
    late FakeBackend backend;

    setUp(() => backend = serverWith([MadeUp.docsPass, MadeUp.ship]));

    Future<void> standAtShip(WidgetTester tester) async {
      await start(tester, backend);
      await showChat(tester, MadeUp.ship.id);
    }

    testWidgets(
      'when Reopen is clicked, Ship 2.1 deleted meanwhile, and the app it starts comes up, '
      'then the window says to choose a chat.',
      (tester) async {
        await standAtShip(tester);

        final args = await clickReopen(tester, install);
        backend.chats = [MadeUp.docsPass];
        await start(tester, backend, args: args);

        expect(opensOn(tester), (
          newChatIn: null,
          says: 'Choose a chat, or start a new one.',
        ));
      },
      variant: linux,
    );

    testWidgets(
      'when it rests, the power goes, Ship 2.1 is archived meanwhile, and Ruddr is started again, '
      'then the window says to choose a chat.',
      (tester) async {
        await standAtShip(tester);

        await letItRest(tester);
        backend.chats = [
          MadeUp.docsPass,
          MadeUp.ship.copyWith(archivedAt: DateTime(2026, 11, 6, 15)),
        ];
        await start(tester, backend);

        expect(opensOn(tester), (
          newChatIn: null,
          says: 'Choose a chat, or start a new one.',
        ));
      },
      variant: linux,
    );
  });

  group('Given Ship 2.1 alone in the list, and open,', () {
    late FakeBackend backend;

    setUp(() => backend = serverWith([MadeUp.ship]));

    Future<void> standAtShip(WidgetTester tester) async {
      await start(tester, backend);
      await showChat(tester, MadeUp.ship.id);
    }

    testWidgets(
      'when Ruddr is closed, Ship 2.1 deleted meanwhile, and Ruddr is started again, '
      'then the window says to start a new chat.',
      (tester) async {
        await standAtShip(tester);

        await closeRuddr(tester);
        backend.chats = [];
        await start(tester, backend);

        expect(opensOn(tester), (newChatIn: null, says: 'Start a new chat.'));
      },
      variant: linux,
    );

    testWidgets('when you delete it, '
        'then the window says to start a new chat, and opens none by itself.', (
      tester,
    ) async {
      await standAtShip(tester);

      await chooseInChatMenu(tester, 'Delete…');
      await tester.tap(inDeleteSheet(find.text('Delete')));
      await letPageSettle(tester);

      expect(opensOn(tester), (newChatIn: null, says: 'Start a new chat.'));
    }, variant: linux);

    testWidgets('when you delete it, and Ruddr is closed and started again, '
        'then it opens on a new chat.', (tester) async {
      await standAtShip(tester);
      await chooseInChatMenu(tester, 'Delete…');
      await tester.tap(inDeleteSheet(find.text('Delete')));
      await letPageSettle(tester);

      await closeRuddr(tester);
      await start(tester, backend);

      expect(opensOn(tester), (newChatIn: 'No project', says: ''));
    }, variant: linux);
  });

  testWidgets('Given a phone and a server with no chat yet, '
      'when Ruddr starts, '
      'then it opens on its list, with no new chat.', (tester) async {
    setPhoneDrawingSize(tester);

    await pumpApp(tester, backend: serverWith([], projects: []));
    await letPageSettle(tester);

    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(NewChatProjectChip), findsNothing);
  });
}
