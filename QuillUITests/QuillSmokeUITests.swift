import XCTest

/// 冒烟测试：App 启动后应直接进入 Word 文档编辑区，并在 Rail 侧栏看到「最近打开」。
final class QuillSmokeUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testLaunchShowsEditorWorkspace() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(
            app.staticTexts["最近打开"].waitForExistence(timeout: 60),
            "启动后应直接进入文档编辑区，Rail 侧栏显示最近打开列表。\n\(app.debugDescription)"
        )
        XCTAssertTrue(
            app.staticTexts["还没有打开过文档"].waitForExistence(timeout: 20),
            "全新数据根下应展示空态提示。"
        )
    }
}
