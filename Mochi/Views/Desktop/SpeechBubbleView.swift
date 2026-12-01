import SwiftUI

/// Rounded motivational speech bubble displayed above the cat.
struct SpeechBubbleView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(Color.mochiBrown)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.bubbleBackground)
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
            )
            .frame(maxWidth: 220)
    }
}
