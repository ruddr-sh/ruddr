import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/grok_records.dart';

/// Where Grok keeps its sessions (S317): each one's record, `meta.json`,
/// naming the folders it was started in and its title (S388), read from
/// its home, never written; a session its dashboard archived left out.
void main() {
  const counting = 'c0ffee00-0000-4000-8000-000000000388';
  const archived = 'c0ffee00-0000-4000-8000-000000000389';

  group(
    'Given Grok\'s home holding session $counting\'s record, naming it ran in /work/ruddr and /work/other, titled "Count the files", '
    'and session $archived\'s, archived, naming /work/ruddr,',
    () {
      late GrokSessions sessions;
      late String record;

      setUpAll(() async {
        final home = (await scratchFolder()).path;
        record = await grokRecord(
          home,
          counting,
          folders: ['/work/ruddr', '/work/other'],
          title: 'Count the files',
        );
        await grokRecord(
          home,
          archived,
          folders: ['/work/ruddr'],
          archived: true,
        );
        sessions = GrokSessions(home, ProcReader());
      });

      test(
        'when its transcript is asked for, '
        'then it is its record.',
        () async {
          expect(
            (await sessions.transcriptOf('/work/ruddr', counting))?.path,
            record,
          );
        },
      );

      test(
        'when its folder is asked for, '
        'then it is the first its record names.',
        () async {
          expect(await sessions.folderOf(counting), '/work/ruddr');
        },
      );

      test(
        'when its sessions are named, '
        'then only the one not archived is, by its first folder and its title.',
        () async {
          expect(await sessions.named(), {
            counting: (folder: '/work/ruddr', title: 'Count the files'),
          });
        },
      );
    },
  );
}
