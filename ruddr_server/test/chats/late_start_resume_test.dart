import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/late_start.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_clock.dart';
import 'support/pause_world.dart';

/// A paused chat with a message waiting for it, as the server starts after
/// a boot (S278; platform.md, *A late start*): the server resumes it once
/// it reaches for hc, and its reach waits for the late start, even with a
/// core answering, as one Herdr started does.
void main() {
  withServerpod('A paused chat after a boot', (builder, _) {
    group(
      'Given a Claude chat paused to resume session "pr-late", with "First" waiting for it as the server stopped, its resume refused by hc,',
      () {
        late PauseWorld before;
        late AgentView paused;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          (paused, _) = await before.pausedChat('pr-late');
          before.terminals.refuseRun = 'spawn_failed';
          await before.agents.sendToChat(paused.chatId, 'First');
          await until(
            () => before.logLines.any(
              (line) => line.startsWith(
                'could not resume chat ${paused.chatId} for its message',
              ),
            ),
          );
          await before.close();
          before.terminals.refuseRun = null;
        });

        /// The late start of a server starting for the first time since a
        /// boot 1 minute ago, its clock never moving.
        Future<LateStart> firstSinceBoot() async {
          final folder = await Directory.systemTemp.createTemp('late-start.');
          addTearDown(() => folder.delete(recursive: true));
          return LateStart(
            waits: true,
            boot: () async =>
                (id: 'boot-a', uptime: const Duration(minutes: 1)),
            record: '${folder.path}/boot',
            timer: FakeClock(DateTime.utc(2026, 12, 2, 9)).timer,
          );
        }

        group(
          'when the server starts again, its first start since a boot 1 minute ago, with hc\'s core answering,',
          () {
            late PauseWorld after;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                lateStart: await firstSinceBoot(),
                waitForCore: false,
              );
            });

            test('then it doesn\'t reach for hc.', () {
              expect(after.agents.reachesHc, isFalse);
            });
          },
        );

        group(
          'when the server starts again, its first start since a boot 1 minute ago, and an app connects,',
          () {
            late PauseWorld after;
            late List<List<String>> runs;

            setUpAll(() async {
              final late = await firstSinceBoot();
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                lateStart: late,
                waitForCore: false,
              );
              late.appConnected();
              await until(() => after.runsOf(paused.chatId).length == 3);
              runs = after.runsOf(paused.chatId);
            });

            test('then it reaches for hc.', () {
              expect(after.agents.reachesHc, isTrue);
            });

            test('then it resumes the chat for it, with its session.', () {
              expect(runs.last, containsAllInOrder(['--resume', 'pr-late']));
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
