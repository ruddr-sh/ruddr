import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart' show ChatId;
import '../model/chat_thread.dart';
import '../model/code_grammar.dart';
import '../model/file_names.dart';
import '../model/files.dart';
import '../model/named_file.dart' show FileIn;
import '../model/project.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart'
    show CodePart, CodeSide, CodeSymbol, CodeTokens, FilesCodeRead;
import '../model/shortcuts.dart' show MessageChip;
import '../model/thread.dart' show YourImage;
import 'chat_draws.dart' show drawnOf;
import 'code_left.dart';
import 'find_field.dart';
import 'kept_boxes.dart';
import 'phone_line.dart' show PhoneLineOf;
import 'review_code.dart' show CodeLines;
import 'send_to.dart';
import 'sent_once.dart' show goingProvider, sendOnce;

// Code's Files in the window (A118; A129; review.md, *Round 3*, Files;
// round 3 of design page 4, `#d-files`): which worktree of the project's
// repository it reads, the file open and the line in front of you there,
// the tree's open folders, what the server tells of each, read while Files
// shows, and the files read, kept.

/// Whose Files: project [project]'s Code's, with no [chat], or chat
/// [chat]'s Code door's, in [project] (A156), or those a name in words
/// opens beside [chat] at the file it names, [name] (A529), whichever
/// project holds it: each stands where it was left, the worktree it reads,
/// its file and its folders, so that opening one never moves another. Those
/// a name opened keep their [name] as a pick in their tree takes them to
/// another file: the next at that name is the [nth]. Those that links in any of
/// these open, one over another in its place, are told apart by the [nth] too
/// (A731).
@immutable
class FilesOf {
  const FilesOf(this.project, {this.chat}) : name = null, nth = 0, _over = null;

  /// Those a name opens beside [chat] at [file].
  FilesOf.named(FileIn file, {required ChatId this.chat, this.nth = 0})
    : project = file.project,
      name = file,
      _over = null;

  /// Those a link opens in the place of [over], which no link opened.
  FilesOf.linked(FilesOf over, this.nth)
    : project = over.project,
      chat = over.chat,
      name = null,
      _over = over;

  final ProjectId project;
  final ChatId? chat;
  final FileIn? name;
  final int nth;
  final FilesOf? _over;

  /// Whether a name opened them.
  bool get named => name != null;

  /// Whether a link did, in the place of [first].
  bool get linked => _over != null;

  /// Those whose place they stand in: their own, where no link opened them.
  FilesOf get first => _over ?? this;

  @override
  bool operator ==(Object other) =>
      other is FilesOf &&
      other.project == project &&
      other.chat == chat &&
      other.name == name &&
      other.nth == nth &&
      other._over == _over;

  @override
  int get hashCode => Object.hash(project, chat, name, nth, _over);
}

/// Where a Files stands ([FilesOf]; A118's answer 10): the worktree
/// picked, by its full path, none for its own; while none is picked, the
/// chat it reads the worktree of, [worksIn], as Expand carries a chat's
/// Code door's Files (A156), whether the worktrees are read yet or not; the
/// file
/// open, by its path from the worktree's top; the tree's folders open, by
/// their paths; the line in front of you in the file, the last you clicked,
/// noted or found, which Open in VS Code opens; how many times something
/// asked the code to go there, as a found line does, and how many reads of
/// files the window had begun as it last did, by which a file read before then
/// is read again for it ([FilesShowing.readFor]; A625); whether that go leaves a
/// Markdown file read as its page, going to the line's block there, as a link's
/// to a heading does (A731), rather than into its lines; how far into the line
/// the cursor stands there, as at a definition's name; and the thread whose
/// card is focused in the margin. The window keeps it while it runs.
@immutable
class FilesPlace {
  const FilesPlace({
    this.worktree,
    this.worksIn,
    this.file,
    this.open = const {},
    this.line,
    this.goes = 0,
    this.asked = 0,
    this.asPage = false,
    this.offset = 0,
    this.focused,
  });

  final String? worktree;
  final ChatId? worksIn;
  final String? file;
  final Set<String> open;
  final int? line;
  final int goes;
  final int asked;
  final bool asPage;
  final int offset;
  final ChatThreadId? focused;

  /// Whether [file] is the one open.
  bool shows(FileIn file) =>
      this.file == file.path && worktree == file.worktree;

  /// Whether the file open is [other]'s, in a project the two share.
  bool showsSame(FilesPlace other) =>
      file == other.file && worktree == other.worktree;

  FilesPlace _with({
    String? file,
    bool noFile = false,
    Set<String>? open,
    int? line,
    bool noLine = false,
    int? goes,
    int? asked,
    bool asPage = false,
    int? offset,
    ChatThreadId? focused,
    bool noFocus = false,
  }) => FilesPlace(
    worktree: worktree,
    worksIn: worksIn,
    file: noFile ? null : file ?? this.file,
    open: open ?? this.open,
    line: noLine ? null : line ?? this.line,
    goes: goes ?? this.goes,
    asked: asked ?? this.asked,
    asPage: goes == null ? this.asPage : asPage,
    offset: goes == null ? this.offset : offset ?? 0,
    focused: noFocus ? null : focused ?? this.focused,
  );

  @override
  bool operator ==(Object other) =>
      other is FilesPlace &&
      other.worktree == worktree &&
      other.worksIn == worksIn &&
      other.file == file &&
      setEquals(other.open, open) &&
      other.line == line &&
      other.goes == goes &&
      other.asPage == asPage &&
      other.offset == offset &&
      other.focused == focused;

  @override
  int get hashCode => Object.hash(
    worktree,
    worksIn,
    file,
    Object.hashAllUnordered(open),
    line,
    goes,
    asPage,
    offset,
    focused,
  );
}

/// Where each Files stands as a window opens, as Reopen handed them over
/// from the window it replaced (A278): a project's Code's by its project,
/// a chat's Code door's by its chat, and the file a name opened by whose it
/// is (A529).
typedef FilesHanded = ({
  Map<ProjectId, FilesPlace> code,
  Map<ChatId, FilesPlace> doors,
  Map<FilesOf, FilesPlace> named,
});

/// Where each Files stands as a window opens ([FilesHanded]), which `main`
/// sets from what started the app; none.
final startFilesPlacesProvider = Provider<FilesHanded>(
  (ref) => (code: const {}, doors: const {}, named: const {}),
);

/// Where the file open in a Files stood as you left it (L630): in the code
/// view, [line], the first you read, and how far down the view it stood,
/// [y], with the file's text then, its lines and its hash, so that the line
/// is found again wherever an edit since moved it; or, a Markdown file read
/// as its page, with no line, how far down its page you were, [y]. [opens]
/// is how many times a file had been opened there ([filesOpensProvider]):
/// one opened since stands at its own start, or its own line.
class FilesSpot implements CodeSpot {
  const FilesSpot({
    required this.path,
    required this.opens,
    required this.y,
    this.line,
    this.hash,
    this.text,
  });

  final String path;
  final int opens;
  final double y;
  final int? line;
  final String? hash;
  final List<String>? text;

  @override
  CodeLines? get reads => switch (line) {
    final line? => (file: path, first: line, last: line, side: CodeSide.head),
    null => null,
  };
  @override
  double get down => y;

  /// It in another Files, where a file had been opened [opens] times as it
  /// took it ([FilesPlaces.take]).
  FilesSpot openedAt(int opens) => FilesSpot(
    path: path,
    opens: opens,
    y: y,
    line: line,
    hash: hash,
    text: text,
  );

  /// It as the window hands it to its next, its file named beside it and its
  /// text left out: no commit holds the text a file read then, so that the
  /// next one goes by the line's number.
  Map<String, Object?> toJson() => {'line': ?line, 'y': y};

  /// What [json] says of the file at [path], as the window before handed it
  /// over ([toJson]), none opened in this one yet; null for what this build
  /// can't read.
  static FilesSpot? handed(Object? json, {required String? path}) =>
      switch (json) {
        {'y': final num y} when path != null && y.isFinite => FilesSpot(
          path: path,
          opens: 0,
          y: y.toDouble(),
          line: switch (json['line']) {
            final int line when line > 0 => line,
            _ => null,
          },
        ),
        _ => null,
      };
}

/// Where each Files' file stood as a window opens, as the last one handed
/// it over (L630): a project's Code's by its project, a chat's Code door's
/// by its chat, and the file a name opened by whose it is (A529); none.
/// `main` sets it from what started the app.
typedef FilesSpots = ({
  Map<ProjectId, FilesSpot> code,
  Map<ChatId, FilesSpot> doors,
  Map<FilesOf, FilesSpot> named,
});

final startFilesSpotsProvider = Provider<FilesSpots>(
  (ref) => (code: const {}, doors: const {}, named: const {}),
);

/// Where you left the file open in each Files ([FilesOf]), kept while the
/// window runs, as [filesPlaceProvider] keeps which it is.
final filesLeftProvider = Provider.family<FilesLeft, FilesOf>((ref, files) {
  final start = ref.read(startFilesSpotsProvider);
  return FilesLeft(switch (files.chat) {
    _ when files.linked => null,
    _ when files.named => start.named[files],
    final chat? => start.doors[chat],
    null => start.code[files.project],
  });
});

/// Holds where you left the file open in a Files.
class FilesLeft extends CodeLeft<FilesSpot> {
  FilesLeft([super.spot]);

  /// Where the file at [path], if one is open, stands [now], or else where
  /// you left it, a file having been opened there [opens] times; none for
  /// another, or once one was opened since. The next window opens to it, and
  /// so does another view of the file, as the phone's as the window narrows,
  /// whichever of the two is told first.
  FilesSpot? at(String? path, int opens) => switch (now) {
    final spot? when spot.path == path && spot.opens == opens => spot,
    _ => null,
  };
}

/// Moves a Files ([FilesOf]).
class FilesPlaces extends Notifier<FilesPlace> {
  FilesPlaces(this.files);

  /// Whose Files it moves.
  final FilesOf files;

  /// Where it stands as the window opens: where Reopen handed it over
  /// ([startFilesPlacesProvider]), else at its worktree's top, no file
  /// open. A file handed over opens once its worktree's tree holds it, as a
  /// click on its row would open it, and never while that tree is on its
  /// way ([_openOnceHeld]); but one a name opened opens at once, as the name
  /// opens it, since a tree lists none that git ignores.
  @override
  FilesPlace build() {
    if (files.linked) return const FilesPlace();
    final start = ref.read(startFilesPlacesProvider);
    if (files.named) return start.named[files] ?? const FilesPlace();
    final handed = switch (files.chat) {
      final chat? => start.doors[chat],
      null => start.code[files.project],
    };
    if (handed == null) return const FilesPlace();
    if (handed.file == null) return handed;
    final waiting = handed._with(noFile: true, noLine: true, noFocus: true);
    var place = waiting;
    var building = true;
    _openOnceHeld(
      handed,
      open: () {
        if (building) {
          place = handed;
        } else if (state == waiting) {
          ref.opening(() => state = handed);
        } else {
          return false;
        }
        return true;
      },
    );
    building = false;
    return place;
  }

  /// Opens [handed]'s file once the tree of the worktree [handed] reads
  /// holds it, through [open], which tells whether Files still waited for
  /// it (A278): a file gone since the window that handed it over is never
  /// read, and Files opens at its worktree with no file. A listing the
  /// server kept can still hold a file gone since, so the listings after it
  /// are followed while Files reads that tree, never keeping it read: the
  /// first that drops the file closes it, while it still stands where it
  /// was handed over. A tree that can't be read opens none.
  void _openOnceHeld(FilesPlace handed, {required bool Function() open}) {
    final file = handed.file!;
    bool stands() =>
        state.file == file &&
        state.worktree == handed.worktree &&
        state.worksIn == handed.worksIn;
    _onValue(filesWorktreesProvider(files.project), (worktrees) {
      final worktree = shownWorktreeOf(
        worktrees,
        handed,
        chat: handed.worksIn ?? files.chat,
      );
      if (worktree == null) return;
      final tree = filesTreeProvider((
        project: files.project,
        worktree: worktree.path,
      ));
      _onValue(tree, (listed) {
        if (!listed.filePaths.contains(file) || !open()) return;
        late final ProviderSubscription<AsyncValue<FilesTree>> following;
        following = ref.listen(tree, weak: true, (_, next) {
          final dropped = switch (next) {
            AsyncData(value: final listed) => !listed.filePaths.contains(file),
            _ => false,
          };
          if (!stands()) {
            following.close();
          } else if (dropped) {
            following.close();
            _close();
          }
        });
      });
    });
  }

  /// Calls [then] with what [provider] holds once it holds it, at once when
  /// it does; never once it fails.
  void _onValue<T>(
    ProviderListenable<AsyncValue<T>> provider,
    void Function(T value) then,
  ) {
    var done = false;
    var listened = false;
    late final ProviderSubscription<AsyncValue<T>> listening;
    void take(AsyncValue<T> next) {
      if (done || (!next.hasValue && !next.hasError)) return;
      done = true;
      if (listened) listening.close();
      if (next case AsyncData(:final value)) then(value);
    }

    listening = ref.listen(provider, (_, next) => take(next));
    listened = true;
    take(ref.read(provider));
    if (done) listening.close();
  }

  /// What links opened in the place of these goes, as something else opens in
  /// them (A731).
  void _standsAlone() {
    if (files.linked) return;
    ref.read(filesOverProvider(files).notifier).backTo(files);
  }

  /// Reads worktree [path]: its tree closed, no file open.
  void pick(String path) {
    if (path == state.worktree) return;
    if (files.linked) return _first.pick(path);
    _standsAlone();
    state = FilesPlace(worktree: path);
  }

  /// What moves the Files these stand in the place of.
  FilesPlaces get _first => ref.read(filesPlaceProvider(files.first).notifier);

  /// Opens the file at [path], its folders open in the tree so that its
  /// row shows; at [line], the code going there, as a found line does, no
  /// thread's card focused, as a go to a line is no thread's (A269's
  /// answer 4; A301's); [asPage], a Markdown file's page going there
  /// ([FilesPlace.asPage]).
  void openFile(
    String path, {
    int? line,
    int offset = 0,
    bool asPage = false,
  }) => ref.opening(
    () => _openFile(path, line: line, offset: offset, asPage: asPage),
  );

  void _openFile(
    String path, {
    required int? line,
    required int offset,
    required bool asPage,
  }) {
    _standsAlone();
    state = state._with(
      file: path,
      open: {...state.open, ..._foldersOf(path)},
      line: line,
      noLine: line == null && path != state.file,
      goes: line == null ? null : state.goes + 1,
      asked: ref.read(filesKeptProvider).began,
      asPage: asPage,
      offset: offset,
      noFocus: line != null || path != state.file,
    );
    ref.read(filesOpensProvider(files).notifier).opened();
  }

  /// The folders that hold the file at [path], from its worktree's top.
  static Set<String> _foldersOf(String path) {
    final folders = path.split('/')..removeLast();
    return {
      for (var at = 1; at <= folders.length; at++) folders.take(at).join('/'),
    };
  }

  /// Opens [file], which a link in the file open leads to (A731), in these
  /// Files' place, the tree as it stands here: at [line], where the heading it
  /// names is, read as its page still, or from its start. Back comes back here,
  /// as you left it ([goBack]). A link to the file open only goes to its line.
  void openLinked(FileIn file, {int? line}) {
    if (file.path == state.file) {
      if (line != null) openFile(file.path, line: line, asPage: true);
      return;
    }
    ref.opening(() {
      final next = ref
          .read(filesOverProvider(files.first).notifier)
          .opens(file);
      ref
          .read(filesPlaceProvider(next).notifier)
          ._opensLinked(file, line: line, open: state.open);
    });
  }

  void _opensLinked(
    FileIn file, {
    required int? line,
    required Set<String> open,
  }) {
    state = FilesPlace(
      worktree: file.worktree,
      file: file.path,
      open: {...open, ..._foldersOf(file.path)},
      line: line,
      goes: line == null ? state.goes : state.goes + 1,
      asked: ref.read(filesKeptProvider).began,
      asPage: true,
    );
    ref.read(filesOpensProvider(files).notifier).opened();
  }

  /// Goes back to the file with the link that opened these ([openLinked]), as
  /// its ‹ and Escape do on the desktop.
  void goBack() =>
      ref.read(filesOverProvider(files.first).notifier).goBack(files);

  /// Opens [file], as a name in a chat's words does (A529), at the lines it
  /// gives, [first] to [last], which light up for a moment; the tree's
  /// folders open as in [from], the file it was named over, if one was; or, as
  /// a link in a review does, at its heading, [asPage]. In a worktree come since
  /// they were listed, as the folder of a team's first report (S794), they're
  /// listed again.
  void openNamed(
    FileIn file, {
    int? line,
    FilesPlace? from,
    bool asPage = false,
  }) {
    final worktrees = filesWorktreesProvider(file.project);
    final listed = ref.read(worktrees).value;
    if (listed != null && !listed.any((each) => each.path == file.worktree)) {
      ref.invalidate(worktrees);
    }
    _standsAlone();
    state = FilesPlace(
      worktree: file.worktree,
      file: file.path,
      open: {
        for (final place in [state, ?from])
          if (place.worktree == file.worktree) ...place.open,
        ..._foldersOf(file.path),
      },
      line: line,
      goes: line == null ? state.goes : state.goes + 1,
      asked: ref.read(filesKeptProvider).began,
      asPage: asPage,
    );
    ref.read(filesOpensProvider(files).notifier).opened();
  }

  /// Takes [place] as it stands, on the worktree chat [worksIn] works in,
  /// unless [place] picked one: its file, its folders, its line and its
  /// card focused, as Expand gives a chat's Code door's Files the window in
  /// the project's Code (A156), read once the worktrees are.
  void take(FilesPlace place, {required ChatId worksIn, FilesSpot? left}) {
    _standsAlone();
    // Never where a file of its own was left.
    ref.read(filesLeftProvider(files)).spot = left?.openedAt(
      ref.read(filesOpensProvider(files)),
    );
    state = FilesPlace(
      worktree: place.worktree,
      worksIn: worksIn,
      file: place.file,
      open: place.open,
      line: place.line,
      goes: place.goes,
      asked: place.asked,
      asPage: place.asPage,
      offset: place.offset,
      focused: place.focused,
    );
  }

  /// Closes the file open, as Back does on the phone, and with it each a link
  /// led to from it.
  void closeFile() {
    if (files.linked) return _first.closeFile();
    _standsAlone();
    _close();
  }

  void _close() =>
      state = state._with(noFile: true, noLine: true, noFocus: true);

  /// Opens folder [path] in the tree, or closes it.
  void toggle(String path) => state = state._with(
    open: state.open.contains(path)
        ? {...state.open}.difference({path})
        : {...state.open, path},
  );

  /// Puts [line] in front of you, as a click on it does.
  void at(int line) => state = state._with(line: line);

  /// Focuses [thread]'s card, or none.
  void focus(ChatThreadId? thread) => state = thread == null
      ? state._with(noFocus: true)
      : state._with(focused: thread);
}

/// Where each Files stands, each project's and each chat's Code door's
/// ([FilesOf]), for the window's life.
final filesPlaceProvider =
    NotifierProvider.family<FilesPlaces, FilesPlace, FilesOf>(FilesPlaces.new);

/// The Files that stand in the place of those at [first], one over another
/// (A731): [first], then those that links opened, each its own
/// ([FilesOf.linked]), so that the file the link was in stays as you left it,
/// for Back to bring. The last is the one that shows ([filesFrontProvider]).
/// Each file stands once, on top, as any place you open again does, so [first]
/// goes once a link leads back to its file; and it stands alone again as
/// something else opens in it.
class FilesOver extends Notifier<List<FilesOf>> {
  FilesOver(this.first);

  final FilesOf first;

  @override
  List<FilesOf> build() => [first];

  /// The one [file] opens in, in front: one of these a link opened that shows
  /// it already, else a new one; any other that shows it goes.
  FilesOf opens(FileIn file) {
    bool shows(FilesOf each) =>
        ref.read(filesPlaceProvider(each)).file == file.path &&
        ref.read(filesWorktreeProvider(each))?.path == file.worktree;
    final next =
        state.where((each) => each.linked && shows(each)).lastOrNull ?? _free;
    state = [
      for (final each in state)
        if (each != next && !shows(each)) each,
      next,
    ];
    return next;
  }

  FilesOf get _free {
    for (var nth = 0; ; nth++) {
      final next = FilesOf.linked(first, nth);
      if (!state.contains(next)) return next;
    }
  }

  /// Puts [files] in front again, what links opened over it gone: one of these,
  /// or, alone, one that was, as the phone's Back may come to.
  void backTo(FilesOf files) {
    final at = state.indexOf(files);
    if (at == state.length - 1) return;
    state = at < 0 ? [files] : state.sublist(0, at + 1);
  }

  /// Puts the one with the link that opened [files] in front again, if there's
  /// one ([filesUnderProvider]).
  void goBack(FilesOf files) {
    final under = _under(
      state,
      files,
      (each) => ref.read(filesPlaceProvider(each)).file,
    );
    if (under != null) backTo(under);
  }

  /// The one of [line], the Files in one place, that [files] was opened from,
  /// past those under it that show the same file ([fileIn]); null for none.
  static FilesOf? _under(
    List<FilesOf> line,
    FilesOf files,
    String? Function(FilesOf files) fileIn,
  ) {
    for (var at = line.indexOf(files) - 1; at >= 0; at--) {
      if (fileIn(line[at]) != fileIn(files)) return line[at];
    }
    return null;
  }
}

/// By the [FilesOf] no link opened.
final filesOverProvider =
    NotifierProvider.family<FilesOver, List<FilesOf>, FilesOf>(FilesOver.new);

/// The Files that show where a [FilesOf] stands: those a link opened last in its
/// place, else its own.
final filesFrontProvider = Provider.family<FilesOf, FilesOf>(
  (ref, files) => ref.watch(filesOverProvider(files.first)).last,
);

/// The Files with the link that opened a [FilesOf], which Back returns to, past
/// those under it that show the same file, as a pick in its tree can take it to
/// one; null for none.
final filesUnderProvider = Provider.autoDispose.family<FilesOf?, FilesOf>(
  (ref, files) => FilesOver._under(
    ref.watch(filesOverProvider(files.first)),
    files,
    (each) => ref.watch(filesPlaceProvider(each).select((place) => place.file)),
  ),
);

/// How many times a file was opened in each Files, by its row, Find, a
/// thread's lines or a link, the one open again included: its tree, shown
/// in the code's place, folds as each does (L623).
class FilesOpens extends Notifier<int> {
  @override
  int build() => 0;

  void opened() => state++;
}

final filesOpensProvider = NotifierProvider.family<FilesOpens, int, FilesOf>(
  (_) => FilesOpens(),
);

/// Project [ProjectId]'s repository's worktrees, its main one first, read
/// as Files shows.
final filesWorktreesProvider = FutureProvider.autoDispose
    .family<List<FilesWorktree>, ProjectId>(
      (ref, project) => ref.watch(backendProvider).filesWorktrees(project),
      retry: (_, _) => null,
    );

/// The worktree [place] reads of [worktrees]: the one picked while it's
/// still there, else the one [chat] works in, for a chat's Code door
/// (A156), else the main one, else the first.
FilesWorktree? shownWorktreeOf(
  List<FilesWorktree> worktrees,
  FilesPlace place, {
  ChatId? chat,
}) =>
    worktrees.where((each) => each.path == place.worktree).firstOrNull ??
    (chat == null
        ? null
        : worktrees.where((each) => each.chats.contains(chat)).firstOrNull) ??
    worktrees.where((each) => each.main).firstOrNull ??
    worktrees.firstOrNull;

/// The worktree a Files reads ([FilesOf]), once its project's worktrees
/// are read: a chat's door's, the one the chat works in, as they come.
final filesWorktreeProvider = Provider.autoDispose
    .family<FilesWorktree?, FilesOf>((ref, files) {
      final listed = ref.watch(filesWorktreesProvider(files.project));
      final worktrees = listed.value;
      if (worktrees == null) return null;
      final place = ref.watch(filesPlaceProvider(files));
      // The one it names isn't there yet as they're listed again for it: none
      // is read in its place meanwhile (S794).
      if (listed.isLoading &&
          place.worktree != null &&
          !worktrees.any((each) => each.path == place.worktree)) {
        return null;
      }
      return shownWorktreeOf(
        worktrees,
        place,
        chat: place.worksIn ?? files.chat,
      );
    });

/// A project's worktree, whose tree Files holds whole.
typedef FilesTreeAt = ({ProjectId project, String worktree});

/// Everything a worktree holds, as Files' tree lists it (A129): each
/// folder's folders, then its files, each by its name, case aside, then by
/// case, as the server lists them; so that a folder opens with no call.
@immutable
class FilesTree {
  FilesTree(Iterable<FilesEntry> entries) : _paths = const {} {
    final under = <String, List<FilesEntry>>{};
    for (final entry in entries) {
      (under[parentOf(entry.path)] ??= []).add(entry);
    }
    _under.addAll(under.map(_listed));
  }

  /// The tree of the files at [paths], with each folder on their way, as
  /// a review's list builds it from the flat list the server sends (A149).
  /// A folder and a file can share a path there, as a review that replaces
  /// a file with a folder of its name, and each stands.
  ///
  /// Built over the tree it was [before], as a new head of a review brings
  /// files and takes some (A475), each folder that holds the same stays as
  /// it was; it's that tree itself while [paths] are its own.
  factory FilesTree.ofPaths(Iterable<String> paths, {FilesTree? before}) {
    final all = paths.toSet();
    final was = before?._paths ?? const <String>{};
    final come = all.difference(was);
    if (before != null && come.isEmpty && all.length == was.length) {
      return before;
    }
    return FilesTree._over(before, all, come: come, gone: was.difference(all));
  }

  FilesTree._over(
    FilesTree? before,
    this._paths, {
    required Set<String> come,
    required Set<String> gone,
  }) {
    if (before != null) _under.addAll(before._under);
    // What each folder that moved holds now, by its path and whether it's
    // a folder.
    final moved = <String, Map<(String, bool), FilesEntry>>{};
    Map<(String, bool), FilesEntry> inFolder(String folder) => moved[folder] ??=
        {for (final entry in under(folder)) (entry.path, entry.folder): entry};
    // One that empties a folder, or stands first in one, takes or brings the
    // folder with it.
    void take(String path, {required bool folder}) {
      final over = parentOf(path);
      final held = inFolder(over)..remove((path, folder));
      if (held.isEmpty && over.isNotEmpty) take(over, folder: true);
    }

    void bring(String path, {required bool folder}) {
      final over = parentOf(path);
      final held = inFolder(over);
      if (held.isEmpty && over.isNotEmpty) bring(over, folder: true);
      held[(path, folder)] = (
        name: over.isEmpty ? path : path.substring(over.length + 1),
        path: path,
        full: null,
        folder: folder,
      );
    }

    for (final path in gone) {
      take(path, folder: false);
    }
    for (final path in come) {
      bring(path, folder: false);
    }
    for (final MapEntry(key: folder, value: held) in moved.entries) {
      if (held.isEmpty) {
        _under.remove(folder);
      } else {
        _under[folder] = _listed(folder, [...held.values]).value;
      }
    }
  }

  /// The files it was built of, by their paths ([FilesTree.ofPaths]); none
  /// for a worktree's.
  final Set<String> _paths;

  final _under = <String, List<FilesEntry>>{};

  /// What [folder] holds, [entries], in the order it lists them.
  static MapEntry<String, List<FilesEntry>> _listed(
    String folder,
    List<FilesEntry> entries,
  ) => MapEntry(
    folder,
    List.unmodifiable(
      entries..sort((a, b) {
        if (a.folder != b.folder) return a.folder ? -1 : 1;
        final aside = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return aside != 0 ? aside : a.name.compareTo(b.name);
      }),
    ),
  );

  /// What [folder] holds, its top for the empty path; none for one it
  /// doesn't hold.
  List<FilesEntry> under(String folder) => _under[folder] ?? const [];

  /// Each file's path, in their paths' order, as `#` lists them (A175).
  late final List<String> filePaths = List.unmodifiable(
    [
      for (final entries in _under.values)
        for (final entry in entries)
          if (!entry.folder) entry.path,
    ]..sort(),
  );
}

/// What [FilesTreeAt] holds, whole, as the server keeps it, then again as a
/// file comes or goes.
final filesTreeProvider = StreamProvider.autoDispose
    .family<FilesTree, FilesTreeAt>(
      (ref, at) => ref
          .watch(backendProvider)
          .watchFilesTree(at.project, at.worktree)
          .map(FilesTree.new),
      retry: (_, _) => null,
    );

/// A file of a project's worktree, by its path from the worktree's top.
typedef FilesAt = FileIn;

/// A file of a worktree as Files shows it (A129): as it stands, its tokens
/// as its grammar reads them ([CodeGrammar]), and as its language's server
/// reads them once they come, which refine them.
///
/// A long file's text shows before its colours (A134): [coloured] once its
/// grammar has read it whole, on a thread of its own; meanwhile [colours]
/// holds those of the lines read as they came into view.
@immutable
class FilesShown {
  const FilesShown(
    this.file, {
    this.colours = const {},
    this.tokens = const {},
    this.symbols = const [],
    this.lacks = const {},
    this.coloured = true,
    this._notes,
  });

  final FilesFile file;

  /// Where each thread on its lines stands in its text ([FilesFile.notes]),
  /// as the latest read of that text has them.
  Map<ChatThreadId, FilesStanding>? get notes => _notes ?? file.notes;
  final Map<ChatThreadId, FilesStanding>? _notes;
  final CodeTokens colours;
  final CodeTokens tokens;

  /// The symbols it declares, as a tree, and the parts its language's
  /// server lacks (S198; A152).
  final List<CodeSymbol> symbols;
  final Set<CodePart> lacks;
  final bool coloured;

  /// It with its language's server's [code].
  FilesShown withCode(FilesCodeRead code) => FilesShown(
    file,
    colours: colours,
    tokens: code.tokens,
    symbols: code.symbols,
    lacks: code.lacks,
    coloured: coloured,
    notes: _notes,
  );

  /// It with its threads where a later read of the same text has them.
  FilesShown withNotes(Map<ChatThreadId, FilesStanding>? notes) => FilesShown(
    file,
    colours: colours,
    tokens: tokens,
    symbols: symbols,
    lacks: lacks,
    coloured: coloured,
    notes: notes,
  );

  /// It with its grammar's [colours], all of them once [coloured].
  FilesShown withColours(CodeTokens colours, {required bool coloured}) =>
      FilesShown(
        file,
        colours: colours,
        tokens: tokens,
        symbols: symbols,
        lacks: lacks,
        coloured: coloured,
        notes: _notes,
      );
}

/// The files Files read, the latest [most] of them, kept as long as the
/// window runs (A129): one you open again, or one a Ctrl+hover read ahead,
/// shows at once, as an editor's open files do, then is read again in case
/// it changed.
class FilesKept {
  /// How many it keeps.
  static const most = 32;

  /// Each by the order it was last asked for, the latest last.
  final _kept = <FilesAt, FilesShown>{};
  final _reading = <FilesAt, Future<FilesShown>>{};

  /// How many reads it began, and which of them each file's last was.
  int get began => _began;
  var _began = 0;
  final _lastBegan = <FilesAt, int>{};

  /// The text being coloured at each place, and its colours on their way.
  final _colouring = <FilesAt, (FilesFile, Future<FilesShown>)>{};

  /// [at] as it was last read; none for one not read yet, or let go.
  FilesShown? of(FilesAt at) {
    final had = _kept.remove(at);
    if (had != null) _kept[at] = had;
    return had;
  }

  /// Keeps [shown] for [at], letting the one asked for longest ago go once
  /// it holds more than [most].
  void keep(FilesAt at, FilesShown shown) {
    _kept.remove(at);
    _kept[at] = shown;
    while (_kept.length > most) {
      final gone = _kept.keys.first;
      _kept.remove(gone);
      if (!_reading.containsKey(gone)) _lastBegan.remove(gone);
    }
  }

  /// Reads [at] from [backend], coloured by its grammar, and keeps it: the
  /// one kept, with its tokens, while its text is the same, its threads where
  /// this read has them; one being read is read once. A text comes with its
  /// colours, a long one ([CodeGrammar.readsNow]) before them ([coloured]).
  Future<FilesShown> read(Backend backend, FilesAt at) {
    if (_reading[at] case final under?) return under;
    _lastBegan[at] = ++_began;
    return _reading[at] = _read(backend, at).whenComplete(() {
      _reading.remove(at);
    });
  }

  /// Whether the last read of [at], done or under way, began after [asked]
  /// reads had ([began]).
  bool readSince(FilesAt at, int asked) => (_lastBegan[at] ?? 0) > asked;

  /// The read of [at] under way; none while it isn't being read.
  Future<FilesShown>? reading(FilesAt at) => _reading[at];

  Future<FilesShown> _read(Backend backend, FilesAt at) async {
    final file = await backend.filesFile(at.project, at.worktree, at.path);
    final had = _kept[at];
    if (had != null && file.hash != null && had.file.hash == file.hash) {
      final now = mapEquals(had.notes, file.notes)
          ? had
          : had.withNotes(file.notes);
      keep(at, now);
      return now;
    }
    final text = file.text ?? '';
    final shown = text.length > CodeGrammar.readsNow
        ? FilesShown(file, coloured: false)
        : FilesShown(
            file,
            colours: await CodeGrammar.shared.readSoon(
              text,
              grammarOf(at.path),
            ),
          );
    keep(at, shown);
    return shown;
  }

  /// [shown], read before its colours, with all of them, as its grammar
  /// reads it on a thread of its own: kept once they come, with the
  /// tokens kept meanwhile, while it's the text kept. One coloured is
  /// coloured once; a newer text at the same place, read as the older is
  /// coloured, is coloured of its own.
  Future<FilesShown> coloured(FilesAt at, FilesShown shown) {
    if (_colouring[at] case (
      final file,
      final colours,
    ) when identical(file, shown.file)) {
      return colours;
    }
    late final Future<FilesShown> colours;
    colours = _colour(at, shown).whenComplete(() {
      if (_colouring[at]?.$2 == colours) _colouring.remove(at);
    });
    _colouring[at] = (shown.file, colours);
    return colours;
  }

  Future<FilesShown> _colour(FilesAt at, FilesShown shown) async {
    final colours = await CodeGrammar.shared.readSoon(
      shown.file.text ?? '',
      grammarOf(at.path),
    );
    final now = _kept[at];
    final whole = (now != null && identical(now.file, shown.file) ? now : shown)
        .withColours(colours, coloured: true);
    if (now != null && identical(now.file, shown.file)) keep(at, whole);
    return whole;
  }
}

/// The colours of lines [from] to [to] of [shown], the file at [path]:
/// those it has once it's coloured whole; else as its grammar reads them at
/// once, from [from], as it would were the file to start there (A134), as
/// the lines in view and a definition's lines are while all its colours
/// are on their way.
CodeTokens coloursOfLines(FilesShown shown, String path, int from, int to) {
  if (shown.coloured) {
    return {
      for (var line = from; line <= to; line++) line: ?shown.colours[line],
    };
  }
  final read = CodeGrammar.shared.read(
    shown.file.lines.sublist(from - 1, to).join('\n'),
    grammarOf(path),
  );
  return {
    for (final MapEntry(:key, :value) in read.entries) from + key - 1: value,
  };
}

/// The files Files read, for the window's life.
final filesKeptProvider = Provider<FilesKept>((_) => FilesKept());

/// The file at [FilesAt] as Files shows it: at once when it's kept, then
/// again if it changed; else once it's read and coloured, so that its
/// first frame has its colours; then with its language's server's tokens,
/// once they come. While it's shown it follows the file on disk, whatever
/// writes it (A625).
final filesShownProvider = AsyncNotifierProvider.autoDispose
    .family<FilesShowing, FilesShown, FilesAt>(
      FilesShowing.new,
      retry: (_, _) => null,
    );

/// What a read of a file again brought: the [file], and whether it's [another]
/// text than the one it showed.
typedef FilesAgain = ({FilesFile file, bool another});

/// Shows a file of a worktree, as [filesShownProvider].
class FilesShowing extends AsyncNotifier<FilesShown> {
  FilesShowing(this.at);

  final FilesAt at;

  @override
  FutureOr<FilesShown> build() {
    final backend = ref.watch(backendProvider);
    final kept = ref.read(filesKeptProvider);
    _viewed.clear();
    _askedFor.clear();
    _codeAsked.clear();
    ref.listen(_notesHere, (_, _) => _readForNew(backend, kept));
    final watch = backend
        .watchFile(at.project, at.worktree, at.path)
        // One that can't be watched, as in a worktree that went, stays as it
        // was read, which its read says why.
        .listen(
          (hash) => _written(backend, kept, hash),
          onError: (Object _) {},
        );
    ref.onDispose(watch.cancel);
    if (kept.of(at) case final had?) {
      unawaited(_colours(kept, had));
      unawaited(_again(backend, kept, had));
      return had;
    }
    return kept.read(backend, at).then((shown) {
      unawaited(_colours(kept, shown));
      unawaited(_tokens(backend, kept, shown));
      scheduleMicrotask(() async {
        if (!ref.mounted) return;
        await future;
        _readForNew(backend, kept);
      });
      return shown;
    });
  }

  /// The threads on the lines of its worktree's files.
  late final _notesHere = filesNotesProvider((
    project: at.project,
    worktree: at.worktree,
  ));

  /// The threads it was read again for, as they came since its last read.
  final _askedFor = <ChatThreadId>{};

  /// Reads the file again, once, for a thread on it that came since it was
  /// read: its lines are those of what the file reads by then, which may not
  /// be what it shows (A617).
  void _readForNew(Backend backend, FilesKept kept) {
    if (!ref.mounted) return;
    final shown = state.value;
    final notes = shown?.notes;
    if (shown == null || notes == null) return;
    final came = [
      for (final thread in ref.read(_notesHere).value ?? const <ChatThread>[])
        if (thread.lines?.path == at.path &&
            !notes.containsKey(thread.id) &&
            !_askedFor.contains(thread.id))
          thread.id,
    ];
    if (came.isEmpty) return;
    // One under way may have begun before it came.
    if (kept.reading(at) case final under?) {
      unawaited(
        under.then(
          (_) => scheduleMicrotask(() => _readForNew(backend, kept)),
          onError: (_) {},
        ),
      );
      return;
    }
    _askedFor.addAll(came);
    unawaited(_again(backend, kept, shown));
  }

  /// Which text the server told last that the file holds, by its hash.
  ({String? hash})? _told;
  var _follows = false;

  /// The file holds the text of [hash] now, whatever wrote it (A625): it's
  /// read again unless that's the one it was read with last.
  Future<void> _written(Backend backend, FilesKept kept, String? hash) async {
    _told = (hash: hash);
    if (_follows) return;
    _follows = true;
    try {
      // The read under way may bring it, or may have begun before it.
      await future;
      await kept.reading(at);
      while (ref.mounted) {
        final told = _told;
        final shown = state.value;
        if (shown == null) return;
        final read = kept.of(at) ?? shown;
        if (read.file.hash == told?.hash) {
          // Read ahead of it for something else, as a Ctrl+hover does.
          if (read.file.hash != shown.file.hash) _shows(kept, read);
          return;
        }
        // Its text alone: its code comes after it, however long that takes, as
        // the next text's does.
        await _again(backend, kept, shown);
        // What was written since is told too.
        if (identical(told, _told)) return;
      }
    } catch (_) {
      // It says why it couldn't be read, and reads it again as you ask.
    } finally {
      _follows = false;
    }
  }

  /// The read that says which line the one that [place] goes to is; null where
  /// that's the one of the text it shows, for both devices' code (A625).
  ///
  /// A line's number is the file's as you followed it, as its agent may have
  /// just written it: a text read since then has it, one from before is read
  /// again, once a read from before has ended. A thread's lines stand where
  /// the read that has the thread says (A617), which another brings if this
  /// one hasn't it.
  Future<FilesAgain?>? readFor(FilesPlace place) {
    final kept = ref.read(filesKeptProvider);
    final shown = state.value;
    if (shown == null) return null;
    if (place.focused case final thread?) {
      if (shown.notes?.containsKey(thread) ?? false) return null;
      return kept
              .reading(at)
              ?.then(
                (read) => _againAs(read, over: shown),
                onError: (_) => null,
              ) ??
          Future.value();
    }
    if (kept.readSince(at, place.asked) && kept.reading(at) == null) {
      final read = kept.of(at);
      // Another waits as you press on the code ([holds]).
      return read == null || read.file.hash == shown.file.hash
          ? null
          : Future.value(_againAs(read, over: shown));
    }
    return _readSince(kept, place.asked);
  }

  /// The file read once more than [asked] reads had begun, or by the one under
  /// way if that began since; null if it couldn't be read.
  Future<FilesAgain?> _readSince(FilesKept kept, int asked) async {
    final backend = ref.read(backendProvider);
    if (kept.reading(at) case final before? when !kept.readSince(at, asked)) {
      try {
        await before;
      } catch (_) {
        // The next says why.
      }
    }
    if (!ref.mounted) return null;
    final shown = state.value;
    if (shown == null) return null;
    final read = await _again(backend, kept, shown);
    return read == null ? null : _againAs(read, over: shown);
  }

  static FilesAgain _againAs(FilesShown read, {required FilesShown over}) =>
      (file: read.file, another: read.file.hash != over.file.hash);

  /// How many presses hold the text it shows ([holds]), and whether another
  /// was read meanwhile.
  var _holds = 0;
  var _waits = false;

  /// Shows the text it shows from now on, whatever is read, while you press on
  /// its code (A625): until as many [letsGo], as the last press ends.
  void holds() => _holds++;

  /// A press that [holds] its text ended: with the last, it shows the text it
  /// read meanwhile.
  void letsGo() {
    if (_holds == 0 || --_holds > 0 || !_waits) return;
    _waits = false;
    if (!ref.mounted) return;
    final kept = ref.read(filesKeptProvider);
    if (kept.of(at) case final read?) _shows(kept, read);
  }

  /// Shows [read], another text of the file, or the same one, its threads
  /// moved.
  void _shows(FilesKept kept, FilesShown read) {
    if (state.value case final now? when identical(now.file, read.file)) {
      // The colours read of it stay.
      state = AsyncData(
        read.withColours({
          ...now.colours,
          ...read.colours,
        }, coloured: now.coloured || read.coloured),
      );
      return;
    }
    if (_holds > 0) {
      _waits = true;
      return;
    }
    _viewed.clear();
    state = AsyncData(read);
    unawaited(_colours(kept, read));
  }

  /// The lines whose colours were read as they came into view, by their
  /// numbers, while its colours are on their way.
  final _viewed = <int>{};

  /// Lines [first] to [last], in view, coloured by its grammar at once,
  /// while all its colours are on their way (A134): read from [first], as
  /// its grammar would read them were the file to start there, until all
  /// of them come in their place.
  void colourLines(int first, int last) {
    final shown = state.value;
    if (shown == null || shown.coloured) return;
    final lines = shown.file.lines;
    final from = first.clamp(1, lines.length);
    final to = last.clamp(from, lines.length);
    if ([for (var n = from; n <= to; n++) n].every(_viewed.contains)) return;
    _viewed.addAll([for (var n = from; n <= to; n++) n]);
    state = AsyncData(
      shown.withColours({
        ...shown.colours,
        ...coloursOfLines(shown, at.path, from, to),
      }, coloured: false),
    );
  }

  /// Shows all of [shown]'s colours once its grammar has read it whole,
  /// while it shows the same text.
  Future<void> _colours(FilesKept kept, FilesShown shown) async {
    if (shown.coloured) return;
    final whole = await kept.coloured(at, shown);
    // Its view may have closed meanwhile, its colours kept for the next.
    if (!ref.mounted) return;
    final now = state.value;
    if (now == null || !identical(now.file, shown.file)) return;
    state = AsyncData(now.withColours(whole.colours, coloured: true));
  }

  /// Reads the file again, [had] showing meanwhile, and shows it if it
  /// changed: done once it's read, with it, or with none if it couldn't be. Its
  /// tokens are asked for then, and come of their own ([_tokens]).
  Future<FilesShown?> _again(
    Backend backend,
    FilesKept kept,
    FilesShown had,
  ) async {
    final FilesShown shown;
    try {
      shown = await kept.read(backend, at);
    } catch (_) {
      // What was read stands.
      if (ref.mounted) unawaited(_tokens(backend, kept, had));
      return null;
    }
    if (!ref.mounted) return null;
    if (!identical(shown, had)) _shows(kept, shown);
    unawaited(_tokens(backend, kept, shown));
    return shown;
  }

  /// The texts whose code is being asked for.
  final _codeAsked = Set<FilesFile>.identity();

  /// Asks for [shown]'s language's server's code, its tokens and its
  /// symbols (S198), if it has none yet, and shows it once it comes, while
  /// it still shows: that of a text another has taken the place of is
  /// dropped.
  Future<void> _tokens(
    Backend backend,
    FilesKept kept,
    FilesShown shown,
  ) async {
    final hash = shown.file.hash;
    if (hash == null || shown.file.language == null) return;
    if (shown.tokens.isNotEmpty || shown.symbols.isNotEmpty) return;
    if (!_codeAsked.add(shown.file)) return;
    final FilesCodeRead code;
    try {
      code = await backend.filesCode(at.project, at.worktree, at.path, hash);
    } catch (_) {
      // No tokens leaves its grammar's colours.
      return;
    } finally {
      _codeAsked.remove(shown.file);
    }
    if (code.tokens.isEmpty && code.symbols.isEmpty && code.lacks.isEmpty) {
      return;
    }
    // Onto what stands now, its colours having come meanwhile, for the
    // same text.
    final keptNow = kept.of(at);
    if (keptNow != null && identical(keptNow.file, shown.file)) {
      kept.keep(at, keptNow.withCode(code));
    }
    // Its view may have closed meanwhile, the code kept for the next.
    if (!ref.mounted) return;
    final now = state.value;
    if (now == null || !identical(now.file, shown.file)) return;
    state = AsyncData(now.withCode(code));
  }
}

/// The chat a note on the file at [FilesAt] goes to unless you name another
/// (S792; review.md, *Files reads the repository*): the one that last wrote
/// it, none for none. It's asked of its own, once the file is read and again
/// for each new text of it, and as that chat is archived or goes, as it takes
/// every chat's records, which a file's text never waits for (S148). An
/// answer lost on its way is asked for again once the server is back
/// ([sendOnce]), nobody known until then. A server that can't tell names the
/// one that last wrote in its worktree ([FilesWorktree.answers]), as it did.
final filesWriterProvider = FutureProvider.autoDispose.family<ChatId?, FilesAt>(
  (ref, at) async {
    final backend = ref.watch(backendProvider);
    await ref.watch(
      filesShownProvider(at).selectAsync((shown) => shown.file.hash),
    );
    final told = await sendOnce(
      backend.reach,
      () => backend.filesWriter(at.project, at.worktree, at.path),
    );
    if (!ref.mounted) return told?.chat;
    if (told != null) {
      ref.watch(drawnOf(told.chat, (chat) => chat.archived));
      return told.chat;
    }
    final worktrees = await ref.watch(
      filesWorktreesProvider(at.project).future,
    );
    return worktrees
        .where((each) => each.path == at.worktree)
        .firstOrNull
        ?.answers;
  },
  retry: (_, _) => null,
);

/// What Find looks for in a project's worktree.
typedef FilesWords = ({ProjectId project, String worktree, String words});

/// What Find finds for [FilesWords]: files by name, then lines by words.
final filesFoundProvider = FutureProvider.autoDispose
    .family<FilesFound, FilesWords>(
      (ref, at) => ref
          .watch(backendProvider)
          .filesFind(at.project, at.worktree, at.words),
      retry: (_, _) => null,
    );

/// Review [page]'s folder whose key is [folder] ([ReviewFolder.key]) at
/// [head], its commit, or what isn't committed over it, and what Find
/// looks for in its code there (S209): a new head is another find.
typedef ReviewWords = ({PageId page, String folder, String head, String words});

/// The files whose names hold [ReviewWords]' words in a review's code, a
/// chat's, a team's or a PR's alike.
final reviewNamesProvider = FutureProvider.autoDispose
    .family<FilesNamesFound, ReviewWords>(
      (ref, at) => ref
          .watch(backendProvider)
          .reviewFindNames(at.page, at.folder, at.words),
      retry: (_, _) => null,
    );

/// The lines that hold [ReviewWords]' words in a review's code, as
/// [reviewNamesProvider] finds its files.
final reviewLinesProvider = FutureProvider.autoDispose
    .family<FilesLinesFound, ReviewWords>(
      (ref, at) => ref
          .watch(backendProvider)
          .reviewFindLines(at.page, at.folder, at.words),
      retry: (_, _) => null,
    );

/// What the Find of a Files ([FilesOf]) looks for, while it shows.
final filesFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, FilesOf>((_) => FindText());

/// A project's worktree, whose files' notes Files' margin holds.
typedef FilesNotesAt = ({ProjectId project, String worktree});

/// The threads on lines of [FilesNotesAt]'s files, each chat's, in the order
/// they were started, as they change.
final filesNotesProvider = StreamProvider.autoDispose
    .family<List<ChatThread>, FilesNotesAt>(
      (ref, at) =>
          ref.watch(backendProvider).watchFilesNotes(at.project, at.worktree),
      retry: (_, _) => null,
    );

/// Your note [words] on lines [first] to [last] of the file at [path] of
/// [at]'s worktree, those you [noted] as you read them (A617), as
/// [Backend.filesNote] starts its thread, through the
/// app's one sender (A499), as a page's note goes: on its way under
/// [going], its card's own, until the file's notes hold its thread or the
/// server refuses it, an answer lost on the way sent again under its id,
/// which the server takes once (S629), over a restart too, with what its
/// [box] kept [beside] it as you sent it (A517). It goes to [chat], the one
/// you picked; with none, the server names who last wrote the file as it takes
/// it (S792), and [named], the one its card names by then, is for its drawing
/// alone, should it wait over a restart. Read as you send it, as its card can
/// go before it answers.
Future<ChatThread> noteOnFile(
  WidgetRef ref,
  FilesNotesAt at, {
  required Object going,
  required KeptBox box,
  required String? beside,
  required String path,
  required int first,
  required int last,
  required FilesNoted? noted,
  required String words,
  String? topic,
  ChatId? chat,
  ChatId? named,
  List<YourImage> images = const [],
  List<MessageChip> chips = const [],
}) {
  return ref
      .read(goingProvider.notifier)
      .send(
        going,
        ToFileLines(
          at.project,
          at.worktree,
          path: path,
          first: first,
          last: last,
          noted: noted,
          topic: topic,
          chat: chat,
          named: named,
        ),
        from: box,
        beside: beside,
        landed: (sendId, {made}) => filesNotesProvider(at).select(
          (notes) => notes.value
              ?.where(
                (thread) => thread.sendId == sendId || thread.id == made?.id,
              )
              .firstOrNull,
        ),
        words: words,
        images: images,
        chips: chips,
      );
}
