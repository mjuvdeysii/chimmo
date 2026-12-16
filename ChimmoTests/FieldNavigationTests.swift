import Foundation
import XCTest
@testable import Chimmo

final class FieldNavigationTests: XCTestCase {
    func testOpeningAnotherToolReplacesTheFirstAndRetappingClosesIt() {
        for next in FieldPanel.allCases {
            XCTAssertEqual(next.toggled(from: nil), next)
            XCTAssertEqual(next.parent, next == .wind ? .sound : nil)
            for active in FieldPanel.allCases {
                XCTAssertEqual(next.toggled(from: active), next == active ? nil : next)
            }
        }
    }

    func testToolbarLeavesRoomForEveryTapAndTheTitle() {
        for width in 320...1024 {
            let available = CGFloat(width)
            let plan = FieldToolbarLayout(width: available)
            let inner = available - 2 * plan.inset
            XCTAssertGreaterThanOrEqual(plan.slot, 44)
            XCTAssertLessThanOrEqual(plan.slot * (plan.detachedUndo ? 7 : 8), inner + 0.001)
            if plan.roomForWordmark {
                XCTAssertGreaterThanOrEqual(inner - 5 * plan.slot, 99)
            }
        }
        for invalid in [CGFloat.infinity, -.infinity, .nan, -1, 0] {
            let plan = FieldToolbarLayout(width: invalid)
            XCTAssertTrue(plan.detachedUndo)
            XCTAssertFalse(plan.roomForWordmark)
            XCTAssertEqual(plan.slot, 44)
        }
    }

    func testLessonCompletionStaysLocalToTheTopicAcrossLaunches() throws {
        let suite = "app.chimmo.synthetic.lessons." + UUID().uuidString
        let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        for (index, lesson) in FieldLesson.allCases.enumerated() {
            XCTAssertTrue(lesson.isPending(in: preferences))
            lesson.complete(in: preferences)
            let nextLaunch = try XCTUnwrap(UserDefaults(suiteName: suite))
            for (other, topic) in FieldLesson.allCases.enumerated() {
                XCTAssertEqual(topic.isPending(in: nextLaunch), other > index)
            }
        }
    }
}
