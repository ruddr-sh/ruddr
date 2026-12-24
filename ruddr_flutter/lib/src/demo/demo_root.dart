import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../shell/feedback.dart' show answersShutProvider;
import '../shell/kept_at_start.dart';
import '../shell/live_pages.dart' show webShutProvider;
import '../shell/menu_toast.dart';
import '../shell/message_text.dart' show launchLinkProvider;
import '../shell/page_web.dart' show localhostHostProvider;
import 'demo_backend.dart';

/// What the demo says at a link or a Search, in place of the page
/// (phone.md, *A demo*; page 100).
const demoOpensNoWebWords = 'The demo opens no web pages';

/// What the demo's Send feedback says as Send it is tapped, in place of
/// sending (feedback.md, *An agent's answer*; design page 77, *phone-demo*).
const demoSendsNothingWords = 'A demo sends nothing';

/// What the demo's root takes, on the phone and on the desktop alike (A391;
/// A402; A382's map, §4): [demo], the fake alone, with its own readers and
/// no proxy; none of the files the device keeps, its values at their
/// defaults; its two doors to the web, which open nothing, and say so, as
/// one to an app outside, as VS Code, does; and Send feedback, which sends
/// nothing, and says so (feedback.md). Each root adds what it opens and
/// leaves the demo with.
List<Override> demoOverrides(DemoBackend demo) => [
  backendProvider.overrideWithValue(demo),
  localhostHostProvider.overrideWithValue(null),
  ...KeptAtStart.keepsNothing,
  webShutProvider.overrideWithValue(demoOpensNoWebWords),
  answersShutProvider.overrideWithValue(demoSendsNothingWords),
  launchLinkProvider.overrideWith(
    (ref) => (link, {mode = LaunchMode.platformDefault}) async {
      ref.read(menuToastProvider.notifier).show(demoOpensNoWebWords);
      return false;
    },
  ),
];
