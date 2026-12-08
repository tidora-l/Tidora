import SwiftUI
import UIKit

struct AuthView: View {
    @Bindable var viewModel: AuthViewModel
    @FocusState private var focusedField: Field?
    @State private var showCustomerService = false
    @State private var fieldShakeOffset: CGFloat = 0

    private enum Field {
        case email, password, confirmPassword
    }

    private let fieldErrorColor = Color.red

    var body: some View {
        ZStack {
            backgroundLayer

            VStack(spacing: 22) {
                brandHeader
                formCard
                modeSwitch
            }
            .padding(.horizontal, 20)
            .padding(.top, 36)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .overlay(alignment: .topTrailing) {
            customerServiceButton
        }
        .animation(modeAnimation, value: viewModel.isRegisterMode)
        .dismissKeyboardOnOutsideTap()
        .onAppear {
            KeyboardPrewarmer.warmIfNeeded()
        }
        .onChange(of: viewModel.email) { oldValue, newValue in
            guard oldValue != newValue else { return }
            viewModel.clearAuthFeedback()
        }
        .onChange(of: viewModel.password) { oldValue, newValue in
            guard oldValue != newValue else { return }
            viewModel.clearAuthFeedback()
        }
        .onChange(of: viewModel.confirmPassword) { oldValue, newValue in
            guard oldValue != newValue else { return }
            viewModel.clearAuthFeedback()
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            guard message != nil else { return }
            playFieldShake()
        }
        .sheet(isPresented: $showCustomerService) {
            CustomerServiceChatView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
    }

    private var customerServiceButton: some View {
        Button {
            focusedField = nil
            showCustomerService = true
        } label: {
            Image("cs_customer_service")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(WorkbenchTheme.deepSea)
                .frame(width: 42, height: 42)
                .background(WorkbenchTheme.surface.opacity(0.92))
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(WorkbenchTheme.hairline, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .padding(.trailing, 18)
        .padding(.top, 12)
        .accessibilityLabel("Customer service")
    }

    private var modeAnimation: Animation {
        .spring(response: 0.38, dampingFraction: 0.86)
    }

    private var backgroundLayer: some View {
        ZStack {
            WorkbenchTheme.pageBackground.ignoresSafeArea()
            LinearGradient(
                colors: [
                    WorkbenchTheme.mint.opacity(0.18),
                    WorkbenchTheme.pageBackground.opacity(0.2),
                    WorkbenchTheme.pageBackground
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
    }

    private var brandHeader: some View {
        VStack(spacing: 14) {
            Image("AppLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 78, height: 78)
                .clipShape(Circle())
                .overlay(Circle().stroke(WorkbenchTheme.mint.opacity(0.55), lineWidth: 1))

            VStack(spacing: 6) {
                Text("TIDORA")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(WorkbenchTheme.secondary)

                Text(viewModel.isRegisterMode ? "Create your account" : "Welcome back")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    .id(viewModel.isRegisterMode ? "title.register" : "title.login")

                Text(
                    viewModel.isRegisterMode
                        ? "Register to keep your spots and trips synced securely."
                        : "Log in to continue your fishing journal and cloud sync."
                )
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
                .contentTransition(.opacity)
                .id(viewModel.isRegisterMode ? "subtitle.register" : "subtitle.login")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            fieldRow(
                title: "Email",
                systemImage: "envelope.fill",
                text: $viewModel.email,
                field: .email,
                isSecure: false,
                keyboard: .emailAddress,
                isHighlighted: viewModel.highlightedFields.contains(.email)
            )

            passwordField(
                title: "Password",
                text: $viewModel.password,
                field: .password,
                isVisible: $viewModel.isPasswordVisible,
                isHighlighted: viewModel.highlightedFields.contains(.password)
            )

            if viewModel.isRegisterMode {
                passwordField(
                    title: "Confirm password",
                    text: $viewModel.confirmPassword,
                    field: .confirmPassword,
                    isVisible: $viewModel.isConfirmPasswordVisible,
                    isHighlighted: viewModel.highlightedFields.contains(.confirmPassword)
                )
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .top).combined(with: .opacity),
                        removal: .move(edge: .top).combined(with: .opacity)
                    )
                )
            }

            ZStack(alignment: .topLeading) {
                if viewModel.isRegisterMode {
                    consentRow
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    legalNotice
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let error = viewModel.errorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(fieldErrorColor)
                    Text(error)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(fieldErrorColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.opacity)
            }

            Button {
                focusedField = nil
                viewModel.submit()
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isBusy {
                        ProgressView()
                            .controlSize(.small)
                            .tint(WorkbenchTheme.ink)
                    } else {
                        Image(systemName: viewModel.isRegisterMode ? "person.badge.plus" : "arrow.right.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .contentTransition(.symbolEffect(.replace))
                    }
                    Text(primaryButtonTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .contentTransition(.opacity)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(canSubmit ? WorkbenchTheme.mint : WorkbenchTheme.mint.opacity(0.45))
                .foregroundStyle(WorkbenchTheme.ink)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit || viewModel.isBusy)
        }
        .padding(20)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
    }

    private var modeSwitch: some View {
        Button {
            focusedField = nil
            withAnimation(modeAnimation) {
                viewModel.toggleMode()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: viewModel.isRegisterMode ? "arrow.left" : "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                Text(
                    viewModel.isRegisterMode
                        ? "Already have an account? Log in"
                        : "New here? Create an account"
                )
                .font(.system(size: 14, weight: .semibold))
                .contentTransition(.opacity)
                .id(viewModel.isRegisterMode ? "switch.register" : "switch.login")
            }
            .foregroundStyle(WorkbenchTheme.deepSea)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isBusy)
        .padding(.top, 2)
    }

    private func passwordField(
        title: String,
        text: Binding<String>,
        field: Field,
        isVisible: Binding<Bool>,
        isHighlighted: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(isHighlighted ? fieldErrorColor : WorkbenchTheme.secondary)

            HStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isHighlighted ? fieldErrorColor : WorkbenchTheme.deepSea)
                    .frame(width: 18)

                Group {
                    if isVisible.wrappedValue {
                        TextField(title, text: text)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } else {
                        SecureField(title, text: text)
                    }
                }
                .focused($focusedField, equals: field)
                .font(.system(size: 15))
                .foregroundStyle(WorkbenchTheme.ink)

                Button {
                    isVisible.wrappedValue.toggle()
                } label: {
                    Image(systemName: isVisible.wrappedValue ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isHighlighted ? fieldErrorColor.opacity(0.85) : WorkbenchTheme.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isVisible.wrappedValue ? "Hide password" : "Show password")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(isHighlighted ? fieldErrorColor.opacity(0.08) : WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isHighlighted ? fieldErrorColor : .clear, lineWidth: 1.5)
            )
            .offset(x: isHighlighted ? fieldShakeOffset : 0)
            .animation(.easeInOut(duration: 0.18), value: isHighlighted)
        }
    }

    private var legalNotice: some View {
        legalLinksLine(prefix: "By continuing, you agree to our ")
            .padding(.top, 2)
    }

    private var consentRow: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                viewModel.agreedToTerms.toggle()
                if viewModel.agreedToTerms {
                    viewModel.clearAuthFeedback()
                }
            } label: {
                Image(systemName: viewModel.agreedToTerms ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(
                        viewModel.agreedToTerms ? WorkbenchTheme.deepSea : WorkbenchTheme.secondary
                    )
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Agree to Terms of Service and Privacy Policy")

            legalLinksLine(prefix: "I agree to the ")
                .padding(.top, 2)
        }
        .padding(.top, 2)
    }

    private func legalLinksLine(prefix: String) -> some View {
        Text(legalAttributedString(prefix: prefix))
            .font(.system(size: 12))
            .foregroundStyle(WorkbenchTheme.secondary)
            .tint(WorkbenchTheme.deepSea)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.openURL, OpenURLAction { url in
                UIApplication.shared.open(url)
                return .handled
            })
    }

    private func legalAttributedString(prefix: String) -> AttributedString {
        var text = AttributedString(prefix)
        text.foregroundColor = UIColor(WorkbenchTheme.secondary)

        var terms = AttributedString("Terms of Service")
        terms.link = viewModel.termsURL
        terms.underlineStyle = .single
        terms.foregroundColor = UIColor(WorkbenchTheme.deepSea)

        var connector = AttributedString(" and ")
        connector.foregroundColor = UIColor(WorkbenchTheme.secondary)

        var privacy = AttributedString("Privacy Policy")
        privacy.link = viewModel.privacyURL
        privacy.underlineStyle = .single
        privacy.foregroundColor = UIColor(WorkbenchTheme.deepSea)

        var period = AttributedString(".")
        period.foregroundColor = UIColor(WorkbenchTheme.secondary)

        text.append(terms)
        text.append(connector)
        text.append(privacy)
        text.append(period)
        return text
    }

    private var primaryButtonTitle: String {
        if viewModel.isSyncing {
            return "Syncing…"
        }
        return viewModel.isRegisterMode ? "Create Account" : "Log In"
    }

    private var canSubmit: Bool {
        if viewModel.isRegisterMode {
            return viewModel.agreedToTerms
        }
        return true
    }

    private func fieldRow(
        title: String,
        systemImage: String,
        text: Binding<String>,
        field: Field,
        isSecure: Bool,
        keyboard: UIKeyboardType = .default,
        isHighlighted: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(isHighlighted ? fieldErrorColor : WorkbenchTheme.secondary)

            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isHighlighted ? fieldErrorColor : WorkbenchTheme.deepSea)
                    .frame(width: 18)

                Group {
                    if isSecure {
                        SecureField(title, text: text)
                    } else {
                        TextField(title, text: text)
                            .keyboardType(keyboard)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .focused($focusedField, equals: field)
                .font(.system(size: 15))
                .foregroundStyle(WorkbenchTheme.ink)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(isHighlighted ? fieldErrorColor.opacity(0.08) : WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isHighlighted ? fieldErrorColor : .clear, lineWidth: 1.5)
            )
            .offset(x: isHighlighted ? fieldShakeOffset : 0)
            .animation(.easeInOut(duration: 0.18), value: isHighlighted)
        }
    }

    private func playFieldShake() {
        fieldShakeOffset = 0
        withAnimation(.linear(duration: 0.05)) { fieldShakeOffset = -8 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.linear(duration: 0.05)) { fieldShakeOffset = 8 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
            withAnimation(.linear(duration: 0.05)) { fieldShakeOffset = -5 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.linear(duration: 0.05)) { fieldShakeOffset = 5 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
            withAnimation(.easeOut(duration: 0.08)) { fieldShakeOffset = 0 }
        }
    }
}
