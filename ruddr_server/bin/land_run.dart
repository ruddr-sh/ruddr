import 'dart:io';

import 'package:ruddr_server/src/units/land_runner.dart';

/// A land's runner from the server's sources (S164; [runLand]), as the
/// server runs it when it runs from them; the server's own executable runs
/// it as `main --land-run`.
Future<void> main(List<String> args) async => exit(await runLand(args));
