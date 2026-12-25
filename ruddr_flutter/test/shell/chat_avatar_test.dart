import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/kept_paint.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// The avatar on the row whose first line reads [line].
Avatar avatarOf(WidgetTester tester, String line) => tester.widget<Avatar>(
  find.descendant(
    of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
    matching: find.byType(Avatar),
  ),
);

/// Where the avatar's beam on the row whose first line reads [line] is
/// drawn, as it rises and falls.
double beamTopOf(WidgetTester tester, String line) {
  final avatar = find.descendant(
    of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
    matching: find.byType(Avatar),
  );
  return tester
      .getTopLeft(
        find.descendant(of: avatar, matching: find.byType(KeptPaint)).first,
      )
      .dy;
}

/// The avatar on the row whose first line reads [line].
Finder rowAvatar(String line) => find.descendant(
  of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
  matching: find.byType(Avatar),
);

/// Where the layer that the beam of [avatar] is drawn into stands in the
/// window, in its pixels. The desktop's renderer puts each layer on whole
/// pixels of the screen, so what moves a layer steps a pixel at a time there,
/// and only what is drawn inside one moves through fractions of a pixel.
Offset beamLayerOf(WidgetTester tester, Finder avatar) {
  RenderObject drawn = tester.renderObject(
    find.descendant(of: avatar, matching: find.byType(KeptPaint)).first,
  );
  while (!drawn.isRepaintBoundary) {
    drawn = drawn.parent!;
  }
  // Each layer from the window's own down to the beam's moves what it holds.
  final layer = drawn.debugLayer!;
  final layers = [layer];
  for (var parent = layer.parent; parent != null; parent = parent.parent) {
    layers.add(parent);
  }
  final toWindow = Matrix4.identity();
  for (var i = layers.length - 1; i > 0; i--) {
    layers[i].applyTransform(layers[i - 1], toWindow);
  }
  layer.applyTransform(layer.firstChild, toWindow);
  return MatrixUtils.transformPoint(toWindow, Offset.zero);
}

/// Where [avatar] stands in its loops: how high it has risen, and its face.
({double rise, Face face}) pointOf(WidgetTester tester, Finder avatar) =>
    (rise: riseOf(tester, avatar), face: faceOf(tester, avatar));

/// A beam's face as its avatar draws it: how far it looks aside of its own
/// place, in the beam's units, right above 0; how far it tilts past its own
/// turn, in degrees, clockwise above 0; and how tall its eyes are drawn.
typedef Face = ({double look, double tilt, double eyes});

/// The face on [avatar], as its painter draws it now.
Face faceOf(WidgetTester tester, Finder avatar) {
  final widget = tester.widget<Avatar>(avatar);
  final beam = Beam(widget.seed, widget.colors);
  final painter = find
      .descendant(
        of: avatar,
        matching: find.byType(KeptPaint, skipOffstage: false),
        skipOffstage: false,
      )
      .first;
  final canvas = TestRecordingCanvas();
  tester
      .widget<KeptPaint>(painter)
      .painter
      .paint(canvas, tester.getSize(painter));
  // The face is drawn after the body: its place, then its turn, then its
  // eyes.
  final face = canvas.invocations
      .map((call) => call.invocation)
      .skipWhile((call) => call.memberName != #drawRRect);
  List<Object?> first(Symbol call) =>
      face.firstWhere((each) => each.memberName == call).positionalArguments;
  final place = first(#translate).first! as double;
  final turn = first(#rotate).single! as double;
  final eye = first(#drawOval).first! as Rect;
  return (
    look: place - beam.fx,
    tilt: (turn - beam.turn * math.pi / 180) * 180 / math.pi,
    eyes: eye.height,
  );
}

/// The faces [avatar] draws, frame by frame, from now until [time] has
/// passed.
Future<List<Face>> facesOver(
  WidgetTester tester,
  Finder avatar,
  Duration time,
) async {
  const frame = Duration(milliseconds: 16);
  final faces = [faceOf(tester, avatar)];
  for (var passed = Duration.zero; passed < time; passed += frame) {
    await tester.pump(frame);
    faces.add(faceOf(tester, avatar));
  }
  return faces;
}

/// What each draw on [canvas] lies inside, from the outermost: `clip` for a
/// clip and `layer` for a layer, each numbered in the order it began, from 1,
/// so that draws inside the same one name it alike. A save that only moves or
/// turns what follows adds nothing.
List<List<String>> drawnInside(TestRecordingCanvas canvas) {
  const draws = {
    #drawRect,
    #drawRRect,
    #drawDRRect,
    #drawPath,
    #drawOval,
    #drawCircle,
    #drawArc,
    #drawLine,
    #drawPaint,
  };
  final saves = <List<String>>[[]];
  var clips = 0;
  var layers = 0;
  final inside = <List<String>>[];
  for (final call in canvas.invocations.map((each) => each.invocation)) {
    switch (call.memberName) {
      case #save:
        saves.add([]);
      case #saveLayer:
        saves.add(['layer ${++layers}']);
      case #restore:
        saves.removeLast();
      case #clipPath || #clipRect || #clipRRect:
        saves.last.add('clip ${++clips}');
      case final name when draws.contains(name):
        inside.add([for (final save in saves) ...save]);
    }
  }
  return inside;
}

/// Each avatar in the window: its size, and the box of the circle it draws,
/// in the window's pixels.
List<({double size, Rect circle})> avatarCircles(WidgetTester tester) {
  final avatars = find.byType(Avatar);
  return [
    for (var i = 0; i < avatars.evaluate().length; i++)
      (
        size: tester.widget<Avatar>(avatars.at(i)).size,
        circle: tester.getRect(
          find.descendant(of: avatars.at(i), matching: find.byType(KeptPaint)),
        ),
      ),
  ];
}

/// Whether a box's four edges stand on whole pixels, within the hair that
/// the zoom's arithmetic leaves.
final standsOnWholePixels = predicate<Rect>(
  (box) => [
    box.left,
    box.top,
    box.right,
    box.bottom,
  ].every((edge) => (edge - edge.roundToDouble()).abs() < 1e-6),
  'starts and ends on whole pixels',
);

/// [count] agents in kestrel, each in a chat of its own, the first
/// [working] of them at work.
List<Chat> agentsInKestrel(int count, {required int working}) => [
  for (var i = 0; i < count; i++)
    Chat(
      id: ChatId(100 + i),
      name: 'Agent ${i + 1}',
      project: Projects.kestrel.name,
      projectId: Projects.kestrel.id,
      palette: Projects.kestrel.palette,
      state: i < working ? AgentState.working : AgentState.idle,
      latest: 'Its latest line.',
      latestAt: DateTime(2026, 11, 6, 14, 20 - i),
      seed: 'agent$i',
    ),
];

/// The calls [object] and what it holds make as a frame paints them.
List<Symbol> callsPainting(RenderObject object) {
  final canvas = TestRecordingCanvas();
  object.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return [for (final call in canvas.invocations) call.invocation.memberName];
}

/// The face of the avatar on the row whose first line reads [line]: its
/// box, which its dashed ring stands past while quiet.
Rect faceBoxOf(WidgetTester tester, String line) => tester.getRect(
  find.descendant(
    of: find.descendant(
      of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
      matching: find.byType(Avatar),
    ),
    matching: find.byType(KeptPaint),
  ),
);

/// For each side of [face], top, right, bottom and left, whether [window]
/// holds ink 1.5 points past it, within 4 points of its middle, where a
/// quiet avatar's dashed ring stands, against the ground just past its
/// top left corner, where none does.
List<bool> inkPastEachSide(PaintedWindow window, Rect face) {
  final ground = window.at(face.topLeft - const Offset(1, 1));
  final centre = face.center;
  final past = face.width / 2 + 1.5;
  bool inked(Offset Function(double along) at) => [
    for (var along = -4.0; along <= 4; along += .25) at(along),
  ].any((point) => pixelsApart([window.at(point)], [ground]) > 24);
  return [
    inked((along) => centre + Offset(along, -past)),
    inked((along) => centre + Offset(past, along)),
    inked((along) => centre + Offset(along, past)),
    inked((along) => centre + Offset(-past, along)),
  ];
}

/// Design pages' agent at work with nothing running, [silent] after its
/// latest message.
Chat workingFor(Duration silent) => ChatState.designPages.copyWith(
  running: false,
  latestAt: ChatState.drawnAt.subtract(silent),
);

void main() {
  testWidgets('Given a quiet avatar, '
      'when its outline is painted, '
      'then its dashes have logical thickness instead of device hairlines.', (
    tester,
  ) async {
    final chat = ChatState.designPages.copyWith(
      running: false,
      latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 11)),
    );
    await pumpApp(tester, backend: FakeBackend(chats: [chat]));
    final painter = find
        .descendant(of: find.byType(Avatar), matching: find.byType(KeptPaint))
        .first;
    final canvas = TestRecordingCanvas();

    tester
        .widget<KeptPaint>(painter)
        .painter
        .paint(canvas, tester.getSize(painter));
    final dashes = canvas.invocations
        .where((call) => call.invocation.memberName == #drawArc)
        .map(
          (call) =>
              (call.invocation.positionalArguments.last as Paint).strokeWidth,
        );

    expect(dashes, isNotEmpty);
    expect(dashes, everyElement(greaterThan(0)));
  });

  testWidgets(
    "Given Design pages' agent quiet, nothing running and nothing new for 11 minutes, "
    'when the window is painted, '
    "then its avatar's dashed ring stands past its face on each of its four sides (avatars.md).",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 11))]),
      );

      final window = await paintWindow(tester);

      expect(
        inkPastEachSide(window, faceBoxOf(tester, 'Design pages · kestrel')),
        [true, true, true, true],
      );
    },
  );

  testWidgets(
    "Given Design pages' agent at work, nothing running and nothing new for 9 minutes, its avatar painted, "
    'when a minute passes, and its agent shows quiet, '
    "then its avatar's dashed ring stands past its face on each of its four sides, its face drawn anew.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );
      final before = inkPastEachSide(
        await paintWindow(tester),
        faceBoxOf(tester, 'Design pages · kestrel'),
      );

      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      final window = await paintWindow(tester);

      expect(
        (
          before: before.join(' '),
          after: inkPastEachSide(
            window,
            faceBoxOf(tester, 'Design pages · kestrel'),
          ).join(' '),
        ),
        (before: 'false false false false', after: 'true true true true'),
      );
    },
  );

  testWidgets(
    'Given a working agent, '
    'when its avatar is painted, '
    'then everything its beam draws goes into one layer inside its circle\'s clip.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
      );
      final painter = find.descendant(
        of: rowAvatar('Design pages · kestrel'),
        matching: find.byType(KeptPaint),
      );
      final canvas = TestRecordingCanvas();

      tester
          .widget<KeptPaint>(painter)
          .painter
          .paint(canvas, tester.getSize(painter));
      final inside = drawnInside(canvas);

      expect(inside, isNotEmpty);
      expect(inside, everyElement(['clip 1', 'layer 1']));
    },
  );

  testWidgets(
    'Given twenty agents in the chat list, five of them at work, '
    'when the app starts, '
    'then each face in the list is drawn as one image, with no layer (A428).',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: agentsInKestrel(20, working: 5)),
      );

      final faces = find
          .descendant(of: find.byType(ChatList), matching: find.byType(Avatar))
          .evaluate()
          .toList();
      final calls = [
        for (final face in faces) ...callsPainting(face.renderObject!),
      ];

      expect(
        (
          working: faces
              .where((face) => (face.widget as Avatar).working)
              .length,
          layers: calls.where((call) => call == #saveLayer).length,
          images: calls.where((call) => call == #drawImageRect).length,
        ),
        (working: 5, layers: 0, images: faces.length),
      );
    },
  );

  group('Given agents at rest in a desktop window at the drawing\'s size,', () {
    testWidgets('when the app starts, '
        'then each avatar\'s circle starts and ends on whole pixels.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await settle(tester);

      final circles = [
        for (final avatar in avatarCircles(tester)) avatar.circle,
      ];

      expect(circles, isNotEmpty);
      expect(circles, everyElement(standsOnWholePixels));
    });

    testWidgets(
      'when the app starts, '
      'then each avatar\'s circle is as many pixels across as its size at the zoom, to the nearest.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
        );

        final avatars = avatarCircles(tester);

        expect(avatars, isNotEmpty);
        expect(
          [for (final avatar in avatars) avatar.circle.width],
          [
            for (final avatar in avatars)
              moreOrLessEquals(
                (avatar.size * Shell.zoom).roundToDouble(),
                epsilon: 1e-6,
              ),
          ],
        );
      },
    );
  });

  testWidgets('Given a chat whose agent asks an Allow?, '
      'when the app starts, '
      'then its avatar carries the dot that calls you.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.retryFix]));

    expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, AvatarMark.need);
  });

  testWidgets('Given a chat whose agent stopped, '
      'when the app starts, '
      'then its avatar carries the stop dot.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.search.copyWith(state: AgentState.stopped)],
      ),
    );

    expect(avatarOf(tester, 'Search · Larch').mark, AvatarMark.stop);
  });

  testWidgets('Given a chat whose agent waits on nothing from you, '
      'when the app starts, '
      'then its avatar carries no dot.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    expect(avatarOf(tester, 'Search · Larch').mark, isNull);
  });

  testWidgets('Given a chat in a project the page names, '
      'when the app starts, '
      'then its avatar takes that project\'s colours.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.observacoes]));

    expect(
      avatarOf(tester, 'Observações · field_notebook').colors,
      AvatarPalettes.fieldNotebook,
    );
  });

  testWidgets('Given a working agent, '
      'when time passes, '
      'then its avatar keeps rising and falling within its row.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));

    final row = tester.getRect(
      find.ancestor(
        of: find.text('Design pages · kestrel'),
        matching: find.byType(ChatRow),
      ),
    );
    final avatarHeight = avatarOf(tester, 'Design pages · kestrel').size;

    await tester.pump(const Duration(seconds: 10));
    // Over more than a whole beat, as it starts at a point of it.
    final tops = <double>[];
    for (var passed = Duration.zero; passed <= Motion.full.bob * 2;) {
      await tester.pump(const Duration(milliseconds: 500));
      passed += const Duration(milliseconds: 500);
      tops.add(beamTopOf(tester, 'Design pages · kestrel'));
    }
    final changes = [
      for (var i = 1; i < tops.length; i++) tops[i] - tops[i - 1],
    ];

    expect(changes.any((change) => change < 0), isTrue);
    expect(changes.any((change) => change > 0), isTrue);
    expect(
      tops,
      everyElement(inInclusiveRange(row.top, row.bottom - avatarHeight)),
    );
  });

  testWidgets(
    'Given a working agent in a desktop window at the drawing\'s size, '
    'when it rises and falls over a beat, '
    'then the layer its beam is drawn into stays where it is as the beam moves.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: FakeFrame(),
      );
      final avatar = rowAvatar('Design pages · kestrel');

      // Over more than a whole beat, as it starts at a point of it.
      final layers = <Offset>{};
      final tops = <double>{};
      for (var passed = Duration.zero; passed <= Motion.full.bob * 2;) {
        await tester.pump(const Duration(milliseconds: 100));
        passed += const Duration(milliseconds: 100);
        layers.add(beamLayerOf(tester, avatar));
        tops.add(beamTopOf(tester, 'Design pages · kestrel'));
      }

      expect(tops, hasLength(greaterThan(1)));
      expect(layers, hasLength(1));
    },
  );

  group('Given Design pages and Search at work,', () {
    late List<Chat> chats;

    setUp(() {
      chats = [
        ChatState.designPages,
        ChatState.search.copyWith(state: AgentState.working),
      ];
    });

    testWidgets('when the app starts, '
        'then Design pages\' face looks left and Search\'s right, '
        'as their seeds set.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: chats));

      expect(
        faceOf(tester, rowAvatar('Design pages · kestrel')).look,
        lessThan(0),
      );
      expect(faceOf(tester, rowAvatar('Search · Larch')).look, greaterThan(0));
    });

    testWidgets('when the app starts, '
        'then their avatars stand at different heights of their rise.', (
      tester,
    ) async {
      await pumpApp(tester, backend: FakeBackend(chats: chats));

      expect(
        riseOf(tester, rowAvatar('Design pages · kestrel')),
        isNot(riseOf(tester, rowAvatar('Search · Larch'))),
      );
    });
  });

  group('Given Design pages at work,', () {
    testWidgets('when its chat opens a while after the app started, '
        'then its avatars in the chat stand where its row\'s does.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
      );
      await tester.pump(Motion.full.bob);

      openChat(tester, ChatState.designPages.id);
      await tester.pump();
      await tester.pump(motionLimit);
      final row = rowAvatar('Design pages · kestrel');
      final inChat = find.descendant(
        of: find.byType(ChatArea),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Avatar && widget.seed == ChatState.designPages.seed,
        ),
      );
      final rowPoint = (face: faceOf(tester, row), rise: riseOf(tester, row));
      final chatPoints = [
        for (var i = 0; i < inChat.evaluate().length; i++)
          (
            face: faceOf(tester, inChat.at(i)),
            rise: riseOf(tester, inChat.at(i)),
          ),
      ];

      expect(chatPoints, isNotEmpty);
      expect(chatPoints, everyElement(rowPoint));
    });

    testWidgets('when a round of its glance passes, '
        'then its face looks both right and left.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
      );

      final faces = await facesOver(
        tester,
        rowAvatar('Design pages · kestrel'),
        Motion.full.look,
      );

      expect(faces.any((face) => face.look > 0), isTrue);
      expect(faces.any((face) => face.look < 0), isTrue);
    });

    testWidgets('when a round of its glance passes, '
        'then its face tilts toward where it looks.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
      );

      final faces = await facesOver(
        tester,
        rowAvatar('Design pages · kestrel'),
        Motion.full.look,
      );
      final right = faces.reduce((a, b) => b.look > a.look ? b : a);
      final left = faces.reduce((a, b) => b.look < a.look ? b : a);

      expect(right.tilt, greaterThan(0));
      expect(left.tilt, lessThan(0));
    });

    testWidgets('when a round of its glance passes, '
        'then it blinks once.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
      );

      final faces = await facesOver(
        tester,
        rowAvatar('Design pages · kestrel'),
        Motion.full.look,
      );
      final open = faces.map((face) => face.eyes).reduce(math.max);
      final closings = [
        for (var i = 0; i < faces.length; i++)
          if (faces[i].eyes < open && (i == 0 || faces[i - 1].eyes == open)) i,
      ];

      expect(closings, hasLength(1));
    });

    testWidgets('when a round of its glance passes, '
        'then it blinks looking ahead, just before it looks right.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
      );

      final faces = await facesOver(
        tester,
        rowAvatar('Design pages · kestrel'),
        Motion.full.look,
      );
      final open = faces.map((face) => face.eyes).reduce(math.max);
      final blink = faces.skipWhile((face) => face.eyes == open);
      final shut = blink.takeWhile((face) => face.eyes < open);
      final next = blink
          .skipWhile((face) => face.eyes < open)
          .where((face) => face.look != 0)
          .firstOrNull;

      expect(shut, isNotEmpty);
      expect(shut.map((face) => face.look), everyElement(0));
      expect(next?.look, greaterThan(0));
    });
  });

  group('Given Design pages at work in a focused desktop window,', () {
    testWidgets('when a step of its loops passes, '
        'then the app asks one frame, for the step.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: FakeFrame(),
      );
      await tester.pump(motionLimit);

      final asked = await framesAskedOver(tester, Motion.loopStep);

      expect(asked, 1);
    });

    testWidgets('when the window loses the focus, '
        'then its avatar wears its ink ring.', (tester) async {
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: frame,
      );

      frame.focused.value = false;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        opacityOf(
          tester,
          inkRingOn(tester, rowAvatar('Design pages · kestrel')),
        ),
        1,
      );
    });

    testWidgets('when the window loses the focus, '
        'then the app asks no frame as the steps of its loops pass.', (
      tester,
    ) async {
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: frame,
      );

      frame.focused.value = false;
      await tester.pump();
      await tester.pump(motionLimit);
      final asked = await framesAskedOver(tester, Motion.loopStep * 2);

      expect(asked, 0);
    });

    testWidgets('when the window loses the focus and has it again, '
        'then its ink ring goes.', (tester) async {
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: frame,
      );

      frame.focused.value = false;
      await tester.pump();
      await tester.pump(motionLimit);
      frame.focused.value = true;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        opacityOf(
          tester,
          inkRingOn(tester, rowAvatar('Design pages · kestrel')),
        ),
        0,
      );
    });

    testWidgets('when the window loses the focus and has it again, '
        'then its avatar moves again, a frame a step.', (tester) async {
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: frame,
      );
      final avatar = rowAvatar('Design pages · kestrel');

      frame.focused.value = false;
      await tester.pump();
      await tester.pump(motionLimit);
      frame.focused.value = true;
      await tester.pump();
      await tester.pump(motionLimit);
      final before = pointOf(tester, avatar);
      final asked = await framesAskedOver(tester, Motion.loopStep);
      final after = pointOf(tester, avatar);

      expect(after, isNot(before));
      expect(asked, 1);
    });
  });

  testWidgets(
    'Given Design pages at work in a desktop window that opens before it has the focus, '
    'when a step of its loops passes, '
    'then its avatar moves.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [ChatState.designPages]),
        frame: FakeFrame(focused: false),
      );
      final avatar = rowAvatar('Design pages · kestrel');
      final before = pointOf(tester, avatar);

      await tester.pump(Motion.loopStep);

      expect(pointOf(tester, avatar), isNot(before));
    },
  );

  testWidgets('Given Design pages at work on the phone, '
      'when the app is no longer in front, '
      'then its avatar wears its ink ring.', (tester) async {
    setPhoneDrawingSize(tester);
    addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));

    await moveAppTo(tester, AppLifecycleState.inactive);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(
      opacityOf(tester, inkRingOn(tester, rowAvatar('Design pages · kestrel'))),
      1,
    );
  });

  group('Given Design pages at work and Search at rest, on the phone,', () {
    late List<Chat> chats;

    setUp(() {
      chats = [ChatState.designPages, ChatState.search];
    });

    testWidgets('when Search\'s chat opens over Home, '
        'then the app asks no frame as a second of steps passes.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: chats));

      await showChat(tester, ChatState.search.id);
      final asked = await framesAskedOver(tester, const Duration(seconds: 1));

      expect(asked, 0);
    });

    testWidgets('when Search\'s chat opens over Home and Back takes it off, '
        'then Design pages\' avatar moves again, a frame a step.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: chats));
      final avatar = rowAvatar('Design pages · kestrel');

      await showChat(tester, ChatState.search.id);
      await framesAskedOver(tester, Motion.loopStep * 2);
      await tester.binding.handlePopRoute();
      // Back closes the chat, whose screen then slides out a frame later.
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      final before = pointOf(tester, avatar);
      final asked = await framesAskedOver(tester, Motion.loopStep);
      final after = pointOf(tester, avatar);

      expect(after, isNot(before));
      expect(asked, 1);
    });
  });

  testWidgets('Given Design pages at work with its chat open on the phone, '
      'when its agent\'s screen opens over its chat, '
      'then the chat\'s avatar goes on moving under it.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));
    await showChat(tester, ChatState.designPages.id);
    final inChat = find
        .descendant(
          of: find.byType(ChatScreen, skipOffstage: false),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Avatar && widget.seed == ChatState.designPages.seed,
            skipOffstage: false,
          ),
          skipOffstage: false,
        )
        .first;

    ProviderScope.containerOf(
      tester.element(find.byType(RuddrApp)),
    ).read(openScreenProvider.notifier).open(ChatState.designPages.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    final before = pointOf(tester, inChat);
    await tester.pump(Motion.loopStep);

    expect(find.byType(EmergencyScreen), findsOneWidget);
    expect(pointOf(tester, inChat), isNot(before));
  });

  testWidgets('Given agents that don\'t work, '
      'when the app starts, '
      'then nothing moves.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.pump(motionLimit);
    final asked = await framesAskedOver(tester, Motion.loopStep * 2);

    expect(tester.hasRunningAnimations, isFalse);
    expect(asked, 0);
  });

  testWidgets('Given reduced motion and a working agent, '
      'when the app starts, '
      'then its avatar holds still in an ink ring.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));

    final avatar = find.descendant(
      of: find.ancestor(
        of: find.text('Design pages · kestrel'),
        matching: find.byType(ChatRow),
      ),
      matching: find.byType(Avatar),
    );
    final ink = Palette.of(tester.element(avatar)).ink3;
    final rings = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: avatar, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration as BoxDecoration)
        .where((ring) => ring.boxShadow?.first.color == ink);
    await tester.pump(motionLimit);
    final asked = await framesAskedOver(tester, Motion.loopStep * 2);

    expect(tester.hasRunningAnimations, isFalse);
    expect(asked, 0);
    expect(rings, hasLength(1));
  });

  group('Given a working agent with nothing running or new for 9 minutes,', () {
    testWidgets('when the app starts, '
        'then its avatar doesn\'t show quiet.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );

      expect(avatarOf(tester, 'Design pages · kestrel').quiet, isFalse);
    });

    testWidgets('when a minute passes, '
        'then its avatar shows quiet.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );

      await tester.pump(const Duration(minutes: 1));

      expect(avatarOf(tester, 'Design pages · kestrel').quiet, isTrue);
    });

    testWidgets('when a minute passes, '
        'then its avatar stops moving.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );

      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      final asked = await framesAskedOver(tester, Motion.loopStep * 2);

      expect(tester.hasRunningAnimations, isFalse);
      expect(asked, 0);
    });
  });

  testWidgets(
    "Given Design pages' agent working as hc says, its machine telling it at rest, "
    'and nothing running and 31 minutes since its latest line, '
    'when the app starts, '
    "then its avatar doesn't show quiet.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            workingFor(
              const Duration(minutes: 31),
            ).copyWith(machineAtWork: false),
          ],
        ),
      );

      expect(avatarOf(tester, 'Design pages · kestrel').quiet, isFalse);
    },
  );

  testWidgets('Given an agent that has run one command for 15 minutes, '
      'when the app starts, '
      'then its avatar doesn\'t show quiet.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          workingFor(const Duration(minutes: 15)).copyWith(running: true),
        ],
      ),
    );

    expect(avatarOf(tester, 'Design pages · kestrel').quiet, isFalse);
  });

  testWidgets('Given a quiet agent, '
      'when something new comes, '
      'then its avatar moves again.', (tester) async {
    final backend = FakeBackend(
      chats: [workingFor(const Duration(minutes: 15))],
    );
    await pumpApp(tester, backend: backend);
    final quiet = avatarOf(tester, 'Design pages · kestrel').quiet;
    final avatar = rowAvatar('Design pages · kestrel');

    backend.chats = [workingFor(Duration.zero)];
    await deliver(tester);
    final before = pointOf(tester, avatar);
    await tester.pump(Motion.loopStep);

    expect(quiet, isTrue);
    expect(avatarOf(tester, 'Design pages · kestrel').quiet, isFalse);
    expect(pointOf(tester, avatar), isNot(before));
  });

  testWidgets('Given chats and none open, '
      'when a chat opens, '
      'then its header shows a smaller avatar before its name.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    openChat(tester, ChatState.search.id);
    await tester.pumpAndSettle();
    final header = find.byType(ChatArea);
    final avatar = tester.getRect(
      find.descendant(of: header, matching: find.byType(Avatar)),
    );
    final name = tester.getRect(
      find.descendant(of: header, matching: find.text('Search')),
    );

    final rowAvatar = avatarOf(tester, 'Search · Larch');

    expect(avatar.width, lessThan(rowAvatar.size));
    expect(avatar.height, avatar.width);
    expect(avatar.right, lessThan(name.left));
  });
}
