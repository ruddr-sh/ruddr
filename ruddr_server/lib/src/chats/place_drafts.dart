import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:serverpod/serverpod.dart' show Session;

import '../agents/agent_service.dart';
import '../agents/send_once.dart';
import '../decisions/thread_file.dart';
import '../generated/protocol.dart';
import '../kept_then_told.dart';
import '../refusals.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';
import 'box_drafts.dart';
import 'chat_images.dart';
import 'pictures.dart';

/// Where a box stands, as this keeps its draft by ([DraftPlace]).
typedef _Place = ({DraftPlaceKind kind, int id, String key});

/// What you're writing in the boxes that have no row of their own to keep it
/// in (S748; chat.md, *Your draft follows you*): a note on a decision or a
/// page, a reply, a new thread, a new chat not started yet, and any other of
/// the app's, each by its place ([DraftPlace]), kept as a chat's draft is, by
/// the same piece ([BoxDrafts]). The message a box's words go in empties it
/// ([sending], [launching]), as a chat's does its draft.
///
/// Your drafts' pictures are its too, whichever box they're in, a chat's and
/// an issue's among them: put up as you paste them ([putUp]), and gone once
/// nothing has held them for a day ([clean]).
///
/// All these boxes' writes are stored one at a time, numbered by one count
/// that only rises, so that a device tells what's newer by the number alone,
/// a box emptied and written again included.
final class PlaceDrafts {
  PlaceDrafts({
    required this.withSession,
    required this.agents,
    required this.chatOfThread,
    required this.issuePictures,
    this.images,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final WithSession withSession;
  final AgentService agents;

  /// The chat of a thread, by the thread's id; null for none there.
  final int? Function(int threadId) chatOfThread;

  /// The ids of the pictures the issues' boxes hold (S591).
  final Future<Set<String>> Function() issuePictures;

  final ChatImages? images;

  /// The pictures on their way up and down (S795), those of [images].
  ///
  /// Throws [AgentException] `invalid` with none.
  Pictures get pictures =>
      _pictures ??
      (throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'this server keeps no images',
      ));
  late final _pictures = switch (images) {
    final images? => Pictures(images, now: _now),
    null => null,
  };

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// How often the pictures nothing holds are looked for.
  static const cleanEvery = Duration(hours: 1);

  /// How long a picture stays once nothing holds it, from its last use.
  static const unheldFor = Duration(days: 1);

  /// How long one stays from its last use, whatever let it go: a message may
  /// be on its way with it.
  static const inUseFor = Duration(hours: 1);

  /// The longest name the app may give a box in its place.
  static const longestKey = 1000;

  /// How many of the messages that emptied a box it tells apart
  /// ([BoxDraft.sentAs]).
  static const sentKept = 20;

  /// Each box ever written in, empty or not.
  final _rows = <_Place, BoxDraft>{};
  final _read = Completer<void>();
  final _changes = TellsInOrder<DraftsEvent>();

  /// One line for them all ([_line]), as they share a count.
  late final _drafts = BoxDrafts<int>(
    _now,
    name: 'boxes',
    images: images,
    made: agents.boxesMade,
  );
  static const _line = 0;

  /// The number given last, and the one a write under way took, whose draft
  /// isn't told yet.
  var _number = 0;
  int? _storing;

  /// The boxes whose words are going in a message now, once for each: what you
  /// write in one meanwhile keeps its mark ([_mark]).
  final _going = <_Place>[];

  Timer? _cleaning;
  var _closed = false;

  /// Reads the drafts, then looks for the pictures nothing holds, now and
  /// every [cleanEvery]. A new chat whose chat started as the server stopped
  /// is emptied, as its launch would have done, and so is a box whose message
  /// was kept, its own write cut or refused ([_left]).
  Future<void> start() async {
    final rows = await withSession(BoxDraft.db.find);
    for (final row in rows) {
      _rows[(kind: row.kind, id: row.placeId, key: row.key)] = row;
      _number = math.max(_number, row.version);
    }
    agents.draftBecomes = _becomes;
    for (final MapEntry(key: at, value: row) in [..._rows.entries]) {
      if (row.leaving case final leaving?) await _left(at, leaving);
    }
    _read.complete();
    // The server stopped as it read them: it cleans nothing (S930).
    if (_closed) return;
    for (final at in [..._rows.keys]) {
      if (at.kind == DraftPlaceKind.newChat && _holds(at)) {
        _inTurn(() => _started(at, null));
      }
    }
    // Its failure is no draft's: what it can't clean now, it does next time.
    void look() => unawaited(
      clean().onError<Object>(
        (error, _) =>
            _log('could not look for the pictures no box has: $error'),
      ),
    );
    _cleaning = Timer.periodic(cleanEvery, (_) => look());
    look();
  }

  Future<void> close() async {
    _closed = true;
    _cleaning?.cancel();
    await _drafts.idle;
    await _changes.close();
  }

  /// Every box that holds something, then each as it changes: what
  /// `drafts.watch` gives.
  Stream<DraftsEvent> watch() => keptThenTold(
    before: () => _read.future,
    snapshot: () => DraftsEvent(
      kind: DraftsEventKind.snapshot,
      drafts: [
        for (final at in _rows.keys)
          if (_holds(at)) _told(at),
      ],
      // A write under way isn't in it.
      version: (_storing ?? _number + 1) - 1,
    ),
    told: [_changes.stream],
  );

  /// Replaces what the box at [place] holds, as `drafts.set` says, [typed]
  /// before now where a device held it. Returns the draft stored, or the one
  /// that stands.
  ///
  /// Throws [AgentException]: `invalid` for a place it doesn't know;
  /// `notFound` for a chat or a thread that's gone, or a picture the server
  /// keeps no more.
  Future<ChatDraft> set(
    DraftPlace place,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? title,
    NewChatDraft? newChat,
    String? extra,
    DraftTyped? typed,
  }) async {
    await _read.future;
    await agents.untilRead();
    final at = _placeOf(place);
    final chatId = _chatOf(at);
    this.images?.checkHeld([for (final image in images) image.id]);
    Chat? started;
    ChatDraft held() {
      // Its chat may start while this waits for its turn.
      started = at.kind == DraftPlaceKind.newChat
          ? agents.chatSentWith(at.key)
          : null;
      return _draftAt(at);
    }

    final stored = await _write(
      at,
      chatId: chatId,
      typed: typed,
      held: held,
      (_) => started != null
          ? null
          : BoxHeld(
              text,
              images: images,
              chips: chips,
              title: title,
              newChat: newChat,
              extra: extra,
            ),
    );
    return switch (started?.id) {
      null => stored,
      final chatId => agents.setDraft(
        chatId,
        text,
        images: images,
        chips: chips,
        extra: extra ?? '',
        typed: typed,
      ),
    };
  }

  /// What [send] gives, a message sent from the box at [place]: once it's
  /// taken, the box is emptied, after the writes that came before and before
  /// it answers, so that a write after it stays. The same message sent
  /// again, by its [sendId], empties nothing more, whatever went from the box
  /// since. One refused leaves the box as it is, and so do words written in it
  /// since the send began, which it didn't take ([_emptied]).
  ///
  /// Both are kept, or neither (S802): the box is marked as leaving with the
  /// message just before that's kept ([BoxSend]), and one the disk refuses to
  /// mark is refused whole. Once it's taken the box is empty, whatever the disk
  /// takes, and a start that finds the mark empties it ([_left]).
  Future<T> sending<T>(
    DraftPlace place,
    String? sendId,
    Future<T> Function() send,
  ) async {
    final at = _placeOf(place);
    await _read.future;
    final box = at;
    // The draft it takes: the one it names, or, from an app that names none, the
    // one that stands once the writes before are kept.
    int? taken;
    await _drafts.after(
      _line,
      () async => taken = place.draft ?? _rows[at]?.version,
    );
    final going = BoxSend(
      sendId,
      ({String? path, String? note, DateTime? at}) => _mark(
        box,
        sendId: sendId,
        jsonEncode({
          'draft': ?taken,
          'id': ?sendId,
          'path': ?path,
          'note': ?note,
          'at': ?at?.toIso8601String(),
        }),
      ),
    );
    final T sent;
    _going.add(at);
    try {
      sent = await going.run(send);
    } on Object {
      // Its words stay: a mark the disk keeps all the same names a message
      // the next start finds none of.
      if (_rows[at]?.leaving != null) _inTurn(() => _mark(at, null));
      rethrow;
    } finally {
      _going.remove(at);
    }
    _inTurn(() => _emptied(at, sendId, taken));
    return sent;
  }

  /// Empties the box at [at] of the draft numbered [taken], which went in the
  /// message [sendId]: once, however often that's sent. A newer one stays, and
  /// the box keeps only that the message went.
  Future<void> _emptied(_Place at, String? sendId, int? taken) async {
    var isNewer = false;
    await _write(at, sentAs: sendId, sent: true, (row) {
      if (row == null && sendId == null) return null;
      if (row?.sentAs?.contains(sendId) ?? false) return null;
      // None there was ever written: the app sent its words before their first
      // save, and names none, or 0.
      isNewer = row != null && row.version != taken;
      return isNewer ? null : const BoxHeld.nothing();
    });
    if (!isNewer) return;
    await _drafts.after(_line, () async {
      final row = _rows[at]!;
      final told = _rows[at] = row.copyWith(
        sentAs: _sentAs(row.sentAs, sendId),
        leaving: null,
      );
      await withSession(
        (session) => BoxDraft.db.updateRow(
          session,
          told,
          columns: (t) => [t.sentAs, t.leaving],
        ),
      );
    });
  }

  /// Marks the box at [at], in its turn, as [leaving] with a message
  /// ([BoxDraft.leaving]), or with none for null; nothing for one that holds
  /// nothing, nor for the message [sendId] sent again, which emptied the box
  /// before what it holds now.
  Future<void> _mark(
    _Place at,
    String? leaving, {
    String? sendId,
  }) => _drafts.after(
    _line,
    () async {
      final row = _rows[at];
      if (row?.id == null || !_holds(at)) return;
      if (sendId != null && (row!.sentAs?.contains(sendId) ?? false)) return;
      final marked = row!.copyWith(leaving: leaving);
      await withSession(
        (session) => BoxDraft.db.updateRow(
          session,
          marked,
          columns: (t) => [t.leaving],
        ),
      );
      _rows[at] = marked;
    },
  );

  /// The box at [at] was [leaving] with a message as the server stopped: it's
  /// emptied where that message was kept, and keeps its words where it wasn't,
  /// or can't be read.
  Future<void> _left(_Place at, String leaving) async {
    try {
      final message = jsonDecode(leaving) as Map<String, Object?>;
      final id = message['id'] as String?;
      final kept = switch (message) {
        {'path': final String path} => ThreadFile.keeps(
          await ThreadFile(path).read(),
          id!,
        ),
        {'note': final String note, 'at': final String savedAt} =>
          await withSession(
            (session) async =>
                await Note.db.count(
                  session,
                  where: (t) =>
                      t.uuid.equals(note) &
                      t.updatedAt.equals(DateTime.parse(savedAt)),
                ) >
                0,
          ),
        _ =>
          id != null &&
              await withSession(
                (Session session) => SendOnce.keeps(session, id),
              ),
      };
      if (kept) {
        await _emptied(at, id, message['draft'] as int?);
      } else {
        _rows[at] = _rows[at]!.copyWith(leaving: null);
      }
    } on Object catch (error) {
      _log('could not tell whether a box\'s message went: $error');
    }
  }

  /// What [launch] gives, the start of the chat whose draft's key is
  /// [sendId], as [request] has it: its box is that chat's from then on, and
  /// what it held went as its first message. Sent again from another device
  /// with other words, it starts nothing, and those words are the chat's
  /// draft.
  Future<AgentView> launching(
    LaunchRequest request,
    String sendId,
    Future<AgentView> Function() launch,
  ) async {
    await _read.future;
    final agent = await launch();
    final at = (kind: DraftPlaceKind.newChat, id: 0, key: sendId);
    if (_rows.containsKey(at)) _inTurn(() => _started(at, request));
    return agent;
  }

  /// Keeps [image], as `drafts.putUp` says. Returns its id.
  ///
  /// Throws [AgentException] `invalid`.
  String putUp(ChatImage image) {
    ChatImages.checkIn(images, [image]);
    return images!.putUp(image);
  }

  /// The bytes of the picture [id].
  ///
  /// Throws [AgentException] `notFound`.
  Future<ByteData> image(String id) async => switch (images) {
    final store? => store.readIn(ImageFolder.drafts, id),
    null => throw refusal(
      AgentErrorKind.notFound,
      'the server keeps no picture $id',
      says: 'This picture is no longer there.',
    ),
  };

  /// The pictures the drafts of [chatIds] hold: their own, with their staged
  /// messages, and their threads' and their other boxes'. Read before the
  /// chats go, for [forgetChats].
  Set<String> picturesOfChats(Iterable<int> chatIds) {
    final ids = chatIds.toSet();
    return {
      for (final id in ids)
        if (agents.draftOf(id) case final draft?)
          ...BoxDrafts.picturesOf(draft),
      for (final MapEntry(key: at, value: row) in _rows.entries)
        if (ids.contains(row.chatId)) ...BoxDrafts.picturesOf(_draftAt(at)),
    };
  }

  /// Empties the boxes of chats [chatIds], deleted (S101), and removes the
  /// [pictures] their drafts held ([picturesOfChats]) that nothing else holds:
  /// at once, but for one used within the hour ([inUseFor]), which goes with
  /// the rest nothing holds.
  Future<void> forgetChats(
    Iterable<int> chatIds, {
    Set<String> pictures = const {},
  }) async {
    final ids = chatIds.toSet();
    // Told before the boxes are emptied, which counts as a use of theirs, and
    // gone after, so that none names one that's gone (S802).
    final unused = images?.unused(pictures, since: inUseFor);
    await _read.future;
    for (final MapEntry(key: at, value: row) in [..._rows.entries]) {
      if (ids.contains(row.chatId)) {
        await _write(at, (_) => const BoxHeld.nothing());
      }
    }
    if (unused?.isNotEmpty ?? false) {
      images!.dropUnheld(
        await _held(butOf: ids),
        after: Duration.zero,
        ids: unused,
      );
    }
  }

  /// Empties the boxes of project [projectId], deleted (S837): its own, those
  /// on its [decisions] and its [pages], and those of a chat to start in it.
  /// Their pictures go with the rest nothing holds.
  Future<void> forgetProject(
    int projectId, {
    required Set<int> decisions,
    required Set<int> pages,
  }) async {
    await _read.future;
    for (final MapEntry(key: at, value: row) in [..._rows.entries]) {
      final its = switch (at.kind) {
        DraftPlaceKind.project => at.id == projectId,
        DraftPlaceKind.decision => decisions.contains(at.id),
        DraftPlaceKind.page => pages.contains(at.id),
        DraftPlaceKind.newChat => row.newChat?.projectId == projectId,
        _ => false,
      };
      if (its) await _write(at, (_) => const BoxHeld.nothing());
    }
  }

  /// Removes the pictures that no draft and no staged message has held for a
  /// day ([unheldFor]), and those whose rest never came ([Pictures]).
  Future<void> clean() async {
    final gone = images?.dropUnheld(await _held(), after: unheldFor) ?? 0;
    if (gone > 0) _log('removed $gone pictures no draft holds');
    final cut = _pictures?.dropComing() ?? 0;
    if (cut > 0) _log('removed $cut pictures that never came whole');
  }

  /// The pictures every box holds, but those of chats [butOf], which are
  /// going.
  Future<Set<String>> _held({Set<int> butOf = const {}}) async {
    await _read.future;
    // The chats' own drafts are in their rows, whether hc is reached or not:
    // it's added once a first install's server has started (S952).
    await agents.loaded;
    final inIssues = await issuePictures();
    // The rest as it stands now, with nothing awaited.
    return {
      ...inIssues,
      for (final chatId in agents.chats.keys)
        ...BoxDrafts.picturesOf(agents.draftOf(chatId)!),
      for (final MapEntry(key: at, value: row) in _rows.entries)
        if (!butOf.contains(row.chatId)) ...BoxDrafts.picturesOf(_draftAt(at)),
    };
  }

  /// The chat a new one's draft [sendId] became as its row is made: the
  /// number its own drafts go on from, past every one the box had, so that a
  /// device that wrote there takes them ([Chat.draftVersion]). Null with no
  /// such draft.
  int? _becomes(String sendId) =>
      _rows.containsKey((
        kind: DraftPlaceKind.newChat,
        id: 0,
        key: sendId,
      ))
      ? ++_number
      : null;

  /// The new chat's box at [at] is its chat's since that started, by
  /// [request], null as a restart finds it: emptied, once, numbered as the
  /// chat's own draft is. [request]'s words, others than those it started
  /// with, are the chat's draft.
  Future<void> _started(_Place at, LaunchRequest? request) async {
    await agents.untilRead();
    final chat = agents.chatSentWith(at.key);
    if (chat == null) return;
    final words = request == null ? null : _hashOf(request);
    var others = false;
    await _write(
      at,
      sentAs: words,
      sent: true,
      number: math.max(_rows[at]!.version, chat.draftVersion),
      (row) {
        final sentAs = row?.sentAs;
        others = sentAs != null && !sentAs.contains(words);
        return sentAs != null ? null : const BoxHeld.nothing();
      },
    );
    final task = request?.task ?? '';
    if (!others || agents.draftOf(chat.id!)?.text == task) return;
    await agents.setDraft(
      chat.id!,
      task,
      images: [
        for (final image in request?.images ?? const <ChatImage>[])
          DraftImage(id: image.id ?? putUp(image), name: image.name),
      ],
      chips: request?.chips ?? const [],
      extra: '',
    );
  }

  /// [request]'s words, by a hash: what a launch sent again is told from
  /// another by.
  static String _hashOf(LaunchRequest request) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            request.task ?? '',
            for (final image in request.images ?? const <ChatImage>[])
              image.id ?? image.name,
          ]),
        ),
      )
      .toString();

  /// Writes the box at [at] in its turn: [change] gives what it holds from
  /// its row then, or null to leave it as it is; [sentAs] is the message
  /// that empties it, one [sent], and kept, already ([BoxDrafts.write]), and
  /// [typed] when a device that held the words typed them. [held] reads the
  /// current draft when the caller also needs to see whether the box became a
  /// chat in the meantime. Returns the draft stored, or the one that stands.
  Future<ChatDraft> _write(
    _Place at,
    BoxHeld? Function(BoxDraft? row) change, {
    int? chatId,
    String? sentAs,
    bool sent = false,
    int? number,
    DraftTyped? typed,
    ChatDraft Function()? held,
  }) async {
    BoxDraft rowOf(ChatDraft draft) =>
        (_rows[at] ??
                BoxDraft(
                  kind: at.kind,
                  placeId: at.id,
                  key: at.key,
                  text: '',
                  at: draft.at,
                  version: draft.version,
                ))
            .copyWith(
              chatId: chatId ?? _rows[at]?.chatId,
              text: draft.text,
              title: draft.title,
              images: _orNull(draft.images),
              chips: _orNull(draft.chips),
              newChat: draft.newChat,
              extra: draft.extra,
              write: draft.write,
              at: draft.at,
              version: draft.version,
              sentAs: _sentAs(_rows[at]?.sentAs, sentAs),
              leaving: !sent && _going.contains(at) ? _rows[at]?.leaving : null,
            );
    void hold(BoxDraft row) {
      _rows[at] = row;
      _storing = null;
      if (!_changes.isClosed) {
        _changes.add(
          DraftsEvent(kind: DraftsEventKind.changed, draft: _told(at)),
        );
      }
    }

    try {
      return await _drafts.write(
        _line,
        // A new chat's by its id alone, which its chat's box goes on by.
        box: at.kind == DraftPlaceKind.newChat ? at.key : at,
        typed: typed,
        held: held ?? () => _draftAt(at),
        number: () {
          final given = number ?? _number + 1;
          _number = math.max(_number, given);
          return _storing = given;
        },
        change: (_, _, _) => change(_rows[at]),
        unkept: sent ? (draft) => hold(rowOf(draft)) : null,
        store: (draft) async {
          final row = rowOf(draft);
          hold(
            await withSession(
              (session) => row.id == null
                  ? BoxDraft.db.insertRow(session, row)
                  : BoxDraft.db.updateRow(session, row),
            ),
          );
        },
      );
    } finally {
      _storing = null;
    }
  }

  /// [before], the messages that emptied a box, with [now] at their end, the
  /// last [sentKept] of them.
  static List<String>? _sentAs(List<String>? before, String? now) => now == null
      ? before
      : before?.lastOrNull == now
      ? before
      : [...?before?.reversed.take(sentKept - 1).toList().reversed, now];

  static List<T>? _orNull<T>(List<T>? items) =>
      items?.isEmpty ?? true ? null : items;

  bool _holds(_Place at) => switch (_rows[at]) {
    final row? =>
      row.text.isNotEmpty ||
          row.images != null ||
          row.title != null ||
          row.newChat != null,
    null => false,
  };

  PlaceDraft _told(_Place at) => PlaceDraft(
    place: DraftPlace(kind: at.kind, id: at.id, key: at.key),
    draft: _draftAt(at),
  );

  ChatDraft _draftAt(_Place at) {
    final row = _rows[at];
    return ChatDraft(
      text: row?.text ?? '',
      at: row?.at ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      version: row?.version ?? 0,
      staged: const [],
      images: row?.images ?? const [],
      chips: row?.chips ?? const [],
      title: row?.title,
      newChat: row?.newChat,
      extra: row?.extra,
      write: row?.write,
    );
  }

  /// Where [place] stands.
  ///
  /// Throws [AgentException] `invalid` for a kind this server doesn't know,
  /// or a key over [longestKey].
  static _Place _placeOf(DraftPlace place) {
    if (place.kind == DraftPlaceKind.unknown ||
        place.key.length > longestKey ||
        (place.kind == DraftPlaceKind.newChat && place.key.isEmpty)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'no such place for a draft',
      );
    }
    return (kind: place.kind, id: place.id, key: place.key);
  }

  /// The chat the box at [at] goes with ([BoxDraft.chatId]).
  ///
  /// Throws [AgentException] `notFound` for a chat or a thread that's gone.
  int? _chatOf(_Place at) {
    final chatId = switch (at.kind) {
      DraftPlaceKind.thread => chatOfThread(at.id),
      DraftPlaceKind.chat => agents.chat(at.id)?.id,
      _ => null,
    };
    if (chatId == null &&
        (at.kind == DraftPlaceKind.thread || at.kind == DraftPlaceKind.chat)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no ${at.kind.name} ${at.id}',
      );
    }
    return chatId;
  }

  /// Runs [work], which no call waits for: its failure is logged.
  void _inTurn(Future<void> Function() work) => unawaited(
    // A write's future is of its draft, which no handler here gives.
    work().then<void>(
      (_) {},
      onError: (Object error) => _log('could not keep a draft: $error'),
    ),
  );
}
