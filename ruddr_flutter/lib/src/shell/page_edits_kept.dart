import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/box_draft.dart';
import '../model/markdown_edits.dart';
import '../model/named_file.dart' show FileIn;
import '../model/page.dart' show PageId;
import 'composer.dart' show composerDraftsProvider;
import 'draft_sync.dart';
import 'image_marks.dart' show isImageMark;
import 'kept_box_draft.dart';
import 'kept_boxes.dart' show PlaceBox, boxesToldProvider;
import 'mentions.dart' show isMentionMark;
import 'time.dart' show clockProvider;
import 'window_place.dart' show KeptWhole, keptFileHere, writeWhole;

// Your changes to a Markdown page that wait for Save: kept on this device as you
// type them, through a restart (docs.md, *You type into the page*; A758), and there on
// your other devices, each page's in a box of its own among those you write in
// (*Your changes follow you*; A772).

/// Your changes to one page: the [version] they're to, and [text], that version's as
/// its file has it, by which they're known to be of the page that opens; null for
/// those to a page's that you typed on another device, which only the server has.
@immutable
final class KeptEdit {
  const KeptEdit({
    required this.version,
    required this.changes,
    this.text,
    this.typedAt,
  });

  KeptEdit.of(MarkdownEdits edits, String text, {DateTime? typedAt})
    : this(
        version: edits.version,
        changes: edits.changes,
        text: text,
        typedAt: typedAt,
      );

  final int version;
  final List<MarkdownEdit> changes;
  final String? text;

  /// When you typed the last of them, on this device; null for those another left,
  /// which the server has.
  final DateTime? typedAt;

  /// Them as they stand on [text], which the page's [version] says; null where they're
  /// to another text.
  MarkdownEdits? on(int version, String text) =>
      this.text == null || this.text == text
      ? MarkdownEdits.kept(version, text, changes)
      : null;

  KeptEdit _withText(String? text) => KeptEdit(
    version: version,
    changes: changes,
    text: text,
    typedAt: typedAt,
  );
}

/// The file they're kept in, each by what names its page: there only while some wait,
/// in the folder of what you haven't sent, which is in no backup of a phone's.
class PageEditsFile with KeptWhole<Map<String, KeptEdit>> {
  PageEditsFile(this.file);

  final File file;

  /// `unsent/page_edits.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static PageEditsFile? here() =>
      switch (keptFileHere('unsent/page_edits.json')) {
        final file? => PageEditsFile(file),
        null => null,
      };

  /// Lets go of all it keeps, as the pairing with the computer whose pages they're
  /// to ends.
  void forget() => keep(const {});

  @override
  Future<Map<String, KeptEdit>> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const {};
    }
  }

  @override
  Future<void> write(Map<String, KeptEdit> value) async {
    if (value.isNotEmpty) return writeWhole(file, encode(value));
    if (file.existsSync()) await file.delete();
  }

  static Map<String, KeptEdit> decode(String kept) {
    try {
      if (jsonDecode(kept) case {'pages': final Map<String, Object?> pages}) {
        return {
          for (final MapEntry(:key, :value) in pages.entries)
            if (value case {
              'text': final String? text,
              'version': final int version,
              'typed': final int? typed,
              'changes': final List<Object?> changes,
            })
              key: KeptEdit(
                version: version,
                changes: _changesOf(changes),
                text: text,
                typedAt: switch (typed) {
                  final typed? => DateTime.fromMillisecondsSinceEpoch(typed),
                  null => null,
                },
              ),
        };
      }
    } on FormatException {
      // Not your changes.
    }
    return const {};
  }

  static String encode(Map<String, KeptEdit> pages) => jsonEncode({
    'pages': {
      for (final MapEntry(:key, value: edit) in pages.entries)
        key: {
          'text': edit.text,
          'version': edit.version,
          'typed': edit.typedAt?.millisecondsSinceEpoch,
          'changes': _jsonOf(edit.changes),
        },
    },
  });
}

List<MarkdownEdit> _changesOf(List<Object?> changes) => List.unmodifiable([
  for (final change in changes) ?MarkdownEdit.fromJson(change),
]);

List<Object?> _jsonOf(List<MarkdownEdit> changes) => [
  for (final change in changes) change.toJson(),
];

/// Where they're kept, which `main` sets on a computer; none in tests, unless one
/// gives it.
final pageEditsFileProvider = Provider<PageEditsFile?>((ref) => null);

/// Those the last window left, which `main` sets.
final pageEditsAtStartProvider = Provider<Map<String, KeptEdit>>(
  (ref) => const {},
);

/// Those kept, for the window's life. The app's root listens to it, so that what you
/// change on another device comes to them.
final pageEditsKeptProvider = Provider<PageEditsKept>((ref) {
  final kept = PageEditsKept._(ref);
  // As the app ends, or on a phone as it leaves the screen, where the system may end
  // it without asking.
  final closing = AppLifecycleListener(
    onExitRequested: kept.beforeExit,
    onHide: kept.now,
  );
  ref
    ..listen(boxesToldProvider, (_, _) => kept._told())
    ..onDispose(closing.dispose)
    ..onDispose(kept.now);
  if (ref.read(boxesToldProvider) > 0) {
    // A provider changes no other while it's built.
    scheduleMicrotask(() {
      if (ref.mounted) kept._told();
    });
  }
  return kept;
});

/// Your changes to each page that has any, or is open: in a box of its own, by whose
/// rules they go to your other devices and those typed there come here, the last typed
/// standing whole ([DraftSync]); and in this device's file, a moment after your last
/// letter, for a page to open with them before the server says what stands.
class PageEditsKept {
  PageEditsKept._(this._ref) : _file = _ref.read(pageEditsFileProvider) {
    for (final MapEntry(key: name, value: edit)
        in _ref.read(pageEditsAtStartProvider).entries) {
      if (_boxOf(name) case final box?) {
        _pages[name] = PageEditKept._(this, name, box).._edit = edit;
      }
    }
  }

  final Ref _ref;
  final PageEditsFile? _file;
  final _pages = <String, PageEditKept>{};
  Timer? _soon;

  static const _rest = Duration(milliseconds: 500);

  static const _page = 'page', _filed = 'file';

  /// Those to the page [id].
  PageEditKept ofPage(PageId id) => _of('$_page ${id.value}');

  /// Those to the Markdown file of Files' at [at]. It has no id of the server's: where
  /// it stands names it, shortened, as a path may be longer than a place's key.
  PageEditKept ofFile(FileIn at) {
    final stands = jsonEncode([at.project.value, at.worktree, at.path]);
    return _of('$_filed ${sha256.convert(utf8.encode(stands))}');
  }

  PageEditKept _of(String name) =>
      _pages[name] ??= PageEditKept._(this, name, _boxOf(name)!).._opens();

  /// The box of the page that [name] names; null where it names none.
  static PlaceBox? _boxOf(String name) => switch (name.split(' ')) {
    [_page, final id] when int.tryParse(id) != null => PlaceBox(
      DraftPlace.page(PageId(int.parse(id)), 'edit'),
    ),
    [_filed, final file] => PlaceBox(DraftPlace.app('edit-file:$file')),
    _ => null,
  };

  var _tookBack = false;
  var _isSettled = false;

  /// Your boxes were told what they hold. First, by this device: what you typed in a
  /// page here stands in its box as typed then, for the server to say whether another
  /// device's came after. Then by the server, which has said all it holds.
  void _told() {
    if (!_tookBack) {
      _tookBack = true;
      for (final page in [..._pages.values]) {
        page._takesBack();
      }
    }
    if (_isSettled || !_ref.read(boxesToldProvider.notifier).isWhole) return;
    _isSettled = true;
    for (final page in [..._pages.values]) {
      page._settles();
    }
  }

  void _writeSoon() {
    if (_file == null) return;
    _soon?.cancel();
    _soon = Timer(_rest, _write);
  }

  void _write() {
    _soon?.cancel();
    _soon = null;
    _file?.keep({
      for (final MapEntry(key: name, value: page) in _pages.entries)
        name: ?page.edit,
    });
  }

  /// Keeps what waits for you to pause.
  void now() {
    if (_soon != null) _write();
  }

  /// How long the app's exit waits for the file at the most.
  static const exitWaits = Duration(seconds: 2);

  /// Before the app ends, your last letters are in the file.
  Future<AppExitResponse> beforeExit() async {
    now();
    await _file?.written.timeout(exitWaits, onTimeout: () {});
    return AppExitResponse.exit;
  }
}

/// Your changes to one page, as they're kept.
class PageEditKept {
  PageEditKept._(this._all, this._name, this._box) {
    _heard = _all._ref.listen(
      composerDraftsProvider.select((words) => words[_box] ?? ''),
      (_, says) => _hears(says),
    );
  }

  final PageEditsKept _all;
  final String _name;

  /// The box they're in; and what it held as this last put it there, or took it.
  final PlaceBox _box;
  var _said = '';
  late final ProviderSubscription<String> _heard;

  /// Whether they're to a file, whose text goes with them: the server keeps none it had
  /// before, as it does each version of a page.
  bool get _isFile => _box.place.kind == DraftPlaceKind.app;

  /// What waits for Save; null for none.
  KeptEdit? get edit => _edit;
  KeptEdit? _edit;

  final _hearing = <VoidCallback>{};

  /// Has [came] called as another device changes them, for as long as its page is open:
  /// until what this returns is called.
  VoidCallback hears(VoidCallback came) {
    _hearing.add(came);
    return () {
      _hearing.remove(came);
      _goes();
    };
  }

  /// Nothing waits here and no page shows it: it's kept no longer.
  void _goes() {
    if (_edit != null) return;
    _packed = null;
    if (_hearing.isNotEmpty) return;
    _heard.close();
    _all._pages.remove(_name);
  }

  /// The page has [edits] now, to [text]: as you typed, or dropped them all; or as a
  /// save left them, some of them written. One that wrote none leaves its box alone,
  /// where what you typed goes by itself.
  void keeps(MarkdownEdits edits, String text) {
    final had = _edit;
    if (edits.count == 0) {
      if (had == null) return;
      _edit = null;
      _says('');
      _all._ref.read(draftSyncProvider).writesNow(_box);
      return _isGone();
    }
    final now = KeptEdit.of(
      edits,
      text,
      typedAt: _all._ref.read(clockProvider).now(),
    );
    if (had != null && _areOne(had, now)) {
      // It opened with them, which is no typing of yours.
      if (had.text == null) _edit = had._withText(text);
      return;
    }
    _all._writeSoon();
    if (had != null && _waitsAs(had, now)) {
      _edit = KeptEdit.of(edits, text, typedAt: had.typedAt);
      return;
    }
    _edit = now;
    _says(_wordsOf(now) ?? '');
  }

  /// A save wrote what waited here: none does from then on, on any device, but for what
  /// you typed on another since, whether or not it was heard here.
  void saved() {
    if (_edit == null) return;
    _edit = null;
    _said = '';
    _all._ref.read(draftSyncProvider).saved(_box);
    _isGone();
  }

  /// What's saved or dropped isn't there to come back.
  void _isGone() {
    _all._write();
    _goes();
  }

  void _says(String words) {
    _said = words;
    _all._ref.read(composerDraftsProvider.notifier).write(_box, words);
  }

  /// Whether [one] and [other] are the same changes to the same text.
  bool _areOne(KeptEdit one, KeptEdit other) =>
      _areToOne(one, other) && listEquals(one.changes, other.changes);

  /// Whether they're the same, the same of them saved, but for those a save left out.
  bool _waitsAs(KeptEdit one, KeptEdit other) =>
      _areToOne(one, other) &&
      one.changes.length == other.changes.length &&
      one.changes.indexed.every(
        (each) => each.$2.waitsAs(other.changes[each.$1]),
      );

  bool _areToOne(KeptEdit one, KeptEdit other) =>
      _isFile ? one.text == other.text : one.version == other.version;

  /// How many bytes of a file's text go to your other devices: your changes to a
  /// larger one's stay on this one.
  static const _mostText = 256 * 1024;

  /// Whether your changes to [text] stay on this device alone. A file's is packed by
  /// this, before your first letter.
  bool staysHere(String text) => _isFile && _pack(text) == null;

  /// [text] as it goes with the changes to it; null for one too large to.
  String? _pack(String text) {
    if (_packed case (text: final had, :final pack) when identical(had, text)) {
      return pack;
    }
    final bytes = utf8.encode(text);
    final pack = bytes.length > _mostText
        ? null
        : base64Encode(gzip.encode(bytes));
    _packed = (text: text, pack: pack);
    return pack;
  }

  ({String text, String? pack})? _packed;

  /// What its box holds with [edit] in it; null where that stays on this device.
  String? _wordsOf(KeptEdit edit) {
    final pack = _isFile ? _pack(edit.text!) : null;
    if (_isFile && pack == null) return null;
    final words = jsonEncode({
      if (_isFile) 'text': pack else 'version': edit.version,
      'changes': _jsonOf(edit.changes),
    });
    // None of its characters is to read as a picture's mark or a pick's there.
    bool marks(int unit) => isImageMark(unit) || isMentionMark(unit);
    if (!words.codeUnits.any(marks)) return words;
    final plain = StringBuffer();
    for (final unit in words.codeUnits) {
      marks(unit)
          ? plain.write('\\u${unit.toRadixString(16)}')
          : plain.writeCharCode(unit);
    }
    return plain.toString();
  }

  /// What a box that says [words] has of your changes; null for none it can read.
  KeptEdit? _read(String words) {
    if (words.isEmpty) return null;
    try {
      switch (jsonDecode(words)) {
        case {
              'version': final int version,
              'changes': final List<Object?> changes,
            }
            when !_isFile:
          return KeptEdit(version: version, changes: _changesOf(changes));
        case {'text': final String pack, 'changes': final List<Object?> changes}
            when _isFile:
          return KeptEdit(
            version: 1,
            changes: _changesOf(changes),
            text: _unpack(pack),
          );
      }
    } on FormatException {
      // Not your changes.
    }
    return null;
  }

  String _unpack(String pack) {
    if (_packed case (:final text, pack: final had) when had == pack) {
      return text;
    }
    final text = utf8.decode(gzip.decode(base64Decode(pack)));
    _packed = (text: text, pack: pack);
    return text;
  }

  /// Its page opens: with what another device left in its box, if any.
  void _opens() {
    _said = _all._ref.read(composerDraftsProvider)[_box] ?? '';
    _edit = _read(_said);
  }

  /// Its box says [words] now: another device's, where this one didn't put them there.
  void _hears(String words) {
    if (words == _said) return;
    _said = words;
    final had = _edit;
    final came = _read(words);
    if (came == null) {
      // What this can't read stands there, and what it had stays.
      if (words.isNotEmpty || had == null) return;
      _edit = null;
    } else if (had != null && _areOne(had, came)) {
      return;
    } else {
      _edit = came.text == null && had?.version == came.version
          ? came._withText(had?.text)
          : came;
    }
    _tells();
  }

  /// Tells the page of what another device made of its changes.
  void _tells() {
    _all._writeSoon();
    for (final came in [..._hearing]) {
      came();
    }
    _goes();
  }

  /// What you typed here before this start is in its box again, as typed then.
  void _takesBack() {
    final edit = _edit;
    if (edit == null || edit.typedAt == null) return;
    final words = _wordsOf(edit);
    if (words == null) return;
    _said = words;
    _all._ref
        .read(draftSyncProvider)
        .takesBack(
          KeptBoxDraft(
            place: _box.place,
            at: edit.typedAt!,
            draft: BoxDraft(text: words),
          ),
        );
  }

  /// The server has told all your boxes hold: what another device left here, and it
  /// holds no more, was saved or dropped since; and what you typed here goes to it.
  void _settles() {
    final edit = _edit;
    if (edit == null) return;
    if (edit.typedAt != null) {
      return _all._ref.read(draftSyncProvider).writesNow(_box);
    }
    if (_said.isNotEmpty) return;
    _edit = null;
    _tells();
  }
}
