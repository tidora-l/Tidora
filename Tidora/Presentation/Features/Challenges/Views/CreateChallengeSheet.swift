import SwiftUI

struct CreateChallengeSheet: View {
    @Bindable var viewModel: ChallengesViewModel
    var onCreated: (FishingChallenge) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var showSpeciesCatalog = false
    @State private var showNameError = false
    @FocusState private var nameFocused: Bool
    private let nameFieldID = "create-challenge-name"

    private let nameErrorColor = Color(red: 0.86, green: 0.24, blue: 0.24)

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    hero

                    section(number: "01", title: "Basics", subtitle: "Name the matchup and how opponents find it.") {
                        nameField
                            .id(nameFieldID)

                        VStack(alignment: .leading, spacing: 10) {
                            fieldLabel("How others join")
                            HStack(spacing: 10) {
                                ForEach(ChallengeJoinMode.allCases) { mode in
                                    optionCard(
                                        title: mode.title,
                                        subtitle: shortJoinSubtitle(mode),
                                        selected: viewModel.createDraft.joinMode == mode
                                    ) {
                                        viewModel.createDraft.joinMode = mode
                                    }
                                }
                            }
                            Text(viewModel.createDraft.joinMode.subtitle)
                                .font(.system(size: 12))
                                .foregroundStyle(WorkbenchTheme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    section(number: "02", title: "Schedule", subtitle: "Same fishing window for both anglers.") {
                        scheduleRow(
                            title: "Starts",
                            selection: $viewModel.createDraft.startsAt
                        )
                        thinDivider
                        scheduleRow(
                            title: "Ends",
                            selection: $viewModel.createDraft.endsAt
                        )
                        Text("Shown in your local timezone · \(durationHint)")
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .padding(.top, 4)
                    }

                    section(number: "03", title: "Scoring", subtitle: "How the winner is decided.") {
                        scoringRuleRow

                        VStack(alignment: .leading, spacing: 10) {
                            fieldLabel("Species")
                            HStack(spacing: 10) {
                                ForEach(ChallengeSpeciesScope.allCases) { scope in
                                    optionCard(
                                        title: scope.title,
                                        subtitle: nil,
                                        selected: viewModel.createDraft.speciesScope == scope
                                    ) {
                                        viewModel.createDraft.speciesScope = scope
                                        if scope == .anySpecies {
                                            viewModel.createDraft.selectedSpeciesID = nil
                                            viewModel.createDraft.isOtherSpecies = false
                                            viewModel.createDraft.customSpeciesName = ""
                                        }
                                    }
                                }
                            }

                            if viewModel.createDraft.speciesScope == .specified {
                                Button {
                                    showSpeciesCatalog = true
                                } label: {
                                    HStack(spacing: 12) {
                                        speciesPreviewBadge
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(viewModel.createDraft.selectedSpeciesDisplayName)
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(WorkbenchTheme.ink)
                                            Text(
                                                viewModel.createDraft.hasSpecifiedSpeciesSelection
                                                    ? "Tap to change"
                                                    : "Pick one species from the catalog"
                                            )
                                            .font(.system(size: 12))
                                            .foregroundStyle(WorkbenchTheme.secondary)
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(WorkbenchTheme.secondary)
                                    }
                                    .padding(12)
                                    .background(WorkbenchTheme.pageBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                if viewModel.createDraft.isOtherSpecies {
                                    labeledField("Species name") {
                                        TextField("Enter species name", text: $viewModel.createDraft.customSpeciesName)
                                            .textInputAutocapitalization(.words)
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(WorkbenchTheme.ink)
                                    }
                                }
                            }
                        }

                        toggleRow(
                            title: "Require catch photo",
                            subtitle: "Each recorded catch must include a photo.",
                            isOn: $viewModel.createDraft.requiresCatchPhoto
                        )
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    section(
                        number: "04",
                        title: "Gear rules",
                        subtitle: "Optional locks. Unlocked means each angler picks freely after starting."
                    ) {
                        toggleRow(
                            title: "Lock fishing method",
                            subtitle: "Both anglers must use this method and cannot switch mid-match.",
                            isOn: $viewModel.createDraft.locksMethod
                        )
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .onChange(of: viewModel.createDraft.locksMethod) { _, locked in
                            if !locked { viewModel.createDraft.requiredMethodName = nil }
                        }

                        if viewModel.createDraft.locksMethod {
                            methodPicker
                        }

                        toggleRow(
                            title: "Lock bait",
                            subtitle: "Both anglers must use this bait and cannot switch mid-match.",
                            isOn: $viewModel.createDraft.locksBait
                        )
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .onChange(of: viewModel.createDraft.locksBait) { _, locked in
                            if !locked { viewModel.createDraft.requiredBaitCategoryID = nil }
                        }

                        if viewModel.createDraft.locksBait {
                            baitPicker
                        }
                    }

                    Text("1v1 for now. Scores use recorded catches and publish only after both anglers submit.")
                        .font(.system(size: 12))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .padding(.horizontal, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
                }
                .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
                .navigationTitle("Create Challenge")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if viewModel.isBusy {
                            ProgressView()
                                .controlSize(.small)
                                .tint(WorkbenchTheme.deepSea)
                                .accessibilityLabel("Creating challenge")
                        } else {
                            Button("Create") {
                                submitCreate(scrollProxy: proxy)
                            }
                            .fontWeight(.semibold)
                        }
                    }
                }
                .overlay {
                    if viewModel.isBusy {
                        ZStack {
                            Color.black.opacity(0.08).ignoresSafeArea()
                            ProgressView()
                                .controlSize(.large)
                                .tint(WorkbenchTheme.deepSea)
                                .padding(22)
                                .background(WorkbenchTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
                        }
                        .allowsHitTesting(true)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Creating challenge")
                    }
                }
                .interactiveDismissDisabled(viewModel.isBusy)
                .dismissKeyboardOnOutsideTap()
                .sheet(isPresented: $showSpeciesCatalog) {
                    SpeciesCatalogPicker(
                        selectedSpeciesID: viewModel.createDraft.selectedSpeciesID,
                        isUnknownSelected: false,
                        isOtherSelected: viewModel.createDraft.isOtherSpecies,
                        showsUnknownOption: false,
                        onSelectSpecies: { species in
                            viewModel.createDraft.selectedSpeciesID = species.id
                            viewModel.createDraft.isOtherSpecies = false
                            viewModel.createDraft.customSpeciesName = ""
                            showSpeciesCatalog = false
                        },
                        onSelectUnknown: {},
                        onSelectOther: {
                            viewModel.createDraft.selectedSpeciesID = FishSpeciesCatalog.otherSpeciesID
                            viewModel.createDraft.isOtherSpecies = true
                            showSpeciesCatalog = false
                        },
                        onClose: { showSpeciesCatalog = false }
                    )
                }
            }
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CHALLENGE NAME")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.7)
                .foregroundStyle(showNameError ? nameErrorColor : WorkbenchTheme.secondary)

            TextField("Saturday Morning Challenge", text: $viewModel.createDraft.name)
                .textInputAutocapitalization(.words)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
                .focused($nameFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    showNameError
                        ? nameErrorColor.opacity(0.08)
                        : WorkbenchTheme.pageBackground
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(
                            showNameError ? nameErrorColor : Color.clear,
                            lineWidth: 1.5
                        )
                )
                .onChange(of: viewModel.createDraft.name) { _, newValue in
                    if showNameError,
                       !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        showNameError = false
                    }
                }

            if showNameError {
                Text("Please enter a challenge name")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(nameErrorColor)
            }
        }
    }

    private func submitCreate(scrollProxy: ScrollViewProxy) {
        let trimmed = viewModel.createDraft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showNameError = true
            withAnimation(.easeInOut(duration: 0.25)) {
                scrollProxy.scrollTo(nameFieldID, anchor: .center)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                nameFocused = true
            }
            return
        }
        showNameError = false
        Task {
            if let challenge = await viewModel.createChallenge() {
                onCreated(challenge)
                dismiss()
            }
        }
    }

    private var speciesPreviewBadge: some View {
        let asset = FishSpeciesCatalog.illustrationAssetName(
            speciesID: viewModel.createDraft.selectedSpeciesID,
            isUnknown: false,
            isOther: viewModel.createDraft.isOtherSpecies
        )
        return ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(WorkbenchTheme.surface)
                .frame(width: 40, height: 40)
            if let asset {
                SpeciesIllustrationView(assetName: asset, size: 30)
            } else {
                Image(systemName: "fish")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
            }
        }
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 14) {
            Image("vs-vs")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Set the rules once")
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                Text("Invite one opponent, fish the same window, then compare recorded catches.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [WorkbenchTheme.deepSea, Color(red: 0.08, green: 0.22, blue: 0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var methodPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Required method")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(FishingMethodOption.allCases) { method in
                    Button {
                        viewModel.createDraft.requiredMethodName = method.rawValue
                    } label: {
                        HStack(spacing: 8) {
                            FishingMethodIcon(method: method, size: 22)
                            Text(method.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(
                            viewModel.createDraft.requiredMethodName == method.rawValue
                                ? WorkbenchTheme.mint.opacity(0.22)
                                : WorkbenchTheme.pageBackground
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    viewModel.createDraft.requiredMethodName == method.rawValue
                                        ? WorkbenchTheme.mint
                                        : WorkbenchTheme.hairline,
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var baitPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Required bait")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(BaitCategory.allCases) { category in
                    Button {
                        viewModel.createDraft.requiredBaitCategoryID = category.rawValue
                    } label: {
                        HStack(spacing: 8) {
                            BaitCategoryIcon(category: category, size: 18, color: WorkbenchTheme.deepSea)
                            Text(category.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(
                            viewModel.createDraft.requiredBaitCategoryID == category.rawValue
                                ? WorkbenchTheme.mint.opacity(0.22)
                                : WorkbenchTheme.pageBackground
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    viewModel.createDraft.requiredBaitCategoryID == category.rawValue
                                        ? WorkbenchTheme.mint
                                        : WorkbenchTheme.hairline,
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var scoringRuleRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.deepSea)
                .frame(width: 36, height: 36)
                .background(WorkbenchTheme.mint.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("Win by")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text(ChallengeWinRule.mostCatches.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
            }
            Spacer(minLength: 0)
            Text("V1")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(WorkbenchTheme.deepSea)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(WorkbenchTheme.mint.opacity(0.2))
                .clipShape(Capsule())
        }
        .padding(12)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var durationHint: String {
        let seconds = viewModel.createDraft.endsAt.timeIntervalSince(viewModel.createDraft.startsAt)
        guard seconds > 0 else { return "End must be after start" }
        let hours = Int((seconds / 3600).rounded())
        if hours < 24 {
            return "\(max(1, hours))h window"
        }
        let days = hours / 24
        return "\(days)d window"
    }

    private var thinDivider: some View {
        Rectangle()
            .fill(WorkbenchTheme.hairline)
            .frame(height: 1)
    }

    private func section(
        number: String,
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(number)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(WorkbenchTheme.deepSea)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                content()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WorkbenchTheme.hairline.opacity(0.8), lineWidth: 1)
        )
    }

    private func labeledField<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel(title)
            content()
                .padding(.horizontal, 12)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.7)
            .foregroundStyle(WorkbenchTheme.secondary)
    }

    private func scheduleRow(title: String, selection: Binding<Date>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
            Spacer(minLength: 8)
            DatePicker("", selection: selection)
                .labelsHidden()
                .datePickerStyle(.compact)
        }
        .padding(.vertical, 4)
    }

    private func optionCard(
        title: String,
        subtitle: String?,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? WorkbenchTheme.deepSea : WorkbenchTheme.ink)
                    .multilineTextAlignment(.leading)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(selected ? WorkbenchTheme.mint.opacity(0.18) : WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        selected ? WorkbenchTheme.deepSea.opacity(0.35) : WorkbenchTheme.hairline,
                        lineWidth: selected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
        }
        .tint(WorkbenchTheme.deepSea)
        .padding(.vertical, 10)
    }

    private func shortJoinSubtitle(_ mode: ChallengeJoinMode) -> String {
        switch mode {
        case .inviteOnly: return "Code to enter"
        case .openApplications: return "Anyone can find"
        }
    }
}
