//
//  PetView.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Draws a pet from a PetConfig: a round background in the chosen color with
//  the cartoon pet on top (Pet art: Freepik.com). Ears may go past the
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

            Image(type.symbol ?? "pet_cat")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pet.name), a \(type.name.lowercased())")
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
