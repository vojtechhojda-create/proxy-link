# theme file (.json) for proxylink android

import: settings -> add-ons -> import a theme file. the file is picked with the system file picker from the phone. nothing is downloaded, nothing is sent. an example is in `docs/sample-theme.json`.

## rules
- the file is at most 16 kB, utf-8, one json object. at most 20 imported themes.
- only the keys below are accepted. any other key is refused, in the top level and inside `dark` / `light`.
- colors are `#RRGGBB` (six hex digits, no alpha, no names).
- both `dark` and `light` are required. which one is shown follows the dark / light / system choice in appearance.
- the name must differ from the name of another theme (also from the built-in `brand` and `navy orange`, case does not matter).
- the first problem found is shown and nothing is imported.

## keys
| key | type | meaning |
|---|---|---|
| `schema` | `1` or `2` (optional) | format version; without it the file is schema 1; the sections below exist only in schema 2 |
| `name` | text, 1 to 30 characters | shown in the list |
| `corners` | `"square"`, `"default"` or `"round"` (optional) | applied when the theme is chosen, as if chosen in appearance |
| `density` | `"compact"`, `"default"` or `"comfortable"` (optional) | applied when the theme is chosen |
| `dark`, `light` | object | the eight colors below |

colors inside `dark` and `light` (all eight are required):

| key | used for |
|---|---|
| `background` | the screen background |
| `surface` | cards and panels |
| `text` | main text |
| `icons` | icons and secondary text (the app has one color for both) |
| `accent` | buttons, switches, sliders, links, selection |
| `logoTile` | the rounded square of the logo |
| `logoLine` | the lines of the logo (the shape never changes, only colors) |
| `border` | borders of buttons, fields and switches |

other shades (raised surfaces, accent containers, soft borders, error color) are derived by the app from these colors. they are part of the contrast check.

## contrast check
the theme is refused, with the pair named, when a variant is below:
- 4.5:1 for `text`, `icons` and `accent` against `background`, `surface` and the raised surface derived from `surface`; `text` also against the accent container derived from `accent`
- 3:1 for `border` against the same three surfaces
- 3:1 for `logoLine` against `logoTile`

ratios are the wcag relative luminance ratios.

## schema 2 (optional sections)
a file with `"schema": 2` may add the sections below. a file with `"schema": 1` or without `schema` is read exactly as before, and a section in it is an unknown key and is refused. all sections and all their fields are optional.

- the file is taken whole or refused whole. the first problem found is shown with the field named, and nothing is applied before the whole file has been checked. nothing is clamped, rounded or skipped silently: a value outside its limits (the limits are inclusive), of the wrong type, or an unknown key is a refusal.
- a field that is missing gets the default of the app. it never takes a value from the theme that was active before.
- the choices of the user always win: animations off (in the app or in the system) stay off whatever `motion` says, the quality of the glass can only be lowered by the theme (never raised above what the user chose), a plain background chosen by the user stays plain.

| section | field | type and limits |
|---|---|---|
| `motion` | `enabled` | `true` / `false` |
| | `durationMs` | integer 60 to 400 |
| | `pressGrow` | number 0 to 1 |
| | `bounce` | number 0 to 0.3 |
| | `easing` | `"standard"`, `"decelerate"` or `"linear"` |
| `glass_frame` | `blurDp` | number 0 to 40 |
| | `opacity` | number 0.2 to 0.95 |
| | `tint` | number 0 to 0.5 |
| | `border` | number 0 to 1 |
| | `highlight` | number 0 to 1 |
| | `quality` | `"auto"`, `"simple"` or `"off"` (only lowers the user's choice) |
| `glass_button` | `blurDp`, `opacity`, `tint`, `border`, `highlight` | as in `glass_frame`; there is no `quality` here |
| `controls` | `sliderHeightDp` | number 24 to 44 |
| | `sliderTicks` | `true` / `false` |
| | `switchHeightDp` | number 24 to 36 |
| `gradient` | `angle` | number 0 to 360 |
| | `intensity` | number 0.02 to 0.4 |
| | `dark`, `light` | list of 2 or 3 colors `#RRGGBB` |

### the three glass levels
`glass_frame` is the glass of the panels (SURFACE) and of the floating things (FLOATING: dialogs, sheets). `glass_button` is the glass of the controls (INTERACTIVE). the three levels keep their own character in the app (their own blur, cover and shadow); the sections only give the numbers. a field that is missing in `glass_button` is taken from `glass_frame` (if that has it there), and if it is not there either, from the default of the app. the bottom navigation bar is always opaque and does not use the glass.

### readability check (schema 2)
a section does not make a theme exempt from readability. this is checked, and only for what the file itself changes (a file without `gradient` and glass sections is not checked here; the colors are checked as above):

for both variants, `text`, `icons` and `accent` need 4.5:1 and `border` 3:1 (each with a margin of 0.05 for the rounding of the model) against every sample of
- the background gradient: 21 points along each half of it, mixed the way the app draws it (with the `intensity` of the file, or the largest intensity the user can choose when the file has none). when the file sets an `intensity`, the gradient derived from the accent is checked too, because the user can choose it;
- a glass panel over those samples, for `glass_frame` and for `glass_button` (with the values they have after inheritance), in three looks: the real glass (surface color with a touch of the accent, covering by the smallest opacity the file allows), the stand-in glass (no blur, covering at least 80 %) and a glass inside another glass (34 % over the panel); each also with the light sheen at the top and the shade at the bottom at their strongest at rest.

this is NOT a guarantee that the whole app is readable. it does not check: what lies under a translucent panel in the app (other texts, images, the content that scrolls under it); dialogs and the share sheet over the window blur of the system; the text on a filled (accent) button; colors the user picks himself (the background colors "primary" / "secondary", an intensity above the file's); the real blur (it is modeled as the gradient itself); the small difference between this model and the screen. only a part of the readability is verified, and a theme that passes can still have a hard to read place.

## layout file (.json)
dashboard layout can be exported and imported in the dashboard layout editor (the buttons export layout and import layout under the restore button). the format is the one the layout is stored in: `{"v":1,"tiles":[{"action","visible","width","height"}],"gap":..,"labels":..}`. the file is at most 16 kB.

an imported file is read and checked whole first; then the app asks whether to replace the current layout, and only after the confirmation does it replace it (it never merges). a cancel or a refusal changes nothing. the file is refused, naming the field, for: unknown keys, an unknown or repeated `action`, a `width` outside 0.05 to 1, a `height` outside 56 to 400, a `gap` outside 4 to 16, a value of the wrong type, `v` other than 1, an empty `tiles` list, invalid json, a file over the limit. an action that is not in the file is added at the end. (the layout that the app stored itself is still read forgivingly, as before.)

## example
see `docs/sample-theme.json` (schema 1) and `docs/sample-theme-2.json` (schema 2). a deleted theme that was in use is replaced by `brand`.
