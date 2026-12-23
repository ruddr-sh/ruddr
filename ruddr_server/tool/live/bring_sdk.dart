import 'package:ruddr_server/src/grok/grok_sdk.dart';

/// Has Cursor's SDK here before a live run reads Grok's sessions through it
/// (S575): this process's ([GrokSdk.here]), from your caches, fetched from
/// npm first when it isn't there, as [note] is told. Returns its folder.
///
/// Throws [GrokSdkException] when it doesn't come: a run that needs it
/// starts no agent without it.
Future<String> bringGrokSdk(void Function(String line) note) async {
  final sdk = GrokSdk.here ?? GrokSdk.inCaches(log: note);
  try {
    final at = await sdk.get();
    GrokSdk.here = sdk;
    return at;
  } on GrokSdkException {
    // No try of its own after this one, which would hold the run's end.
    await sdk.close();
    rethrow;
  }
}
