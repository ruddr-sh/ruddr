import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/routine.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_line.dart';
import 'chat_avatar.dart' show ChatAvatar;
import 'find_field.dart' show findsIn;
import 'list_groups.dart' show FoldChevron;
import 'project_view.dart' show TreeColumns, TreeFaces, TreeRowFrame;
import 'routines.dart' show routineWhen, showChatRoutine;
import 'time.dart';

// A project's routines, first in its Overview (A478; routines.md, *In its
// project*; design page 117 v2, `#project-part` and `#phone-project`): what
// its agents do by themselves, the next to run on top.

/// [routines], a project's, as its Overview has them: those whose name holds
/// what [find] looks for, or every one while it looks for nothing, the next
/// to run on top and those off last, each of these in the server's order.
List<Routine> overviewRoutines(List<Routine> routines, String find) {
  final found = [
    for (final routine in routines)
      if (find.trim().isEmpty || findsIn(find, [routine.name])) routine,
  ];
  // One just turned on has its next run still to come from the server: it
  // stands after those that say theirs, before those off.
  int place(Routine routine) => switch (routine) {
    Routine(active: false) => 2,
    Routine(nextAt: null) => 1,
    _ => 0,
  };
  // A list's sort keeps no order between two alike, so their places settle
  // it.
  final order = found.indexed.toList()
    ..sort((a, b) {
      final (:at, :by) = (at: place(a.$2), by: place(b.$2));
      if (at != by) return at.compareTo(by);
      if (at == 0) {
        final sooner = a.$2.nextAt!.compareTo(b.$2.nextAt!);
        if (sooner != 0) return sooner;
      }
      return a.$1.compareTo(b.$1);
    });
  return [for (final (_, routine) in order) routine];
}

/// [routine]'s row in its project's Overview (design page 117's `.pt-r.rt`),
/// in the tree's columns ([TreeColumns]): the clock, its name, when it runs
/// with its next run ([routineWhen]), and its chat's face and name, [chat]'s;
/// on the phone, its next run alone. A click opens the chat on it
/// ([showChatRoutine]).
class RoutineTreeRow extends HookConsumerWidget {
  const RoutineTreeRow({
    super.key,
    required this.routine,
    required this.chat,
    required this.name,
  });

  final Routine routine;
  final Chat chat;

  /// How wide its tree's widest name is ([TreeColumns.widestName]).
  final double name;

  /// Whether its tree hands it what it handed [other].
  bool handedAs(RoutineTreeRow other) =>
      routine == other.routine &&
      chat.drawsAs(other.chat) &&
      name == other.name;

  /// How wide its chat's name's column is, in a row with room for every
  /// column and in a narrower one.
  static const _chat = 154.0;
  static const _chatNarrow = 98.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final now = useTime(ref.watch(clockProvider), nextMidnight);
    final muted = TextStyle(color: palette.ink3);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = TreeColumns.at(
          constraints.maxWidth,
          name: name,
          phone: phone,
        );
        final under = TextSize.larger(context);
        final named = Text(
          routine.name,
          style: TreeColumns.nameType(
            false,
          ).copyWith(color: routine.active ? palette.ink : palette.ink3),
        );
        final when = WholeLine(
          child: Text(
            phone
                ? switch (routine) {
                    Routine(active: false) => 'off',
                    Routine(:final nextAt?) => nextRunShortLabel(
                      nextAt,
                      now,
                      hours,
                    ),
                    _ => '',
                  }
                : routineWhen(routine, now, hours),
            style: muted,
          ),
        );
        return TreeRowFrame(
          lead: Glyph(Glyphs.clock, size: 14, color: palette.ink3),
          member: false,
          faces: TreeFaces.overviewOf(context),
          height: under ? 44 : 28,
          lines: under ? 2 : 1,
          hangFrom: 0,
          ring: palette.page,
          onTap: () => showChatRoutine(ref, chat.id, routine.name),
          children: [
            // When it runs under its name where the phone's text is larger,
            // which leaves them no room side by side.
            if (under)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [named, when],
                ),
              )
            else ...[
              SizedBox(width: columns.name, child: named),
              const SizedBox(width: 10),
              Expanded(child: when),
            ],
            if (!phone) ...[
              const SizedBox(width: 10),
              ChatAvatar(chat: chat, size: 16, ring: palette.page),
              const SizedBox(width: 6),
              SizedBox(
                width: columns.wide ? _chat : _chatNarrow,
                child: Text(chat.name),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// "2 more" under a project's first routines, [count] of them, which opens
/// the rest under it, and folds them back.
class MoreRoutinesRow extends StatelessWidget {
  const MoreRoutinesRow({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      button: true,
      expanded: open,
      child: TreeRowFrame(
        lead: FoldChevron(open: open, size: 14, color: palette.ink3),
        member: false,
        faces: TreeFaces.overviewOf(context),
        height: 28,
        hangFrom: 0,
        ring: palette.page,
        onTap: onTap,
        children: [
          Expanded(
            child: Text('$count more', style: TextStyle(color: palette.ink3)),
          ),
        ],
      ),
    );
  }
}
