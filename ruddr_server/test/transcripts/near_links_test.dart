import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fixtures.dart';

// A chat's links (S103) are those its bubbles draw: a machine's bare address,
// whose name has no dot, among them.

void main() {
  test("Given a Claude record whose turn ended naming a machine's address, "
      "when its chat's links are read, "
      'then the address is its link.', () async {
    final at = DateTime.utc(2026, 12, 26, 10);
    final path = '${(await scratchFolder()).path}/claude.jsonl';
    await writeLines(path, [
      claudeReply(
        'r1',
        'The log is at http://harbor:8080/tide.',
        at,
        tokens: 1000,
      ),
      claudeTurnEnd('e1', at),
    ]);

    final read = await ChatLinkReader().read(1, AgentKind.claude, [path]);

    expect(
      [for (final link in read.links) link.url],
      [
        'http://harbor:8080/tide',
      ],
    );
  });
}
