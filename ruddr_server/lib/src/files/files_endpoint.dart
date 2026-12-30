import 'dart:typed_data';

import 'package:ruddr_client/page_kit.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// Files (S132; review.md, Round 3, Files): a project's repository read as
/// it stands, any worktree of it, for Code's Files. Each call names its
/// project, and its worktree by its full path, one of those [worktrees]
/// lists; a file by its path from the worktree's top. Errors are
/// [AgentException]s.
class FilesEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Project [projectId]'s repository's worktrees, its main one first: each
  /// with its branch, who works there, and whether the picker folds it, as
  /// Ruddr's own and a member's check.
  Future<List<FilesWorktree>> worktrees(Session session, int projectId) =>
      RuddrServices.files.worktrees(projectId);

  /// The whole tree of [worktree] (S148): every folder and file of it,
  /// those git tracks and those it doesn't ignore, as the server keeps
  /// them, first whole, then whole again after each change, as a file
  /// comes or goes.
  Stream<FilesTreeEvent> watchFilesTree(
    Session session,
    int projectId,
    String worktree,
  ) async* {
    yield* await RuddrServices.files.watchTree(projectId, worktree);
  }

  /// Which text the file at [path] of [worktree] holds, by its hash, while a
  /// screen has it open (A625): first as it stands, then again after each
  /// write that changed it, whatever wrote it. [file] reads it.
  Stream<FilesFileEvent> watchFile(
    Session session,
    int projectId,
    String worktree,
    String path,
  ) async* {
    yield* await RuddrServices.files.watchFile(projectId, worktree, path);
  }

  /// What [folder] of [worktree] holds, empty for its top: its folders,
  /// then its files, those git tracks and those it doesn't ignore.
  Future<List<FilesEntry>> tree(
    Session session,
    int projectId,
    String worktree,
    String folder,
  ) => RuddrServices.files.tree(projectId, worktree, folder);

  /// What folder [path] on this machine holds, for `#` with a path from
  /// `~/` or `/` (S230; shortcuts.md): its folders, then its files, every
  /// one, each path as [path] writes the folder. Your voice alone: an
  /// agent's process is refused (§20, Only the app speaks for you).
  Future<List<FilesEntry>> machineFolder(Session session, String path) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.files.machineFolder(path);
      });

  /// The file at [path] of [worktree] as it stands, at once: its text, its
  /// hash and its language; [tokens] gives its tokens (S148), and [code]
  /// its tokens and symbols (S198).
  Future<FilesFile> file(
    Session session,
    int projectId,
    String worktree,
    String path,
  ) => RuddrServices.files.file(projectId, worktree, path);

  /// The tokens of the file at [path] of [worktree] whose text has [hash]
  /// ([FilesFile.hash]), from its language's server, once it has them
  /// (S148); none for a hash that's no longer its text's.
  Future<List<ReviewToken>> tokens(
    Session session,
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => RuddrServices.files.tokens(projectId, worktree, path, hash);

  /// The code of the file at [path] of [worktree] whose text has [hash]
  /// ([FilesFile.hash]), from its language's server, once it has it
  /// (S198): its tokens, its symbols, as a tree, and the parts its server
  /// lacks; none for a hash that's no longer its text's.
  Future<FilesCode?> code(
    Session session,
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => RuddrServices.files.code(projectId, worktree, path, hash);

  /// The places of the symbol at [start] of line [line], from 1, of the
  /// file at [path] of [worktree] (S198): in that file, each with how it's
  /// used there, read or written, as its language's server marks them.
  Future<List<ReviewSymbolPlace>> places(
    Session session,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => RuddrServices.files.places(projectId, worktree, path, line, start);

  /// Go to: the symbols of [worktree] whose names match [words], the
  /// closest first (S198), as the language servers running for it find
  /// them: none started for it.
  Future<List<ReviewFoundSymbol>> symbolsNamed(
    Session session,
    int projectId,
    String worktree,
    String words,
  ) => RuddrServices.files.symbolsNamed(projectId, worktree, words);

  /// The blame of the file at [path] of [worktree] whose text has [hash]
  /// (S199), as its text stands: each line's commit, who wrote it, when,
  /// and its subject, a line Ruddr's team landed naming its units, and
  /// one not committed yet as such; null for a hash that's no longer its
  /// text's. No lines for a file outside git, as one git doesn't track.
  Future<ReviewBlame?> blame(
    Session session,
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => RuddrServices.files.blame(projectId, worktree, path, hash);

  /// What the language server says of what's at [start] of line [line],
  /// from 1, of the file at [path] of [worktree], as Markdown; null for
  /// nothing.
  Future<String?> hover(
    Session session,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => RuddrServices.files.hover(projectId, worktree, path, line, start);

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// of [worktree] is defined, as its language's server says: F12.
  Future<List<ReviewPlace>> definition(
    Session session,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => RuddrServices.files.definition(projectId, worktree, path, line, start);

  /// Where what's declared at [start] of line [line], from 1, of the file
  /// at [path] of [worktree] is used, its declaration left out (S162).
  Future<List<ReviewPlace>> usages(
    Session session,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => RuddrServices.files.usages(projectId, worktree, path, line, start);

  /// Where the class or the method at [start] of line [line], from 1, of
  /// the file at [path] of [worktree] is implemented (S162).
  Future<List<ReviewPlace>> implementations(
    Session session,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => RuddrServices.files.implementations(
    projectId,
    worktree,
    path,
    line,
    start,
  );

  /// The files that words of [texts] name, the texts of chat [chatId] the
  /// app draws (S741): a message's, a thread's, a page's notes, a decision's.
  /// Each names its words that may be a file's, its code marks' and its
  /// links' addresses, as its Markdown has them, and when it was written.
  /// Answered as the files stand now, for those that name one alone, each
  /// with its project, its worktree and its path, as [file] takes them, and
  /// the lines its words give. At most 40 texts, and 200 words of each: more
  /// is refused.
  Future<List<NamedFile>> named(
    Session session,
    int chatId,
    List<NamedText> texts,
  ) => RuddrServices.files.named(chatId, texts);

  /// Find: the files of [worktree] whose names hold [words].
  Future<FilesNames> findByName(
    Session session,
    int projectId,
    String worktree,
    String words,
  ) => RuddrServices.files.findByName(projectId, worktree, words);

  /// Find: the lines of [worktree]'s files that hold [words].
  Future<FilesMatches> findWords(
    Session session,
    int projectId,
    String worktree,
    String words,
  ) => RuddrServices.files.findWords(projectId, worktree, words);

  /// Find in a review (S209): the files of review [pageId]'s folder whose
  /// key is [folder] whose names hold [words], in its code at its head, a
  /// PR's too.
  Future<FilesNames> findByNameInReview(
    Session session,
    int pageId,
    String folder,
    String words,
  ) => RuddrServices.files.findByNameInReview(pageId, folder, words);

  /// Find in a review (S209): the lines of review [pageId]'s folder whose
  /// key is [folder] that hold [words], in its code at its head, a PR's
  /// too.
  Future<FilesMatches> findWordsInReview(
    Session session,
    int pageId,
    String folder,
    String words,
  ) => RuddrServices.files.findWordsInReview(pageId, folder, words);

  /// The chat a [note] on the file at [path] of [worktree] goes to unless
  /// you name another (S792): the one whose agent last wrote that file, none
  /// archived or deleted; null for none, so you name one.
  Future<int?> writer(
    Session session,
    int projectId,
    String worktree,
    String path,
  ) => RuddrServices.files.writer(projectId, worktree, path);

  /// Your note [text] on lines [first] to [last], from 1, of the file at
  /// [path] of [worktree], with its [images] as a message takes them: a
  /// thread of chat [chatId], else of the chat whose agent last wrote that
  /// file ([writer]), titled [topic], else by your first words. Returns the
  /// thread. An agent's process is refused (§20, Only the app speaks for
  /// you). With the app's [sendId] for it, it starts its
  /// thread once, as `threads.start` does (S629).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  /// With what you [noted], those lines as you read them, it goes on them
  /// wherever they stand by now (A617); with none, as from an app before
  /// it, on the lines of those numbers.
  Future<ChatThread> note(
    Session session,
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<ChatImage>? images,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
    FilesNoted? noted,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.files.note(
        projectId,
        worktree,
        path,
        first,
        last,
        text,
        topic: topic,
        chatId: chatId,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
        noted: noted,
      ),
    );
  });

  /// Saves your [changes] to the Markdown file at [path] of [worktree],
  /// made on [opened], its text as you opened it (S408; docs.md, A
  /// Markdown file in Files): it's written in that folder, a change whose
  /// lines its agent changed since left out, and the chat working there is
  /// told. Returns the changes that saved and those that didn't. An agent's
  /// process is refused (§20, Only the app speaks for you).
  Future<MarkdownSaved> save(
    Session session,
    int projectId,
    String worktree,
    String path,
    String opened,
    List<MarkdownChange> changes,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.files.save(
      projectId,
      worktree,
      path,
      opened,
      changes,
    );
  });

  /// The page the server draws of the Markdown file at [path] of
  /// [worktree] as it stands (S433; docs.md, A Markdown file in Files), as
  /// a page's version draws its file: its HTML, its letters as `pages.kit`
  /// has them, by whether the app [hasLetters] of its own (A633). A file
  /// that isn't Markdown is refused, as [save] refuses it.
  Future<String> page(
    Session session,
    int projectId,
    String worktree,
    String path, {
    bool? hasLetters,
  }) async {
    final drawn = await RuddrServices.files.page(projectId, worktree, path);
    return hasLetters ?? false
        ? drawn
        : withGooglesLetters(drawn, isPage: true);
  }

  /// The bytes of the file at [path] of [worktree], which a page [page]
  /// draws loads by a relative address, as an image beside it (S433), as
  /// `pages.file` gives a page's version's; its type is its
  /// path's. A path out of [worktree], through `..` or a link, is refused.
  Future<ByteData> pageFile(
    Session session,
    int projectId,
    String worktree,
    String path,
  ) => RuddrServices.files.pageFile(projectId, worktree, path);

  /// The part from byte [first] to byte [last] of the file [pageFile]
  /// gives, as `pages.filePart` gives a page's version's (L557).
  Future<PageFilePart> pageFilePart(
    Session session,
    int projectId,
    String worktree,
    String path,
    int? first,
    int? last,
  ) => RuddrServices.files.pageFilePart(projectId, worktree, path, (
    first: first,
    last: last,
  ));

  /// The threads on lines of [worktree]'s files, each chat's, for Files'
  /// margin: a snapshot, then each change to one, a new one included.
  Stream<ThreadEvent> notes(
    Session session,
    int projectId,
    String worktree,
  ) async* {
    yield* await RuddrServices.files.notes(projectId, worktree);
  }
}
