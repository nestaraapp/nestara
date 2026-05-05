import SwiftUI

struct NestaraMarkView: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            housePath
                .stroke(
                    Color.brandNavy,
                    style: StrokeStyle(lineWidth: max(1.5, size * 0.045),
                                       lineCap: .round,
                                       lineJoin: .round)
                )

            checkPath
                .stroke(
                    Color.brandSage,
                    style: StrokeStyle(lineWidth: max(1.5, size * 0.05),
                                       lineCap: .round,
                                       lineJoin: .round)
                )

            Circle()
                .fill(Color.brandGold)
                .frame(width: size * 0.16, height: size * 0.16)
                .offset(x: size * 0.34, y: -size * 0.36)
        }
        .frame(width: size, height: size)
    }

    private var housePath: Path {
        Path { path in
            let width = size
            let height = size
            path.move(to: CGPoint(x: 0.14 * width, y: 0.50 * height))
            path.addLine(to: CGPoint(x: 0.50 * width, y: 0.14 * height))
            path.addLine(to: CGPoint(x: 0.86 * width, y: 0.50 * height))
            path.addLine(to: CGPoint(x: 0.86 * width, y: 0.86 * height))
            path.addLine(to: CGPoint(x: 0.14 * width, y: 0.86 * height))
            path.closeSubpath()
        }
    }

    private var checkPath: Path {
        Path { path in
            let width = size
            let height = size
            path.move(to: CGPoint(x: 0.34 * width, y: 0.66 * height))
            path.addLine(to: CGPoint(x: 0.46 * width, y: 0.78 * height))
            path.addLine(to: CGPoint(x: 0.68 * width, y: 0.55 * height))
        }
    }
}

#Preview {
    VStack(spacing: 24) {
        NestaraMarkView(size: 50)
        NestaraMarkView(size: 96)
        NestaraMarkView(size: 160)
    }
    .padding()
    .background(Color.brandCream)
}
