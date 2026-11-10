import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// An Allow?'s line stands where its card was (S31, rule 5): at when the
/// server first listed it, under the call it asked about, which Claude
/// writes while it waits, and above the call's result, written after the
/// answer (S31's probe).
void main() {
  withServerpod('Where an Allow?\'s line stands', (sessionBuilder, _) {
    group(
      'Given a working chat whose transcript holds its call of Bash on ls -la, and its hook asking to run it,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late File transcript;
        late String id;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          transcript = await world.transcriptOf(agent);
          world.terminals.status(agent.id, 'working');
          await world.write(transcript, [
            claudeBashCall(
              'call-line',
              'toolu_ls',
              'ls -la',
              DateTime.now().subtract(const Duration(milliseconds: 50)),
            ),
          ]);
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id, what: 'ls -la');
        });

        group(
          'when you allow it, the hook takes your Allow, and the call\'s result is written,',
          () {
            late List<(ChatItemKind, String?)> page;

            setUpAll(() async {
              world.hookTakesReplies();
              await world.approvals.answer(id, allow: true);
              await world.write(transcript, [
                claudeCallResult('result-line', 'toolu_ls', DateTime.now()),
              ]);
              await world.lineOnce(agent.chatId, id);
              page = await _pageOnce(world, agent.chatId, length: 3);
            });

            test(
              'then its page holds the call, the Allow?\'s line and the result, in that order.',
              () {
                expect(page, [
                  (ChatItemKind.toolCall, 'toolu_ls'),
                  (ChatItemKind.approval, id),
                  (ChatItemKind.toolResult, 'toolu_ls'),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a chat hc reports blocked on a permission, and its hook asking to run ls -la,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String hook;
        late String dialog;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 1);
          hook = await world.ask(agent.id, what: 'ls -la');
          dialog = 'dialog:${agent.id}:1';
        });

        group(
          'when the hook gives up, and you allow Claude\'s own dialog that follows,',
          () {
            late List<String?> lines;

            setUpAll(() async {
              world.hookGivesUp(agent.id, hook);
              await until(() => world.pendingIds(agent.id).contains(dialog));
              await world.approvals.answer(dialog, allow: true);
              world.terminals.status(agent.id, 'working');
              await world.lineOnce(agent.chatId, dialog);
              lines = [
                for (final line in await world.approvalLinesOf(agent.chatId))
                  line.approval?.id,
              ];
            });

            test(
              'then its page holds the hook\'s line followed by the dialog\'s.',
              () {
                expect(lines, [hook, dialog]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Chat [chatId]'s newest page once it holds [length] items, as each
/// item's kind and the call or approval it names.
Future<List<(ChatItemKind, String?)>> _pageOnce(
  ApprovalWorld world,
  int chatId, {
  required int length,
}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (true) {
    final items = (await world.streams.page(chatId)).items;
    if (items.length >= length) {
      return [
        for (final item in items)
          (item.kind, item.toolCallId ?? item.approval?.id),
      ];
    }
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('chat $chatId\'s page held ${items.length}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
