//
//  ScheduleViewModelNavBarTests.swift
//  PMFTests
//

import Testing
@testable import PMF

@MainActor
struct ScheduleViewModelNavBarTests {
    @Test func collapsesAndExpandsWithTheScroll() {
        let viewModel = ScheduleViewModel()
        #expect(!viewModel.isNavBarCollapsed)
        viewModel.scrolled(pastTitle: true)
        #expect(viewModel.isNavBarCollapsed)
        viewModel.scrolled(pastTitle: false)
        #expect(!viewModel.isNavBarCollapsed)
    }

    @Test func staysCollapsedWhileSearchTextIsTyped() {
        let viewModel = ScheduleViewModel()
        viewModel.scrolled(pastTitle: true)
        viewModel.searchText = "Test"
        // Fewer results shorten the list and scroll it back to the top.
        viewModel.scrolled(pastTitle: false)
        #expect(viewModel.isNavBarCollapsed)
    }

    @Test func expandsOnceTheSearchIsCleared() {
        let viewModel = ScheduleViewModel()
        viewModel.scrolled(pastTitle: true)
        viewModel.searchText = "Test"
        viewModel.scrolled(pastTitle: false)
        viewModel.searchText = ""
        viewModel.updateNavBarCollapsed()
        #expect(!viewModel.isNavBarCollapsed)
    }
}
