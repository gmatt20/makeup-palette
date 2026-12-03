# AGENTS.md — MakeupPalette

Guidance for AI agents (and humans) working on this repo. Read this first.

## What this is

**Glammie** (code name `MakeupPalette`): a SwiftUI iPhone **Duo (foldable)**
makeup try-on app, built at a hackathon.

There is **no live camera**, on purpose: development runs on the iOS
Simulator, which has no camera or ARKit face tracking. Makeup is drawn on one
of two faces instead, and the user can switch between them:

- a RealityKit **3D stand-in face** (`Packages/MakeupFace`), and
- **the user's own photo**, picked from their library (`Photo/`).

The makeup palette (MP) writes to whatever renders the face (FC) through a
single, decoupled seam, so a live-camera renderer can be added as a third
renderer without touching the palette. See `docs/ux-audit.md` section 2.

- Target: iOS **26.0** deployment, but the fold-aware layout uses **iOS 27.1**
  hinge APIs behind `#available` (see below).
- `TARGETED_DEVICE_FAMILY = 1` (iPhone).
- Fonts: Helvetica Neue, centralized and swappable (`PaletteTypography`).

## Build & run

```sh
xcodebuild build \
  -project MakeupPalette.xcodeproj \
  -scheme MakeupPalette \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -configuration Debug
```

**Always build after changes.** SourceKit shows "Cannot find type ... in
scope" per-file diagnostics while editing — that is single-file analysis
noise (types live in sibling files) and clears on a full build. Trust the
`xcodebuild` result, not the inline diagnostics.

The fold-specific behavior (hinge angle, split, reflection, opacity
placement) only manifests on a **foldable simulator / device**; a normal
iPhone sim exercises the pre-27.1 fallback path.

## Xcode project gotcha (IMPORTANT)

The project uses **explicit file references** — it does NOT use synchronized
file groups. **A new `.swift` file will not compile until it is registered in
`MakeupPalette.xcodeproj/project.pbxproj`** in four places:

1. `PBXBuildFile` section
2. `PBXFileReference` section
3. the correct `PBXGroup` (Models / Palette / Layout / Camera / Face / Photo / Premium)
4. the `PBXSourcesBuildPhase` `files` list

IDs follow the pattern `A10000000000000000000XX`. Pick the next free pair
(one for the fileRef, one for the buildFile). Copy an existing entry as a
template. Forgetting this yields "Cannot find ... in scope" that a build
does NOT resolve.

## Architecture (data flow)

```
MP (MakeupPaletteView, LooksTabView)          camera chrome (StudioControls)
  --press--> bridge.select                      --hold--> bridge.setShowingOriginal
  --hold---> SwatchColorEditor -> bridge.select --tap---> bridge.snapshot (share)
  --sliders-> bridge.setIntensity / applyOpacity
  --looks--> bridge.applyLook
  --header-> bridge.undo / redo / resetAll
        |
        v
  MakeupEffectBridge (protocol)
        ^ implemented once by LookEditingBridge (extension) over a
        | MakeupLookEditor (pure value: look + undo/redo history)
        |
  StudioMakeupBridge  (the app's bridge: look, undo, persistence, render queue)
        |  hands finished MakeupLooks to the active renderer
        v
  MakeupRenderer (protocol)
        |-- FaceModelRenderer   3D stand-in face          (Face/)
        |-- PhotoRenderer       the user's own photo      (Photo/)
        `-- (a live-camera renderer would be a third)
```

**Golden rule:** the MP and FC communicate ONLY through
`MakeupEffectBridge` (writes) and `MakeupLook` (reads). Do not let the
camera reach into palette internals, or vice versa. **Only `Face/` and
`ContentView` (the composition root) may `import MakeupFace`.** A renderer
never sees the palette; it is handed finished `MakeupLook`s.

**Render queue:** `StudioMakeupBridge` owns a latest-value-wins render loop.
Edits update `look` synchronously and mark it stale; one loop calls
`renderer.render(look)` with the newest look and never overlaps calls. Never
fire one render task per edit — that is how updates used to get dropped.
Switching renderer (`bridge.use(_:)`) keeps the look, undo history and palette.

**Capabilities:** a renderer declares what it can draw
(`RendererCapabilities`: `.finishes`, `.browShapes`, `.touchUps`) and may
report `skinTone`. The palette hides controls the active renderer can't honor.
The 3D face does finishes only; the photo does all three and measures skin.

**Persistence:** the bridge saves the app-level look (`StoredLook`, in
`UserDefaults`) on every change and hydrates from it at launch, so palette and
face always start in agreement. Saved looks live in `LookLibrary`. The user's
photo is kept on device by `PhotoSubjectStore` and restored at launch.

### Directory map

- `Models/`
  - `MakeupColor` — RGB floats, `Codable`; `init(rgb:)`,
    `init(hue:saturation:brightness:)`, and `.hsb` (used by the color wheel).
  - `MakeupSwatch` — `enum { .color(MakeupColor), .png(assetName:) }`.
    **Extensible on purpose** — add cases here for new swatch kinds.
  - `MakeupOption` — one selectable swatch (`id, category, name, swatch, tint`);
    `.editableColor`, `.recolored(to:)`.
  - `MakeupCategory` — the 12 products (lips, lipLiner, blush, bronzer,
    contour, highlight, eyeshadow, eyeliner, mascara, brow, foundation,
    concealer). Each has a `group` (`MakeupGroup`: lips / cheeks / eyes / skin =
    the palette tabs) and a `defaultIntensity`. **To add a product:** add a
    case here, its shades in `MakeupCatalog`, and its regions in
    `MakeupCategory.coreTreatments` (`Face/`). Nothing else changes.
  - `MakeupCatalog` — shade data for every category, `option(id:)` lookup, and
    `presets` (`LookPreset`). Skin shades are never premium.
  - `MakeupLook` — immutable snapshot the FC reads: `effects`, per-product
    `intensities` and `finishes`, `browShape`, `touchUps`, master `opacity`.
    Renderers draw `strength(for:)` = intensity × opacity.
  - `MakeupFinish` / `TouchUps` — matte / satin / gloss / shimmer (only for
    categories whose `finishes` is non-empty: lips, eyeshadow, highlight), and
    skin smoothing + teeth whitening amounts.
  - `BrowShape` — a brow shape as numbers (arch, peak, thickness, tail), with
    8 presets and `outline(head:tail:up:)`, shared by the palette tile and the
    photo renderer. It is the outline that the brow tint fills.
  - `StudioLight` — the mirror light: on/off, tone (warm / daylight / cool),
    brightness, and `gain` (the per-channel multiplier renderers apply). It
    lives on the bridge (`light`, `setLight`), **not** in `MakeupLook`: it is
    a viewing condition, so it isn't undone, saved with a look, or shared.
  - `MakeupRenderer` / `RendererCapabilities` — the renderer protocol.
  - `StudioMakeupBridge` — the app's bridge (see Architecture).
  - `RealProduct` — a real product in the same shade family as a swatch;
    `MakeupCatalog.similarProduct(to:)`. Hand-picked names, always worded
    "similar to", linked as a web search.
  - `MakeupLookEditor` — pure value: the look + undo/redo. Continuous edits of
    one control (slider / color-wheel drag) coalesce into one undo step.
  - `MakeupEffectBridge` — the write protocol. `LookEditingBridge` (same file)
    implements every write over a `MakeupLookEditor`; a new bridge only stores
    an `editor` and reacts in `lookDidChange()`.
  - `MockMakeupEffectBridge` — `@Observable` bridge with no renderer.
  - `MakeupCatalog` also has `closestOption(to:in:)` for skin matching.
  - `StoredLook` / `LookPersistence` — on-disk form of a look (option ids +
    exact colors) and the current-look store.
  - `LookLibrary` / `SavedLook` — the user's named looks, persisted.
  - `LookPreset` — a curated one-tap look; some are premium.
  - `PreviewAllSession` — pure value for "Preview All": a category + page;
    `visibleOptions` (4 at a time, short last page wraps to the start),
    `showNextPage/PreviousPage` (cyclic), `looks(over:)` → one `MakeupLook`
    per camera (base look with that category swapped; keeps a user recolor).
- `Palette/`
  - `MakeupPaletteView` — the white MP panel: header (undo / redo / remove
    all), tab chips (one per `MakeupGroup` + Looks, with applied-count
    badges), and the master opacity control. Reads `\.opacityPlacement`.
    Selected tab is `@SceneStorage` so it survives the Preview All swap.
  - `PaletteCategoryRow` — one product's row: None, Preview All, press/hold
    swatches, and once a shade is on: its intensity slider, finish chips, and
    a "Similar to …" product link.
  - `BrowShapeRow` — brow shape tiles drawn from `BrowShape.outline`.
  - `TouchUpTabView` — the Touch Up tab (smooth skin, whiten teeth).
  - `PaletteSliders` — `HorizontalOpacitySlider`, `VerticalOpacitySlider`
    (master opacity) and `IntensitySlider` (per product).
  - `LooksTabView` — presets, saved looks (hold to delete), Save Current Look.
  - `SwatchColorEditor` — long-press modal; **circular hue/saturation color
    wheel** + brightness slider; streams changes back to the bridge.
  - `OnboardingView` — first-launch tips for the invisible gestures.
  - `PaletteTypography` — swap fonts here (Helvetica Neue today).
  - `CreaseOpacitySlider` — label-free opacity slider (either axis) that
    `DuoStudioLayout` places inside the fold while bent. Track fills red from
    empty (0%) to full (100%); the thumb is an interactive Liquid Glass knob.
  - `MakeupColor+SwiftUI` — `Color(makeupColor:)`.
- `Layout/`
  - `DuoStudioLayout` — the fold-aware container. Reads hinge via
    `onHingeChange` / `DeviceHinge` (iOS 27.1) with a size-class fallback.
    Owns the split, the reflection state, and opacity placement. Slots:
    `camera`, `cameraChrome` (overlay kept inside the safe area), `palette`,
    and `crease: (Axis) -> View`, centered on the active `.division`
    `ReservedRegion` (the layout never knows it's an opacity control).
    `\.forcedFoldMode` (optional env value, nil by default) pins a fold state
    for the demo video.
  - `SwatchReflection` — `SwatchReflection` env value + `OpacityPlacement`
    enum + env plumbing.
- `Face/` — **the 3D-face adapter; the only folder that knows RealityKit.**
  - `FaceModelRenderer` — `MakeupRenderer` over `MakeupFaceController`. Also
    `MakeupLook.coreLook()` and `MakeupCategory.coreTreatments` (app look →
    the model's UV regions).
  - `FaceLookPreview` — a throwaway face wearing one `MakeupLook`, used as the
    Preview All cell. Ephemeral controller; shares model + textures through
    the package's `FaceAssetCache`.
- `Photo/` — **the photo renderer.** Everything runs on device.
  - `FaceGeometry` / `PhotoFaceAnalyzer` — where the face's parts are, from
    Apple Vision. If the landmarks don't span the face box (always the case in
    the Simulator, where Vision's landmark model returns garbage), features
    are placed from the box instead (`FaceGeometry.estimated(in:)`).
  - `PhotoMaskBuilder` — draws each product's soft mask from the landmarks.
    These recipes are the counterpart of the 3D model's baked UV masks.
  - `PhotoCompositor` — paints a look onto the photo with Core Image, using
    the same tint math as the 3D face; also finishes, touch-ups, `skinTone()`.
  - `PhotoRenderer` — `MakeupRenderer` over the above; `PhotoSubjectStore`
    keeps the photo between launches.
  - `PhotoViews` — `PhotoFaceView` (the feed) and `PhotoLookPreview` (the
    Preview All cell).
- `Premium/`
  - `PremiumStore` — protocol gating premium shades (`isSubscribed`,
    `monthlyPriceText`, `subscribe()`, `restore()`). **This is the RevenueCat
    integration seam** — its doc comment maps each member to the SDK call.
  - `MockPremiumStore` — `@Observable` demo store; grants entitlement on
    `subscribe()` and persists it in `UserDefaults`.
  - `PaywallView` — the $4.99/mo subscription sheet; presentation-only, calls
    back to run the purchase so it works over mock or RevenueCat unchanged.
  - `RevenueCatPremiumStore` — live store (`#if canImport(RevenueCat)`):
    `Purchases.configure`, entitlement `premium`, `customerInfoStream`,
    purchase/restore, real localized price.
  - `PremiumStoreFactory` — the one place that picks the store: RevenueCat when
    the SDK + API key are present, else `MockPremiumStore`. `ContentView` uses
    it and passes `any PremiumStore` to the palette.
  - `AppSecrets` — reads `REVENUECAT_APPLE_API_KEY` from `Info.plist`.
- `Camera/` — renderer-agnostic camera-side views.
  - `CameraPreviewView` — layers a non-interactive effects overlay over a
    replaceable feed.
  - `StudioControls` — camera chrome: hold-to-compare, share, a "still
    drawing" spinner, and a retry banner on render failure. Bridge-only.
  - `MirrorLight` — `MirrorLightFrame` (the glowing band around the camera,
    which also turns the screen to full brightness while on),
    `MirrorLightButton` (tap to turn on; popover for tone and brightness).
  - `ShareLookSheet` — the captured face + product list + `ShareLink`.
  - `PreviewAllGridView` — full-screen 2×2 grid, generic over a
    `cell: (MakeupLook) -> View` the caller supplies, with shade chips, tap to
    apply, and bottom-right up / down / close glass buttons.
  - `MockCameraFeedView` / `MockCameraEffectsView` — the original placeholder
    feed and effect badges; unused while the 3D face is wired in.
- `Packages/MakeupFace/` — the 3D face component (`MakeupCore` + `MakeupFace`).
  `MakeupStyle.finish` (`Finish`) adds matte / gloss / shimmer to the blend.
  `MakeupFaceController.setLight(_:)` (`LightGain`) relights both the made-up
  and bare textures. `MakeupFaceController.setLook(_:)` composites a whole look at once;
  `snapshot()` captures the view; `init(persistsLook: false)` makes an
  ephemeral controller; `FaceAssetCache` loads the USDZ, composer and
  bare-face texture once and shares them.

## Key behaviors & their rules

- **Swatch interaction:** tap = apply immediately (`bridge.select`); long-press
  (0.35s) = open the circular color editor. Only `.color` swatches are
  editable.
- **Intensity vs opacity:** each applied product has its own **intensity**
  slider under its swatches (`bridge.setIntensity`, falls back to
  `MakeupCategory.defaultIntensity`). **Opacity** is the master control on top
  of all of them: `0.0...1.0 Float`, default `1.0`, clamped, persisted. Its
  placement is fold/orientation-aware (`OpacityPlacement`): **crease**
  (partially folded — an active `.division` region exists; slider drawn IN the
  fold, palette hides its own), else **top** (portrait), **leading**
  (landscape, not fully open), **bottom** (landscape fully open). Neither may
  ever dim the palette UI — only the rendered makeup.
- **Undo / redo / remove all:** palette header. Everything that changes the
  look is undoable, including presets and remove-all (so remove-all has no
  confirmation). History is per launch; remove-all keeps the master opacity.
- **Whose face:** the camera's photo button opens the system photo picker;
  a photo with no detectable face shows an alert and changes nothing. The cube
  button returns to the 3D face. The 3D face view stays mounted (hidden) under
  the photo, and at launch it loads before a saved photo is restored — in the
  Simulator, RealityKit draws nothing for a model loaded after the photo
  pipeline has run.
- **Finishes:** chips under the intensity slider for lips, eyeshadow and
  highlight. Both renderers draw them.
- **Brow shapes, Touch Up, Match My Skin:** photo only. Brow shapes add to
  the natural brow like pencil; they can't remove hair. Touch-ups start at 0.
  Match My Skin samples the best-lit skin patch and picks the nearest
  foundation, plus a slightly lighter concealer.
- **Similar products:** `MakeupCatalog.similarProduct(to:)`; never shown for a
  recolored swatch. Approximate by nature — keep the "similar to" wording.
- **Mirror light:** the bulb button on the camera. Real: a lit band frames the
  camera and the screen goes to full brightness (restored when the light is
  off or the app leaves the foreground). Simulated: both renderers brighten
  and tint the face by `StudioLight.gain`, applied after all makeup, and the
  before/after "original" is relit too. Persisted; the lit band shows in
  nothing that is shared, but the relit face does.
- **Before / after:** press and hold the compare button on the camera
  (`bridge.setShowingOriginal`). It never edits the look.
- **Looks:** the Looks tab applies presets and saved looks with
  `bridge.applyLook` (one undo step) and keeps the user's current master
  opacity. Free presets use only free shades.
- **Share:** the share button asks the bridge for `snapshot()` and shows
  `ShareLookSheet`. Do not capture the renderer's view directly.
- **Hinge reflection:** each swatch box mirrors across the phone's longer axis
  while the hinge angle is strictly **> 3° and < 87°** (3° padding). See
  `swatchReflectionEffect`.
- **Preview All:** each category row has a "Preview All" tile between None
  and the swatches. It calls `MakeupPaletteView.onPreviewAll(category)`;
  `ContentView` holds `previewAll: PreviewAllSession?` and swaps the whole
  `DuoStudioLayout` (camera + palette) for `PreviewAllGridView`. Up/down
  cycle by 4 options (disabled when a category has ≤ 4); close returns to the
  single camera + palette. Browsing applies nothing; **tapping a face applies
  that shade and closes the grid** (a locked premium shade opens the paywall).
- **Layout:** closed = camera full-screen; open = split (camera top / palette
  bottom in portrait, camera left / palette right in landscape). Camera gets
  the larger share via `splitArrangementLayoutRatio(0.64)`.
- **Premium gating:** `MakeupOption.isPremium` marks ~1/3 of each color group
  (never skin shades), and `LookPreset.isPremium` gates some presets.
  A locked premium swatch (premium && `!isSubscribed`) shows a gold border +
  lock icon; tapping or holding it opens the `PaywallView` instead of
  applying. Subscribing unlocks all premium swatches live. The palette is
  generic over `Store: PremiumStore` (mirrors the `Bridge` generic) so
  Observation tracks `isSubscribed`.

## Discovering the iOS 27.1 hinge/fold API

These symbols are NOT in public docs training data. Read the SDK interface:

```
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.1.sdk/System/Library/Frameworks/SwiftUICore.framework/Modules/SwiftUICore.swiftmodule/arm64-apple-ios-simulator.swiftinterface
```

Relevant: `DeviceHinge { status, angle }`, `DeviceHingeContext.hinge`,
`View.onHingeChange`, `GeometryProxy.reservedRegions(kind:.division)`,
`ArrangementView` + `.arrangementViewStyle(.split)`,
`View.splitArrangementLayoutRatio(_:)`.

## Secrets / config

The RevenueCat public Apple SDK key (`appl_...`) lives in **`.env`** as
`REVENUECAT_APPLE_API_KEY` (git-ignored). A SwiftUI binary can't read `.env`,
so it flows in as a build setting:

```
.env ──scripts/gen-secrets.sh──▶ Config/Secrets.xcconfig  (git-ignored)
                                   #include? by Config/Base.xcconfig (committed)
                                   ──▶ target baseConfigurationReference
                                   ──▶ Info.plist $(REVENUECAT_APPLE_API_KEY)
                                   ──▶ AppSecrets.revenueCatAPIKey
```

On a fresh clone: `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig`
and paste the key, **or** put it in `.env` and run `scripts/gen-secrets.sh`.
No key → `AppSecrets` returns nil → `MockPremiumStore` (paywall still demoable).
Only the **public** key (`appl_...`) belongs here — never the secret (`sk_...`).

## Conventions

- Match the surrounding style: two-space indent, `@ViewBuilder` helpers,
  small private structs per component, doc-comment the "why".
- Keep new cross-cutting state in the environment (see `SwatchReflection`,
  `OpacityPlacement`) rather than threading params deep.
- Commits are **authored by the human** — do not run `git commit` unless
  explicitly asked. When asked, end messages with:
  the `Co-Authored-By:` line for the model doing the work.
- PR descriptions end with:
  `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

## Open items / next steps

The full roadmap and its status live in `docs/ux-audit.md`.

- [ ] **No tests for the app target.** `MakeupLookEditor`, `StoredLook`,
  `PreviewAllSession` and `LookPreset` are pure values and easy to test, but
  the project has no test target yet (only `MakeupCore` has tests).
- [ ] **Tap the face to pick a region.** Not built; needs mesh hit-testing in
  the renderer, exposed through the bridge.
- [ ] **Verify the photo try-on on a real device.** In the Simulator Vision's
  landmarks are unusable, so everything was verified with the face-box
  estimate. Real landmarks, tilted heads, glasses, and non-frontal selfies are
  untested, as are gloss/shimmer, teeth whitening, and Preview All on a photo.
- [ ] **Brow shapes on the 3D face.** Its UV atlas scatters the brows across
  islands, so shapes are photo-only.
- [ ] **Mirror light on a device.** The simulator can't show screen
  brightness, so the boost and how well the band lights a real face are
  unverified. Checked: frame, warm tone, relit 3D face, persistence. Not
  checked: cool tone, the photo renderer under light, compare under light.
- [ ] **Mask art is rough at full strength** (mascara and blush especially).
  Defaults are tuned down; don't hand-tune the masks — they don't carry over
  to a camera renderer.
- [ ] **Verify the camera split ratio on a real foldable.** On a true
  dual-display hinge the split may be physically locked to 50/50 and
  `splitArrangementLayoutRatio(0.64)` ignored. If so, the fallback is a
  manual `GeometryReader` + ratio layout that crosses the crease — confirm
  the trade-off with the human before doing it.
- [ ] **PNG swatch path is coded but unexercised.** `MakeupSwatch.png` and its
  `Image(assetName)` rendering exist, but no catalog entry uses it.
- [ ] **Shade discovery.** No favorites or search. "Similar to" covers only
  20 swatches and its product names were not checked against a catalog.
- [ ] **Finish RevenueCat go-live (dashboard + verify).** Create the `premium`
  entitlement and a $4.99/mo product (linked to an App Store Connect product)
  in the RevenueCat dashboard, then verify a real purchase via a StoreKit
  config file or sandbox account on a device/Xcode run — cannot be verified
  from headless `xcodebuild`. Confirm the key in `.env` is the RevenueCat
  **Apple public SDK key** (`appl_...`).
- [ ] **Live camera renderer.** A third `MakeupRenderer`. `PhotoMaskBuilder`'s
  landmark recipes are the natural starting point. Device-only to verify.
- [ ] **Share to Photos is untested on a device.** The usage string is in
  `Info.plist`; the simulator run only confirmed the capture and the sheet.

## Handoff checklist

Before handing off, confirm:

1. `xcodebuild ... build` succeeds (no errors).
2. Any new `.swift` file is registered in all four `project.pbxproj` places.
3. New cross-MP/FC data flows go through `MakeupEffectBridge` + `MakeupLook`
   only, and nothing outside `Face/` and `ContentView` imports `MakeupFace`.
4. This file (`AGENTS.md`) is updated: move done items out of "next steps",
   add new open items, and note any new API on the bridge.
5. Working tree is left building and uncommitted unless the human asked for a
   commit; if summarizing, restate the suggested commit message.
