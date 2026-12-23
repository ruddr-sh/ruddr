import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// Prints the version of the SQLite library the server carries, as the
/// library says it, for tool/gather_notices.dart to name in its notice
/// (S584). It's run from this package, whose lock says which library:
///
/// ```sh
/// dart run tool/sqlite_version.dart
/// ```
void main() => stdout.writeln(sqlite3.version.libVersion);
