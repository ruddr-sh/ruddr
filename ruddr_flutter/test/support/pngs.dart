import 'dart:typed_data';

export 'package:ruddr_flutter/src/demo/pixels.dart' show Pixels;

/// What [paint] paints for [key], painted once in the test file and kept,
/// each call given its own copy of its bytes, so that no test changes what
/// another reads: a fixture painted pixel by pixel costs tens of
/// milliseconds a call, and the same one served every test of a file (A216).
Uint8List paintedOnce(Object key, Uint8List Function() paint) =>
    Uint8List.fromList(_painted.putIfAbsent(key, paint));

/// What [paintedOnce] painted in the test file, by its key.
final _painted = <Object, Uint8List>{};
