import SwiftUI

struct AnglerView: View {
    var viewModel: AnglerViewModel

    var body: some View {
        NavigationStack {
            List {
                Section("Profile") {
                    HStack(spacing: 12) {
                        PaperPlaceholderImage()
                            .frame(width: 56, height: 56)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(viewModel.accountName)
                                .font(.headline)
                            if viewModel.accountEmail.isEmpty {
                                Text("Trip journal & debrief workspace")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(viewModel.accountEmail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Button {
                        viewModel.syncNow()
                    } label: {
                        HStack {
                            Text("Sync Now")
                            Spacer()
                            if viewModel.isSyncing {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                    }
                    .disabled(viewModel.isSyncing)

                    if let syncMessage = viewModel.syncMessage {
                        Text(syncMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Button("Log Out", role: .destructive) {
                        viewModel.logout()
                    }
                }

                Section("Units") {
                    Picker("Measurement System", selection: Binding(
                        get: { viewModel.measurementSystem },
                        set: { viewModel.setMeasurementSystem($0) }
                    )) {
                        Text("Metric").tag(MeasurementSystemPreference.metric)
                        Text("Imperial").tag(MeasurementSystemPreference.imperial)
                    }
                    .pickerStyle(.segmented)
                }

                Section("Service") {
                    serviceRow
                }

                Section("Legal") {
                    Link("Terms of Service", destination: viewModel.termsURL)
                    Link("Privacy Policy", destination: viewModel.privacyURL)
                    Link("Support", destination: viewModel.supportURL)
                }
            }
            .navigationTitle("Angler")
            .onAppear { viewModel.onAppear() }
        }
    }

    @ViewBuilder
    private var serviceRow: some View {
        switch viewModel.pulsePhase {
        case .idle, .loading:
            HStack {
                Text("API status")
                Spacer()
                ProgressView()
            }
        case .ready(let pulse):
            VStack(alignment: .leading, spacing: 4) {
                Text(pulse.serviceName)
                    .font(.headline)
                Text("Status: \(pulse.status)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Product: \(pulse.product)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Text("API unreachable")
                    .font(.headline)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Retry", action: viewModel.retryPulse)
            }
            .padding(.vertical, 2)
        case .empty, .refreshing:
            Text("API status unavailable")
        }
    }
}
