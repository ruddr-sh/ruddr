import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/find_words.dart';

import '../reads_aside.dart';
import 'said_words.dart';

/// What a look through kept words is asked: the words, as you typed them; the
/// chats, in the order they're looked through, each its words' file and how
/// much of that is whole; and how many of each it tells, [most].
typedef LookAsk = ({
  String words,
  List<({int chatId, String path, int size})> chats,
  int most,
});

/// What a look found in a chat, all of it: how many things said there hold
/// the words, and the newest of them, the newest first.
typedef LookTold = ({
  int chatId,
  int count,
  List<({KeptSaid said, Excerpt excerpt})> newest,
});

/// What a look tells as it goes: the chats it found some in since it last did,
/// and how many of them all it's [through], those with nothing found too.
typedef LookSaid = ({List<LookTold> found, int through});

/// What starts a look ([KeptLook.start]).
typedef KeptLookStart =
    void Function() Function(
      LookAsk ask, {
      required void Function(List<LookTold> found, int through) told,
      required void Function(String? failed) over,
    });

/// Looks through the words kept of each chat (S836; KeptWords) for those you
/// typed, in an isolate of its own, one chat after another, each from its end:
/// a megabyte at a time, of which it keeps nothing. It tells what it found and
/// how far it is about every [tellsEvery], each chat once it's through it, and
/// never a part of one. One thing said that its chat's transcripts tell twice
/// is found once.
///
/// It's asked to stop between two of them, and closes its file then: an
/// isolate killed as it reads would leave it open.
final class KeptLook {
  static const tellsEvery = Duration(milliseconds: 20);
  static const _piece = 1024 * 1024;

  /// Starts one for [ask], which gives each batch it found to [told], with how
  /// many of the chats it's through, then calls [over], once: with why, by its
  /// kind alone, where it couldn't go on. Returns what stops it: nothing is
  /// told after.
  static void Function() start(
    LookAsk ask, {
    required void Function(List<LookTold> found, int through) told,
    required void Function(String? failed) over,
  }) {
    return readTelling<LookAsk, LookSaid>(
      _run,
      ask,
      name: 'look',
      told: (said) => told(said.found, said.through),
      over: over,
    );
  }

  static Future<void> _run(LookAsk ask, ReadTold<LookSaid> to) async {
    final (:words, :chats, :most) = ask;
    final asked = FindWords.of(words);
    final look = SaidLook(asked);
    final buffer = Uint8List(_piece);
    final since = Stopwatch()..start();
    var found = <LookTold>[];
    var (through, toldThrough) = (0, 0);
    void tell() {
      if (found.isEmpty && through == toldThrough) return;
      to.tell((found: found, through: through));
      found = [];
      toldThrough = through;
      since.reset();
    }

    for (final (index, (:chatId, :path, :size)) in chats.indexed) {
      through = index;
      final chat = _Chat(chatId, most);
      final RandomAccessFile file;
      try {
        file = await File(path).open();
      } on FileSystemException {
        // Deleted, or made again, since.
        continue;
      }
      try {
        var before = size;
        while (before > 0 && !to.stopped()) {
          before = _lookBefore(file, before, buffer, look, chat);
          // What stops it comes between two pieces.
          await Future<void>.delayed(Duration.zero);
        }
      } finally {
        await file.close();
      }
      if (to.stopped()) return;
      if (chat.count > 0) found.add(chat.tells(asked));
      through = index + 1;
      if (since.elapsed >= tellsEvery) tell();
    }
    through = chats.length;
    tell();
  }

  /// Looks through the piece of [file] before [to], whole lines alone, for
  /// [chat]; where the next one ends.
  static int _lookBefore(
    RandomAccessFile file,
    int to,
    Uint8List buffer,
    SaidLook look,
    _Chat chat,
  ) {
    for (var bytes = buffer; ; bytes = Uint8List(bytes.length * 2)) {
      final from = to > bytes.length ? to - bytes.length : 0;
      file.setPositionSync(from);
      final end = file.readIntoSync(bytes, 0, to - from);
      var first = 0;
      if (from > 0) {
        while (first < end && bytes[first] != KeptSaid.newline) {
          first++;
        }
        first++;
        // One line longer than the piece.
        if (first >= end && end == to - from) continue;
      }
      if (first < end) {
        look.linesIn(
          bytes,
          first,
          end,
          (start, sign, end) => chat.found(bytes, start, sign, end),
        );
      }
      return first < end ? from + first : from;
    }
  }
}

/// What's found in one chat: how many, and the newest of them, as many as are
/// told.
final class _Chat {
  _Chat(this.chatId, this._most);

  final int chatId;
  final int _most;

  var count = 0;

  /// The newest's lines, the oldest of them first, none before their time.
  final _newest = <({int at, Uint8List line})>[];

  /// Which were found ([KeptSaid.whichAt]).
  final _seen = <int>{};

  void found(Uint8List bytes, int start, int sign, int end) {
    if (!_seen.add(KeptSaid.whichAt(bytes, sign, end))) return;
    count++;
    final at = KeptSaid.timeAt(bytes, sign, end);
    if (_newest.length >= _most && at <= _newest.first.at) return;
    var index = _newest.length;
    while (index > 0 && _newest[index - 1].at > at) {
      index--;
    }
    _newest.insert(index, (
      at: at,
      line: Uint8List.fromList(Uint8List.sublistView(bytes, start, end)),
    ));
    if (_newest.length > _most) _newest.removeAt(0);
  }

  LookTold tells(FindWords words) => (
    chatId: chatId,
    count: count,
    newest: [
      for (final (at: _, :line) in _newest.reversed)
        if (KeptSaid.parse(utf8.decode(line, allowMalformed: true))
            case final said?)
          (said: said, excerpt: excerptOf(said.heldBy(words), words)),
    ],
  );
}
