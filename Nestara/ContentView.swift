//
//  ContentView.swift
//  Nestara
//
//  Created by SonicGoo on 5/4/26.
//

import SwiftUI

struct ContentView: View {
    private let memberSwatches: [(token: String, color: Color)] = [
        ("navy", .memberNavy),
        ("sage", .memberSage),
        ("teal", .memberTeal),
        ("terracotta", .memberTerracotta),
        ("plum", .memberPlum),
        ("slateBlue", .memberSlateBlue),
        ("rose", .memberRose),
        ("olive", .memberOlive)
    ]

    private let foundationSwatches: [(name: String, color: Color)] = [
        ("Navy", .brandNavy),
        ("Cream", .brandCream),
        ("Gold", .brandGold),
        ("Sage", .brandSage)
    ]

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 48) {
                wordmark
                memberRow
                foundationRow
                Spacer(minLength: 0)
            }
            .padding(.top, 64)
            .padding(.horizontal, 24)
        }
    }

    private var wordmark: some View {
        VStack(spacing: 8) {
            Text("Nestara")
                .font(.fraunces(48, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Where home life flows.")
                .font(.fraunces(16, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var memberRow: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(memberSwatches, id: \.token) { swatch in
                VStack(spacing: 6) {
                    Circle()
                        .fill(swatch.color)
                        .frame(width: 28, height: 28)
                    Text(swatch.token)
                        .font(.dmSans(11))
                        .foregroundStyle(Color.slate)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var foundationRow: some View {
        HStack(spacing: 16) {
            ForEach(foundationSwatches, id: \.name) { swatch in
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(swatch.color)
                        .frame(width: 56, height: 56)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.line, lineWidth: 1)
                        )
                    Text(swatch.name)
                        .font(.dmSans(11))
                        .foregroundStyle(Color.slate)
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
