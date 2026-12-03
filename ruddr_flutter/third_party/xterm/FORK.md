# xterm, as Ruddr fixes it

xterm.dart 4.0.0, as pub.dev has it, under its LICENSE (MIT), pinned in the
app with `dependency_overrides`. 4.0.0 is its newest release. Every change is
marked `Ruddr (L295)` where it is, all in `lib/src/core/escape/parser.dart`.
The example, the tests, the media, the scripts, the README and the changelog
are left out, and the pubspec keeps its dependencies alone. Everything else
is 4.0.0's.

Why: the owner, on Claude's terminal in a narrow panel, every line
underlined: "Why does everything gets underlined on our terminal view?"
Claude's own code holds `CSI > 4 ; 2 m`, which sets the keyboard's
modifyOtherKeys, and `CSI > 4 m`, which resets it, and draws `CSI 4 : 4 m`'s
dotted underline. 4.0.0's parser read the first as SGR 4 and 2, underline
and faint, which nothing turned off.

1. **A private prefix makes another sequence.** 4.0.0 kept the prefix of a
   CSI, but only Device Attributes and the modes read it, so `CSI > 4 ; 2 m`
   ran as SGR. A handler now runs only for the prefixes it reads: `c` for
   none, `>` and `=`; `h`, `l`, `J` and `K` for none and `?`; every other for
   none alone. Any other is unknown, as an unhandled final byte was. A
   leading `;` or `:` is no longer a prefix: it belongs to the parameters,
   as `CSI ; 5 H`'s, which parse as they did.
2. **A colon's sub-parameters stay with their parameter.** 4.0.0 skipped the
   colon and ran the digits on, so `CSI 4 : 3 m`, a curly underline, set a
   yellow background, 43, and `CSI 4 : 0 m` a black one. Each parameter now
   keeps its own: `4:0` turns the underline off, `4:1` to `4:5` draw the
   one underline this view has, `38:5:n` and `38:2:[space]:r:g:b` (or
   `38:2:r:g:b`) set the colour, as 48's do the ground.
3. **The underline's colour is passed by.** This view draws no underline
   colour, but 4.0.0 read `58 ; 2 ; r ; g ; b`'s own numbers as styles of
   their own, 2 a faint, for one. They're now passed by, and 59 with them.
