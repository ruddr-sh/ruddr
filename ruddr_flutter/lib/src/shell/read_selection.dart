import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/palette.dart';
import 'open_chat.dart';
import 'search_engine.dart';

/// [child], what you read, its words selectable throughout (the owner,
/// 2026-11-15, L144; chat.md, *Every message's text is selectable*): by a
/// drag or a double click on the desktop, a long press on the phone, with
/// the platform's own handles, in the page's selection (`--accent-soft`).
/// Its menu offers Search beside Copy (live.md, *A new page*), the results
/// a live page of [chat], else of the chat open.
///
/// A row, a chip or a button in it keeps its press and its words out of a
/// selection (`Unselected`).
class ReadSelection extends HookConsumerWidget {
  const ReadSelection({super.key, this.chat, required this.child});

  /// The chat whose live page Search's results open as, when not the chat
  /// open.
  final ChatId? chat;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The words selected in it, which Search beside Copy searches (L119).
    final selected = useRef('');
    return DefaultSelectionStyle.merge(
      selectionColor: Palette.of(context).accentSoft,
      child: SelectionArea(
        onSelectionChanged: (content) =>
            selected.value = content?.plainText ?? '',
        contextMenuBuilder: (context, area) =>
            AdaptiveTextSelectionToolbar.buttonItems(
              anchors: area.contextMenuAnchors,
              buttonItems: withSearch(
                area.contextMenuButtonItems,
                selected: selected.value,
                onSearch: () {
                  area.hideToolbar();
                  searchSelected(
                    ref,
                    selected.value,
                    chat: chat ?? ref.read(openChatProvider)?.id,
                  );
                },
              ),
            ),
        child: child,
      ),
    );
  }
}
