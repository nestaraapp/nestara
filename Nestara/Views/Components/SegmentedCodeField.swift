import SwiftUI

struct SegmentedCodeField: View {
    let length: Int
    @Binding var code: String
    var autoFocus: Bool = true

    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled(true)
                .focused($focused)
                .opacity(0.01)
                .onChange(of: code) { _, newValue in
                    let filtered = newValue
                        .uppercased()
                        .filter { $0.isLetter || $0.isNumber }
                    let trimmed = String(filtered.prefix(length))
                    if trimmed != code { code = trimmed }
                }

            HStack(spacing: 12) {
                ForEach(0..<length, id: \.self) { index in
                    cell(at: index)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        }
        .onAppear {
            if autoFocus { focused = true }
        }
    }

    private func cell(at index: Int) -> some View {
        let chars = Array(code)
        let character: Character? = index < chars.count ? chars[index] : nil
        let isCursor = (index == chars.count) && focused
        return VStack(spacing: 8) {
            Text(character.map(String.init) ?? " ")
                .font(.fraunces(28, weight: .medium))
                .foregroundStyle(Color.brandNavy)
                .frame(width: 36, height: 40)
            Rectangle()
                .fill(isCursor ? Color.brandNavy : Color.line)
                .frame(width: 36, height: isCursor ? 1.5 : 1)
        }
    }
}

#Preview {
    @Previewable @State var code = ""
    return VStack(spacing: 32) {
        Text("Enter your invite code.")
            .font(.fraunces(24, weight: .light))
            .foregroundStyle(Color.brandNavy)
        SegmentedCodeField(length: 6, code: $code)
    }
    .padding(32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.brandCream)
}
