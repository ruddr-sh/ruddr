/// Linux's `/proc`, its files read with no memory made anew (S913).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What [of] makes of the bytes of the file at [path], one of `/proc`'s, which
/// are its own only until [of] returns, and which reads no other meanwhile.
///
/// Each of those says its length is 0, so Dart's own [File.readAsBytesSync]
/// reads it by 64 KB of new memory, twice, whatever it holds. A reading of 600
/// processes made 230 MB so, and with it over a hundred collections, each of
/// which stops every isolate of the server, the one that answers you first
/// among them (S913). Here they're read into the same bytes, kept from one
/// file to the next.
///
/// Throws [FileSystemException] for one that's gone or can't be read.
R procBytes<R>(String path, R Function(Uint8List bytes) of) {
  final file = File(path).openSync();
  var length = 0;
  try {
    for (int read; (read = file.readIntoSync(_kept, length)) > 0;) {
      length += read;
      if (length < _kept.length) continue;
      _kept = Uint8List(length * 2)..setRange(0, length, _kept);
    }
  } finally {
    file.closeSync();
  }
  return of(Uint8List.sublistView(_kept, 0, length));
}

/// The text of the file at [path], one of `/proc`'s ([procBytes]).
///
/// Throws [FileSystemException] for one that's gone, can't be read or isn't
/// UTF-8, as [File.readAsStringSync] does.
String procText(String path) => procBytes(path, (bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    throw FileSystemException('its text isn\'t UTF-8', path);
  }
});

/// Its lines ([procText]).
List<String> procLines(String path) =>
    const LineSplitter().convert(procText(path));

/// The bytes [procBytes] reads into, as many as the longest file so far took.
Uint8List _kept = Uint8List(16 * 1024);
