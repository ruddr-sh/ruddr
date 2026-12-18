import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mermaid_core/mermaid_core.dart' as mermaid;
import 'package:mermaid_flutter/mermaid_flutter.dart'
    show FlutterTextMeasurer, ScenePainter;
import 'package:ruddr_flutter/src/theme/tokens.dart' show FontSizes, Fonts;

/// Mermaid blocks as agents write them in a message (A346), each its words
/// alone, without the fence around them.
abstract final class Diagrams {
  /// A flowchart of two groups, your desk and the server, a box's line to
  /// the other group dotted and labelled.
  static const twoGroups =
      'flowchart LR\n'
      '  subgraph desk [Your desk]\n'
      '    chat[Chat] --> page[Page]\n'
      '  end\n'
      '  subgraph server [The server]\n'
      '    store[(Store)] --> hooks[Hooks]\n'
      '  end\n'
      '  page -. reads .-> store\n';

  /// [twoGroups] asking for ELK in its front matter.
  static const twoGroupsOnElk =
      '---\n'
      'config:\n'
      '  layout: elk\n'
      '---\n'
      '$twoGroups';

  /// A flowchart whose second line's arrow leads nowhere.
  static const broken =
      'flowchart LR\n'
      '  chat -->\n';

  /// A sequence of the app sending and the server taking it.
  static const sending =
      'sequenceDiagram\n'
      '  App->>Server: send\n'
      '  Server-->>App: taken\n';

  /// [words] as a message's mermaid block, fenced.
  static String block(String words) => '```mermaid\n$words```';
}

/// The size [layout] lays [words] out at, in the app's type, as mermaid
/// measures it.
({double width, double height}) laidOutAt(
  String words,
  mermaid.MermaidLayout layout,
) {
  final size = mermaid.Mermaid(
    measurer: const FlutterTextMeasurer(),
    theme: mermaid.MermaidTheme.defaultTheme.copyWith(
      fontFamily: Fonts.ui,
      fontSize: FontSizes.s,
    ),
    appearance: mermaid.MermaidAppearance.classic,
    layout: layout,
  ).render(words).size;
  return (width: size.width, height: size.height);
}

/// [scene]'s size.
({double width, double height}) sizeOf(mermaid.RenderScene scene) =>
    (width: scene.size.width, height: scene.size.height);

/// Each diagram drawn: what paints its scene.
final Finder drawnDiagrams = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is ScenePainter,
);

/// The diagrams [within] draws, each as the scene it paints, in order.
List<mermaid.RenderScene> diagramsIn(WidgetTester tester, Finder within) => [
  for (final paint in tester.widgetList<CustomPaint>(
    find.descendant(of: within, matching: drawnDiagrams),
  ))
    (paint.painter! as ScenePainter).scene,
];

/// The groups [scene] draws around its boxes, by their ids.
Set<String?> groupsOf(mermaid.RenderScene scene) => {
  for (final group in _groupsIn(scene.nodes))
    if (group.role == mermaid.SceneGroupRole.cluster) group.id,
};

/// The colour [scene] draws the words [text] in, as Flutter's colour's
/// ARGB.
int? colourOfWords(mermaid.RenderScene scene, String text) {
  for (final node in _all(scene.nodes)) {
    if (node is mermaid.SceneText && node.text == text) return node.color.value;
  }
  return null;
}

Iterable<mermaid.SceneGroup> _groupsIn(List<mermaid.SceneNode> nodes) =>
    _all(nodes).whereType<mermaid.SceneGroup>();

Iterable<mermaid.SceneNode> _all(List<mermaid.SceneNode> nodes) sync* {
  for (final node in nodes) {
    yield node;
    if (node is mermaid.SceneGroup) yield* _all(node.children);
  }
}
