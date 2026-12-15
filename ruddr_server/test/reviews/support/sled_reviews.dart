import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import 'review_repos.dart';
import '../../support/sessions.dart';

/// lib/sled.sled as the reviews' tests of sled write it (S172): "brake",
/// on line 1, calls "slow", on line 2, column 9, which line 4 declares and
/// which returns [returned].
String sledReturning(String returned) =>
    'fn brake(speed) {\n'
    '  return slow(speed)\n'
    '}\n'
    'fn slow(grip) {\n'
    '  return $returned\n'
    '}\n';

/// The review of [branch] in a repository of its own, on [world]'s
/// coordinator there: [base] committed on main, then [head] on [branch]
/// as [message], the repository left checked out there. Its page's id,
/// and the repository.
Future<({int pageId, String repository})> branchReview(
  DecisionWorld world, {
  required String branch,
  required String message,
  required Map<String, String> base,
  required Map<String, String> head,
}) async {
  final repository = await gitRepository(name: 'sled');
  await commitChanges(
    repository,
    'chore: Lay the sled out',
    branch: 'main',
    at: '2026-11-15T08:00:00Z',
    files: base,
  );
  await commitChanges(
    repository,
    message,
    branch: branch,
    at: '2026-11-15T09:00:00Z',
    files: head,
  );
  final chat = await world.coordinatorInRepository(repository);
  final page = await world.reviews.openForChat(chat.chatId);
  return (pageId: page.id!, repository: repository);
}

/// What a device following review [pageId] through `reviews.get` is told,
/// as it comes, its snapshot waited for, as the app follows it since A199;
/// followed until the test or group ends.
Future<List<ReviewEvent>> followedThrough(
  TestEndpoints endpoints,
  TestSessionBuilder sessionBuilder,
  int pageId,
) async {
  final events = <ReviewEvent>[];
  final watch = endpoints.reviews
      .get(asOwner(sessionBuilder), pageId, true)
      .listen(events.add);
  addTearDown(watch.cancel);
  await until(() => events.isNotEmpty);
  return events;
}

/// The reads of the file at [path] that what [run] runs makes (S172), as a
/// review's reading reads its working tree's text after it: each
/// `readAsString` counted in [reads].
final class CountedReads {
  CountedReads(this.path);

  final String path;

  /// How many times it was read.
  var reads = 0;

  /// Runs [body], each file at [path] that it, or what it starts, makes
  /// counting its reads.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (name) {
        final file = outside.run(() => File(name));
        return name == path ? _CountedFile(file, this) : file;
      },
    );
  }
}

/// [file], its reads counted in [counted].
final class _CountedFile implements File {
  _CountedFile(this.file, this.counted);

  final File file;
  final CountedReads counted;

  @override
  String get path => file.path;

  @override
  Future<String> readAsString({Encoding encoding = utf8}) {
    counted.reads++;
    return file.readAsString(encoding: encoding);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
