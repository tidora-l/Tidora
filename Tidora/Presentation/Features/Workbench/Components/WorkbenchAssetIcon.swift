import SwiftUI

enum WorkbenchAssetIcon: String {
    case spot = "wb_spot"
    case method = "wb_method"
    case lure = "wb_lure"
    case settings = "wb_settings"
    case chevron = "wb_chevron"
    case mapPin = "wb_map_pin"
    case search = "wb_search"
    case locate = "wb_locate"
}

struct WorkbenchIcon: View {
    let icon: WorkbenchAssetIcon
    var size: CGFloat = 20
    var color: Color = WorkbenchTheme.deepSea

    var body: some View {
        Image(icon.rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
    }
}

struct BaitCategoryIcon: View {
    let category: BaitCategory?
    var size: CGFloat = 22
    var color: Color = WorkbenchTheme.deepSea

    var body: some View {
        Image(category?.iconAssetName ?? WorkbenchAssetIcon.lure.rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
    }
}
