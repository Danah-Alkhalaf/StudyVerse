//
//  PetView.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Draws a pet from a PetConfig: the pet (SF Symbol) in its color inside a
//  circle, a hat on top and a collar tag at the bottom. Used by the pet
//  editor, the Shop and public profiles.
//

import SwiftUI

struct PetView: View {
    let pet: PetConfig
    var size: CGFloat = 104

    private var type: PetOption { PetCatalog.option(.type, id: pet.type) }
    private var color: PetOption { PetCatalog.option(.color, id: pet.color) }
    private var collar: PetOption { PetCatalog.option(.collar, id: pet.collar) }
    private var hat: PetOption { PetCatalog.option(.hat, id: pet.hat) }

    var body: some View {
        ZStack {
            Circle()
                .fill(AppTheme.card)

            Image(systemName: type.symbol ?? "pawprint.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(color.color)
                .frame(width: size * 0.56, height: size * 0.56)
                .offset(y: size * 0.04)

            if let hex = collar.hex {
                Capsule()
                    .fill(Color(hex: hex))
                    .overlay { Capsule().strokeBorder(Color.white, lineWidth: max(1, size * 0.015)) }
                    .frame(width: size * 0.34, height: size * 0.09)
                    .overlay {
                        Circle()
                            .fill(AppTheme.coin)
                            .frame(width: size * 0.08, height: size * 0.08)
                            .offset(y: size * 0.06)
                    }
                    .offset(y: size * 0.30)
            }

            if let symbol = hat.symbol {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: size * 0.26, height: size * 0.26)
                    .rotationEffect(.degrees(-12))
                    .offset(x: -size * 0.08, y: -size * 0.32)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    private var accessibilityDescription: String {
        var parts = ["\(pet.name), a \(color.name.lowercased()) \(type.name.lowercased())"]
        if collar.hex != nil { parts.append("with a \(collar.name.lowercased()) collar") }
        if hat.symbol != nil { parts.append("wearing a \(hat.name.lowercased())") }
        return parts.joined(separator: " ")
    }
}

#Preview {
    HStack {
        PetView(pet: PetConfig())
        PetView(pet: PetConfig(name: "Biscuit", type: "dog", color: "brown", collar: "gold", hat: "crown"))
    }
    .padding()
    .studyverseBackground()
}
