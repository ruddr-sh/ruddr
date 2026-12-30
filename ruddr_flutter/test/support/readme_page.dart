import 'dart:convert' show utf8;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/coming_picture.dart';

import 'descendant.dart';
import 'page_fixtures.dart';
import 'pixels.dart';
import 'read_page.dart';

// A repository's README as a Markdown page (docs.md, *You type into the page*;
// A764): its logo an SVG, three badges in a row, a picture between two words, and a
// Mermaid drawing.

/// The README of the harbor's gauge.
const readme =
    '''
![The gauge](logo.svg)

[![build passing](build.svg)](https://ci.example/gauge) ![coverage 98%](coverage.svg) ![licence MIT](licence.svg)

The gauge ![dial](dial.png) reads the tide at the slipway every six minutes, and tells the harbor master before a berth is dry.

## How a reading goes

$gaugeDiagram

Its log is kept for a year.
''';

/// The words of the row of badges, of the paragraph with the dial, and of the
/// logo.
const badges = 'build passing coverage 98% licence MIT';
const dialed =
    'The gauge dial reads the tide at the slipway every six minutes, and tells '
    'the harbor master before a berth is dry.';

/// How a reading goes, as a Mermaid block.
const gaugeDiagram =
    '```mermaid\n'
    'flowchart LR\n'
    '  gauge[Gauge] --> log[(Log)]\n'
    '  log --> chart[Chart]\n'
    '```';

/// An SVG that's a badge: [name] on grey, and [says] on [colour], [width] wide.
Uint8List badge(
  String name,
  String says, {
  required int width,
  String colour = '#2f855a',
}) {
  final half = width ~/ 2;
  return utf8.encode(
    '<?xml version="1.0"?>\n<!-- made by hand -->\n'
    '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="20">'
    '<rect width="$half" height="20" fill="#4a5568"/>'
    '<rect x="$half" width="${width - half}" height="20" fill="$colour"/>'
    '<g fill="#fff" font-family="Geist" font-size="11" text-anchor="middle">'
    '<text x="${half ~/ 2}" y="14">$name</text>'
    '<text x="${half + (width - half) ~/ 2}" y="14">$says</text>'
    '</g></svg>',
  );
}

/// The gauge's logo, an SVG of 240 by 64.
final Uint8List logo = utf8.encode(
  '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="64" '
  'viewBox="0 0 240 64">'
  '<rect width="240" height="64" rx="12" fill="#1a365d"/>'
  '<circle cx="34" cy="32" r="18" fill="none" stroke="#90cdf4" stroke-width="4"/>'
  '<path d="M34 32l10-9" stroke="#fff" stroke-width="4"/>'
  '<path d="M68 40q14-18 28 0t28 0 28 0 28 0 28 0" fill="none" '
  'stroke="#90cdf4" stroke-width="4"/>'
  '</svg>',
);

/// A picture of a dial, 48 by 48.
final Uint8List dial = (Pixels(
  48,
  48,
)..photograph(const Rect.fromLTWH(0, 0, 48, 48))).png;

/// What stands beside the README, by its path from it.
final Map<String, Uint8List> readmeFiles = {
  'logo.svg': logo,
  'build.svg': badge('build', 'passing', width: 96),
  'coverage.svg': badge('coverage', '98%', width: 104),
  'licence.svg': badge('licence', 'MIT', width: 84, colour: '#2b6cb0'),
  'dial.png': dial,
};

/// Puts [files], [readmeFiles] but for the test's own, beside the page of
/// [backend]'s in docs/features, version [version].
void putBesidePage(
  FakeBackend backend, {
  Map<String, Uint8List>? files,
  int version = 1,
}) {
  for (final MapEntry(key: path, value: bytes)
      in (files ?? readmeFiles).entries) {
    backend.setPageFile(PagesPage.id, version, 'docs/features/$path', bytes);
  }
}

/// Where the pictures of the block reading [words] are drawn on the page you read,
/// in the window, in their order.
List<Rect> picturesOfRead(WidgetTester tester, String words) => [
  for (final picture in descendant(
    of: readBlock(words),
    matching: find.byType(ComingPicture),
  ).evaluate())
    tester.getRect(find.byElementPredicate((each) => each == picture)),
];
