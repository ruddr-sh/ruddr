import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../shell/chat_name_test.dart' as desktop;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

/// The field that renames the chat on the phone's screen.
final nameField = find.descendant(
  of: find.descendant(
    of: find.byType(ChatScreen),
    matching: find.byType(ChatName),
  ),
  matching: find.byType(EditableText),
);

/// [name], the open chat's name in its app bar.
Finder appBarName(String name) =>
    find.descendant(of: find.byType(ChatName), matching: find.text(name));

void main() {
  testWidgets('Given Search open on the phone, '
      'when its name in the app bar is tapped and another kept, '
      'then the server is asked to name Search so.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    await tester.tap(appBarName('Search'));
    await tester.pump();
    await tester.enterText(nameField, 'Search empty state');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await deliver(tester);

    expect(backend.renamed, [(ChatState.search.id, 'Search empty state')]);
  });

  testWidgets(
    "Given Search's name in its field on the phone, "
    'when First is typed and its thread is touched, '
    'then the name is kept: the server is asked for First, and the field closes.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tester.tap(find.text('Search · Larch'));
      await settle(tester);
      await tester.tap(appBarName('Search'));
      await tester.pump();

      await tester.enterText(nameField, 'First');
      await tester.tap(find.byType(ThreadView));
      await deliver(tester);

      expect(backend.renamed, [(ChatState.search.id, 'First')]);
      expect(nameField, findsNothing);
    },
  );

  testWidgets("Given Search's row on the phone's Home, "
      'when it is tapped, '
      'then the name in its app bar has no tip.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    expect(appBarName('Search'), findsOneWidget);
    expect(
      find.ancestor(of: appBarName('Search'), matching: find.byType(Tip)),
      findsNothing,
    );
  });

  testWidgets(
    'Given Search started on issue #5921, '
    "when its row on the phone's Home is tapped, "
    "then its app bar names #5921 after its name, as the desktop's head does (A400's answer 4).",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: desktop.searchOn([5921])),
      );

      await tester.tap(find.text('Search · Larch'));
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(ChatScreen),
          matching: find.text('#5921'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Search started on five issues, #5921 the oldest, more than an app bar holds, '
    "when its row on the phone's Home is tapped, "
    'then its app bar names #5921 and 4 more after its whole name (A400, round 2, answer 1).',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: desktop.searchOn([5921, 5928, 5935, 5942, 5949]),
        ),
      );

      await tester.tap(find.text('Search · Larch'));
      await settle(tester);

      expect(
        (
          issues: desktop.issuesInHead(tester),
          name: desktop.nameWhole(tester, 'Search'),
        ),
        (issues: '#5921 +4', name: true),
      );
    },
  );
}
