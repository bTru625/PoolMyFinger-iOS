import Testing
@testable import PMF

struct AccountBenefitsTests {
    @Test func welcomeListsAllThreeBenefits() {
        #expect(AccountBenefit.welcome.count == 3)
    }

    @Test func accountCardListsTwoBenefitsSharedWithWelcome() {
        #expect(AccountBenefit.withAccount.count == 2)
        for benefit in AccountBenefit.withAccount {
            #expect(AccountBenefit.welcome.contains(benefit))
        }
    }

    @Test func benefitsHaveWording() {
        for benefit in AccountBenefit.welcome {
            #expect(!benefit.title.isEmpty)
            #expect(!benefit.detail.isEmpty)
        }
    }
}
