
import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Schedule", systemImage: "calendar") {
                ScheduleListView()
            }
            Tab("Swim Log", systemImage: "figure.pool.swim") {
                SwimLogListView()
            }
        }
        .tint(PMFColor.primary)
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

#Preview {
    RootView()
}
