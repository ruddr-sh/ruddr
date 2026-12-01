import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';

import '../support/phone.dart';

// A scroll keeps what it scrolls as its bars change (polish.md, *13*): the
// rail's one list goes from Chats, where nothing parts it from the head, to
// a project's views, which a line parts from it, and its rows keep their
// state to glide to their places (motion.md, *Rail views*).

/// Something that keeps a state of its own, as a list's row does.
class _Kept extends StatefulWidget {
  const _Kept();

  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> {
  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

/// A scroll with its bars at [bars], over [_Kept].
Widget _scroll(BarsAt bars) => SizedBox(
  height: 200,
  child: GlideScrollView(bars: bars, child: const _Kept()),
);

void main() {
  testWidgets('Given a scroll with its bars at its head, '
      'when its bars change to none, '
      'then what it scrolls keeps its state.', (tester) async {
    await pumpFrame(tester, _scroll(BarsAt.head));
    final before = tester.state(find.byType(_Kept));

    await pumpFrame(tester, _scroll(BarsAt.none));

    expect(tester.state(find.byType(_Kept)), same(before));
  });
}
