import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/fake_drafts.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatDraft;
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/named_file.dart' show FileIn;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/page_edits_kept.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show clockProvider;

import '../shell/page_edits_kept_test.dart' show KeptPageEdits;
import 'app.dart' show drawingClock;
import 'cut_off.dart';

// Pages you type in on two of your devices, one of them out of the PC's reach or not
// (docs.md, *Your changes follow you*; A772).

/// One device's own connection to the PC, whose boxes are [boxDrafts]: it goes and
/// comes back without the other's ([CutOff]). The PC tells the time by the test's own
/// ([drawingClock]), as what a device held says how long ago it was typed.
class OwnLine extends CutOff {
  OwnLine(this._boxes) : super(clock: drawingClock());

  @override
  FakeDrafts get boxDrafts => _boxes;
  final FakeDrafts _boxes;

  var _isAway = false;

  @override
  void goAway() {
    _isAway = true;
    super.goAway();
  }

  @override
  void comeBack() {
    _isAway = false;
    super.comeBack();
  }

  @override
  Stream<DraftsTold> watchDrafts() =>
      super.watchDrafts().where((_) => !_isAway);
}

/// A PC whose Ruddr is from before it kept your boxes: it lacks what they go by.
class KeepsNoBoxes extends FakeBackend {
  KeepsNoBoxes() : super(clock: drawingClock());

  @override
  Stream<DraftsTold> watchDrafts() =>
      Stream.error(const ServerLacks('drafts.watch'));

  @override
  Future<ChatDraft> setBoxDraft(
    DraftPlace place,
    BoxDraft draft, {
    DraftTyped? typed,
  }) => Future.error(const ServerLacks('drafts.set'));
}

/// One of your devices, connected to the PC by [line]: what its Ruddr keeps there over
/// a quit, of your changes to pages and of what the PC doesn't have. A test opens it in
/// a window that starts with [start], or with none ([opens]).
final class EditingDevice {
  EditingDevice(this.line, {this._pcBuild = 7});

  final FakeBackend line;

  /// The number of the build the PC runs, the device's own being 7.
  final int _pcBuild;
  final _clock = drawingClock();
  final _changes = KeptPageEdits();
  final _sends = SendsOnDevice();
  late ProviderContainer _ruddr;

  List<Override> get start => [
    ...cutOffStart(line, sends: _sends, server: _pcBuild),
    ..._changes.window,
  ];

  /// Starts its Ruddr with no window, and lets it hear the PC.
  Future<void> opens(WidgetTester tester) async {
    _ruddr =
        ProviderContainer(
            overrides: [
              backendProvider.overrideWithValue(line),
              clockProvider.overrideWithValue(_clock),
              ...start,
            ],
          )
          ..listen(boxDraftsProvider, (_, _) {})
          ..listen(pageEditsKeptProvider, (_, _) {});
    await followsYou(tester);
  }

  /// Its Ruddr ends, with no time for what you typed last to go to the PC.
  Future<void> ends(WidgetTester tester) async {
    _ruddr.dispose();
    await tester.pump();
  }

  /// The page [id] there, whose version [version] reads [text].
  PageThere page(PageId id, {required int version, required String text}) =>
      PageThere._(
        () => _ruddr.read(pageEditsKeptProvider).ofPage(id),
        version,
        text,
      );

  /// The Markdown file of Files' [at] there, which reads [text].
  PageThere file(FileIn at, {required String text}) =>
      PageThere._(() => _ruddr.read(pageEditsKeptProvider).ofFile(at), 1, text);
}

/// A page or a file as a device with no window has it: what you type there and what
/// it'd read, by what its view goes by.
final class PageThere {
  PageThere._(this._kept, this._version, this._text);

  final PageEditKept Function() _kept;
  final int _version;
  final String _text;

  MarkdownEdits? get _edits => _kept().edit?.on(_version, _text);

  MarkdownEdits get _asItIs => MarkdownEdits.of(_version, _text);

  /// Types [words] there in the place of its line [line].
  void types(int line, String words) =>
      _kept().keeps((_edits ?? _asItIs).replaced(line, line, [words]), _text);

  /// Discards what waits there.
  void discards() => _kept().keeps(_asItIs, _text);

  /// How many changes wait there.
  int get waiting => _edits?.count ?? 0;

  /// What its line [line] reads there, your changes in it.
  String reads(int line) => (_edits ?? _asItIs).lines[line - 1];

  /// The text of the file that what waits there is to, as it was; null with none.
  String? get changedOn => _kept().edit?.text;
}

/// The connections [lines] go, and their devices hear so.
Future<void> loseReach(WidgetTester tester, List<OwnLine> lines) async {
  for (final line in lines) {
    line.goAway();
  }
  await tester.pump(const Duration(seconds: 5));
}

/// What you did a moment ago goes to the PC, and from there to your other devices.
Future<void> followsYou(WidgetTester tester) async {
  await tester.pump(draftPause);
  await tester.pump();
  await tester.pump(draftPause);
  await tester.pump();
}
