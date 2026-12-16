import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';
import 'pngs.dart';

/// The decisions page's phone (`design/decisions/index.html`, the phone),
/// in its own words: Shell P13, the shell's question about the phone,
/// opened from Needs you, swiped one option per screen and answered. Its
/// question, its options and your answer are the shell page's.
abstract final class PhoneDecisionPage {
  /// Shell P13, in Design pages, its agent waiting since the card state's
  /// 14:31.
  static final p13 = Decision(
    id: const DecisionId(13),
    project: Projects.kestrel.id,
    topic: 'shell',
    code: 'p13',
    chat: DecisionsPage.designPages.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 31),
  );

  static const p13Question = 'How does the phone navigate?';

  /// P13's sixteen captures: both options, on Home and in a chat, at the
  /// shell's 412 and a narrow Android's 360, light and dark.
  static final p13Captures = [
    for (final option in ['a', 'b'])
      for (final state in ['home', 'chat'])
        for (final width in [412, 360])
          for (final theme in ['dark', 'light'])
            '$option.$state.$width.$theme.png',
  ];

  /// P13 as its agent opened it, v1.
  static final p13View = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: p13Question),
      DecisionBlock(
        id: 'ctx',
        text:
            'The phone does everything but deep review, so it needs the same '
            'areas as the desktop.',
      ),
      DecisionBlock(
        id: 'A',
        title: 'Home is the only root',
        text:
            'Needs you, then chats, with GitHub, Notes and Machine at its '
            'foot. No bottom tabs.',
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: 'Bottom tabs',
        text:
            'Home, Needs you, GitHub and Machine, one tap apart from '
            'anywhere.',
      ),
    ],
    captures: p13Captures,
  );

  /// Your answer of A at 14:33, approving it as drawn.
  static final p13Answer = DecisionEntry(
    id: 'n1',
    kind: DecisionEntryKind.answer,
    at: DateTime(2026, 11, 6, 14, 33),
    version: 1,
    options: const ['A'],
    text: 'As drawn.',
  );

  /// P13 once your answer went, before its agent settles it.
  static final p13Answered = p13View.copyWith(thread: [p13Answer]);

  /// The coordinator's reply to your answer, at 14:34.
  static final p13Reply = DecisionEntry(
    id: 'n2',
    kind: DecisionEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 34),
    text:
        'Settled as drawn: Home is the only root, with Needs you and then the '
        'list. Chats or Projects, the inbox, the filter and + stay in the app '
        'bar, the machine is one line at the foot, and there are no bottom '
        'tabs.',
  );

  /// P13 settled on A at 14:34, as the page's Answered draws it: your
  /// answer, the coordinator's reply under it, and the settle. Only A's
  /// captures stay.
  static final p13Settled = DecisionView(
    version: 1,
    blocks: p13View.blocks,
    captures: [
      for (final name in p13Captures)
        if (name.startsWith('a.')) name,
    ],
    thread: [
      p13Answer,
      p13Reply,
      DecisionEntry(
        kind: DecisionEntryKind.settle,
        at: DateTime(2026, 11, 6, 14, 34),
        options: const ['A'],
      ),
    ],
  );

  /// P13's card in Design pages, at its open time.
  static final p13Card = DecisionCard(
    id: 'decision:13',
    at: DateTime(2026, 11, 6, 14, 31),
    decision: p13.id,
  );

  /// Design pages' thread as the page's phone has it: the coordinator's
  /// message, then P13's card.
  static final designPagesThread = <ThreadItem>[
    AgentMessage(
      id: 'two-options',
      at: DateTime(2026, 11, 6, 14, 31),
      text: 'Two options for the phone, captured at two widths.',
    ),
    p13Card,
  ];

  /// The card state's decisions, P13 in P8's place.
  static final decisions = [
    for (final each in DecisionsPage.decisions)
      if (each.id != DecisionsPage.p8.id) each,
    p13,
  ];

  /// P13 the one decision waiting on you, beside Observações's question
  /// and screen check, which its agent goes on without.
  static final p13Alone = [
    DecisionsPage.observacoesQuestion,
    DecisionsPage.screenCheck,
    p13,
  ];

  /// P13's captures, painted as their names say, once.
  static final p13CaptureBytes = {
    for (final name in p13Captures) name: phoneCaptureOf(name),
  };

  /// A backend with the card state's chats and P13's [decisions], those
  /// above unless given, and each one's view, as [views] has it or else as
  /// the card state does, P13 as its agent opened it, with every capture
  /// painted, and the chats' [threads].
  static FakeBackend backend({
    List<Decision>? decisions,
    Map<DecisionId, DecisionView> views = const {},
    Map<ChatId, List<ThreadItem>> threads = const {},
  }) {
    final backend = DecisionsPage.backend(
      decisions: decisions ?? PhoneDecisionPage.decisions,
      views: {p13.id: p13View, ...views},
      threads: threads,
    );
    for (final MapEntry(key: name, value: bytes) in p13CaptureBytes.entries) {
      backend.setCapture(p13.id, name, bytes);
    }
    return backend;
  }

  /// P13's decisions with [decision] in its own's place.
  static List<Decision> decisionsWith(Decision decision) => [
    for (final each in decisions) each.id == decision.id ? decision : each,
  ];
}

/// One of P13's captures as its name says it, half its size, in shapes as
/// the page's sketches are (its `capP13`): the phone at its width, Home its
/// only root (A) or with bottom tabs (B), on Home or in a chat, in its
/// theme.
Uint8List phoneCaptureOf(String name) {
  final capture = Capture.of(name)!;
  final width = capture.width.toDouble();
  final height = capture.width == 412 ? 915.0 : 800.0;
  final tabs = capture.option == 'b';
  final dark = capture.theme == 'dark';
  // The page's capture colours (`--cl-*`, `--cd-*`): ground, surface, line,
  // ink, second ink, accent and your bubble's.
  final ground = dark ? const Color(0xFF0C0D0F) : const Color(0xFFFFFFFF);
  final surface = dark ? const Color(0xFF18191D) : const Color(0xFFF1F1F4);
  final line = dark ? const Color(0xFF25262C) : const Color(0xFFE2E3E8);
  final ink = dark ? const Color(0xFF3B3D46) : const Color(0xFFC3C5CD);
  final ink2 = dark ? const Color(0xFF646773) : const Color(0xFF8E909B);
  const accent = Color(0xFFF7A400);
  final mine = dark ? const Color(0xFF232429) : const Color(0xFFE6E6EA);
  final pixels = Pixels((width / 2).round(), (height / 2).round());
  void box(
    double left,
    double top,
    double across,
    double down,
    Color color, [
    double radius = 0,
  ]) => pixels.fill(
    Rect.fromLTWH(left / 2, top / 2, across / 2, down / 2),
    color,
    radius: radius / 2,
  );
  void dot(double x, double y, double radius, Color color) =>
      box(x - radius, y - radius, 2 * radius, 2 * radius, color, radius);
  void row(double top, [Color? avatar]) {
    dot(34, top + 20, 17, avatar ?? ink);
    box(62, top + 9, width * .42, 11, ink2, 5);
    box(62, top + 27, width * .56, 9, line, 4);
  }

  final foot = tabs ? 68.0 : 0.0;
  final bottom = height - 22 - foot;
  box(0, 0, width, height, ground);
  box(18, 11, 34, 9, ink2, 4);
  box(width - 66, 11, 48, 9, ink, 4);
  if (capture.state == 'home') {
    box(16, 44, 74, 17, ink2, 7);
    box(102, 44, 72, 17, ink, 7);
    for (var button = 0; button < 3; button++) {
      box(width - 40 - button * 38, 42, 20, 20, ink, 6);
    }
    box(16, 88, 72, 9, ink, 4);
    row(104);
    row(156, ink2);
    box(16, 216, 92, 9, ink, 4);
    row(232);
    box(16, 292, width - 32, 1.5, line);
    for (var top = 302.0; top + 52 < bottom - (tabs ? 6 : 66); top += 54) {
      row(top);
    }
    if (!tabs) {
      box(12, bottom - 56, width - 24, 42, surface, 10);
      for (var figure = 0; figure < 5; figure++) {
        box(28 + figure * ((width - 56) / 5), bottom - 40, 34, 10, ink, 5);
      }
    }
  } else {
    box(16, 46, 12, 14, ink2, 3);
    dot(52, 53, 14, ink);
    box(76, 42, 110, 12, ink2, 5);
    box(76, 58, 70, 8, line, 4);
    box(16, 78, width - 32, 1.5, line);
    box(width * .34, 98, width * .6, 54, mine, 16);
    box(16, 168, width * .7, 72, surface, 16);
    box(16, 256, width * .78, 168, surface, 14);
    box(28, 300, width * .78 - 24, 30, ground, 6);
    box(28, 336, width * .78 - 24, 30, ground, 6);
    box(28, 380, 96, 26, accent, 6);
    box(width * .42, 440, width * .52, 48, mine, 16);
    box(8, bottom - 62, width - 16, 50, line, 18);
  }
  if (tabs) {
    box(0, height - 22 - foot, width, foot, surface);
    final tab = width / 4;
    for (var each = 0; each < 4; each++) {
      final middle = each * tab + tab / 2;
      box(
        middle - 11,
        height - 22 - foot + 12,
        22,
        22,
        each == 0 ? accent : ink,
        6,
      );
      box(middle - 20, height - 22 - foot + 42, 40, 7, ink2, 3);
    }
  }
  box(width / 2 - 54, height - 12, 108, 4, ink2, 2);
  return pixels.png;
}
