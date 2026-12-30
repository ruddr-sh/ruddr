# flutter_inappwebview_android, as Ruddr forks it

The Android part of flutter_inappwebview 1.1.3, as pub.dev has it, under its
LICENSE (Apache 2.0), pinned in the app with `dependency_overrides`. Every
change is marked `Ruddr (L56)`, `Ruddr (A93)`, `Ruddr (L260)`, `Ruddr (S444)`
or `Ruddr (A748)` where it is. The example, the Dart tests, the README, the
changelog and the build and analysis options are left out, and line endings
are LF. Everything else is 1.1.3's, with the notice of the code it carries
from Flutter's webview_flutter_android added where 1.1.3 left it out (S444):
its own head, and the BSD-style LICENSE that head names, at the head of
`DisplayListenerProxy.java`, `InputAwareWebView.java` and
`ThreadedInputConnectionProxyAdapterView.java`, as flutter/plugins has them at
557d3284ac9dda32a1106bb75be8a23bdccd2f96.

Why: a page opens on the phone, inside the app (design page 9 v3, *Phone*;
L56). It needs the desktop's script added at the document's start and its
JavaScript handlers, which WebView2 gives it on Windows through the same
interface, so the phone shows a page through the window's own surface. As
pub.dev has it, 1.1.3 doesn't build on the app's AGP 9:

1. **R8's optimizing file.** AGP 9 refuses `proguard-android.txt`, which turns
   R8's optimizing off ("`getDefaultProguardFile('proguard-android.txt')` is
   no longer supported since it includes `-dontoptimize`"). Both build types
   take `proguard-android-optimize.txt` in its place.

And a live page lasts on the phone while it's hidden, kept alive (A93), where
Android's `onPause` stops its animations but not its script, whose timers stop
only as one with every other web view's, through any of them:

2. **Timers in the background.** The manager takes `pauseTimers` and
   `resumeTimers`, through a web view it keeps alive, or one made for the
   resume while none is, and the Dart controller's `pauseAllTimers` and
   `resumeAllTimers` send them; the app sends them as it goes to the
   background and comes back.
3. **A renderer gone out of the window.** Android tells every web view whose
   renderer it ended, a kept-alive one out of the window too, and the app
   must let each go, or the next use of it fails. 1.1.3's Dart controller
   stops hearing a kept-alive view once its build goes, so its
   `onRenderProcessGone` went unheard; the controller's `dispose` now keeps
   hearing that one call on the view's channel, until its next build hears
   them all again, or `disposeKeepAlive` lets the view go and stops it.

And closing the app closes it (A748):

4. **A view let go leaves the kept ones.** 1.1.3's `disposeKeepAlive` keeps a
   null in its place, and the manager's `dispose`, which Android calls as the
   app closes, fails on it: once a page had been open, closing Ruddr ended in
   a crash.

And a page's new version takes the shown one's place once painted (L260;
pages.md, *One controller for each page view*), where 1.1.3 tells no draw:

5. **Once what the page draws shows.** The view's channel takes
   `postVisualStateCallback`, which answers true once Android's visual state
   callback (`WebViewCompat.postVisualStateCallback`) tells that what the
   page draws now shows in the view's next draw, or false at once where the
   web view has no such callback; the Dart controller's
   `postVisualStateCallback` sends it.

What else comes with it: its manifest adds the plugin's in-app browser and
Chrome Custom Tabs activities and their receiver, none of them exported. The
app never opens them.
