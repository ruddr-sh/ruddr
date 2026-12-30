import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/pages/headless_chromium.dart';

/// Stands in for a server stopped with no warning as it draws a page: opens a
/// tab in the browser at its first argument, its profile in the folder its
/// second names, says `drawing`, and goes on until it's killed.
Future<void> main(List<String> arguments) async {
  final [program, home] = arguments;
  final browser = await HeadlessChromium.launch(program, home: home);
  await browser.tab();
  stdout.writeln('drawing');
  await Completer<void>().future;
}
