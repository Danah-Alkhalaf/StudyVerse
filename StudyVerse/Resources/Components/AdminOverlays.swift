import Observation
import SwiftUI
import UIKit

// The pop-ups from the Figma "Overlay" frames: toast, confirm dialog, menu and bottom sheets.
// They show on top of the whole admin app (even the navbar) with a light indigo
// background behind them. Tapping that background closes them, like in the Figma prototype.

// MARK: - Overlay center

@MainActor
@Observable
final class AdminOverlayCenter {
    struct Confirmation {
        let title: String
        let message: String
        let actionTitle: String
        let action: @MainActor () -> Void
    }

    struct Menu {
        let options: [String]
        let selected: String?
        let onSelect: @MainActor (String) -> Void
    }

    struct Sheet {
        let title: String
        let content: AnyView
    }

    enum Overlay {
        case confirm(Confirmation)
        case menu(Menu)
        case sheet(Sheet)
    }

    private(set) var current: Overlay?
    private(set) var toastMessage: String?
    private var toastID = 0

    // shows a small message at the top for 2 seconds
    func toast(_ message: String) {
        toastID += 1
        let id = toastID
        withAnimation(.easeInOut(duration: 0.2)) { toastMessage = message }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, self.toastID == id else { return }
            withAnimation(.easeInOut(duration: 0.2)) { self.toastMessage = nil }
        }
    }

    // confirm dialog with Cancel and an action button
    func confirm(title: String, message: String, actionTitle: String, action: @escaping @MainActor () -> Void) {
        present(.confirm(Confirmation(title: title, message: message, actionTitle: actionTitle, action: action)))
    }

    // small menu with options (for example Change role)
    func menu(options: [String], selected: String?, onSelect: @escaping @MainActor (String) -> Void) {
        present(.menu(Menu(options: options, selected: selected, onSelect: onSelect)))
    }

    // white sheet from the bottom with a title and a close button
    func sheet<Content: View>(title: String, @ViewBuilder content: () -> Content) {
        present(.sheet(Sheet(title: title, content: AnyView(content()))))
    }

    func dismiss() {
        withAnimation(.easeInOut(duration: 0.2)) { current = nil }
    }

    private func present(_ overlay: Overlay) {
        withAnimation(.easeInOut(duration: 0.2)) { current = overlay }
    }
}

// MARK: - Host (added once at the root of the admin app, in AdminTabView)

struct AdminOverlayHost: ViewModifier {
    let center: AdminOverlayCenter

    func body(content: Content) -> some View {
        content
            .overlay {
                ZStack {
                    if let overlay = center.current {
                        scrim(for: overlay)
                        overlayView(for: overlay)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: center.current == nil)
            }
            .overlay(alignment: .top) {
                if let message = center.toastMessage {
                    AdminToastView(message: message)
                        .padding(.top, 9)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
    }

    @ViewBuilder
    private func scrim(for overlay: AdminOverlayCenter.Overlay) -> some View {
        let tint: Color = {
            if case .menu = overlay { return Color.black.opacity(0.001) }
            return AdminTheme.indigo.opacity(0.18)
        }()
        tint
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { center.dismiss() }
            .accessibilityLabel("Close")
            .accessibilityAddTraits(.isButton)
            .transition(.opacity)
    }

    @ViewBuilder
    private func overlayView(for overlay: AdminOverlayCenter.Overlay) -> some View {
        switch overlay {
        case .confirm(let confirmation):
            AdminConfirmDialog(confirmation: confirmation, center: center)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
        case .menu(let menu):
            AdminMenuView(menu: menu, center: center)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
        case .sheet(let sheet):
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                AdminSheetPanel(title: sheet.title, center: center) {
                    sheet.content
                }
            }
            .transition(.move(edge: .bottom))
        }
    }
}

extension View {
    func adminOverlayHost(_ center: AdminOverlayCenter) -> some View {
        modifier(AdminOverlayHost(center: center))
    }
}

// MARK: - Toast (Overlay/Toast)

struct AdminToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(AdminFont.subheadlineSemibold)
            .foregroundStyle(AdminTheme.onPrimary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(AdminTheme.indigo, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
            .adminFloatingShadow()
            .padding(.horizontal, 40)
            .accessibilityAddTraits(.updatesFrequently)
            .onAppear {
                UIAccessibility.post(notification: .announcement, argument: message)
            }
    }
}

// MARK: - Confirm dialog (Overlay/Confirm Dialog, 310 wide)

private struct AdminConfirmDialog: View {
    let confirmation: AdminOverlayCenter.Confirmation
    let center: AdminOverlayCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(confirmation.title)
                    .font(AdminFont.headline)
                    .foregroundStyle(AdminTheme.text)
                Text(confirmation.message)
                    .font(AdminFont.subheadline)
                    .foregroundStyle(AdminTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                Button("Cancel") { center.dismiss() }
                    .buttonStyle(.admin)
                Button(confirmation.actionTitle) {
                    center.dismiss()
                    confirmation.action()
                }
                .buttonStyle(.adminProminent)
            }
        }
        .padding(20)
        .frame(width: 310)
        .background(AdminTheme.white, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                .strokeBorder(AdminTheme.divider, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { center.dismiss() }
    }
}

// MARK: - Menu (Overlay / Menu / Change role, 162 wide)

private struct AdminMenuView: View {
    let menu: AdminOverlayCenter.Menu
    let center: AdminOverlayCenter

    var body: some View {
        VStack(spacing: 0) {
            ForEach(menu.options, id: \.self) { option in
                Button {
                    center.dismiss()
                    menu.onSelect(option)
                } label: {
                    HStack {
                        Text(option)
                            .font(AdminFont.subheadlineSemibold)
                            .foregroundStyle(AdminTheme.text)
                        Spacer()
                        if option == menu.selected {
                            Image(systemName: "checkmark")
                                .font(AdminFont.footnoteSemibold)
                                .foregroundStyle(AdminTheme.text)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background {
                        if option == menu.selected {
                            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(AdminTheme.aqua)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == menu.selected ? .isSelected : [])
            }
        }
        .padding(6)
        .frame(width: 162)
        .background(AdminTheme.white, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                .strokeBorder(AdminTheme.divider, lineWidth: 1)
        }
        .adminFloatingShadow()
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { center.dismiss() }
    }
}

// MARK: - Bottom sheet (Overlay / Sheet / …)

private struct AdminSheetPanel<Content: View>: View {
    let title: String
    let center: AdminOverlayCenter
    let content: Content

    init(title: String, center: AdminOverlayCenter, @ViewBuilder content: () -> Content) {
        self.title = title
        self.center = center
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(title)
                    .font(AdminFont.title2)
                    .foregroundStyle(AdminTheme.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    center.dismiss()
                } label: {
                    AdminIcon(AdminIcons.close)
                        .frame(width: 32, height: 32)
                        .background(AdminTheme.aqua, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            .frame(minHeight: 32)
            content
        }
        .padding(.horizontal, AdminTheme.screenPadding)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: AdminTheme.maxContentWidth)
        .frame(maxWidth: .infinity)
        .background(AdminTheme.white.ignoresSafeArea(.container, edges: .bottom))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { center.dismiss() }
    }
}

// MARK: - Sheet building blocks

// one-line text field (name, email, assign to...)
struct AdminTextField: View {
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .sentences
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(AdminTheme.secondaryText))
            .font(AdminFont.subheadline)
            .foregroundStyle(AdminTheme.text)
            .tint(AdminTheme.indigo)
            .keyboardType(keyboard)
            .textInputAutocapitalization(capitalization)
            .autocorrectionDisabled(keyboard == .emailAddress)
            .focused($isFocused)
            .accessibilityLabel(placeholder)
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
    }
}

// bigger text box for longer messages
struct AdminTextArea: View {
    let placeholder: String
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(AdminTheme.secondaryText), axis: .vertical)
            .font(AdminFont.subheadline)
            .foregroundStyle(AdminTheme.text)
            .tint(AdminTheme.indigo)
            .lineLimit(4...8)
            .focused($isFocused)
            .accessibilityLabel(placeholder)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 120, alignment: .topLeading)
            .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                        .strokeBorder(AdminTheme.indigo, lineWidth: 2)
                }
            }
            .onAppear { isFocused = true }
    }
}

// Cancel + main button at the bottom of a sheet
struct AdminSheetButtons: View {
    let primaryTitle: String
    var isEnabled = true
    let primary: () -> Void
    @Environment(AdminOverlayCenter.self) private var overlays

    var body: some View {
        HStack(spacing: 8) {
            Button("Cancel") { overlays.dismiss() }
                .buttonStyle(.admin)
            Button(primaryTitle, action: primary)
                .buttonStyle(.adminProminent)
                .disabled(!isEnabled)
        }
    }
}

// sheet with a text box, used for Reply, Add note and Request info
struct AdminComposeSheet: View {
    let placeholder: String
    let sendTitle: String
    var recipient: String? = nil
    let onSend: (String) -> Void

    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var text = ""

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let recipient {
                Text("To: \(recipient)")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
            }
            AdminTextArea(placeholder: placeholder, text: $text)
            AdminSheetButtons(primaryTitle: sendTitle, isEnabled: !trimmed.isEmpty) {
                let message = trimmed
                overlays.dismiss()
                onSend(message)
            }
        }
    }
}

// sheet that only shows content and has a Close button (for example tutor documents)
struct AdminInfoSheet<Content: View>: View {
    let content: Content
    @Environment(AdminOverlayCenter.self) private var overlays

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            content
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
            Button("Close") { overlays.dismiss() }
                .buttonStyle(.adminProminent)
        }
    }
}
