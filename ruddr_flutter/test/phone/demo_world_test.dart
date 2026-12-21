import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart' show renderedOf;
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// The demo's world (phone.md, *A demo*; design page 100, *The demo*; A389):
// Home on atlas, harbor and tide, its six chats in the list's order, each
// with a few turns, Onboarding's page with its note's thread, and two
// decisions, every time made from the clock as the demo opens, and no
// address in it that would reach outside the phone.

/// Starts the app on the phone at its drawing's size, in [brightness], on
/// the demo's backend, its world made [at] that time, the clock moving on
/// from there, its pages on [web] when given, and lets its first lists
/// come. A chat at work moves for as long as it works, so nothing here
/// waits for Home to come to rest.
Future<DemoBackend> showDemo(
  WidgetTester tester, {
  required DateTime at,
  required Brightness brightness,
  PageWeb? web,
}) async {
  setSystemBrightness(tester, brightness);
  setPhoneDrawingSize(tester);
  final clock = drawingClock(at);
  final backend = DemoBackend(clock: clock);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock,
    overrides: [if (web != null) pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  return backend;
}

/// Every Text under the row of the chat named [name], in order: its name
/// and project, its counts, its time and its line.
List<String> rowTexts(WidgetTester tester, String name) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: chatRowOf(name), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// How many times the open chat's screen draws [words], in a bubble, a
/// card or a line.
int onChat(String words) => find
    .descendant(
      of: find.byType(ChatScreen),
      matching: find.textContaining(words, findRichText: true),
    )
    .evaluate()
    .length;

/// The page's web side for Onboarding's welcome page: its file as its
/// elements render, and your note's step where the phone's view lays it.
FakePageWeb welcomeWeb() => FakePageWeb(
  rendered: {
    (
      DemoWorld.welcomePageId,
      1,
      DemoWorld.onboardingPageFile,
    ): renderedOf(const [
      (0, 'html', ''),
      (1, 'head', ''),
      (1, 'body', ''),
      (2, 'main', ''),
      (3, 'h1', 'Welcome to atlas'),
      (3, 'p', ''),
      (3, 'ol', ''),
      (4, 'li', 'Make a map.'),
      (4, 'li', 'Bring in a layer from a file you have.'),
      (4, 'li', 'Share it.'),
    ]),
  },
)..notePlaces['n1'] = const Rect.fromLTWH(24, 140, 320, 44);

/// Every text the world holds that the app draws or loads, by where it
/// is: each chat's name, project, folder and line, its Allow?s, its
/// thread's words and calls, the page's title, file and notes, its HTML,
/// and the decisions' questions, options, entries and captures' names.
Map<String, String> textsOf(DemoWorld world) => {
  for (final chat in world.chats) ...{
    '${chat.name}: name': chat.name,
    '${chat.name}: project': chat.project,
    '${chat.name}: folder': chat.folder ?? '',
    '${chat.name}: line': chat.latest ?? '',
    for (final approval in chat.approvals)
      '${chat.name}: Allow? ${approval.id}': approval.summary,
  },
  for (final MapEntry(key: chat, value: thread) in world.threads.entries)
    for (final item in thread)
      'thread ${chat.value}: ${item.id}': switch (item) {
        YourMessage(:final text) => text,
        AgentMessage(:final text) => text,
        Thinking(:final text) => text,
        ToolCall(:final summary, :final files) => [
          summary ?? '',
          ...?files,
        ].join(' '),
        _ => '',
      },
  'page: title': world.welcomePage.title ?? '',
  'page: file': world.welcomePage.file,
  for (final entry in world.welcomeView.thread)
    'page: ${entry.id}': [entry.words, entry.text, entry.path].join(' '),
  'page: html': DemoWorld.welcomeHtml,
  for (final decision in world.decisions)
    'decision ${decision.id.value}: question': decision.question,
  for (final MapEntry(key: id, value: view) in world.decisionViews.entries) ...{
    for (final block in view.blocks)
      'decision ${id.value}: ${block.id}': [
        block.title ?? '',
        block.text,
      ].join(' '),
    for (final entry in view.thread)
      'decision ${id.value}: ${entry.kind.name} ${entry.id}': entry.text ?? '',
    for (final capture in view.captures)
      'decision ${id.value}: capture': capture,
  },
};

/// What would reach outside the phone, wherever a text holds it: a
/// scheme a web view or a launcher opens, an address without one (`//`),
/// a host's www., a Markdown link or image, an e-mail, a CSS import or
/// url(), an HTML attribute that loads or links, spaced or not, a tag that
/// loads what it names, or a name on a public domain.
final outsideAddress = RegExp(
  r'\b(https?|ftp|file|data|javascript|mailto|tel|wss?|blob):|//|www\.|'
  r'\]\(|@[a-z0-9-]+\.[a-z]|@import|url\s*\(|'
  r'\b(href|src|srcset|action|formaction|poster|background|ping|cite)\s*=|'
  r'<\s*(link|script|iframe|frame|img|object|embed|base|video|audio|source|'
  r'track|form)\b|'
  r'\b[a-z0-9-]+\.(com|org|net|io|dev|sh|app|ai|co|me|page)\b',
  caseSensitive: false,
);

/// The bytes of each image named [name] that the decision's screen draws.
List<Uint8List> imagesOnDecision(WidgetTester tester, String name) => [
  for (final image in tester.widgetList<Image>(
    onDecision(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == name,
      ),
    ),
  ))
    switch (image.image) {
      ResizeImage(imageProvider: MemoryImage(:final bytes)) ||
      MemoryImage(:final bytes) => bytes,
      _ => Uint8List(0),
    },
];

void main() {
  readsSemantics();

  group('Given the demo opened at 14:31 on 21 December 2026, on the phone, light,', () {
    final at = DateTime(2026, 12, 21, 14, 31);

    testWidgets(
      'when Home shows, '
      'then its chats are Map tiles, Release notes, Docs pass, Onboarding, Search and Pricing table, those waiting on you first (needs-you/p2 E).',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        expect(focusLines(tester), [
          'Map tiles',
          'Release notes',
          'Docs pass',
          'Onboarding',
          'Search',
          'Pricing table',
        ]);
      },
    );

    testWidgets(
      'when Home shows, '
      'then each row reads its chat and its project, its counts, its time made from the clock and its line.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        expect(
          {
            for (final name in [
              'Map tiles',
              'Docs pass',
              'Release notes',
              'Onboarding',
              'Search',
              'Pricing table',
            ])
              name: rowTexts(tester, name),
          },
          {
            'Map tiles': [
              'Map tiles · atlas',
              '1',
              'now',
              'Allow? · npm test -- tiles',
            ],
            'Docs pass': [
              'Docs pass · harbor',
              '14:29',
              'Reading docs/setup.md',
            ],
            'Release notes': [
              'Release notes · tide',
              '1',
              '14:21',
              'Waiting for your answer.',
            ],
            'Onboarding': [
              'Onboarding · atlas',
              '14:06',
              'The welcome page is ready for you to look at.',
            ],
            'Search': ['Search · harbor', '13:53', 'Its change is in.'],
            'Pricing table': [
              'Pricing table · tide',
              'Yesterday',
              'Two layouts are ready, in light and dark.',
            ],
          },
        );
      },
    );

    testWidgets(
      'when Home shows, '
      "then Map tiles alone carries a dot, for its Allow?, which it counts on gold, as Release notes counts its decision waiting on you.",
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        expect(
          {
            for (final name in [
              'Map tiles',
              'Docs pass',
              'Release notes',
              'Onboarding',
              'Search',
              'Pricing table',
            ])
              name: '${dotOn(tester, name)?.name}, ${countsOn(tester, name)}',
          },
          {
            'Map tiles': 'need, gold 1',
            'Docs pass': 'null, ',
            'Release notes': 'null, gold 1',
            'Onboarding': 'null, ',
            'Search': 'null, ',
            'Pricing table': 'null, ',
          },
        );
      },
    );

    testWidgets(
      'when Map tiles opens, '
      'then its thread ends with its agent\'s fix and the Allow? for npm test -- tiles.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        await showChat(tester, DemoWorld.mapTilesId);

        expect(
          (
            words: onChat('the tile tests will tell'),
            allow: onChat('npm test -- tiles'),
          ),
          (words: 1, allow: 1),
        );
      },
    );

    testWidgets(
      'when Docs pass opens, '
      'then its thread shows your ask, and Codex\'s command running on docs/setup.md.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        await showChat(tester, DemoWorld.docsPassId);

        expect(
          (
            ask: onChat('fix whatever no longer matches the code'),
            command: onChat("sed -n '1,160p' docs/setup.md"),
          ),
          (ask: 1, command: 1),
        );
      },
    );

    testWidgets(
      'when Release notes opens, '
      'then its thread ends with its decision\'s card and its agent waiting for your answer.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        await showChat(tester, DemoWorld.releaseNotesId);

        expect(
          (
            card: onChat('How should the 2.4 notes be laid out?'),
            words: onChat('Waiting for your answer.'),
          ),
          (card: 1, words: 1),
        );
      },
    );

    testWidgets(
      'when Onboarding opens, '
      'then its thread ends with the welcome page\'s card, on docs/welcome.html, and its agent saying it\'s ready.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        await showChat(tester, DemoWorld.onboardingId);

        expect(
          (
            card: onChat('docs/welcome.html'),
            words: onChat('The welcome page is ready for you to look at.'),
          ),
          (card: 1, words: 1),
        );
      },
    );

    testWidgets('when Search opens, '
        'then its thread ends with Codex\'s reply and its change in.', (
      tester,
    ) async {
      await showDemo(tester, at: at, brightness: Brightness.light);

      await showChat(tester, DemoWorld.searchId);

      expect(
        (
          reply: onChat('Search now matches every word you type'),
          words: onChat('Its change is in.'),
        ),
        (reply: 1, words: 1),
      );
    });

    testWidgets(
      'when Pricing table opens, '
      'then its thread ends with Codex\'s two layouts ready, after its captures\' command.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        await showChat(tester, DemoWorld.pricingTableId);

        expect(
          (
            command: onChat('npm run captures -- pricing'),
            words: onChat('Two layouts are ready, in light and dark.'),
          ),
          (command: 1, words: 1),
        );
      },
    );

    testWidgets(
      'when Onboarding opens, and its page\'s card\'s Open page, Threads and your note are tapped, '
      'then the page\'s sheet holds your note and its agent\'s reply.',
      (tester) async {
        await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
          web: welcomeWeb(),
        );

        await showChat(tester, DemoWorld.onboardingId);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
        await openThreads(tester);
        await tester.tap(
          find.descendant(
            of: theSheet,
            matching: find.textContaining('Should this step say'),
          ),
        );
        await letPageSettle(tester);

        expect(
          (
            note: find
                .descendant(
                  of: theSheet,
                  matching: find.textContaining(
                    'Should this step say which files it takes?',
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
            reply: find
                .descendant(
                  of: theSheet,
                  matching: find.textContaining(
                    'GeoJSON and CSV',
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
          ),
          (note: 1, reply: 1),
        );
      },
    );

    testWidgets(
      'when Release notes\' decision opens over its chat, as its card opens it, '
      'then it waits on you with its question and its two options.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.releaseNotesId);

        openOverChat(
          tester,
          DemoWorld.releaseNotesLayoutId,
          DemoWorld.releaseNotesId,
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          [
            'How should the 2.4 notes be laid out?',
            'One list, newest first',
            'Grouped by area',
          ].map((words) => onDecision(find.text(words)).evaluate().length),
          [1, 1, 1],
        );
      },
    );

    testWidgets(
      'when Release notes\' decision opens over its chat and you swipe to A, '
      'then A\'s page draws its capture, the notes as one list, from its bytes.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.releaseNotesId);
        openOverChat(
          tester,
          DemoWorld.releaseNotesLayoutId,
          DemoWorld.releaseNotesId,
        );
        await tester.pump();
        await tester.pump(motionLimit);

        await swipeLeft(tester);

        expect(imagesOnDecision(tester, DemoWorld.oneListCapture), [
          DemoWorld.captures[(
            DemoWorld.releaseNotesLayoutId,
            DemoWorld.oneListCapture,
          )]!(),
        ]);
      },
    );
  });

  test(
    'Given the demo opened at 09:05 on 22 December 2026, '
    'when its world is made, '
    'then each chat had its latest that long before: none, 2, 10, 25 and 38 minutes, and Pricing table the day before at 09:05.',
    () {
      final now = DateTime(2026, 12, 22, 9, 5);

      final world = DemoWorld.at(now);

      expect(
        {for (final chat in world.chats) chat.name: chat.latestAt},
        {
          'Map tiles': now,
          'Docs pass': DateTime(2026, 12, 22, 9, 3),
          'Release notes': DateTime(2026, 12, 22, 8, 55),
          'Onboarding': DateTime(2026, 12, 22, 8, 40),
          'Search': DateTime(2026, 12, 22, 8, 27),
          'Pricing table': DateTime(2026, 12, 21, 9, 5),
        },
      );
    },
  );

  test(
    'Given the demo opened at 14:31 on 21 December 2026, '
    'when its world is made, '
    'then each chat\'s thread holds two turns of yours, an earlier one answered and the last.',
    () {
      final world = DemoWorld.at(DateTime(2026, 12, 21, 14, 31));

      expect(
        {
          for (final MapEntry(key: chat, value: thread)
              in world.threads.entries)
            chat: thread.whereType<YourMessage>().length,
        },
        {
          DemoWorld.mapTilesId: 2,
          DemoWorld.docsPassId: 2,
          DemoWorld.releaseNotesId: 2,
          DemoWorld.onboardingId: 2,
          DemoWorld.searchId: 2,
          DemoWorld.pricingTableId: 2,
        },
      );
    },
  );

  test(
    "Given the demo's backend, its world's capture of option A read once, "
    'when the capture is put anew and read again, '
    'then the new bytes come, from the store the fake keeps them in.',
    () async {
      final backend = DemoBackend();
      await backend.capture(
        DemoWorld.releaseNotesLayoutId,
        DemoWorld.oneListCapture,
      );
      final anew = Uint8List.fromList([1, 2, 3]);

      backend.setCapture(
        DemoWorld.releaseNotesLayoutId,
        DemoWorld.oneListCapture,
        anew,
      );
      final read = await backend.capture(
        DemoWorld.releaseNotesLayoutId,
        DemoWorld.oneListCapture,
      );

      expect(read, anew);
    },
  );

  group(
    "Given the app serving the demo's pages over the phone's loopback,",
    () {
      late WebPageWeb web;

      setUpAll(() => HttpOverrides.global = null);

      setUp(() => web = WebPageWeb(DemoBackend()));

      tearDown(() => web.dispose());

      test('when the welcome page is fetched at the address its view loads, '
          'then it is served whole, as HTML.', () async {
        final url = await web.urlOf(
          DemoWorld.welcomePageId,
          1,
          DemoWorld.onboardingPageFile,
        );

        final fetched = await fetch(url);

        expect(fetched, (200, 'text/html', DemoWorld.welcomeHtml));
      });
    },
  );

  test('Given texts that reach outside the phone, each its own way, '
      'when the address check reads them, '
      'then it finds every one.', () {
    const outside = [
      '<img src = "//cdn.example/tile.png">',
      "<a href='https://example.com'>",
      '<link rel=stylesheet href=theme.css>',
      '<script>fetch(location)</script>',
      'body { background: url( //cdn.example/ground.png ) }',
      '@import "theme.css";',
      'See www.example.net for more.',
      '[the guide](guide.md)',
      'Write to team@example.org.',
      '<iframe srcdoc="hi">',
      'javascript:void(0)',
      'data:image/png;base64,AAAA',
      '<meta http-equiv="refresh" content="0;url=//example.net">',
    ];

    final found = [
      for (final text in outside)
        if (outsideAddress.hasMatch(text)) text,
    ];

    expect(found, outside);
  });

  test(
    "Given the demo's world, made at 14:31 on 21 December 2026, "
    'when every text it holds is read, its page\'s HTML among them, '
    'then none holds an address that a web view or a launcher would open.',
    () {
      final texts = textsOf(DemoWorld.at(DateTime(2026, 12, 21, 14, 31)));

      expect([
        for (final MapEntry(:key, :value) in texts.entries)
          if (outsideAddress.hasMatch(value)) key,
      ], isEmpty);
    },
  );

  test(
    "Given the demo's world, made at 14:31 on 21 December 2026, "
    'when its chats\' projects and folders are read, '
    'then each is atlas, harbor or tide, in /work, made up for the open paths.',
    () {
      final world = DemoWorld.at(DateTime(2026, 12, 21, 14, 31));

      expect(
        {
          for (final chat in world.chats)
            '${chat.project} ${chat.folder}': chat.projectId,
        },
        {
          'atlas /work/atlas': DemoWorld.atlas.id,
          'harbor /work/harbor': DemoWorld.harbor.id,
          'tide /work/tide': DemoWorld.tide.id,
        },
      );
    },
  );

  testWidgets(
    'Given the demo opened at 14:31 on 21 December 2026, on the phone in the light theme, '
    'when Home shows and the window is captured, '
    "then the capture holds the demo's Home, its six chats (page 100).",
    (tester) async {
      await showDemo(
        tester,
        at: DateTime(2026, 12, 21, 14, 31),
        brightness: Brightness.light,
      );

      await captureWindow(tester, 'phone-demo-home.light');

      expect(focusLines(tester).length, 6);
    },
  );

  testWidgets(
    'Given the demo opened at 14:31 on 21 December 2026, on the phone in the dark theme, '
    'when Home shows and the window is captured, '
    "then the capture holds the demo's Home, its six chats (page 100).",
    (tester) async {
      await showDemo(
        tester,
        at: DateTime(2026, 12, 21, 14, 31),
        brightness: Brightness.dark,
      );

      await captureWindow(tester, 'phone-demo-home.dark');

      expect(focusLines(tester).length, 6);
    },
  );
}
