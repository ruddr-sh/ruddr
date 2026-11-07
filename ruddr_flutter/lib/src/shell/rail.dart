import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import 'empty_states.dart';

/// The rail: its header, then Needs you, then every chat. This round's header
/// holds Chats alone: Projects, the bell and the filter come with what backs
/// them.
class Rail extends ConsumerWidget {
  const Rail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // The first list shows at once; only what changes after it moves.
    final chats = ref.watch(chatsProvider).value;
    return Container(
      width: 272,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(right: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Chats',
                  style: TextStyle(
                    fontSize: FontSizes.m,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          if (chats != null)
            Fold(
              child: chats.any((chat) => chat.needsYou)
                  ? const _NeedsYou()
                  : EmptyStates.needsYou(context),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// Needs you: what blocks an agent until you answer, set off from the chats
/// below by a line.
class _NeedsYou extends StatelessWidget {
  const _NeedsYou();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
          child: Text(
            'Needs you'.toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w600,
              height: 1.3,
              letterSpacing: .08 * FontSizes.xs,
              color: palette.ink3,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          height: 1,
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          color: palette.line,
        ),
        const SizedBox(height: 2),
      ],
    );
  }
}
