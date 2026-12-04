import Foundation
import Testing
@testable import ProviderConversationInputBlock

@MainActor
@Suite("ConversationInputBlock 补充覆盖")
struct ConversationInputBlockCoverageTests {

    @Test("空观察者句柄可构造且取消安全")
    func noopObserverHandleIsUsable() {
        let handle = NoopConversationInputBlockObserverHandle()
        // 取消是空操作，重复调用安全。
        handle.cancel()
        handle.cancel()

        // 可作为协议存在类型使用。
        let existential: any ConversationInputBlockObserverHandle = handle
        existential.cancel()
    }

    @Test("取消后的句柄重复取消与再次触发都被忽略")
    func cancelledHandleIsIdempotent() {
        let provider = DefaultConversationInputBlockProvider()
        var count = 0
        let handle = provider.addObserver { _ in count += 1 }

        provider.submit(ConversationInputBlock(text: "one", title: "One"))
        #expect(count == 1)

        handle.cancel()
        // 重复取消走已取消分支，不再触碰 owner。
        handle.cancel()
        handle.cancel()

        provider.submit(ConversationInputBlock(text: "two", title: "Two"))
        #expect(count == 1)
    }

    @Test("句柄释放后由弱引用包装自动清理")
    func releasedHandleIsDropped() {
        let provider = DefaultConversationInputBlockProvider()
        var count = 0

        var handle: (any ConversationInputBlockObserverHandle)? = provider.addObserver { _ in
            count += 1
        }
        provider.submit(ConversationInputBlock(text: "one", title: "One"))
        #expect(count == 1)

        handle = nil
        provider.submit(ConversationInputBlock(text: "two", title: "Two"))
        #expect(count == 1)
        _ = handle
    }

    @Test("块保留显式 id 与 systemImage，默认值可用")
    func blockKeepsExplicitFields() {
        let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        let explicit = ConversationInputBlock(
            id: id,
            text: "let a = 1",
            title: "A.swift",
            systemImage: "curlybraces",
            collapseThreshold: 3
        )
        #expect(explicit.id == id)
        #expect(explicit.systemImage == "curlybraces")
        #expect(explicit.collapseThreshold == 3)
        #expect(explicit.shouldCollapse)

        let defaulted = ConversationInputBlock(text: "let a = 1", title: "A.swift")
        #expect(defaulted.systemImage == "doc.on.clipboard")
        #expect(defaulted.collapseThreshold == 0)
        #expect(defaulted.id != id)

        // Equatable 合成实现按全部字段比较。
        #expect(explicit == ConversationInputBlock(
            id: id,
            text: "let a = 1",
            title: "A.swift",
            systemImage: "curlybraces",
            collapseThreshold: 3
        ))
        #expect(explicit != defaulted)
    }

    @Test("空白文本不折叠")
    func whitespaceOnlyTextDoesNotCollapse() {
        let blank = ConversationInputBlock(text: "  \n\t ", title: "Blank")
        #expect(!blank.shouldCollapse)

        let empty = ConversationInputBlock(text: "", title: "Empty")
        #expect(!empty.shouldCollapse)
    }

    @Test("事件枚举按负载比较")
    func eventEquality() {
        let block = ConversationInputBlock(text: "a", title: "A")
        let other = ConversationInputBlock(text: "b", title: "B")

        #expect(ConversationInputBlockProvidingEvent.blockSubmitted(block) == .blockSubmitted(block))
        #expect(ConversationInputBlockProvidingEvent.blockSubmitted(block) != .blockSubmitted(other))
    }
}
