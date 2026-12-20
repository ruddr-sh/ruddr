import 'dart:io';

import 'package:ruddr_server/src/starts/spawner.dart';

/// The server's spawner from its sources (S546; [serveStarts]), compiled by
/// `tool/test_server.sh` as the server runs it when it runs from them; the
/// server's own executable runs it as `main --starts`.
Future<void> main() async => exit(await serveStarts(stdin, stdout));
