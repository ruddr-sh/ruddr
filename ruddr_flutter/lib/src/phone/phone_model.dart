import 'package:flutter/services.dart';

/// The channel MainActivity answers this phone's model on, whether Android
/// asks you again for the permission to notify, and which opens Ruddr's page
/// in the phone's settings (A599).
const phoneModelChannel = MethodChannel('ruddr/phone');

/// What a phone on [platform] calls itself to its PC, as it pairs and each
/// time it connects (S574; phone.md, *On your own Wi-Fi*), for Pair a
/// phone's list: an Android phone its model, as `Pixel 9`, which its runner
/// reads from `Build.MODEL`, and an iPhone iPhone, as iOS tells an app no
/// more. None for a phone that can't say.
Future<String?> phoneModel(TargetPlatform platform) async {
  if (platform == TargetPlatform.iOS) return 'iPhone';
  try {
    return await phoneModelChannel.invokeMethod<String>('model');
  } on MissingPluginException {
    // A build without the channel, as a test's.
    return null;
  } on PlatformException {
    return null;
  }
}
