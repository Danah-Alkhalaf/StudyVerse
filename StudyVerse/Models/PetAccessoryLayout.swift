//
//  PetAccessoryLayout.swift
//  StudyVerse
//
//  Branch: Dark-Mode
//  Owner: Maira Zaman
//
//  Where each neck item and hat sits on each pet. Every pet image is the same
//  square canvas, so positions are fractions of the canvas size (0...1).
//  Neck items: (x, y) is the top-centre of the item. Hats: (x, y) is the
//  bottom-centre, sitting on top of the head. width is the item width.
//

import CoreGraphics

enum PetAccessoryLayout {
    struct Anchor { let x: CGFloat; let y: CGFloat; let width: CGFloat }
    struct Item { let widthScale: CGFloat; let sink: CGFloat; let aspect: CGFloat }

    /// Per pet type id: neck anchor and hat anchor.
    static let anchors: [String: (neck: Anchor, hat: Anchor)] = [
        "cat": (neck: Anchor(x: 0.500, y: 0.720, width: 0.350), hat: Anchor(x: 0.500, y: 0.408, width: 0.250)),
        "dog": (neck: Anchor(x: 0.500, y: 0.720, width: 0.317), hat: Anchor(x: 0.500, y: 0.375, width: 0.250)),
        "bunny": (neck: Anchor(x: 0.517, y: 0.733, width: 0.317), hat: Anchor(x: 0.517, y: 0.442, width: 0.183)),
        "hamster": (neck: Anchor(x: 0.500, y: 0.708, width: 0.283), hat: Anchor(x: 0.500, y: 0.417, width: 0.250)),
        "snowy": (neck: Anchor(x: 0.497, y: 0.775, width: 0.333), hat: Anchor(x: 0.497, y: 0.417, width: 0.200)),
        "fox": (neck: Anchor(x: 0.500, y: 0.758, width: 0.333), hat: Anchor(x: 0.500, y: 0.408, width: 0.233)),
        "brownbear": (neck: Anchor(x: 0.500, y: 0.758, width: 0.350), hat: Anchor(x: 0.500, y: 0.425, width: 0.250)),
        "raccoon": (neck: Anchor(x: 0.500, y: 0.733, width: 0.350), hat: Anchor(x: 0.500, y: 0.400, width: 0.233)),
        "blackbear": (neck: Anchor(x: 0.500, y: 0.783, width: 0.317), hat: Anchor(x: 0.500, y: 0.417, width: 0.250)),
        "polarbear": (neck: Anchor(x: 0.500, y: 0.758, width: 0.333), hat: Anchor(x: 0.500, y: 0.442, width: 0.250)),
        "panda": (neck: Anchor(x: 0.500, y: 0.767, width: 0.333), hat: Anchor(x: 0.500, y: 0.437, width: 0.233)),
        "fennec": (neck: Anchor(x: 0.500, y: 0.810, width: 0.317), hat: Anchor(x: 0.500, y: 0.430, width: 0.217)),
    ]

    /// Per item id: size relative to the anchor width, how far it sinks into the
    /// pet (fraction of its height) and its height / width ratio.
    static let items: [String: Item] = [
        "bowtie": Item(widthScale: 0.75, sink: 0.35, aspect: 0.451),
        "bandana": Item(widthScale: 1.00, sink: 0.10, aspect: 0.684),
        "scarf": Item(widthScale: 1.05, sink: 0.10, aspect: 0.687),
        "bell": Item(widthScale: 1.00, sink: 0.10, aspect: 0.505),
        "party": Item(widthScale: 0.80, sink: 0.08, aspect: 1.408),
        "crown": Item(widthScale: 1.00, sink: 0.12, aspect: 0.656),
        "beanie": Item(widthScale: 1.25, sink: 0.32, aspect: 0.749),
        "flowers": Item(widthScale: 1.45, sink: 0.45, aspect: 0.282),
    ]
}
