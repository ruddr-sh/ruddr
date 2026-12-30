import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'backend/backend.dart' show backendProvider, rootReadsProvider;
import 'phone/phone_shell.dart';
import 'shell.dart';
import 'shell/account.dart' show accountAtFrontProvider;
import 'shell/app_rests.dart';
import 'shell/draft_sync.dart' show boxDraftsProvider;
import 'shell/page_edits_kept.dart' show pageEditsKeptProvider;
import 'shell/calls.dart';
import 'shell/chat_models.dart';
import 'shell/frame_change.dart';
import 'shell/goes_on_closed.dart' show GoesOnClosed;
import 'shell/key_layout_reader.dart' show KeyLayoutWatch;
import 'shell/on_show.dart';
import 'shell/page_web.dart';
import 'shell/scroll_frames.dart' show ScrollFrames;
import 'shell/sends_go_on.dart';
import 'shell/sign_in_start.dart';
import 'shell/system_drops.dart';
import 'shell/stays_awake.dart' show staysAwakeProvider;
import 'shell/theme_choice.dart';
import 'shell/view_keeper.dart';
import 'shell/window_bar.dart' show FrameKeepsKeys;
import 'shell/window_frame.dart';
import 'shell/window_keys.dart';
import 'shell/wsl.dart';
import 'theme/form_factor.dart';
import 'theme/motion.dart';
import 'theme/sizes.dart';
import 'theme/text_size.dart';
import 'theme/theme.dart';
import 'widgets/escape_order.dart';
import 'widgets/key_stops.dart' show KeyStops;
import 'widgets/menu_keys.dart' show HearsMenuKeys;
import 'widgets/first_click.dart';
import 'widgets/heard_anew.dart';
import 'widgets/over_keyboard.dart';
import 'widgets/quiet_scrollbar.dart';
import 'widgets/refreshes_apart.dart';
import 'widgets/system_bars.dart';
import 'widgets/tip.dart' show TipLayer;
import 'widgets/touch_target.dart';
import 'widgets/wheel_glide.dart' show ScrollsHeld;
import 'widgets/window_focus.dart';
import 'widgets/window_shots.dart';
import 'widgets/zoom.dart';

/// The app's name, in its title bar and its runners.
const appName = 'Ruddr';

/// The app. Its theme is the one the device keeps ([themeChoiceProvider];
/// navigation.md, *Ctrl+Shift+L turns the theme*): the system's under
/// Auto, as on the phone, else Light or Dark whatever the system's; every
/// colour cross-fades as it turns, or as the system's does under Auto.
class RuddrApp extends ConsumerWidget {
  const RuddrApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshesApart(
      child: MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ref.watch(themeChoiceProvider).mode,
        // MaterialApp's own cross-fade is set above the MediaQuery that says
        // whether to animate; the root's reads it, so it carries the turn.
        themeAnimationDuration: Duration.zero,
        // Every scroll view takes the app's one scrollbar (scroll.md).
        scrollBehavior: const AppScrollBehavior(),
        // Each scroll of yours tells how late its frames came (A746).
        builder: (context, child) => ScrollFrames(
          child: AppRoot(child: DropsHeard(child: child!)),
        ),
        home: const _Frame(),
      ),
    );
  }
}

/// The frame of the window's form factor: the phone's, with Home, on every
/// phone and tablet, and in a desktop's window under the phone's width or
/// height; and the desktop's in one from both, with the calls over either,
/// but in a root whose readers of its backend don't run
/// ([rootReadsProvider]), as an unpaired phone's. The window's keys work
/// wherever the focus is in either frame, the desktop's status bar's and a
/// window narrowed to the phone's included ([WindowKeys]; navigation.md,
/// *Doors, menus and keys*, rule 5), and on a paired phone or tablet, those
/// that have a meaning there (A660).
class _Frame extends HookConsumerWidget {
  const _Frame();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Every listed chat's model, kept current from the window's start, so
    // that opening one draws it as it stands, reading nothing (A131).
    final reads = ref.watch(rootReadsProvider);
    if (reads) ref.listen(chatModelsProvider, (_, _) {});
    // Where you are in the window, kept for the next start (A490).
    if (reads) ref.listen(viewKeeperProvider, (_, _) {});
    // What you sent that waited for the server goes on (A515).
    if (reads) ref.listen(sendsGoOnProvider, (_, _) {});
    // What you've begun writing, on any device, stands in its boxes (A533).
    if (reads) ref.listen(boxDraftsProvider, (_, _) {});
    // So does what you've changed in a page (A772).
    if (reads) ref.listen(pageEditsKeptProvider, (_, _) {});
    // The computer stays awake while your agents work (A667).
    if (reads) ref.listen(staysAwakeProvider, (_, _) {});
    // What you may have finished in your browser is asked of as you come
    // back, whichever frame it is (S784).
    if (reads) ref.listen(accountAtFrontProvider, (_, _) {});
    // What you're in stays in front as the window changes size, and the keys
    // with it (A543).
    useFrameChange(context, ref, reads: reads);
    // Nobody seeing its window, Ruddr rests (A653).
    useAppRests(ref);
    final formFactor = FormFactor.of(context);
    final frame = switch (formFactor) {
      FormFactor.phone => const PhoneShell(),
      FormFactor.desktop => const Shell(),
    };
    final keyed = reads || !ref.watch(onPhoneProvider)
        ? WindowKeys(child: frame)
        : frame;
    // Closed, a desktop's Ruddr goes on calling you (A546).
    return reads ? Calls(child: GoesOnClosed(child: keyed)) : keyed;
  }
}

/// What the app holds over its frames: the form factor, the phone's on the
/// phone and by the window's width and height on the desktop
/// ([FormFactor.ofWindow]); the touch the phone's controls take; the theme, which cross-fades as it turns, and
/// whose type is a little larger on the phone; that type, over everything the
/// app shows, its frames and whatever opens over them ([_WindowType]); and
/// the desktop window's zoom, [Shell.zoom], over everything it draws, its
/// menus and tips included, and Escape's order under it ([EscapeKeys]), and
/// before that the keys of the menu that's open ([HearsMenuKeys]), and Tab,
/// which goes through every button of them ([KeyStops]). It
/// tells whether the window
/// has the focus, the desktop window's own, and on the phone, which has none,
/// while the app is in front, and whether somebody has touched it lately
/// ([AppInSight.touched]): a working avatar moves only with both. Once its
/// first frame is drawn, it makes ready what pages wait for
/// ([PageWeb.warm]), and has the phone's web views reach localhost through
/// the server's proxy ([PageWeb.localhost]). What it holds reads the
/// keyboard's inset as zero at the least ([KeyboardFromZero]), and is seen
/// only while you're in front with your hand on it lately ([OnShow.inSight];
/// A450; S838). A server that falls silent is lost while you're in front
/// ([Reach.inFront]; A597). A screen reader that starts
/// hears everything under it as it is by then ([useHeardAnew]).
class AppRoot extends HookConsumerWidget {
  const AppRoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = MediaQuery.sizeOf(context);
    final formFactor = FormFactor.ofWindow(
      size,
      onPhone: ref.watch(onPhoneProvider),
    );
    final frame = ref.watch(windowFrameProvider);
    final window = frame != null;
    useHeardAnew();
    final windowFocused = useValueListenable(frame?.focused ?? _noWindow);
    // The window reads its focus once it shows, after its first frame: it
    // counts as having it until then, so it doesn't open on avatars at rest.
    final hadFocus = useRef(false);
    if (windowFocused) hadFocus.value = true;
    final lifecycle = useAppLifecycleState();
    // Whether you're in front, by the calls' own answer; nothing under it is
    // seen but while you're there (A450; S838).
    final inSight = useInSight(ref);
    final sight = ref.watch(appInSightProvider.notifier);
    final touched = useValueListenable(sight.touched);
    // Its server falling silent is told only while you're in front (A597).
    final reach = ref.watch(backendProvider).reach;
    useEffect(() {
      void tell() => reach.inFront = inSight.value;
      tell();
      inSight.addListener(tell);
      return () {
        inSight.removeListener(tell);
        reach.inFront = false;
      };
    }, [reach, inSight]);
    // Once the first frame is drawn, the app's entry in Startup apps is
    // written again, for the distro kept, so an update's new path holds
    // (platform.md, *The app sets up its own server*); what a first page
    // waits for is made, WebView2's environment on Windows (chat/p1 B); and
    // the phone's web views reach localhost through the server's proxy, as
    // it comes and goes (S375).
    useEffect(() {
      ProviderSubscription<AsyncValue<LocalhostProxy?>>? proxied;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(signInStartProvider)?.keep(ref.read(wslDistroProvider));
        ref.read(pageWebProvider).warm();
        proxied = ref.listenManual(localhostProxyProvider, (_, proxy) {
          if (proxy case AsyncData(:final value)) {
            ref.read(pageWebProvider).localhost(value);
          }
        }, fireImmediately: true);
      });
      return () => proxied?.close();
    }, const []);
    final theme = Theme.of(context);
    // Under it, no reader of the keyboard's inset meets one under zero, as
    // iOS tells as its keyboard goes (L511).
    return OnShow(
      active: true,
      inSight: sight.attended,
      child: KeyboardFromZero(
        // Each scroll stays with what it began on (A694).
        child: ScrollsHeld(
          child: WindowFocus(
            focused: window
                ? windowFocused || !hadFocus.value
                : lifecycle == null || lifecycle == AppLifecycleState.resumed,
            touched: touched,
            child: FormFactorScope(
              formFactor: formFactor,
              roomy: FormFactor.roomy(size),
              // An iPhone's largest text is drawn at the phone's (A496).
              child: TextSizeCap(
                child: TouchTargets(
                  enabled: formFactor == FormFactor.phone,
                  child: AnimatedTheme(
                    data: switch (formFactor) {
                      FormFactor.desktop => theme,
                      // What sets no size of its own takes the phone's.
                      FormFactor.phone => theme.copyWith(
                        textTheme: theme.textTheme.copyWith(
                          bodyMedium: theme.textTheme.bodyMedium!.copyWith(
                            fontSize: Sizes.phone.base,
                          ),
                        ),
                      ),
                    },
                    duration: Motion.of(context).short,
                    curve: Motion.curve,
                    child: _WindowType(
                      // A kept page's view, back in its chat, shows what the window
                      // drew of it as it went until it paints (L195).
                      child: WindowShots(
                        // The phone zooms its screens itself, under its title bar.
                        child: Clicks(
                          child: Zoom(
                            factor: formFactor == FormFactor.desktop && window
                                ? Shell.zoom
                                : 1,
                            // The window's one tip, over every screen (A336); Escape,
                            // one step at a time, over every screen (A79); the
                            // keyboard's layout, which names the keys (L637); and
                            // your keys, kept in the box as you press the
                            // window's own frame (A552).
                            child: KeyLayoutWatch(
                              child: TipLayer(
                                child: FrameKeepsKeys(
                                  child: SystemBars(
                                    child: HearsMenuKeys(
                                      // Tab, through every button (A681).
                                      child: KeyStops(
                                        child: EscapeKeys(child: child),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] in the window's type, the theme's as it cross-fades. The app sets
/// it here alone, over its navigator: what opens over a frame, as Keys' sheet,
/// a dialog or a toast, reads in it as the frame does. Text with no style
/// over it takes [MaterialApp]'s own, a monospace underlined twice in yellow
/// (A447).
class _WindowType extends StatelessWidget {
  const _WindowType({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: Theme.of(context).textTheme.bodyMedium!,
    child: child,
  );
}

/// What a phone, with no window, reads for its window's focus: its
/// lifecycle tells instead.
final _noWindow = ValueNotifier(false);
