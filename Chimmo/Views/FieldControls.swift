import SwiftUI

/// Change the ink inside the control, never its hit area.
struct FieldPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var still

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(!still && configuration.isPressed ? 0.945 : 1)
            .opacity(configuration.isPressed ? 0.68 : 1)
            .animation(still ? nil : .easeOut(duration: configuration.isPressed ? 0.075 : 0.16),
                       value: configuration.isPressed)
    }
}

struct FieldPlayButton: View {
    let playing: Bool
    let title: String
    let action: () -> Void
    var stops = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let porcelain = Color(red: 0.77, green: 0.94, blue: 0.86)
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color(red: 1, green: 0.99, blue: 0.91),
                                                  porcelain, Color(red: 0.48, green: 0.77, blue: 0.73)],
                                         center: UnitPoint(x: 0.35, y: 0.23), startRadius: 4, endRadius: 44))
                    .overlay(Circle().strokeBorder(.white.opacity(0.62), lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.24), radius: 3, y: 2)
                    .shadow(color: porcelain.opacity(playing ? 0.26 : 0.12), radius: 10)
                    .frame(width: 48, height: 48)
                Image(systemName: playing ? (stops ? "stop.fill" : "pause.fill") : "play.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color(red: 0.035, green: 0.17, blue: 0.19))
                    .offset(x: playing ? 0 : 1.4)
                    .contentTransition(still ? .identity : .symbolEffect(.replace))
            }
            .compositingGroup()
            .frame(width: 56, height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(FieldPressStyle())
        .accessibilityLabel(title)
        .animation(still ? nil : .easeOut(duration: 0.18), value: playing)
    }
}

/// The caption never vanishes when a pane is selected. The bar indicates
/// the open pane and the small gold dot indicates background activity.
struct FieldShortcut: View {
    let symbol: String
    let title: String
    let width: CGFloat
    var selected = false
    var detail: String?
    var active = false
    let action: () -> Void

    var body: some View {
        let ivory = Color(red: 1, green: 0.972, blue: 0.894)
        let celadon = Color(red: 0.68, green: 0.985, blue: 0.897)
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 23, height: 20)
                    .overlay(alignment: .topTrailing) {
                        if active {
                            Circle().fill(Color(red: 1, green: 0.81, blue: 0.43))
                                .frame(width: 5, height: 5)
                                .offset(x: 4, y: -1)
                        }
                    }
                Text(detail ?? title)
                    .font(.system(size: 11, weight: selected ? .semibold : .medium))
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.76)
            }
            .foregroundStyle(selected ? celadon : ivory)
            .frame(width: width, height: 46)
            .overlay(alignment: .bottom) {
                if selected {
                    Capsule().fill(celadon).frame(width: 18, height: 1.6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FieldPressStyle())
        .accessibilityLabel(title)
        .accessibilityValue(detail ?? (active ? String(localized: "field_enabled", defaultValue: "已开启") : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(selected ? String(localized: "field_fold", defaultValue: "轻点两下关闭") : "")
    }
}
