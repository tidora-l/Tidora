import SwiftUI

struct FullTimelineSheet: View {
    let events: [TimelineEventItem]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(events) { event in
                VStack(alignment: .leading, spacing: 4) {
                    Text(timeString(event.at))
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(event.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Text(event.detail)
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                .padding(.vertical, 4)
            }
            .scrollContentBackground(.hidden)
            .background(WorkbenchTheme.pageBackground)
            .navigationTitle("Trip Timeline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
