# Open-source materials for Glammie — research notes

_Researched 2026-12-01 by web and GitHub search. Licences marked "check" were
not read first-hand; read the LICENSE file before shipping anything._

## What was built from this (2026-12-01)

All six items in "What makes it useful on day 1" are in the app: photo try-on,
Match My Skin, generated brow shapes, touch-ups, finishes, and similar real
products. Nothing third-party was added; it is Apple Vision, Core Image and
our own code.

One finding changed the plan: **Vision's face landmarks do not work in the
iOS Simulator.** The face box is correct but the landmark points come back as
a small scrambled cluster. The app detects that and places features from the
face box using typical proportions, so the photo try-on was verified with
estimated features only. Real landmarks need a device.

## The short version

Nobody publishes a ready-made, openly licensed pack of brow shapes or touch-up
effects that drops into this app. What exists is building blocks. The most
useful finding is not an asset at all:

**The biggest day-1 gap is that a user sees a model's face, not her own.**
A photo try-on (pick a selfie, detect the face, paint the same `MakeupLook` on
it) closes that gap with Apple's built-in Vision framework. It needs no
camera, so it can be built and tested in the simulator, and it fits behind the
existing bridge as a second renderer.

## What exists

| Need | Best open option | Licence | Verdict |
|---|---|---|---|
| Face landmarks on a photo | **Apple Vision** `DetectFaceLandmarksRequest`: eyebrows, eyes, outer and inner lips, face contour, nose | Built into iOS | **Use.** No dependency. Simulator support should be confirmed with a quick spike. |
| Denser face mesh (478 points) with a fixed UV layout | **MediaPipe Face Landmarker**, iOS SDK via CocoaPods; ships a canonical face model | Apache 2.0 (check) | **Use later.** Masks drawn once in its UV layout would work on photos and a live camera. Adds a CocoaPods dependency. |
| Makeup pattern textures | **OpenMakeupSDK**: 49 eyeshadow, 12 eyeliner, 4 mascara, 4 blush, 3 lipstick patterns, plus WebGL shaders for matte / shimmer / glossy / glitter | MIT declared | **Reference only for now.** The original repo (`ehsanwwe/OpenMakeupSDK`) returns 404; only zero-star re-uploads remain, so the textures' origin can't be confirmed. Textures are in MediaPipe's UV layout, not our 3D model's. |
| Brow shapes | Nothing open. Results were paid stock (Adobe, Etsy) or "free PNG" sites with no stated licence | — | **Generate them.** See below. |
| Skin smoothing | **YUCIHighPassSkinSmoothing** (Core Image), also in MetalPetal and Harbeth | MIT | **Use** for a photo renderer. Not applicable to the 3D model. |
| Teeth whitening | Nothing open in Swift. Only commercial SDKs (Banuba) | — | **Build it**: mask the inner-lips landmark region and reduce yellow. Small. |
| Face parsing (pixel masks for skin, brows, lips, hair) | BiSeNet face-parsing, with Core ML conversions | Code MIT; training data **CelebAMask-HQ is non-commercial** | **Avoid** in a paid app unless a lawyer clears it. |
| Real foundation shades | **The Pudding** datasets: "Beauty Brawl" (2018, 625 shades with hex, brand, product) and the 2021 foundation-names set | Check (published on GitHub) | **Use** for a "find my shade" feature. 2018 data is dated. |
| Product catalogue with shade hex codes | **Makeup API** (`makeup-api.herokuapp.com`): brand, product, price, image, `product_colors` | **No licence stated**; hobby project | **Prototype only.** Don't ship on it. |
| Product and ingredient data | **Open Beauty Facts** | ODbL (share-alike on the database) | **Optional.** Good for ingredients; weak on shades. API is labelled experimental. |
| Whole try-on apps | AR-Lipstick (ARKit, lips only), several Python landmark scripts | Varies | **Reference only.** None is a maintained iOS project covering a full face. |
| Commercial SDKs | Banuba, Visage, Perfect Corp | Paid | Out of scope for "open source", but they are the benchmark. |

## Brow shapes without any assets

A brow is a simple shape, so it can be drawn from numbers:

- Take the eyebrow landmark points (Vision gives them on a photo; on the 3D
  model, the existing `browFill` mask gives the region).
- Describe a shape with a few parameters: arch height, arch position,
  thickness at the head and tail, tail length, and tail angle.
- Ship named presets as parameter sets: Natural, Soft Arch, High Arch,
  Straight, Rounded, S-Shape, Feathered.
- Render the result as the brow mask and tint it with the chosen brow shade.

This needs no licensing, scales to any face, and maps onto the existing
`EyebrowMask` seam (`applyEyebrowMask` is already on the bridge). The
`assetName` field would become shape parameters.

## What makes it useful on day 1

Ranked by value to a first-time user, with what each one needs.

1. **Try it on your own photo.** Vision landmarks + a 2D compositor that reads
   `MakeupLook`. New `PhotoMakeupEffectBridge` beside the 3D-face one; the
   palette is unchanged. This is the one that matters most.
2. **Find my foundation shade.** Sample skin colour from the cheek and jaw of
   the photo, then pick the nearest catalogue shade. The Pudding data can map
   that to real brand shades.
3. **Brow shapes.** Parametric presets as above.
4. **Touch-ups on the photo.** Skin smoothing (MIT code exists) and teeth
   whitening (small custom filter). Offer them as a "Touch up" tab, off by
   default, so the try-on stays honest about what makeup does.
5. **Finishes.** Matte / satin / gloss / shimmer. OpenMakeupSDK's shaders show
   the approach; write our own rather than copy until its origin is clear.
6. **Real products.** A hand-curated set of real shades per category beats
   depending on the Makeup API. Start with 5 to 10 well-known products per
   category and store brand, name, hex and a link.

## Risks to keep in view

- **Non-commercial training data.** Many face models are MIT-licensed code
  trained on research-only datasets. Glammie has a paid tier, so this matters.
- **Re-uploaded repos.** A licence file in a re-upload does not prove the
  uploader had the right to grant it.
- **Photos are personal data.** Process on device, don't upload, and say so.
- **Shade accuracy.** Screen colour is not skin colour. Present shade matches
  as a starting point, not a guarantee.

## Sources

- [OpenMakeupSDK mirror](https://vat.pages.dev/ehsanwwe/OpenMakeupSDK) and [listing](https://awesome.ecosyste.ms/projects/github.com%2Fehsanwwe%2Fopenmakeupsdk)
- [GitHub topic: makeup](https://github.com/topics/makeup), [Virtual-Makeup](https://www.github.com/srivatsan-ramesh/Virtual-Makeup), [AR-Lipstick](https://www.github.com/ApolloZhu/AR-Lipstick)
- [MediaPipe Face Mesh docs](https://github.com/google-ai-edge/mediapipe/blob/master/docs/solutions/face_mesh.md), [Face Landmarker for iOS](https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker/ios), [MediaPipe 3D Face Transform](https://developers.googleblog.com/en/mediapipe-3d-face-transform/)
- [Apple Vision DetectFaceLandmarksRequest](https://developer.apple.com/documentation/vision/detectfacelandmarksrequest.md), [Analyzing a selfie](https://developer.apple.com/documentation/vision/analyzing-a-selfie-and-visualizing-its-content.md)
- [YUCIHighPassSkinSmoothing](https://github.com/YuAo/YUCIHighPassSkinSmoothing), [SkinSmoothingFilter](https://www.github.com/shima11/SkinSmoothingFilter), [Banuba beauty-ios](https://github.com/Banuba/beauty-ios)
- [Face-Parsing Core ML](https://huggingface.co/mlboydaisuke/Face-Parsing-CoreML), [face-parsing.PyTorch](https://github.com/isemantics/face-parsing.PyTorch), [facial image quality survey (licences)](https://arxiv.org/pdf/2211.08030)
- [The Pudding: makeup shades](https://pudding.cool/2018/06/makeup-shades/), [foundation names](https://pudding.cool/2021/03/foundation-names/), [TidyTuesday data notes](https://rfordatascience.github.io/tidytuesday/data/2021/2021-03-30/readme.html)
- [Makeup API listing](https://publicapis.io/makeup-api)
- [Open Beauty Facts](https://www.github.com/openfoodfacts/openbeautyfacts), [Open Food Facts licence guide](https://openfoodfacts.github.io/documentation/docs/Product-Opener/api/tutorials/license-be-on-the-legal-side/)
- [Wikimedia Commons: Eyebrows](https://commons.wikimedia.org/wiki/Category:Eyebrows)
