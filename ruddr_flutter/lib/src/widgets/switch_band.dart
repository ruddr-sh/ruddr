import 'package:flutter/widgets.dart';

/// A view's switch, [child], in a band of its own over what it shows, [side]
/// in from its edges, on the edge its views stand their content on, and
/// [room] under the head and over what it shows, as the review's list holds
/// its keys (A272; review.md, *Round 5*, *Code's switch*): Code's in a
/// chat's Code door and in a project's Code where its header can't hold it,
/// on Files' Find's and Work's rows' edge (L482), and a project's PRs'
/// lanes' where its header can't hold them, on their rows' (A385).
class SwitchBand extends StatelessWidget {
  const SwitchBand({super.key, required this.side, required this.child});

  /// How far in from the band's sides its switch stands.
  final double side;

  final Widget child;

  /// How far its switch stands under the head, and over what it shows.
  static const room = 12.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(side, room, side, room),
    child: Align(alignment: Alignment.centerLeft, child: child),
  );
}
