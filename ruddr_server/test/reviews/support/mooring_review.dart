import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';

import '../../github/support/harbor_pulls.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';

/// When tove opened PR #11.
final mooringOpened = DateTime.utc(2026, 12, 9, 9);

/// When GitHub last changed it.
final mooringUpdated = DateTime.utc(2026, 12, 10, 8);

/// PR #11's address on GitHub.
const mooringUrl = 'https://github.com/harbor-dev/harbor/pull/11';

/// What a give of notes says of a change, after them.
const changesLine =
    'Where a note explicitly asks for a change, make it. Otherwise, '
    'discuss it with me before changing anything.';

/// The words Ask an agent's box comes with for PR #11's review.
const asItCame =
    'Review #11: read its change, then leave your notes on its lines.';

/// harbor with its open PR #11, titled [title], by tove, a
/// CONTRIBUTOR, whose one commit writes lib/dock.dart "moor", its
/// chats starting in [roles] when given, and what a give sends typed
/// into their agents, the chats' models over them with [models]
/// (mechanics only).
Future<HarborPulls> harborWithMooring(
  TestSessionBuilder sessionBuilder, {
  Roles? roles,
  bool models = false,
  TranscriptPager Function(TranscriptAdapter adapter)? pager,
  String title = 'Moor the ferry',
  List<Map<String, Object?>> runs = const [],
}) async {
  final harbor = await harborPulls(
    sessionBuilder,
    roles: roles,
    typesNotes: true,
    models: models,
    pager: pager,
  );
  await harbor.put([
    HarborPull(
      11,
      title: title,
      author: 'tove',
      association: 'CONTRIBUTOR',
      at: mooringOpened,
      writes: const {'lib/dock.dart': 'moor\n'},
      runs: runs,
    ),
  ], updated: mooringUpdated);
  return harbor;
}

/// Your note [text] on lib/dock.dart's line 1 of review [pageId], at
/// PR #11's head, with [images] (mechanics only).
Future<PageEntry> noteOnDock(
  HarborPulls harbor,
  int pageId,
  String text, {
  List<ChatImage> images = const [],
}) => harbor.world.pages.note(
  pageId,
  version: 0,
  path: 'lib/dock.dart:1',
  element: '',
  address: harbor.heads[11],
  text: text,
  images: images,
);

/// The messages typed into [chat]'s agent that name PR #11.
List<String> asksIn(HarborPulls harbor, Teammate chat) => [
  for (final text in harbor.world.typedInto(chat.agent.id))
    if (text.contains(mooringUrl)) text,
];

/// Once one message naming PR #11 was typed into [chat]'s agent past
/// the [had] it had, that message.
Future<String> nextAsk(
  HarborPulls harbor,
  Teammate chat, {
  int had = 0,
}) async {
  await until(
    () => asksIn(harbor, chat).length > had,
    what: 'the ask typed into chat ${chat.chatId}',
  );
  return asksIn(harbor, chat)[had];
}

/// The lines of review [page]'s thread, each decoded.
List<Map<String, Object?>> threadOf(HarborPulls harbor, Page page) =>
    harbor.world.threadAt(page.folder);

/// What waits for chat [chatId]'s agent, as its chat shows it: its words,
/// and why one couldn't be sent.
List<(String?, String?)> waitingIn(HarborPulls harbor, int chatId) => [
  for (final item in harbor.world.chats.agents.heldOf(chatId))
    (item.text, item.notSent),
];

/// What chat [chatId]'s row in the list says.
String? rowLineOf(HarborPulls harbor, int chatId) =>
    harbor.world.chats.list.rowOf(chatId)?.line?.text;

/// The watch line review [page]'s note n1 "Why moor here?" on
/// lib/dock.dart:1 reads as, at PR #11's head.
String mooringLine(HarborPulls harbor, Page page) =>
    '${page.topic} page note n1 on lib/dock.dart:1 at '
    '${harbor.heads[11]!.substring(0, 7)} · “Why moor here?”\n'
    '  1 | moor';
