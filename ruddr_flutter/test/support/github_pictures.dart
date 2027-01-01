import 'dart:async';
import 'dart:convert' show utf8;

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/github_picture.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import 'motion.dart';
import 'pngs.dart';

// The pictures in words on GitHub (A813; github.md, *GitHub's words*; design page
// 162), as a test has GitHub send them, and where each stands. The two of that
// page's issue are in `github_tags.dart`'s words of it, [chart] and [phoneShot].

/// The address of the page's chart, whose words give its size, and of its shot of a
/// phone, whose words give its width alone.
const chart = 'https://github.com/user-attachments/assets/chart';
const phoneShot = 'https://github.com/user-attachments/assets/phone';

/// How large the files of the two are, in pixels.
const chartSize = Size(1440, 560);
const phoneShotSize = Size(390, 844);

/// A picture of [size], one [ground] from edge to edge.
Uint8List pictureOf(Size size, {Color ground = const Color(0xFFC9D6E2)}) =>
    paintedOnce(
      (size, ground),
      () => (Pixels(
        size.width.toInt(),
        size.height.toInt(),
      )..fill(Offset.zero & size, ground)).png,
    );

/// An SVG [width] wide and 20 tall, as a badge is.
Uint8List badgeOf(int width) => utf8.encode(
  '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="20">'
  '<rect width="$width" height="20" fill="#2f855a"/></svg>',
);

/// What GitHub sends for a picture, once a test says so.
final class OnItsWay {
  final _comes = <Completer<Uint8List>>[];

  /// The picture's answer in [FakeBackend.gitHubPictures], one for each time it's
  /// asked for.
  Future<Uint8List> call() {
    final comes = Completer<Uint8List>();
    _comes.add(comes);
    return comes.future;
  }

  /// It comes, as [bytes], and is drawn.
  Future<void> sends(WidgetTester tester, Uint8List bytes) async {
    _comes.removeAt(0).complete(bytes);
    await settle(tester);
  }

  /// GitHub sends nothing, for [why], which trying again may change where it
  /// [passes].
  Future<void> fails(
    WidgetTester tester, {
    String why = "GitHub didn't send this picture.",
    required bool passes,
  }) async {
    _comes.removeAt(0).completeError(Refused(why, passes: passes));
    await settle(tester);
  }
}

extension SendsPictures on FakeBackend {
  /// GitHub sends the picture at [address], [bytes], as it's asked for.
  void sends(String address, Uint8List bytes) =>
      gitHubPictures[address] = () async => bytes;

  /// The picture at [address] is on its way until the test says so.
  OnItsWay onItsWay(String address) {
    final way = OnItsWay();
    gitHubPictures[address] = way.call;
    return way;
  }
}

/// The picture whose words are [words], where it stands, whatever stands there.
Finder picture(String words) => find.byWidgetPredicate(
  (widget) => widget is GitHubPicture && widget.written.words == words,
);

/// What the line of the picture [words] says after them; none for one that waits.
List<String> saidOnLine(WidgetTester tester, String words) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: picture(words), matching: find.byType(Text)),
  ))
    if (text.data case final said? when said != words) said,
];

/// The button on the line of the picture [words] that says [label].
Finder buttonOnLine(String words, String label) => find.descendant(
  of: picture(words),
  matching: find.widgetWithText(Button, label),
);

/// Where the words [words] stand in the window.
Rect wordsAt(WidgetTester tester, String words) =>
    tester.getRect(find.text(words, findRichText: true));

/// Scrolls the list around the picture [words] by [by], as a wheel does, and waits
/// out what comes.
Future<void> scrollPast(WidgetTester tester, String words, double by) async {
  final position = Scrollable.of(
    tester.element(picture(words)),
    axis: Axis.vertical,
  ).position;
  position.jumpTo(position.pixels + by);
  await settle(tester);
}

/// Scrolls what [words] are read in until they stand [under] the top of its view,
/// and waits out what comes.
Future<void> readAt(
  WidgetTester tester,
  String words, {
  required double under,
}) async {
  final scroll = Scrollable.of(
    tester.element(find.text(words, findRichText: true)),
    axis: Axis.vertical,
  );
  final view = scroll.context.findRenderObject()! as RenderBox;
  final down = view.globalToLocal(wordsAt(tester, words).topLeft).dy;
  scroll.position.jumpTo(scroll.position.pixels + down - under);
  await settle(tester);
}
