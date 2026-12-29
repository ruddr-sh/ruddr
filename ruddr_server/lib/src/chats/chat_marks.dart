import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:serverpod/serverpod.dart' show SerializationManager;

import '../generated/protocol.dart';
import '../whole_file.dart';
import 'chat_streams.dart' show mapFrom;

/// What an app holds of a chat's turn, by the digest of the turn as it was
/// sent, that of its foot ([MarkMaker.turn]), and that of each of its
/// decisions and pages ([MarkMaker.record]): each on its own, so that the
/// first that differs says so, whatever the others' reads wait for.
typedef TurnMark = ({String turn, String foot, Set<String> records});

/// How many bytes of a digest a mark holds, and how many characters they
/// make.
const _digestBytes = 6;
const _digestLength = _digestBytes * 4 ~/ 3;

/// What an app holds of a chat's map: how many stretches, and the digests
/// of all of it and of what comes before its newest stretch, which grows:
/// a map that only grew since is told from there on ([MarkMaker.grown]).
typedef MapMark = ({int stretches, String before, String whole});

/// What an app holds of a chat as the server sent it (S643; HeldChat): the
/// digest of each part of it that nothing changed since it came. A stream
/// opened again compares each with the part as it's read then, and sends
/// what differs: a change the server never told, or the app never heard,
/// is a difference like any other. The server keeps none of them, and the
/// app only keeps the last it was given and gives it back, as [text] has
/// it.
///
/// It leaves out what's always sent, whatever the app holds: its draft, its
/// goal and loop, the threads answered, its agent's screen, its history's
/// date and whether the server is caught up with it.
final class ChatMark {
  const ChatMark({this.turn, this.state, this.threads, this.map});

  /// The mark [text] says, as [ChatMark.text] made it; [none] for any other
  /// text.
  factory ChatMark.read(String text) {
    if (text.split('.') case [
      final turn,
      final foot,
      final records,
      final state,
      final threads,
      final stretches,
      final before,
      final whole,
    ]) {
      return ChatMark(
        turn: turn.isEmpty
            ? null
            : (turn: turn, foot: foot, records: _digestsIn(records)),
        state: state.isEmpty ? null : state,
        threads: threads.isEmpty ? null : threads,
        map: switch (int.tryParse(stretches)) {
          final stretches? => (
            stretches: stretches,
            before: before,
            whole: whole,
          ),
          null => null,
        },
      );
    }
    return none;
  }

  /// The mark of a chat no part of which an app holds.
  static const none = ChatMark();

  final TurnMark? turn;
  final String? state;
  final String? threads;
  final MapMark? map;

  /// This mark as the app keeps it, some 60 characters and 8 for each
  /// decision and page of its turn; empty for [none].
  String get text =>
      turn == null && state == null && threads == null && map == null
      ? ''
      : [
          turn?.turn ?? '',
          turn?.foot ?? '',
          turn?.records.join() ?? '',
          state ?? '',
          threads ?? '',
          '${map?.stretches ?? ''}',
          map?.before ?? '',
          map?.whole ?? '',
        ].join('.');

  /// The digests [text] holds one after another, each as long as
  /// [MarkMaker] makes them.
  static Set<String> _digestsIn(String text) => {
    for (var at = 0; at + _digestLength <= text.length; at += _digestLength)
      text.substring(at, at + _digestLength),
  };

  /// Whether what [part] marks, the chat's state, its threads or its map as
  /// it stands, is as this mark says the app holds it. Its turn is compared
  /// as its records are read, each on its own ([TurnMark]).
  bool holds(ChatMark part) =>
      (part.state == null || part.state == state) &&
      (part.threads == null || part.threads == threads) &&
      (part.map == null || part.map == map);

  /// This mark with what [part] marks, which the app holds from now on.
  ChatMark holding(ChatMark part) => ChatMark(
    turn: part.turn ?? turn,
    state: part.state ?? state,
    threads: part.threads ?? threads,
    map: part.map ?? map,
  );

  /// This mark but for [parts], which the app holds as it was sent no more
  /// ([changedBy]).
  ChatMark without(Set<MarkedPart> parts) => ChatMark(
    turn: parts.contains(MarkedPart.turn) ? null : turn,
    state: parts.contains(MarkedPart.state) ? null : state,
    threads: parts.contains(MarkedPart.threads) ? null : threads,
    map: parts.contains(MarkedPart.map) ? null : map,
  );

  /// The parts an event of [kind] changes, in a chat the app holds: each is
  /// marked no more, as the app holds what it made of the event, not what
  /// the server sent. What comes and goes between two openings would read
  /// as never changed otherwise, as a thread that goes while the app is
  /// away, taken back (S600).
  static Set<MarkedPart> changedBy(ChatModelEventKind kind) => switch (kind) {
    ChatModelEventKind.items ||
    ChatModelEventKind.turn ||
    ChatModelEventKind.decision ||
    ChatModelEventKind.page ||
    ChatModelEventKind.decisionMoved ||
    ChatModelEventKind.pageMoved => const {MarkedPart.turn},
    ChatModelEventKind.state => const {MarkedPart.state},
    ChatModelEventKind.threads => const {MarkedPart.threads},
    ChatModelEventKind.map => const {MarkedPart.map},
    // What's always sent, marked by none.
    ChatModelEventKind.draft ||
    ChatModelEventKind.screen ||
    ChatModelEventKind.historyExpiry ||
    ChatModelEventKind.caughtUp ||
    ChatModelEventKind.answered ||
    ChatModelEventKind.goal ||
    // What says how the chat stands, changing none of it.
    ChatModelEventKind.listed ||
    ChatModelEventKind.model ||
    ChatModelEventKind.held ||
    ChatModelEventKind.follows => const {},
    ChatModelEventKind.gone ||
    ChatModelEventKind.unknown => const {...MarkedPart.values},
  };
}

/// A part of a chat a [ChatMark] marks: its turn, with the decisions and
/// pages it holds and its chat's own pages; its state; its threads; its
/// map.
enum MarkedPart { turn, state, threads, map }

/// The digests of what the server keeps and compares again as each device
/// connects, a chat's items and its map's stretches and days: each made
/// once, of the thing as it's sent, and held with it (S820). A chat that stands is so
/// compared with nothing of it encoded, nor made to be sent. One that
/// changes is another thing, with a digest of its own, whether or not
/// anyone told it did. They name no device and no key, so every device's
/// [MarkMaker] shares them, putting its own over them.
final class KeptDigests {
  /// The digests of items as [sent] makes them to be sent, a pure function
  /// of the item; as they are without it.
  KeptDigests({ChatItem Function(ChatItem item)? sent})
    : _sent = sent ?? ((item) => item);

  final ChatItem Function(ChatItem item) _sent;
  final _items = Expando<String>('items\' digests');
  final _feet = Expando<String>('feet\'s digests');
  final _stretches = Expando<String>('stretches\' digests');
  final _days = Expando<String>('days\' digests');

  /// The digest of [item], as it's kept, as it's sent.
  String item(ChatItem item) =>
      _items[item] ??= MarkMaker.digest('item', _sent(item));

  /// The digest of [item], as it's kept, as it's sent, but for its place in
  /// its run: of a turn's newest, its foot ([MarkMaker.turn]).
  String foot(ChatItem item) => _feet[item] ??= MarkMaker.digest(
    'foot',
    _sent(item).copyWith(runId: null, runAt: null),
  );

  /// The digest of [stretch], one of a chat's map's.
  String stretch(MapStretch stretch) =>
      _stretches[stretch] ??= MarkMaker.digest('stretch', stretch);

  /// The digest of [day], one of a chat's map's.
  String day(MapDay day) => _days[day] ??= MarkMaker.digest('day', day);
}

/// Makes the digests of [ChatMark]s for one device's stream (S643), of what
/// the server sends of each chat, as it sends it: with [key], the server's
/// own ([keyAt]), so that none another server gave matches; and with the
/// stream's [view] and whether it takes [cards], so that none a stream of
/// another device gave does. Those of a chat's items and its map's
/// stretches are [digests]', which the server's streams share.
final class MarkMaker {
  MarkMaker({
    required String key,
    ChatView? view,
    required bool cards,
    KeptDigests? digests,
  }) : _of = '$key ${jsonEncode(view)} $cards',
       _digests = digests ?? KeptDigests();

  final String _of;
  final KeptDigests _digests;

  /// A key for a server's marks, no other's.
  static String newKey() {
    final random = Random.secure();
    return base64Url.encode([
      for (var byte = 0; byte < _keyBytes; byte++) random.nextInt(256),
    ]);
  }

  static const _keyBytes = 16;

  /// The name of the file a server keeps its key in ([keyAt]).
  static const keyFile = 'marks.key';

  /// The key kept in [dataFolder] ([keyFile]), made there once, so that a
  /// mark holds as long as what it marks is the same, whichever start gave
  /// it (S819). It's in no backup, restore.sh sets it aside with the data it
  /// replaces, and it goes where the copy from before an update is put back
  /// (WayBack.putBack, install.sh): no mark given since the backup or the
  /// copy was made says anything of the older data. One that can't be read
  /// or kept is this start's alone, as [log] says, and every chat then comes
  /// whole.
  static Future<String> keyAt(
    String dataFolder, {
    void Function(String message)? log,
  }) async {
    final file = File('$dataFolder/$keyFile');
    try {
      if (await file.exists()) {
        final kept = (await file.readAsString()).trim();
        if (_isKey(kept)) return kept;
      }
      final made = newKey();
      await writeFileWhole(file.path, made);
      return made;
    } on FileSystemException catch (error) {
      log?.call('could not keep the marks\' key in ${file.path}: $error');
      return newKey();
    }
  }

  static bool _isKey(String text) {
    try {
      return base64Url.decode(text).length == _keyBytes;
    } on FormatException {
      return false;
    }
  }

  /// [turn], chat [chatId]'s as it's kept, as it's sent, by its items' own
  /// digests; and its foot: its newest item, but for its place in its run,
  /// which a turn read with its newest page alone may not know yet. The foot
  /// says that a turn went on, however far up it's read.
  ({String turn, String foot}) turn(int chatId, ChatTurn turn) => (
    turn: _digest(chatId, 'turn', [
      turn.copyWith(items: const []),
      [for (final item in turn.items) _digests.item(item)].join(),
    ]),
    foot: _digest(chatId, 'foot', switch (turn.items.lastOrNull) {
      final newest? => _digests.foot(newest),
      null => '',
    }),
  );

  /// [card], a decision or a page of chat [chatId]'s model as it's sent.
  String record(int chatId, Object card) => _digest(chatId, 'record', card);

  /// [state], chat [chatId]'s.
  ChatMark state(int chatId, ChatState state) =>
      ChatMark(state: _digest(chatId, 'state', state));

  /// [threads], chat [chatId]'s.
  ChatMark threads(int chatId, List<ChatThread> threads) =>
      ChatMark(threads: _digest(chatId, 'threads', threads));

  /// [map], chat [chatId]'s: the whole is the digest of what comes before
  /// its newest stretch with that stretch.
  ChatMark map(int chatId, ChatMap map) {
    final newest = max(0, map.stretches.length - 1);
    final before = _mapBefore(chatId, map, newest);
    return ChatMark(
      map: (
        stretches: map.stretches.length,
        before: before,
        whole: _digest(chatId, 'map', [
          before,
          _mapPart(map, newest, map.stretches.length),
        ]),
      ),
    );
  }

  /// What changed in chat [chatId]'s [map] since the app came to hold it,
  /// [held] its mark, when it only grew: from the newest stretch the app
  /// holds on, as a map event tells it; null when what comes before that
  /// one changed too, or the app holds none.
  ChatMap? grown(int chatId, ChatMap map, MapMark? held) {
    if (held == null || held.stretches == 0) return null;
    final first = held.stretches - 1;
    return map.stretches.length >= first &&
            _mapBefore(chatId, map, first) == held.before
        ? mapFrom(map, first)
        : null;
  }

  /// The digest of [map]'s stretches before the [count]th, with the days
  /// that start in them.
  String _mapBefore(int chatId, ChatMap map, int count) =>
      _digest(chatId, 'map before', _mapPart(map, 0, count));

  /// [map]'s stretches from the [first] to before the [end]th, with the
  /// days that start in them, by their own digests.
  String _mapPart(ChatMap map, int first, int end) => [
    for (final stretch in map.stretches.sublist(first, end))
      _digests.stretch(stretch),
    for (final day in map.days)
      if (day.stretch >= first && day.stretch < end) _digests.day(day),
  ].join();

  /// The digest of chat [chatId]'s [part], [content] as the server sends
  /// it.
  String _digest(int chatId, String part, Object content) =>
      digest('$_of $chatId $part', content);

  /// The digest of [content] as the server sends it, which [of] says what
  /// it is, a server's key first ([newKey]): 48 bits, as each is compared
  /// with the one it stands for alone. What an app holds beside its chats
  /// is marked by it too (A461).
  static String digest(String of, Object content) => base64Url.encode(
    sha256
        .convert(
          utf8.encode(
            '$of ${SerializationManager.encodeForProtocol(content)}',
          ),
        )
        .bytes
        .sublist(0, _digestBytes),
  );
}
