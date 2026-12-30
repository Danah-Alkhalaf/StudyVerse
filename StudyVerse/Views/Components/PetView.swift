//
//  PetView.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Draws a pet from a PetConfig: a round background in the chosen color with
//  the cartoon pet on top (Pet art: Freepik.com), then its neck item and hat
//  (placed per pet type by PetAccessoryLayout). Ears and hats may go past the
//  circle, like the original art. Used by the pet editor, the Shop and
//  public profiles.
//
//  Every pet image is the same square canvas with its circle at the same
//  place (diameter 62% of the width, centre 60% down), so one layout fits all.
//

import SwiftUI

struct PetView: View {
    let pet: PetConfig
    var size: CGFloat = 104

    private var type: PetOption { PetCatalog.option(.type, id: pet.type) }
    private var background: PetOption { PetCatalog.option(.color, id: pet.color) }

    var body: some View {
        ZStack {
            Circle()
                .fill(background.hex == nil ? Color.clear : background.color)   // "None" = no circle
                .frame(width: size * 0.62, height: size * 0.62)
                .position(x: size * 0.5, y: size * 0.6)

            Image(type.symbol ?? "pet_alien")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)

            accessory(.collar)
            accessory(.hat)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// e.g. "Biscuit, a fox with a crown and a bow tie".
    private var accessibilityText: String {
        let worn = [PetOption.Kind.hat, .collar]
            .map { PetCatalog.option($0, id: pet.id(for: $0)) }
            .filter { $0.id != "none" }
            .map { "a \($0.name.lowercased())" }
        let base = "\(pet.name), a \(type.name.lowercased())"
        return worn.isEmpty ? base : "\(base) with \(worn.joined(separator: " and "))"
    }

    /// A neck item or hat, placed for this pet type (PetAccessoryLayout).
    @ViewBuilder
    private func accessory(_ kind: PetOption.Kind) -> some View {
        let option = PetCatalog.option(kind, id: pet.id(for: kind))
        if let image = option.symbol,
           let spec = PetAccessoryLayout.items[option.id],
           let anchors = PetAccessoryLayout.anchors[pet.type] {
            let anchor = kind == .hat ? anchors.hat : anchors.neck
            let w = anchor.width * spec.widthScale * size
            let h = w * spec.aspect
            let centreY = kind == .hat
                ? anchor.y * size - h / 2 + spec.sink * h      // bottom sits on the head
                : anchor.y * size - spec.sink * h + h / 2      // top sits at the neck
            let item = Image(image)
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
                .position(x: anchor.x * size, y: centreY)
            if kind == .hat {
                item
            } else {
                item.mask(NeckMask(size: size))   // cut at the circle edge, like the pet's body
            }
        }
    }
}

/// Everything above the circle's centre, plus the circle itself (same shape the
/// pet's body is clipped to).
private struct NeckMask: View {
    let size: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().frame(width: size, height: size * 0.6)
            Circle()
                .frame(width: size * 0.62, height: size * 0.62)
                .position(x: size * 0.5, y: size * 0.6)
        }
        .frame(width: size, height: size, alignment: .topLeading)
    }
}

#Preview {
    HStack {
        PetView(pet: PetConfig(), size: 160)
        PetView(pet: PetConfig(name: "Biscuit", type: "fennec", color: "pink"), size: 160)
    }
    .padding()
    .studyverseBackground()
}
