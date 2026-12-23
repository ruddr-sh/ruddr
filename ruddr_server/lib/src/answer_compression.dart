import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

/// [server] gzipping a call's answer of more than a kilobyte for a caller
/// whose `Accept-Encoding` names gzip (S616), as its streams go deflated
/// ([compressStreams]): `changes.list` alone is 188 KB of each opening of
/// the phone, and 52 gzipped (`docs/probes/s611-open-on-mobile.md`). The
/// phone's client, dart:io's, names it and inflates what comes. A caller
/// that doesn't name it gets the answer as it is, and so does an answer
/// that isn't JSON, one already encoded, and one that is bytes, a picture
/// or a page's file, which come compressed already.
///
/// A call that [asItIs] holds gets its answer as it is too: on the API's
/// port, a call of this machine itself, the desktop's and the agents'
/// command's, whose dart:io clients name gzip as well. Gzip saves them no
/// byte on any network and takes the server's one thread before anything
/// else it owes: 43 ms for an answer of 1.8 MB, 122 for 5.5, as a review's
/// code can be (S616, round 1).
///
/// Neither Serverpod nor relic compresses an answer, and dart:io's
/// `HttpServer.autoCompress` belongs to the server Serverpod binds, out of
/// reach, where it would gzip every answer, a picture and a few bytes too.
void compressAnswers(
  Server server, {
  bool Function(Request request) asItIs = _none,
}) => server.addMiddleware(
  (next) =>
      (request) async => switch (asItIs(request)) {
        true => next(request),
        false => _gzipped(next)(request),
      },
);

/// No call: each answer goes by what it is and what its caller takes.
bool _none(Request request) => false;

/// The largest answer that goes as it is: gzip's own header and the
/// frame's take more than a smaller one saves.
const _plainUpTo = 1024;

/// How Serverpod writes an answer that is bytes, `ByteData`: a JSON string
/// that opens `"decode('`, then the bytes in base64.
final _bytesOpening = utf8.encode('"decode(\'');

/// [next]'s answers, each gzipped where [compressAnswers] says.
Handler _gzipped(Handler next) => (request) async {
  final result = await next(request);
  if (result is! Response ||
      !_takesGzip(request) ||
      result.headers.contentEncoding != null ||
      result.body.bodyType?.mimeType != MimeType.json ||
      (result.body.contentLength ?? 0) <= _plainUpTo) {
    return result;
  }
  final type = result.body.bodyType!;
  final builder = BytesBuilder(copy: false);
  await result.read().forEach(builder.add);
  final bytes = builder.takeBytes();
  if (_isBytes(bytes)) {
    return result.copyWith(
      body: Body.fromData(
        bytes,
        mimeType: type.mimeType,
        encoding: type.encoding,
      ),
    );
  }
  return result.copyWith(
    body: Body.fromData(
      Uint8List.fromList(gzip.encode(bytes)),
      mimeType: type.mimeType,
      encoding: type.encoding,
    ),
    headers: result.headers.transform(
      (headers) => headers
        ..contentEncoding = ContentEncodingHeader.encodings(const [
          ContentEncoding.gzip,
        ])
        ..vary = switch (result.headers.vary) {
          final vary? when vary.isWildcard => vary,
          final vary => VaryHeader.headers(
            fields: [...?vary?.fields, HeaderName.acceptEncoding.lower],
          ),
        },
    ),
  );
};

/// Whether [request]'s `Accept-Encoding` names gzip, at a quality above
/// none. A header that doesn't parse names nothing.
bool _takesGzip(Request request) {
  try {
    return request.headers.acceptEncoding?.encodings.any(
          (each) => each.encoding == 'gzip' && (each.quality ?? 1) > 0,
        ) ??
        false;
  } on InvalidHeaderException {
    return false;
  }
}

/// Whether [answer] is bytes, as Serverpod writes them ([_bytesOpening]).
bool _isBytes(Uint8List answer) =>
    answer.length >= _bytesOpening.length &&
    [
      for (var i = 0; i < _bytesOpening.length; i++)
        answer[i] == _bytesOpening[i],
    ].every((same) => same);
