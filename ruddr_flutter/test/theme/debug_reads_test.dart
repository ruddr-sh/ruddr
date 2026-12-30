import 'package:flutter_test/flutter_test.dart';

import '../support/debug_reads.dart';

// A member of Flutter's whose name starts with debug says nothing in a
// release build, so the app reads one only inside an assert (L746).

void main() {
  test("Given a widget's code that asks debugIsActive outside an assert, "
      'when the guard reads it, '
      'then it names the file, the line and debugIsActive.', () {
    const source = '''
bool gone(Element at) {
  // Its place is read as its view goes.
  return !at.debugIsActive;
}
''';

    final found = debugReadsIn('lib/src/widgets/place.dart', source);

    expect(found, ['lib/src/widgets/place.dart:3: debugIsActive']);
  });

  test("Given a widget's code that asks debugIsActive inside an assert, "
      'when the guard reads it, '
      'then it names nothing.', () {
    const source = '''
bool gone(Element at) {
  var gone = false;
  assert(() {
    gone = !(at.debugIsActive);
    return true;
  }());
  return gone;
}
''';

    final found = debugReadsIn('lib/src/widgets/place.dart', source);

    expect(found, isEmpty);
  });

  test(
    "Given a widget's code that asks debugDoingLayout after an assert whose words hold a bracket, "
    'when the guard reads it, '
    'then it names the file, the line and debugDoingLayout.',
    () {
      const source = '''
bool laying(PipelineOwner owner) {
  assert(owner.rootNode != null, 'No root (yet');
  return owner.debugDoingLayout;
}
''';

      final found = debugReadsIn('lib/src/widgets/place.dart', source);

      expect(found, ['lib/src/widgets/place.dart:3: debugDoingLayout']);
    },
  );

  test("Given a widget's code that says debugIsActive's value among words, "
      'when the guard reads it, '
      'then it names the file, the line and debugIsActive.', () {
    const source = r'''
String words(Element at) => 'Active: ${at.debugIsActive}';
''';

    final found = debugReadsIn('lib/src/widgets/place.dart', source);

    expect(found, ['lib/src/widgets/place.dart:1: debugIsActive']);
  });

  test(
    "Given a widget's code that only names debugIsActive in a comment and in words, "
    'when the guard reads it, '
    'then it names nothing.',
    () {
      const source = '''
/// Never [Element.debugIsActive].
const rule = 'debugIsActive is false in a release';
''';

      final found = debugReadsIn('lib/src/widgets/place.dart', source);

      expect(found, isEmpty);
    },
  );

  test(
    "Given a widget's code that writes to debugPrint, and names a node by debugLabel, a provider by debugName and a gesture by debugOwner, "
    'when the guard reads it, '
    'then it names nothing.',
    () {
      const source = '''
class Keys extends FocusNode {
  Keys({super.debugLabel});
}

final keys = provider((ref) => Keys(debugLabel: label), debugName: debugName);
final tap = TapGestureRecognizer(debugOwner: debugOwner);
void say(Object error) => debugPrint('It failed: \$error');
''';

      final found = debugReadsIn('lib/src/widgets/keys.dart', source);

      expect(found, isEmpty);
    },
  );

  test(
    "Given a widget's code that overrides debugFillProperties, debugVisitOnstageChildren and debugTypicalAncestorWidgetClass, "
    'when the guard reads it, '
    'then it names nothing.',
    () {
      const source = '''
  @override
  Type get debugTypicalAncestorWidgetClass => Row;

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) =>
      super.debugVisitOnstageChildren(visitor);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
  }
''';

      final found = debugReadsIn('lib/src/widgets/row.dart', source);

      expect(found, isEmpty);
    },
  );

  test(
    "Given an app's code that gives debugShowCheckedModeBanner to its MaterialApp and reads debugDefaultTargetPlatformOverride, "
    'when the guard reads it, '
    'then it names nothing.',
    () {
      const source = '''
final app = MaterialApp(debugShowCheckedModeBanner: false);
final platform = debugDefaultTargetPlatformOverride ?? defaultTargetPlatform;
''';

      final found = debugReadsIn('lib/src/app.dart', source);

      expect(found, isEmpty);
    },
  );

  test(
    "Given a widget's code whose own _debugLaying reads debugActiveLayout, asked only inside an assert, "
    'when the guard reads it, '
    'then it names nothing.',
    () {
      const source = '''
bool _debugLaying() {
  final laying = RenderObject.debugActiveLayout;
  return laying != null && laying.debugDoingThisLayout;
}

bool get _debugStill => RenderObject.debugActiveLayout == null;

void change() {
  assert(_debugLaying() || _debugStill);
}
''';

      final found = debugReadsIn('lib/src/widgets/rows.dart', source);

      expect(found, isEmpty);
    },
  );

  test(
    "Given a widget's code that asks its own _debugLaying outside an assert, "
    'when the guard reads it, '
    'then it names the file, the line and _debugLaying.',
    () {
      const source = '''
bool _debugLaying() => RenderObject.debugActiveLayout != null;

void change() {
  if (_debugLaying()) return;
  markNeedsLayout();
}
''';

      final found = debugReadsIn('lib/src/widgets/rows.dart', source);

      expect(found, ['lib/src/widgets/rows.dart:4: _debugLaying']);
    },
  );

  test("Given the app's code in lib, "
      'when the guard reads it, '
      'then no debug-only member is read outside an assert.', () {
    final found = debugReadsInLib();

    expect(found, isEmpty);
  });
}
