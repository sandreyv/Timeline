import SwiftUI

enum TimelineTheme {
    static let window = Color(red: 0.948, green: 0.944, blue: 0.936)
    static let sidebar = Color(red: 0.925, green: 0.923, blue: 0.914)
    static let canvas = Color(red: 0.970, green: 0.968, blue: 0.960)
    static let inspector = Color(red: 0.938, green: 0.936, blue: 0.928)
    static let axis = Color(red: 0.210, green: 0.218, blue: 0.230)
    static let glassControl = Color.white.opacity(0.60)
    static let selection = Color.white.opacity(0.64)
    static let textPrimary = Color(red: 0.060, green: 0.062, blue: 0.068)
    static let textSecondary = Color(red: 0.410, green: 0.412, blue: 0.430)
    static let textTertiary = Color(red: 0.610, green: 0.612, blue: 0.632)
    static let hairline = Color(red: 0.700, green: 0.700, blue: 0.720)
    static let accent = Color(red: 0.235, green: 0.382, blue: 0.780)
    static let red = Color(red: 0.915, green: 0.235, blue: 0.330)
    static let green = Color(red: 0.275, green: 0.635, blue: 0.415)
    static let amber = Color(red: 0.925, green: 0.690, blue: 0.190)
    static let shadow = Color.black.opacity(0.045)

    static let surface = canvas
    static let surfaceMuted = Color(red: 0.910, green: 0.910, blue: 0.900)
    static let glass = glassControl
    static let controlGlass = glassControl
    static let selected = selection
    static let text = textPrimary
    static let muted = textSecondary
    static let faint = textTertiary
    static let divider = hairline
    static let border = hairline
}

struct TimelineCapsuleButtonStyle: ButtonStyle {
    var isSelected = false
    var tint: Color = TimelineTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? Color.white : TimelineTheme.textPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background {
                Capsule()
                    .fill(isSelected ? tint : TimelineTheme.glassControl.opacity(0.72))
                    .overlay {
                        Capsule()
                            .strokeBorder(isSelected ? Color.white.opacity(0.22) : TimelineTheme.hairline.opacity(0.30), lineWidth: 1)
                    }
            }
            .shadow(color: Color.black.opacity(isSelected ? 0.075 : 0.018), radius: isSelected ? 7 : 3, x: 0, y: isSelected ? 3 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct TimelineToolbarButtonStyle: ButtonStyle {
    var isActive = false
    var tint: Color = TimelineTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isActive ? tint : TimelineTheme.textSecondary)
            .frame(width: 28, height: 28)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isActive ? tint.opacity(0.10) : Color.white.opacity(0.36))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(isActive ? tint.opacity(0.22) : TimelineTheme.hairline.opacity(0.22), lineWidth: 1)
                    }
            }
            .opacity(configuration.isPressed ? 0.70 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

struct TimelinePaneToggleStyle: ButtonStyle {
    var isActive: Bool
    var tint: Color = TimelineTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isActive ? TimelineTheme.textPrimary : TimelineTheme.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isActive ? Color.white.opacity(0.58) : Color.clear)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isActive ? tint.opacity(0.16) : Color.clear, lineWidth: 1)
                    }
            }
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct SidebarRowStyle: ButtonStyle {
    var isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
            .foregroundStyle(isSelected ? TimelineTheme.textPrimary : TimelineTheme.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? TimelineTheme.selection : Color.clear)
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(isSelected ? TimelineTheme.hairline.opacity(0.16) : Color.clear, lineWidth: 1)
                    }
            }
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct SidebarActionButtonStyle: ButtonStyle {
    var isProminent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isProminent ? TimelineTheme.accent : TimelineTheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background {
                Capsule()
                    .fill(isProminent ? TimelineTheme.accent.opacity(0.10) : Color.white.opacity(0.42))
                    .overlay {
                        Capsule()
                            .strokeBorder(
                                isProminent ? TimelineTheme.accent.opacity(0.18) : TimelineTheme.hairline.opacity(0.18),
                                lineWidth: 1
                            )
                    }
            }
            .opacity(configuration.isPressed ? 0.70 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

extension Color {
    init(hex: String) {
        let trimmed = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: trimmed).scanHexInt64(&value)

        let red: Double
        let green: Double
        let blue: Double

        switch trimmed.count {
        case 6:
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
        default:
            red = 0.275
            green = 0.485
            blue = 0.940
        }

        self.init(red: red, green: green, blue: blue)
    }
}

extension Date {
    var shortTimelineText: String {
        Self.shortFormatter.string(from: self)
    }

    private static let shortFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return formatter
    }()
}
