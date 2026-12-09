import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/grok/grok_sessions.dart';

/// Writes Grok's record of session [id] in its [home], its `meta.json`, as
/// grok 2.0.9 writes it (S388's probe): run in [folders], the first its
/// own, titled [title] once Grok titled it, [archived] when its dashboard
/// archived it, last written at [at]. Returns the record's path.
Future<String> grokRecord(
  String home,
  String id, {
  required List<String> folders,
  String? title,
  bool archived = false,
  DateTime? at,
}) async {
  final record = File(grokMetaOf(home, id));
  await record.parent.create(recursive: true);
  final ms = (at ?? DateTime.utc(2026, 12, 8, 8)).millisecondsSinceEpoch;
  await record.writeAsString(
    jsonEncode({
      'schemaVersion': 1,
      'sessionId': id,
      'origin': 'host-native',
      'createdAtMs': ms,
      'updatedAtMs': ms,
      'title': ?title,
      'isArchived': archived,
      'workspacePaths': folders,
      'latestRootBlobIdHex': '0' * 64,
    }),
  );
  if (at != null) await record.setLastModified(at);
  return record.path;
}
