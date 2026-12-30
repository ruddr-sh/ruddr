import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/message_words.dart'
    show imageTokens, markedImagesIn, messageWordsOf;

import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import 'entry.dart';
import 'find_scan.dart' show SaidFound;
import 'thread_routing.dart' show threadTagIn;

/// What a Find finds [item] as (S758), its words unread: your words, its
/// agent's, or a mail between agents. Null for what no Find looks in: what a
/// tool was given or printed, an error of its program's, and Ruddr's own
/// lines, a resume's too, which are notices.
ChatFoundKind? foundAs(ChatItem item) => switch (item.kind) {
  ChatItemKind.userText => ChatFoundKind.yours,
  ChatItemKind.assistantText || ChatItemKind.progressNote
      when item.failureCause == null =>
    ChatFoundKind.agent,
  ChatItemKind.fromAgent => ChatFoundKind.mailIn,
  ChatItemKind.toAgent || ChatItemKind.startedAgent => ChatFoundKind.mailOut,
  _ => null,
};

/// What [item] says, and what a Find finds it as ([foundAs]): its words as
/// they're read, on one line, none of their Markdown's signs. Null for what no
/// Find looks in.
({ChatFoundKind kind, String words})? saidIn(ChatItem item) {
  final kind = foundAs(item);
  if (kind == null) return null;
  final text = item.text ?? '';
  final said = kind == ChatFoundKind.yours
      ? _withoutImages(threadTagIn(text)?.words ?? text)
      : text;
  return (kind: kind, words: onOneLine(messageWordsOf(said)));
}

/// [text] on one line, each run of spaces one, with none of the signs that
/// end a line's words ([KeptSaid]).
String onOneLine(String text) => text.replaceAll(_spaces, ' ').trim();

final _spaces = RegExp(r'[\s\x00-\x1f]+');

/// [text], a message of yours, without its images' paths and the marks
/// that stand for them: they're no words of yours. A mark within your
/// words, `[image 1]`, is one where your bubble draws the image there
/// ([markedImagesIn]): in code, or past its images, it stays as written.
String _withoutImages(String text) {
  final (:words, :images) = ChatImages.apart(text);
  final marked = markedImagesIn(words, images);
  if (marked.isEmpty) return words;
  return words.replaceAllMapped(
    imageTokens,
    (token) => marked.contains(int.parse(token[1]!)) ? '' : token[0]!,
  );
}

/// One thing said in a chat, as the chat's kept words hold it (S836): a line
/// of the words themselves, then, past a sign no text has, what a Find tells
/// of it.
final class KeptSaid {
  const KeptSaid({
    required this.words,
    required this.kind,
    required this.itemId,
    required this.at,
    this.source,
    this.offset = 0,
    this.thread,
    this.mail,
  });

  /// On one line ([onOneLine]); the names of a message's images each apart
  /// ([apart]), as a Find looks in one at a time.
  final String words;
  final ChatFoundKind kind;
  final String itemId;
  final DateTime at;

  /// Which of its chat's transcripts holds its line, by its number among
  /// those its chat's kept words name, and where the line starts there; null
  /// for what only Ruddr holds.
  final int? source;
  final int offset;

  /// The side thread it was said in, for what only Ruddr holds: a
  /// transcript's line is its thread's by where it stands, as its spans tell.
  final int? thread;

  /// A mail's line, its words left out, for the chat's own readers to name
  /// the agent it came from or went to ([SaidFound.mail]).
  final ItemEntry? mail;

  /// What parts the words from the rest: a hit past it is none.
  static const sign = 0x01;
  static const newline = 0x0a;

  /// What stands between the names of a message's images, which no name has.
  static const apart = '\x02';
  static const _apart = 0x02;

  /// Its [words] as [looked] for finds them: of several images, the names that
  /// hold them alone.
  String heldBy(FindWords looked) => words.contains(apart)
      ? words.split(apart).where(looked.heldBy).join(', ')
      : words;

  static const _letters = {
    ChatFoundKind.yours: 'y',
    ChatFoundKind.agent: 'a',
    ChatFoundKind.mailIn: 'i',
    ChatFoundKind.mailOut: 'o',
    ChatFoundKind.attached: 'x',
  };
  static final _kinds = {
    for (final MapEntry(:key, :value) in _letters.entries) value: key,
  };

  /// Its line, its newline with it. Its time comes first, for a look through
  /// many to read alone.
  void writeTo(StringSink out) {
    out
      ..write(words)
      ..write('\x01')
      ..write(at.microsecondsSinceEpoch.toRadixString(36))
      ..write('\t')
      ..write(_letters[kind])
      ..write('\t')
      ..write(source ?? '-')
      ..write('\t')
      ..write((source == null ? thread ?? 0 : offset).toRadixString(36))
      ..write('\t')
      ..write(itemId);
    if (mail case final mail?) {
      out
        ..write('\t')
        ..write(
          jsonEncode({
            'item': mail.item.toJson(),
            'pid': ?mail.peer?.pid,
            'socket': ?mail.peer?.socket,
          }),
        );
    }
    out.write('\n');
  }

  /// The one [line] holds, its newline left out; null for a line that isn't
  /// one.
  static KeptSaid? parse(String line) {
    final sign = line.lastIndexOf('\x01');
    if (sign < 0) return null;
    final rest = line.substring(sign + 1).split('\t');
    if (rest.length < 5) return null;
    final kind = _kinds[rest[1]];
    final at = int.tryParse(rest[0], radix: 36);
    final place = int.tryParse(rest[3], radix: 36);
    if (kind == null || at == null || place == null) return null;
    final source = int.tryParse(rest[2]);
    return KeptSaid(
      words: line.substring(0, sign),
      kind: kind,
      itemId: rest[4],
      at: DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
      source: source,
      offset: source == null ? 0 : place,
      thread: source != null || place == 0 ? null : place,
      mail: rest.length < 6 ? null : _mailOf(rest[5]),
    );
  }

  static ItemEntry _mailOf(String kept) {
    final json = jsonDecode(kept) as Map<String, Object?>;
    final (pid, socket) = (json['pid'] as int?, json['socket'] as String?);
    return ItemEntry(
      ChatItem.fromJson(json['item']! as Map<String, Object?>),
      peer: pid == null && socket == null ? null : (pid: pid, socket: socket),
    );
  }

  /// Which thing said the line whose [sign] stands at [at] in [bytes] is: a
  /// number its kind and its item's id make (FNV-1a), the same for the same
  /// two, with nothing decoded, as a word of three letters is in every line.
  static int whichAt(Uint8List bytes, int at, int to) {
    var which = 0xcbf29ce484222325;
    var tabs = 0;
    for (var i = at + 1; i < to; i++) {
      final byte = bytes[i];
      if (byte == 0x09) {
        if (++tabs == 5) break;
      } else if (tabs == 1 || tabs == 4) {
        which = (which ^ byte) * 0x100000001b3;
      }
    }
    return which;
  }

  /// The time of the line whose [sign] stands at [at] in [bytes], in
  /// microseconds, with nothing decoded.
  static int timeAt(Uint8List bytes, int at, int to) {
    var time = 0;
    for (var i = at + 1; i < to; i++) {
      final byte = bytes[i];
      if (byte >= 0x30 && byte <= 0x39) {
        time = time * 36 + byte - 0x30;
      } else if (byte >= 0x61 && byte <= 0x7a) {
        time = time * 36 + byte - 0x57;
      } else {
        break;
      }
    }
    return time;
  }
}

/// Finds the lines of kept words ([KeptSaid]) that hold every word looked
/// for, small or capital and with or without accents, as [FindWords] reads
/// them: in their bytes, none decoded.
///
/// It goes from one place where the longest word may end to the next, by its
/// last letters, most bytes never read: 260 MB in some 0.3 to 0.8 s, where a
/// look at each byte takes 4 to 5. A step counted in letters never goes too
/// far in bytes, as a letter is one byte or more; and each byte of a letter
/// that isn't ASCII's is looked at, as it may be one with an accent.
final class SaidLook {
  SaidLook(FindWords words)
    : _parts = [
        for (final part in [
          ...words.parts,
        ]..sort((a, b) => b.length.compareTo(a.length)))
          _Part(part),
      ];

  final List<_Part> _parts;

  /// Tells [found] each line of `bytes[from, to)`, whole lines alone, that
  /// holds them, all in one name where it's several images': where it starts,
  /// where its words end, and where it ends, its newline left out.
  void linesIn(
    Uint8List bytes,
    int from,
    int to,
    void Function(int start, int sign, int end) found,
  ) {
    if (_parts.isEmpty) return;
    final longest = _parts.first;
    final skips = longest.skips;
    final past = longest.length - 1;
    var i = from + past;
    while (i < to) {
      final skip = skips[bytes[i]];
      if (skip != 0) {
        i += skip;
        continue;
      }
      if (!longest.endsAt(bytes, i, from)) {
        i++;
        continue;
      }
      // Where the words end, and the image's name it stands in, of several.
      var sign = -1;
      var apart = -1;
      var end = i + 1;
      for (; end < to; end++) {
        final byte = bytes[end];
        if (byte >= 0x20) continue;
        if (byte == KeptSaid.newline) break;
        if (byte == KeptSaid.sign) {
          sign = end;
        } else if (byte == KeptSaid._apart && sign < 0 && apart < 0) {
          apart = end;
        }
      }
      // One past the words' end is what the line keeps of them.
      if (sign >= 0) {
        var start = i;
        while (start > from && bytes[start - 1] >= 0x20) {
          start--;
        }
        final until = apart < 0 ? sign : apart;
        if (_parts.skip(1).every((part) => part.isIn(bytes, start, until))) {
          while (start > from && bytes[start - 1] != KeptSaid.newline) {
            start--;
          }
          found(start, sign, end);
        } else if (apart >= 0) {
          // The next image's name may.
          i = apart + 1 + past;
          continue;
        }
      }
      i = end + 1 + past;
    }
  }
}

/// One word looked for, folded ([foldWords]).
final class _Part {
  _Part(String word) : _units = Uint16List.fromList(word.codeUnits) {
    final last = _units.length - 1;
    skips.fillRange(0, 0x80, _units.length > 255 ? 255 : _units.length);
    for (final (index, unit) in _units.indexed) {
      if (unit >= 0x80) continue;
      final skip = last - index > 255 ? 255 : last - index;
      skips[unit] = skip;
      if (unit >= 0x61 && unit <= 0x7a) skips[unit - 0x20] = skip;
    }
  }

  final Uint16List _units;

  int get length => _units.length;

  /// How far on from each byte the word may end next: 0 for one it may end
  /// with, and for each of a letter's past ASCII.
  final skips = Uint8List(256);

  /// Whether it stands in `bytes[from, to)`.
  bool isIn(Uint8List bytes, int from, int to) {
    for (var i = from + length - 1; i < to;) {
      final skip = skips[bytes[i]];
      if (skip != 0) {
        i += skip;
      } else if (endsAt(bytes, i, from)) {
        return true;
      } else {
        i++;
      }
    }
    return false;
  }

  /// Whether it ends at [at] in [bytes], starting at [from] or after.
  bool endsAt(Uint8List bytes, int at, int from) {
    for (var index = _units.length - 1; index >= 0;) {
      if (at < from) return false;
      final byte = bytes[at];
      int? unit;
      if (byte < 0x80) {
        unit = byte >= 0x41 && byte <= 0x5a ? byte + 0x20 : byte;
        at--;
      } else {
        // A letter's bytes, back to its first.
        var first = at;
        while (first > from && bytes[first] & 0xc0 == 0x80) {
          first--;
        }
        final lead = bytes[first];
        final more = at - first;
        if (lead >= 0xc0 && lead < 0xe0 && more == 1) {
          unit = foldedUnit((lead & 0x1f) << 6 | bytes[at] & 0x3f);
        } else if (lead >= 0xe0 && lead < 0xf0 && more == 2) {
          unit = foldedUnit(
            (lead & 0x0f) << 12 |
                (bytes[first + 1] & 0x3f) << 6 |
                bytes[at] & 0x3f,
          );
        } else if (lead >= 0xf0 && more == 3) {
          // Two units, the second of which comes first here.
          final code =
              ((lead & 0x07) << 18 |
                  (bytes[first + 1] & 0x3f) << 12 |
                  (bytes[first + 2] & 0x3f) << 6 |
                  bytes[at] & 0x3f) -
              0x10000;
          if (index == 0 || _units[index] != 0xdc00 | code & 0x3ff) {
            return false;
          }
          index--;
          unit = 0xd800 | code >> 10;
        } else {
          return false;
        }
        at = first - 1;
        // An accent written after its letter is none of the word's, but
        // that a word may not end with one alone: the letter's end is found.
        if (unit == null) {
          if (index == _units.length - 1) return false;
          continue;
        }
      }
      if (unit != _units[index]) return false;
      index--;
    }
    return true;
  }
}
