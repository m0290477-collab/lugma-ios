import XCTest

/// Walks every tab, button and flow of Lugma v2 (onboarding, Today, Scan, Review, Edit/Delete,
/// Progress, Me) in English and Arabic. Two tests call the real hosted AI with bundled sample images.
final class LugmaUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    @discardableResult
    func launch(_ lang: String = "en", onboarded: Bool = true, mock: Bool = true, extra: [String] = []) -> XCUIApplication {
        let a = XCUIApplication()
        var args = ["--ui-testing", "--reset", "-lang", lang]
        if onboarded { args.append("--onboarded") }
        if mock { args.append("--mock-ai") }
        a.launchArguments = args + extra
        a.launch()
        app = a
        return a
    }

    func el(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func tap(_ id: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "missing \(id)", file: file, line: line)
        var tries = 0
        while !e.isHittable && tries < 6 {
            app.swipeUp()
            tries += 1
        }
        e.tap()
    }

    func text(_ id: String, timeout: TimeInterval = 8) -> String {
        let e = el(id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "missing \(id)")
        return e.label
    }

    func number(_ id: String, timeout: TimeInterval = 8) -> Int {
        Int(text(id, timeout: timeout).filter { $0.isNumber }) ?? -1
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    // MARK: Onboarding

    func runOnboarding(_ lang: String) {
        launch(lang, onboarded: false)
        tap("lang.\(lang)")
        tap("onboarding.next")
        tap("goal.lose")
        tap("onboarding.next")
        tap("sex.female")
        tap("age.plus")
        tap("height.minus")
        tap("weight.minus")
        tap("onboarding.next")
        tap("activity.active")
        tap("onboarding.next")
        let kcal = number("plan.kcal")
        XCTAssertGreaterThan(kcal, 1100)
        XCTAssertLessThan(kcal, 3500)
        shot("onboarding-plan-\(lang)")
        tap("onboarding.next")
        XCTAssertTrue(el("today.title").waitForExistence(timeout: 8))
    }

    func testOnboardingEnglish() {
        runOnboarding("en")
        XCTAssertEqual(text("today.title"), "Today")
        XCTAssertEqual(number("today.eaten"), 0)
    }

    func testOnboardingArabic() {
        runOnboarding("ar")
        XCTAssertEqual(text("today.title"), "اليوم")
    }

    func testOnboardingBackButton() {
        launch("en", onboarded: false)
        tap("onboarding.next")
        tap("onboarding.next")
        tap("onboarding.back")
        XCTAssertTrue(el("goal.lose").waitForExistence(timeout: 5))
    }

    // MARK: Today

    func testTodayWaterAndDays() {
        launch("en")
        XCTAssertEqual(text("today.title"), "Today")
        tap("water.plus")
        tap("water.plus")
        XCTAssertTrue(text("water.count").hasPrefix("2/"))
        tap("water.minus")
        XCTAssertTrue(text("water.count").hasPrefix("1/"))
        tap("today.prevDay")
        XCTAssertNotEqual(text("today.title"), "Today")
        XCTAssertTrue(text("water.count").hasPrefix("0/"))
        tap("today.nextDay")
        XCTAssertEqual(text("today.title"), "Today")
        XCTAssertTrue(el("today.emptyScan").exists)
        shot("today-empty-en")
    }

    // MARK: Scan → review → log → edit → delete (mock AI)

    func testTextLogEditDelete() {
        launch("en")
        tap("tab.scan")
        tap("scan.type")
        let field = el("text.field")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("2 samoon")
        tap("text.submit")
        XCTAssertEqual(number("review.kcal", timeout: 15), 540)
        tap("portion.chip.0")
        XCTAssertEqual(number("review.kcal"), 270)
        tap("portion.plus")
        XCTAssertEqual(number("review.kcal"), 540)
        shot("review-text-en")
        tap("review.log")
        XCTAssertTrue(el("meal.row").waitForExistence(timeout: 8))
        XCTAssertEqual(number("today.eaten"), 540)

        // Edit: one more loaf.
        tap("meal.row")
        tap("portion.plus")
        tap("edit.save")
        XCTAssertEqual(number("today.eaten"), 810)

        // Delete.
        tap("meal.row")
        tap("edit.delete")
        let confirm = app.buttons["Delete"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(el("today.emptyScan").waitForExistence(timeout: 8))
        XCTAssertEqual(number("today.eaten"), 0)
    }

    func testEditCancelKeepsMeal() {
        launch("en")
        tap("tab.scan")
        tap("scan.sampleFood")
        XCTAssertEqual(number("review.kcal", timeout: 15), 780)
        tap("portion.chip.2")
        XCTAssertEqual(number("review.kcal"), 1560)
        tap("portion.chip.1")
        tap("review.log")
        tap("meal.row")
        tap("portion.chip.0")
        tap("edit.cancel")
        XCTAssertEqual(number("today.eaten"), 780)
    }

    func testScanControls() {
        launch("en")
        tap("tab.scan")
        XCTAssertTrue(el("scan.shutter").waitForExistence(timeout: 5))
        XCTAssertTrue(el("scan.photos").isHittable, "Photos button must be on screen")
        XCTAssertTrue(el("scan.type").isHittable, "Type button must be on screen")
        tap("scan.auto")
        tap("scan.auto")
        tap("scan.mode.label")
        tap("scan.mode.barcode")
        tap("scan.mode.food")
        // Retake from review goes back to the camera.
        tap("scan.sampleLabel")
        XCTAssertEqual(number("review.kcal", timeout: 15), 110)
        tap("review.retake")
        XCTAssertTrue(el("scan.shutter").waitForExistence(timeout: 5))
        // Shutter (no camera in the simulator → sample photo).
        tap("scan.shutter")
        XCTAssertTrue(el("review.kcal").waitForExistence(timeout: 15))
        tap("review.retake")
        // Text sheet cancel, then close.
        tap("scan.type")
        tap("text.cancel")
        tap("scan.close")
        XCTAssertTrue(el("today.title").waitForExistence(timeout: 5))
    }

    // MARK: Real AI (hosted proxy) with bundled images

    func testRealAIMealPhoto() {
        launch("en", mock: false)
        tap("tab.scan")
        tap("scan.sampleFood")
        let kcal = number("review.kcal", timeout: 100)
        XCTAssertGreaterThan(kcal, 250, "plate should be a real meal")
        XCTAssertLessThan(kcal, 2000)
        shot("review-real-meal-en")
        tap("portion.chip.0")
        XCTAssertLessThan(number("review.kcal"), kcal)
        tap("review.log")
        XCTAssertTrue(el("meal.row").waitForExistence(timeout: 8))
    }

    func testRealAILabel() {
        launch("en", mock: false)
        tap("tab.scan")
        tap("scan.sampleLabel")
        XCTAssertEqual(number("review.kcal", timeout: 100), 110, "one label serving")
        XCTAssertTrue(text("review.source").contains("label"))
        shot("review-real-label-en")
        tap("portion.chip.2") // whole bottle
        let whole = number("review.kcal")
        XCTAssertTrue((700...730).contains(whole), "whole 52 fl oz bottle ≈ 715 kcal, got \(whole)")
    }

    // MARK: Progress

    func testProgress() {
        launch("en")
        tap("tab.progress")
        XCTAssertEqual(text("progress.title"), "Progress")
        XCTAssertTrue(el("progress.streak").exists)
        tap("progress.addWeight")
        tap("newWeight.minus")
        tap("weight.save")
        XCTAssertEqual(text("progress.weight"), "77.9")
        shot("progress-en")
    }

    // MARK: Me

    func testMePage() {
        launch("en")
        tap("tab.me")
        XCTAssertEqual(text("me.title"), "Me")
        XCTAssertFalse(el("me.pro").exists, "paywall must stay hidden while the flag is off")
        let before = number("me.target")
        tap("me.editPlan")
        tap("plan.goal.lose")
        tap("plan.save")
        XCTAssertLessThan(number("me.target"), before)
        tap("me.water.plus")
        XCTAssertTrue(text("me.water.value").contains("9"))
        tap("me.appearance.dark")
        tap("me.appearance.light")
        tap("me.appearance.system")
        XCTAssertTrue(el("me.support").exists)
        XCTAssertTrue(el("me.privacy").exists)
        XCTAssertTrue(el("me.terms").exists)
        tap("me.lang.ar")
        XCTAssertEqual(text("me.title"), "أنا")
        tap("me.lang.en")
        XCTAssertEqual(text("me.title"), "Me")
        tap("me.deleteAll")
        XCTAssertTrue(app.buttons["Delete everything"].firstMatch.waitForExistence(timeout: 5))
        // iOS 26 shows the dialog as a popover without a Cancel button: dismiss by tapping outside.
        let cancel = app.buttons["Cancel"].firstMatch
        if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        }
        XCTAssertEqual(text("me.title"), "Me")
        XCTAssertTrue(el("me.target").exists, "still onboarded, nothing deleted")
    }

    func testDeleteAllReturnsToOnboarding() {
        launch("en")
        tap("tab.me")
        tap("me.deleteAll")
        let confirm = app.buttons["Delete everything"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(el("onboarding.next").waitForExistence(timeout: 8))
    }

    func testPaywallBehindFlag() {
        launch("en", extra: ["--paywall"])
        tap("tab.me")
        tap("me.pro")
        XCTAssertTrue(el("paywall.cta").waitForExistence(timeout: 5))
        tap("paywall.close")
        XCTAssertTrue(el("me.title").waitForExistence(timeout: 5))
    }

    // MARK: Arabic walk-through

    func testArabicTabsAndScan() {
        launch("ar")
        XCTAssertEqual(text("today.title"), "اليوم")
        tap("tab.progress")
        XCTAssertEqual(text("progress.title"), "التقدم")
        tap("tab.me")
        XCTAssertEqual(text("me.title"), "أنا")
        tap("tab.today")
        tap("tab.scan")
        tap("scan.sampleFood")
        XCTAssertEqual(number("review.kcal", timeout: 15), 780)
        XCTAssertEqual(text("review.name"), "تكة دجاج مع تمن وحمص")
        tap("portion.chip.0")
        XCTAssertEqual(text("portion.value"), "نص صحن")
        shot("review-ar")
        tap("review.log")
        XCTAssertTrue(el("meal.row").waitForExistence(timeout: 8))
        XCTAssertEqual(number("today.eaten"), 390)
    }
}
