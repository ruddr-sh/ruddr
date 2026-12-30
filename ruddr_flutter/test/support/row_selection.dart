import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

/// The ground the list of chats, or the one [within], draws under its selected
/// row: where it stands in the window, and how opaque it is, from 0 to 1; null
/// while the list draws none.
({Rect rect, double opacity})? rowSelectionOf(
  WidgetTester tester, {
  Finder? within,
}) {
  final lists = <RenderObject>{
    for (final element
        in find
            .descendant(
              of: within ?? find.byType(ChatList),
              matching: find.byType(GlideList),
            )
            .evaluate())
      element.renderObject!,
  };
  final list = lists.single;
  final selection = list as GlideSelection;
  final at = selection.drawnAt;
  return at == null
      ? null
      : (
          rect: MatrixUtils.transformRect(list.getTransformTo(null), at),
          opacity: selection.drawnOpacity,
        );
}
