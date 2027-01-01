import 'dart:async';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneAppBar;
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/image_marks.dart' show isImageMark;
import 'package:ruddr_flutter/src/shell/mentions.dart'
    show ShortcutChipView, withoutChipEdges;
import 'package:ruddr_flutter/src/shell/system_drops.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/phone_screen.dart' show phoneScreen;
import '../support/shortcuts.dart' show picksIn;
import '../support/system_drops.dart';
import '../support/wsl.dart';
import 'attach_refused_test.dart' show words;
import 'keys_sheet_test.dart' show keysSheet;
import 'note_images_test.dart' show openAtEnd, openNotes;
import 'notes_test.dart' show noteCard, reportedWhile, textField;
import 'quick_note_test.dart' show noteBox, openNoteDialog;

// What you drag from another app and drop on a chat goes in its box (A541):
// a picture as a pasted one does, any other file by its path. The box alone
// shows that it takes what you drag.

/// A picture, [name], as the system reads one that's dropped.
YourImage picture(String name) =>
    YourImage(name: name, bytes: searchScreen(dark: true));

/// How strong the line around the box a drag is over is drawn, up to 1;
/// null for none.
double? lineAroundBox(WidgetTester tester) {
  final around = find.ancestor(
    of: composerField,
    matching: find.descendant(
      of: find.byType(MessageBox),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.position == DecorationPosition.foreground,
      ),
    ),
  );
  return [
    for (final box in tester.widgetList<DecoratedBox>(around))
      if ((box.decoration as BoxDecoration).border case final Border border)
        border.top.color.a,
  ].firstOrNull;
}

/// What a desktop's own part tells of a drag, [method] with [arguments] on
/// the channel it uses, as the app hears it.
Future<void> tells(
  WidgetTester tester,
  String method,
  Object? arguments,
) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'desktop_drop',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

/// Has the keyboard write [words] where the box's cursor stands.
void writesOn(WidgetTester tester, String words) {
  final now = tester.widget<EditableText>(composerField).controller.value;
  tester.testTextInput.updateEditingValue(now.replaced(now.selection, words));
}

/// Presses the box's one chip, a file's, with the mouse, [at] so much of its
/// width, past a double click's wait.
Future<void> pressesChip(WidgetTester tester, {required double at}) async {
  final chip = tester.getRect(
    find.descendant(of: composerField, matching: find.byType(ShortcutChipView)),
  );
  await tester.pump(kDoubleTapTimeout);
  await tester.tapAt(
    Offset(chip.left + chip.width * at, chip.center.dy),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(kDoubleTapTimeout);
}

void main() {
  group('Given Search open, and another app that drags over its window,', () {
    late FakeBackend backend;
    late GivenDrops drops;

    setUp(() {
      backend = FakeBackend(chats: ChatState.atRest);
      drops = GivenDrops();
    });

    /// Opens Search, whose system reads [pictures] among what's dropped.
    Future<void> open(
      WidgetTester tester, {
      Map<String, Object> pictures = const {},
      FakeWsl? wsl,
    }) async {
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        clock: drawingClock(DateTime(2026, 11, 6, 14, 32)),
        overrides: [
          drops.given,
          GivenImages(dropped: pictures).override,
          if (wsl != null) wslProvider.overrideWithValue(wsl),
        ],
      );
      await showChat(tester, ChatState.search.id);
    }

    testWidgets("when harbor.png is dropped on the chat's thread, "
        'then it waits in the box as a picture, its marker in the words.', (
      tester,
    ) async {
      await open(
        tester,
        pictures: {'/home/ana/harbor.png': picture('harbor.png')},
      );

      await drops.drop(tester, find.byType(ThreadView), [
        '/home/ana/harbor.png',
      ]);

      expect(
        [for (final image in imagesHeld(tester)) image.name],
        ['harbor.png'],
      );
      expect(drawnInComposer(tester).trim(), '<1>');
    });

    testWidgets(
      'when harbor.png is dropped with the cursor between "Look at" and "please" in the box, '
      'then its marker stands between them.',
      (tester) async {
        await open(
          tester,
          pictures: {'/home/ana/harbor.png': picture('harbor.png')},
        );
        await tester.enterText(composerField, 'Look at please');
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'Look at please',
            selection: TextSelection.collapsed(offset: 8),
          ),
        );
        await tester.pump();

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/harbor.png',
        ]);

        expect(drawnInComposer(tester), 'Look at <1> please');
      },
    );

    testWidgets(
      'when harbor.png, notes.txt and tide.png are dropped together on the thread, '
      'then the box holds the two pictures with the path of notes.txt between them.',
      (tester) async {
        await open(
          tester,
          pictures: {
            '/home/ana/harbor.png': picture('harbor.png'),
            '/home/ana/tide.png': picture('tide.png'),
          },
        );

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/harbor.png',
          '/home/ana/notes.txt',
          '/home/ana/tide.png',
        ]);

        final field = tester.widget<EditableText>(composerField).controller;
        final marks = withoutChipEdges(field.text).replaceAll(' ', '');
        expect(
          [for (final image in imagesHeld(tester)) image.name],
          ['harbor.png', 'tide.png'],
        );
        expect(marks.length, 3);
        expect(
          [for (final unit in marks.codeUnits) isImageMark(unit)],
          [true, false, true],
        );
      },
    );

    testWidgets(
      'when "my notes.txt" is dropped on the thread and the box sent, '
      'then its path goes to the agent as a file you pick with # does.',
      (tester) async {
        await open(tester);

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/my notes.txt',
        ]);
        await pressKey(tester, LogicalKeyboardKey.enter);
        await tester.pump();

        expect(
          [for (final (chat, words) in backend.sent) (chat, words.trim())],
          [(ChatState.search.id, '#"/home/ana/my notes.txt"')],
        );
      },
    );

    testWidgets(
      'when notes.txt is dropped on the thread, and you go on writing "says when" and send it, '
      'then what you wrote follows the path.',
      (tester) async {
        await open(tester);

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/notes.txt',
        ]);
        writesOn(tester, 'says when');
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.enter);
        await tester.pump();

        expect(backend.sent.single.$2.trim(), '#/home/ana/notes.txt says when');
      },
    );

    testWidgets(
      'when harbor.png is dropped on the thread, and you go on writing "at noon", '
      'then what you wrote follows its marker.',
      (tester) async {
        await open(
          tester,
          pictures: {'/home/ana/harbor.png': picture('harbor.png')},
        );

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/harbor.png',
        ]);
        writesOn(tester, 'at noon');
        await tester.pump();

        expect(drawnInComposer(tester).trim(), '<1> at noon');
      },
    );

    testWidgets(
      "when notes.txt is dropped on the thread, its chip is pressed near its end, and you write ', says when' and send it, "
      'then what you wrote follows the path, right after it.',
      (tester) async {
        await open(tester);

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/notes.txt',
        ]);
        await pressesChip(tester, at: 0.9);
        writesOn(tester, ', says when');
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.enter);
        await tester.pump();

        expect(
          backend.sent.single.$2.trim(),
          '#/home/ana/notes.txt, says when',
        );
      },
    );

    testWidgets(
      "when notes.txt is dropped on the thread, its chip is pressed near its start, twice, and you write 'As ' and send it, "
      'then what you wrote comes before the path.',
      (tester) async {
        await open(tester);

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/notes.txt',
        ]);
        await pressesChip(tester, at: 0.1);
        await pressesChip(tester, at: 0.1);
        writesOn(tester, 'As ');
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.enter);
        await tester.pump();

        expect(backend.sent.single.$2.trim(), 'As #/home/ana/notes.txt');
      },
    );

    testWidgets(
      r'when C:\Users\you\notes.txt is dropped on Windows, whose WSL mounts C: at /mnt/c, '
      'then the box holds the path as WSL reads it.',
      (tester) async {
        final wsl = FakeWsl(running: {'Ubuntu'})
          ..answer = (command) => (
            code: 0,
            out: command.first == 'wslpath'
                ? '/mnt/c/Users/you/notes.txt\n'
                : '',
            err: '',
          );
        await open(tester, wsl: wsl);

        await drops.drop(tester, find.byType(ThreadView), [
          r'C:\Users\you\notes.txt',
        ]);

        expect(picksIn(tester, find.byType(MessageBox)), [
          contains('/mnt/c/Users/you/notes.txt'),
        ]);
      },
    );

    testWidgets(
      'when harbor.png and tide.png are dropped, and "Look at these" is sent while tide.png is still being read, '
      'then the words go alone, and both pictures wait in the box.',
      (tester) async {
        final tide = Completer<YourImage>();
        await open(
          tester,
          pictures: {
            '/home/ana/harbor.png': picture('harbor.png'),
            '/home/ana/tide.png': tide.future,
          },
        );
        await tester.enterText(composerField, 'Look at these');

        await drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/harbor.png',
          '/home/ana/tide.png',
        ]);
        await pressKey(tester, LogicalKeyboardKey.enter);
        await tester.pump();
        tide.complete(picture('tide.png'));
        await tester.pump();
        await tester.pump();

        expect(backend.sent, [(ChatState.search.id, 'Look at these')]);
        expect(
          [for (final image in imagesHeld(tester)) image.name],
          ['harbor.png', 'tide.png'],
        );
        expect(drawnInComposer(tester).trim(), '<1> <2>');
      },
    );

    testWidgets("when harbor.png is dropped on the chat's header, "
        'then it waits in the box.', (tester) async {
      await open(
        tester,
        pictures: {'/home/ana/harbor.png': picture('harbor.png')},
      );

      await drops.drop(tester, inChatArea(ChatState.search.name), [
        '/home/ana/harbor.png',
      ]);

      expect(
        [for (final image in imagesHeld(tester)) image.name],
        ['harbor.png'],
      );
    });

    testWidgets(
      'when two links that give no picture are dropped after "Look at", '
      'then their addresses stand there as words, apart from it and from each other.',
      (tester) async {
        await open(tester);
        await tester.enterText(composerField, 'Look at');

        await drops.drop(tester, find.byType(ThreadView), [
          'https://example.com/harbor',
          'https://example.com/tide',
        ]);

        expect(
          drawnInComposer(tester).trimRight(),
          'Look at https://example.com/harbor https://example.com/tide',
        );
      },
    );

    testWidgets('when a file on another computer is dropped by its address, '
        'then its address stands in the box as words, not as a path here.', (
      tester,
    ) async {
      await open(tester);

      await drops.drop(tester, find.byType(ThreadView), [
        'sftp://harbor.example/berths.txt',
      ]);

      expect(
        drawnInComposer(tester).trim(),
        'sftp://harbor.example/berths.txt',
      );
      expect(picksIn(tester, find.byType(MessageBox)), isEmpty);
    });

    testWidgets('when a link that gives no picture is dropped on the thread, '
        'then its address stands in the box as words.', (tester) async {
      await open(tester);

      await drops.drop(tester, find.byType(ThreadView), [
        'https://example.com/harbor',
      ]);

      expect(drawnInComposer(tester).trim(), 'https://example.com/harbor');
    });

    testWidgets("when harbor.png is dropped, and can't be read, "
        "then the box says it couldn't be attached, and why.", (tester) async {
      await open(
        tester,
        pictures: {
          '/home/ana/harbor.png': const FileSystemException(
            'No dialog could open.',
          ),
        },
      );

      await reportedWhile(
        () => drops.drop(tester, find.byType(ThreadView), [
          '/home/ana/harbor.png',
        ]),
      );
      await settle(tester);

      expect(words, findsOneWidget);
      expect(imagesHeld(tester), isEmpty);
    });

    testWidgets(
      "when Keys' sheet stands over the chat and harbor.png is dropped on it, "
      'then the box takes nothing.',
      (tester) async {
        await open(
          tester,
          pictures: {'/home/ana/harbor.png': picture('harbor.png')},
        );
        await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
        await settle(tester);

        await drops.drop(tester, keysSheet, ['/home/ana/harbor.png']);

        expect(imagesHeld(tester), isEmpty);
        expect(drawnInComposer(tester), isEmpty);
      },
    );

    testWidgets("when harbor.png is dropped on the list of chats, "
        'then the box takes nothing.', (tester) async {
      await open(
        tester,
        pictures: {'/home/ana/harbor.png': picture('harbor.png')},
      );

      await drops.dropAt(tester, const Offset(100, 400), [
        '/home/ana/harbor.png',
      ]);

      expect(imagesHeld(tester), isEmpty);
    });

    testWidgets(
      'when a drag comes over the thread, '
      'then the line around the box comes in, passing through part of its strength.',
      (tester) async {
        await open(tester);

        await drops.drag(tester, find.byType(ThreadView));
        final strengths = await eachFrame(
          tester,
          motionLimit,
          () => lineAroundBox(tester),
        );

        expect(strengths.nonNulls, contains(inExclusiveRange(0, 1)));
        expect(strengths.last, 1);
      },
    );

    testWidgets('when a drag comes over the thread, '
        'then neither the box nor the thread moves.', (tester) async {
      await open(tester);
      final before = [
        tester.getRect(find.byType(MessageBox)),
        tester.getRect(find.byType(ThreadView)),
      ];

      await drops.drag(tester, find.byType(ThreadView));
      await settle(tester);

      expect([
        tester.getRect(find.byType(MessageBox)),
        tester.getRect(find.byType(ThreadView)),
      ], before);
    });

    testWidgets('when a drag comes over the thread and leaves the window, '
        'then the line around the box is gone.', (tester) async {
      await open(tester);
      await drops.drag(tester, find.byType(ThreadView));
      await settle(tester);
      final over = lineAroundBox(tester);

      await drops.leave(tester);
      await settle(tester);

      expect(
        (over: over, after: lineAroundBox(tester)),
        (over: 1, after: null),
      );
    });
  });

  testWidgets(
    "Given Search open in a desktop's window made as narrow as a phone, "
    "when harbor.png is dropped on the chat's app bar, "
    'then it waits in the box.',
    (tester) async {
      final drops = GivenDrops();
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = phoneScreen;
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        onPhone: false,
        overrides: [
          drops.given,
          GivenImages(
            dropped: {'/home/ana/harbor.png': picture('harbor.png')},
          ).override,
        ],
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      final bar = find.descendant(
        of: find.byType(ChatScreen),
        matching: find.byType(PhoneAppBar),
      );
      await drops.drop(tester, bar, ['/home/ana/harbor.png']);

      expect(
        [for (final image in imagesHeld(tester)) image.name],
        ['harbor.png'],
      );
    },
  );

  testWidgets("Given kestrel's note on the emulator open in Notes, "
      'when harbor.png is dropped on it, '
      'then its words end with the picture.', (tester) async {
    final drops = GivenDrops();
    await openNotes(
      tester,
      FakeBackend(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      ),
      images: GivenImages(
        dropped: {'/home/ana/harbor.png': picture('harbor.png')},
      ),
      overrides: [drops.given],
    );
    final note = noteCard('Native fidelity through the emulator');
    await openAtEnd(tester, note);

    await drops.drop(tester, textField(note), ['/home/ana/harbor.png']);

    expect(drawnInField(tester, textField(note)).trimRight(), endsWith('<1>'));
  });

  testWidgets('Given the note dialog open over Search, '
      "when harbor.png is dropped on the dialog's box, "
      "then it goes in the note, and nothing in the chat's box.", (
    tester,
  ) async {
    final drops = GivenDrops();
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      ),
      frame: FakeFrame(),
      overrides: [
        drops.given,
        GivenImages(
          dropped: {'/home/ana/harbor.png': picture('harbor.png')},
        ).override,
      ],
    );
    await showChat(tester, ChatState.search.id);
    await openNoteDialog(tester);

    await drops.drop(tester, noteBox, ['/home/ana/harbor.png']);

    expect(drawnInField(tester, noteBox).trim(), '<1>');
    expect(drawnInComposer(tester), isEmpty);
  });

  group(
    'Given the drags the desktop itself tells of, on a screen of two pixels a point,',
    () {
      late List<SystemDrag> heard;

      /// Hears them from here on (mechanics only).
      void hears(WidgetTester tester) {
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        heard = [];
        final hearing = ChannelDrops().drags.listen(heard.add);
        addTearDown(hearing.cancel);
      }

      testWidgets(
        'when Windows tells of one that comes at 300, 200, moves to 310, 220 and drops harbor.png, '
        'then it is at those pixels, and drops where it was last.',
        (tester) async {
          hears(tester);

          await tells(tester, 'entered', [300.0, 200.0]);
          await tells(tester, 'updated', [310.0, 220.0]);
          await tells(tester, 'performOperation', [r'C:\Users\you\harbor.png']);

          expect(heard, [
            isA<DragOver>().having((d) => d.at, 'at', const Offset(300, 200)),
            isA<DragOver>().having((d) => d.at, 'at', const Offset(310, 220)),
            isA<Dropped>()
                .having((d) => d.at, 'at', const Offset(310, 220))
                .having((d) => d.what, 'what', [r'C:\Users\you\harbor.png']),
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.windows),
      );

      testWidgets(
        'when macOS tells of one that comes at 300, 200 and drops harbor.png, '
        'then both are at twice as many pixels.',
        (tester) async {
          hears(tester);

          await tells(tester, 'entered', [300.0, 200.0]);
          await tells(tester, 'performOperation_macos', [
            {
              'path': '/Applications/harbor.png',
              'apple-bookmark': null,
              'isDirectory': false,
              'fromPromise': false,
            },
          ]);

          expect(heard, [
            isA<DragOver>().having((d) => d.at, 'at', const Offset(600, 400)),
            isA<Dropped>()
                .having((d) => d.at, 'at', const Offset(600, 400))
                .having((d) => d.what, 'what', ['/Applications/harbor.png']),
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets('when Linux tells of harbor.png dropped at 300, 200, '
          'then it drops at twice as many pixels, by its path.', (
        tester,
      ) async {
        hears(tester);

        await tells(tester, 'performOperation_linux', [
          'file:///home/ana/harbor.png\r\n',
          [300.0, 200.0],
        ]);

        expect(heard, [
          isA<Dropped>()
              .having((d) => d.at, 'at', const Offset(600, 400))
              .having((d) => d.what, 'what', ['/home/ana/harbor.png']),
        ]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

      testWidgets('when it tells of one that leaves, '
          'then it is gone.', (tester) async {
        hears(tester);

        await tells(tester, 'exited', null);

        expect(heard, [isA<DragGone>()]);
      }, variant: TargetPlatformVariant.desktop());
    },
  );

  test(
    "Given the list a Linux files app drags, café.png on this computer by the name localhost, one on harbor.example and one whose name isn't UTF-8, "
    'when it is read, '
    'then it names the path of the first, and the other two by their addresses.',
    () {
      final read = ChannelDrops.urisIn(
        'file://localhost/home/ana/caf%C3%A9.png\r\n'
        'file://harbor.example/home/ana/tide.png\r\n'
        'file:///home/ana/caf%E9.png\r\n',
      );

      expect(read, [
        '/home/ana/café.png',
        'file://harbor.example/home/ana/tide.png',
        'file:///home/ana/caf%E9.png',
      ]);
    },
  );

  test(
    'Given the list a Linux files app drags, a comment, café.png by its address and a web address, '
    'when it is read, '
    "then it names café.png's path and the web address.",
    () {
      final read = ChannelDrops.urisIn(
        '# from the files app\r\n'
        'file:///home/ana/caf%C3%A9.png\r\n'
        'https://example.com/harbor.png\r\n',
      );

      expect(read, ['/home/ana/café.png', 'https://example.com/harbor.png']);
    },
  );

  test(
    'Given harbor.png on disk, a picture, and notes.txt beside it, '
    'when both are read as dropped, '
    'then harbor.png is a picture by its name, and notes.txt is none.',
    () async {
      final folder = await Directory.systemTemp.createTemp('dropped.');
      addTearDown(() => folder.delete(recursive: true));
      final harbor = await File(
        '${folder.path}/harbor.png',
      ).writeAsBytes(searchScreen());
      final notes = await File(
        '${folder.path}/notes.txt',
      ).writeAsString('Berth 4');
      const sources = SystemImageSources();

      final read = [
        await sources.dropped(harbor.path),
        await sources.dropped(notes.path),
      ];

      expect([for (final each in read) each?.name], ['harbor.png', null]);
    },
  );

  group('Given a site on this computer with harbor.png and a page,', () {
    late HttpServer site;
    late String at;

    setUp(() async {
      site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      at = 'http://127.0.0.1:${site.port}';
      site.listen((request) async {
        final picture = request.uri.path == '/harbor.png';
        request.response.headers.contentType = picture
            ? ContentType('image', 'png')
            : ContentType.html;
        request.response.add(
          picture ? searchScreen() : '<p>Berth 4</p>'.codeUnits,
        );
        await request.response.close();
      });
    });

    tearDown(() => site.close(force: true));

    test("when the picture's address and the page's are read as dropped, "
        'then the first is harbor.png, and the page is no picture.', () async {
      final read = await HttpOverrides.runWithHttpOverrides(
        () async => [
          await const SystemImageSources().dropped('$at/harbor.png'),
          await const SystemImageSources().dropped('$at/page'),
        ],
        _OnTheNetwork(),
      );

      expect([for (final each in read) each?.name], ['harbor.png', null]);
    });
  });

  test("Given a page's picture held in its own address, "
      'when it is read as dropped, '
      'then it comes, its bytes whole.', () async {
    final screen = searchScreen();
    final address = Uri.dataFromBytes(screen, mimeType: 'image/png');

    final read = await const SystemImageSources().dropped('$address');

    expect(read?.bytes, screen);
  });

  test('Given an address that holds words and no picture, '
      'when it is read as dropped, '
      "then it's refused as no picture.", () async {
    final address = Uri.dataFromString('Berth 4');

    final read = const SystemImageSources().dropped('$address');

    await expectLater(
      read,
      throwsA(
        isA<FormatException>().having(
          notAttached,
          'what the box says',
          "The image couldn't be attached · It isn't an image",
        ),
      ),
    );
  });
}

/// The network as it is, which Flutter's tests keep apart.
class _OnTheNetwork extends HttpOverrides {}
