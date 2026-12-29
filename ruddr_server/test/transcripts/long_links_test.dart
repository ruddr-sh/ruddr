import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fixtures.dart';

// A chat's links (S103) read from a message whose address ends in a long run
// of marks, as fast as from any other.

void main() {
  test(
    "Given a Claude record whose turn ended with localhost's address and 65,000 closing brackets after it, "
    "when its chat's links are read, "
    'then the address is its link, without the brackets, read in a moment.',
    () async {
      final at = DateTime.utc(2026, 12, 26, 10);
      final path = '${(await scratchFolder()).path}/claude.jsonl';
      await writeLines(path, [
        claudeReply(
          'r1',
          'http://localhost:5173/tide${')' * 65000}',
          at,
          tokens: 1000,
        ),
        claudeTurnEnd('e1', at),
      ]);
      final clock = Stopwatch()..start();

      final read = await ChatLinkReader().read(1, AgentKind.claude, [path]);

      final took = clock.elapsed;
      // Far more than a record takes on a busy computer, and far less than
      // the minute or more one read again for each bracket does.
      const aMoment = Duration(seconds: 5);
      expect(
        (read.links.single.url, took < aMoment),
        ('http://localhost:5173/tide', true),
      );
    },
  );
}
