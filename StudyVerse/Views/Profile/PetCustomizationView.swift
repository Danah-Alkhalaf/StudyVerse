//
//  PetCustomizationView.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Pet screen (Profile -> My Pet). Live preview of the pet, a name field,
//  tabs for Pet / Color / Collar / Hat, and Save. Paid options that the user
//  doesn't own show a lock and their price; tapping one opens the buy sheet.
//

import SwiftUI

struct PetCustomizationView: View {
    /// Called after a successful save, so the previous screen can update.
    var onSaved: (PetConfig) -> Void = { _ in }
    /// Called after something is bought, with the item id.
    var onPurchased: (String) -> Void = { _ in }

    @State private var viewModel: PetCustomizationViewModel
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .largeTitle) private var previewSize: CGFloat = 190
    @ScaledMetric private var tileArtSize: CGFloat = 88

    init(user: UserModel? = nil,
         previewCoins: Int? = nil,
         onSaved: @escaping (PetConfig) -> Void = { _ in },
         onPurchased: @escaping (String) -> Void = { _ in }) {
        self.onSaved = onSaved
        self.onPurchased = onPurchased
        _viewModel = State(initialValue: PetCustomizationViewModel(user: user, previewCoins: previewCoins))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "My Pet", showsBack: true, onBack: { dismiss() }) {
                CoinBalanceChip(coins: viewModel.coins)
            }

            switch viewModel.state {
            case .loading:
                Spacer()
                ProgressView("Loading your pet…")
                    .tint(AppTheme.primary)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()

            case .failed(let message):
                Spacer()
                VStack(spacing: AppTheme.spacing) {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                    PrimaryButton(title: "Try Again") { Task { await viewModel.load() } }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()

            case .loaded:
                PetView(pet: viewModel.draft, size: previewSize)
                    .padding(.top, 4)
                // Required credit for the Freepik pet art (free license).
                Link("Pet art: Freepik.com", destination: URL(string: "https://www.freepik.com")!)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                InputField(label: "Name",
                           placeholder: "e.g. Biscuit",
                           text: $viewModel.draft.name,
                           error: viewModel.nameError,
                           capitalization: .words)
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, 8)

                tabBar
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: tileArtSize + 20), spacing: 10)],
                              spacing: 10) {
                        ForEach(viewModel.options(for: viewModel.tab), id: \.shopItemID) { option in
                            PetOptionTile(option: option,
                                          preview: viewModel.preview(with: option),
                                          artSize: tileArtSize,
                                          isSelected: viewModel.isSelected(option),
                                          isLocked: viewModel.isLocked(option)) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    viewModel.select(option)
                                }
                            }
                        }
                    }
                    .padding(AppTheme.spacing)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, 8)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)

                PrimaryButton(title: "Save", isLoading: viewModel.isSaving) {
                    Task {
                        if let saved = await viewModel.save() { onSaved(saved) }
                    }
                }
                .disabled(!viewModel.hasChanges || viewModel.nameError != nil)
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, AppTheme.spacing)
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .sheet(item: $viewModel.itemToBuy) { option in
            BuyItemSheet(name: option.name,
                         price: option.price,
                         coins: viewModel.coins,
                         isBuying: viewModel.isBuying) {
                PetView(pet: viewModel.preview(with: option), size: 96)
            } onBuy: {
                Task {
                    await viewModel.buy(option)
                    if viewModel.ownedItems.contains(option.shopItemID) { onPurchased(option.shopItemID) }
                }
            }
            .presentationDetents([.medium])
        }
    }

    private var tabBar: some View {
        HStack(spacing: 8) {
            ForEach(PetCatalog.editableKinds, id: \.self) { kind in
                let isSelected = viewModel.tab == kind
                Button(kind.title) { withAnimation { viewModel.tab = kind } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? .white : AppTheme.primary)
                    .padding(.horizontal, 16)
                    .frame(minHeight: AppTheme.minTapSize)
                    .background(isSelected ? AppTheme.primary : AppTheme.card, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, AppTheme.screenPadding)
    }
}

// MARK: - Tile

private struct PetOptionTile: View {
    let option: PetOption
    let preview: PetConfig
    let artSize: CGFloat
    let isSelected: Bool
    let isLocked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                PetView(pet: preview, size: artSize)
                    .opacity(isLocked ? 0.55 : 1)
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, AppTheme.primary)
                                .offset(x: 4, y: -4)
                        } else if isLocked {
                            Image(systemName: "lock.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(AppTheme.primary, in: Circle())
                                .offset(x: 4, y: -4)
                        }
                    }

                Text(option.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if isLocked { PriceChip(price: option.price) }
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(isSelected ? AppTheme.surface : AppTheme.surface.opacity(0.5),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? AppTheme.primary : .clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLocked ? "\(option.name), locked, \(option.price) coins" : option.name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview {
    NavigationStack {
        PetCustomizationView(user: .previewWithAvatar, previewCoins: 320)
    }
}
