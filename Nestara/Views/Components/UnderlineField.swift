import SwiftUI

struct UnderlineField: View {
    enum Kind {
        case text
        case secure
    }

    let placeholder: String
    @Binding var text: String
    var kind: Kind = .text
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var autocapitalization: TextInputAutocapitalization = .never

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Group {
                switch kind {
                case .text:
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                        .textInputAutocapitalization(autocapitalization)
                case .secure:
                    SecureField(placeholder, text: $text)
                }
            }
            .font(.dmSans(15))
            .foregroundStyle(Color.brandNavy)
            .tint(Color.brandNavy)
            .textContentType(contentType)
            .autocorrectionDisabled(true)

            Rectangle()
                .fill(Color.line)
                .frame(height: 1)
        }
    }
}

#Preview {
    @Previewable @State var email = ""
    @Previewable @State var password = ""
    return VStack(spacing: 28) {
        UnderlineField(placeholder: "Email",
                       text: $email,
                       keyboard: .emailAddress,
                       contentType: .emailAddress)
        UnderlineField(placeholder: "Password",
                       text: $password,
                       kind: .secure,
                       contentType: .password)
    }
    .padding(32)
    .background(Color.brandCream)
}
