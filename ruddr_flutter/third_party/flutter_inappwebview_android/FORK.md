# flutter_inappwebview_android, as Ruddr forks it

The Android part of flutter_inappwebview 1.1.3, as pub.dev has it, under its
LICENSE (Apache 2.0), pinned in the app with `dependency_overrides`. Every
change is marked `Ruddr (L56)` where it is. The example, the Dart tests, the
README, the changelog and the build and analysis options are left out, and
line endings are LF. Everything else is 1.1.3's.

Why: a page opens on the phone, inside the app (design page 9 v3, *Phone*;
L56). It needs the desktop's script added at the document's start and its
JavaScript handlers, which WebView2 gives it on Windows through the same
interface, so the phone shows a page through the window's own surface. As
pub.dev has it, 1.1.3 doesn't build on the app's AGP 9:

1. **R8's optimizing file.** AGP 9 refuses `proguard-android.txt`, which turns
   R8's optimizing off ("`getDefaultProguardFile('proguard-android.txt')` is
   no longer supported since it includes `-dontoptimize`"). Both build types
   take `proguard-android-optimize.txt` in its place.

What else comes with it: its manifest adds the plugin's in-app browser and
Chrome Custom Tabs activities and their receiver, none of them exported. The
app never opens them.
