import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_client/page_kit.dart' show isMarkdownFile;

import '../backend/backend.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart' show ReviewPicture;
import 'files_state.dart' show FilesAt;
import 'page_life.dart' show PageVersion;
import 'page_pictures.dart';
import 'system_drops.dart' show fetched;

// What a Markdown page's versions say, and the pictures they show, for the app to
// draw the page itself (docs.md, *You type into the page*; A756): a chat's page's
// from its versions as the server keeps them, and a file of Files' from its
// worktree.

/// What a page's life reads the Markdown of its versions by, once it draws them
/// itself.
abstract interface class PageTexts {
  /// What version [view] says, in Markdown.
  Future<String> read(PageVersion view);

  /// The pictures it shows, as they stand beside it.
  PagePictures picturesOf(PageVersion view);

  /// The file that a link to [address] on it leads to, by its path in the version,
  /// where the version keeps it: null for one it doesn't, whose name is told.
  Future<String?> besideIt(PageVersion view, String address);
}

/// The Markdown file that the server draws as [file], a version's, whose name it
/// is but for the end that says it's drawn (S93); null for a page of any other
/// kind.
String? markdownDrawnAs(String file) {
  const drawn = '.html';
  if (!file.endsWith(drawn)) return isMarkdownFile(file) ? file : null;
  final own = file.substring(0, file.length - drawn.length);
  return isMarkdownFile(own) ? own : null;
}

/// Whether [path] is an `.mdx`'s, whose tags and values are its own.
bool isMdx(String path) => path.toLowerCase().endsWith('.mdx');

/// Where [address], written in the file at [from], leads among the files it stands
/// with, by its path there; null for one that leads out of them.
String? pathBeside(String from, String address) {
  try {
    final to = Uri(path: '/$from').resolve(address);
    if (to.hasScheme || to.hasAuthority) return null;
    return to.pathSegments.join('/');
  } on FormatException {
    return null;
  }
}

/// Those of a chat's page [id].
final class AgentPageTexts implements PageTexts {
  AgentPageTexts(this._backend, this.id);

  final _shown = PicturesShown();

  final Backend _backend;
  final PageId id;

  @override
  Future<String> read(PageVersion view) async => utf8.decode(
    await _backend.agentPageFile(
      id,
      view.version,
      markdownDrawnAs(view.file) ?? view.file,
    ),
    allowMalformed: true,
  );

  @override
  PagePictures picturesOf(PageVersion view) => picturesBeside(
    markdownDrawnAs(view.file) ?? view.file,
    at: '${view.version}',
    before: _shown,
    sizes: PictureSizes.of(_backend, of: id),
    read: (path) => _backend.agentPageFile(id, view.version, path),
  );

  @override
  Future<String?> besideIt(PageVersion view, String address) async {
    final path = pathBeside(view.file, address);
    if (path == null || path.isEmpty) return null;
    try {
      await _backend.agentPageFile(id, view.version, path);
      return path;
    } on Refused {
      return null;
    }
  }
}

/// Those of the Markdown file of Files' at [at], whose text [_textOf] a version
/// Files read.
final class FilesPageTexts implements PageTexts {
  FilesPageTexts(this._backend, this.at, this._textOf);

  final _shown = PicturesShown();

  final Backend _backend;
  final FilesAt at;
  final String? Function(int version) _textOf;

  @override
  Future<String> read(PageVersion view) async =>
      _textOf(view.version) ??
      (throw StateError('version ${view.version} of ${at.path} is gone'));

  @override
  PagePictures picturesOf(PageVersion view) => picturesBeside(
    at.path,
    at: '${view.version}',
    before: _shown,
    sizes: PictureSizes.of(_backend, of: (at.project, at.worktree)),
    read: (path) => _backend.filesPageFile(at.project, at.worktree, path),
  );

  /// Files opens those of its links itself (A731).
  @override
  Future<String?> besideIt(PageVersion view, String address) async => null;
}

/// The pictures of the page of the file at [from], as version [at] has them, each
/// [read] by its path among the files it stands with, or fetched from the web, as
/// a browser's page shows them; those the version [before] showed stand till then.
PagePictures picturesBeside(
  String from, {
  required String at,
  PicturesShown? before,
  PictureSizes? sizes,
  required Future<Uint8List> Function(String path) read,
}) => PagePictures(
  before: before,
  sizes: sizes,
  endOf: (_, _) => (from: from, at: at),
  ofWeb: true,
  ask: (end, address, {has}) async {
    ReviewPicture picture(String path, String blob, Uint8List? bytes) => (
      path: path,
      blob: blob,
      type: '',
      size: bytes?.length ?? 0,
      bytes: bytes,
    );
    final written = Uri.parse(address);
    // One that leaves out how it's fetched is fetched as its page is, which the app
    // serves over http.
    final url = written.hasAuthority && !written.hasScheme
        ? written.replace(scheme: 'http')
        : written;
    if (url.hasScheme) {
      // As it was when it came, for as long as this version shows.
      if (has == address) return picture(address, address, null);
      final bytes = url.data?.contentAsBytes() ?? await fetched(url);
      return bytes == null ? null : picture(address, address, bytes);
    }
    final path = pathBeside(end.from, address);
    if (path == null || path.isEmpty) return null;
    // A version's own never change under it.
    final blob = '${end.at}/$path';
    if (has == blob) return picture(path, blob, null);
    try {
      return picture(path, blob, await read(path));
    } on Refused {
      return null;
    }
  },
);
