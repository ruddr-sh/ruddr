import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import 'package:flutter/widgets.dart' show Image, precacheImage;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';
import 'list_groups_fixtures.dart';
import 'page_fixtures.dart';
import 'motion.dart';
import 'pngs.dart';

/// Design pages' lists as design page 14 draws them ([ListedState]), with
/// each page's latest version pictured light and dark (design page 15),
/// and, for a gallery that fills a line given the window, [Pictured.more]:
/// five more of kestrel's pages, Brief's, among kestrel's other pages. The
/// titles are made up, the pages this repository's own.
abstract final class Pictured {
  /// Brief's other pages, settled, each a design page's.
  static final more = [
    for (final (index, (topic, title, version)) in const [
      ('navigation', 'Finding your way', 9),
      ('chat', 'Chat bubbles and lines', 17),
      ('avatars', 'Avatar motion', 6),
      ('threads', 'Threads', 14),
      ('github', 'GitHub in one place', 7),
    ].indexed)
      AgentPage(
        id: PageId(20 + index),
        project: Projects.kestrel.id,
        topic: topic,
        chat: DecisionsPage.brief.id,
        file: 'design/$topic/index.html',
        latestVersion: version,
        openedAt: DateTime(2026, 11, 4, 10 + index),
        title: title,
      ),
  ];

  /// Every page the lists show, Design pages' and kestrel's others.
  static final pages = [
    KestrelPages.decisions,
    KestrelPages.state,
    ListedState.team,
    KestrelPages.projects,
    ...more,
  ];

  /// Each page's latest version pictured, light, by its page.
  static final light = {
    for (final (index, page) in pages.indexed)
      page.id: pictureOf(dark: false, seed: index),
  };

  /// Each page's latest version pictured, dark, by its page.
  static final dark = {
    for (final (index, page) in pages.indexed)
      page.id: pictureOf(dark: true, seed: index),
  };

  /// [ListedState]'s backend, [more] among its pages, and every page
  /// pictured; none of them when not [pictured], as the server can't.
  static FakeBackend backend({bool pictured = true}) {
    final backend = ListedState.backend();
    backend.agentPages = [...backend.agentPages, ...more];
    for (final page in more) {
      backend.publishPage(
        page.id,
        AgentPageView(
          page: page.id,
          version: page.latestVersion,
          file: page.file,
        ),
      );
    }
    if (pictured) {
      for (final page in pages) {
        backend
          ..setPagePicture(
            page.id,
            page.latestVersion,
            dark: false,
            bytes: light[page.id]!,
          )
          ..setPagePicture(
            page.id,
            page.latestVersion,
            dark: true,
            bytes: dark[page.id]!,
          );
      }
    }
    return backend;
  }

  /// A backend of Pages' chat holding [pages] alone, each at its latest
  /// version with no note on it, settled.
  static FakeBackend settled(List<AgentPage> pages) => FakeBackend(
    chats: [PagesPage.chat],
    projects: Projects.all,
    pages: pages,
    pageViews: {
      for (final page in pages)
        page.id: AgentPageView(
          page: page.id,
          version: page.latestVersion,
          file: page.file,
        ),
    },
  );
}

/// A page's top as the server pictures it, [dark] or light, at 1,280 by
/// 800 as it does: the page's ground, a line over its title, the title, a
/// lede's lines and a drawing's frame under them, each placed by [seed].
Uint8List pictureOf({required bool dark, int seed = 0}) {
  final ground = dark ? const Color(0xFF141414) : const Color(0xFFFFFFFF);
  final ink = dark ? const Color(0xFFEDEDED) : const Color(0xFF1B1B1B);
  final faint = dark ? const Color(0xFF3C3C3C) : const Color(0xFFD6D6D6);
  final frame = dark ? const Color(0xFF202020) : const Color(0xFFF3F3F3);
  final pixels = Pixels(1280, 800)
    ..fill(const Rect.fromLTWH(0, 0, 1280, 800), ground)
    ..fill(const Rect.fromLTWH(160, 64, 120, 10), faint, radius: 5)
    ..fill(Rect.fromLTWH(160, 96, 300 + 40.0 * (seed % 5), 34), ink, radius: 6);
  for (var line = 0; line < 3 + seed % 3; line++) {
    pixels.fill(
      Rect.fromLTWH(
        160,
        156 + 28.0 * line,
        900 - 90.0 * ((seed + line) % 4),
        12,
      ),
      faint,
      radius: 6,
    );
  }
  final top = 300 + 20.0 * (seed % 4);
  return (pixels
        ..fill(Rect.fromLTWH(160, top, 960, 800 - top), frame, radius: 12)
        ..fill(Rect.fromLTWH(184, top + 24, 220, 760 - top), faint, radius: 8))
      .png;
}

/// Decodes every picture the window shows, so that the window draws them, and
/// waits out their fading in.
Future<void> decodePictures(WidgetTester tester) async {
  final images = [
    for (final element in find.byType(Image).evaluate())
      ((element.widget as Image).image, element),
  ];
  await tester.runAsync(
    () => Future.wait([
      for (final (image, element) in images) precacheImage(image, element),
    ]),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}
