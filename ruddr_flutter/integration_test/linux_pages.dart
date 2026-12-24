// A485's look at pages and sites on Linux (platform.md, *How people get it*):
// the app that linux/webkit/try.sh builds and drives, run when asked, never
// part of the app's suite or a land's check.
//
// It is the app itself in its own window, on the made-up chats and pages the
// tests use, with the WebKit it carries, as main.dart gives it. It opens an
// agent's page with a note on it, then a site that it serves itself, and says
// what came of each on its output, in lines that start `A485 `:
//
//   A485 <what>: <what came of it>
//
// and asks its driver, which answers `done` on its input, for what only it can
// do:
//
//   A485 do look <name>       a picture of the screen;
//   A485 do click <x> <y>     a click there, in the window's own pixels;
//   A485 do type <words>      the words on the keyboard.
//
// Where a page's sandbox is refused, it says the words its place shows, and
// where the page went instead. Then it ends by itself.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show panelOwnerProvider, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/linux_web_kit.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart'
    show launchLinkProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_life.dart' show SiteLife;
import 'package:ruddr_flutter/src/shell/page_views.dart';
import 'package:ruddr_flutter/src/shell/pages_elsewhere.dart'
    show PagesElsewhere;
import 'package:ruddr_flutter/src/shell/theme_choice.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../test/support/page_fixtures.dart' show PagesPage;

void _say(String what, Object? came) => stdout.writeln('A485 $what: $came');

final _answers = StreamIterator(
  stdin.transform(utf8.decoder).transform(const LineSplitter()),
);

/// Asks the driver for [what], and waits until it's done; false when it
/// does none.
Future<bool> _do(String what) async {
  stdout.writeln('A485 do $what');
  return await _answers.moveNext() && _answers.current == 'done';
}

/// The site it serves: how many times it was opened, by a cookie; the scheme
/// it draws in; what you type in it; and a link and a script that each ask
/// for a window. Its title says all of it.
const _site = '''
<!doctype html><meta charset="utf-8"><title>…</title>
<style>body{margin:0;height:100vh;display:grid;grid-template-rows:1fr 1fr 1fr;
font:20px sans-serif;color-scheme:light dark}
a,button,input{border:0;display:grid;place-items:center;font:inherit;color:#fff}
a{background:#0a7d3c}button{background:#e8a400}input{background:#c2185b}
</style>
<a href="/window" target="_blank">A link to a new window</a>
<button onclick="window.open('/window')">A script's window</button>
<input placeholder="Type here">
<script>
const kept = Number((document.cookie.match(/kept=([0-9]+)/) ?? [0, 0])[1]) + 1;
document.cookie = `kept=\${kept}; max-age=86400`;
const dark = matchMedia('(prefers-color-scheme: dark)');
const typed = document.querySelector('input');
const tell = () => document.title =
  `opened \${kept}, \${dark.matches ? 'dark' : 'light'}, typed '\${typed.value}'`;
dark.addEventListener('change', tell);
typed.addEventListener('input', tell);
let ticks = 0;
setInterval(() => fetch('/tick/' + document.visibilityState + '/' + ticks++), 100);
tell();
</script>
''';

const _window = '''
<!doctype html><meta charset="utf-8"><title>…</title>
<body>A window of its own
<script>
document.title = opener ? 'a window, with its opener' : 'a window, on its own';
</script>
''';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final passed = Stopwatch()..start();
  final frame = await DesktopFrame.start();
  final webKit = LinuxWebKit(
    executable: Platform.resolvedExecutable,
    keeps: '${Platform.environment['HOME']}/.local/state/ruddr/pages',
    home: Platform.environment['HOME'],
  );
  final site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final ticks = <String>[];
  site.listen((request) async {
    final path = request.uri.pathSegments;
    if (path.firstOrNull == 'tick') {
      ticks.add(path[1]);
    } else {
      request.response.headers.contentType = ContentType.html;
      request.response.write(path.firstOrNull == 'window' ? _window : _site);
    }
    await request.response.close();
  });
  final app = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(PagesPage.backend(view: PagesPage.v1)),
      windowFrameProvider.overrideWithValue(frame),
      linuxWebKitProvider.overrideWithValue(webKit),
      launchLinkProvider.overrideWithValue((
        url, {
        mode = LaunchMode.platformDefault,
      }) async {
        _say('in the browser', url.path);
        return true;
      }),
    ],
  );
  runApp(UncontrolledProviderScope(container: app, child: const RuddrApp()));
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await frame.show();
  _say('the window', 'shows, ${passed.elapsedMilliseconds} ms');
  final refused = await webKit.answer;
  _say('the sandbox', switch (refused) {
    null => 'holds, ${passed.elapsedMilliseconds} ms',
    final refused => '${refused.words} ${refused.command ?? ''}'.trim(),
  });

  app.read(openChatIdProvider.notifier).open(PagesPage.chat.id);
  await WidgetsBinding.instance.endOfFrame;
  passed.reset();
  app.read(sidePanelProvider.notifier).openPage(PagesPage.id);
  if (refused != null) {
    await _until("the page's place", () => _reads(PagesElsewhere.opened));
    await _rests();
    await _do('look refused');
    // Allowed while the app is open, it draws the page in its words' place as
    // the window comes to the front.
    if (!await _do('allow')) return _ends();
    passed.reset();
  }

  // The page, and the note on it.
  final owner = app.read(panelOwnerProvider);
  await _until(
    'the page',
    () =>
        app.read(pageViewsProvider).shownOf(owner, PagesPage.id)?.shown != null
        ? 'drew, ${passed.elapsedMilliseconds} ms'
        : null,
  );
  await _until('its notes', () {
    final put = app.read(pageViewsProvider).shownOf(owner, PagesPage.id)?.put;
    return put == null || put.notes.isEmpty ? null : '${put.notes.length} put';
  });
  await _rests();
  await _do('look page');

  // The site, and what it tells.
  final at = Uri.parse('http://127.0.0.1:${site.port}/');
  final live = app.read(livePagesProvider.notifier);
  LivePage? current() =>
      app.read(livePagesProvider).currentOf(PagesPage.chat.id);
  SiteLife? life() => switch (current()) {
    final page? => live.lifeOf(page.id),
    null => null,
  };
  void open(Uri url) => openLivePage(app.read, url, from: PagesPage.chat.id);
  String? titled(String part) => switch (current()?.title) {
    final title? when title.contains(part) => title,
    _ => null,
  };
  open(at);
  await _until('a site', () => titled('opened'));
  await _rests();
  await _do('look site');

  // In the app's theme, as you turn it to Light, then to Dark.
  app.read(themeChoiceProvider.notifier).turn();
  await _until('a site in Light', () => titled('light'));
  app.read(themeChoiceProvider.notifier).turn();
  await _until('a site in Dark', () => titled('dark'));

  // Its thirds: the link, the script's window, the field.
  Future<void> click(int third) async {
    final view = _viewOf();
    if (view == null) return _say('a click', 'found no view');
    final to = Offset(
      view.left + view.width / 2,
      view.top + view.height * (2 * third - 1) / 6,
    );
    await _do('click ${to.dx.round()} ${to.dy.round()}');
  }

  await click(3);
  await _do('type Ruddr');
  await _until('what you type', () => titled("typed 'Ruddr'"));

  // The app's key, pressed in the page, which hands it back.
  await _do('press ctrl+shift+l');
  await _until("the app's key in a site", () => titled('light'));

  final first = current()!.id;
  await click(1);
  await _until(
    "a link's window",
    () => current()?.id == first ? null : titled('a window'),
  );
  await _rests();
  await _do('look window');
  app.read(livePagesProvider.notifier).show(first);
  await _rests();
  await click(2);
  await _until(
    "a script's window",
    () => current()?.id == first ? null : titled('a window'),
  );

  // Away, it rests.
  ticks.clear();
  await Future<void>.delayed(const Duration(seconds: 3));
  final rested = ticks.length < 10 && !ticks.contains('visible');
  _say(
    'away for 3 s',
    '${rested ? '' : 'NO, '}${ticks.length} ticks of 30, '
        '${{...ticks}.join(' and ')}',
  );

  // Why a page didn't come.
  for (final (name, url) in [
    ('no such name', Uri.parse('http://nowhere.invalid/')),
    ('nobody there', Uri.parse('http://127.0.0.1:${await _closed()}/')),
    ('its certificate', Uri.parse('https://127.0.0.1:${await _signed()}/')),
  ]) {
    open(url);
    await _until(name, () => life()?.failure?.reason);
  }
  open(Uri.parse('https://example.com/'));
  await _until('a site over HTTPS', () => titled('Example'));
  await _rests();
  await _do('look https');
  _say('its memory', '${ProcessInfo.currentRss ~/ (1 << 20)} MB');
  await _ends();
}

/// The port of a site over HTTPS whose certificate, the driver's in
/// CERTIFICATE, only it stands for.
Future<int> _signed() async {
  final folder = Platform.environment['CERTIFICATE'];
  final site = await HttpServer.bindSecure(
    InternetAddress.loopbackIPv4,
    0,
    SecurityContext()
      ..useCertificateChain('$folder/certificate.pem')
      ..usePrivateKey('$folder/key.pem'),
  );
  // A browser that takes none of it closes each as it comes.
  site.listen((request) => request.response.close(), onError: (_) {});
  return site.port;
}

/// A port that nobody listens on.
Future<int> _closed() async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = server.port;
  await server.close();
  return port;
}

/// Where the web view stands in the window.
Rect? _viewOf() {
  Rect? found;
  _look((element) {
    if (element.widget is Texture) {
      final box = element.renderObject! as RenderBox;
      found = box.localToGlobal(Offset.zero) & box.size;
    }
  });
  return found;
}

/// [words], once the window says them.
String? _reads(String words) {
  String? found;
  _look((element) {
    if (element.widget case Text(:final data) when data == words) found = data;
  });
  return found;
}

/// Hands [at] everything in the window, in turn.
void _look(void Function(Element element) at) {
  void visit(Element element) {
    at(element);
    element.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
}

/// Says [what] came once [came] gives it, or that it didn't in 30 s.
Future<void> _until(String what, Object? Function() came) async {
  final passed = Stopwatch()..start();
  while (passed.elapsed < const Duration(seconds: 30)) {
    if (came() case final came?) return _say(what, came);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  _say(what, 'NO, not in 30 s');
}

/// The window's last frames, and its page's.
Future<void> _rests() => Future<void>.delayed(const Duration(seconds: 2));

Future<void> _ends() async {
  await stdout.flush();
  exit(0);
}
