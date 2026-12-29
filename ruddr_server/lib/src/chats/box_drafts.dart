import '../generated/protocol.dart';
import '../serial.dart' show KeyedSerial;
import 'chat_images.dart';

/// What you leave in a box, as the server keeps it from any device
/// ([ChatDraft]): a chat's (SPEC §6), an issue's (S591; github.md, *An
/// issue, opened*), and any other's by its place (S748; PlaceDrafts): its
/// words, the pictures and chips in them, and what else the box holds. The
/// last write wins, whichever device it came from, and of words a device held
/// while it couldn't reach the server, those typed last ([DraftTyped]). A
/// box's writes are stored one at a time, in the order they came, each
/// numbered past the last and dated by the server's clock, so a device that
/// hears an older one late drops it by its number; one of a box that holds
/// nothing clears it, numbered and dated as any write is.
final class BoxDrafts<K> {
  /// Its writes' waits count for the lock [name] ([KeyedSerial.name]). Its
  /// pictures are among [images]' own for drafts, whose use each write that
  /// takes one in or lets one go dates ([ChatImages.used]).
  BoxDrafts(this._now, {required String name, this._images})
    : _writes = KeyedSerial(name);

  final DateTime Function() _now;

  final KeyedSerial<K> _writes;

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
  /// and its time stays.
  Future<ChatDraft> write(
    K key, {
    required ChatDraft Function() held,
    required BoxHeld? Function(ChatDraft held, DateTime at, int version) change,
    required Future<void> Function(ChatDraft draft) store,
    int Function()? number,
    DraftTyped? typed,
    bool asTyped = false,
  }) => _writes.run(key, () async {
    // The answer is what the database stores.
    final before = held();
    final now = toMillis(_now());
    final DateTime at;
    if (typed case (:final ago, :final over)) {
      final then = ago.isNegative ? now : toMillis(now.subtract(ago));
      final later = then.isBefore(before.at);
      if (later && before.version > (over ?? 0)) return before;
      at = later ? before.at : then;
    } else {
      at = asTyped ? before.at : now;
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
    );
    if (_images case final images?) {
      final had = picturesOf(before);
      final has = picturesOf(draft);
      images.used({...had.difference(has), ...has.difference(had)});
    }
    await store(draft);
    return draft;
  });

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

/// When a device typed what it writes in a box, as it held it for a while
/// with the server out of its reach: how long [ago], which says it whatever
/// its clock reads, and [over] which of the box's drafts, by its number, null
/// for one it knew none of. A draft past that one was written meanwhile.
typedef DraftTyped = ({Duration ago, int? over});

/// What a write of a box says of when it was typed, as the app's calls give
/// it: null for one typed now, as from an app that says neither.
DraftTyped? draftTyped(Duration? ago, int? over) =>
    ago == null ? null : (ago: ago, over: over);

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
