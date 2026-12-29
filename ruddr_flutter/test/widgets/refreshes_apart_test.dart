import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Riverpod's check that nothing changes a provider as the tree builds asks for
// a frame at every change, in a debug build alone.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member
import 'package:flutter_riverpod/src/internals.dart'
    show debugCanModifyProviders;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ToolCall, ToolKind;
import 'package:ruddr_flutter/src/widgets/refreshes_apart.dart';

import '../support/app.dart' show showChat;
import '../support/fixtures.dart';
import '../support/machine.dart' show showDesktop;
import '../support/motion.dart' show framesAskedOver, settle;

// News that shows nowhere asks for no frame (A623): the providers are worked
// out as it comes, and only a widget that changed asks for one.

/// A number the server tells, and whether it's even, which a widget reads
/// from it.
class _Told extends Notifier<int> {
  @override
  int build() => 0;

  void tell(int number) => state = number;
}

final _told = NotifierProvider<_Told, int>(_Told.new);
final _even = Provider<bool>((ref) => ref.watch(_told).isEven);

/// Even or Odd, as [_even] says, in an app whose providers are worked out
/// apart from its frames.
Future<ProviderContainer> _showEven(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: RefreshesApart(
        child: Consumer(
          builder: (context, ref, _) => Text(
            ref.watch(_even) ? 'Even' : 'Odd',
            textDirection: TextDirection.ltr,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  _asARelease();
  return container;
}

/// Has the providers change as a release's do, whose build has no such check:
/// the scope of the next test sets its own.
void _asARelease() => debugCanModifyProviders = null;

/// How many times [word] shows.
int _shown(String word) => find.text(word).evaluate().length;

void main() {
  testWidgets('Given Even shown for 0, '
      'when 2 is told, '
      'then no frame is asked for, and Even stands.', (tester) async {
    final container = await _showEven(tester);

    container.read(_told.notifier).tell(2);
    await tester.idle();

    expect(
      (
        asked: tester.binding.hasScheduledFrame,
        even: container.read(_even),
        shown: _shown('Even'),
      ),
      (asked: false, even: true, shown: 1),
    );
  });

  testWidgets('Given Even shown for 0, '
      'when 1 is told, '
      'then Odd shows from the next frame.', (tester) async {
    final container = await _showEven(tester);

    container.read(_told.notifier).tell(1);
    await tester.idle();
    final asked = tester.binding.hasScheduledFrame;
    await tester.pump();

    expect((asked: asked, shown: _shown('Odd')), (asked: true, shown: 1));
  });

  testWidgets('Given Even shown for 0, and 2 told, '
      'when 4 is told in the same moment, and a second passes, '
      'then no frame is asked for, and Even stands.', (tester) async {
    final container = await _showEven(tester);
    container.read(_told.notifier).tell(2);
    await tester.idle();

    container.read(_told.notifier).tell(4);
    final asked = await framesAskedOver(tester, const Duration(seconds: 1));

    expect(
      (asked: asked, even: container.read(_even), shown: _shown('Even')),
      (asked: 0, even: true, shown: 1),
    );
  });

  testWidgets('Given Even shown for 0, and 2 told, '
      'when 3 is told in the same moment, and a second passes, '
      'then one frame is asked for, and Odd shows.', (tester) async {
    final container = await _showEven(tester);
    container.read(_told.notifier).tell(2);
    await tester.idle();

    container.read(_told.notifier).tell(3);
    final asked = await framesAskedOver(tester, const Duration(seconds: 1));

    expect((asked: asked, shown: _shown('Odd')), (asked: 1, shown: 1));
  });

  testWidgets('Given Even shown for 0, and 2 told, '
      'when 3 is told in the same moment, and something else then draws a frame, '
      'then Odd shows from that frame.', (tester) async {
    final container = await _showEven(tester);
    container.read(_told.notifier).tell(2);
    await tester.idle();

    container.read(_told.notifier).tell(3);
    tester.binding.scheduleFrame();
    await tester.pump();

    expect(find.text('Odd'), findsOneWidget);
  });

  testWidgets(
    'Given Design pages open on the desktop, nothing moving, and Search in the rail with its line, '
    "when Search's agent does a step the rail doesn't show, "
    'then no frame is asked for.',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.designPages, ChatState.search],
      );
      await showDesktop(tester, backend);
      await showChat(tester, ChatState.designPages.id);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      _asARelease();

      backend.write(ChatState.search.id, [
        ToolCall(
          id: 'unseen',
          at: DateTime(2026, 11, 6, 14, 28),
          name: 'Bash',
          kind: ToolKind.run,
          summary: 'dart analyze',
          running: true,
        ),
      ]);
      await tester.idle();

      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );
}
