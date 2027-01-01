# flutter_inappwebview_windows, as Ruddr forks it

The Windows part of flutter_inappwebview 0.6.0, as pub.dev has it, under its
LICENSE (Apache 2.0), pinned in the app with `dependency_overrides`. Every
change is marked `Ruddr (L45)`, `Ruddr (L65)`, `Ruddr (L74)`, `Ruddr (L76)`,
`Ruddr (L177)`, `Ruddr (L246)`, `Ruddr (L352)`, `Ruddr (L355)`,
`Ruddr (L371)`, `Ruddr (L384)`, `Ruddr (A209)`, `Ruddr (S444)`,
`Ruddr (A422)`, `Ruddr (A448)`, `Ruddr (A562)`, `Ruddr (A727)`,
`Ruddr (A736)` or `Ruddr (A812)` where it is. The example, the Dart tests, the
README and the changelog are left out, and line endings are LF.
Everything else is 0.6.0's, with the notices of the code it carries from
others added where 0.6.0 left them out (S444):

- Skia's LICENSE, which swizzle.h's head names, beside it as
  `windows/custom_platform_view/util/LICENSE.skia`, as Skia's repository has
  it at fd05acd188b03cf6b211876b32b9903ab96e5722.
- flutter-webview-windows' notice (BSD 3-Clause, Niklas Schulze), at the head
  of each file that is, or holds part of, one of its files, as its repository
  has them at 288d1dc7176f23775bebc33b8856093d1ca83567: all of
  `windows/custom_platform_view/`, `in_app_webview.cpp`, `in_app_webview.h`,
  `in_app_webview_manager.cpp` and `lib/src/in_app_webview/custom_platform_view.dart`.
- cpuid's own head (BSD 3-Clause, Steinwurf) back on each of
  `windows/custom_platform_view/util/cpuid/`'s files, and the `LICENSE.rst` it
  names beside them, as cpuid's repository has them at
  d4eb66f2fa21f992b38b2a3d7042dc9fa769c53f.

Why: the owner read the first design page in the app and found it "very
poorly rendered", stretched as it opened, and its scroll "too gross; runs
fast and with little control". A probe beside Edge found three causes, and
each change answers one.

1. **The page is drawn at its own pixels.** 0.6.0 sized WebView2 at the
   window's pixels a point (`window.devicePixelRatio`). The app zooms
   everything it draws by 1.1, so WebView2 drew a page a tenth smaller than
   its view, and Flutter stretched it by nearest neighbour, doubling every
   tenth row and column of pixels. The view now takes the pixels a point
   where it is (`MediaQuery.devicePixelRatioOf`, under the zoom too). The
   size is cut once, to whole pixels, rather than to whole points first, so
   that the page lays out as many points wide as its view, as Edge's would.
   `setPosition` no longer overwrites the scale that `setSurfaceSize` set,
   which the pointer's position goes by.
2. **No frame is stretched.** Flutter draws an external texture into its
   box, whatever the texture's size, and only reads it again when a new
   frame comes. As the view resized, each frame of the old size showed
   stretched to the new size. Each frame is now copied 1:1 into the top
   left of a canvas as big as the largest screen (`setCanvasSize`, rounded
   up to 64 px). The rest of the canvas is clear, and the view draws the
   canvas 1:1, clipped to itself. Until WebView2 draws a frame of the new size,
   the last frame shows as it was. Only the GPU bridge does this: the
   pixel-buffer fallback, for an engine with no D3D textures, ignores the
   canvas.
3. **A wheel's notch scrolls as far as Edge's.** 0.6.0 sent WebView2 six
   times Flutter's points as wheel units. With Windows at five lines a
   notch, one notch scrolled 8.3, and the horizontal wheel went the wrong
   way. The view now undoes what Flutter's Windows embedder did
   (`wheel.dart`), so a notch is 120 units again, with Windows' lines a
   notch read from Windows (`getWheelScrollLines`), and WebView2 eases it in
   as Edge does. A touchpad's pans are no longer sent as wheel units:
   WebView2 eases each one in, and the page trailed the fingers. The app
   scrolls the page by them itself, through its own script.

Later, the owner found a page "pixelated" with its threads open beside it, in
a window wide enough to keep the chat beside the panel (L65). A probe of the
app in a hidden window, at the owner's widths, found the fourth cause.

4. **Each of the texture's pixels lands on one of the screen's.** Flutter
   draws the texture by nearest neighbour, one of its pixels a screen's
   pixel, from wherever the view's top left falls. The threads' margin,
   376 points, is 413.6 pixels under the zoom, so beside it the page stood
   half a pixel between the screen's (807.5 pixels from the window's left),
   where each pixel's centre falls on the line between two of the
   texture's and rounding picks either: of the page's 899 columns, 169
   showed twice and 171 not at all. Docked (1221.1) and given the window
   (0), the same page matched WebView2's own capture of it to the pixel.
   The view now paints the texture from the screen's whole pixel nearest
   its top left (`whole_pixels.dart`), less than half a pixel away, read
   each time it paints, so as it moves too.

Later still, the owner found that "clicking on the artifact page is freezing
the avatar animations as if I had left the window" (L74). A probe of a
hidden window, its page clicked through Flutter's own pointer events, found
the fifth cause.

5. **A click in the page keeps the app's window active.** 0.6.0 parented
   each view's WebView2 to a hidden window of its own, owned by the app's
   but not inside it. A click gives the page the keyboard's focus, which
   activated that window, so the app's got its blur (`WM_NCACTIVATE`) and
   the app read the window as left. The window is now a child of
   Flutter's view, still never shown: the page takes the focus, and the
   app's window stays the active one.

Then Windows' log showed the app crashing as it quit, 41 times in two days
(L76), each an access violation in CoreMessaging. A probe that quit a hidden
copy of the app as its Quit and Reopen do, ten times each way, found the sixth
cause.

6. **The app quits without crashing.** 0.6.0 keeps the compositor the views
   draw through, the Direct3D device under it, the thread's dispatcher queue
   and the Windows Runtime helper as statics, and never released them: the
   DLL's static destructors did, as the process exited, after the runner's
   `CoUninitialize` and in no set order, and the compositor's release
   crashed in CoreMessaging, a page opened or not. The views' manager now
   releases them as it goes, compositor first, in the window's
   `WM_DESTROY` as the engine shuts down, while COM and the dispatcher
   queue still stand.

Then the owner found that scrolling with the threads' margin open "feels
weirder when passing aside of images on the page" (L177). A probe of a hidden
window at the owner's size, its wheel turned over the margin through
Flutter's own pointer events, read how far down the page each frame WebView2
handed over showed it, off a ruler the probe drew down the page's edge, and
found the seventh cause.

7. **What the app draws beside the page moves with the frame that shows
   it.** The page's script tells where the notes' elements stand at each of
   the page's own frames, and the margin's cards followed each at once, but
   WebView2 hands over only some of those frames, every other one at times,
   more often beside a heavy drawing. So the cards ran ahead of the page as
   it showed, and stood still while it moved: off its pixels by a median of
   5 points and 42 at the 95th percentile beside the payments page's
   drawing, and still in 39 of the 69 frames where it moved. Each frame
   that lands is now told to the view's events, `frame`, on the platform
   thread the frame pool tells it on (`SetOnFrameShown`), and the app's
   page holds its places until the next one (`WebViewFrames`,
   `frames.dart`): beside the drawing the cards stand off the pixels by a
   median of 0 points, 4.5 at the 95th percentile, and stand still in 2 of
   the 22 frames where it moves.

Then the owner found that "if I click again on" a web page's text box, "the
box loses focus. Which means that selections remove focus" (L246). The path
of a click, read through Flutter's and the plugin's code, found the eighth
cause.

8. **A click in the page leaves Windows' focus in WebView2.** 0.6.0 asked
   Flutter for the view's focus on each press it didn't hold it at, and
   again 50 ms later. WebView2's window takes Windows' focus with a click
   (5), so Flutter's window loses it, and Flutter parks its own focus
   (`View`'s `didChangeViewFocus`): the view no longer held it. On the next
   press, the plugin's request had Flutter ask Windows for its window's
   focus back (`requestViewFocusChange`), which took it from WebView2, and
   the field the page had focused lost it, a click or a drag in it as well.
   A press now asks Flutter for nothing: WebView2 takes the focus as it
   did, and Flutter's parks as it already did after the first click.

Then a site's Shift+click on a link was to open it in a Glance over the panel
(A209; live.md, *Round 2*), and the review of it, reading the plugin's mouse
path, found the ninth cause.

9. **A click carries Shift.** 0.6.0 sent WebView2 each button with the
   buttons held alone (`VirtualKeyState`), so a page's click never read
   `shiftKey`, and the site's lines never saw a Shift+click. A button's
   press and release now carry Shift as Windows reads it held then
   (`GetAsyncKeyState`). Ctrl is still left out, so a Ctrl+click still
   follows its link in place.

Then the owner found that reloading a site that can't be reached showed Edge's
own error page a moment before the app's (L352): WebView2 draws its error page,
then tells the plugin the load failed, and the app's page shows on that news.

10. **A load that fails leaves the view blank.** 0.6.0 never read the
    plugin's `disableDefaultErrorPage`, which only Android's part honoured.
    It now sets WebView2's `IsBuiltInErrorPageEnabled` from it as the view
    is made, before its first navigation, and again as the app changes it,
    and reads it back with the view's real settings. The app asks for no
    error page of WebView2's own, so the failure paints nothing, and the
    app's page draws over the view on the same failure event as before.

Then the owner asked that Ctrl+Enter send a page's waiting notes from inside
the page too (L355; navigation.md, *Keys for what's used most*). The window
reads it from the key itself there, never from the page's script, which could
send your notes without you.

11. **Ctrl+Enter is the app's while it says so.** The app tells each view
    whether it takes Ctrl+Enter, on its platform view's channel
    (`setTakesSendKey`): a page's does while your notes wait on it. While it
    does, WebView2's own key event (`AcceleratorKeyPressed`), which no page's
    script can raise, marks Ctrl+Enter's press and release handled, with
    Ctrl alone held as Windows reads the keys then (`GetAsyncKeyState`), so
    the page never sees them. Each press, never a repeat while it's held, is
    told to the view's events, `sendKey`, and the app's page sends its notes
    (`WebViewSendKey`, `send_key.dart`). Otherwise the key is the page's, as
    in 0.6.0.

Then the owner found that "the scroll on the margin panel of a page is still
different/slower than when scrolling the page" (L371). A probe of a hidden
window, at Windows' 5 lines a notch, logged the page's `scrollY` at each of
its frames after a notch turned over the page, through Flutter's own pointer
events, and after one turned over the margin, as the app scrolled it then,
and found the twelfth cause.

12. **A wheel beside the page turns the page's own.** The app scrolled the
    page from its margin through the page's script, a smooth `scrollTo`,
    which Chromium eases on its curve for a script's scroll, not on its
    wheel's: a notch went as far, 166 pixels, over as long, 178 ms, but
    was 40% of its way at 50 ms where the page's own wheel is 16%, and
    three notches 60 ms apart took 390 ms where the page's own take 250 to
    270, each `scrollTo` easing from its start again. The app now hands the
    view the notch itself, on its platform view's channel
    (`setScrollDeltaAt`), in the wheel's units as the page's own (3), at a
    place of the view's it names, its edge beside the margin level with
    the pointer: WebView2 sends it as a wheel there with no move, so
    nothing in the page takes the hover, and scrolls it as the page's own
    wheel: 167 pixels in 167 to 183 ms, 16 to 19% at 50 ms, and three
    notches in 264 to 273 ms (`WebViewWheel`, `wheel.dart`).

Then the owner found, on a page in the app, a link's address in a dark box at
the page's bottom left as the pointer rested on the link: "Hovering a link
shows the URL on a weird place" (L384). The box is WebView2's status bubble,
which 0.6.0 left on.

13. **No address box at a view's foot.** Each view is made with WebView2's
    status bar off (`IsStatusBarEnabled`), before its first navigation, so no
    link the pointer rests on, in a page or the review, shows its address
    over the view. A click opens the link as before.

Then the app closed under the owner as they went from a chat to Projects and
back (A422), an access violation in this plugin. Its dump named the callback a
page's call is answered in, and its page was in a view kept alive.

14. **A page that speaks as it goes takes nothing down.** Dart answers
    nothing to a call no handler takes, and 0.6.0's Dart part answered so to
    every call of a kept view once its widget had left the window. Flutter
    hands the plugin that answer as a null pointer, which 0.6.0 took for a
    value and read through. An answer of nothing is now no value
    (`CallJsHandlerCallback`): the page's promise resolves with null. So is
    one to a site's ask for a permission (`PermissionRequestCallback`), which
    is denied: the app answers none, and each took it down the same way.
    A kept view's page is also still heard with its widget gone: its calls go
    to the app's handlers, until the app lets the view go (`_heard`).
15. **An answer to a view that's gone does nothing.** What the view does with
    each of Dart's answers holds the view by its pointer, so one that came
    after the view went ran on memory let go. Each question to Dart now goes
    out one way (`WebViewChannelDelegate::ask`), and its answer runs nothing
    once the view that asked is gone.

Then Visual Studio 2026 stopped the plugin's build (A448): "error STL1011: The
/await compiler option, <experimental/coroutine>, … are deprecated by
Microsoft and will be REMOVED SOON".

16. **It builds with Visual Studio 2026.** The plugin has no coroutine of its
    own, but includes C++/WinRT, whose header takes `<coroutine>` where the
    compiler has C++20's, and `<experimental/coroutine>` elsewhere, as in the
    plugin's C++17. It's now compiled with `/await:strict`, which gives C++17
    the standard ones, from Visual Studio 2019 16.10 on.

Then Ruddr's window gave the keys back, as you come back to it, to what had
them inside it as it left, a page's field too (A562). A page can leave the
screen meanwhile, as a notification opens another chat.

17. **A page that sleeps out of sight has none of your keys.** `pause` put
    WebView2 out of sight and to sleep, and left the keys with its window
    where it had them, so what you typed next went to a page nobody sees.
    WebView2 says of its `IsVisible` that it doesn't affect the window it's
    in. That window is now disabled while the page sleeps, inside which
    Windows gives no window the keys, and those the page had go to Flutter's
    view (`setTakesKeys`).

Then the owner clicked a link on an agent's page, and the site took the page's
place in its view (A727). A page of Ruddr's now never leaves its view: the app
is asked of each of its moves (`shouldOverrideUrlLoading`).

18. **A move the app can't be asked of goes nowhere.** 0.6.0 asks as a page's
    request goes to the network (`Fetch.requestPaused`), so a move with no
    request, as a script's to about:blank, to a blob or to data, was never
    asked of, nor was the window a page opened that the app refused, which
    0.6.0 then loads in the view itself. A view that asks now refuses those as
    they start (`NavigationStarting`). A view that asks nothing, as a site's,
    goes on as before.
19. **A move says whether a press of yours began it.** WebView2 names it as the
    move starts (`IsUserInitiated`), which 0.6.0 left out of what it asks the
    app: `hasGesture`, as Android's says.

Then a probe's app ended by itself as a page closed (A736). Its dump had
Flutter's drawing thread at the lock of a view just freed.

20. **A page that closes never takes the app down.** 0.6.0 frees a view's
    capture and texture as it asks Flutter to let the texture go
    (`UnregisterTexture`), which Flutter only posts to its drawing thread. A
    frame drawn meanwhile read them once freed, and the app ended. The capture
    now ends on the thread it began on (`TextureBridge::Close`), and what the
    drawing thread reads is freed by Flutter's own word that it's done, the
    callback 0.6.0 left out. The capture's frame pool, which 0.6.0 let go of
    without closing it, closes there too: each page ever opened left a thread
    of Windows' and some 10 MB of the card's memory behind.

Then the owner saw a page beside a chat go blank as they left the chat, and
again as they came back (A812).

21. **A page's picture stays while it's hidden.** Hidden, WebView2 draws nothing
    in the view's place, and the capture films that as a frame: some 20 to 60 ms
    after `pause` the texture went clear, while the chat still stood. The texture
    now stands with the last frame it took from just before the view is hidden
    (`onShown`), until a frame comes that the page has painted
    (`standing_picture.h`). The card says which it is, only while the texture
    stands: it averages the frame down to an eighth each way, where anything
    painted still shows, and that is looked through. A page that sets no ground
    is clear wherever it has nothing.
22. **A kept view keeps its texture.** Each build of a view kept alive made
    another platform view of it, with another window, capture and texture, in
    the last one's place, and drew nothing until the capture's first frame, some
    100 to 160 ms in; a click there went nowhere meanwhile. A kept view now has
    one platform view for its whole life, by its keeping's id
    (`CustomPlatformViewController.of`): built again, its first frame draws the
    texture as it stands, and a click goes to the page at once. It goes as the
    view is let go (`disposeKeepAlive`). A press and a wheel's turn also say
    where the pointer is, where a page came under one at rest, which sends no
    move.

Then Ruddr had a page sleep only once its chat had faded out, since hiding it
holds the window's thread for some milliseconds (A815).

23. **A page gives back your keys before it sleeps.** `pause` takes them too, but
    comes a fade later, in which what you typed would go to the page you left.
    The app asks for them alone as you leave (`leaveKeys`, by
    `WebViewKeys.leave`), and the page sleeps once its chat is out of sight.
