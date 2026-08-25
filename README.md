# lumii

`lumii` is a local-first SwiftUI prototype for getting dressed from a real closet. It is intentionally a private iOS slice: no account, cloud sync, shopping connection, calendar, or location is enabled.

## what works now

- **today:** type a real request, see one outfit, change one piece with preview / undo / keep, and save a look.
- **closet:** capture or add pieces, view personal versus clearly fictional sample pieces, inspect/edit a piece, search by name or note, filter to wearable-now pieces, and narrow by category.
- **lookbooks:** create a lookbook and save a text outfit idea; try that idea on the active Today look before choosing keep or undo.
- **search:** literal closet search and editable category filters.
- **settings:** immediate light / dark / system appearance changes, accent selection, sample closet reset, and an optional local JSON export under privacy → advanced.

## closet: current filter boundary

| available now | intentionally not claimed yet |
|---|---|
| name/note search | most-worn sorting |
| wearable-now filter | favourites |
| category filter | season filters |
| piece availability shown in the list | “not worn recently” sorting |

The right-hand features require a real wear-history and favourites model. They are not simulated from sample data. The next closet increment should add explicit **worn / favourite / last worn** records first, then provide shopping-style sort and nested facets such as tops → short sleeve → colour.

## run and test

Open `Lumii.xcodeproj` in Xcode and run the `Lumii` scheme on an iPhone simulator. Focused command-line validation uses:

```sh
xcodebuild test -project Lumii.xcodeproj -scheme Lumii -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

The full suite currently has known capture-quality fixture assertions that need repair/re-baselining; do not use a full-green claim until those are resolved.

## product and implementation notes

- Start with [docs/README.md](docs/README.md), then [product vision](docs/product-vision.md) and [current build status](docs/current-build-status.md).
- All app data stays local to the device in this prototype.
- The on-device language path has a deterministic fallback; see [future local model note](docs/future-local-model-note.md).
- The next implementation handoff is [Wave 4 closet memory and feedback](docs/overnight/handoff-2026-08-25-wave-4-closet-memory.md).
