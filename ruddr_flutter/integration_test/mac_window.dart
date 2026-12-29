// A404's check of a Mac's window (platform.md, *A Mac's window*): the app
// that macos/check_window.sh builds and check_window.swift drives, run when
// asked, never part of the app's suite or a land's check.
//
// It is the app itself in its own window (DesktopFrame, macos/Runner), on
// the made-up chats and pages the tests use, with one page of its own whose
// first line starts at its very top. The driver sends it the system's own
// clicks, drags and keys. It says on its output, in lines that start
// `A404 `, what the driver can't see from outside, and takes what to show
// from its input, a line each:
//
//   call <ms>      calls you to the chat open here, on the stream the
//                  server's calls come on, with the time the driver sent
//                  it: it says how much later the app had the system show
//                  it, as it does with its window closed alone;
//   dock           shows the page beside its chat;
//   whole          gives the page the whole window;
//   chat           shows the chat alone;
//   where          says where to click, in the window's points from its top
//                  left: the list's head's empty part and its +, and, with
//                  a page showing, its head's empty part, its Expand or
//                  Collapse, and the head's foot, where the page's first
//                  line begins;
//   state          says which chat is open, whether a new one is, how much
//                  of the window the page has, how far the lights reach,
//                  whether the server was last told that the app is in
//                  front, and the app's life cycle.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/mentions.dart' show ChatNames;
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/window_bar.dart' show WindowDrag;
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../test/support/decision_fixtures.dart' show DecisionsPage;
import '../test/support/fixtures.dart' show Projects;
import '../test/support/heads.dart';
import '../test/support/page_fixtures.dart' show PagesPage;

/// A page whose first line starts at its top left, right under the head.
const _page = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Decisions page</title>
<style>body { margin: 0; font: 16px/1.4 system-ui, sans-serif; } p { margin: 0 0 12px; }</style>
</head><body>
<p>The first line of this page starts at its very top and goes on for a while.</p>
<p>The second one is under it.</p>
</body></html>
''';

void _say(String what) => stdout.writeln('A404 $what');

/// The system's notifications, which say how late each call that would show
/// came: its title is when the driver sent it.
class _ToldCalls implements SystemNotifications {
  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) async {
    final sent = int.parse(call.title!);
    _say('late ${DateTime.now().millisecondsSinceEpoch - sent}');
  }

  @override
  Future<List<NotifiedCall>> showing() async => const [];

  @override
  Future<void> remove(int id) async {}

  @override
  Stream<OpenedCall> get opened => const Stream.empty();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final frame = await DesktopFrame.start();
  final chat = PagesPage.chat.id;
  final backend = FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      chat: [PagesPage.card],
    },
    pages: [PagesPage.page],
    pageViews: const {PagesPage.id: PagesPage.v1Bare},
    pageFiles: {(PagesPage.id, 1, PagesPage.file): utf8.encode(_page)},
  );
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend),
        windowFrameProvider.overrideWithValue(frame),
        systemNotificationsProvider.overrideWithValue(_ToldCalls()),
      ],
      child: const RuddrApp(),
    ),
  );
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await frame.show();
  frame.lights!.addListener(() => _say('lights ${frame.lights!.value}'));
  final app = ProviderScope.containerOf(_first((it) => it is RuddrApp)!);
  final panel = app.read(sidePanelProvider.notifier);
  void openChat() => app.read(openChatIdProvider.notifier).open(chat);
  openChat();
  _say('ready');
  var calls = 0;

  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    switch (line.split(' ')) {
      case ['call', final sent]:
        backend.call(
          Call(
            id: ++calls,
            item: CallItem(CallType.finished, chat),
            at: DateTime.now(),
            showAs: CallShow.notification,
            avatarSeed: PagesPage.chat.seed!,
            title: sent,
          ),
        );
      case ['dock']:
        openChat();
        panel.openPage(PagesPage.id);
        _say('done');
      case ['whole']:
        panel
          ..openPage(PagesPage.id)
          ..expand();
        _say('done');
      case ['chat']:
        panel.close();
        openChat();
        _say('done');
      case ['where']:
        _sayWhere();
      case ['state']:
        final side = app.read(sidePanelProvider);
        final page = !side.open ? 'none' : (side.whole ? 'whole' : 'docked');
        _say(
          'state chat=${app.read(openChatIdProvider)?.value} '
          'new=${app.read(newChatProvider) != null} '
          'page=$page '
          'lights=${frame.lights!.value} '
          'front=${backend.places.last.front} '
          'life=${WidgetsBinding.instance.lifecycleState?.name}',
        );
      default:
        _say('unknown $line');
    }
  }
}

/// The first element, from the window's top, whose widget [is_] so, under
/// [from] when given.
Element? _first(bool Function(Widget widget) is_, {Element? from}) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (is_(element.widget)) {
      found = element;
    } else {
      element.visitChildren(visit);
    }
  }

  visit(from ?? WidgetsBinding.instance.rootElement!);
  return found;
}

void _sayWhere() {
  final spots = <String, Offset>{};
  bool glyph(Widget widget, List<GlyphData> of) =>
      widget is Glyph && of.contains(widget.data);
  final rail = _first((it) => it is Rail);
  final list = rail == null
      ? null
      : _first((it) => it is WindowDrag, from: rail);
  if (list != null) {
    spots['list-empty'] = emptyUnder(list);
    if (_first((it) => glyph(it, [Glyphs.plus]), from: list) case final plus?) {
      spots['list-plus'] = rectOf(plus).center;
    }
  }
  final side = _first((it) => it is SidePanelView);
  final page = side == null
      ? null
      : _first((it) => it is WindowDrag, from: side);
  if (page != null) {
    spots['page-empty'] = emptyUnder(page);
    spots['page-line'] = rectOf(page).bottomLeft;
    if (_first((it) => glyph(it, [Glyphs.expand, Glyphs.collapse]), from: page)
        case final button?) {
      spots['page-button'] = rectOf(button).center;
    }
  }
  for (final MapEntry(key: name, value: at) in spots.entries) {
    _say('at $name ${at.dx.toStringAsFixed(1)} ${at.dy.toStringAsFixed(1)}');
  }
  _say('done');
}
