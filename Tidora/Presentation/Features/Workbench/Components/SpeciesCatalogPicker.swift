import SwiftUI

struct SpeciesCatalogPicker: View {
    let selectedSpeciesID: String?
    let isUnknownSelected: Bool
    let isOtherSelected: Bool
    var showsUnknownOption: Bool = true
    var onSelectSpecies: (FishSpecies) -> Void
    var onSelectUnknown: () -> Void
    var onSelectOther: () -> Void
    var onClose: () -> Void

    @State private var searchText = ""

    private var filteredGroups: [(group: FishHabitatGroup, species: [FishSpecies])] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return FishSpeciesCatalog.grouped().compactMap { section in
            let species = section.species.filter { item in
                query.isEmpty || item.name.lowercased().contains(query)
            }
            guard !species.isEmpty else { return nil }
            return (section.group, species)
        }
    }

    private var showsSpecialOptions: Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty { return true }
        let matchesOther = "other species".contains(query) || "other".contains(query)
        let matchesUnknown = "unknown species".contains(query) || "unknown".contains(query)
        return matchesOther || (showsUnknownOption && matchesUnknown)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        if showsSpecialOptions {
                            VStack(spacing: 8) {
                                if showsUnknownOption {
                                    unknownRow
                                }
                                otherRow
                            }
                        }

                        if filteredGroups.isEmpty && !showsSpecialOptions {
                            Text("No matching species.")
                                .font(.system(size: 14))
                                .foregroundStyle(WorkbenchTheme.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 12)
                        } else {
                            ForEach(filteredGroups, id: \.group.id) { section in
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(section.group.title.uppercased())
                                        .font(.system(size: 11, weight: .bold))
                                        .tracking(1.0)
                                        .foregroundStyle(WorkbenchTheme.secondary)

                                    VStack(spacing: 8) {
                                        ForEach(section.species) { species in
                                            speciesRow(species)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Species Catalog")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .dismissKeyboardOnOutsideTap()
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            WorkbenchIcon(icon: .search, size: 16, color: WorkbenchTheme.secondary)
            TextField("Search species", text: $searchText)
                .font(.system(size: 15))
                .foregroundStyle(WorkbenchTheme.ink)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }

    private var unknownRow: some View {
        specialRow(
            title: "Unknown Species",
            subtitle: "Use when you are unsure",
            illustrationAsset: FishSpeciesCatalog.unknownIllustrationAsset,
            selected: isUnknownSelected,
            action: onSelectUnknown
        )
    }

    private var otherRow: some View {
        specialRow(
            title: "Other Species",
            subtitle: "Not listed in the catalog",
            illustrationAsset: FishSpeciesCatalog.unknownIllustrationAsset,
            selected: isOtherSelected,
            action: onSelectOther
        )
    }

    private func specialRow(
        title: String,
        subtitle: String,
        illustrationAsset: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(WorkbenchTheme.pageBackground)
                        .frame(width: 44, height: 44)
                    SpeciesIllustrationView(assetName: illustrationAsset, size: 34)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(WorkbenchTheme.mint)
                }
            }
            .padding(14)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(selected ? WorkbenchTheme.mint.opacity(0.7) : WorkbenchTheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func speciesRow(_ species: FishSpecies) -> some View {
        let selected = !isUnknownSelected && !isOtherSelected && selectedSpeciesID == species.id
        return Button {
            onSelectSpecies(species)
        } label: {
            HStack(spacing: 12) {
                speciesIllustrationBadge(species)
                VStack(alignment: .leading, spacing: 2) {
                    Text(species.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .multilineTextAlignment(.leading)
                    if species.isOtherCatch {
                        Text("Other catch · count + photo")
                            .font(.system(size: 11))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(WorkbenchTheme.mint)
                }
            }
            .padding(14)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(selected ? WorkbenchTheme.mint.opacity(0.7) : WorkbenchTheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func speciesIllustrationBadge(_ species: FishSpecies) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(WorkbenchTheme.pageBackground)
                .frame(width: 44, height: 44)
            SpeciesIllustrationView(
                assetName: species.assetName,
                fallbackIcon: species.iconKind.workbenchIcon,
                size: 34
            )
        }
    }

}
