import 'dart:async';

import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../serial.dart' show KeyedSerial;
import 'chat_images.dart';

/// What you leave in a box, as the server keeps it from any device
/// ([ChatDraft]): a chat's (SPEC §6), an issue's (S591; github.md, *An
/// issue, opened*), and any other's by its place (S748; PlaceDrafts): its
/// words, the pictures and chips in them, and what else the box holds. The
/// last write wins, whichever device it came from, and of words a device held
/// while it couldn't reach the server, those typed last ([DraftTyped]); of one
/// device's own, the one it made last, whichever came last ([DeviceWrites]). A
/// box's writes are stored one at a time, in the order they came, each
/// numbered past the last and dated by the server's clock, so a device that
/// hears an older one late drops it by its number; one of a box that holds
/// nothing clears it, numbered and dated as any write is.
final class BoxDrafts<K extends Object> {
  /// Its writes' waits count for the lock [name] ([KeyedSerial.name]). Its
  /// pictures are among [images]' own for drafts, whose use each write that
  /// takes one in or lets one go dates ([ChatImages.used]). What each device
  /// [made] of them is known here alone, unless other boxes go on as these.
  BoxDrafts(
    this._now, {
    required String name,
    this._images,
    DeviceWrites<Object>? made,
  }) : _writes = KeyedSerial(name),
       made = made ?? DeviceWrites();

  final DateTime Function() _now;

  final KeyedSerial<K> _writes;

  /// The last write each device made of each box.
  final DeviceWrites<Object> made;

  final ChatImages? _images;

  /// [at] to the millisecond, in UTC, as the database keeps it: the same
  /// before a restart and after.
  static DateTime toMillis(DateTime at) => DateTime.fromMillisecondsSinceEpoch(
    at.millisecondsSinceEpoch,
    isUtc: true,
  );

  /// Writes box [key] once its writes before are stored: [held] reads its
  /// draft as it stands then, and [change] gives what it holds from it, its
  /// time and its number, one more than the last or what [number] gives, or
  /// null to leave it as it is; [store] keeps the draft, then tells of it. A
  /// write [held], [change] or [store] refuses changes nothing, and fails.
  /// Returns the draft stored, or the one that stands.
  ///
  /// Words a device held for a while say when they were [typed]: the draft
  /// that stands stays where it was typed or cleared after them, on another
  /// device, and else theirs is dated by then. With [asTyped], what the box
  /// holds isn't yours typed again, as you discard a message staged from it,
  /// and its time stays. One older than another its device made leaves the box
  /// as it is ([DeviceWrites]): [box] names it there, where that isn't [key], as
  /// one of the many whose writes go by one key.
  ///
  /// With [unkept], it empties the box of a message that's kept already
  /// (S802): one the disk refuses stands all the same, as [unkept] holds and
  /// tells it, and is stored once the disk takes writes again. A server that
  /// starts before then empties the box by what the message kept ([BoxSend]).
  Future<ChatDraft> write(
    K key, {
    Object? box,
    required ChatDraft Function() held,
    required BoxHeld? Function(ChatDraft held, DateTime at, int version) change,
    required Future<void> Function(ChatDraft draft) store,
    int Function()? number,
    DraftTyped? typed,
    bool asTyped = false,
    void Function(ChatDraft draft)? unkept,
  }) => _writes.run(key, () async {
    // The answer is what the database stores.
    final before = held();
    if (made.isOld(box ?? key, typed?.write, stands: before.write)) {
      return before;
    }
    final now = toMillis(_now());
    final DateTime at;
    if (typed == null && asTyped) {
      at = before.at;
    } else {
      final when = typedWhen(
        typed,
        version: before.version,
        at: before.at,
        now: now,
        stands: before.write,
      );
      if (when == null) return before;
      at = when;
    }
    final version = number?.call() ?? before.version + 1;
    final holds = change(before, at, version);
    if (holds == null) return before;
    final draft = ChatDraft(
      text: holds.text,
      at: at,
      version: version,
      staged: [...?holds.staged],
      images: holds.images,
      chips: holds.chips,
      title: holds.title,
      newChat: holds.newChat,
      extra: holds.extra,
      write: asTyped ? before.write : typed?.write,
    );
    if (_images case final images?) {
      final had = picturesOf(before);
      final has = picturesOf(draft);
      images.used({...had.difference(has), ...has.difference(had)});
    }
    try {
      await store(draft);
    } on AgentException catch (error) {
      if (unkept == null || !DiskWrites.isRefusal(error)) rethrow;
      unkept(draft);
      unawaited(
        DiskWrites.onceBack(
          () => _writes.run(key, () async {
            // One written since is stored already.
            if (held().version == version) await store(held());
          }),
        ).catchError((Object _) {}),
      );
    }
    return draft;
  });

  /// Runs [work] on box [key] itself, once its writes before are stored.
  Future<void> after(K key, Future<void> Function() work) =>
      _writes.run(key, work);

  /// Done once every write under way ended.
  Future<void> get idle => _writes.idle;

  /// The ids of the pictures [draft] holds, its staged messages' too.
  static Set<String> picturesOf(ChatDraft draft) => {
    for (final image in [
      ...?draft.images,
      for (final staged in draft.staged ?? const <StagedMessage>[])
        ...?staged.images,
    ])
      image.id,
  };
}

/// What a write that says when it was [typed] is dated by, over what stands,
/// numbered [version] and typed [at]: when it was typed, or [now] where it
/// says nothing. Null where what stands was typed or cleared after it on
/// another device, and stays: of two devices' words, those typed last win
/// (A589). Over what the device knew it is taken, and keeps the later time.
/// A box's draft and a note's title and words are each dated so (A608).
///
/// Over a write of the same device's, by which it [stands], what it typed
/// since is dated by then all the same: that one may have come late, and read
/// as typed as it came (S832).
///
/// One that says over which draft it is, and not when, is no typing of yours:
/// it takes out what a message of yours took with it, the draft of that number
/// or an earlier write of the same device's, and none written since, whenever
/// that was typed. The box keeps that draft's time.
DateTime? typedWhen(
  DraftTyped? typed, {
  required int version,
  required DateTime at,
  required DateTime now,
  DraftWrite? stands,
}) {
  if (typed == null) return now;
  final (:ago, :over, :write) = typed;
  if (ago == null && over == null) return now;
  final isOurs = write != null && stands?.device == write.device;
  final isPast = !isOurs && version > (over ?? 0);
  if (ago == null) return isPast ? null : at;
  final then = ago.isNegative ? now : BoxDrafts.toMillis(now.subtract(ago));
  if (!then.isBefore(at)) return then;
  if (isOurs) return then;
  return isPast ? null : at;
}

/// The last write each device made of each box, by its own count of them
/// ([DraftWrite]), one that left the box as it was too. A write a silent
/// network held can come once later ones did, or a send of theirs: it's told by
/// its count, whenever it comes. Kept here alone, but for the write that stands,
/// which its box keeps: one still on its way ends with the connection it's on,
/// and so with the server.
final class DeviceWrites<K> {
  final _last = <(K, String), int>{};

  /// Whether the device that made [write] made a later one of box [key], whose
  /// draft is the write that [stands]; else it's its last.
  bool isOld(K key, DraftWrite? write, {DraftWrite? stands}) {
    if (write == null) return false;
    final DraftWrite(:device, :count) = write;
    if (stands != null && stands.device == device && stands.count > count) {
      return true;
    }
    final last = _last[(key, device)];
    if (last != null && last > count) return true;
    _last[(key, device)] = count;
    return false;
  }
}

/// When a device typed what it writes in a box, as it held it for a while
/// with the server out of its reach: how long [ago], which says it whatever
/// its clock reads, and [over] which of the box's drafts, by its number, null
/// for one it knew none of. A draft past that one was written meanwhile. With
/// neither, it's typed now; with no [ago], it's what a message of yours leaves of
/// the draft [over] ([typedWhen]). [write] says which of the device's it is.
typedef DraftTyped = ({Duration? ago, int? over, DraftWrite? write});

/// What a write of a box says of when it was typed, as the app's calls give
/// it: null for one typed now, as from an app that says none of it.
DraftTyped? draftTyped(Duration? ago, int? over, DraftWrite? write) =>
    ago == null && over == null && write == null
    ? null
    : (ago: ago, over: over, write: write);

/// A send of the words in a box, under way (S802): the message and the box it
/// empties are kept together or not at all, though the message is kept in a
/// file or a row of its own. What keeps it says so first ([keeping]), which
/// marks the box as leaving with it; so a server that starts with a box still
/// marked looks whether that message was kept, and empties the box, or leaves
/// its words there.
final class BoxSend {
  BoxSend(this.sendId, this._marks);

  /// The app's id for the message; null for one with none.
  final String? sendId;

  final Future<void> Function({String? path, String? note, DateTime? at})
  _marks;

  var _over = false;

  static const _key = #ruddr.box;

  /// Runs [send], this one.
  Future<T> run<T>(Future<T> Function() send) async {
    try {
      return await runZoned(send, zoneValues: {_key: this});
    } finally {
      _over = true;
    }
  }

  /// The message [sendId] is about to be kept: in the thread's file at
  /// [path], or by its id among the database's; or as the project's [note],
  /// saved [at]. Null where no box sends it, and nothing is to wait for.
  ///
  /// Fails as the disk refuses the mark, and then nothing is to be kept.
  static Future<void>? keeping(
    String? sendId, {
    String? path,
    String? note,
    DateTime? at,
  }) => switch (Zone.current[_key]) {
    final BoxSend send
        when !send._over &&
            send.sendId == sendId &&
            (sendId != null || note != null) =>
      send._marks(path: path, note: note, at: at),
    _ => null,
  };
}

/// What a box holds: its words, [text], the pictures and chips in them, and
/// what the app keeps beside them; a new thread's title, a new chat's
/// settings, and a chat's staged messages. With no words, pictures, title or
/// settings it holds nothing, and keeps nothing else.
final class BoxHeld {
  factory BoxHeld(
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? title,
    NewChatDraft? newChat,
    List<StagedMessage>? staged,
  }) {
    final named = title?.isEmpty ?? true ? null : title;
    return text.isEmpty && images.isEmpty && named == null && newChat == null
        ? BoxHeld._('', const [], const [], null, null, null, staged)
        : BoxHeld._(
            text,
            [
              for (final image in images)
                image.copyWith(at: image.at?.clamp(0, text.length)),
            ],
            chips,
            extra?.isEmpty ?? true ? null : extra,
            named,
            newChat,
            staged,
          );
  }

  const BoxHeld._(
    this.text,
    this.images,
    this.chips,
    this.extra,
    this.title,
    this.newChat,
    this.staged,
  );

  /// Nothing, but [staged].
  const BoxHeld.nothing({this.staged})
    : text = '',
      images = const [],
      chips = const [],
      extra = null,
      title = null,
      newChat = null;

  /// [text] as a device wrote it over [held], whose [images], [chips] and
  /// [extra] are null from an app before S748, which knows of none: what the
  /// box held of them stays with its words. A picture stands where it did
  /// while the words before it are the same, else after them all, and a chip
  /// stays while the words up to its end are.
  factory BoxHeld.over(
    ChatDraft held,
    String text, {
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    List<StagedMessage>? staged,
  }) {
    if (text.isEmpty && images == null) return BoxHeld.nothing(staged: staged);
    bool same(int end) =>
        end <= held.text.length && text.startsWith(held.text.substring(0, end));
    return BoxHeld(
      text,
      images:
          images ??
          [
            for (final image in held.images ?? const <DraftImage>[])
              same(image.at ?? 0) ? image : image.copyWith(at: null),
          ],
      chips:
          chips ??
          [
            for (final chip in held.chips ?? const <MessageChip>[])
              if (same(chip.end)) chip,
          ],
      extra: extra ?? held.extra,
      staged: staged,
    );
  }

  final String text;
  final List<DraftImage> images;
  final List<MessageChip> chips;
  final String? extra;
  final String? title;
  final NewChatDraft? newChat;
  final List<StagedMessage>? staged;

  /// Whether it holds nothing to stage: no words but spaces, and no picture.
  bool get isBlank => text.trim().isEmpty && images.isEmpty;
}
