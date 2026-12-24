import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

/// The ground the list of chats draws under its selected row: where it
/// stands in the window, and how opaque it is, from 0 to 1; null while the
/// list draws none.
({Rect rect, double opacity})? rowSelectionOf(WidgetTester tester) {
  final lists = <RenderObject>{
    for (final element
        in find
            .descendant(
              of: find.byType(ChatList),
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
