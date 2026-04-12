import SwiftUI

enum AnimationTokens {
    static let panel = Animation.easeInOut(duration: 0.3)
    static let quickSpring = Animation.spring(response: 0.2, dampingFraction: 0.8)
    static let radialStagger = Animation.spring(response: 0.4, dampingFraction: 0.6, blendDuration: 0)
    static let hoverEase = Animation.easeInOut(duration: 0.15)
    static let hudFade = Animation.easeInOut(duration: 0.4)
    static let alertSpring = Animation.spring(response: 0.35, dampingFraction: 0.75)
    static let expandEase = Animation.easeInOut(duration: 0.2)
    static let fadeOut = Animation.easeOut(duration: 0.5)
    static let searchToggle = Animation.spring(response: 0.3, dampingFraction: 0.7)

    static let panelReduced = Animation.easeInOut(duration: 0.1)
    static let quickReduced = Animation.linear(duration: 0.05)
    static let radialStaggerReduced = Animation.linear(duration: 0.05)
    static let hoverEaseReduced = Animation.linear(duration: 0.02)
    static let hudFadeReduced = Animation.easeInOut(duration: 0.1)
    static let alertReduced = Animation.linear(duration: 0.05)
    static let expandReduced = Animation.linear(duration: 0.05)
    static let fadeOutReduced = Animation.easeOut(duration: 0.1)
    static let searchReduced = Animation.linear(duration: 0.05)
}
