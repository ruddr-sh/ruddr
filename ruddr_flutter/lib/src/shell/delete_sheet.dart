import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/ask_once.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/room_to_come.dart';

// Delete's question, a chat's and a project's alike (agents.md, *Delete*, *A
// project you're done with*): what Ruddr forgets, and what stays.

/// What Delete asks: its title, what Ruddr forgets, with what's on its way
/// at its longest whose [room] it keeps until it comes ([RoomToCome]), what
/// stays, and whether its Delete [waits], off, for what it is yet to say.
typedef Deletion = ({
  String title,
  String forgets,
  String stays,
  String? room,
  bool waits,
});

/// Delete's sheet, opening as [asked] changes from where it stands, which
/// takes no room. On the phone it asks at the screen's centre, over the
/// whole screen dimmed, as everything that can't be undone does there
/// ([AskOnce]; phone.md, *Unpair*; L538), with its words and its Delete,
/// and goes once what it asks of is gone, as it stood.
class DeleteSheetPopover extends HookConsumerWidget {
  const DeleteSheetPopover({
    super.key,
    required this.asksOf,
    required this.onDelete,
    required this.asked,
    this.onOpen,
  });

  /// What it asks, as [ref] reads it; null once what it asks of is gone.
  final Deletion? Function(WidgetRef ref) asksOf;

  /// Deletes it.
  final void Function(WidgetRef ref) onDelete;

  final int asked;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = useRef<Deletion?>(null);
    if (FormFactor.of(context) != FormFactor.phone) {
      return Popover(
        sheetWidth: DeleteSheet.width,
        openOn: asked,
        onOpen: onOpen,
        anchor: (context, toggle) => const SizedBox.shrink(),
        panel: (context, close) =>
            DeleteSheet(asksOf: asksOf, onDelete: onDelete, close: close),
      );
    }
    final now = asksOf(ref);
    final asks = last.value = now ?? last.value;
    if (asks == null) return const SizedBox.shrink();
    return AskOnce(
      title: asks.title,
      words: asks.forgets,
      room: asks.room,
      waits: asks.waits,
      more: asks.stays,
      yes: 'Delete',
      openOn: asked,
      closeOn: now == null,
      onOpen: onOpen,
      onYes: () {
        onDelete(ref);
        return null;
      },
      anchor: (context, ask) => const SizedBox.shrink(),
    );
  }
}

/// Delete's sheet (design page 17, delete; design page 133, *A project
/// you're done with*): what Ruddr forgets and what stays, as [asksOf] reads
/// it; Cancel, and Delete on the negative, which forgets it. It closes once
/// what it asks of is gone.
class DeleteSheet extends ConsumerWidget {
  const DeleteSheet({
    super.key,
    required this.asksOf,
    required this.onDelete,
    required this.close,
  });

  final Deletion? Function(WidgetRef ref) asksOf;
  final void Function(WidgetRef ref) onDelete;
  final VoidCallback close;

  /// How wide it is over the window, as drawn.
  static const width = 520.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final asks = asksOf(ref);
    if (asks == null) return const SizedBox.shrink();
    final (:title, :forgets, :stays, :room, :waits) = asks;
    final phone = Popover.inSheet(context);
    final lead = TextStyle(
      fontSize: FontSizes.s,
      height: 1.5,
      color: palette.ink3,
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(glyph: Glyphs.trash, title: title),
          RoomToCome(forgets, room: room, style: lead),
          Text(stays, style: lead),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FootButtons(
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: close,
                ),
                Button(
                  label: 'Delete',
                  firstClickOnly: true,
                  look: ButtonLook.negative,
                  tall: phone,
                  onPressed: waits
                      ? null
                      : () {
                          close();
                          onDelete(ref);
                        },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
