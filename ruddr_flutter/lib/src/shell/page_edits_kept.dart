import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/markdown_edits.dart';
import 'window_place.dart' show KeptWhole, keptFileHere, writeWhole;

// Your changes to a Markdown page that wait for Save, kept on this device as you
// type them, through a restart (docs.md, *You type into the page*; A758).

/// Your changes to one page: what you made of its version, and that version's whole
/// [text], as its file has it, by which they're known to be of the page that opens.
typedef KeptEdit = ({MarkdownEdits edits, String text});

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
              'text': final String text,
              'version': final int version,
              'changes': final List<Object?> changes,
            })
              key: (
                edits: MarkdownEdits.kept(version, text, [
                  for (final change in changes) ?MarkdownEdit.fromJson(change),
                ]),
                text: text,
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
      for (final MapEntry(:key, value: (:edits, :text)) in pages.entries)
        key: {
          'text': text,
          'version': edits.version,
          'changes': [for (final change in edits.changes) change.toJson()],
        },
    },
  });
}

/// Where they're kept, which `main` sets on a computer; none in tests, unless one
/// gives it.
final pageEditsFileProvider = Provider<PageEditsFile?>((ref) => null);

/// Those the last window left, which `main` sets.
final pageEditsAtStartProvider = Provider<Map<String, KeptEdit>>(
  (ref) => const {},
);

/// Those kept, for the window's life.
final pageEditsKeptProvider = Provider<PageEditsKept>((ref) {
  final kept = PageEditsKept(
    ref.watch(pageEditsFileProvider),
    ref.watch(pageEditsAtStartProvider),
  );
  // As the app ends, or on a phone as it leaves the screen, where the system may end
  // it without asking.
  final closing = AppLifecycleListener(
    onExitRequested: kept.beforeExit,
    onHide: kept.now,
  );
  ref
    ..onDispose(closing.dispose)
    ..onDispose(kept.now);
  return kept;
});

/// Your changes to each page, kept in [_file] a moment after your last letter.
class PageEditsKept {
  PageEditsKept(this._file, Map<String, KeptEdit> atStart)
    : _pages = {...atStart};

  final PageEditsFile? _file;
  final Map<String, KeptEdit> _pages;
  Timer? _soon;

  static const _rest = Duration(milliseconds: 500);

  /// Those of the page that [name] names.
  PageEditKept of(String name) => PageEditKept._(this, name);

  void _keep(String name, KeptEdit? edit) {
    if (edit == null) {
      if (_pages.remove(name) == null) return;
    } else {
      _pages[name] = edit;
    }
    if (_file == null) return;
    _soon?.cancel();
    // What's saved or dropped isn't there to come back.
    edit == null ? _write() : _soon = Timer(_rest, _write);
  }

  void _write() {
    _soon = null;
    _file?.keep(Map.unmodifiable(_pages));
  }

  /// Keeps what waits for you to pause.
  void now() {
    if (_soon == null) return;
    _soon!.cancel();
    _write();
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
  const PageEditKept._(this._all, this._name);

  final PageEditsKept _all;
  final String _name;

  /// What the last window left, or this one; null for none.
  KeptEdit? get edit => _all._pages[_name];
  set edit(KeptEdit? edit) => _all._keep(_name, edit);
}
