import SwiftUI

struct BadgeUnlockView: View {
    let badge: Badge
    let onDismiss: () -> Void

    @State private var startDate = Date()
    @State private var particles: [ConfettiParticle] = []

    var body: some View {
        ZStack {
            Color.brandCream.opacity(0.92).ignoresSafeArea()
            confettiCanvas.ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer()
                emojiCard
                Text(badge.name)
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text(badge.description)
                    .font(.fraunces(16, weight: .light).italic())
                    .foregroundStyle(Color.slate)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                Spacer()
                Text("Tap to dismiss")
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slateSoft)
                    .padding(.bottom, 40)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onDismiss() }
        .onAppear {
            startDate = Date()
            particles = makeParticles(count: 30)
        }
    }

    private var emojiCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.surfacePaper)
                .frame(width: 96, height: 96)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.lineSoft, lineWidth: 1)
                )
                .shadow(color: Color.brandNavy.opacity(0.06), radius: 6, y: 2)
            Text(badge.emoji)
                .font(.system(size: 56))
        }
    }

    private var confettiCanvas: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
            Canvas { ctx, size in
                let elapsed = context.date.timeIntervalSince(startDate)
                for particle in particles {
                    drawParticle(particle, ctx: ctx, size: size, elapsed: elapsed)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func drawParticle(_ particle: ConfettiParticle,
                              ctx: GraphicsContext,
                              size: CGSize,
                              elapsed: TimeInterval) {
        let phase = (elapsed - particle.delay) / particle.duration
        guard phase >= 0 else { return }
        let easedPhase = min(1, phase * (2 - phase))
        let yStart = -20.0
        let yEnd = size.height + 30
        let yPos = yStart + (yEnd - yStart) * easedPhase
        let xPos = particle.xFraction * size.width + sin(elapsed * particle.swayRate) * particle.swayAmount
        let opacity = phase < 1 ? 1.0 - max(0, phase - 0.7) / 0.3 : 0.0
        var localCtx = ctx
        localCtx.opacity = opacity
        localCtx.translateBy(x: xPos, y: yPos)
        localCtx.rotate(by: .radians(particle.rotation + elapsed * particle.spinRate))
        let rect = CGRect(
            x: -particle.size / 2,
            y: -particle.size / 2,
            width: particle.size,
            height: particle.size * 0.5
        )
        localCtx.fill(Path(rect), with: .color(particle.color))
    }

    private func makeParticles(count: Int) -> [ConfettiParticle] {
        (0..<count).map { _ in
            ConfettiParticle(
                xFraction: Double.random(in: 0...1),
                size: CGFloat.random(in: 5...9),
                color: Bool.random() ? Color.brandGold : Color.brandSage,
                rotation: Double.random(in: 0...(2 * .pi)),
                spinRate: Double.random(in: -1.6...1.6),
                swayAmount: Double.random(in: 8...22),
                swayRate: Double.random(in: 0.5...1.4),
                delay: Double.random(in: 0...0.6),
                duration: Double.random(in: 2.4...3.6)
            )
        }
    }
}

private struct ConfettiParticle {
    let xFraction: Double
    let size: CGFloat
    let color: Color
    let rotation: Double
    let spinRate: Double
    let swayAmount: Double
    let swayRate: Double
    let delay: Double
    let duration: Double
}
