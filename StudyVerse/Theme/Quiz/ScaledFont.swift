//
//  ScaledFont.swift
//  StudyVerse
//
//  Quiz screens use exact font sizes from the design (e.g. 21 pt questions).
//  `.scaledFont(size:)` keeps those sizes at the phone's default text size and
//  makes them grow or shrink with Settings > Display & Brightness > Text Size
//  (and Larger Text in Accessibility), like the built-in text styles do.
//

import SwiftUI

struct ScaledSystemFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo textStyle: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    /// Like `.font(.system(size:weight:design:))`, but follows the phone's text size.
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design,
                                  relativeTo: Self.textStyle(for: size)))
    }

    /// The built-in style closest to this size, so it scales at the same rate.
    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<12:  return .caption2
        case ..<13:  return .caption
        case ..<15:  return .footnote
        case ..<16:  return .subheadline
        case ..<17:  return .callout
        case ..<20:  return .body
        case ..<22:  return .title3
        case ..<28:  return .title2
        case ..<34:  return .title
        default:     return .largeTitle
        }
    }
}
