import 'package:flutter/widgets.dart';

/// Gives an editable field its [label] on the same node as its value and
/// actions; none while it has a name of its own, as its hint's. It wraps the
/// field alike with a name and without, so that one that comes as you type,
/// where the hint stood, keeps the field as it is, its state too.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String? label;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(label: label, child: child),
  );
}
