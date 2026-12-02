import SwiftUI

// Shared UI parts for the admin screens (Home, Users, Tutor Approval, Support Tickets).
// Sizes and colours follow the components in our Figma file and use AdminTheme / AdminFont.

// MARK: - Figma vector icons

// one step of a Figma vector path
enum AdminIconCommand: Sendable {
    case move(CGFloat, CGFloat)
    case line(CGFloat, CGFloat)
    case quad(CGFloat, CGFloat, CGFloat, CGFloat)
    case curve(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case close
}

struct AdminIconPath: Sendable {
    let evenOdd: Bool
    let commands: [AdminIconCommand]
}

// an icon with its original Figma size
struct AdminIconData: Sendable {
    let width: CGFloat
    let height: CGFloat
    let paths: [AdminIconPath]
}

// draws a Figma icon and keeps its proportions
struct AdminIcon: View {
    let data: AdminIconData
    var color: Color = AdminTheme.text

    init(_ data: AdminIconData, color: Color = AdminTheme.text) {
        self.data = data
        self.color = color
    }

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / data.width, size.height / data.height)
            let offsetX = (size.width - data.width * scale) / 2
            let offsetY = (size.height - data.height * scale) / 2
            for iconPath in data.paths {
                var path = Path()
                func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    CGPoint(x: offsetX + x * scale, y: offsetY + y * scale)
                }
                for command in iconPath.commands {
                    switch command {
                    case let .move(x, y):
                        path.move(to: point(x, y))
                    case let .line(x, y):
                        path.addLine(to: point(x, y))
                    case let .quad(cx, cy, x, y):
                        path.addQuadCurve(to: point(x, y), control: point(cx, cy))
                    case let .curve(c1x, c1y, c2x, c2y, x, y):
                        path.addCurve(to: point(x, y), control1: point(c1x, c1y), control2: point(c2x, c2y))
                    case .close:
                        path.closeSubpath()
                    }
                }
                context.fill(path, with: .color(color), style: FillStyle(eoFill: iconPath.evenOdd))
            }
        }
        .frame(width: data.width, height: data.height)
        .accessibilityHidden(true)
    }
}

enum AdminIcons {
    // these shapes are copied from the Figma vectors (navbar icons, arrows, document, close)
    static let home = AdminIconData(width: 28, height: 28, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(2.784, 12.365), .curve(2.323, 12.76, 2.269, 13.455, 2.665, 13.916), .curve(3.06, 14.377, 3.755, 14.431, 4.216, 14.035), .line(3.5, 13.2), .line(2.784, 12.365), .close, .move(14, 4.2), .line(14.716, 3.365), .curve(14.304, 3.012, 13.696, 3.012, 13.284, 3.365), .line(14, 4.2), .close, .move(23.784, 14.035), .curve(24.245, 14.431, 24.94, 14.377, 25.335, 13.916), .curve(25.731, 13.455, 25.677, 12.76, 25.216, 12.365), .line(24.5, 13.2), .line(23.784, 14.035), .close, .move(3.5, 13.2), .line(4.216, 14.035), .line(14.716, 5.035), .line(14, 4.2), .line(13.284, 3.365), .line(2.784, 12.365), .line(3.5, 13.2), .close, .move(14, 4.2), .line(13.284, 5.035), .line(23.784, 14.035), .line(24.5, 13.2), .line(25.216, 12.365), .line(14.716, 3.365), .line(14, 4.2), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(7.6, 11.5), .curve(7.6, 10.892, 7.108, 10.4, 6.5, 10.4), .curve(5.892, 10.4, 5.4, 10.892, 5.4, 11.5), .line(6.5, 11.5), .line(7.6, 11.5), .close, .move(6.5, 23.5), .line(5.4, 23.5), .curve(5.4, 24.108, 5.892, 24.6, 6.5, 24.6), .line(6.5, 23.5), .close, .move(21.5, 23.5), .line(21.5, 24.6), .curve(22.108, 24.6, 22.6, 24.108, 22.6, 23.5), .line(21.5, 23.5), .close, .move(22.6, 11.5), .curve(22.6, 10.892, 22.108, 10.4, 21.5, 10.4), .curve(20.892, 10.4, 20.4, 10.892, 20.4, 11.5), .line(21.5, 11.5), .line(22.6, 11.5), .close, .move(6.5, 11.5), .line(5.4, 11.5), .line(5.4, 23.5), .line(6.5, 23.5), .line(7.6, 23.5), .line(7.6, 11.5), .line(6.5, 11.5), .close, .move(6.5, 23.5), .line(6.5, 24.6), .line(21.5, 24.6), .line(21.5, 23.5), .line(21.5, 22.4), .line(6.5, 22.4), .line(6.5, 23.5), .close, .move(21.5, 23.5), .line(22.6, 23.5), .line(22.6, 11.5), .line(21.5, 11.5), .line(20.4, 11.5), .line(20.4, 23.5), .line(21.5, 23.5), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(10.5, 23.5), .curve(10.5, 24.108, 10.992, 24.6, 11.6, 24.6), .curve(12.208, 24.6, 12.7, 24.108, 12.7, 23.5), .line(11.6, 23.5), .line(10.5, 23.5), .close, .move(11.6, 17.3), .line(11.6, 16.2), .curve(10.992, 16.2, 10.5, 16.692, 10.5, 17.3), .line(11.6, 17.3), .close, .move(16.4, 17.3), .line(17.5, 17.3), .curve(17.5, 16.692, 17.008, 16.2, 16.4, 16.2), .line(16.4, 17.3), .close, .move(15.3, 23.5), .curve(15.3, 24.108, 15.792, 24.6, 16.4, 24.6), .curve(17.008, 24.6, 17.5, 24.108, 17.5, 23.5), .line(16.4, 23.5), .line(15.3, 23.5), .close, .move(11.6, 23.5), .line(12.7, 23.5), .line(12.7, 17.3), .line(11.6, 17.3), .line(10.5, 17.3), .line(10.5, 23.5), .line(11.6, 23.5), .close, .move(11.6, 17.3), .line(11.6, 18.4), .line(16.4, 18.4), .line(16.4, 17.3), .line(16.4, 16.2), .line(11.6, 16.2), .line(11.6, 17.3), .close, .move(16.4, 17.3), .line(15.3, 17.3), .line(15.3, 23.5), .line(16.4, 23.5), .line(17.5, 23.5), .line(17.5, 17.3), .line(16.4, 17.3), .close]),
    ])
    static let users = AdminIconData(width: 28, height: 28, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(8, 3.5), .line(8, 4.6), .line(20, 4.6), .line(20, 3.5), .line(20, 2.4), .line(8, 2.4), .line(8, 3.5), .close, .move(20, 3.5), .line(20, 4.6), .curve(21.878, 4.6, 23.4, 6.122, 23.4, 8), .line(24.5, 8), .line(25.6, 8), .curve(25.6, 4.907, 23.093, 2.4, 20, 2.4), .line(20, 3.5), .close, .move(24.5, 8), .line(23.4, 8), .line(23.4, 20), .line(24.5, 20), .line(25.6, 20), .line(25.6, 8), .line(24.5, 8), .close, .move(24.5, 20), .line(23.4, 20), .curve(23.4, 21.878, 21.878, 23.4, 20, 23.4), .line(20, 24.5), .line(20, 25.6), .curve(23.093, 25.6, 25.6, 23.093, 25.6, 20), .line(24.5, 20), .close, .move(20, 24.5), .line(20, 23.4), .line(8, 23.4), .line(8, 24.5), .line(8, 25.6), .line(20, 25.6), .line(20, 24.5), .close, .move(8, 24.5), .line(8, 23.4), .curve(6.122, 23.4, 4.6, 21.878, 4.6, 20), .line(3.5, 20), .line(2.4, 20), .curve(2.4, 23.093, 4.907, 25.6, 8, 25.6), .line(8, 24.5), .close, .move(3.5, 20), .line(4.6, 20), .line(4.6, 8), .line(3.5, 8), .line(2.4, 8), .line(2.4, 20), .line(3.5, 20), .close, .move(3.5, 8), .line(4.6, 8), .curve(4.6, 6.122, 6.122, 4.6, 8, 4.6), .line(8, 3.5), .line(8, 2.4), .curve(4.907, 2.4, 2.4, 4.907, 2.4, 8), .line(3.5, 8), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(14, 14.5), .curve(15.767, 14.5, 17.2, 13.067, 17.2, 11.3), .curve(17.2, 9.533, 15.767, 8.1, 14, 8.1), .curve(12.233, 8.1, 10.8, 9.533, 10.8, 11.3), .curve(10.8, 13.067, 12.233, 14.5, 14, 14.5), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(8, 20.5), .curve(8.6, 17.3, 11, 16.1, 14, 16.1), .curve(17, 16.1, 19.4, 17.3, 20, 20.5), .line(8, 20.5), .close]),
    ])
    static let support = AdminIconData(width: 28, height: 28, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(4.4, 16), .curve(4.4, 16.608, 4.892, 17.1, 5.5, 17.1), .curve(6.108, 17.1, 6.6, 16.608, 6.6, 16), .line(5.5, 16), .line(4.4, 16), .close, .move(5.5, 13.5), .line(4.4, 13.5), .line(5.5, 13.5), .close, .move(14, 5), .line(14, 3.9), .line(14, 5), .close, .move(21.4, 16), .curve(21.4, 16.608, 21.892, 17.1, 22.5, 17.1), .curve(23.108, 17.1, 23.6, 16.608, 23.6, 16), .line(22.5, 16), .line(21.4, 16), .close, .move(5.5, 16), .line(6.6, 16), .line(6.6, 13.5), .line(5.5, 13.5), .line(4.4, 13.5), .line(4.4, 16), .line(5.5, 16), .close, .move(5.5, 13.5), .line(6.6, 13.5), .curve(6.6, 11.537, 7.38, 9.655, 8.767, 8.267), .line(7.99, 7.49), .line(7.212, 6.712), .curve(5.411, 8.512, 4.4, 10.954, 4.4, 13.5), .line(5.5, 13.5), .close, .move(7.99, 7.49), .line(8.767, 8.267), .curve(10.155, 6.88, 12.037, 6.1, 14, 6.1), .line(14, 5), .line(14, 3.9), .curve(11.454, 3.9, 9.012, 4.911, 7.212, 6.712), .line(7.99, 7.49), .close, .move(14, 5), .line(14, 6.1), .curve(15.963, 6.1, 17.845, 6.88, 19.233, 8.267), .line(20.01, 7.49), .line(20.788, 6.712), .curve(18.988, 4.911, 16.546, 3.9, 14, 3.9), .line(14, 5), .close, .move(20.01, 7.49), .line(19.233, 8.267), .curve(20.62, 9.655, 21.4, 11.537, 21.4, 13.5), .line(22.5, 13.5), .line(23.6, 13.5), .curve(23.6, 10.954, 22.589, 8.512, 20.788, 6.712), .line(20.01, 7.49), .close, .move(22.5, 13.5), .line(21.4, 13.5), .line(21.4, 16), .line(22.5, 16), .line(23.6, 16), .line(23.6, 13.5), .line(22.5, 13.5), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(5.9, 14.2), .line(5.7, 14.2), .curve(4.485, 14.2, 3.5, 15.185, 3.5, 16.4), .line(3.5, 19.2), .curve(3.5, 20.415, 4.485, 21.4, 5.7, 21.4), .line(5.9, 21.4), .curve(7.115, 21.4, 8.1, 20.415, 8.1, 19.2), .line(8.1, 16.4), .curve(8.1, 15.185, 7.115, 14.2, 5.9, 14.2), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(5.7, 14.2), .line(5.7, 15.3), .line(5.9, 15.3), .line(5.9, 14.2), .line(5.9, 13.1), .line(5.7, 13.1), .line(5.7, 14.2), .close, .move(5.9, 14.2), .line(5.9, 15.3), .curve(6.508, 15.3, 7, 15.792, 7, 16.4), .line(8.1, 16.4), .line(9.2, 16.4), .curve(9.2, 14.577, 7.723, 13.1, 5.9, 13.1), .line(5.9, 14.2), .close, .move(8.1, 16.4), .line(7, 16.4), .line(7, 19.2), .line(8.1, 19.2), .line(9.2, 19.2), .line(9.2, 16.4), .line(8.1, 16.4), .close, .move(8.1, 19.2), .line(7, 19.2), .curve(7, 19.808, 6.508, 20.3, 5.9, 20.3), .line(5.9, 21.4), .line(5.9, 22.5), .curve(7.723, 22.5, 9.2, 21.023, 9.2, 19.2), .line(8.1, 19.2), .close, .move(5.9, 21.4), .line(5.9, 20.3), .line(5.7, 20.3), .line(5.7, 21.4), .line(5.7, 22.5), .line(5.9, 22.5), .line(5.9, 21.4), .close, .move(5.7, 21.4), .line(5.7, 20.3), .curve(5.092, 20.3, 4.6, 19.808, 4.6, 19.2), .line(3.5, 19.2), .line(2.4, 19.2), .curve(2.4, 21.023, 3.877, 22.5, 5.7, 22.5), .line(5.7, 21.4), .close, .move(3.5, 19.2), .line(4.6, 19.2), .line(4.6, 16.4), .line(3.5, 16.4), .line(2.4, 16.4), .line(2.4, 19.2), .line(3.5, 19.2), .close, .move(3.5, 16.4), .line(4.6, 16.4), .curve(4.6, 15.792, 5.092, 15.3, 5.7, 15.3), .line(5.7, 14.2), .line(5.7, 13.1), .curve(3.877, 13.1, 2.4, 14.577, 2.4, 16.4), .line(3.5, 16.4), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(22.3, 14.2), .line(22.1, 14.2), .curve(20.885, 14.2, 19.9, 15.185, 19.9, 16.4), .line(19.9, 19.2), .curve(19.9, 20.415, 20.885, 21.4, 22.1, 21.4), .line(22.3, 21.4), .curve(23.515, 21.4, 24.5, 20.415, 24.5, 19.2), .line(24.5, 16.4), .curve(24.5, 15.185, 23.515, 14.2, 22.3, 14.2), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(22.1, 14.2), .line(22.1, 15.3), .line(22.3, 15.3), .line(22.3, 14.2), .line(22.3, 13.1), .line(22.1, 13.1), .line(22.1, 14.2), .close, .move(22.3, 14.2), .line(22.3, 15.3), .curve(22.908, 15.3, 23.4, 15.792, 23.4, 16.4), .line(24.5, 16.4), .line(25.6, 16.4), .curve(25.6, 14.577, 24.123, 13.1, 22.3, 13.1), .line(22.3, 14.2), .close, .move(24.5, 16.4), .line(23.4, 16.4), .line(23.4, 19.2), .line(24.5, 19.2), .line(25.6, 19.2), .line(25.6, 16.4), .line(24.5, 16.4), .close, .move(24.5, 19.2), .line(23.4, 19.2), .curve(23.4, 19.808, 22.908, 20.3, 22.3, 20.3), .line(22.3, 21.4), .line(22.3, 22.5), .curve(24.123, 22.5, 25.6, 21.023, 25.6, 19.2), .line(24.5, 19.2), .close, .move(22.3, 21.4), .line(22.3, 20.3), .line(22.1, 20.3), .line(22.1, 21.4), .line(22.1, 22.5), .line(22.3, 22.5), .line(22.3, 21.4), .close, .move(22.1, 21.4), .line(22.1, 20.3), .curve(21.492, 20.3, 21, 19.808, 21, 19.2), .line(19.9, 19.2), .line(18.8, 19.2), .curve(18.8, 21.023, 20.277, 22.5, 22.1, 22.5), .line(22.1, 21.4), .close, .move(19.9, 19.2), .line(21, 19.2), .line(21, 16.4), .line(19.9, 16.4), .line(18.8, 16.4), .line(18.8, 19.2), .line(19.9, 19.2), .close, .move(19.9, 16.4), .line(21, 16.4), .curve(21, 15.792, 21.492, 15.3, 22.1, 15.3), .line(22.1, 14.2), .line(22.1, 13.1), .curve(20.277, 13.1, 18.8, 14.577, 18.8, 16.4), .line(19.9, 16.4), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(23.3, 21.4), .curve(23.3, 20.792, 22.808, 20.3, 22.2, 20.3), .curve(21.592, 20.3, 21.1, 20.792, 21.1, 21.4), .line(22.2, 21.4), .line(23.3, 21.4), .close, .move(15.8, 23.9), .curve(15.192, 23.9, 14.7, 24.392, 14.7, 25), .curve(14.7, 25.608, 15.192, 26.1, 15.8, 26.1), .line(15.8, 25), .line(15.8, 23.9), .close, .move(22.2, 21.4), .line(21.1, 21.4), .line(21.1, 21.8), .line(22.2, 21.8), .line(23.3, 21.8), .line(23.3, 21.4), .line(22.2, 21.4), .close, .move(22.2, 21.8), .line(21.1, 21.8), .curve(21.1, 22.864, 20.149, 23.9, 18.2, 23.9), .line(18.2, 25), .line(18.2, 26.1), .curve(20.851, 26.1, 23.3, 24.536, 23.3, 21.8), .line(22.2, 21.8), .close, .move(18.2, 25), .line(18.2, 23.9), .line(15.8, 23.9), .line(15.8, 25), .line(15.8, 26.1), .line(18.2, 26.1), .line(18.2, 25), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(14.6, 26.4), .curve(15.373, 26.4, 16, 25.773, 16, 25), .curve(16, 24.227, 15.373, 23.6, 14.6, 23.6), .curve(13.827, 23.6, 13.2, 24.227, 13.2, 25), .curve(13.2, 25.773, 13.827, 26.4, 14.6, 26.4), .close]),
    ])
    static let reports = AdminIconData(width: 28, height: 28, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(13.388, 12.162), .curve(15.482, 12.162, 17.179, 10.269, 17.179, 7.933), .curve(17.179, 5.598, 15.482, 3.704, 13.388, 3.704), .curve(11.293, 3.704, 9.596, 5.598, 9.596, 7.933), .curve(9.596, 10.269, 11.293, 12.162, 13.388, 12.162), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(4.025, 23.771), .curve(3.714, 23.771, 3.558, 23.625, 3.558, 23.333), .curve(3.558, 17.792, 8.312, 13.475, 13.387, 13.475), .curve(15.312, 13.475, 17.208, 14.146, 18.667, 15.546), .curve(17.872, 15.874, 17.186, 16.419, 16.686, 17.119), .curve(16.187, 17.819, 15.895, 18.645, 15.843, 19.503), .curve(15.791, 20.361, 15.982, 21.217, 16.394, 21.971), .curve(16.805, 22.726, 17.421, 23.35, 18.171, 23.771), .line(4.025, 23.771), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(24.471, 19.775), .line(23.946, 19.775), .curve(23.946, 21.724, 22.366, 23.304, 20.417, 23.304), .line(20.417, 23.829), .line(20.417, 24.354), .curve(22.946, 24.354, 24.996, 22.304, 24.996, 19.775), .line(24.471, 19.775), .close, .move(20.417, 23.829), .line(20.417, 23.304), .curve(18.468, 23.304, 16.887, 21.724, 16.887, 19.775), .line(16.362, 19.775), .line(15.837, 19.775), .curve(15.837, 22.304, 17.888, 24.354, 20.417, 24.354), .line(20.417, 23.829), .close, .move(16.362, 19.775), .line(16.887, 19.775), .curve(16.887, 17.826, 18.468, 16.246, 20.417, 16.246), .line(20.417, 15.721), .line(20.417, 15.196), .curve(17.888, 15.196, 15.837, 17.246, 15.837, 19.775), .line(16.362, 19.775), .close, .move(20.417, 15.721), .line(20.417, 16.246), .curve(22.366, 16.246, 23.946, 17.826, 23.946, 19.775), .line(24.471, 19.775), .line(24.996, 19.775), .curve(24.996, 17.246, 22.946, 15.196, 20.417, 15.196), .line(20.417, 15.721), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(20.913, 17.179), .curve(20.913, 16.905, 20.691, 16.683, 20.417, 16.683), .curve(20.143, 16.683, 19.921, 16.905, 19.921, 17.179), .line(19.921, 20.154), .curve(19.921, 20.428, 20.143, 20.65, 20.417, 20.65), .curve(20.691, 20.65, 20.913, 20.428, 20.913, 20.154), .line(20.913, 17.179), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(20.913, 21.7), .curve(20.913, 21.426, 20.691, 21.204, 20.417, 21.204), .curve(20.143, 21.204, 19.921, 21.426, 19.921, 21.7), .line(19.921, 22.342), .curve(19.921, 22.616, 20.143, 22.837, 20.417, 22.837), .curve(20.691, 22.837, 20.913, 22.616, 20.913, 22.342), .line(20.913, 21.7), .close]),
    ])
    static let more = AdminIconData(width: 28, height: 28, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(7, 7.5), .line(7, 8.6), .line(21, 8.6), .line(21, 7.5), .line(21, 6.4), .line(7, 6.4), .line(7, 7.5), .close, .move(21, 7.5), .line(21, 8.6), .curve(22.878, 8.6, 24.4, 10.122, 24.4, 12), .line(25.5, 12), .line(26.6, 12), .curve(26.6, 8.907, 24.093, 6.4, 21, 6.4), .line(21, 7.5), .close, .move(25.5, 12), .line(24.4, 12), .line(24.4, 16), .line(25.5, 16), .line(26.6, 16), .line(26.6, 12), .line(25.5, 12), .close, .move(25.5, 16), .line(24.4, 16), .curve(24.4, 17.878, 22.878, 19.4, 21, 19.4), .line(21, 20.5), .line(21, 21.6), .curve(24.093, 21.6, 26.6, 19.093, 26.6, 16), .line(25.5, 16), .close, .move(21, 20.5), .line(21, 19.4), .line(7, 19.4), .line(7, 20.5), .line(7, 21.6), .line(21, 21.6), .line(21, 20.5), .close, .move(7, 20.5), .line(7, 19.4), .curve(5.122, 19.4, 3.6, 17.878, 3.6, 16), .line(2.5, 16), .line(1.4, 16), .curve(1.4, 19.093, 3.907, 21.6, 7, 21.6), .line(7, 20.5), .close, .move(2.5, 16), .line(3.6, 16), .line(3.6, 12), .line(2.5, 12), .line(1.4, 12), .line(1.4, 16), .line(2.5, 16), .close, .move(2.5, 12), .line(3.6, 12), .curve(3.6, 10.122, 5.122, 8.6, 7, 8.6), .line(7, 7.5), .line(7, 6.4), .curve(3.907, 6.4, 1.4, 8.907, 1.4, 12), .line(2.5, 12), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(8.5, 15.6), .curve(9.384, 15.6, 10.1, 14.884, 10.1, 14), .curve(10.1, 13.116, 9.384, 12.4, 8.5, 12.4), .curve(7.616, 12.4, 6.9, 13.116, 6.9, 14), .curve(6.9, 14.884, 7.616, 15.6, 8.5, 15.6), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(14, 15.6), .curve(14.884, 15.6, 15.6, 14.884, 15.6, 14), .curve(15.6, 13.116, 14.884, 12.4, 14, 12.4), .curve(13.116, 12.4, 12.4, 13.116, 12.4, 14), .curve(12.4, 14.884, 13.116, 15.6, 14, 15.6), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(19.5, 15.6), .curve(20.384, 15.6, 21.1, 14.884, 21.1, 14), .curve(21.1, 13.116, 20.384, 12.4, 19.5, 12.4), .curve(18.616, 12.4, 17.9, 13.116, 17.9, 14), .curve(17.9, 14.884, 18.616, 15.6, 19.5, 15.6), .close]),
    ])
    static let back = AdminIconData(width: 9, height: 16, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(8.687, 2.009), .curve(9.133, 1.519, 9.098, 0.76, 8.609, 0.313), .curve(8.119, -0.133, 7.36, -0.098, 6.913, 0.391), .line(7.8, 1.2), .line(8.687, 2.009), .close, .move(1.6, 8), .line(0.713, 7.191), .curve(0.296, 7.65, 0.296, 8.35, 0.713, 8.809), .line(1.6, 8), .close, .move(6.913, 15.609), .curve(7.36, 16.098, 8.119, 16.133, 8.609, 15.687), .curve(9.098, 15.24, 9.133, 14.481, 8.687, 13.991), .line(7.8, 14.8), .line(6.913, 15.609), .close, .move(7.8, 1.2), .line(6.913, 0.391), .line(0.713, 7.191), .line(1.6, 8), .line(2.487, 8.809), .line(8.687, 2.009), .line(7.8, 1.2), .close, .move(1.6, 8), .line(0.713, 8.809), .line(6.913, 15.609), .line(7.8, 14.8), .line(8.687, 13.991), .line(2.487, 7.191), .line(1.6, 8), .close]),
    ])
    static let chevronRight = AdminIconData(width: 8, height: 14, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(1.919, 0.505), .curve(1.536, 0.108, 0.903, 0.097, 0.505, 0.481), .curve(0.108, 0.864, 0.097, 1.497, 0.481, 1.895), .line(1.2, 1.2), .line(1.919, 0.505), .close, .move(6.8, 7), .line(7.519, 7.695), .curve(7.894, 7.307, 7.894, 6.693, 7.519, 6.305), .line(6.8, 7), .close, .move(0.481, 12.105), .curve(0.097, 12.503, 0.108, 13.136, 0.505, 13.519), .curve(0.903, 13.903, 1.536, 13.892, 1.919, 13.495), .line(1.2, 12.8), .line(0.481, 12.105), .close, .move(1.2, 1.2), .line(0.481, 1.895), .line(6.081, 7.695), .line(6.8, 7), .line(7.519, 6.305), .line(1.919, 0.505), .line(1.2, 1.2), .close, .move(6.8, 7), .line(6.081, 6.305), .line(0.481, 12.105), .line(1.2, 12.8), .line(1.919, 13.495), .line(7.519, 7.695), .line(6.8, 7), .close]),
    ])
    static let chevronDown = AdminIconData(width: 14, height: 8, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(1.895, 0.481), .curve(1.497, 0.097, 0.864, 0.108, 0.481, 0.505), .curve(0.097, 0.903, 0.108, 1.536, 0.505, 1.919), .line(1.2, 1.2), .line(1.895, 0.481), .close, .move(7, 6.8), .line(6.305, 7.519), .curve(6.693, 7.894, 7.307, 7.894, 7.695, 7.519), .line(7, 6.8), .close, .move(13.495, 1.919), .curve(13.892, 1.536, 13.903, 0.903, 13.519, 0.505), .curve(13.136, 0.108, 12.503, 0.097, 12.105, 0.481), .line(12.8, 1.2), .line(13.495, 1.919), .close, .move(1.2, 1.2), .line(0.505, 1.919), .line(6.305, 7.519), .line(7, 6.8), .line(7.695, 6.081), .line(1.895, 0.481), .line(1.2, 1.2), .close, .move(7, 6.8), .line(7.695, 7.519), .line(13.495, 1.919), .line(12.8, 1.2), .line(12.105, 0.481), .line(6.305, 6.081), .line(7, 6.8), .close]),
    ])
    static let document = AdminIconData(width: 14, height: 16, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(2.6, 1.2), .line(2.6, 0.4), .line(2.6, 1.2), .close, .move(8.2, 1.2), .line(8.766, 0.634), .curve(8.616, 0.484, 8.412, 0.4, 8.2, 0.4), .line(8.2, 1.2), .close, .move(12, 5), .line(12.8, 5), .curve(12.8, 4.788, 12.716, 4.584, 12.566, 4.434), .line(12, 5), .close, .move(12, 13.6), .line(12.8, 13.6), .line(12, 13.6), .close, .move(2.6, 14.8), .line(2.6, 15.6), .line(2.6, 14.8), .close, .move(1.4, 13.6), .line(0.6, 13.6), .line(1.4, 13.6), .close, .move(2.6, 1.2), .line(2.6, 2), .line(8.2, 2), .line(8.2, 1.2), .line(8.2, 0.4), .line(2.6, 0.4), .line(2.6, 1.2), .close, .move(8.2, 1.2), .line(7.634, 1.766), .line(11.434, 5.566), .line(12, 5), .line(12.566, 4.434), .line(8.766, 0.634), .line(8.2, 1.2), .close, .move(12, 5), .line(11.2, 5), .line(11.2, 13.6), .line(12, 13.6), .line(12.8, 13.6), .line(12.8, 5), .line(12, 5), .close, .move(12, 13.6), .line(11.2, 13.6), .curve(11.2, 13.706, 11.158, 13.808, 11.083, 13.883), .line(11.649, 14.449), .line(12.214, 15.014), .curve(12.589, 14.639, 12.8, 14.13, 12.8, 13.6), .line(12, 13.6), .close, .move(11.649, 14.449), .line(11.083, 13.883), .curve(11.008, 13.958, 10.906, 14, 10.8, 14), .line(10.8, 14.8), .line(10.8, 15.6), .curve(11.33, 15.6, 11.839, 15.389, 12.214, 15.014), .line(11.649, 14.449), .close, .move(10.8, 14.8), .line(10.8, 14), .line(2.6, 14), .line(2.6, 14.8), .line(2.6, 15.6), .line(10.8, 15.6), .line(10.8, 14.8), .close, .move(2.6, 14.8), .line(2.6, 14), .curve(2.494, 14, 2.392, 13.958, 2.317, 13.883), .line(1.751, 14.449), .line(1.186, 15.014), .curve(1.561, 15.389, 2.07, 15.6, 2.6, 15.6), .line(2.6, 14.8), .close, .move(1.751, 14.449), .line(2.317, 13.883), .curve(2.242, 13.808, 2.2, 13.706, 2.2, 13.6), .line(1.4, 13.6), .line(0.6, 13.6), .curve(0.6, 14.13, 0.811, 14.639, 1.186, 15.014), .line(1.751, 14.449), .close, .move(1.4, 13.6), .line(2.2, 13.6), .line(2.2, 2.4), .line(1.4, 2.4), .line(0.6, 2.4), .line(0.6, 13.6), .line(1.4, 13.6), .close, .move(1.4, 2.4), .line(2.2, 2.4), .curve(2.2, 2.294, 2.242, 2.192, 2.317, 2.117), .line(1.751, 1.551), .line(1.186, 0.986), .curve(0.811, 1.361, 0.6, 1.87, 0.6, 2.4), .line(1.4, 2.4), .close, .move(1.751, 1.551), .line(2.317, 2.117), .curve(2.392, 2.042, 2.494, 2, 2.6, 2), .line(2.6, 1.2), .line(2.6, 0.4), .curve(2.07, 0.4, 1.561, 0.611, 1.186, 0.986), .line(1.751, 1.551), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(9, 1.2), .curve(9, 0.758, 8.642, 0.4, 8.2, 0.4), .curve(7.758, 0.4, 7.4, 0.758, 7.4, 1.2), .line(8.2, 1.2), .line(9, 1.2), .close, .move(8.2, 5), .line(7.4, 5), .curve(7.4, 5.442, 7.758, 5.8, 8.2, 5.8), .line(8.2, 5), .close, .move(12, 5.8), .curve(12.442, 5.8, 12.8, 5.442, 12.8, 5), .curve(12.8, 4.558, 12.442, 4.2, 12, 4.2), .line(12, 5), .line(12, 5.8), .close, .move(8.2, 1.2), .line(7.4, 1.2), .line(7.4, 5), .line(8.2, 5), .line(9, 5), .line(9, 1.2), .line(8.2, 1.2), .close, .move(8.2, 5), .line(8.2, 5.8), .line(12, 5.8), .line(12, 5), .line(12, 4.2), .line(8.2, 4.2), .line(8.2, 5), .close]),
        AdminIconPath(evenOdd: false, commands: [.move(4.4, 7.8), .curve(3.958, 7.8, 3.6, 8.158, 3.6, 8.6), .curve(3.6, 9.042, 3.958, 9.4, 4.4, 9.4), .line(4.4, 8.6), .line(4.4, 7.8), .close, .move(9.6, 9.4), .curve(10.042, 9.4, 10.4, 9.042, 10.4, 8.6), .curve(10.4, 8.158, 10.042, 7.8, 9.6, 7.8), .line(9.6, 8.6), .line(9.6, 9.4), .close, .move(4.4, 10.8), .curve(3.958, 10.8, 3.6, 11.158, 3.6, 11.6), .curve(3.6, 12.042, 3.958, 12.4, 4.4, 12.4), .line(4.4, 11.6), .line(4.4, 10.8), .close, .move(9.6, 12.4), .curve(10.042, 12.4, 10.4, 12.042, 10.4, 11.6), .curve(10.4, 11.158, 10.042, 10.8, 9.6, 10.8), .line(9.6, 11.6), .line(9.6, 12.4), .close, .move(4.4, 8.6), .line(4.4, 9.4), .line(9.6, 9.4), .line(9.6, 8.6), .line(9.6, 7.8), .line(4.4, 7.8), .line(4.4, 8.6), .close, .move(4.4, 11.6), .line(4.4, 12.4), .line(9.6, 12.4), .line(9.6, 11.6), .line(9.6, 10.8), .line(4.4, 10.8), .line(4.4, 11.6), .close]),
    ])
    static let close = AdminIconData(width: 14, height: 14, paths: [
        AdminIconPath(evenOdd: false, commands: [.move(2.707, 1.293), .curve(2.317, 0.902, 1.683, 0.902, 1.293, 1.293), .curve(0.902, 1.683, 0.902, 2.317, 1.293, 2.707), .line(2, 2), .line(2.707, 1.293), .close, .move(11.293, 12.707), .curve(11.683, 13.098, 12.317, 13.098, 12.707, 12.707), .curve(13.098, 12.317, 13.098, 11.683, 12.707, 11.293), .line(12, 12), .line(11.293, 12.707), .close, .move(12.707, 2.707), .curve(13.098, 2.317, 13.098, 1.683, 12.707, 1.293), .curve(12.317, 0.902, 11.683, 0.902, 11.293, 1.293), .line(12, 2), .line(12.707, 2.707), .close, .move(1.293, 11.293), .curve(0.902, 11.683, 0.902, 12.317, 1.293, 12.707), .curve(1.683, 13.098, 2.317, 13.098, 2.707, 12.707), .line(2, 12), .line(1.293, 11.293), .close, .move(2, 2), .line(1.293, 2.707), .line(11.293, 12.707), .line(12, 12), .line(12.707, 11.293), .line(2.707, 1.293), .line(2, 2), .close, .move(12, 2), .line(11.293, 1.293), .line(1.293, 11.293), .line(2, 12), .line(2.707, 12.707), .line(12.707, 2.707), .line(12, 2), .close]),
    ])
}

// MARK: - Screen header ("<  Title")

// back arrow + screen title, used at the top of every admin screen
// on a pushed screen the arrow goes back, on a tab's first screen it goes to Home
struct AdminScreenHeader: View {
    let title: String
    var showsBack = true

    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(AdminNavigator.self) private var navigator: AdminNavigator?

    var body: some View {
        HStack(spacing: 0) {
            if showsBack {
                Button {
                    if isPresented {
                        dismiss()
                    } else {
                        navigator?.select(.home)
                    }
                } label: {
                    AdminIcon(AdminIcons.back)
                        .frame(width: 30, height: 44, alignment: .leading)
                        .padding(.leading, 7)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            }
            Text(title)
                .font(AdminFont.title2)
                .foregroundStyle(AdminTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .padding(.top, 8)
    }
}

// MARK: - Context tag ("Sample data · 1,248 users")

struct AdminContextTag: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(AdminFont.caption)
            .foregroundStyle(AdminTheme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
            .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous))
    }
}

// MARK: - Chips (role / status labels)

struct AdminChip: View {
    enum Style: Hashable {
        // blue chip (role)
        case soft
        // indigo chip with white text (status)
        case filled
        // yellow chip (pending)
        case warning
    }

    let text: String
    var style: Style = .soft

    init(_ text: String, style: Style = .soft) {
        self.text = text
        self.style = style
    }

    var body: some View {
        Text(text)
            .font(AdminFont.caption)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
            .foregroundStyle(style == .filled ? AdminTheme.onPrimary : AdminTheme.text)
            .background(background, in: RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous))
    }

    private var background: Color {
        switch style {
        case .soft: AdminTheme.blue
        case .filled: AdminTheme.indigo
        case .warning: AdminTheme.yellow
        }
    }
}

struct AdminChipItem: Hashable {
    let text: String
    var style: AdminChip.Style = .soft
}

// MARK: - Selectable filter chip (Filter Chip: State=On / State=Off)

struct AdminFilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AdminFont.footnoteSemibold)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .frame(minHeight: 20)
                .foregroundStyle(isSelected ? AdminTheme.onPrimary : AdminTheme.text)
                .background(
                    isSelected ? AdminTheme.indigo : AdminTheme.blue,
                    in: RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous)
                )
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Small action button inside an expanded card ("Edit profile", "Reply")

struct AdminActionChip: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AdminFont.caption)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .padding(.vertical, 3)
                .foregroundStyle(AdminTheme.text)
                .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: AdminTheme.actionRadius, style: .continuous))
                .opacity(isEnabled ? 1 : 0.45)
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Segmented tabs (358 x 40, white pill for the selected tab)

struct AdminSegmented<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    init(_ options: [Option], selection: Binding<Option>, title: @escaping (Option) -> String) {
        self.options = options
        self._selection = selection
        self.title = title
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                segment(for: option)
            }
        }
        .padding(3)
        .frame(height: AdminTheme.controlHeight)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
    }

    private func segment(for option: Option) -> some View {
        let isSelected = option == selection
        return Button {
            withAnimation(.snappy(duration: 0.25)) { selection = option }
        } label: {
            Text(title(option))
                .font(isSelected ? AdminFont.subheadlineBold : AdminFont.subheadline)
                .foregroundStyle(isSelected ? AdminTheme.text : AdminTheme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: AdminTheme.segmentRadius, style: .continuous)
                            .fill(AdminTheme.selectedSegment)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Statistic tile ("1,248  Total users")

struct AdminStatCard: View {
    enum Tint { case normal, warning }

    let value: String
    let label: String
    var tint: Tint = .normal
    var isSelected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(AdminFont.title2)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(AdminFont.footnote)
                .foregroundStyle(AdminTheme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(AdminTheme.text)
        .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
        .padding(.horizontal, 14)
        .background(
            tint == .warning ? AdminTheme.yellow : AdminTheme.aqua,
            in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                    .strokeBorder(AdminTheme.indigo, lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Avatar (44 x 44 blue circle with initials)

struct AdminAvatar: View {
    let name: String
    var size: CGFloat = AdminTheme.avatarSize

    var body: some View {
        Text(name.adminInitials)
            .font(AdminFont.subheadlineSemibold)
            .foregroundStyle(AdminTheme.text)
            .frame(width: size, height: size)
            .background(AdminTheme.blue, in: Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Card section with a heading (Aqua, radius 20)

struct AdminSection<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                Text(title)
                    .font(AdminFont.headline)
                    .foregroundStyle(AdminTheme.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 2)
            }
            content
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
    }
}

// thin line between rows
struct AdminDivider: View {
    var body: some View {
        Rectangle()
            .fill(AdminTheme.divider)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - List row (326 x 38: label, optional badge, chevron)

struct AdminRowLabel: View {
    let title: String
    var badge: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(AdminFont.body)
                .foregroundStyle(AdminTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if let badge {
                Text(badge)
                    .font(AdminFont.footnoteSemibold)
                    .foregroundStyle(AdminTheme.onPrimary)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .background(AdminTheme.indigo, in: RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous))
            }
            AdminIcon(AdminIcons.chevronRight)
        }
        .frame(minHeight: 38)
        .contentShape(Rectangle())
    }
}

// row that opens another admin screen
struct AdminNavRow: View {
    let title: String
    var badge: String? = nil
    let route: AdminRoute

    var body: some View {
        NavigationLink(value: route) {
            AdminRowLabel(title: title, badge: badge)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - "Label ........ Value" row

struct AdminLabeledValue: View {
    let label: String
    let value: String

    init(_ label: String, value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(AdminFont.subheadline)
                .foregroundStyle(AdminTheme.secondaryText)
            Spacer(minLength: 8)
            Text(value)
                .font(AdminFont.subheadlineBold)
                .foregroundStyle(AdminTheme.text)
                .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 22)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Search field (Aqua, 40 pt, Indigo border while typing)

struct AdminSearchField<Trailing: View>: View {
    @Binding var text: String
    let prompt: String
    let trailing: Trailing
    @FocusState private var isFocused: Bool

    init(text: Binding<String>, prompt: String, @ViewBuilder trailing: () -> Trailing) {
        self._text = text
        self.prompt = prompt
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 8) {
            TextField(
                "",
                text: $text,
                prompt: Text(prompt).foregroundStyle(AdminTheme.secondaryText)
            )
            .font(AdminFont.subheadline)
            .foregroundStyle(AdminTheme.text)
            .tint(AdminTheme.indigo)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .focused($isFocused)
            .accessibilityLabel(prompt)
            trailing
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: AdminTheme.controlHeight)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                    .strokeBorder(AdminTheme.indigo, lineWidth: 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
    }
}

extension AdminSearchField where Trailing == EmptyView {
    init(text: Binding<String>, prompt: String) {
        self.init(text: text, prompt: prompt) { EmptyView() }
    }
}

// "Filters" button inside the search field
struct AdminFiltersLabel: View {
    var isActive = false

    var body: some View {
        Text(isActive ? "Filters •" : "Filters")
            .font(AdminFont.footnoteSemibold)
            .foregroundStyle(AdminTheme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: AdminTheme.smallCardRadius, style: .continuous))
    }
}

// MARK: - Record cards (User Card / Ticket Card, closed and open)

// avatar, title, subtitle and chips (Figma "User Card")
struct AdminRecordHeader: View {
    let avatarName: String
    let title: String
    let subtitle: String?
    var chips: [AdminChipItem] = []

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            AdminAvatar(name: avatarName)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(AdminFont.headline)
                    .foregroundStyle(AdminTheme.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                if !chips.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(chips, id: \.self) { chip in
                            AdminChip(chip.text, style: chip.style)
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .padding(.top, 2)
        }
        .accessibilityElement(children: .combine)
    }
}

// right side of a card: arrow at the top, date at the bottom
private struct AdminCardTrailing: View {
    let isExpanded: Bool
    let showsChevron: Bool
    let trailing: String?

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            if showsChevron {
                AdminIcon(isExpanded ? AdminIcons.chevronDown : AdminIcons.chevronRight)
                    .padding(.top, 15)
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(minHeight: 64)
    }
}

// closed card is aqua, open card is cream with an indigo border and shows the details
struct AdminExpandableCard<Detail: View>: View {
    let isExpanded: Bool
    let onToggle: () -> Void
    let avatarName: String
    let title: String
    let subtitle: String?
    let chips: [AdminChipItem]
    let trailing: String?
    let detail: Detail

    init(
        isExpanded: Bool,
        onToggle: @escaping () -> Void,
        avatarName: String,
        title: String,
        subtitle: String?,
        chips: [AdminChipItem] = [],
        trailing: String? = nil,
        @ViewBuilder detail: () -> Detail
    ) {
        self.isExpanded = isExpanded
        self.onToggle = onToggle
        self.avatarName = avatarName
        self.title = title
        self.subtitle = subtitle
        self.chips = chips
        self.trailing = trailing
        self.detail = detail()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { onToggle() }
            } label: {
                HStack(alignment: .top, spacing: 8) {
                    AdminRecordHeader(avatarName: avatarName, title: title, subtitle: subtitle, chips: chips)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    AdminCardTrailing(isExpanded: isExpanded, showsChevron: true, trailing: trailing)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded ? "Hides details" : "Shows details")

            if isExpanded {
                AdminDivider()
                    .padding(.horizontal, 5)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                detail
                    .padding(.horizontal, 5)
                    .padding(.bottom, 2)
                    .transition(.opacity)
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, isExpanded ? 11 : 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isExpanded ? AdminTheme.cream : AdminTheme.aqua,
            in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
        )
        .overlay {
            if isExpanded {
                RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                    .strokeBorder(AdminTheme.indigo, lineWidth: 1.5)
            }
        }
    }
}

// row of small buttons inside an open card
struct AdminCardActions<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                content
            }
            .padding(.vertical, 6)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

// MARK: - Buttons (40 pt, radius 20)

struct AdminButtonStyle: ButtonStyle {
    var prominent = false
    var font: Font = AdminFont.headline

    func makeBody(configuration: Configuration) -> some View {
        AdminButtonBody(configuration: configuration, prominent: prominent, font: font)
    }
}

private struct AdminButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool
    let font: Font
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(font)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: AdminTheme.controlHeight)
            .foregroundStyle(prominent ? AdminTheme.onPrimary : AdminTheme.text)
            .background(
                prominent ? AdminTheme.indigo : AdminTheme.aqua,
                in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == AdminButtonStyle {
    static var admin: AdminButtonStyle { AdminButtonStyle() }
    static var adminProminent: AdminButtonStyle { AdminButtonStyle(prominent: true) }
}

// white bar at the bottom with the main buttons of a screen (Figma Action Bar)
// the list fades out softly above it
struct AdminActionBar<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 8) {
            content
        }
        .padding(.horizontal, AdminTheme.screenPadding)
        .padding(.top, 9)
        .padding(.bottom, 13)
        .frame(maxWidth: AdminTheme.maxContentWidth)
        .frame(maxWidth: .infinity)
        .background(AdminTheme.white)
        .overlay(alignment: .top) { AdminDivider() }
        .background(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: AdminTheme.white.opacity(0), location: 0),
                    .init(color: AdminTheme.white.opacity(0.25), location: 0.5),
                    .init(color: AdminTheme.white, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 52)
            .offset(y: -52)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Empty state

struct AdminEmptyState: View {
    let title: String
    let message: String
    var systemImage = "tray"

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(AdminTheme.secondaryText)
            Text(title)
                .font(AdminFont.headline)
                .foregroundStyle(AdminTheme.text)
            Text(message)
                .font(AdminFont.footnote)
                .foregroundStyle(AdminTheme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Flow layout (chips that wrap onto new lines)

// Puts views in a row and moves them to a new line when there's no more space.
// Used in the user form and support tickets (Figma: 7 pt between chips, 9 pt between lines).
struct AdminFlowLayout: Layout {
    var spacing: CGFloat = 7
    var lineSpacing: CGFloat = 9

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let lines = arrange(subviews: subviews, maxWidth: maxWidth)
        let height = lines.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(lines.count - 1, 0))
        let width = lines.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lines = arrange(subviews: subviews, maxWidth: bounds.width)
        var y = bounds.minY
        for line in lines {
            var x = bounds.minX
            for index in line.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (line.height - size.height) / 2),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct Line {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    // works out which views go on which line
    private func arrange(subviews: Subviews, maxWidth: CGFloat) -> [Line] {
        var lines: [Line] = []
        var current = Line()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let neededWidth = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if neededWidth > maxWidth, !current.indices.isEmpty {
                lines.append(current)
                current = Line()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty {
            lines.append(current)
        }
        return lines
    }
}
