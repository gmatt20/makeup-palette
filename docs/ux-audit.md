# Glammie — project audit & UX roadmap

_Audit date: 2026-12-01. Scope: the whole repo at `31d4063` plus uncommitted work._

## 0. Status after the polish pass (2026-12-01)

Verified by running the iPhone Duo simulator (open, half-folded and closed)
unless marked otherwise.

| Item | Status |
|---|---|
| P0 #1 dropped renders | **Fixed.** Latest-value-wins render queue in `StudioMakeupBridge`; one whole-look composite per render. |
| P0 #2 palette/face disagree after relaunch | **Fixed.** The bridge persists and restores the app-level look, including opacity and custom colors. |
| P0 #3 errors and progress hidden | **Fixed.** Spinner and retry banner in `StudioControls`. The banner itself was not triggered in testing. |
| P0 #4 heavy Preview All | **Improved.** Model, composer and bare-face texture are loaded once and shared; preview cells save nothing. Memory was not measured on a device. |
| P0 #5 demo code in the main path | **Fixed.** Demo driver is `#if DEBUG`; the layout reads an optional environment value. |
| P1 #1 full-face categories | **Done.** 12 products in 4 tabs. |
| P1 #2 tap the face to pick a region | Not done. |
| P1 #3 per-product intensity | **Done.** The crease slider stays the master opacity. |
| P1 #4 before / after | **Done** as press-and-hold. No wipe slider. |
| P1 #5 undo / redo / reset | **Done.** |
| P1 #6 saved + preset looks | **Done.** Six presets, two premium. |
| P1 #7 skin tone | **Done differently:** try-on on the user's own photo, plus Match My Skin. |
| P1 #8 finishes | **Done.** Matte / satin / gloss / shimmer for lips, eyeshadow, highlight. Gloss and shimmer not visually checked. |
| P1 #9 lighting | **Done** as the mirror light: a lit frame plus warm / daylight / cool relighting of the face. Screen-brightness boost untested (device only). |
| P1 #10 brow shapes | **Done** on photos: 8 generated presets. Not on the 3D face. |
| P2 #11 shade discovery | Not done. |
| P2 #12 shop the look | **Partly.** 20 swatches link to a similar real product. |
| P2 #13 share / export | **Done** for a front snapshot. Saving to Photos not tested on a device. |
| P2 #14 Preview All upgrades | **Partly.** Tap a face to apply, shade labels, routed through the seam. |
| P2 #15 guided application | Not done. |
| P3 #16 live camera | Not done. A photo try-on stands in; see `docs/open-source-research.md`. |
| Touch-ups | **Done** on photos: skin smoothing checked, teeth whitening not. |
| Onboarding, haptics | **Done.** |
| App-target tests, StoreKit config | Not done. |
| README, AGENTS.md | **Updated.** |

## 1. Where things stand (as audited, before the polish pass)

**Health:** the app builds clean (only RealityKit `TextureResource.generate` deprecation
warnings) and the `MakeupCore` package tests pass (5 tests). The app target has **no tests**.

**What's done well**

- The architecture is solid for a hackathon. Palette → `MakeupEffectBridge` → `MakeupLook` → face
  is a real seam, and swapping the mock camera for the 3D face proved it.
- The fold-aware layout is the standout. It covers the split, crease-placed opacity, swatch
  reflection and the closed/open/landscape states, using real iOS 27.1 hinge APIs.
- The face engine is better than the UI on top of it. `MakeupCore` defines **17 treatments**,
  and UV masks ship for every one: foundation, concealer, blush, bronzer, four contours, three
  highlights, eyeshadow, eyeliner, brow fill, lipstick, lip liner and mascara.
- The premium/RevenueCat seam is cleanly abstracted and falls back to a mock.

**The gap in one sentence:** the engine can do a full face, but the app offers three products
(lips, blush, brows), one global strength slider, and no way to save, compare, undo or share.

## 2. Why the face is a 3D model, and how ready we are for a real camera

**The 3D face is a stand-in on purpose.** Development happens on the iOS Simulator, including
the foldable Duo simulator, and the Simulator has no camera and no ARKit face tracking. The
RealityKit face lets us build and test every makeup feature without a device. A live camera
try-on can only be checked by a human on a real TrueDepth iPhone.

**The architecture is already set up for the swap.**

- `MakeupPaletteView` is generic over `MakeupEffectBridge` and never touches the renderer.
- `CameraPreviewView` has a replaceable feed slot.
- `MakeupLook` is the one snapshot any renderer reads.
- `FaceMakeupEffectBridge` is the adapter for the 3D face. A camera version would be a sibling
  (e.g. `ARMakeupEffectBridge`). No extra renderer protocol is needed; the bridge protocol
  already plays that role.

**What the camera swap would touch:**

| Piece | Change | Why |
|---|---|---|
| New `ARMakeupEffectBridge` + AR renderer | new | The real work. The UV masks are authored for this 3D model, so the AR renderer needs its own masks remapped to `ARFaceGeometry`, or region masks built from face landmarks. |
| `ContentView.swift` | edit | It is where the pieces are chosen, so it names `FaceMakeupEffectBridge` and `bridge.face` directly. |
| `PreviewAllGridView.swift` | rework | **The one leak in the seam.** It imports `MakeupFace` and creates four `MakeupFaceController`s itself, bypassing the bridge. With a camera this becomes one camera feed rendered four ways. |
| Palette, catalog, models | none | Unaffected. |

**Rules for new work, so the swap stays cheap:**

1. Every feature goes through `MakeupEffectBridge` (writes), `MakeupLook` (reads) and
   `MakeupCatalog` (data). Never import `MakeupFace` from palette or feature code.
2. Express features as data in the app's `MakeupLook`: per-product intensity, finishes, saved
   and preset looks, undo history, product mapping. A camera renderer then gets them free.
3. Fix the "latest value wins" render queue (P0 #1) in the **bridge layer**, not inside
   `MakeupFaceController`. A live camera redraws at 60 fps and has the same async problem.
4. Anything that needs pixels from the renderer, such as share or export snapshots, gets a
   method on the bridge. Don't reach into RealityKit or `ARView`.
5. Some features matter only for the stand-in face: skin-tone choice, lighting presets and
   rotation (a live camera shows real skin and real light, and you just turn your head). They
   are fine for the demo, but rank them below features that carry over.
6. Don't spend time hand-tuning the 3D-face UV masks beyond what the demo needs, because they
   don't carry over.
7. When the next change touches Preview All, route it back through the bridge.

**Verification loop:** run the foldable Duo simulator, drive the palette, and screenshot the
3D face. Camera-only behavior can't be verified here and needs a device.

## 3. Bugs to fix before adding features (P0)

These break the core loop, which is "tap a shade and see it on the face". New features built
on top would inherit them.

| # | Issue | Where | Effect |
|---|---|---|---|
| 1 | **Render commands are dropped while one is in flight.** `commit` throws `.busy` when `isUpdating`, and the bridge fires every command as an independent `Task` and swallows the error. | `MakeupFaceController.swift:159`, `FaceMakeupEffectBridge.swift:36-95` | **Opacity only re-renders one region.** `applyOpacity` launches 3 tasks and 2 get `.busy`. Dragging the slider or color wheel, or tapping quickly, drops updates, so the face can stop on an intermediate value. Tapping **None** mid-render leaves the color on the face while the palette says None. |
| 2 | **Palette and face disagree after relaunch.** The face restores `latest-look.json` from disk, but the bridge starts with every effect `nil` and opacity `1`. | `MakeupFaceController.swift:68`, `FaceMakeupEffectBridge.swift:23-27` | The face shows red lips while the palette highlights "None". Opacity is no longer persisted; that only worked on the mock bridge, though AGENTS.md says it persists. |
| 3 | **Render errors never reach the user.** `commandError`, `isUpdating` and `persistenceWarning` exist, but nothing in the app reads them, and the main preview now hides its chrome. | `ContentView.swift` | Failures are silent, and nothing shows that a render is in progress. |
| 4 | **Preview All is very heavy.** Each of the 4 cells loads its own 558k-triangle USDZ and its own texture composer, which has a 2048² atlas. Temp look files are never deleted. | `PreviewAllGridView.swift:61-66` | Memory and thermal risk on a real device. The likely fix is one shared model and composer, or pre-rendered thumbnails. |
| 5 | **Brag-demo code ships in the main path.** `DuoStudioLayout` now *requires* a `BragForcedState` environment object, so any other use of it without one crashes. | uncommitted diff in `DuoStudioLayout.swift`, `ContentView.swift` | Put it behind `#if DEBUG`, or make the override an optional environment value. |

**Suggested fix for #1–#2:** make the bridge own one serial, latest-value-wins render
queue. It should send the **whole look** in one commit (a `setLook`/`apply(look)` on the
controller) rather than one commit per treatment. The bridge should then persist the
app-level look (option ids, custom colors, opacity) and hydrate from it on launch. The palette
and the face would then always agree, and drags would always settle on the final value.

## 4. Features the makeup experience needs

### P1 — the core of a try-on app

1. **Full-face categories.** Add Complexion (foundation, concealer), Cheeks (bronzer, contour,
   highlight), Eyes (eyeshadow, liner, mascara) and Lip liner. The masks already exist, so this
   is mostly app work:
   - Generalize `MakeupCategory` and its `Treatment` mapping.
   - Replace the bridge's hand-written `applyBrow/Blush/Lips` methods with one
     `apply(_ option:, to category:)`. Each new category currently costs 3 protocol methods and
     changes in 3 switches.
   - Change the palette to **category tabs or a region picker**. Eleven-plus vertical rows will
     not fit.
2. **Tap the face to pick a region.** Tapping the cheek jumps to Cheeks. This is the most
   natural way to navigate, and the UV masks can drive the hit-testing.
3. **Per-product intensity.** Real makeup is layered at different strengths, but today one
   global slider dims everything. Keep the crease slider, make it act on the *selected* product,
   and add an optional "master" control.
4. **Before / after.** `setComparison(_:)` already exists in the engine with no UI. Add
   press-and-hold on the face and a wipe slider. On the Duo, the two halves could show
   before and after side by side.
5. **Undo / redo / reset all.** `resetAll()` exists but has no UI. Try-on is exploratory, so
   people need a safe way back.
6. **Saved looks + preset looks.** Users should be able to name, save and re-apply complete
   looks, and apply curated presets in one tap ("Natural day", "Soft glam", "Bold red", "Smoky
   evening"). `MakeupLook` is already a full snapshot, so this is mostly persistence and UI.
   Presets also make strong premium content.
7. **Skin tone selection.** There is one fixed face. Shades read very differently on different
   complexions, so at minimum add skin-tone variants of the base texture, ideally with an
   undertone choice (warm / cool / neutral). This is the biggest trust and inclusivity gap.
8. **Finishes.** Matte, satin, gloss, shimmer and metallic for lips, eyes and highlight. These
   need a lit material or shader; the blend-math comment in the code says as much. The unused
   `MakeupSwatch.png` path could carry finish textures.
9. **Lighting presets.** Daylight, office, evening and ring-light. The face uses
   `UnlitMaterial`, so it cannot show how makeup reads under different light. This pairs with
   finishes.
10. **Brow shapes.** Brow shapes already exist on the bridge (`EyebrowMask`), but they need PNG
    stencils, engine rendering and a palette row. This is an existing open item.

### P2 — discovery, retention and revenue

11. **Shade discovery.** Favorites, recently used, an undertone filter and search. These matter
    once the catalog grows.
12. **Product mapping / shop the look.** Each shade maps to a real product (brand, name,
    price, link), with a "Shop this look" list. This adds affiliate revenue next to the
    subscription.
13. **Share / export.** Snapshot the face from front and three-quarter angles and open the
    share sheet. Add a shareable look code so a friend can load the same look.
14. **Preview All upgrades.** Tap a cell to apply that option (an existing open item), favorite
    from the grid, and compare whole saved looks, not just one category.
15. **Guided application.** Walk through the look step by step in application order. The
    `Treatment` declaration order is already the compositing order. Highlight each region on the
    face and give a one-line "how to apply" tip.

### P3 — the big bet

16. **Live camera try-on.** Use ARKit face tracking with the front camera. This is the feature
    users expect from a makeup app. The masks are authored in *this* model's UV space, so they
    would need remapping to `ARFaceGeometry`. Keep `MakeupLook` as the contract: it would
    become a second renderer behind the same bridge. This is high effort and high payoff, and it
    would also make skin tone (#7) automatic.

### Polish & housekeeping

- **Onboarding.** Add a 3-screen intro covering tap to apply, hold to recolor and fold for
  opacity. Hold-to-edit and the crease slider are invisible today.
- **Feedback and accessibility.** Add haptics on apply, a loading or "applying" indicator, and
  VoiceOver passes on the new controls.
- **Paywall testing.** Add a StoreKit configuration file so the paywall can be tested without
  the RevenueCat dashboard.
- **Tests.** Add tests for the app target: `PreviewAllSession`, the bridge queue and persistence.
- **Docs.** Update the README (it still describes a placeholder camera and Bitrig) and the
  AGENTS.md data-flow diagram (it still shows the mock bridge).

## 5. Suggested order

1. P0 #1–#3. Render queue, state hydration and error/progress UI. Small, and it unblocks
   everything else.
2. Generalize categories plus a tabbed palette (P1 #1). Every later feature depends on the
   new structure.
3. Before/after, undo/reset, and per-product intensity. These are cheap because the engine
   hooks exist.
4. Saved and preset looks, then share.
5. Skin tone, then finishes and lighting.
6. Live AR try-on as its own track.
