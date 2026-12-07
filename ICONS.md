# Icons

The source repository doesn't include these icon files: their license doesn't allow offering them for download. Get each one from [Flaticon](https://www.flaticon.com) under its own license, and credit its artist. They are the ones OpenFinances uses, and this app uses only these.

Flaticon's address for an icon ends in its ID: `flaticon.com/free-icon/<name>_<id>`.

## Files to add

Save each as a 192 px PNG, white on transparent, because the app tints them. `xls.png` is the exception: keep its colors.

| File | Icon | Artist | Flaticon ID |
|---|---|---|---|
| `assets/icons/calendar.png` | Calendar | Magnific | 2838764 |
| `assets/icons/check.png` | Check | Maxim Basinski Premium | 1055183 |
| `assets/icons/chevron_down.png` | Down | Dave Gandy | search by name |
| `assets/icons/chevron_up.png` | Down, turned | Dave Gandy | search by name |
| `assets/icons/chevron_left.png` | Down, turned | Dave Gandy | search by name |
| `assets/icons/chevron_right.png` | Down, turned | Dave Gandy | search by name |
| `assets/icons/close.png` | Close | ariefstudio | 2976286 |
| `assets/icons/danger.png` | Danger | Magnific | 7420995 |
| `assets/icons/edit.png` | Pencil | Anggara | 9356210 |
| `assets/icons/eraser.png` | Eraser | Magnific | 351588 |
| `assets/icons/fingerprint.png` | Fingerprint | riajulislam | 9796616 |
| `assets/icons/folder.png` | Folder | kmg design | 3735146 |
| `assets/icons/json.png` | Bracket curly | Assetwave | 12822453 |
| `assets/icons/palette.png` | Palette | Google | search by name |
| `assets/icons/percent.png` | Percent | meaicon | 17784166 |
| `assets/icons/title_tag.png` | Title tag | ekays.dsgn | 17496334 |
| `assets/icons/bug.png` | Bug report | Wiwin Winaldi | 12423723 |
| `assets/icons/github.png` | Github | riajulislam | 3291695 |
| `assets/icons/loading.png` | Loading | wind | 10933699 |
| `assets/icons/support.png` | Headset | Hilmy Abiyyu A. | 8743957 |
| `assets/icons/trash.png` | Trash bin | Md Tanvirul Haque | 4662651 |
| `assets/icons/undo.png` | Undo | KP Arts | 8669757 |
| `assets/icons/xls.png` | Xls | moniruldislam | 12082713 |

## The UIcons font

`assets/fonts/uicons/` holds Flaticon's UIcons fonts, as OpenFinances bundles them (its `tool/gen_uicons.py` downloads them from Flaticon's npm package, `@flaticon/flaticon-uicons` 3.3.1, and centers each glyph). `python tool/gen_uicons.py` here writes the app's glyphs (`lib/shared/ui/uicons.g.dart`) from those fonts, with no download. Credit: Uicons by Flaticon.

The app draws three of its glyphs itself: Bold Rounded "check" (a picked color) and "grip-lines" (a row's drag handle), and Solid Rounded "thumbtack" (a tracker pinned to Home). Settings > Data's info square draws Solid Rounded "info" from the full set. A tracker's icon is any Solid Rounded icon, from the icon picker, which offers all of them (3,544), the way OpenFinances's category icon picker does.

## The Journal's checkboxes

## Already drawn in the code

These are outlines in the Dart source, from OpenFinances, so there is nothing to download:

| Where | Icon | Artist | Flaticon ID |
|---|---|---|---|
| The "+" button | Add | Icon Mart | 10353299 |
| About: OpenProject (`lib/app/family_marks.dart`) | Ai brain | gravisio | 12350685 |
| About: OpenDesign (`lib/app/family_marks.dart`) | Ruler and pencil | Arkinasi | 10573683 |

## The bottom bar's tabs

The developer's choice (2026-11-07). `python tool/gen_nav_icons.py` turns their SVGs into Paths (`lib/app/nav_glyphs.g.dart`). The source repository doesn't include the SVGs in `tool/nav_icons/`: download each as SVG under that name. The license certificates are in `docs/licenses/flaticon/`.

| File | Tab | Icon | Artist | Flaticon ID |
|---|---|---|---|---|
| `tool/nav_icons/pie-chart.svg` | Statistics | Pie chart | Magnific | 3372533 |
| `tool/nav_icons/notebook.svg` | Journal | Notebook | Us and Up | 6780586 |
| `tool/nav_icons/settings.svg` | Settings | Settings | Graphics Plazza | 8917362 |

Their licenses ask for `designed by <author> from Flaticon` in the credits: About has it. Home's icon is drawn in code (a rounded square with a heart-rate line), no file. The certificates of icons no longer used (Widget, Database by The Chohans Brand, Database by HideMaru, Wrench and Hammer) stay in `docs/licenses/flaticon/`.

## The mark

The calipers on the plate (`assets/brand/`, the launcher icons and splash pictures) are Flaticon's "Calipers" by Magnific, 8359344, made into the mark by `opendesign master`, which keeps the license certificate. The license asks for this line in the credits: Calipers icon designed by Magnific from Flaticon.
