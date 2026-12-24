# flutter_inappwebview_linux, as Ruddr forks it

The Linux part of flutter_inappwebview, 0.1.0-beta.1 as pub.dev has it, under
its LICENSE (Apache 2.0), pinned in the app with `dependency_overrides`
(A485). Every change is marked `Ruddr (A485)` where it is, but the second's,
which only takes away. The example, the Dart tests, the README and the
changelog are left out. Everything else is 0.1.0-beta.1's.

Why: it's the plugin's first release on Linux, and a page of ours stands on
what it doesn't do yet. Each change, and what a person would meet without it:

1. **It draws with the WebKit beside the app** (`linux/CMakeLists.txt`,
   `linux/carried_web_kit.cc`). The app links a small part that loads WebKit
   and then the plugin, once the app has tried a page's sandbox. *Without it,
   Ruddr doesn't open on a Linux with no WPE WebKit 2.54, which is all of
   them, and it ends whole where the sandbox is refused.*
2. **It speaks the plugin's interface 1.3.0+1,** where 0.1.0-beta.1 speaks
   1.4.0-beta.3: what only the newer one has is gone from `lib/`. *Without it,
   the other systems' parts of the plugin don't compile beside it.*
3. **A page calls the app** (`InAppWebView::dispatchPlatformReady`): it's told
   once it's loaded that the app hears it, as on the other systems. *Without
   it, a page of an agent's stays on its way for 30 seconds, then says it
   couldn't open.*
4. **A view kept as its pane goes still speaks to the app**
   (`custom_platform_view.cc`): its channel is named for its keeping, as Dart
   names it. *Without it, no page and no site tells its title, its address or
   its keys.*
5. **An environment keeps what its pages do** (`webview_environment.cc`), in
   the folder it's given, its cookies too. *Without it, you sign in to each
   site again at each start.*
6. **Every view shares one display** (`in_app_webview.cc`), whose scheme the
   app sets (`setDarkMode`). WebKit reads the first display's scheme alone.
   *Without it, a page stays light in the dark theme.*
7. **A window that a page asks for opens in a view of its own**
   (`OnCreateWebView`, `LoadWindow`, `CreateInAppWebView`), with its own
   scripts, and loads once the app shows it; what a page tells before the app
   listens waits for it (`webview_channel_delegate.cc`). *Without it, a link
   to a new window does nothing, or its page has no title.* It needs WebKit's
   `own-window.patch` (`linux/webkit/`).
8. **A page rests while it's out of sight** (`pause`, `resume`,
   `in_app_webview_settings.cc`): it draws nothing, and its timers and
   animations slow down. *Without it, each page you left goes on drawing, and
   takes the processor's time.*
9. **It says why a page didn't come** (`OnLoadFailed`,
   `OnLoadFailedWithTlsErrors`, `OnDecidePolicy`, `web_resource_error.cc`): the
   error by its kind, whether you're online, a certificate that isn't trusted,
   and a server's 404 or 500. WebKit's own page for it stays undrawn (`disableDefaultErrorPage`).
   *Without it, every failure says "it didn't load", and a 404 draws as the
   page.*

What it doesn't do yet is left as it is: accents typed with a dead key or an
input method, an image on the clipboard, downloads, and word of a page's
first frame.
