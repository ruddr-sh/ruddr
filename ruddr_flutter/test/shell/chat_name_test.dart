import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'new_chat_test.dart' as fresh;
import 'queue_test.dart' as queue;
import '../support/keys.dart';

/// The field that renames the open chat.
final nameField = find.descendant(
  of: find.byType(ChatName),
  matching: find.byType(EditableText),
);

/// The name the list's row of [chat] shows.
String rowName(WidgetTester tester, ChatId chat) => tester
    .widget<ChatRow>(
      find.byWidgetPredicate(
        (widget) => widget is ChatRow && widget.chat.id == chat,
      ),
    )
    .chat
    .name;

/// Clicks [name], the open chat's name in its header, and lets its field
/// open.
Future<void> clickName(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: find.byType(ChatName), matching: find.text(name)),
  );
  await tester.pump();
}

/// Opens [chat] on [backend] and clicks its name in its header, [name].
Future<void> openNameField(
  WidgetTester tester,
  ChatId chat, {
  required String name,
  required FakeBackend backend,
}) async {
  await pumpApp(tester, backend: backend);
  await queue.showChat(tester, chat);
  await clickName(tester, name);
}

/// Types [name] in the open field and presses Enter.
Future<void> keep(WidgetTester tester, String name) async {
  await tester.enterText(nameField, name);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await deliver(tester);
}

/// Renames that the server refuses.
class RefusesRenames extends FakeBackend {
  RefusesRenames({super.chats});

  @override
  Future<void> rename(ChatId chat, String? name) async =>
      throw const Refused('No rename now.');
}

/// Renames that each wait for their own answer before the server takes
/// them.
class HeldRenames extends FakeBackend {
  HeldRenames({super.chats});

  /// Each rename asked, in order, with its answer.
  final asked = <({String? name, Completer<void> answer})>[];

  @override
  Future<void> rename(ChatId chat, String? name) async {
    final answer = Completer<void>();
    asked.add((name: name, answer: answer));
    await answer.future;
    return super.rename(chat, name);
  }
}

/// Renames each answered when the test says, whose rows come only as the
/// test brings them, as from a server whose list lags behind its answers.
class LateRows extends FakeBackend {
  LateRows({super.chats});

  /// Each rename asked, in order, with its answer.
  final asked = <({String? name, Completer<void> answer})>[];

  @override
  Future<void> rename(ChatId chat, String? name) {
    final answer = Completer<void>();
    asked.add((name: name, answer: answer));
    return answer.future;
  }
}

/// The chats at rest, with [chat]'s row named [name].
List<Chat> named(ChatId chat, String name) => [
  for (final each in ChatState.atRest)
    each.id == chat ? each.copyWith(name: name) : each,
];

/// The name the open chat's header shows.
String shownName(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: find.byType(ChatName), matching: find.byType(Text)),
    )
    .data!;

/// What the open chat's head draws of its issues after its name.
String issuesInHead(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byType(ChatNameWithIssues),
        matching: find.textContaining('#'),
      ),
    )
    .data!;

/// Whether the open chat's head draws its name whole.
bool nameWhole(WidgetTester tester, String name) {
  final words = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.descendant(of: find.byType(ChatName), matching: find.text(name)),
      matching: find.byType(RichText),
    ),
  );
  return !words.didExceedMaxLines &&
      words.size.width >= words.getMaxIntrinsicWidth(double.infinity);
}

/// The shell page's chats at rest, Search started on [issues].
List<Chat> searchOn(List<int> issues) => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.search.id ? chat.copyWith(issues: issues) : chat,
];

void main() {
  testWidgets(
    'Given Search open, '
    "when its name in the header is clicked, "
    'then the next frame has a field in its place, the name in it, selected.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await queue.showChat(tester, ChatState.search.id);

      await tester.tap(
        find.descendant(
          of: find.byType(ChatName),
          matching: find.text('Search'),
        ),
      );
      await tester.pump();

      final field = tester.widget<EditableText>(nameField).controller.value;
      expect(field.text, 'Search');
      expect(
        field.selection,
        TextSelection(baseOffset: 0, extentOffset: 'Search'.length),
      );
    },
  );

  testWidgets("Given Search's name in its field, "
      'when another name is typed and Enter pressed, '
      'then the server is asked to name Search so.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );

    await keep(tester, 'Search empty state');

    expect(backend.renamed, [(ChatState.search.id, 'Search empty state')]);
  });

  testWidgets("Given Search's name in its field, "
      'when another name is typed and Enter pressed, '
      'then the header and the row show the new name.', (tester) async {
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: FakeBackend(chats: ChatState.atRest),
    );

    await keep(tester, 'Search empty state');

    expect(nameField, findsNothing);
    expect(fresh.inChatArea('Search empty state'), findsOneWidget);
    expect(rowName(tester, ChatState.search.id), 'Search empty state');
  });

  testWidgets("Given Search's name in its field, "
      'when another name is typed and Esc pressed, '
      'then nothing is renamed and the name shows as it was.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );

    await tester.enterText(nameField, 'Search empty state');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await deliver(tester);

    expect(backend.renamed, isEmpty);
    expect(nameField, findsNothing);
    expect(fresh.inChatArea('Search'), findsOneWidget);
  });

  testWidgets("Given Search's name in its field, "
      'when another name is typed and the composer is clicked, '
      'then the server is asked to name Search so.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );

    await tester.enterText(nameField, 'Search empty state');
    await tester.tap(fresh.field);
    await deliver(tester);

    expect(backend.renamed, [(ChatState.search.id, 'Search empty state')]);
  });

  testWidgets("Given Search's name in its field, "
      'when it is kept as it was, '
      'then nothing is renamed.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );

    await keep(tester, 'Search');

    expect(backend.renamed, isEmpty);
  });

  testWidgets(
    "Given Search's name in its field, untouched, and its agent retitling it Search results implemented, "
    'when Enter is pressed, '
    'then nothing is renamed.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      backend.chats = [
        for (final chat in ChatState.atRest)
          chat.id == ChatState.search.id
              ? chat.copyWith(name: 'Search results implemented')
              : chat,
      ];
      await deliver(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);

      expect(backend.renamed, isEmpty);
    },
  );

  testWidgets('Given Search renamed First, its field open again, '
      'when Search is typed and the composer is clicked, '
      'then the server is asked to name it Search again.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );
    await keep(tester, 'First');
    await clickName(tester, 'First');

    await tester.enterText(nameField, 'Search');
    await tester.tap(fresh.field);
    await deliver(tester);

    expect(backend.renamed, [
      (ChatState.search.id, 'First'),
      (ChatState.search.id, 'Search'),
    ]);
  });

  testWidgets('Given Search renamed First, its field open again, '
      'when the composer is clicked, '
      'then nothing more is renamed.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );
    await keep(tester, 'First');
    await clickName(tester, 'First');

    await tester.tap(fresh.field);
    await deliver(tester);

    expect(backend.renamed, [(ChatState.search.id, 'First')]);
  });

  testWidgets("Given Search's name in its field, "
      'when a name with runs of spaces around and in it is kept, '
      'then the server is asked for it with one space in each run, trimmed.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );

    await keep(tester, '  Search   empty  state ');

    expect(backend.renamed, [(ChatState.search.id, 'Search empty state')]);
  });

  testWidgets(
    'Given Search named Search by you, over its agent\'s title Search: empty state, '
    'when its field is kept empty, '
    "then the server clears its name and the header shows its agent's title.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        titles: {ChatState.search.id: 'Search: empty state'},
      );
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );

      await keep(tester, '');

      expect(backend.renamed, [(ChatState.search.id, null)]);
      expect(fresh.inChatArea('Search: empty state'), findsOneWidget);
    },
  );

  testWidgets('Given a server that refuses renames and Search open, '
      'when another name is kept for it, '
      'then the header shows Search again.', (tester) async {
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: RefusesRenames(chats: ChatState.atRest),
    );

    await keep(tester, 'Search empty state');

    expect(fresh.inChatArea('Search empty state'), findsNothing);
    expect(fresh.inChatArea('Search'), findsOneWidget);
  });

  testWidgets(
    'Given a server that takes renames only later and Search open, '
    'when another name is kept for it, '
    "then the header and the list's row show the new name before the server takes it (A426).",
    (tester) async {
      final backend = HeldRenames(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );

      await keep(tester, 'Search empty state');

      expect(fresh.inChatArea('Search empty state'), findsOneWidget);
      expect(rowName(tester, ChatState.search.id), 'Search empty state');
    },
  );

  testWidgets(
    'Given First and then Second kept for Search, both waiting on the server, '
    'when the server refuses First, '
    'then the header shows Second.',
    (tester) async {
      final backend = HeldRenames(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Second');

      backend.asked.first.answer.completeError(const Refused('Refused.'));
      await deliver(tester);

      expect(fresh.inChatArea('Second'), findsOneWidget);
    },
  );

  testWidgets(
    'Given First and then Second kept for Search, both waiting on the server, '
    "when the server takes First and Search's row brings it, "
    'then the header shows Second.',
    (tester) async {
      final backend = HeldRenames(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Second');

      backend.asked.first.answer.complete();
      await deliver(tester);

      expect(fresh.inChatArea('Second'), findsOneWidget);
    },
  );

  testWidgets(
    'Given First and then Search kept for Search, both waiting on the server, its row still saying Search, '
    'when the server takes First and the row brings it, '
    'then the header shows Search.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Search');

      backend.asked.first.answer.complete();
      backend.chats = named(ChatState.search.id, 'First');
      await deliver(tester);

      expect(shownName(tester), 'Search');
    },
  );

  testWidgets(
    'Given First and then Search kept for Search, both waiting on the server, its row still saying Search, '
    'when the server takes Search, and then the row brings First, '
    'then the header shows Search.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Search');

      backend.asked.last.answer.complete();
      await deliver(tester);
      backend.chats = named(ChatState.search.id, 'First');
      await deliver(tester);

      expect(shownName(tester), 'Search');
    },
  );

  testWidgets(
    'Given Search cleared, and then First and Search kept for it, all waiting on the server, its row still saying Search, '
    "when the server refuses First and takes Search, and then the row brings the agent's title the clearing gave it, "
    'then the header shows Search.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, '');
      await clickName(tester, 'Search');
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Search');

      backend.asked[1].answer.completeError(const Refused('Refused.'));
      await deliver(tester);
      backend.asked.last.answer.complete();
      await deliver(tester);
      backend.chats = named(ChatState.search.id, 'Agent title');
      await deliver(tester);

      expect(shownName(tester), 'Search');
    },
  );

  testWidgets(
    "Given Search cleared and taken by the server, and the server listing every chat again with the agent's title, "
    "when First and then the title are kept for it, the server refuses First and takes the title, and another device's Theirs comes, "
    'then the header shows Theirs.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, '');
      backend.asked.single.answer.complete();
      await deliver(tester);
      backend.relist(named(ChatState.search.id, 'Agent title'));
      await deliver(tester);

      await clickName(tester, 'Agent title');
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Agent title');
      backend.asked[1].answer.completeError(const Refused('Refused.'));
      await deliver(tester);
      backend.asked.last.answer.complete();
      await deliver(tester);
      backend.chats = named(ChatState.search.id, 'Theirs');
      await deliver(tester);

      expect(shownName(tester), 'Theirs');
    },
  );

  testWidgets(
    'Given Search cleared, and then First and Search kept for it, all waiting on the server, its row still saying Search, '
    "when the server refuses First, takes Search and then the clearing, with no row for it, and another device's Theirs comes, "
    'then the header shows Theirs.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, '');
      await clickName(tester, 'Search');
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Search');

      backend.asked[1].answer.completeError(const Refused('Refused.'));
      await deliver(tester);
      backend.asked.last.answer.complete();
      await deliver(tester);
      backend.asked.first.answer.complete();
      await deliver(tester);
      backend.chats = named(ChatState.search.id, 'Theirs');
      await deliver(tester);

      expect(shownName(tester), 'Theirs');
    },
  );

  testWidgets(
    'Given First and then Second kept for Search, both taken by the server before their rows came, '
    'when the row brings First, and Second a frame later, '
    'then the header shows Second in both frames.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Second');
      backend.asked.first.answer.complete();
      backend.asked.last.answer.complete();
      await deliver(tester);

      backend.chats = named(ChatState.search.id, 'First');
      await deliver(tester);
      final first = shownName(tester);
      backend.chats = named(ChatState.search.id, 'Second');
      await deliver(tester);

      expect([first, shownName(tester)], ['Second', 'Second']);
    },
  );

  testWidgets('Given Mine kept for Search, waiting on the server, '
      "when its row brings Mine and then another device's Theirs in one frame, and the server takes Mine, "
      'then the header shows Theirs.', (tester) async {
    final backend = LateRows(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );
    await keep(tester, 'Mine');

    backend.chats = named(ChatState.search.id, 'Mine');
    backend.chats = named(ChatState.search.id, 'Theirs');
    await deliver(tester);
    backend.asked.single.answer.complete();
    await deliver(tester);

    expect(shownName(tester), 'Theirs');
  });

  testWidgets(
    'Given Mine kept for Search and taken by the server, its row not having brought it, '
    "when the server lists every chat again, Search's row with another device's Theirs, "
    'then the header shows Theirs.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'Mine');
      backend.asked.single.answer.complete();
      await deliver(tester);

      backend.relist(named(ChatState.search.id, 'Theirs'));
      await deliver(tester);

      expect(shownName(tester), 'Theirs');
    },
  );

  testWidgets(
    'Given First and then Search kept for Search, First refused, its row still saying Search, '
    "when the server takes Search and another device's Theirs comes, "
    'then the header shows Theirs.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Search');
      backend.asked.first.answer.completeError(const Refused('Refused.'));
      await deliver(tester);

      backend.asked.last.answer.complete();
      await deliver(tester);
      backend.chats = named(ChatState.search.id, 'Theirs');
      await deliver(tester);

      expect(shownName(tester), 'Theirs');
    },
  );

  testWidgets(
    'Given First and then Search kept for Search, First refused, its row still saying Search, '
    "when the server lists every chat again with Search, takes Search, and another device's Theirs comes, "
    'then the header shows Theirs.',
    (tester) async {
      final backend = LateRows(chats: ChatState.atRest);
      await openNameField(
        tester,
        ChatState.search.id,
        name: 'Search',
        backend: backend,
      );
      await keep(tester, 'First');
      await clickName(tester, 'First');
      await keep(tester, 'Search');
      backend.asked.first.answer.completeError(const Refused('Refused.'));
      await deliver(tester);

      backend.relist(named(ChatState.search.id, 'Search'));
      await deliver(tester);
      backend.asked.last.answer.complete();
      await deliver(tester);
      backend.chats = named(ChatState.search.id, 'Theirs');
      await deliver(tester);

      expect(shownName(tester), 'Theirs');
    },
  );

  testWidgets('Given Mine kept for Search, waiting on the server, '
      'when the window goes and then the server takes Mine, '
      'then nothing fails.', (tester) async {
    final backend = LateRows(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );
    await keep(tester, 'Mine');

    await tester.pumpWidget(const SizedBox.shrink());
    backend.asked.single.answer.complete();
    await deliver(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Given Mine kept for Search, waiting on the server, '
      'when the window goes and then the server refuses Mine, '
      'then nothing fails.', (tester) async {
    final backend = LateRows(chats: ChatState.atRest);
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: backend,
    );
    await keep(tester, 'Mine');

    await tester.pumpWidget(const SizedBox.shrink());
    backend.asked.single.answer.completeError(const Refused('Refused.'));
    await deliver(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Given First kept for Search, waiting on the server, '
      'when the name is clicked again, '
      'then its field holds First, selected.', (tester) async {
    await openNameField(
      tester,
      ChatState.search.id,
      name: 'Search',
      backend: HeldRenames(chats: ChatState.atRest),
    );
    await keep(tester, 'First');

    await clickName(tester, 'First');

    final field = tester.widget<EditableText>(nameField).controller.value;
    expect(field.text, 'First');
    expect(
      field.selection,
      TextSelection(baseOffset: 0, extentOffset: 'First'.length),
    );
  });

  testWidgets('Given Search open on the desktop, '
      'when the pointer rests on its name, '
      'then its tip says Rename, naming F2.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await queue.showChat(tester, ChatState.search.id);
    final name = find.descendant(
      of: find.byType(ChatName),
      matching: find.text('Search'),
    );

    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);
    await pointer.moveTo(tester.getCenter(name));
    await settle(tester);

    expect(tipSays(name, 'Rename', keys: 'F2'), findsOneWidget);
  });

  testWidgets('Given a chat its agent has not titled yet, '
      'when its name is clicked, '
      'then its field starts empty.', (tester) async {
    final chat = Chat(
      id: const ChatId(61),
      name: 'New chat',
      titled: false,
      project: 'Larch',
      folder: '~/code/Larch',
      latestAt: ChatState.drawnAt,
      seed: 'a61x',
    );
    await openNameField(
      tester,
      chat.id,
      name: 'New chat',
      backend: FakeBackend(chats: [...ChatState.atRest, chat]),
    );

    expect(tester.widget<EditableText>(nameField).controller.text, isEmpty);
  });

  testWidgets('Given a new chat before its first message, '
      'when New chat in its header is clicked, '
      'then its name turns into its field, empty.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await queue.showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await settle(tester);

    await tester.tap(fresh.inChatArea('New chat'));
    await tester.pump();

    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byType(NewChatName),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      isEmpty,
    );
  });

  // A member's name is its team's, its coordinator's address for it, so
  // its head has no field to rename it (L232; the coordinator's call, A).
  // The owner, 2026-11-26: "Seems a bad reference that also appears
  // when I open their chats".
  testWidgets("Given the reviewer's chat open, "
      'when its team name in the head is clicked, '
      'then no field opens, and its team name stays (L232).', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await queue.showChat(tester, TeamState.reviewer.id);

    await tester.tap(fresh.inChatArea('reviewer'));
    await tester.pump();

    expect(
      (
        field: nameField.evaluate().length,
        name: fresh.inChatArea('reviewer').evaluate().length,
      ),
      (field: 0, name: 1),
    );
  });

  testWidgets('Given Search started on #5921 and #5928, '
      'when it opens in a desktop window, '
      "then its head names both after its name (A400's answer 4).", (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: searchOn([5921, 5928])));

    await queue.showChat(tester, ChatState.search.id);
    await settle(tester);

    expect(
      (issues: issuesInHead(tester), name: nameWhole(tester, 'Search')),
      (issues: '#5921, #5928', name: true),
    );
  });

  testWidgets(
    'Given Search started on 14 issues, #5921 the oldest, more than its head holds, '
    'when it opens in a desktop window, '
    'then its head names #5921 and 13 more after its whole name (A400, round 2, answer 1).',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: searchOn([
            for (var number = 5921; number < 5935; number++) number,
          ]),
        ),
      );

      await queue.showChat(tester, ChatState.search.id);
      await settle(tester);

      expect(
        (issues: issuesInHead(tester), name: nameWhole(tester, 'Search')),
        (issues: '#5921 +13', name: true),
      );
    },
  );
}
