import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// A person from GitHub's face (review.md, *Threads inline*: "people from
/// GitHub keep their own faces"; S258): their avatar on GitHub, from [url],
/// a circle [size] across, with their initials ([githubInitialsOf] of
/// [login]) on the raised ground while it loads, once it fails, and for
/// one with no avatar (round 4's `.ia`). It says nothing to screen
/// readers: their login stands beside it.
class GitHubFace extends StatelessWidget {
  const GitHubFace({super.key, required this.login, this.url, this.size = 24});

  final String login;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final initials = Container(
      key: const ValueKey(#initials),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.hoverRaised,
      ),
      child: Text(
        githubInitialsOf(login),
        maxLines: 1,
        // As large as the face, whatever the text around it is.
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * .4,
          fontWeight: FontWeight.w600,
          height: 1,
          color: palette.ink2,
        ),
      ),
    );
    final url = this.url;
    return ExcludeSemantics(
      child: url == null || url.isEmpty
          ? initials
          : ClipOval(
              child: Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                // Its initials until its first frame comes.
                frameBuilder: (context, child, frame, synchronous) =>
                    frame == null && !synchronous ? initials : child,
                errorBuilder: (context, error, stack) => initials,
              ),
            ),
    );
  }
}

/// The initials a GitHub face shows for [login]: the first letters of its
/// first two parts, as `OC` for `octo-cat`, else its first two letters, as
/// `TV` for `tvaldez`, in capitals.
String githubInitialsOf(String login) {
  final parts = login
      .split(RegExp(r'[-_.\s]+'))
      .where((part) => part.isNotEmpty)
      .toList();
  final letters = switch (parts) {
    [] => '?',
    [final one] => one.length < 2 ? one : one.substring(0, 2),
    [final first, final second, ...] => '${first[0]}${second[0]}',
  };
  return letters.toUpperCase();
}
