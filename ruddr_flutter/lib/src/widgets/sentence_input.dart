import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show TextCapitalization;

import '../model/phone_platform.dart';

/// Asks the phone's keyboard to start sentences with capitals in prose fields.
TextCapitalization get sentenceCapitalization => isPhone(defaultTargetPlatform)
    ? TextCapitalization.sentences
    : TextCapitalization.none;
