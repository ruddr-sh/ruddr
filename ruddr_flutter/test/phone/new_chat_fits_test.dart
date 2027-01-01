import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart'
    show PhoneAppBar, ScreenHeadRule;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show NameThenProject;
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ChatMenuButton;
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';

import '../shell/agent_card_test.dart' show chooseAgent;
import '../shell/new_chat_runs_on_test.dart' show tapInCard;
import '../support/app.dart';
import '../support/motion.dart';
import '../support/new_chat_card.dart';
import '../support/new_chat_start.dart' show sendOnPhone;
import '../support/phone.dart';
import 'new_chat_name_test.dart' show nameNewChat, newChatName;

// A new chat's screen on the phone (phone.md, *New chat*; A820; the owner,
// 2026-12-31: "on a new chat in mobile, we can move the project selector to
// the first row … This will make the box fit even with the keyboard opened"):
// one row at its head, its project's chip after its name, the two sharing its
// room; and its card, the line under it and the box whole over the keyboard.

/// The room the owner's phone gives the app between its bars, and how tall its
/// keyboard stands.
const _owners = Size(412, 861);
const _keyboard = 330.0;

/// The phone's least width the app is drawn for.
const _narrow = Size(320, 861);

/// What [finder] finds on the chat's screen.
Finder _onChat(Finder finder) =>
    find.descendant(of: find.byType(ChatScreen), matching: finder);

/// The words the chip says, as they're laid out.
RenderParagraph _projectsWords(WidgetTester tester, String name) => tester
    .renderObject(find.descendant(of: newChatChip, matching: find.text(name)));

/// How the new chat's name, given as [name], and its project's, [project],
/// share the head: whether each ends in …, whether the name keeps to half the
/// room, and whether the chip stands after it, inside the head.
({bool nameCut, bool projectCut, bool half, bool apart, bool inside}) _shared(
  WidgetTester tester, {
  required String name,
  required String project,
}) {
  final words = tester.renderObject<RenderParagraph>(newChatName(name));
  final head = tester.getRect(_onChat(find.byType(NameThenProject)));
  final named = tester.getRect(newChatName(name));
  final chip = tester.getRect(newChatChip);
  return (
    nameCut: words.didExceedMaxLines,
    projectCut: _projectsWords(tester, project).didExceedMaxLines,
    half: named.width <= head.width / 2,
    apart: chip.left >= named.right,
    inside: chip.right <= head.right,
  );
}

/// The head as its chat starts: how many chips still fold in it, whether what
/// shows of them ends before ⋮, and whether the chat's [name] reads whole, and
/// how wide it is.
({int chips, bool before, bool whole, double width}) _leaving(
  WidgetTester tester,
  String name,
) {
  final more = tester.getRect(_onChat(find.byType(ChatMenuButton))).left;
  final words = _onChat(
    find.descendant(of: find.byType(ChatName), matching: find.text(name)),
  );
  final chips = newChatChip.evaluate().length;
  return (
    chips: chips,
    before:
        chips == 0 ||
        tester
                .getRect(
                  find
                      .ancestor(
                        of: newChatChip,
                        matching: find.byType(ClipRect),
                      )
                      .first,
                )
                .right <=
            more,
    whole: !tester.renderObject<RenderParagraph>(words).didExceedMaxLines,
    width: tester.getSize(words).width,
  );
}

/// Whether the card and the line under it stand whole between the head and the
/// box, with nothing to scroll, and the box over the keyboard.
({double scrolls, bool under, bool lineWhole, bool boxWhole}) _fits(
  WidgetTester tester,
) {
  final box = tester.getRect(_onChat(find.byType(Composer)));
  final line = tester.getRect(
    find.text("Your first message starts this chat's agent."),
  );
  final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  return (
    scrolls: newChatScrolls(tester),
    under:
        tester.getRect(newChatCard).top >=
        tester.getRect(_onChat(find.byType(PhoneAppBar))).bottom,
    lineWhole:
        line.top >= tester.getRect(newChatCard).bottom &&
        line.bottom <= box.top,
    boxWhole: box.bottom <= screen - _keyboard,
  );
}

void main() {
  group('Given a new chat on the phone,', () {
    testWidgets('when it opens, '
        "then its project's chip stands on its name's line, after it (A820).", (
      tester,
    ) async {
      await openNewChatOnPhone(tester, NewChatOn.backend());

      final name = tester.getRect(newChatName('New chat'));
      final chip = tester.getRect(newChatChip);
      // In the app's own points, which the phone draws larger.
      final head = tester.renderObject<RenderBox>(find.byType(NameThenProject));
      final gap =
          head.globalToLocal(chip.topLeft).dx -
          head.globalToLocal(name.topRight).dx;
      expect(
        (
          line: (chip.center.dy - name.center.dy).abs() < 1,
          apart: (gap - NameThenProject.gap).abs() < 0.01,
        ),
        (line: true, apart: true),
      );
    });

    testWidgets("when Larch is chosen from its chip's menu, "
        'then the chip says Larch.', (tester) async {
      await openNewChatOnPhone(tester, NewChatOn.backend());

      await chooseNewChatsProject(tester, 'Larch');

      expect(
        find.descendant(of: newChatChip, matching: find.text('Larch')),
        findsOneWidget,
      );
    });

    testWidgets("when No project is chosen from its chip's menu, "
        'then the chip says No project.', (tester) async {
      await openNewChatOnPhone(tester, NewChatOn.backend());

      await chooseNewChatsProject(tester, 'No project');

      expect(
        find.descendant(of: newChatChip, matching: find.text('No project')),
        findsOneWidget,
      );
    });
  });

  group('Given a new chat in a project with a long name,', () {
    const name = 'Count the free berths before the regatta';
    final project = NewChatOn.tideTables.name;

    testWidgets(
      'when you give it a long name on a phone 320 wide, '
      'then the two share the head, each ending in …, the name in half of it at the most (A649).',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _narrow);
        await chooseNewChatsProject(tester, project);

        await nameNewChat(tester, name);
        await settle(tester);

        expect(_shared(tester, name: name, project: project), (
          nameCut: true,
          projectCut: true,
          half: true,
          apart: true,
          inside: true,
        ));
      },
    );

    testWidgets(
      'when you give it a long name on a phone 320 wide at its largest text, '
      'then the two share the head, each ending in …, the name in half of it at the most (A649).',
      (tester) async {
        setTextScale(tester, largestText);
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _narrow);
        await chooseNewChatsProject(tester, project);

        await nameNewChat(tester, name);
        await settle(tester);

        expect(_shared(tester, name: name, project: project), (
          nameCut: true,
          projectCut: true,
          half: true,
          apart: true,
          inside: true,
        ));
      },
    );

    testWidgets(
      'when it opens on a phone, left as New chat, '
      "then its name reads whole, and its project's takes the rest of the head, ending in ….",
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _narrow);
        await chooseNewChatsProject(tester, project);

        final head = tester.getRect(_onChat(find.byType(NameThenProject)));
        expect(
          (
            name: tester
                .renderObject<RenderParagraph>(newChatName('New chat'))
                .didExceedMaxLines,
            project: _projectsWords(tester, project).didExceedMaxLines,
            toTheEnd: tester.getRect(newChatChip).right == head.right,
          ),
          (name: false, project: true, toTheEnd: true),
        );
      },
    );
  });

  group('Given a new chat on the phone in pebble_sync,', () {
    testWidgets('when its first message starts its agent, '
        'then its head has the project under its name, and no chip.', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, NewChatOn.backend());

      await sendOnPhone(tester);
      await settle(tester);

      final name = tester.getRect(_onChat(find.byType(ChatName)));
      final project = tester.getRect(
        find.descendant(
          of: _onChat(find.byType(PhoneAppBar)),
          matching: find.text('pebble_sync'),
        ),
      );
      expect(
        (
          under: project.top >= name.bottom,
          inLine: project.left == name.left,
          chips: newChatChip.evaluate().length,
        ),
        (under: true, inLine: true, chips: 0),
      );
    });

    testWidgets('when its first message starts its agent, '
        'then nothing under its head moves, frame by frame (A820).', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, NewChatOn.backend());
      double foot() => tester.getRect(_onChat(find.byType(ScreenHeadRule))).top;
      final stood = foot();

      await sendOnPhone(tester);
      final frames = await eachFrame(tester, motionLimit * 2, foot);

      expect(frames.toSet(), {stood});
    });

    testWidgets(
      'when its first message starts its agent, '
      'then its name rises a step each frame as its project opens under it.',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend());
        await sendOnPhone(tester);
        await framesUntilFound(tester, _onChat(find.byType(ChatName)));

        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(_onChat(find.byType(ChatName))).top,
        );

        expect(tops, stepsEachFrameTo(tops.last));
        expect(tops.last, lessThan(tops.first));
      },
    );

    testWidgets('when its first message starts its agent, '
        'then its chip folds away, a step each frame (motion.md).', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, NewChatOn.backend());
      await sendOnPhone(tester);
      await framesUntilFound(tester, _onChat(find.byType(ChatName)));

      final widths = await eachFrame(
        tester,
        motionLimit,
        () => newChatChip.evaluate().isEmpty
            ? null
            : tester
                  .getSize(
                    find
                        .ancestor(
                          of: newChatChip,
                          matching: find.byType(ClipRect),
                        )
                        .first,
                  )
                  .width,
      );

      expect(widths, fadesEachFrameAway);
    });
  });

  group('Given a new chat on a phone 320 wide, in a project with a long name,', () {
    testWidgets(
      'when you name it I and its first message starts its agent, '
      'then in every frame its chip folds away before ⋮, and its name reads whole (A820).',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _narrow);
        await chooseNewChatsProject(tester, NewChatOn.tideTables.name);
        await nameNewChat(tester, 'I');
        await settle(tester);
        await sendOnPhone(tester);
        await framesUntilFound(tester, _onChat(find.byType(ChatMenuButton)));

        final frames = [
          _leaving(tester, 'I'),
          ...await eachFrame(tester, motionLimit, () => _leaving(tester, 'I')),
        ];

        expect(tester.takeException(), isNull);
        expect(frames.first.chips, 1);
        expect([
          for (final frame in frames) (frame.before, frame.whole),
        ], everyElement((true, true)));
      },
    );

    testWidgets(
      'when you give it a long name and its first message starts its agent, '
      'then in every frame its chip folds away before ⋮, and its name never narrows (A820).',
      (tester) async {
        const name = 'Count the free berths before the regatta';
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _narrow);
        await chooseNewChatsProject(tester, NewChatOn.tideTables.name);
        await nameNewChat(tester, name);
        await settle(tester);
        final stood = tester.getSize(newChatName(name)).width;
        await sendOnPhone(tester);
        await framesUntilFound(tester, _onChat(find.byType(ChatMenuButton)));

        final frames = [
          _leaving(tester, name),
          ...await eachFrame(tester, motionLimit, () => _leaving(tester, name)),
        ];

        expect(tester.takeException(), isNull);
        expect(frames.first.chips, 1);
        expect([for (final frame in frames) frame.before], everyElement(true));
        expect([
          for (final frame in frames) frame.width,
        ], everyElement(greaterThanOrEqualTo(stood - 0.01)));
      },
    );
  });

  group('Given a new chat on a phone 412 × 861, its keyboard 330 tall,', () {
    testWidgets(
      'when the keyboard comes up over it on Claude, '
      'then its card, the line under it and the box stand whole, with nothing to scroll (A820).',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);

        await raiseKeyboard(tester, _keyboard);
        await settle(tester);

        expect(_fits(tester), (
          scrolls: 0.0,
          under: true,
          lineWhole: true,
          boxWhole: true,
        ));
      },
    );

    testWidgets(
      'when Codex is chosen in its card and the keyboard comes up, '
      'then its card, the line under it and the box stand whole, with nothing to scroll (A820).',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
        await chooseAgent(tester, 'Codex');

        await raiseKeyboard(tester, _keyboard);
        await settle(tester);

        expect(_fits(tester), (
          scrolls: 0.0,
          under: true,
          lineWhole: true,
          boxWhole: true,
        ));
      },
    );

    testWidgets(
      'when Antigravity is chosen in its card and the keyboard comes up, '
      'then its card, the line under it and the box stand whole, with nothing to scroll (A820).',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
        await chooseAgent(tester, 'Antigravity');

        await raiseKeyboard(tester, _keyboard);
        await settle(tester);

        expect(_fits(tester), (
          scrolls: 0.0,
          under: true,
          lineWhole: true,
          boxWhole: true,
        ));
      },
    );

    testWidgets(
      'when Grok 4.6 is picked in its card and the keyboard comes up, '
      'then its card, the line that it becomes your default and the box stand whole, with nothing to scroll (A820).',
      (tester) async {
        await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
        await chooseAgent(tester, 'Grok');
        await tapInCard(tester, 'Grok 4.6');

        await raiseKeyboard(tester, _keyboard);
        await settle(tester);

        expect(_fits(tester), (
          scrolls: 0.0,
          under: true,
          lineWhole: true,
          boxWhole: true,
        ));
      },
    );
  });
}
