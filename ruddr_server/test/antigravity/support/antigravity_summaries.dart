import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

/// Agy's table of its conversations' summaries, as agy 1.5.26 makes it in
/// its `conversation_summaries.db` (S388's probe).
const _table =
    'CREATE TABLE IF NOT EXISTS `conversation_summaries` ('
    '`conversation_id` text,`title` text NOT NULL DEFAULT "",'
    '`preview` text NOT NULL DEFAULT "",'
    '`step_count` integer NOT NULL DEFAULT 0,'
    '`last_modified_time` datetime NOT NULL,`workspace_uris` text NOT NULL,'
    '`status` text NOT NULL DEFAULT "",`source` text NOT NULL DEFAULT "",'
    '`project_id` text NOT NULL DEFAULT "",'
    '`agent_name` text NOT NULL DEFAULT "",'
    '`parent_conversation_id` text NOT NULL DEFAULT "",'
    '`nesting_depth` integer NOT NULL DEFAULT 0,'
    '`battle_id` text NOT NULL DEFAULT "",'
    '`winning_conversation_id` text NOT NULL DEFAULT "",'
    '`not_fully_idle` numeric NOT NULL DEFAULT false,'
    '`killed` numeric NOT NULL DEFAULT false,'
    '`last_user_input_time` datetime NOT NULL,'
    '`last_user_input_step_index` integer NOT NULL DEFAULT -1,'
    '`app_data_dir` text NOT NULL DEFAULT "",`raw_summary` blob,'
    '`group_id` text NOT NULL DEFAULT "",PRIMARY KEY (`conversation_id`))';

/// Writes agy's summary of conversation [id] in its [home], as agy writes
/// one as it runs (S388's probe): started in [folders], each a `file:`
/// URI, the first its own, or in [uris], written as they are, as one of
/// another host's; its database made first when it isn't there.
Future<void> antigravitySummary(
  String home,
  String id, {
  List<String> folders = const [],
  List<String>? uris,
}) async {
  await Directory(home).create(recursive: true);
  final db = sqlite3.open(antigravitySummariesOf(home));
  try {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute(_table);
    db.execute(
      'INSERT OR REPLACE INTO conversation_summaries (conversation_id, '
      'last_modified_time, workspace_uris, last_user_input_time, '
      'app_data_dir) VALUES (?, ?, ?, ?, ?)',
      [
        id,
        '2026-12-08 08:24:38+00:00',
        jsonEncode(
          uris ?? [for (final folder in folders) Uri.file(folder).toString()],
        ),
        '2026-12-08 08:24:38+00:00',
        'antigravity-cli',
      ],
    );
  } finally {
    db.close();
  }
}
