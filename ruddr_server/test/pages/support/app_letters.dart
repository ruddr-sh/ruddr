import 'package:ruddr_client/page_kit.dart' show kitStyle;
import 'package:ruddr_server/src/pages/page_pictures.dart';

import '../../decisions/support/decision_world.dart' show chromiumPictures;

/// The app's letters, as the checkout has them (A633). The pages' tests alone
/// take them, and no part's check runs those: a part whose tests imported this
/// would read the app's fonts (tool/ci/parts.txt).
const appLetters = '../ruddr_flutter/assets/fonts';

/// The pages' pictures by this machine's Chromium ([chromiumPictures]), drawn
/// in the app's letters.
PagePictures letteredPictures({
  void Function(String message)? log,
  String kit = kitStyle,
}) => chromiumPictures(log: log, kit: kit, letters: appLetters);
