import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/goals.dart';
import '../model/pairing.dart' show AppPairing;
import '../model/shortcuts.dart';
import '../model/thread.dart';
import 'kept_box_draft.dart';
import 'kept_words.dart';
import 'pairing_state.dart' show appPairingProvider;
import 'window_place.dart';

// What you sent stays yours until the server has it (A515; chat.md, *Your
// message shows as you send it*): while one waits for the server, this
// device keeps it, so that a window closed, or a phone's app its system
// ended, sends it at its next start, under the same id. What you typed in a
// box that the server doesn't have is kept beside them (A533), until it
// does. They're the one thing of your chats that rests on a phone (chat.md,
// *The phone keeps none of your chats on itself*), so only what waits is in
// the file, it goes with its pairing, and no backup of the phone holds it.

/// How long a message of yours, or what you typed in a box, is on its way
/// before this device keeps it, whether or not the server was lost
/// meanwhile: an ordinary one, answered long before, is never written.
const keptAfter = Duration(seconds: 1);

/// Where a send of yours goes, and what draws it there on its way.
@immutable
sealed class SendTo {
  const SendTo();

  Map<String, Object?> _toJson();

  /// The place of the box it's written in.
  DraftPlace get box;

  /// What [json] says; null for a kind this build doesn't know, from a
  /// later one.
  static SendTo? _of(Map<String, Object?> json) => switch (json) {
    {'kind': 'message', 'chat': final int chat, 'shown': final String shown} =>
      ToChat(
        ChatId(chat),
        thread: switch (json['thread']) {
          final int thread => ChatThreadId(thread),
          _ => null,
        },
        shown: shown,
        goal: switch (json['goal']) {
          {'loop': final bool loop} && final Map<String, Object?> goal =>
            GoalLine(
              step: GoalStep.started,
              loop: loop,
              everySeconds: goal['every'] as int?,
            ),
          _ => null,
        },
        keepsDraft: json['keepsDraft'] == true,
        // A thread's reply's own box's, which has no number a chat's says.
        draft: json[json['thread'] is int ? 'box' : 'draft'] as int?,
      ),
    _ => null,
  };
}

/// A message to [chat], or a reply in its [thread].
final class ToChat extends SendTo {
  const ToChat(
    this.chat, {
    this.thread,
    required this.shown,
    this.goal,
    this.keepsDraft = false,
    this.draft,
  });

  final ChatId chat;
  final ChatThreadId? thread;

  /// Its words as its agent gets them, which its bubble shows.
  final String shown;

  /// The goal or the loop it sets, if one.
  final GoalLine? goal;

  /// Whether it goes leaving its chat's draft as it is ([Sending]).
  final bool keepsDraft;

  /// Its box's draft as it first went, by its number; null with none told.
  final int? draft;

  @override
  DraftPlace get box => switch (thread) {
    final thread? => DraftPlace(DraftPlaceKind.thread, thread.value),
    null => DraftPlace.chat(chat, ''),
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'message',
    'chat': chat.value,
    'thread': ?thread?.value,
    'shown': shown,
    if (goal case final goal?)
      'goal': {'loop': goal.loop, 'every': ?goal.everySeconds},
    if (keepsDraft) 'keepsDraft': true,
    thread == null ? 'draft' : 'box': ?draft,
  };
}

/// A send of yours that waits for the server, as this device keeps it: the
/// id it goes with, when you sent it, your words as they go, the images
/// they carry, the chips you picked in them, and where it goes.
@immutable
final class KeptSend {
  const KeptSend({
    required this.sendId,
    required this.at,
    required this.to,
    required this.words,
    this.images = const [],
    this.chips = const [],
  });

  final String sendId;
  final DateTime at;
  final SendTo to;
  final String words;
  final List<YourImage> images;
  final List<MessageChip> chips;

  /// How long one goes by itself: the server lets go of a send's id after a
  /// day, so one it had taken would be typed twice.
  static const lasts = Duration(days: 1);

  /// Why one older than that comes back to its box.
  static const tooOld = 'it waited over a day';

  Map<String, Object?> _toJson() => {
    'id': sendId,
    'at': at.toUtc().toIso8601String(),
    'to': to._toJson(),
    'words': words,
    if (images.isNotEmpty)
      'images': [for (final image in images) imageToJson(image)],
    if (chips.isNotEmpty) 'chips': [for (final chip in chips) chipToJson(chip)],
  };

  static KeptSend? _of(Object? json) {
    if (json case {
      'id': final String sendId,
      'at': final String at,
      'to': final Map<String, Object?> to,
      'words': final String words,
    }) {
      final (sent, where) = (DateTime.tryParse(at), SendTo._of(to));
      if (sent == null || where == null) return null;
      return KeptSend(
        sendId: sendId,
        at: sent.toLocal(),
        to: where,
        words: words,
        images: [
          for (final image in json['images'] as List? ?? const [])
            ?imageFromJson(image),
        ],
        chips: [
          for (final chip in json['chips'] as List? ?? const [])
            ?chipFromJson(chip),
        ],
      );
    }
    return null;
  }
}

/// What this device keeps of what waits for the server: the [sends], in the
/// order they were kept, what you typed in each of the [boxes] that the
/// server doesn't have (A533), and the [pairing] with it they go through.
@immutable
final class KeptSends {
  const KeptSends(this.pairing, this.sends, {this.boxes = const []});

  /// Nothing waits.
  static const none = KeptSends(null, []);

  final String? pairing;
  final List<KeptSend> sends;
  final List<KeptBoxDraft> boxes;

  bool get isEmpty => sends.isEmpty && boxes.isEmpty;
}

/// The file this device keeps what waits for the server in: there only
/// while something does. Its folder is in no backup of a phone's.
class KeptSendsFile with KeptWhole<KeptSends> {
  KeptSendsFile(this.file);

  final File file;

  /// `unsent/sends.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static KeptSendsFile? here() => switch (keptFileHere('unsent/sends.json')) {
    final file? => KeptSendsFile(file),
    null => null,
  };

  /// Lets go of all it keeps, as the pairing it was sent through ends.
  void forget() => keep(KeptSends.none);

  @override
  Future<KeptSends> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // Nothing waits.
      return KeptSends.none;
    }
  }

  @override
  Future<void> write(KeptSends kept) async {
    if (!kept.isEmpty) return writeWhole(file, encode(kept));
    if (file.existsSync()) await file.delete();
  }

  /// [kept] as what waits; none for what can't be read as it.
  static KeptSends decode(String kept) {
    try {
      final json = jsonDecode(kept);
      if (json case {
        'pairing': final String pairing,
        'sends': final List<Object?> sends,
      }) {
        return KeptSends(
          pairing,
          [for (final send in sends) ?KeptSend._of(send)],
          // None from a build before them.
          boxes: [
            if (json['boxes'] case final List<Object?> boxes)
              for (final box in boxes) ?KeptBoxDraft.fromJson(box),
          ],
        );
      }
    } on FormatException {
      // Not what waits.
    }
    return KeptSends.none;
  }

  static String encode(KeptSends kept) => jsonEncode({
    'pairing': kept.pairing,
    'sends': [for (final send in kept.sends) send._toJson()],
    if (kept.boxes.isNotEmpty)
      'boxes': [for (final box in kept.boxes) box.toJson()],
  });
}

/// Where this device keeps what waits for the server, which `main` sets;
/// none in tests, unless one gives it.
final keptSendsFileProvider = Provider<KeptSendsFile?>((ref) => null);

/// What it kept as the window started, which `main` sets.
final keptSendsAtStartProvider = Provider<KeptSends>((ref) => KeptSends.none);

/// What names this app's pairing with its server, which what waits is tied
/// to: never its token. None while it isn't paired.
final pairingNameProvider = Provider<String?>((ref) {
  if (ref.watch(appPairingProvider) != AppPairing.paired) return null;
  return switch (ref.read(backendProvider).pairedToken) {
    final token? => '${sha256.convert(utf8.encode(token))}',
    null => null,
  };
});

/// What waits for the server now, kept on this device.
final keptSendsProvider = Provider<KeepsSends>(KeepsSends.new);

/// Keeps each send of yours that waits for the server, from when it begins
/// to until the server answers it or you take it back, and what you typed in
/// each box that the server doesn't have, until it does. An app that isn't
/// paired keeps none.
class KeepsSends {
  KeepsSends(this._ref) : _started = _ref.read(keptSendsAtStartProvider);

  final Ref _ref;

  /// What the last start left, until this app's pairing is known.
  KeptSends? _started;

  /// What of it is this pairing's, until it goes on ([left]).
  var _left = const <KeptSend>[];
  var _boxesLeft = const <KeptBoxDraft>[];

  final _sends = <String, KeptSend>{};
  final _boxes = <DraftPlace, KeptBoxDraft>{};
  String? _pairing;

  /// What the last start left waiting through [pairing], this app's, in
  /// the order you sent it, given once.
  List<KeptSend> left(String pairing) {
    _paired(pairing);
    final left = _left;
    _left = const [];
    return left;
  }

  /// What the last start left typed in your boxes through [pairing], this
  /// app's, given once.
  List<KeptBoxDraft> boxesLeft(String pairing) {
    _paired(pairing);
    final left = _boxesLeft;
    _boxesLeft = const [];
    return left;
  }

  /// Keeps [box], in place of what it kept of it.
  void keepBox(KeptBoxDraft box) {
    if (_ref.read(pairingNameProvider) case final pairing?) _paired(pairing);
    if (_pairing == null) return;
    _boxes[box.place] = box;
    _write();
  }

  /// The box at [place] is the server's, or went.
  void letBoxGo(DraftPlace place) {
    if (_boxes.remove(place) != null) _write();
  }

  /// Keeps [send] while it waits.
  void keep(KeptSend send) {
    if (_ref.read(pairingNameProvider) case final pairing?) _paired(pairing);
    if (_pairing == null) return;
    _sends[send.sendId] = send;
    _write();
  }

  /// The send [sendId] waits no more.
  void letGo(String sendId) {
    if (_sends.remove(sendId) != null) _write();
  }

  /// This app is paired, by [pairing]: what the last start left through it
  /// is kept on, and what it left through another goes.
  void _paired(String pairing) {
    _pairing = pairing;
    final started = _started;
    _started = null;
    if (started == null || started.isEmpty) return;
    if (started.pairing != pairing) return _write();
    _left = [...started.sends]..sort((a, b) => a.at.compareTo(b.at));
    for (final send in _left) {
      _sends[send.sendId] = send;
    }
    // One whose words a send of it holds went in it, a quit between the two.
    _boxesLeft = [
      for (final box in started.boxes)
        if (!_left.any(
          (send) => send.to.box == box.place && !box.at.isAfter(send.at),
        ))
          box,
    ];
    for (final box in _boxesLeft) {
      _boxes[box.place] = box;
    }
  }

  void _write() {
    if (!_ref.mounted) return;
    _ref
        .read(keptSendsFileProvider)
        ?.keep(
          KeptSends(
            _pairing,
            List.unmodifiable(_sends.values),
            boxes: List.unmodifiable(_boxes.values),
          ),
        );
  }
}
