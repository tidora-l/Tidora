import SwiftUI

/// Native test entry for Knowledge Plaza UniMP open / launch args / close.
struct KnowledgePlazaUniMPTestView: View {
    @State private var statusMessage = "Ready"
    @State private var isBusy = false
    @State private var language = "en"
    @State private var lengthUnit = "cm"
    @State private var weightUnit = "kg"

    private var descriptor: UniMiniAppDescriptor {
        UniMiniAppConfig.descriptor(for: .knowledgePlaza)
    }

    var body: some View {
        List {
            Section("SDK") {
                LabeledContent("UniMP package", value: UniMiniAppConfig.sdkVersion)
                LabeledContent("HBuilderX match", value: UniMiniAppConfig.hbuilderChangelogID)
                Text("Use HBuilderX \(UniMiniAppConfig.hbuilderChangelogID) (or matching 5.24) to export the ordinary uni-app WGT.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Knowledge Plaza config") {
                if descriptor.isConfigured {
                    LabeledContent("AppID", value: descriptor.appID)
                    LabeledContent("WGT", value: "\(descriptor.wgtResourceName).wgt")
                    LabeledContent("Resource version", value: descriptor.resourceVersion)
                } else {
                    Text("Not configured")
                        .foregroundStyle(.orange)
                    Text(
                        "Missing: \(descriptor.missingItems.joined(separator: ", ")). Set UniMiniApps.knowledgePlaza in Info.plist and add the WGT under Resources/UniMP/Apps/."
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }

            Section("Launch arguments") {
                LabeledContent("language", value: language)
                LabeledContent("length unit", value: lengthUnit)
                LabeledContent("weight unit", value: weightUnit)
                Text("Passed via DCUniMPConfiguration.extraData: language, units, apiBaseURL (Info.plist), and accessToken (Keychain session).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Actions") {
                Button {
                    openPlaza()
                } label: {
                    HStack {
                        Text("Open Knowledge Plaza")
                        Spacer()
                        if isBusy { ProgressView().controlSize(.small) }
                    }
                }
                .disabled(isBusy || !descriptor.isConfigured)

                Button("Close Mini Program") {
                    closePlaza()
                }
                .disabled(isBusy)
            }

            Section("Status") {
                Text(statusMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.ink)
            }
        }
        .scrollContentBackground(.hidden)
        .tidoraSubpage("UniMP Test", eyebrow: "SUPPORT")
    }

    private func openPlaza() {
        isBusy = true
        statusMessage = "Opening…"
        UniMiniAppManager.shared.openKnowledgePlaza(
            language: language,
            lengthUnit: lengthUnit,
            weightUnit: weightUnit
        ) { result in
            isBusy = false
            switch result {
            case .success:
                statusMessage = "Opened Knowledge Plaza. Close from capsule or tap Close Mini Program to return."
            case let .failure(error):
                statusMessage = error.localizedDescription
            }
        }
    }

    private func closePlaza() {
        isBusy = true
        UniMiniAppManager.shared.close { success in
            isBusy = false
            statusMessage = success
                ? "Closed. Back on native Tidora."
                : "Close request finished with failure; try the capsule close button."
        }
    }
}
