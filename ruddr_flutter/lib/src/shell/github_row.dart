import 'package:flutter/widgets.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import 'message_text.dart' show gitHubTitleSpans;

// What the rows of a project's PRs, its Issues and what you haven't posted
// say alike (A400, A398; design pages 106 and 122's `.ir`, and on the phone
// pages 120's and 122's `.ppr`): the title, the number with its author, and
// the time.

/// A row's title, its code spans drawn as code, on one line.
class GitHubRowTitle extends StatelessWidget {
  const GitHubRowTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final size = phone ? Sizes.phone.rowName : 13.5;
    return Text.rich(
      TextSpan(
        children: gitHubTitleSpans(title, palette: palette, fontSize: size),
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        height: phone ? null : 17 / 13.5,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
    );
  }
}

/// A row's number, then its author, [by], where it's known, and where Find
/// matched it, [found], muted, on one line.
class GitHubRowByline extends StatelessWidget {
  const GitHubRowByline({
    super.key,
    required this.number,
    required this.by,
    this.found,
  });

  final int number;
  final String? by;
  final String? found;

  /// The type of a row's second line, on this device.
  static double sizeOn(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? 13 : 12.7;

  /// How tall that line stands, for its type; the type's own on the phone.
  static double? heightOn(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? null : 18 / 12.7;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '#$number',
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: phone ? 12.5 : 12,
              fontWeight: FontWeight.w500,
              color: palette.ink2,
            ),
          ),
          if (by case final by?) TextSpan(text: ' · $by'),
          if (found case final found?) TextSpan(text: ' · $found'),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: sizeOn(context),
        height: heightOn(context),
        color: palette.ink3,
      ),
    );
  }
}

/// Who wrote a comment of GitHub's, as its head says it in a review's thread,
/// in its Conversation and on an issue (L719): `You` for [yours], else
/// [login].
String commentWho(String login, {required bool yours}) => yours ? 'You' : login;

/// A row's time, [words], in the code's type.
class GitHubRowTime extends StatelessWidget {
  const GitHubRowTime(this.words, {super.key});

  /// How wide the desktop's column of it stands: its longest, `59 min`.
  static const width = 44.0;

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    maxLines: 1,
    softWrap: false,
    style: TextStyle(
      fontFamily: Fonts.mono,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: FormFactor.of(context) == FormFactor.phone ? 12.5 : 12,
      color: Palette.of(context).ink3,
    ),
  );
}
