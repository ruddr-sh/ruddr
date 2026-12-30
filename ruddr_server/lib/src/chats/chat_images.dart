import 'dart:convert';
import 'dart:io';
import 'dart:math' show min;
import 'dart:typed_data';

import 'package:ruddr_client/pictures.dart';

import '../file_bytes.dart';
import '../generated/protocol.dart';
import '../image_bytes.dart';
import '../machine/libc.dart';
import '../server_clock.dart';
import '../transcripts/adapter.dart' show imageMark;
import '../transcripts/transcript_order.dart';
import '../transcripts/transcript_place.dart';
import '../transcripts/typed_images.dart';
import '../word_list.dart';

/// Your messages' images (S72; BRIEF, A pasted image; shell.md, The
/// composer): each saved in WSL under the server's data directory, in its
/// chat's folder, `images/<chat>/`, named by when it came, in UTC, and its
/// key, what its bytes are known by ([pictureKeyOf]; S795), and its own
/// name, as `20261111T150000.000Z-k0b4a9e27c1d35f688a02-pasted-1432.png`.
/// The agent gets its path; that name is the image's id, which the app reads
/// it back by. They stay while their chat does.
///
/// **One file, however many hold it** (S795): the same bytes in another
/// folder, or twice in one, are one more name of that same file ([HeldFile],
/// [FileLinks]), found by its key ([_kept]). So each holder has its picture
/// at its own path and takes away its own name alone, and the disk frees the
/// file with the last of them. That holds because a picture's bytes never
/// change: its file is made read-only, so an agent that would write into the
/// one it was given can't change it for the others. On a disk that takes no
/// links each has its own copy.
///
/// Claude's line of a message names none of its images (probe 17), so the store
/// notes each message with images as the server types it ([typed]): its images'
/// ids, which of them are yours, when, and what its words are known by, never
/// the words (§1, §6). A line that holds those words behind as many
/// placeholders is that message's, queued ([queued]) or taken ([drawn]), and
/// nothing is counted in what it says (S919). Once a line draws the message, its
/// note goes, and the line keeps its images by its id, for the pages read later.
///
/// A note of yours on a project keeps its images in the same store, by the
/// same names (L114): a note has no chat, so its folder is its own,
/// `images/notes/<note>/` ([ImageFolder]).
///
/// A picture you pasted into a box is put up at once (S748; [putUp]), in one
/// folder for all your drafts, `images/drafts/`, where a draft or a staged
/// message holds it by its id. A message sent with it names that id in place
/// of its bytes ([ChatImage.id]), and takes a name of its own for it, so
/// that the box can have it back when the message doesn't go. One that no
/// box has held for a while goes from there ([dropUnheld]).
final class ChatImages {
  ChatImages({
    required String directory,
    DateTime Function()? now,
    this.link = hardLink,
  }) : directory = directory.endsWith('/')
           ? directory.substring(0, directory.length - 1)
           : directory,
       _now = now ?? serverNow;

  /// The images' folder, `<data>/images`, an absolute path: chat 17's are
  /// in `17/` under it, and a note's in `notes/<note>/` ([ImageFolder]).
  final String directory;

  /// Gives the file at a path one more name.
  final LinkFile link;

  final DateTime Function() _now;

  /// The most an image may hold: 20 MB.
  static const maxBytes = largestPicture;

  /// Where each picture that has a key is, by it: read from the names on
  /// the disk once, then each added as it's kept. A path that went since is
  /// passed over ([_withKey]).
  late final _kept = _keptOnDisk();

  /// An image's id: when it came, then its key, which one from before S795
  /// has none of, and its own name, kept to letters, digits and `.-_`. No
  /// other name in a chat's folder is an image's.
  static final _id = RegExp('^$_idForm\$');

  /// An image's id: when it was kept, then its key and its name.
  static const _idForm = r'\d{8}T\d{6}\.\d{3}Z-[A-Za-z0-9._-]+';

  /// Whether [id] is named as an image's id is.
  static bool isId(String id) => _id.hasMatch(id);

  /// [text], a message of yours as any reader gives it, without the lines
  /// that stand for its images, their paths and [imageMark]s, and how many
  /// those are.
  static ({String words, int images}) apart(String text) {
    var images = 0;
    final kept = <String>[];
    for (final line in text.split('\n')) {
      if (line == imageMark || isId(line.trim().split('/').last)) {
        images++;
      } else {
        kept.add(line);
      }
    }
    return (words: kept.join('\n'), images: images);
  }

  /// What an image's own name keeps.
  static final _unsafe = RegExp(r'[^A-Za-z0-9._-]+');

  /// The longest own name an id keeps, its end.
  static const _longestName = 120;

  /// The longest Claude takes to queue a message after the server noted
  /// it typed: it records each as it comes. A message noted before that,
  /// which no line took, never came, and its note goes ([_find]).
  static const _comesWithin = Duration(minutes: 1);

  /// Each chat's notes, as read from its files once.
  final _notes = <int, _Notes>{};

  /// The message the agent gets for your [text] with the images saved at
  /// [paths]: the words, then each path alone on a line of its own, which
  /// Claude attaches as it reads it and Codex opens with `view_image` (S72,
  /// probe 17).
  static String messageWith(String text, List<String> paths) =>
      paths.isEmpty ? text : [if (text.isNotEmpty) text, ...paths].join('\n');

  /// [text], a command of yours as [messageWith] wrote it with chat
  /// [chatId]'s images, each one's path named by its place, as
  /// `[image 1]: /…/pasted-1432.png`, for what an agent keeps as words and goes on reading, as Claude
  /// does its goal and its loop (S790): it takes the images of neither with
  /// them, but opens such a path itself. A path alone on its line it takes for
  /// an image to attach.
  String named(int chatId, String text) {
    var images = 0;
    return [
      for (final line in text.split('\n'))
        if (idOf(chatId, line.trim()) == null)
          line
        else
          '[image ${++images}]: ${line.trim()}',
    ].join('\n');
  }

  /// [line], a watch's line of a note, an answer, a write or a question,
  /// naming its images by their place among its message's, from [first]
  /// on, as `· [image 1] is this message's image 2`, or `· [image 1] and
  /// [image 2] are this message's images 2 and 3` (S97); then their
  /// [paths], each on a line of its own, as a message's are (S72, S84).
  /// Claude attaches a typed note's images before its words, in its paths'
  /// order, numbered by what its session took before, so their place tells
  /// its agent whose each is; a watch's output and Codex keep the paths
  /// where they stand. [line] alone with none. The command that answers
  /// it, [then], ends its line, after its images' names (L332). What stands
  /// [below] it, as the draft for GitHub you edited there (S979), comes last.
  static String watchLineWith(
    String line,
    List<String> paths,
    int first, {
    String? then,
    String? below,
  }) {
    final answers = then == null ? '' : ' · $then';
    final under = below == null ? '' : '\n$below';
    if (paths.isEmpty) return '$line$answers$under';
    final own = [for (var n = 1; n <= paths.length; n++) '[image $n]'];
    final places = [for (var n = 0; n < paths.length; n++) '${first + n}'];
    final named = paths.length == 1
        ? "${own.single} is this message's image ${places.single}"
        : "${wordList(own)} are this message's images ${wordList(places)}";
    return '${messageWith('$line · $named$answers', paths)}$under';
  }

  /// Refuses [images], those of your words on a decision, a page or a
  /// block, as [check] does, and any at all with no [store] to keep
  /// them (S84, S192), before anything is kept.
  ///
  /// Throws [AgentException] `invalid`.
  static void checkIn(ChatImages? store, List<ChatImage> images) {
    if (images.isEmpty) return;
    if (store == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'this server keeps no images',
      );
    }
    store.check(images);
  }

  /// Refuses [images] as [save] does, giving none to a chat.
  ///
  /// Throws [AgentException] `invalid`, and `notFound` as [save] does.
  void check(List<ChatImage> images) {
    for (final image in images) {
      if (image.id case final id?) {
        _heldAt(id);
      } else {
        checkSize(image.name, image.bytes.lengthInBytes);
        _formatOf(image.name, image.bytes);
      }
    }
  }

  /// Refuses the picture [name] when its [size], in bytes, is over
  /// [maxBytes], which none of its bytes need come for (S795).
  ///
  /// Throws [AgentException] `invalid`.
  static void checkSize(String name, int size) {
    if (size <= maxBytes) return;
    throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'image $name is over 20 MB',
    );
  }

  /// How many of a picture's first bytes tell what it is ([checkFormat]).
  static const tellingBytes = 12;

  /// Refuses the picture [name], whose first bytes are [head],
  /// [tellingBytes] of them or all it has, when it isn't one the agents
  /// read (S795).
  ///
  /// Throws [AgentException] `invalid`.
  static void checkFormat(String name, Uint8List head) =>
      _formatOf(name, ByteData.sublistView(head));

  /// Keeps [image], pasted into a box, among your drafts' pictures (S748),
  /// refused as a message's is, and returns its id there.
  ///
  /// Throws [AgentException] `invalid`.
  String putUp(ChatImage image) {
    final path = saveIn(ImageFolder.drafts, [image]).single;
    final id = idIn(ImageFolder.drafts, path)!;
    used([id]);
    return id;
  }

  /// The id among your drafts' pictures of the one of [size] bytes with
  /// [key], put up as [name]: the one that's there by that name, else the
  /// same file under one more, wherever it's held (S795). Null when the
  /// server has it nowhere.
  String? heldAs(String name, {required String key, required int size}) {
    final path = _withKey(key);
    if (path == null || File(path).lengthSync() != size) return null;
    final own = _ownName(name, _formatOf(name, _headOf(path)), key);
    for (final path in _kept[key]!.names) {
      final id = idIn(ImageFolder.drafts, path);
      if (id == null || _ownOf(id) != own) continue;
      used([id]);
      return id;
    }
    return _asDraft((own: own, path: path, bytes: null));
  }

  /// Takes the file at [path], a picture with [key] that came whole, put up
  /// as [name], among your drafts' (S795): it's that file from now on, no
  /// copy of it. Returns its id there.
  String takeUp(String path, {required String name, required String key}) {
    final own = _ownName(name, _formatOf(name, _headOf(path)), key);
    _keepAsItIs(path);
    final id = _asDraft((own: own, path: path, bytes: null));
    File(path).deleteSync();
    return id;
  }

  /// Gives your drafts' folder the picture [image]; its id there.
  String _asDraft(_Given image) {
    final folder = _folderAt(ImageFolder.drafts);
    Directory(folder).createSync(recursive: true);
    final (:path, at: _) = _put(folder, _now().toUtc(), image);
    final id = idIn(ImageFolder.drafts, path)!;
    used([id]);
    return id;
  }

  static ByteData _headOf(String path) {
    final file = File(path).openSync();
    try {
      return ByteData.sublistView(file.readSync(tellingBytes));
    } finally {
      file.closeSync();
    }
  }

  /// Where your drafts' picture [id] is kept. One that's there no more, or
  /// that a message or a note of yours was read with, is there again by its
  /// key while anything holds it (S795).
  ///
  /// Throws [AgentException] `notFound`, naming it ([pictureGone]), for one
  /// that nothing holds.
  File _heldAt(String id) {
    if (_id.hasMatch(id)) {
      final file = File(pathIn(ImageFolder.drafts, id));
      if (file.existsSync()) return file;
      if (_withKey(pictureKeyOf(id)) case final path?) {
        file.parent.createSync(recursive: true);
        _nameToo(path, file.path);
        used([id]);
        return file;
      }
    }
    throw AgentException(
      kind: AgentErrorKind.notFound,
      message: pictureGone(id),
    );
  }

  /// Refuses a draft that names one of [ids] the server doesn't keep.
  ///
  /// Throws [AgentException] `notFound`, naming it.
  void checkHeld(Iterable<String> ids) => ids.forEach(_heldAt);

  /// Your drafts' pictures [ids] were used now, as one put up, taken into a
  /// draft, let go by one, or sent: each stays a while from here
  /// ([dropUnheld]).
  void used(Iterable<String> ids) {
    for (final id in ids) {
      if (!_id.hasMatch(id)) continue;
      try {
        File(pathIn(ImageFolder.drafts, id)).setLastModifiedSync(_now());
      } on FileSystemException {
        // Gone already.
      }
    }
  }

  /// Removes your drafts' pictures that aren't among [held] and were last
  /// used [after] ago or more ([used]), only those of [ids] when given.
  /// Returns how many went.
  int dropUnheld(
    Set<String> held, {
    required Duration after,
    Set<String>? ids,
  }) {
    final folder = Directory(_folderAt(ImageFolder.drafts));
    if (!folder.existsSync()) return 0;
    final since = _now().subtract(after);
    var gone = 0;
    for (final file in folder.listSync(followLinks: false)) {
      final id = file.uri.pathSegments.last;
      if (file is! File ||
          !_id.hasMatch(id) ||
          held.contains(id) ||
          !(ids?.contains(id) ?? true) ||
          file.lastModifiedSync().isAfter(since)) {
        continue;
      }
      file.deleteSync();
      gone++;
    }
    return gone;
  }

  /// Those of [ids], your drafts' pictures, last used [since] ago or more
  /// ([used]).
  Set<String> unused(Set<String> ids, {required Duration since}) {
    final from = _now().subtract(since);
    return {
      for (final id in ids)
        if (_id.hasMatch(id))
          if (File('${_folderAt(ImageFolder.drafts)}/$id') case final file
              when file.existsSync() && !file.lastModifiedSync().isAfter(from))
            id,
    };
  }

  /// What [image] gives a folder: the file of the picture of your drafts it
  /// names (S748), whose use it is, or its bytes, and the file that has them
  /// already, if any (S795).
  ///
  /// Throws [AgentException] `invalid`, or `notFound` for one the server
  /// keeps no more.
  _Given _givenBy(ChatImage image) {
    if (image.id case final id?) {
      final path = _heldAt(id).path;
      used([id]);
      return (own: _ownOf(id), path: path, bytes: null);
    }
    final ChatImage(:name, :bytes) = image;
    checkSize(name, bytes.lengthInBytes);
    final format = _formatOf(name, bytes);
    final whole = Uint8List.sublistView(bytes);
    final key = pictureKey(whole);
    return (
      own: _ownName(name, format, key),
      path: _withKey(key),
      bytes: whole,
    );
  }

  /// Saves [images] in chat [chatId]'s folder, in order, and returns where
  /// each went. An image is a PNG, JPEG, GIF or WebP by its bytes, of at
  /// most [maxBytes]; one that isn't refuses them all, and none is saved.
  /// An own name whose extension isn't its format's gets that one, so the
  /// agents read it as what it is. One of your drafts' pictures goes by its
  /// id (S748). It saves at once, with nothing awaited: the message keeps its
  /// place among what goes into the agent (§22).
  ///
  /// Throws [AgentException] `invalid`, or `notFound` for a picture of your
  /// drafts the server keeps no more.
  List<String> save(int chatId, List<ChatImage> images) =>
      saveIn(ImageFolder.chat(chatId), images);

  /// Keeps [images], checked ([checkIn]), with chat [chatId]'s, the chat
  /// of the decision, the page or the block your words are on (S84,
  /// S192), and returns their ids, in order; none for none.
  List<String> keep(int chatId, List<ChatImage> images) => images.isEmpty
      ? const []
      : [for (final path in save(chatId, images)) idOf(chatId, path)!];

  /// Removes chat [chatId]'s images [ids] ([keep]), kept for words of
  /// yours that never reached their thread, or that you deleted while
  /// they waited (S84).
  void dropIds(int chatId, List<String> ids) {
    if (ids.isEmpty) return;
    drop(chatId, [for (final id in ids) pathOf(chatId, id)]);
  }

  /// Saves [images] in [into], as [save] saves a chat's, and returns where
  /// each went.
  ///
  /// Throws [AgentException] `invalid`.
  List<String> saveIn(ImageFolder into, List<ChatImage> images) {
    final given = [for (final image in images) _givenBy(image)];
    final folder = _folderAt(into);
    Directory(folder).createSync(recursive: true);
    // Each a millisecond after the one before: their names keep their order.
    var at = _now().toUtc();
    final paths = <String>[];
    for (final image in given) {
      final saved = _put(folder, at, image);
      paths.add(saved.path);
      at = saved.at.add(const Duration(milliseconds: 1));
    }
    return paths;
  }

  /// Removes the images at [paths], chat [chatId]'s that a message which
  /// never went in saved, with its note, and its folder when they were all
  /// it held.
  void drop(int chatId, List<String> paths) =>
      _drop(chatId, dropIn(ImageFolder.chat(chatId), paths));

  /// Removes the images at [paths], [folder]'s, and the folder when they
  /// were all it held, as [drop] removes a chat's. Returns the ids of those
  /// it removed, or found gone.
  List<String> dropIn(ImageFolder folder, List<String> paths) {
    final dropped = <String>[];
    for (final path in paths) {
      final id = idIn(folder, path);
      if (id == null) continue;
      dropped.add(id);
      try {
        File(path).deleteSync();
      } on FileSystemException {
        // Gone already.
      }
    }
    final kept = Directory(_folderAt(folder));
    try {
      if (kept.listSync().isEmpty) kept.deleteSync();
    } on FileSystemException {
      // Gone, or not empty.
    }
    return dropped;
  }

  /// Moves chat [from]'s images [ids] into chat [to]'s folder, by the same
  /// ids, as the words that carried them move there (S84): a page and its
  /// questions, to the chat whose agent opened it last. One gone, or one
  /// [to] holds by that id already, stays as it is; [from]'s folder goes
  /// once it is empty.
  void move(int from, int to, List<String> ids) =>
      moveIn(ImageFolder.chat(from), ImageFolder.chat(to), ids);

  /// Moves [from]'s images [ids] into [to]'s folder, by the same ids, as
  /// [move] moves a chat's: a review's own into the chat it's given to
  /// (S567). One gone, or one [to] holds by that id already, stays as it
  /// is; [from]'s folder goes once it is empty.
  void moveIn(ImageFolder from, ImageFolder to, List<String> ids) {
    if (from == to || ids.isEmpty) return;
    for (final id in ids) {
      final source = File('${_folderAt(from)}/$id');
      final target = File('${_folderAt(to)}/$id');
      if (!_id.hasMatch(id) || !source.existsSync() || target.existsSync()) {
        continue;
      }
      try {
        target.parent.createSync(recursive: true);
        source.renameSync(target.path);
        _know(target.path);
      } on FileSystemException {
        // Gone already.
      }
    }
    final folder = Directory(_folderAt(from));
    try {
      if (folder.listSync().isEmpty) folder.deleteSync();
    } on FileSystemException {
      // Gone, or not empty.
    }
  }

  /// Gives [to]'s folder [from]'s images [ids] too, by the same ids,
  /// [from]'s staying: a review's, back into its own as Undo gives it back
  /// to you (S567), while the message that named them in the chat it
  /// leaves still reads them there. One gone, or one [to] holds by that id
  /// already, stays as it is.
  void copyIn(ImageFolder from, ImageFolder to, List<String> ids) {
    if (from == to) return;
    for (final id in ids) {
      final source = File('${_folderAt(from)}/$id');
      final target = File('${_folderAt(to)}/$id');
      if (!_id.hasMatch(id) || !source.existsSync() || target.existsSync()) {
        continue;
      }
      try {
        target.parent.createSync(recursive: true);
        _nameToo(source.path, target.path);
      } on FileSystemException {
        // Gone already.
      }
    }
  }

  /// Where what's done now in a chat stands among its transcript's lines
  /// (S674; AgentService.placeNow), which each message noted typed keeps.
  /// None without it, its lines told by their dates.
  TranscriptPlace Function(int chatId)? placeNow;

  /// Whether a line of chat `chatId`'s, or what's done among them, comes
  /// after another (S674; TranscriptService.comesAfter): by their places in
  /// one transcript, and never in two, whose order it tells once it's set.
  bool Function(int chatId, PlacedLine line, PlacedLine other) comesAfter =
      placedAfter;

  /// Notes that [text], as it's typed, goes into chat [chatId]'s agent now, when
  /// it has images: each path alone on its line, the chat's, or any other that
  /// its agent [attaches], as a routine's of its project (S72, S919). Its line
  /// names none of them: what's kept is which they are, which are yours, those
  /// that stand among [yours], your own words in it, and what its words are known
  /// by ([TypedImages]), without the [command] it starts with, whose images
  /// Claude marks after it (S790). One noted before with the same images of the
  /// chat's, typed again, as one refused while its agent started, is noted once,
  /// now.
  void typed(
    int chatId,
    String text, {
    String? yours,
    String command = '',
    bool Function(String line)? attaches,
  }) {
    final own = {
      for (final line in yours?.split('\n') ?? const <String>[]) line.trim(),
    };
    final ids = <String?>[];
    final ownPlaces = <int>[];
    final words = <String>[];
    for (final line in text.split('\n')) {
      final id = idOf(chatId, line.trim());
      if (id == null && !(attaches?.call(line) ?? false)) {
        words.add(line);
        continue;
      }
      if (own.contains(line.trim())) ownPlaces.add(ids.length);
      ids.add(id);
    }
    if (ids.isEmpty) return;
    final notes = _notesOf(chatId);
    if (ids.nonNulls.isNotEmpty) {
      notes.forget((typed) => _same(typed.ids, ids));
    }
    notes.typed.add(
      _Typed(
        _now().toUtc().millisecondsSinceEpoch,
        ids,
        after: placeNow?.call(chatId),
        images: TypedImages.of(
          words.join('\n').trimLeft().replaceFirst(command, ''),
          ids: ids,
          yours: ownPlaces,
        ),
      ),
    );
    _keep(notes);
  }

  /// The images of the message with [text] that Claude queued in chat [chatId]
  /// at [at], its line at [place], naming none: those of the messages noted
  /// typed ([typed]) that it holds, by their words ([LineImages.find]), which no
  /// message queued before took, and which went in before that line; null where
  /// it holds none. The same each time it is asked.
  LineImages? queued(
    int chatId,
    DateTime at,
    String text, {
    TranscriptPlace? place,
  }) {
    final notes = _notesOf(chatId);
    final key = (at: at.millisecondsSinceEpoch, text: text);
    if (notes.queued[key] case final held?) return held.images;
    final before = notes.typed.where(
      (typed) => typed.queuedAt == null
          ? switch ((typed.after, place)) {
              (final after?, final place?) => !comesAfter(
                chatId,
                (place: after, at: _dated(typed.at)),
                (place: place, at: _dated(key.at)),
              ),
              _ => typed.at <= key.at,
            }
          // A server before this one read that line.
          : typed.queuedAt == key.at,
    );
    final found = _find(
      notes,
      text,
      at: at,
      among: [
        ...before.where((typed) => typed.queuedAt != null),
        ...before.where((typed) => typed.queuedAt == null),
      ],
      inOrder: true,
    );
    if (found == null) return null;
    notes.queued[key] = found;
    for (final typed in found.typed) {
      typed.queuedAt = key.at;
    }
    _keep(notes);
    return found.images;
  }

  /// The message with [text] that Claude queued in chat [chatId] at [at] left its
  /// queue ([queued]). [pulled] back by Up, no line of it comes, and its note goes:
  /// typed again, it's noted again. Taken mid-turn, line [itemId] draws it, as
  /// Claude names it there: its images are kept for that line from here ([drawn]),
  /// even where another message reads as it does, as one of a picture alone.
  void left(
    int chatId,
    DateTime at,
    String text, {
    required bool pulled,
    String? itemId,
  }) {
    final notes = _notesOf(chatId);
    final found = notes.queued[(at: at.millisecondsSinceEpoch, text: text)];
    if (found == null) return;
    if (pulled) {
      if (notes.forget(found.typed.contains)) _keep(notes);
    } else if (itemId != null && !notes.items.containsKey(itemId)) {
      _drawnAs(notes, itemId, found);
    }
  }

  /// The images of the message with [text] that Claude drew as line [itemId] in
  /// chat [chatId] at [at], naming none, [count] of them when it tells how many:
  /// those kept for that line ([left]), else as [queued] finds them, one it
  /// queued first. They're kept for it from then on, their notes gone. It stays
  /// found for its queued message: another tail reads the same lines after this
  /// one. Null where Ruddr noted none of them, as for a message typed into the
  /// terminal.
  ///
  /// Of messages that read alike, it's the one with [ids], those of the paths
  /// that Claude named after it, when they're known; else the first typed, where
  /// the lines are read [inOrder]; else none, as nothing tells which it is.
  LineImages? drawn(
    int chatId,
    String itemId,
    String text, {
    required DateTime at,
    int? count,
    List<String?>? ids,
    bool inOrder = true,
  }) {
    final notes = _notesOf(chatId);
    if (notes.items[itemId] case final kept?) return kept.images;
    final among = [
      ...notes.typed.where((typed) => typed.queuedAt != null),
      for (final typed in notes.typed)
        if (typed.queuedAt == null && typed.at <= at.millisecondsSinceEpoch)
          typed,
    ];
    if (ids != null) {
      among.removeWhere((typed) => !typed.ids.every(ids.contains));
    }
    final found = _find(
      notes,
      text,
      at: at,
      among: among,
      inOrder: inOrder,
      count: count,
    );
    if (found == null) return null;
    if (ids == null &&
        !inOrder &&
        among.any(
          (it) =>
              !found.typed.contains(it) &&
              found.typed.any(
                (own) => it.images?.readsAs(own.images!) ?? false,
              ),
        )) {
      return null;
    }
    _drawnAs(notes, itemId, found);
    return found.images;
  }

  /// Keeps [found], of [notes], for line [itemId], which draws it: its notes go.
  void _drawnAs(_Notes notes, String itemId, _Found found) {
    final (:images, :typed) = found;
    notes.typed.removeWhere(typed.contains);
    notes.items[itemId] = (ids: [...images.ids.nonNulls], images: images);
    _keep(notes);
    _writing(() {
      File(notes.itemsPath).writeAsStringSync(
        '${jsonEncode({'item': itemId, ...images.toJson()})}\n',
        mode: FileMode.append,
        flush: true,
      );
    });
  }

  /// The images of [among], [notes]' messages typed, that [text]'s line holds,
  /// written [at], and which messages those are; null for none. Of two that read
  /// alike, one noted over a minute before that line comes last: it never came,
  /// and its note goes as a later one is found, the lines read [inOrder].
  _Found? _find(
    _Notes notes,
    String text, {
    required DateTime at,
    required List<_Typed> among,
    required bool inOrder,
    int? count,
  }) {
    final since = at.subtract(_comesWithin).millisecondsSinceEpoch;
    bool late(_Typed typed) => typed.at < since && typed.queuedAt == null;
    final known = [
      for (final typed in among)
        if (typed.images != null && !late(typed)) typed,
      for (final typed in among)
        if (typed.images != null && late(typed)) typed,
    ];
    final found = LineImages.find(
      text,
      [for (final typed in known) typed.images!],
      count: count,
    );
    if (found == null) return null;
    final own = [for (final index in found.typed) known[index]];
    final first = own.map((typed) => typed.at).reduce(min);
    if (inOrder &&
        notes.forget(
          (typed) => late(typed) && typed.at < first && !own.contains(typed),
        )) {
      _keep(notes);
    }
    return (images: found.images, typed: own);
  }

  static DateTime _dated(int at) =>
      DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);

  /// The ids of the images of the message Claude drew as line [itemId] in
  /// chat [chatId], as [drawn] kept them, or a server from before S919, which
  /// kept your message's alone; else null.
  List<String>? itemImages(int chatId, String itemId) =>
      _notesOf(chatId).items[itemId]?.ids;

  /// The own name of image [id], as you attached it: what comes after its
  /// time and its key.
  static String nameOf(String id) => pictureNameOf(id);

  /// What image [id] has after its time: its key, if any, and its own name.
  static String _ownOf(String id) => id.substring(id.indexOf('Z-') + 2);

  /// The images of chat [chatId], by their ids, each with the line it's known to
  /// have come with ([ImageLine]); none for a chat with none (S758).
  Future<Map<String, ImageLine>> kept(int chatId) async {
    final folder = Directory(_folderOf(chatId));
    return {
      if (await folder.exists())
        await for (final file in folder.list(followLinks: false))
          if (file.uri.pathSegments.last case final id when isId(id))
            id: (item: null, yours: true),
      for (final MapEntry(key: item, value: held) in _notesOf(
        chatId,
      ).items.entries)
        for (final id in held.ids)
          id: (
            item: item,
            // One kept before S919 is your message's.
            yours: held.images?.yourIds.contains(id) ?? true,
          ),
    };
  }

  /// A line of chat [chatId] named the paths of images [ids]: the message
  /// that carried them came, and its note goes.
  void came(int chatId, List<String> ids) => _drop(chatId, ids);

  /// Forgets the notes of chat [chatId]'s messages that carried one of
  /// [ids].
  void _drop(int chatId, List<String> ids) {
    if (ids.isEmpty) return;
    final notes = _notesOf(chatId);
    if (notes.forget((typed) => typed.ids.any(ids.contains))) _keep(notes);
  }

  /// Chat [chatId]'s notes, read from their files the first time.
  _Notes _notesOf(int chatId) => _notes[chatId] ??= _Notes.read(
    typedPath: '$directory/$chatId.typed.jsonl',
    itemsPath: '$directory/$chatId.items.jsonl',
  );

  /// Writes [notes]' messages typed that no line took, in order, in place
  /// of those its file held.
  void _keep(_Notes notes) => _writing(() {
    File(notes.typedPath).writeAsStringSync(
      [
        for (final typed in notes.typed)
          '${jsonEncode({'at': typed.at, 'ids': typed.ids, 'after': ?typed.after?.toString(), 'queuedAt': ?typed.queuedAt, ...?typed.images?.toJson()})}\n',
      ].join(),
      flush: true,
    );
  });

  /// Runs [write], a write of the notes in [directory]. One that fails
  /// leaves them as they are in memory: a note helps find a message's
  /// images, and neither a send nor a read fails for want of it.
  void _writing(void Function() write) {
    try {
      Directory(directory).createSync(recursive: true);
      write();
    } on FileSystemException {
      // Kept in memory only.
    }
  }

  static bool _same(List<String?> a, List<String?> b) =>
      a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

  /// Where chat [chatId]'s image [id] is kept, as [save] returned it.
  /// Reads nothing.
  String pathOf(int chatId, String id) => pathIn(ImageFolder.chat(chatId), id);

  /// Where [folder]'s image [id] is kept, as [saveIn] returned it. Reads
  /// nothing.
  String pathIn(ImageFolder folder, String id) => '${_folderAt(folder)}/$id';

  /// The id of the image of chat [chatId] at [path], when [path] is one of
  /// its folder's images; else null. Reads nothing.
  String? idOf(int chatId, String path) => idIn(ImageFolder.chat(chatId), path);

  /// The id of [of]'s image at [path], when [path] is one of its images;
  /// else null. Reads nothing.
  String? idIn(ImageFolder of, String path) {
    final folder = '${_folderAt(of)}/';
    if (!path.startsWith(folder)) return null;
    final id = path.substring(folder.length);
    return _id.hasMatch(id) ? id : null;
  }

  /// [text], a message of yours as it went to chat [chatId]'s agent, read
  /// back: each line that is one of the chat's images' paths, alone, and each
  /// path [named] by its place, taken out, its id among [ids] in order, and the
  /// line breaks it leaves at the end gone.
  ({String text, List<String> ids}) readBack(int chatId, String text) {
    if (!text.contains('${_folderOf(chatId)}/')) {
      return (text: text, ids: const []);
    }
    final kept = <String>[];
    final ids = <String>[];
    final namedPath = _namedPathIn(_folderOf(chatId));
    for (final line in text.split('\n')) {
      switch (idOf(chatId, line.trim())) {
        case final id?:
          ids.add(id);
        case null:
          final before = ids.length;
          final words = line.replaceAllMapped(namedPath, (named) {
            ids.add(named[1]!);
            return '';
          });
          if (ids.length == before) {
            kept.add(line);
          } else if (words.trim().isNotEmpty) {
            kept.add(words.trimRight());
          }
      }
    }
    return (
      text: kept.join('\n').replaceFirst(RegExp(r'\n+$'), ''),
      ids: ids,
    );
  }

  /// The path of an image in [folder] as [named] writes it, its id its first
  /// group. The folder is matched as it stands, since its own path may hold
  /// spaces, as a Mac's `Application Support` does.
  static RegExp _namedPathIn(String folder) => RegExp(
    '\\[image [1-9][0-9]*\\]: ${RegExp.escape(folder)}/($_idForm)(?!\\S)',
  );

  /// The bytes of chat [chatId]'s image [id]: only a file of its folder
  /// named as an image is, reached through no link, the file's or the
  /// folder's, nor any other path.
  ///
  /// Throws [AgentException] `notFound`.
  Future<ByteData> read(int chatId, String id) =>
      readIn(ImageFolder.chat(chatId), id);

  /// The bytes of [folder]'s image [id], as [read] reads a chat's.
  ///
  /// Throws [AgentException] `notFound`.
  Future<ByteData> readIn(ImageFolder folder, String id) async {
    if (await _realIn(folder, id) case final path?) {
      try {
        return ByteData.sublistView(await File(path).readAsBytes());
      } on FileSystemException {
        // Gone meanwhile: as none.
      }
    }
    throw _noneIn(folder, id);
  }

  /// Where [folder]'s image [id] is, reached as [read] says; else, for one
  /// that has a key, where anything else holds it (S795), as a page's
  /// pictures are in another folder once a chat takes it.
  ///
  /// Throws [AgentException] `notFound`.
  Future<String> findIn(ImageFolder folder, String id) async =>
      await _realIn(folder, id) ??
      (isId(id) ? _withKey(pictureKeyOf(id)) : null) ??
      (throw _noneIn(folder, id));

  static AgentException _noneIn(ImageFolder folder, String id) =>
      AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no image $id in ${folder.whose}',
      );

  /// Where [folder]'s image [id] is, reached through no link; null for none
  /// there.
  Future<String?> _realIn(ImageFolder folder, String id) async {
    if (!_id.hasMatch(id)) return null;
    try {
      final real = await File(
        '${_folderAt(folder)}/$id',
      ).resolveSymbolicLinks();
      final root = await Directory(directory).resolveSymbolicLinks();
      return real == '$root/${folder.path}/$id' &&
              await FileSystemEntity.isFile(real)
          ? real
          : null;
    } on FileSystemException {
      return null;
    }
  }

  /// Removes chat [chatId]'s images, its folder and its notes with them;
  /// with [keep], those images stay, by their ids, and the folder with
  /// them (S101: a deleted chat's kept decisions' and pages').
  Future<void> forget(int chatId, {Set<String> keep = const {}}) async {
    _notes.remove(chatId);
    if (keep.isEmpty) {
      await forgetIn(ImageFolder.chat(chatId));
    } else {
      final folder = Directory(_folderOf(chatId));
      if (await folder.exists()) {
        await for (final entry in folder.list(followLinks: false)) {
          if (!keep.contains(entry.uri.pathSegments.last)) {
            await entry.delete(recursive: true);
          }
        }
      }
    }
    for (final notes in [
      File('$directory/$chatId.typed.jsonl'),
      File('$directory/$chatId.items.jsonl'),
    ]) {
      if (await notes.exists()) await notes.delete();
    }
  }

  /// The notes with a folder of images here, by their ids.
  Future<List<String>> noteFolders() async {
    final notes = Directory('$directory/notes');
    if (!await notes.exists()) return const [];
    return [
      await for (final entry in notes.list(followLinks: false))
        if (entry is Directory) entry.path.split('/').last,
    ];
  }

  /// Removes [folder]'s images, and the folder with them.
  Future<void> forgetIn(ImageFolder folder) async {
    final kept = Directory(_folderAt(folder));
    if (await kept.exists()) await kept.delete(recursive: true);
  }

  String _folderOf(int chatId) => _folderAt(ImageFolder.chat(chatId));

  String _folderAt(ImageFolder folder) => '$directory/${folder.path}';

  /// Every picture with a key on the disk, by it ([_kept]).
  Map<String, HeldFile> _keptOnDisk() {
    final kept = <String, HeldFile>{};
    final folder = Directory(directory);
    if (!folder.existsSync()) return kept;
    for (final entity in folder.listSync(recursive: true, followLinks: false)) {
      if (entity is File) _know(entity.path, kept);
    }
    return kept;
  }

  /// Notes that a picture is at [path], by its key, when it has one.
  void _know(String path, [Map<String, HeldFile>? kept]) {
    final name = path.substring(path.lastIndexOf('/') + 1);
    if (pictureKeyOf(name) case final key?) {
      ((kept ?? _kept)[key] ??= HeldFile(path)).know(path);
    }
  }

  /// Where the picture with [key] is, one of its names; null for none, or
  /// no key.
  String? _withKey(String? key) {
    final path = _kept[key]?.there;
    if (path == null) _kept.remove(key);
    return path;
  }

  /// Gives the picture at [path] the name [to] too: the same file, or where
  /// the disk takes no links, or no more of them, a copy.
  void _nameToo(String path, String to) {
    if (!FileLinks(link).give(HeldFile(path), to)) {
      File(path).copySync(to);
      _keepAsItIs(to);
    }
    _know(to);
  }

  /// Takes the writes of the file at [path] away, on a disk that has modes:
  /// its bytes are what its key says, for all that hold it.
  static void _keepAsItIs(String path) {
    try {
      chmod(path, _readOnly);
    } on FileSystemException {
      // As the disk has it.
    }
  }

  /// `r--r--r--`.
  static const _readOnly = 0x124;

  /// Puts [image] in [folder] after [at]'s time, a millisecond later for
  /// each one there already of that time and name. Returns where it went,
  /// and the time its name holds.
  ({String path, DateTime at}) _put(String folder, DateTime at, _Given image) {
    for (var time = at; ; time = time.add(const Duration(milliseconds: 1))) {
      final path = '$folder/${_stamp(time)}-${image.own}';
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        continue;
      }
      if (image.path case final held?) {
        _nameToo(held, path);
      } else {
        File(path).writeAsBytesSync(image.bytes!, flush: true);
        _keepAsItIs(path);
        _know(path);
      }
      return (path: path, at: time);
    }
  }

  /// [at], in UTC, as an id starts: `20261111T150000.000Z`.
  static String _stamp(DateTime at) {
    String digits(int value, int width) => value.toString().padLeft(width, '0');
    return '${digits(at.year, 4)}${digits(at.month, 2)}${digits(at.day, 2)}'
        'T${digits(at.hour, 2)}${digits(at.minute, 2)}${digits(at.second, 2)}'
        '.${digits(at.millisecond, 3)}Z';
  }

  /// The picture with [key] and [name] as an id ends: its key after a `k`,
  /// then its name, each run of what it doesn't keep a `-`, with [format]'s
  /// extension when it hasn't one of them, and at most [_longestName] long,
  /// its end kept.
  static String _ownName(String name, _Format format, String key) {
    var own = name.replaceAll(_unsafe, '-');
    if (own.replaceAll('.', '').isEmpty) own = 'image';
    final dot = own.lastIndexOf('.');
    final extension = dot < 0 ? '' : own.substring(dot + 1).toLowerCase();
    if (!format.extensions.contains(extension)) {
      own = '$own.${format.extensions.first}';
    }
    final kept = own.length <= _longestName
        ? own
        : own.substring(own.length - _longestName);
    return 'k$key-$kept';
  }

  /// The format of the image [name], by its [bytes], the first of them at
  /// least ([tellingBytes]).
  ///
  /// Throws [AgentException] `invalid` for one that isn't a PNG, JPEG, GIF
  /// or WebP.
  static _Format _formatOf(String name, ByteData bytes) {
    final first = Uint8List.sublistView(bytes);
    final format = switch (null) {
      _ when isPng(first) => _Format.png,
      _ when holdsAt(first, const [0xFF, 0xD8, 0xFF]) => _Format.jpeg,
      _
          when holdsAt(first, 'GIF87a'.codeUnits) ||
              holdsAt(first, 'GIF89a'.codeUnits) =>
        _Format.gif,
      _
          when holdsAt(first, 'RIFF'.codeUnits) &&
              holdsAt(first, 'WEBP'.codeUnits, 8) =>
        _Format.webp,
      _ => null,
    };
    return format ??
        (throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '$name is not a PNG, JPEG, GIF or WebP image',
        ));
  }
}

/// A picture for a folder of the store: what its id there has after its time
/// ([ChatImages._ownOf]), and its file, one more name of the one at [path], or
/// one of its [bytes].
typedef _Given = ({String own, String? path, Uint8List? bytes});

/// Whose images a folder of the store keeps, by its path under its
/// [ChatImages.directory]: a chat's, in `17/`, a note's on a project, in
/// `notes/<note>/`, since a note has no chat (L114), a review's that no
/// chat holds, in `pages/<page>/` (S567), or your drafts', in `drafts/`
/// (S748).
extension type const ImageFolder._(String path) {
  /// Chat [chatId]'s.
  ImageFolder.chat(int chatId) : path = '$chatId';

  /// Note [noteId]'s, its UUID in lower case, as the server keeps it.
  ImageFolder.note(String noteId) : path = 'notes/$noteId';

  /// Page [pageId]'s own, a PR's review that no chat holds (S567): its
  /// notes' images, until it's given to a chat, whose folder they move
  /// into.
  ImageFolder.page(int pageId) : path = 'pages/$pageId';

  /// Your drafts', all in one: one can stand in two of them, as words you
  /// moved from one box to another.
  static const drafts = ImageFolder._('drafts');

  /// Whose they are, as a refusal names them: `chat 17`, `note <id>`,
  /// `page 4`, `your drafts`.
  String get whose => switch (path) {
    final path when path.startsWith('notes/') =>
      'note ${path.substring('notes/'.length)}',
    final path when path.startsWith('pages/') =>
      'page ${path.substring('pages/'.length)}',
    'drafts' => 'your drafts',
    final path => 'chat $path',
  };
}

/// A chat's notes of its image messages (S72), beside its folder, which
/// holds its images alone: `<chat>.typed.jsonl`, the messages the server
/// typed that no line took, oldest first, each its time and its images
/// ([TypedImages]); `<chat>.items.jsonl`, each line Claude drew one with, its id
/// and its images ([LineImages]). Neither holds a word.
final class _Notes {
  _Notes._(this.typedPath, this.itemsPath);

  factory _Notes.read({
    required String typedPath,
    required String itemsPath,
  }) {
    final notes = _Notes._(typedPath, itemsPath);
    for (final note in _lines(typedPath)) {
      if (note case {'at': final int at, 'ids': final List<Object?> ids}) {
        notes.typed.add(
          _Typed(
            at,
            ids.cast(),
            after: TranscriptPlace.parse((note as Map)['after'] as String?),
            images: TypedImages.fromJson(note),
            queuedAt: note['queuedAt'] as int?,
          ),
        );
      }
    }
    for (final note in _lines(itemsPath)) {
      if (note case {'item': final String id, 'ids': final List<Object?> ids}) {
        notes.items[id] = (
          ids: ids.whereType<String>().toList(),
          images: LineImages.fromJson(note as Map),
        );
      }
    }
    return notes;
  }

  final String typedPath;
  final String itemsPath;

  /// The messages typed that no line took, in the order typed.
  final typed = <_Typed>[];

  /// The images of the lines that drew messages, by id; with no [LineImages] for
  /// a message of yours taken mid-turn before S919.
  final items = <String, ({List<String> ids, LineImages? images})>{};

  /// The messages Claude queued, by when it queued them, in milliseconds, and
  /// their text, each found once for the chat, whichever tail reads its line
  /// first, and kept after it is taken, for the tails that read it later. Kept
  /// while the server runs; those still queued are found again in order as
  /// a tail reads the queue after a restart.
  final queued = <({int at, String text}), _Found>{};

  /// Forgets the messages [gone] tells, queued or not; whether it did.
  bool forget(bool Function(_Typed typed) gone) {
    final going = typed.where(gone).toSet();
    if (going.isEmpty) return false;
    typed.removeWhere(going.contains);
    queued.removeWhere((_, held) => held.typed.any(going.contains));
    return true;
  }

  /// The JSON objects of the file at [path], one a line; none when it
  /// isn't there.
  static Iterable<Object?> _lines(String path) sync* {
    final List<String> lines;
    try {
      lines = File(path).readAsLinesSync();
    } on FileSystemException {
      return;
    }
    for (final line in lines) {
      try {
        yield jsonDecode(line);
      } on FormatException {
        // A line cut short: none.
      }
    }
  }
}

/// A message of yours with images the server typed: when, in
/// milliseconds, where its chat's transcript was read to then, null for one
/// a server before S674 noted, its images' ids, what its line knows them by,
/// null for one a server before S919 noted, and when Claude queued it, null for
/// one whose enqueue no server read.
final class _Typed {
  _Typed(this.at, this.ids, {this.after, this.images, this.queuedAt});

  final int at;
  final TranscriptPlace? after;
  final List<String?> ids;
  final TypedImages? images;
  int? queuedAt;
}

/// The line of a chat's image, as far as it's known (S758): the id of the [item]
/// Claude drew it with, for one whose line names no path ([ChatImages.drawn]);
/// and whether it's [yours] there, and not a note's or a routine's beside your
/// words, which that item doesn't show (S919).
typedef ImageLine = ({String? item, bool yours});

/// The images a line holds, and the messages noted typed that they're of.
typedef _Found = ({LineImages images, List<_Typed> typed});

/// The formats both agents read (S72), by the extensions each goes by.
enum _Format {
  png(['png']),
  jpeg(['jpg', 'jpeg']),
  gif(['gif']),
  webp(['webp']);

  const _Format(this.extensions);

  final List<String> extensions;
}
