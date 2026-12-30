import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/code_grammar.dart' show codeLanguages, grammarOfFence;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/head_link.dart';
import '../widgets/popover.dart';
import 'find_field.dart';

/// A code block's [language] in the corner of its ground, where you type in its
/// page (docs.md, *You type into the page*; A759): faint words, on which a click
/// opens the languages the app can colour, with a box to find one or to type any
/// other. A pick tells [onPicked], and [onOpen] hears it open and close.
class CodeLanguage extends HookWidget {
  const CodeLanguage({
    super.key,
    required this.language,
    required this.onPicked,
    this.onOpen,
  });

  /// As the block's fence names it; none for a block of no language.
  final String? language;
  final ValueChanged<String> onPicked;
  final ValueChanged<bool>? onOpen;

  /// What the corner of a block with no language says.
  static const none = 'Language';

  /// Its words' size, which its place in the corner is told by.
  static const style = TextStyle(
    fontFamily: Fonts.ui,
    fontFamilyFallback: Fonts.fallback,
    fontSize: 11,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final opened = useState(false);
    return Popover(
      toEnd: true,
      gap: 4,
      onOpen: (open) {
        opened.value = open;
        onOpen?.call(open);
      },
      anchor: (context, toggle) => HeadLink(
        label: "The code's language, ${language ?? 'none'}",
        open: opened.value,
        onPressed: toggle,
        child: Text(
          language ?? none,
          style: style.copyWith(color: palette.ink4),
        ),
      ),
      panel: (context, close) => _Languages(
        language: language,
        onLeave: close,
        onPicked: (picked) {
          close();
          onPicked(picked);
        },
      ),
    );
  }
}

/// The languages the app can colour, by their names, the block's own [language]
/// checked, under a box that finds among them as you type; and what you typed
/// itself, where it names none of them.
class _Languages extends HookWidget {
  const _Languages({
    required this.language,
    required this.onLeave,
    required this.onPicked,
  });

  final String? language;
  final VoidCallback onLeave;
  final ValueChanged<String> onPicked;

  static const _width = 220.0;
  static const _box = 30.0;

  @override
  Widget build(BuildContext context) {
    final typed = useState('');
    final words = typed.value.trim();
    final chosen = switch (language) {
      final language? => grammarOfFence(language),
      null => null,
    };
    final found = [
      for (final each in codeLanguages)
        if (findsIn(words, [each.name, each.id])) each,
    ];
    // One the app has no colours for, as a fence may name any that isn't more of
    // the fence itself.
    final other =
        RegExp(r'^[^\s`~][^\s`]*$').hasMatch(words) &&
            grammarOfFence(words) == null
        ? words
        : null;
    final first = found.firstOrNull?.id ?? other;
    return MenuPanel(
      width: _width,
      children: [
        CallbackShortcuts(
          bindings: {
            for (final key in [
              LogicalKeyboardKey.enter,
              LogicalKeyboardKey.numpadEnter,
            ])
              SingleActivator(key): () {
                if (words.isNotEmpty && first != null) {
                  onPicked(grammarOfFence(words) ?? first);
                }
              },
          },
          child: FindField.inPlace(
            hint: 'Find or type a language',
            text: typed.value,
            onChanged: (text) => typed.value = text,
            onLeave: onLeave,
            leaveLabel: 'Close',
            height: _box,
          ),
        ),
        GlideColumn(
          children: [
            for (final (:id, :name) in found)
              KeyedSubtree(
                key: ValueKey(id),
                child: MenuItem(
                  label: name,
                  chosen: id == chosen,
                  onTap: () => onPicked(id),
                ),
              ),
            if (other != null)
              KeyedSubtree(
                key: const ValueKey(('other',)),
                child: MenuItem(
                  label: other,
                  detail: 'No colours',
                  onTap: () => onPicked(other),
                ),
              ),
            if (found.isEmpty && other == null)
              const MenuItem.line(
                key: ValueKey(('none',)),
                label: 'No results',
              ),
          ],
        ),
      ],
    );
  }
}
