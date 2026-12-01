import SwiftUI
import SpriteKit

/// Hosts the SpriteKit cat scene with speech bubble overlay.
struct CatDesktopView: View {
    @ObservedObject var viewModel: CatSceneViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            CatSpriteView(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(true)

            if viewModel.speechBubbleVisible, let text = viewModel.speechBubbleText {
                SpeechBubbleView(text: text)
                    .padding(.bottom, 90)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .background(Color.clear)
    }
}
