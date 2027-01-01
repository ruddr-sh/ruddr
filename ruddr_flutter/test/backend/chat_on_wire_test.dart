import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart' show PullChecks;

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// What a chat is on, on the wire (S1027; A801).

const _depths = 161;
const _repository = 'harbor-dev/harbor';
final _opened = DateTime.utc(2026, 11, 6, 9);
final _merged = DateTime.utc(2026, 11, 6, 12);

void main() {
  group('Given the app watching what Chart depths is on,', () {
    late FakeApi api;
    late Heard<ChatOn> heard;

    setUp(() async {
      api = FakeApi();
      heard = Heard(backendOver(api).watchOn(const ChatId(_depths)));
      await pumpEventQueue();
    });

    test(
      'when the server tells of a draft in review that closes an issue, '
      'then the app has the draft whole, its checks, its review and its issue.',
      () async {
        api.onWatched[_depths]!.single.add(
          wire.ChatOn(
            pulls: [
              wire.ChatPull(
                repository: _repository,
                number: 490,
                title: 'Depths for charts from before March',
                pageId: 9490,
                pull: wire.ReviewPull(
                  state: wire.PullRequestState.draft,
                  checks: 48,
                  runningChecks: 17,
                  failedChecks: 0,
                  cancelledChecks: 0,
                  onYou: false,
                  approved: false,
                ),
                waitsOnYou: true,
                leads: true,
                memberChatId: 165,
                linked: false,
                issues: [
                  wire.ChatIssue(
                    repository: _repository,
                    number: 488,
                    title: 'Charts from before March show no depth',
                    open: true,
                    onChatId: _depths,
                    openedHere: true,
                    linked: false,
                    at: _opened,
                  ),
                ],
                at: _opened,
              ),
            ],
            issues: [],
          ),
        );
        await pumpEventQueue();

        expect(
          heard.said.single,
          ChatOn(
            pulls: [
              ChatPull(
                repository: _repository,
                number: 490,
                title: 'Depths for charts from before March',
                page: const PageId(9490),
                pull: const ReviewPull(
                  state: PullState.draft,
                  checks: PullChecks(checks: 48, runningChecks: 17),
                ),
                waitsOnYou: true,
                leads: true,
                member: const ChatId(165),
                issues: [
                  ChatIssue(
                    repository: _repository,
                    number: 488,
                    title: 'Charts from before March show no depth',
                    open: true,
                    onIt: const ChatId(_depths),
                    openedHere: true,
                    at: _opened,
                  ),
                ],
                at: _opened,
              ),
            ],
          ),
        );
      },
    );

    test(
      'when the server tells of a pull request and an issue you linked, which nobody has read, '
      'then the app has their addresses, and that you linked them.',
      () async {
        api.onWatched[_depths]!.single.add(
          wire.ChatOn(
            pulls: [
              wire.ChatPull(
                repository: _repository,
                number: 476,
                waitsOnYou: false,
                leads: false,
                linked: true,
                issues: [],
                at: _opened,
                endedAt: _merged,
              ),
            ],
            issues: [
              wire.ChatIssue(
                repository: _repository,
                number: 497,
                openedHere: false,
                linked: true,
                at: _opened,
              ),
            ],
          ),
        );
        await pumpEventQueue();

        expect(
          heard.said.single,
          ChatOn(
            pulls: [
              ChatPull(
                repository: _repository,
                number: 476,
                linked: true,
                at: _opened,
                endedAt: _merged,
              ),
            ],
            issues: [
              ChatIssue(
                repository: _repository,
                number: 497,
                linked: true,
                at: _opened,
              ),
            ],
          ),
        );
      },
    );
  });

  test('Given a server from before S1027, '
      'when the app watches what a chat is on, '
      'then the app has it on nothing.', () async {
    final api = FakeApi()..lacks.add('chat.watchOn');

    final heard = Heard(backendOver(api).watchOn(const ChatId(_depths)));
    await pumpEventQueue();

    expect(heard.said, [ChatOn.nothing]);
  });

  test(
    'Given a chat with a pull request you linked, '
    'when you take it off, '
    'then the server is asked to, by its repository and its number.',
    () async {
      final api = FakeApi();

      await backendOver(api).unlink(const ChatId(_depths), _repository, 476);

      expect(
        api.calls,
        contains(equals(['unlink', _depths, _repository, 476])),
      );
    },
  );
}
