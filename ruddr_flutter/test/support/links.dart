import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:url_launcher/url_launcher.dart';

/// What links asked to open, and how, in place of the browser.
final class OpenedLinks {
  final opened = <(Uri, LaunchMode)>[];

  Override get override => launchLinkProvider.overrideWithValue((
    link, {
    mode = LaunchMode.platformDefault,
  }) async {
    opened.add((link, mode));
    return true;
  });
}
