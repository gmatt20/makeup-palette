import SwiftUI

/// The camera feed while the user is trying makeup on their own photo.
struct PhotoFaceView: View {
  var renderer: PhotoRenderer

  var body: some View {
    ZStack {
      Color.black
      if let image = renderer.displayImage {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
          .accessibilityLabel("Your photo with makeup")
      }
    }
  }
}

/// The user's photo wearing one `MakeupLook`, for side-by-side previews such
/// as the Preview All grid. The photo renderer's counterpart to
/// `FaceLookPreview`.
struct PhotoLookPreview: View {
  var renderer: PhotoRenderer
  var look: MakeupLook

  @State private var image: UIImage?

  var body: some View {
    ZStack {
      Color.black
      if let image {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
      } else {
        ProgressView().tint(.white)
      }
    }
    .clipped()
    .task(id: look) {
      image = await renderer.image(for: look)
    }
  }
}
