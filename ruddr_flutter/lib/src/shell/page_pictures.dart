import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart'
    show ChangeNotifier, immutable, listEquals;
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/pictures.dart' show isSvg;

import '../backend/device_pictures.dart';
import '../model/page_change.dart';
import '../model/picture.dart';
import '../model/picture_size.dart';
import '../model/review.dart';
import '../widgets/svg_picture.dart';
import 'page_row.dart';
import 'page_texts.dart' show pathBeside;

// The pictures of a review's Markdown pages (A706; review.md, *A Markdown file
// reads as its page*): one alone in its paragraph is drawn, as the repository has
// it at the end it's from, the old over the new where it changed; and one among
// words stands in their line (A764). One the web has stands as its address, and
// nothing is fetched, but where you read a page of your own, which shows it
// (A756); one that can't be drawn, as one too large or one that isn't there, says
// its name.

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
    this.isSvg = false,
    this.room,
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

  /// Whether it's drawn from an SVG's shapes, at any size.
  final bool isSvg;

  /// The room it has while it [waits], as large as it came last ([PictureSizes]);
  /// null for one that hasn't come before.
  final Size? room;
}

/// What pictures a page showed last, by their addresses, for its next version to
/// show at once where it shows them too, until its own have come: so that nothing
/// under one moves as a page is written on.
class PicturesShown {
  final _near = DevicePictures();
  final _last = <String, _Picture>{};
}

/// How large each picture came last, by its whole address, for as long as the app
/// runs: so that a page that shows one again has its room from its first frame, and
/// what's round it wraps anew once alone, as it first comes (A764).
final class PictureSizes {
  PictureSizes() : _of = null, _came = {};

  /// Those that [backend] serves to the pages [of] one place, as a project's worktree
  /// or a chat's page, whose files are its own; the web's are every page's.
  PictureSizes.of(Object backend, {required this._of})
    : _came = _all[backend] ??= {};
  static final _all = Expando<Map<Object, Size>>('how large its pictures came');

  final Object? _of;
  final Map<Object, Size> _came;
  static const _kept = 400;

  /// How large the picture at [address] of a page at [end] came; null for one that
  /// hasn't.
  Size? at(PageEnd? end, String? address) => switch (_whereIs(end, address)) {
    final its? => _came[its],
    null => null,
  };

  void came(PageEnd? end, String? address, Size? size) {
    final its = _whereIs(end, address);
    if (its == null || size == null) return;
    _came.remove(its);
    if (_came.length >= _kept) _came.remove(_came.keys.first);
    _came[its] = size;
  }

  /// Its whole address, whichever page writes it, and however: the web's, or its
  /// place and its path there, at whatever commit; null for one written whole in its
  /// address, and for one that leads out of its place.
  Object? _whereIs(PageEnd? end, String? address) {
    if (address == null || end == null) return null;
    final at = Uri.tryParse(address);
    if (at == null || at.isScheme('data')) return null;
    if (at.hasAuthority) return address;
    return switch (pathBeside(end.from, address)) {
      final path? => (_of, path),
      null => null,
    };
  }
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
    this._before,
    PictureSizes? sizes,
  }) : _sizes = sizes ?? PictureSizes();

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

  /// What the page's version before this one showed; none for one with none.
  final PicturesShown? _before;

  final PictureSizes _sizes;

  /// The bytes of those shown last, by their blobs, in memory alone: a
  /// repository's picture rests on no disk but the server's.
  late final _near = _before?._near ?? DevicePictures();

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

  _Pictures? _heldIn(_Block block) =>
      _held[block] ?? _last[block.place] ?? _shownBefore(block);

  /// What the page's version before showed where [block] does; null for none.
  _Pictures? _shownBefore(_Block block) => switch (_before?._last[block.head]) {
    final head? => _last[block.place] = _Pictures(head: head, base: null),
    null => null,
  };

  /// What [block]'s row is laid out by, equal until that changes: its pictures, or
  /// the room they have till they come.
  Object _laidBy(_Block block) => (
    block,
    _heldIn(block) ??
        (_roomOf(block, CodeSide.head), _roomOf(block, CodeSide.base)),
  );

  /// How large the picture [block] has at [side] came last; null for none that did.
  Size? _roomOf(_Block block, CodeSide side) => switch (side) {
    CodeSide.head => _sizes.at(block.headAt, block.head),
    CodeSide.base => _sizes.at(block.baseAt, block.base),
  };

  /// What [row]'s pictures are drawn from, equal until it changes: what its
  /// height is worked out from too, and, for a table's, its columns, by every row's.
  /// Null for a block of words alone.
  Object? drawnFrom(PageRowDrawn row) => switch (_tableOf(row)) {
    final table? => _Each([
      for (final part in table)
        for (final block in _amongPart(row, part)) _laidBy(block),
    ]),
    null => _drawnFrom(row),
  };

  /// The rows of the table [row] is of that have pictures; null for any other
  /// block, and for a table with none.
  static List<PagePart>? _tableOf(PageRowDrawn row) {
    if (row.part.block.block is! MarkdownRow) return null;
    final parts = row.cardParts;
    final pictured = _pictured[parts] ??= [
      for (final part in parts)
        if (_addressesIn(part.now).isNotEmpty ||
            _addressesIn(part.was).isNotEmpty)
          part,
    ];
    return pictured.isEmpty ? null : pictured;
  }

  static final _pictured = Expando<List<PagePart>>(
    "a table's rows of pictures",
  );

  Object? _drawnFrom(PageRowDrawn row) => switch (_blocksOf(row)) {
    [] => null,
    [final block] => _laidBy(block),
    final blocks => _Each([for (final block in blocks) _laidBy(block)]),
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
  Object? asksFor(PageRowDrawn row) => switch (_blocksOf(row)) {
    [] => null,
    [final block] => block,
    final blocks => _Each(blocks),
  };

  /// Asks for [row]'s pictures as it comes to be drawn, unless it has them or
  /// they're on their way, and tells whoever listens once they came. What it
  /// answers says that the row is drawn no more.
  ///
  /// Those that can't be read are asked for again as the row is next drawn, or
  /// the server is back ([readAgain]), never by themselves: the call has its own
  /// way of trying again.
  void Function()? wants(PageRowDrawn row) {
    final leaves = [for (final block in _blocksOf(row)) _wants(block)];
    if (leaves.isEmpty) return null;
    return () {
      for (final leave in leaves) {
        leave();
      }
    };
  }

  void Function() _wants(_Block block) {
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
      if (bytes == null || _broken.contains(read.blob)) {
        return _Picture(read.blob, null);
      }
      var size = imageSizeOf(bytes);
      final shaped = size == null && isSvg(bytes);
      if (shaped) size = await svgSizeOf(bytes);
      if (size != null) _near.keep(read.blob, (bytes: bytes, whole: size));
      return _Picture(read.blob, size, isSvg: shaped);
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
    _sizes
      ..came(block.baseAt, block.base, base?.size)
      ..came(block.headAt, block.head, head?.size);
    if (_follows) {
      _held.removeWhere((each, _) => each.place == block.place);
      _last[block.place] = pictures;
    }
    _held[block] = pictures;
    if ((_before, block.head) case (final before?, final address?)) {
      switch (head) {
        case final head?:
          before._last[address] = head;
        case null:
          before._last.remove(address);
      }
    }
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
    if (_before == null) _near.forget();
    super.dispose();
  }

  /// What [row]'s block draws in place of its words, down it: a picture alone in
  /// its paragraph, or, as its [diff], the one that was there over it. Null for
  /// any other block, and for one that draws no picture, whose words say its
  /// name; and as the diff of one that shows the same picture as it did, whose
  /// words say what changed.
  List<PageFrame>? framesOf(PageRowDrawn row, {required bool diff}) {
    final part = row.part;
    final block = _aloneIn(row);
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
        isSvg: its?.isSvg ?? false,
        room: held == null ? _roomOf(block, side) : null,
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

  /// The picture [picture] that stands among [row]'s words, as they have it at
  /// [side]; null for one whose name stands for it, as for one alone in its paragraph
  /// that [framesOf] doesn't draw: its words say its name, or what changed of it. One
  /// that [changed] went or came where its words stay.
  PageFrame? amongOf(
    PageRowDrawn row,
    CodeSide side,
    MarkdownPicture picture, {
    bool changed = false,
  }) {
    if (!_isAsked(picture.address) || _aloneIn(row) != null) return null;
    final block = _amongIn(row, side, picture.address);
    final held = _heldIn(block);
    final its = side == CodeSide.head ? held?.head : held?.base;
    if (held != null && its?.size == null) return null;
    return PageFrame(
      side: side,
      picture: picture,
      blob: its?.blob,
      size: its?.size,
      waits: held == null,
      changed: changed,
      isSvg: its?.isSvg ?? false,
      room: held == null ? _roomOf(block, side) : null,
    );
  }

  _Block _amongIn(PageRowDrawn row, CodeSide side, String address) =>
      side == CodeSide.head
      ? (
          head: address,
          base: null,
          headAt: _endOf(row, CodeSide.head),
          baseAt: null,
        )
      : (
          head: null,
          base: address,
          headAt: null,
          baseAt: _endOf(row, CodeSide.base),
        );

  /// What [row] shows pictures of, each asked for by itself: the one it is alone,
  /// at both its ends, or those among its words; none for words alone.
  List<_Block> _blocksOf(PageRowDrawn row) {
    if (_aloneIn(row) case final alone?) return [alone];
    return _amongPart(row, row.part);
  }

  /// Those among the words of [part], of [row]'s file.
  List<_Block> _amongPart(PageRowDrawn row, PagePart part) {
    final now = _addressesIn(part.now);
    final was = part.stands == PageStands.same || part.was == null
        ? const <String>[]
        : _addressesIn(part.was);
    if (now.isEmpty && was.isEmpty) return const [];
    return [
      for (final (side, addresses) in [
        (CodeSide.head, now),
        (CodeSide.base, was),
      ])
        for (final address in addresses)
          if (_isAsked(address)) _amongIn(row, side, address),
    ];
  }

  /// Where the pictures among [block]'s words are, each once; none for one that's a
  /// picture alone.
  static List<String> _addressesIn(PageBlock? block) {
    if (block == null || _pictureIn(block) != null) return const [];
    return _among[block] ??= () {
      final addresses = {
        for (final words in block.words)
          for (final run in words.runs) ?run.marks.picture,
      };
      return addresses.isEmpty ? const <String>[] : [...addresses];
    }();
  }

  static final _among = Expando<List<String>>('the pictures among its words');

  /// The picture [row] is alone, by its addresses at each end and where they're
  /// read; null for one of words, and for one whose pictures aren't asked for.
  _Block? _aloneIn(PageRowDrawn row) {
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
  /// written whole in its address, but where it shows those ([_ofWeb]).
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
      };
}

/// What several pictures of one block are drawn from, or asked for by.
@immutable
final class _Each {
  const _Each(this.each);

  final List<Object> each;

  @override
  bool operator ==(Object other) =>
      other is _Each && listEquals(other.each, each);

  @override
  int get hashCode => Object.hashAll(each);
}

/// A picture at one end, by its blob, and how large; no size for one too large,
/// or that the app doesn't draw.
final class _Picture {
  const _Picture(this.blob, this.size, {this.isSvg = false});

  final String blob;
  final Size? size;
  final bool isSvg;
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
