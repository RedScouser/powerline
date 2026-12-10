import SwiftUI

/// Прапор України: синій над жовтим, з легким «тканинним» відблиском і тонкою обводкою.
struct UkrainianFlag: View {
    var width: CGFloat = 24

    var body: some View {
        VStack(spacing: 0) {
            Color(hex: 0x0057B7)
            Color(hex: 0xFFD700)
        }
        .overlay {
            // Ледь помітні складки, щоб прапор не виглядав пласким прямокутником.
            LinearGradient(stops: [.init(color: .white.opacity(0.22), location: 0),
                                   .init(color: .clear, location: 0.35),
                                   .init(color: .black.opacity(0.10), location: 0.65),
                                   .init(color: .white.opacity(0.10), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .frame(width: width, height: width * 2 / 3)
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(.black.opacity(0.12), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.15), radius: 1, y: 0.5)
    }
}
