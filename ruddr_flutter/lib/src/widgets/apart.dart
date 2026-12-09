import 'package:flutter/widgets.dart';

/// [child] in a box of [size], built, laid out and painted again apart from
/// what stands around it (A244): as what's in it builds again, such as an
/// avatar that steps 20 times a second while its agent works, or builds
/// again as its chat changes, it alone does, never the view around it.
///
/// Flutter lays a [LayoutBuilder] out again for any build under it, and a
/// layout paints again all the layer it stands in: in a view built by a
/// [LayoutBuilder], each of [child]'s builds would lay that view's out and
/// paint all of the view's layer again. So [child] stands under a
/// [LayoutBuilder] of its own, whose scope its builds stay in, in a box of
/// its size, where its layout stops, and in a layer of its own, where its
/// paint does.
class Apart extends StatelessWidget {
  const Apart({super.key, required this.size, required this.child});

  final Size size;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: size,
    child: RepaintBoundary(child: LayoutBuilder(builder: (_, _) => child)),
  );
}
