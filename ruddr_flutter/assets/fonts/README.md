# Fonts

The three families of `design/shell/app.css`, the chat's code, and the fallback
for the glyphs the agents' terminals draw that those lack, each under the SIL
Open Font License 1.1 (its `OFL.txt` beside it, bundled with the app); and
Seti, a file's mark, under the MIT license (VS Code's notice for it,
`ThirdPartyNotices.txt`, beside it).

| Family | Source | Files |
|---|---|---|
| Geist | `ofl/geist/Geist[wght].ttf` in google/fonts, version 1.800 | 400, 500 and 600 |
| Geist Mono | `ofl/geistmono/GeistMono[wght].ttf` in google/fonts, version 1.701 | 400, 500 and 600 |
| Literata | `ofl/literata/Literata-Italic[opsz,wght].ttf` in google/fonts, version 3.103 | italic 400 at optical size 12.5 |
| JetBrains Mono | `JetBrainsMono-2.304.zip` of JetBrains/JetBrainsMono's release v2.304 | `fonts/ttf/JetBrainsMono-Regular.ttf` and, for pages, `JetBrainsMono-Medium.ttf`, each without its ⚡ |
| Ruddr Signs | JuliaMono: `JuliaMono-ttf.tar.gz` of cormullion/juliamono's release v0.63.2 | `JuliaMono-Regular.ttf`, without its 78 emoji |
| Seti | VS Code 1.122.0's `extensions/theme-seti`, seti-ui at 2d6c5e6 | `icons/seti.woff`, unpacked to `seti.ttf` |

The first three are the files Google Fonts serves to the design pages, and none
reserves a font name. Each weight is a static instance cut from the variable
font with fontTools, so the weight a `TextStyle` asks for is its own face on
every platform:

```sh
fonttools varLib.instancer 'Geist[wght].ttf' wght=500 --update-name-table -o Geist-Medium.ttf
fonttools varLib.instancer 'Literata-Italic[opsz,wght].ttf' opsz=12.5 wght=400 -o Literata-Italic.ttf
```

Literata is app.css's quoted words alone, `italic 400 12.5px`, where the browser
sets the optical size to the font size.

JetBrains Mono sets the chat's code (`Fonts.code`; `docs/features/chat.md`):
code in a sentence, a code block's lines, a line's path or command, and the
composer's code. Code is set at 400 alone, its `font` resetting the weight and
slant around it, so the release's regular face is the one the app declares.
Geist Mono stays for figures elsewhere.

A page takes its letters from these files too (A633; `docs/features/pages.md`,
*The kit*): Geist, Geist Mono, JetBrains Mono, at 500 as well, which the kit
draws figures in, and Literata's italic. A Markdown page and the kit name them at
Ruddr's own address, and where a page asks Google for these families alone, it
gets these in their place. The app answers a page with them where it shows it,
and the server, whose bundle carries the four folders, where it pictures it
(`kitLetters`, `ruddr_client/lib/page_kit.dart`). The kit's are as wide and as
high as the ones Google serves, letter by letter, so its lines stand where they
did.

Ruddr Signs is every style's fallback (`Fonts.fallback`): JuliaMono, under
another name, as its license reserves its own for the file as released. Claude's
and Codex's screens draw glyphs Geist Mono lacks, such as ❯ ⏺ ⎿ ⏵ and the
spinner's ✻ ✽ ✶ ✳ ✢, and JuliaMono has each of them, 0.6 em wide as Geist Mono's
cells are, so a screen's columns hold where its lines use them.

It goes without the 78 signs that Unicode shows as an emoji by itself
(`Emoji_Presentation`), such as ✅ ❌ ⭐ ⏳, which JuliaMono draws in one colour,
so that the system's own emoji font, named after it, draws them. JetBrains Mono
goes without its one, ⚡. Naming the system's font first wouldn't do: it holds ⏺
✳ ✔ too, which a screen needs from JuliaMono. `tool/signs.dart` takes the signs
out of each font's character map alone, and keeps each where U+FE0E after it
asks for it as text. It reads the fonts as released, and Unicode 17's
[emoji-data.txt](https://www.unicode.org/Public/17.0.0/ucd/emoji/emoji-data.txt).
From `ruddr_flutter`, with the path of each:

```sh
dart run tool/signs.dart emoji-data.txt JuliaMono-Regular.ttf JetBrainsMono-Regular.ttf JetBrainsMono-Medium.ttf
```

`test/theme/fonts_test.dart` checks both fonts for what they hold and what they
don't.

Seti marks a file wherever it shows (`Fonts.seti`; `docs/features/review.md`,
*File icons*): VS Code's own set, one glyph a mark, each in its colour. Its map,
from names, extensions and VS Code's languages to marks and colours, comes with
it: `tool/seti.dart` writes the font, its notice and the map
(`lib/src/model/seti_map.dart`) from a VS Code install's `resources/app`, the
font's tables as WOFF packs them, inflated, since Flutter doesn't read WOFF on
every platform. From `ruddr_flutter`:

```sh
dart run tool/seti.dart '<VS Code>/resources/app'
```
