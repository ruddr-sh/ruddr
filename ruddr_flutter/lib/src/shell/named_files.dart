import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/clock.dart' show clockProvider;
import '../backend/reach.dart' show Reach;
import '../model/chat.dart' show ChatId;
import '../model/named_file.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart' show Fonts;
import '../widgets/as_written.dart';
import '../widgets/path_tip.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart' show StateFade;
import '../widgets/touch_target.dart';
import 'code_path.dart' show FileMark;
import 'decisions_state.dart' show sidePanelProvider;
import 'mentions.dart' show FileChip;

// The files an agent names in its words (A529; chat.md, *Messages*;
// review.md, *Files reads the repository*): which of a text's code marks and
// links are files, as the server tells of the texts in sight, and the chip
// each is drawn as, which opens its file beside the chat, at its line.

/// Who said a text, and when: the chat whose agent, or you to it, wrote it,
/// in whose folder the server looks for the files it names.
typedef SaidIn = ({ChatId chat, DateTime at});

/// What chat [chat] said [at] a time, or as of now where none tells when,
/// as a routine's instructions: a file its agent touched since counts then.
SaidIn saidIn(ChatId chat, {DateTime? at}) =>
    (chat: chat, at: at ?? DateTime.utc(9999));

/// Words of a text that may name a file, in what [SaidIn] says of it.
typedef NamingWords = ({ChatId chat, DateTime at, String words});

/// What [NamingWords] name, once the server told, while something draws
/// them: null until then, and for words that name none.
final namedFileProvider = NotifierProvider.autoDispose
    .family<NamedFileRead, NamedFile?, NamingWords>(NamedFileRead.new);

class NamedFileRead extends Notifier<NamedFile?> {
  NamedFileRead(this.of);

  final NamingWords of;

  @override
  NamedFile? build() {
    final naming = ref.watch(fileNamingProvider)..comes(this);
    ref.onDispose(() => naming.leaves(this));
    return naming._told[of]?.file;
  }

  void _tell(NamedFile? named) => state = named;
}

/// What asks the server which words name files, for the window's life
/// ([FileNaming]).
final fileNamingProvider = Provider<FileNaming>((ref) {
  final naming = FileNaming(
    ref.watch(backendProvider),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(naming._dispose);
  return naming;
});

/// Asks the server which of the words in sight name files, each text's once
/// (A529): all that came into sight since the last call in one, one call at
/// a time, and none for words that left it meanwhile. The last [_mostTold]
/// answers are kept, so that a chat opens with its chips; a text whose words
/// change asks for the new ones alone. Words that named none are asked for
/// again as they come back into sight [_noneFor] later, since an agent often
/// names a file it's about to write. With no answer the words stay as they
/// were, asked for again once the server is heard again, as one from before
/// S741 may come back from its update ([Reach.heardAgain]).
class FileNaming {
  FileNaming(this._backend, {required this.clock}) {
    _backend.reach.heardAgain.addListener(_askAgain);
  }

  final Backend _backend;
  final Clock clock;

  /// How many words' answers it keeps, and for how long one of none stands.
  static const _mostTold = 8000;
  static const _noneFor = Duration(minutes: 1);

  /// What each words told of name, and when it was told.
  final _told = <NamingWords, ({NamedFile? file, DateTime at})>{};

  /// The words in sight not told of yet, in the order they came, and those
  /// among them whose call failed, which wait for the server to come back.
  final _wanted = <NamingWords, NamedFileRead>{};
  final _failed = <NamingWords>{};

  /// Whether the server can't tell yet, until it comes back.
  bool _lacks = false;
  bool _asking = false;
  bool _disposed = false;

  /// [read]'s words come into sight.
  void comes(NamedFileRead read) {
    if (_told[read.of] case (
      :final file,
      :final at,
    ) when file != null || clock.now().difference(at) < _noneFor) {
      return;
    }
    _wanted[read.of] = read;
    _ask();
  }

  /// [read]'s words leave it.
  void leaves(NamedFileRead read) {
    if (identical(_wanted[read.of], read)) _wanted.remove(read.of);
  }

  void _askAgain() {
    _lacks = false;
    _failed.clear();
    _ask();
  }

  void _ask() {
    if (_asking) return;
    _asking = true;
    // Once the frame that brings them is built, so that one call asks for
    // them all.
    scheduleMicrotask(() async {
      try {
        while (!_disposed && !_lacks && !_backend.reach.value.lost) {
          final asked = _next();
          if (asked.isEmpty) break;
          await _askFor(asked);
        }
      } finally {
        _asking = false;
      }
    });
  }

  /// The words the next call asks for, by when their text was written: those
  /// of the first chat that waits, as many texts and words as a call takes.
  Map<DateTime, List<NamingWords>> _next() {
    final asked = <DateTime, List<NamingWords>>{};
    ChatId? chat;
    for (final of in _wanted.keys) {
      if (_failed.contains(of)) continue;
      if (of.chat != (chat ??= of.chat)) continue;
      final words = asked[of.at];
      if (words == null) {
        if (asked.length < Backend.filesNamedTexts) asked[of.at] = [of];
      } else if (words.length < Backend.filesNamedWords) {
        words.add(of);
      }
    }
    return asked;
  }

  Future<void> _askFor(Map<DateTime, List<NamingWords>> asked) async {
    final texts = asked.values.toList();
    final List<Map<String, NamedFile>>? named;
    try {
      named = await _backend.filesNamed(texts.first.first.chat, [
        for (final words in texts)
          (at: words.first.at, words: [for (final of in words) of.words]),
      ]);
    } on Exception {
      return _failed.addAll(texts.expand((words) => words));
    }
    if (_disposed) return;
    if (named == null) {
      _lacks = true;
      return;
    }
    for (final (index, words) in texts.indexed) {
      for (final of in words) {
        final file = named[index][of.words];
        _told[of] = (file: file, at: clock.now());
        if (_told.length > _mostTold) _told.remove(_told.keys.first);
        final read = _wanted.remove(of);
        if (file != null) read?._tell(file);
      }
    }
  }

  void _dispose() {
    _disposed = true;
    _backend.reach.heardAgain.removeListener(_askAgain);
  }
}

/// [words] of a text [said] in a chat that name a file, [named], as a chip
/// among the words around it (A529; design page 127): the file's icon and
/// its name, whatever [written] the words read as, which a selection copies.
/// A click opens the file beside the chat, at the line they give, as its tip
/// says under its whole path, or lists the few files of that name to choose
/// from, each by the part of its path that tells it apart. On the phone it
/// takes a finger's room ([TouchTarget]).
class NamedFileChip extends ConsumerStatefulWidget {
  const NamedFileChip({
    super.key,
    required this.said,
    required this.words,
    required this.named,
    required this.written,
    this.ground,
    required this.fontSize,
  });

  final SaidIn said;
  final String words;
  final NamedFile named;
  final String written;
  final Color? ground;
  final double fontSize;

  @override
  ConsumerState<NamedFileChip> createState() => _NamedFileChipState();
}

class _NamedFileChipState extends ConsumerState<NamedFileChip> {
  /// Whether the pointer is over it.
  var _over = false;

  void _open(FileIn file) => ref
      .read(sidePanelProvider.notifier)
      .openNamed(
        widget.said.chat,
        file,
        first: widget.named.first,
        last: widget.named.last,
      );

  @override
  Widget build(BuildContext context) {
    final NamedFileChip(:words, :named, :written, :ground, :fontSize) = widget;
    final palette = Palette.of(context);
    Widget chip(VoidCallback onTap) => Semantics(
      // Its own, among the words a screen reader reads as one.
      container: true,
      link: true,
      label: 'Open $words',
      onTap: onTap,
      excludeSemantics: true,
      child: TouchTarget(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _over = true),
          onExit: (_) => setState(() => _over = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AsWritten(
              words: written,
              child: StateFade(
                on: _over,
                builder: (context, over, _) => FileChip(
                  path: named.files.first.path,
                  name: named.name,
                  ground: Color.lerp(
                    ground ?? palette.hoverRaised,
                    Color.alphaBlend(palette.line2, palette.page),
                    over,
                  ),
                  fontSize: fontSize,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (named.files case [final file]) {
      return PathTip(
        path: [file.path, ?named.first].join(':'),
        does: 'Click to open',
        child: chip(() => _open(file)),
      );
    }
    final labels = named.labels;
    return Popover(
      anchor: (context, toggle) => chip(toggle),
      panel: (context, close) => DefaultTextStyle.merge(
        style: const TextStyle(fontFamily: Fonts.code),
        child: MenuPanel(
          children: [
            for (final (index, file) in named.files.indexed)
              MenuItem(
                label: labels[index],
                lead: (size) => FileMark(path: file.path, size: size),
                onTap: () {
                  close();
                  _open(file);
                },
              ),
          ],
        ),
      ),
    );
  }
}
