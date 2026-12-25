import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [Table] that only lays a row out, as a chat's in the list: its name over
/// its line, and at their ends its time over its team's faces. Screen readers
/// hear its words as the row's own, one column after another, the name and
/// the line before the time (L635). A [Table] tells them of rows and cells,
/// and leaves out a word that reaches past its cell's top, as a name does.
class LayoutTable extends Table {
  LayoutTable({
    super.key,
    super.columnWidths,
    super.defaultVerticalAlignment,
    super.children,
  });

  @override
  RenderTable createRenderObject(BuildContext context) => _RenderLayoutTable(
    columns: children.isEmpty ? 0 : children.first.children.length,
    rows: children.length,
    columnWidths: columnWidths,
    defaultColumnWidth: defaultColumnWidth,
    textDirection: textDirection ?? Directionality.of(context),
    configuration: createLocalImageConfiguration(context),
    defaultVerticalAlignment: defaultVerticalAlignment,
    textBaseline: textBaseline,
  );
}

class _RenderLayoutTable extends RenderTable {
  _RenderLayoutTable({
    super.columns,
    super.rows,
    super.columnWidths,
    super.defaultColumnWidth,
    required super.textDirection,
    super.configuration,
    super.defaultVerticalAlignment,
    super.textBaseline,
  });

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..role = SemanticsRole.none
      ..isSemanticBoundary = false
      ..explicitChildNodes = false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (var each = 0; each < columns; each++) {
      column(each).forEach(visitor);
    }
  }
}
