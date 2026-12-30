import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:ruddr_client/markdown_file.dart';

import '../backend/device_pictures.dart';
import '../model/page_change.dart';
import '../model/picture.dart';
import '../model/picture_size.dart';
import '../model/review.dart';
import 'page_row.dart';

// The pictures of a review's Markdown pages (A706; review.md, *A Markdown file
// reads as its page*): one alone in its paragraph is drawn, as the repository has
// it at the end it's from, the old over the new where it changed. One the web
// has stands as its address, and nothing is fetched, but where you read a page of
// your own, which shows it (A756); one that can't be drawn, as an SVG, one too
// large or one that isn't there, says its name.

/// Where a page's words at one end are read: its file, by its path there, and
/// that commit.
typedef PageEnd = ({String from, String at});

/// Reads the picture at [address] of the page at [end], without its bytes where
/// its blob is [has] ([Backend.reviewPicture]).
typedef PictureAsk =
    Future<ReviewPicture?> Function(PageEnd end, String address, {String? has});

/// One of the pictures a block draws, or what stands for it.
final class PageFrame {
  const PageFrame({
    required this.side,
    required this.picture,
    this.blob,
    this.size,
    this.waits = false,
    this.changed = false,
  });

  final CodeSide side;
  final MarkdownPicture picture;

  /// What it is, and how large, once it came: what draws it is asked for by the
  /// blob ([PagePictures.bytesOf]). No size for one that can't be drawn, which
  /// says its name ([MarkdownPicture.words]), nor while it [waits], its place
  /// empty.
  final String? blob;
  final Size? size;
  final bool waits;

  /// Whether it went or came where its block stays, the old over the new.
  final bool changed;
}

/// The pictures of a review's pages, for as long as its place is open: asked for
/// as their blocks are drawn ([wants]), both ends of one before it says that
/// either came, so that it changes once. It keeps what each is and how large,
/// so that its row stands as tall wherever you read; the bytes, of those shown
/// last alone, as many as a device holds in memory ([DevicePictures]), and asks
/// for those of another again as it's back in sight.
class PagePictures extends ChangeNotifier {
  PagePictures({
    required this._ask,
    required this._endOf,
    this._follows = false,
    this._ofWeb = false,
  });

  final PictureAsk _ask;

  /// The end [row]'s words are read at, at a side; null for one with none, as
  /// before a repository's first commit.
  final PageEnd? Function(PageRowDrawn row, CodeSide side) _endOf;

  /// Whether its files are read at whatever commit is their newest, as Code's
  /// are: a block's pictures stand while those of a commit since are on their
  /// way. History's are each commit's own.
  final bool _follows;

  /// Whether it asks for those the web has too, and those written whole in their
  /// address: not on a review's page, whose words are anybody's.
  final bool _ofWeb;

  /// The bytes of those shown last, by their blobs, in memory alone: a
  /// repository's picture rests on no disk but the server's.
  final _near = DevicePictures();

  final _held = <_Block, _Pictures>{};

  /// What each block's pictures were last, at whatever commit, and the newest
  /// they were asked for at, whose answer alone takes their place, however late
  /// one before it comes ([_follows]).
  final _last = <Object, _Pictures>{};
  final _newest = <Object, _Block>{};

  /// Those on their way; those that couldn't be read, all or in part, until
  /// they are; and how many times each is drawn now ([wants]).
  final _asked = <_Block>{};
  final _failed = <_Block>{};
  final _drawn = <_Block, int>{};

  /// The blobs whose bytes draw nothing ([cannotDraw]).
  final _broken = <String>{};
  var _gone = false;

  _Pictures? _heldIn(_Block block) => _held[block] ?? _last[block.place];

  /// What [row]'s pictures are drawn from, equal until it changes: what its
  /// height is worked out from too. Null for a block of words.
  Object? drawnFrom(PageRowDrawn row) => switch (_blockOf(row)) {
    final block? => (block, _heldIn(block)),
    null => null,
  };

  /// The bytes of the picture [blob]; null for one let go of since, which
  /// [wants] asks for again.
  Uint8List? bytesOf(String blob) => switch (_near.read(blob)) {
    final Picture picture => picture.bytes,
    _ => null,
  };

  /// Whether it has all of [picture] that there is to draw.
  bool _has(_Picture? picture) =>
      picture?.size == null || bytesOf(picture!.blob) != null;

  /// What [wants] asks for of [row]: the same however they come.
  Object? asksFor(PageRowDrawn row) => _blockOf(row);

  /// Asks for [row]'s pictures as it comes to be drawn, unless it has them or
  /// they're on their way, and tells whoever listens once they came. What it
  /// answers says that the row is drawn no more.
  ///
  /// Those that can't be read are asked for again as the row is next drawn, or
  /// the server is back ([readAgain]), never by themselves: the call has its own
  /// way of trying again.
  void Function()? wants(PageRowDrawn row) {
    final block = _blockOf(row);
    if (block == null) return null;
    if (_follows) _newest[block.place] = block;
    _drawn.update(block, (rows) => rows + 1, ifAbsent: () => 1);
    final held = _held[block];
    final has =
        held != null &&
        !_failed.contains(block) &&
        _has(held.head) &&
        _has(held.base);
    if (!has) _asks(block);
    return () {
      final rows = _drawn[block]! - 1;
      rows == 0 ? _drawn.remove(block) : _drawn[block] = rows;
    };
  }

  void _asks(_Block block) {
    if (_asked.add(block)) unawaited(_read(block));
  }

  /// The server is reached again: what's drawn and couldn't be read is asked for
  /// once more.
  void readAgain() => _failed.where(_drawn.containsKey).forEach(_asks);

  Future<void> _read(_Block block) async {
    final held = _held[block];
    final last = _heldIn(block);
    Future<_Picture?> read(PageEnd? end, String? address, _Picture? had) async {
      if (_gone || end == null || address == null || !_isAsked(address)) {
        return null;
      }
      final has = had != null && _has(had) ? had.blob : null;
      final read = await _ask(end, address, has: has);
      if (read == null || read.blob == has) return read == null ? null : had;
      final bytes = read.bytes;
      final size = bytes == null || _broken.contains(read.blob)
          ? null
          : imageSizeOf(bytes);
      if (bytes != null && size != null) {
        _near.keep(read.blob, (bytes: bytes, whole: size));
      }
      return _Picture(read.blob, size);
    }

    // One that can't be read stays as it was, or says its name, as one that isn't
    // there.
    var failed = false;
    Future<_Picture?> readOr(
      _Picture? was,
      Future<_Picture?> Function() reads,
    ) async {
      try {
        return await reads();
      } on Object {
        failed = true;
        return was;
      }
    }

    final head = await readOr(
      last?.head,
      () => read(block.headAt, block.head, last?.head),
    );
    final base = await readOr(
      last?.base,
      () => read(block.baseAt, block.base, last?.base ?? head),
    );
    _asked.remove(block);
    _failed.remove(block);
    if (_gone || _follows && _newest[block.place] != block) return;
    if (failed) _failed.add(block);
    // Nothing to draw anew.
    if (held != null &&
        identical(head, held.head) &&
        identical(base, held.base)) {
      return;
    }
    final pictures = _Pictures(head: head, base: base);
    if (_follows) {
      _held.removeWhere((each, _) => each.place == block.place);
      _last[block.place] = pictures;
    }
    _held[block] = pictures;
    notifyListeners();
  }

  /// The bytes of the picture [blob] say how large it is, and draw nothing, as a
  /// file cut short: its name stands for it from now on.
  void cannotDraw(String blob) {
    if (_gone || !_broken.add(blob)) return;
    _Pictures without(_Pictures pictures) => pictures.without(blob);
    _held.updateAll((_, pictures) => without(pictures));
    _last.updateAll((_, pictures) => without(pictures));
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _near.forget();
    super.dispose();
  }

  /// What [row]'s block draws in place of its words, down it: a picture alone in
  /// its paragraph, or, as its [diff], the one that was there over it. Null for
  /// any other block, and for one that draws no picture, whose words say its
  /// name; and as the diff of one that shows the same picture as it did, whose
  /// words say what changed.
  List<PageFrame>? framesOf(PageRowDrawn row, {required bool diff}) {
    final part = row.part;
    final block = _blockOf(row);
    if (block == null) return null;
    // One that's a picture at an end is one, or isn't there, at the other
    // ([PageChange]).
    final now = _pictureIn(part.now);
    final was = _pictureIn(part.was);
    final held = _heldIn(block);
    PageFrame frame(
      CodeSide side,
      MarkdownPicture picture, {
      bool changed = false,
    }) {
      final its = side == CodeSide.head ? held?.head : held?.base;
      return PageFrame(
        side: side,
        picture: picture,
        blob: its?.blob,
        size: its?.size,
        waits: held == null && _isAsked(picture.address),
        changed: changed,
      );
    }

    final frames = switch ((was, now)) {
      (null, null) => const <PageFrame>[],
      (final was?, null) => [frame(CodeSide.base, was)],
      (final was?, final now?) when diff =>
        held != null && held.same
            ? const <PageFrame>[]
            : [
                frame(CodeSide.base, was, changed: true),
                frame(CodeSide.head, now, changed: true),
              ],
      // One that says the same at both ends, and shows another picture.
      (null, final now?)
          when part.stands == PageStands.same &&
              held?.base != null &&
              !held!.same =>
        [
          frame(CodeSide.base, now, changed: true),
          frame(CodeSide.head, now, changed: true),
        ],
      (_, final now?) => [frame(CodeSide.head, now)],
    };
    return frames.any((frame) => frame.waits || frame.size != null)
        ? frames
        : null;
  }

  /// The block [row] is, by its pictures' addresses at each end and where they're
  /// read; null for one of words, and for one whose pictures aren't asked for.
  _Block? _blockOf(PageRowDrawn row) {
    final part = row.part;
    final now = _pictureIn(part.now)?.address;
    // One that stands says the same at the base ([PagePart.stoodOn]).
    final was = part.stands == PageStands.same
        ? now
        : _pictureIn(part.was)?.address;
    if (![now, was].nonNulls.any(_isAsked)) return null;
    return (
      head: now,
      base: was,
      headAt: now == null ? null : _endOf(row, CodeSide.head),
      baseAt: was == null ? null : _endOf(row, CodeSide.base),
    );
  }

  static MarkdownPicture? _pictureIn(PageBlock? block) =>
      switch (block?.block) {
        MarkdownParagraph(:final picture) => picture,
        _ => null,
      };

  /// Whether the picture at [address] is asked for: none the web has, nor one
  /// written whole in its address, but where it shows those ([_ofWeb]); and no
  /// SVG, which the app doesn't draw.
  bool _isAsked(String address) =>
      address.trim().isNotEmpty &&
      switch (Uri.tryParse(address)) {
        // One of the web's that leaves out how it's fetched, as `//site/pier.png`.
        Uri(scheme: '', hasAuthority: true) => _ofWeb,
        Uri(scheme: '') => true,
        final at => switch (at?.scheme) {
          'http' || 'https' || 'data' => _ofWeb,
          _ => false,
        },
      } &&
      !address.split(RegExp('[?#]')).first.toLowerCase().endsWith('.svg');
}

/// A picture at one end, by its blob, and how large; no size for one too large,
/// or that the app doesn't draw.
final class _Picture {
  const _Picture(this.blob, this.size);

  final String blob;
  final Size? size;
}

/// What a block's pictures are, null for one that isn't there.
final class _Pictures {
  const _Pictures({required this.head, required this.base});

  final _Picture? head;
  final _Picture? base;

  /// Whether both ends show one picture.
  bool get same => base != null && base!.blob == head?.blob;

  /// These, the one of [blob] not drawn; themselves where neither is it.
  _Pictures without(String blob) {
    if (head?.blob != blob && base?.blob != blob) return this;
    _Picture? its(_Picture? picture) =>
        picture?.blob == blob ? _Picture(blob, null) : picture;
    return _Pictures(head: its(head), base: its(base));
  }
}

typedef _Block = ({
  String? head,
  String? base,
  PageEnd? headAt,
  PageEnd? baseAt,
});

extension on _Block {
  /// It at whatever commit.
  Object get place => (head, base, headAt?.from, baseAt?.from);
}
