/// How a page's file is answered (L557): the one way the app serves a page
/// with and the server pictures it with, whole or the part a request asks,
/// so a video in a page plays on from where you click on its bar. Apart
/// from the client's main library, as it reads `dart:io`'s [HttpRequest].
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'content_types.dart';

/// The bytes a request asks of a file, as its Range header says: from
/// [first] to [last], both in it, to its end with no [last]; or with no
/// [first], its [last] bytes.
typedef ByteRange = ({int? first, int? last});

/// What a read of a [ByteRange] gives: the [bytes] from where it starts, at
/// most [mostOfPart], none where the range starts past the file's end; the
/// [size] of the whole file; and its [mark], an entity tag that changes as
/// the file does.
typedef PagePart = ({Uint8List bytes, int size, String mark});

/// The most bytes one read of a file gives: a longer range takes several,
/// so no file is held whole for one.
const mostOfPart = 1024 * 1024;

/// The range [header], a request's Range, asks; null for none, and for one
/// this doesn't read, as several ranges at once.
ByteRange? byteRangeOf(String? header) {
  final match = _range.firstMatch(header?.trim() ?? '');
  if (match == null) return null;
  final first = int.tryParse(match[1]!);
  final last = int.tryParse(match[2]!);
  if (first == null && last == null) return null;
  if (first != null && last != null && last < first) return null;
  return (first: first, last: last);
}

final _range = RegExp(r'^bytes=(\d{0,18})-(\d{0,18})$', caseSensitive: false);

/// Where [range] starts in a file of [size] bytes, and where it ends, the
/// first byte after it; one with no byte of the file ends where it starts.
({int start, int end}) boundsOf(ByteRange range, int size) {
  final (:first, :last) = range;
  final start = first ?? max(0, size - (last ?? 0));
  final end = first == null || last == null ? size : min(last + 1, size);
  return (start: start, end: max(start, end));
}

/// The part [range] asks of [file] as it stands, no more of it read.
Future<PagePart> partOfFile(File file, ByteRange range) async {
  final open = await file.open();
  try {
    final size = await open.length();
    final changed = (await file.stat()).modified.microsecondsSinceEpoch;
    final (:start, :end) = boundsOf(range, size);
    await open.setPosition(start);
    return (
      bytes: await open.read(min(end - start, mostOfPart)),
      size: size,
      mark: '"${size.toRadixString(16)}-${changed.toRadixString(16)}"',
    );
  } finally {
    await open.close();
  }
}

/// Answers [request], a GET, with the file at [path], typed by it: the
/// range it asks, read by [part], as 206; 416 for one past the file's end;
/// else all of it, from [whole]. It's all of it too for a range this
/// doesn't read ([byteRangeOf]), for one asked of the file as it was before
/// it changed (If-Range), and where [part] gives null, for a file that has
/// no parts to give.
///
/// What [whole] or [part] throws comes before anything is answered. A file
/// that changes, or can't be read, midway through a range ends the
/// connection there, never one file's start with another's end.
Future<void> answerPageFile(
  HttpRequest request,
  String path, {
  required Future<Stream<List<int>>> Function() whole,
  required Future<PagePart?> Function(ByteRange range) part,
}) async {
  final response = request.response;
  final headers = response.headers;
  final range = byteRangeOf(
    request.headers[HttpHeaders.rangeHeader]?.join(', '),
  );
  final from = range == null ? null : await part(range);
  final marked = request.headers[HttpHeaders.ifRangeHeader]?.join(', ');
  if (range == null || from == null || (marked ?? from.mark) != from.mark) {
    final all = await whole();
    headers
      ..contentType = contentTypeOf(path)
      ..set(HttpHeaders.acceptRangesHeader, 'bytes');
    await response.addStream(all);
    return;
  }
  final (:start, :end) = boundsOf(range, from.size);
  headers
    ..set(HttpHeaders.acceptRangesHeader, 'bytes')
    ..set(HttpHeaders.etagHeader, from.mark);
  if (start == end) {
    response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
    headers.set(HttpHeaders.contentRangeHeader, 'bytes */${from.size}');
    return;
  }
  response
    ..statusCode = HttpStatus.partialContent
    ..contentLength = end - start;
  headers
    ..contentType = contentTypeOf(path)
    ..set(
      HttpHeaders.contentRangeHeader,
      'bytes $start-${end - 1}/${from.size}',
    );
  try {
    await response.addStream(_through(from, start, end, part));
  } on Object {
    // Its answer has begun, so it can't say so: [HttpResponse.addStream]
    // closed the connection short of the length it gave.
  }
}

/// The bytes from [start] to [end], [from] the first of them, the rest read
/// by [part] as they're taken.
Stream<List<int>> _through(
  PagePart from,
  int start,
  int end,
  Future<PagePart?> Function(ByteRange range) part,
) async* {
  yield from.bytes;
  for (var at = start + from.bytes.length; at < end;) {
    final next = await part((first: at, last: end - 1));
    if (next == null || next.mark != from.mark || next.bytes.isEmpty) {
      throw StateError('the file changed as it was read');
    }
    yield next.bytes;
    at += next.bytes.length;
  }
}
