//
//  PoolDetailByIDView.swift
//  PMF
//

import SwiftUI

/// Opens pool detail for a pool id: looks the pool up, then shows `PoolDetailView`.
/// For links from other features that only know the id (Home's Next swim card).
struct PoolDetailByIDView: View {
    let poolID: UUID
    private let repository: ScheduleRepository

    @State private var pool: Pool?
    @State private var didLoad = false

    init(poolID: UUID, repository: ScheduleRepository = SampleScheduleRepository()) {
        self.poolID = poolID
        self.repository = repository
    }

    var body: some View {
        Group {
            if let pool {
                PoolDetailView(pool: pool)
            } else if didLoad {
                Text("We couldn't find this pool.")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .pmfScreenBackground()
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .pmfScreenBackground()
            }
        }
        .task {
            pool = try? await repository.fetchPools().first { $0.id == poolID }
            didLoad = true
        }
    }
}

#Preview {
    NavigationStack {
        PoolDetailByIDView(poolID: PMFSeedData.pools()[0].id)
    }
    .environment(AppSession(mode: .signedIn))
}
