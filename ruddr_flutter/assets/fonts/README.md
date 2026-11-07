# Fonts

The three families of `design/shell/app.css`, and the fallback for the glyphs
the agents' terminals draw that those lack, each under the SIL Open Font
License 1.1 (its `OFL.txt` beside it, bundled with the app).

| Family | Source | Files |
|---|---|---|
| Geist | `ofl/geist/Geist[wght].ttf` in google/fonts, version 1.800 | 400, 500 and 600 |
| Geist Mono | `ofl/geistmono/GeistMono[wght].ttf` in google/fonts, version 1.701 | 400, 500 and 600 |
| Literata | `ofl/literata/Literata-Italic[opsz,wght].ttf` in google/fonts, version 3.103 | italic 400 at optical size 12.5 |
| JuliaMono | `JuliaMono-ttf.tar.gz` of cormullion/juliamono's release v0.63.2 | `JuliaMono-Regular.ttf`, as released |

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

JuliaMono is every style's fallback (`Fonts.fallback`). Claude's and Codex's
screens draw glyphs Geist Mono lacks, such as ❯ ⏺ ⎿ ⏵ and the spinner's ✻ ✽ ✶
✳ ✢, and JuliaMono has each of them, 0.6 em wide as Geist Mono's cells are, so
a screen's columns hold where its lines use them. Its license reserves the name
JuliaMono, so the file ships as released, not cut down.
`test/theme/fonts_test.dart` checks it for those glyphs.
