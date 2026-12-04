import Foundation
import Testing
@testable import ProviderWebServer

// MARK: - API Version / Envelope

@Suite("WebAPIVersion 与统一信封")
struct WebAPIVersionEnvelopeTests {
    struct Payload: Codable, Equatable, Sendable {
        let value: Int
    }

    @Test("版本前缀、当前版本与编解码")
    func versionMetadata() throws {
        #expect(WebAPIVersion.v1.prefix == "/api/v1")
        #expect(WebAPIVersion.current == .v1)
        #expect(WebAPIVersion.allCases == [.v1])
        #expect(WebAPIVersion(rawValue: "v1") == .v1)
        #expect(WebAPIVersion(rawValue: "v2") == nil)

        let encoded = try JSONEncoder().encode(WebAPIVersion.v1)
        #expect(String(data: encoded, encoding: .utf8) == "\"v1\"")
        #expect(try JSONDecoder().decode(WebAPIVersion.self, from: encoded) == .v1)
    }

    @Test("每个错误的状态码、错误码、消息与字段")
    func exhaustiveErrorMapping() {
        let errors: [(WebAPIError, Int, String, String, String?)] = [
            (.badRequest(message: "bad", field: "f"), 400, "bad_request", "bad", "f"),
            (.badRequest(message: "bad"), 400, "bad_request", "bad", nil),
            (.unauthorized(), 401, "unauthorized", "Missing or invalid credentials", nil),
            (.unauthorized(message: "custom"), 401, "unauthorized", "custom", nil),
            (.forbidden(message: "no"), 403, "forbidden", "no", nil),
            (.notFound(), 404, "not_found", "Resource not found", nil),
            (.notFound(message: "gone"), 404, "not_found", "gone", nil),
            (.methodNotAllowed(), 405, "method_not_allowed", "Method not allowed", nil),
            (.methodNotAllowed(message: "nope"), 405, "method_not_allowed", "nope", nil),
            (.conflict(message: "dup"), 409, "conflict", "dup", nil),
            (.payloadTooLarge(), 413, "payload_too_large", "Request body is too large", nil),
            (.payloadTooLarge(message: "huge"), 413, "payload_too_large", "huge", nil),
            (.unsupportedMediaType(), 415, "unsupported_media_type", "Unsupported media type", nil),
            (.unsupportedMediaType(message: "xml"), 415, "unsupported_media_type", "xml", nil),
            (.internalError(), 500, "internal_error", "Internal server error", nil),
            (.internalError(message: "boom"), 500, "internal_error", "boom", nil),
            (.unavailable(), 503, "unavailable", "Service unavailable", nil),
            (.unavailable(message: "later"), 503, "unavailable", "later", nil),
            (.timeout(), 504, "timeout", "Request timed out", nil),
            (.timeout(message: "slow"), 504, "timeout", "slow", nil),
        ]

        for (error, statusCode, code, message, field) in errors {
            #expect(error.statusCode == statusCode)
            #expect(error.code == code)
            #expect(error.message == message)
            #expect(error.field == field)
        }

        // 相等性按关联值比较。
        #expect(WebAPIError.conflict(message: "a") == WebAPIError.conflict(message: "a"))
        #expect(WebAPIError.conflict(message: "a") != WebAPIError.conflict(message: "b"))
        #expect(WebAPIError.notFound() != WebAPIError.badRequest(message: "x"))
    }

    @Test("错误体可省略 requestID 并保留可选字段")
    func errorBodyWithoutRequestID() throws {
        let body = WebErrorResponse.Body(code: "c", message: "m")
        #expect(body.field == nil)
        #expect(body.requestID == nil)

        let response = WebErrorResponse(.forbidden(message: "no"))
        #expect(response.error.requestID == nil)
        #expect(response.error.field == nil)

        let data = try JSONEncoder().encode(response)
        let decoded = try JSONDecoder().decode(WebErrorResponse.self, from: data)
        #expect(decoded.error.code == "forbidden")
        #expect(decoded.error.message == "no")
        #expect(decoded.error.requestID == nil)
    }

    @Test("成功信封默认版本与 requestID")
    func envelopeDefaults() throws {
        let envelope = WebAPIEnvelope(data: Payload(value: 1))
        #expect(envelope.requestID == nil)
        #expect(envelope.version == "v1")

        let encoded = try JSONEncoder().encode(envelope)
        let decoded = try JSONDecoder().decode(WebAPIDecodableEnvelope<Payload>.self, from: encoded)
        #expect(decoded.data == Payload(value: 1))
        #expect(decoded.requestID == nil)
        #expect(decoded.version == "v1")
    }

    @Test("可解码信封可直接构造")
    func decodableEnvelopeInit() throws {
        let explicit = WebAPIDecodableEnvelope(
            data: Payload(value: 9),
            requestID: "req-x",
            version: .v1
        )
        #expect(explicit.data == Payload(value: 9))
        #expect(explicit.requestID == "req-x")
        #expect(explicit.version == "v1")

        let defaulted = WebAPIDecodableEnvelope(data: Payload(value: 10))
        #expect(defaulted.data == Payload(value: 10))
        #expect(defaulted.requestID == nil)
        #expect(defaulted.version == "v1")

        // 构造出的值可被重新编码成同形状的 JSON。
        let mirrored = try JSONDecoder().decode(
            WebAPIDecodableEnvelope<Payload>.self,
            from: try JSONEncoder().encode(WebAPIEnvelope(data: Payload(value: 9), requestID: "req-x"))
        )
        #expect(mirrored.data == explicit.data)
        #expect(mirrored.requestID == explicit.requestID)
        #expect(mirrored.version == explicit.version)
    }
}

// MARK: - Auth Policy

@Suite("WebAuthPolicy 补充")
struct WebAuthPolicyCoverageTests {
    @Test("凭证提取的空值与大小写处理")
    func credentialEdgeCases() {
        // 缺失请求头
        #expect(WebAuthScheme.bearer.credential(in: [:]) == nil)
        #expect(WebAuthScheme.apiKey.credential(in: [:]) == nil)
        // 只有空白
        #expect(WebAuthScheme.bearer.credential(in: ["authorization": "   "]) == nil)
        #expect(WebAuthScheme.apiKey.credential(in: ["x-api-key": "  "]) == nil)
        // 大小写不敏感的 Bearer 前缀
        #expect(WebAuthScheme.bearer.credential(in: ["authorization": "BEARER tok"]) == "tok")
        // 前缀后多余的空白被裁剪
        #expect(WebAuthScheme.bearer.credential(in: ["authorization": "Bearer   tok  "]) == "tok")
        // 前后空白被裁剪
        #expect(WebAuthScheme.apiKey.credential(in: ["x-api-key": "  key  "]) == "key")
        // 只有 "Bearer" 而无 token 时视为裸 token
        #expect(WebAuthScheme.bearer.credential(in: ["authorization": "Bearer"]) == "Bearer")
    }

    @Test("常量时间比较：长度不同与内容不同")
    func constantTimeComparison() {
        #expect(WebAuthPolicy.constantTimeEquals("abc", "abc"))
        #expect(!WebAuthPolicy.constantTimeEquals("abc", "abcd"))
        #expect(!WebAuthPolicy.constantTimeEquals("abc", "abd"))
        #expect(WebAuthPolicy.constantTimeEquals("", ""))
    }

    @Test("凭证存储的空判定、整体移除与未知方案")
    func storeMutations() {
        var store = WebCredentialStore()
        #expect(store.isEmpty)

        // 空字符串不会被存储。
        store.add("", for: .bearer)
        #expect(store.isEmpty)
        #expect(!store.validate("", for: .bearer))

        store.add("a", for: .bearer)
        store.add("b", for: .apiKey)
        #expect(!store.isEmpty)

        // 未知方案一律拒绝。
        #expect(!store.validate("a", for: .apiKey))

        store.removeAll(for: .bearer)
        #expect(!store.validate("a", for: .bearer))
        #expect(store.validate("b", for: .apiKey))
        #expect(!store.isEmpty)

        store.removeAll(for: .apiKey)
        #expect(store.isEmpty)

        // 移除一个从未存在过的凭证是安全的。
        store.remove("ghost", for: .bearer)
    }

    @Test("以映射初始化的凭证存储")
    func storeInitFromMapping() {
        let store = WebCredentialStore(credentials: [.bearer: ["x"], .apiKey: []])
        #expect(!store.isEmpty)
        #expect(store.validate("x", for: .bearer))
        #expect(!store.validate("x", for: .apiKey))
    }

    @Test("多个方案按顺序匹配，命中任一即放行")
    func matchesAnyAllowedScheme() {
        var store = WebCredentialStore()
        store.add("token", for: .bearer)
        store.add("key", for: .apiKey)
        let policy = store.policy(schemes: [.bearer, .apiKey], allowsAnonymous: false)

        #expect(policy.validate(headers: ["authorization": "Bearer token"]) == nil)
        #expect(policy.validate(headers: ["x-api-key": "key"]) == nil)
        #expect(policy.validate(headers: ["authorization": "Bearer bad", "x-api-key": "key"]) == nil)
        #expect(policy.validate(headers: ["authorization": "Bearer bad", "x-api-key": "bad"]) == .unauthorized())
        #expect(policy.validate(headers: [:]) == .unauthorized())
    }

    @Test("无鉴权策略放行匿名请求")
    func nonePolicyAllowsAnonymous() {
        let policy = WebAuthPolicy.none
        #expect(policy.schemes.isEmpty)
        #expect(policy.allowsAnonymous)
        #expect(policy.validate(headers: [:]) == nil)
        // 没有启用任何方案时，即便带了凭证也按匿名放行。
        #expect(policy.validate(headers: ["authorization": "Bearer anything"]) == nil)
    }

    @Test("策略静态便捷值与自定义相等性")
    func policyStaticValues() {
        #expect(WebAuthPolicy.required == WebAuthPolicy(schemes: [.bearer], allowsAnonymous: false))
        #expect(WebAuthPolicy.optional == WebAuthPolicy(schemes: [.bearer], allowsAnonymous: true))
        #expect(WebAuthPolicy.required != WebAuthPolicy.optional)
        #expect(WebAuthPolicy.required.schemes == [.bearer])
        #expect(!WebAuthPolicy.required.allowsAnonymous)

        let schemes = WebAuthScheme.allCases
        #expect(schemes == [.bearer, .apiKey])
        #expect(WebAuthScheme(rawValue: "bearer") == .bearer)
        #expect(WebAuthScheme(rawValue: "nope") == nil)
    }
}

// MARK: - Pagination

@Suite("WebPagination 补充")
struct WebPaginationCoverageTests {
    @Test("构造器对非法 limit 回退默认值")
    func clampsConstructorArguments() {
        #expect(WebPagination(offset: -10, limit: 0).offset == 0)
        #expect(WebPagination(offset: -10, limit: 0).limit == WebPagination.defaultLimit)
        #expect(WebPagination(limit: -1).limit == WebPagination.defaultLimit)
        #expect(WebPagination(limit: 10_000).limit == WebPagination.maxLimit)
        #expect(WebPagination(limit: 7).limit == 7)
        #expect(WebPagination(offset: 3, limit: 2) == WebPagination(offset: 3, limit: 2))
    }

    @Test("分页结果可编码为约定的 JSON 形状")
    func encodesPageResult() throws {
        let result = WebPageResult(
            items: Array(0..<5),
            pagination: WebPagination(offset: 1, limit: 2)
        )
        #expect(result.items == [1, 2])
        #expect(result.total == 5)
        #expect(result.offset == 1)
        #expect(result.limit == 2)
        #expect(result.hasMore)

        let data = try JSONEncoder().encode(result)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(object?["total"] as? Int == 5)
        #expect(object?["offset"] as? Int == 1)
        #expect(object?["limit"] as? Int == 2)
        #expect(object?["hasMore"] as? Bool == true)
        #expect((object?["items"] as? [Int]) == [1, 2])
    }

    @Test("分页参数自身可编解码往返")
    func paginationCodableRoundTrip() throws {
        let pagination = WebPagination(offset: 4, limit: 9)
        let data = try JSONEncoder().encode(pagination)
        #expect(try JSONDecoder().decode(WebPagination.self, from: data) == pagination)
    }

    @Test("pageSize 单独出现时按页长解析")
    func parsesPageSizeOnly() {
        let pagination = WebPagination(query: ["pageSize": "25"])
        #expect(pagination.limit == 25)
        #expect(pagination.offset == 0)
    }

    @Test("limit 优先于 pageSize")
    func limitWinsOverPageSize() {
        let pagination = WebPagination(query: ["limit": "5", "pageSize": "25", "page": "2"])
        #expect(pagination.limit == 5)
        #expect(pagination.offset == 5)
    }

    @Test("page 小于 1 时回退默认偏移")
    func pageBelowOneFallsBack() {
        let pagination = WebPagination(query: ["page": "0", "pageSize": "10"])
        #expect(pagination.offset == 0)
        #expect(pagination.limit == 10)
    }

    @Test("内存日志容量下限与请求日志元信息")
    func logSinkAndRecord() {
        let sink = WebInMemoryRequestLogSink(capacity: 0)
        #expect(sink.capacity == 1)
        let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
        sink.record(
            WebRequestLog(
                requestID: "r1",
                method: "GET",
                path: "/a",
                pluginID: "p",
                statusCode: 200,
                duration: 0.5,
                timestamp: timestamp
            )
        )
        #expect(sink.count == 1)
        let log = sink.recentLogs[0]
        #expect(log.pluginID == "p")
        #expect(log.timestamp == timestamp)
        #expect(log == WebRequestLog(
            requestID: "r1",
            method: "GET",
            path: "/a",
            pluginID: "p",
            statusCode: 200,
            duration: 0.5,
            timestamp: timestamp
        ))
        sink.clear()
        #expect(sink.recentLogs.isEmpty)
    }
}

// MARK: - Request Activity

@Suite("WebRequestActivity 补充")
struct WebRequestActivityCoverageTests {
    @Test("只读方法与失败状态")
    func classifiesReadAndFailure() {
        for method in ["GET", "get", "HEAD", "OPTIONS", ""] {
            let activity = WebRequestActivity(
                pluginID: "p",
                method: method,
                path: "/a",
                description: nil,
                statusCode: 500,
                timestamp: Date(timeIntervalSince1970: 0)
            )
            #expect(!activity.isMutation)
            #expect(!activity.isSuccess)
            #expect(activity.description == nil)
        }

        for method in ["POST", "put", "Patch", "DELETE"] {
            let activity = WebRequestActivity(
                pluginID: "p",
                method: method,
                path: "/a",
                description: "d",
                statusCode: 299,
                timestamp: Date(timeIntervalSince1970: 0)
            )
            #expect(activity.isMutation)
            #expect(activity.isSuccess)
        }

        #expect(!WebRequestActivity(
            pluginID: "p", method: "GET", path: "/a", description: nil,
            statusCode: 199, timestamp: Date(timeIntervalSince1970: 0)
        ).isSuccess)
        #expect(!WebRequestActivity(
            pluginID: "p", method: "GET", path: "/a", description: nil,
            statusCode: 300, timestamp: Date(timeIntervalSince1970: 0)
        ).isSuccess)
    }
}

// MARK: - Route Request / Response

@Suite("WebRouteRequest 与 WebRouteResponse 补充")
struct WebRouteCoverageTests {
    struct Payload: Codable, Equatable, Sendable {
        let value: Int
    }

    @Test("成功读取路径参数、查询参数与可选参数")
    func readsParameters() throws {
        let request = WebRouteRequest(
            method: .get,
            path: "/api/theme/dark",
            pathParameters: ["id": "dark", "blank": ""],
            queryParameters: ["q": "lumi", "blank": ""]
        )

        #expect(try request.requirePathParameter("id") == "dark")
        #expect(try request.requireQueryParameter("q") == "lumi")
        #expect(request.queryParameter("q") == "lumi")
        #expect(request.queryParameter("missing") == nil)

        // 空字符串等同缺失。
        #expect(throws: WebAPIError.self) { try request.requirePathParameter("blank") }
        #expect(throws: WebAPIError.self) { try request.requireQueryParameter("blank") }
    }

    @Test("解码失败时抛出带字段名的 badRequest")
    func decodeBodyOrThrowCarriesField() throws {
        let request = WebRouteRequest(method: .post, path: "/x", body: Data(#"{"other":1}"#.utf8))

        do {
            _ = try request.decodeBodyOrThrow(Payload.self, field: "payload")
            Issue.record("应当抛出 badRequest")
        } catch let error as WebAPIError {
            #expect(error.statusCode == 400)
            #expect(error.code == "bad_request")
            #expect(error.field == "payload")
            #expect(error.message == "Request body is not valid JSON for the expected type")
        }

        let empty = WebRouteRequest(method: .post, path: "/x")
        do {
            _ = try empty.decodeBodyOrThrow(Payload.self, field: "payload")
            Issue.record("应当抛出 badRequest")
        } catch let error as WebAPIError {
            #expect(error.message == "Request body is required")
            #expect(error.field == "payload")
        }
    }

    @Test("解码成功路径返回业务负载")
    func decodeBodyOrThrowSucceeds() throws {
        let request = WebRouteRequest(method: .post, path: "/x", body: Data(#"{"value":42}"#.utf8))
        #expect(try request.decodeBodyOrThrow(Payload.self) == Payload(value: 42))
    }

    @Test("json 响应保留额外请求头")
    func jsonKeepsExtraHeaders() throws {
        let response = try WebRouteResponse.json(
            Payload(value: 1),
            statusCode: 202,
            extraHeaders: ["X-Request-ID": "req-1"]
        )
        #expect(response.statusCode == 202)
        #expect(response.headers["X-Request-ID"] == "req-1")
        #expect(response.headers["Content-Type"] == "application/json")
        #expect(try JSONDecoder().decode(Payload.self, from: response.body) == Payload(value: 1))
    }

    @Test("api 响应封装统一信封")
    func apiResponseWrapsEnvelope() throws {
        let response = try WebRouteResponse.api(
            Payload(value: 3),
            statusCode: 201,
            requestID: "req-9"
        )
        #expect(response.statusCode == 201)
        #expect(response.headers["Content-Type"] == "application/json")

        let decoded = try JSONDecoder().decode(
            WebAPIDecodableEnvelope<Payload>.self,
            from: response.body
        )
        #expect(decoded.data == Payload(value: 3))
        #expect(decoded.requestID == "req-9")
        #expect(decoded.version == "v1")
    }

    @Test("apiPage 响应封装分页信封")
    func apiPageResponseWrapsEnvelope() throws {
        struct PageData: Decodable {
            let items: [Int]
            let total: Int
            let offset: Int
            let limit: Int
            let hasMore: Bool
        }
        struct PageEnvelope: Decodable {
            let data: PageData
            let requestID: String?
            let version: String
        }

        let result = WebPageResult(items: Array(0..<5), pagination: WebPagination(offset: 1, limit: 2))
        let response = try WebRouteResponse.apiPage(result, requestID: "req-10")
        #expect(response.statusCode == 200)

        let decoded = try JSONDecoder().decode(PageEnvelope.self, from: response.body)
        #expect(decoded.data.items == [1, 2])
        #expect(decoded.data.total == 5)
        #expect(decoded.data.offset == 1)
        #expect(decoded.data.limit == 2)
        #expect(decoded.data.hasMore)
        #expect(decoded.requestID == "req-10")
        #expect(decoded.version == "v1")
    }

    @Test("apiError 响应按错误状态码返回统一错误体")
    func apiErrorResponse() throws {
        let response = try WebRouteResponse.apiError(.conflict(message: "exists"), requestID: "req-11")
        #expect(response.statusCode == 409)
        #expect(response.headers["Content-Type"] == "application/json")

        let decoded = try JSONDecoder().decode(WebErrorResponse.self, from: response.body)
        #expect(decoded.error.code == "conflict")
        #expect(decoded.error.message == "exists")
        #expect(decoded.error.requestID == "req-11")
    }

    @Test("文本响应默认状态码与固定响应体")
    func staticResponses() {
        #expect(WebRouteResponse.text("hi").statusCode == 200)
        #expect(String(data: WebRouteResponse.notFound.body, encoding: .utf8) == "Not Found")
        #expect(String(data: WebRouteResponse.methodNotAllowed.body, encoding: .utf8) == "Method Not Allowed")
        #expect(WebRouteResponse(statusCode: 204).body.isEmpty)
    }

    @Test("无描述的路由构造器")
    func routeWithoutDescription() {
        let route = WebRoute(id: "x", method: .delete, path: "/x") { _ in .text("ok") }
        #expect(route.description == nil)
        #expect(route.method == .delete)
    }
}

// MARK: - Route Builder

@Suite("WebRouteBuilder 补充")
struct WebRouteBuilderCoverageTests {
    @Test("put / patch / delete 便捷方法")
    func buildsMutatingRoutes() {
        let routes = WebRouteBuilder(prefix: "p")
            .put("/a") { _ in .text("a") }
            .patch("/b") { _ in .text("b") }
            .delete("/c/:id", description: "C") { _ in .text("c") }
            .build()

        #expect(routes.count == 3)
        #expect(routes[0].method == .put)
        #expect(routes[0].id == "p.put.a")
        #expect(routes[0].description == nil)
        #expect(routes[1].method == .patch)
        #expect(routes[1].id == "p.patch.b")
        #expect(routes[2].method == .delete)
        #expect(routes[2].id == "p.delete.c-by-id")
        #expect(routes[2].description == "C")
    }

    @Test("route 通用方法与 HEAD / OPTIONS 方案")
    func buildsGenericRoutes() {
        let routes = WebRouteBuilder(prefix: "")
            .route(.head, "/a", description: "H") { _ in .text("h") }
            .route(.options, "/b") { _ in .text("o") }
            .build()

        #expect(routes.count == 2)
        #expect(routes[0].id == "route.head.a")
        #expect(routes[0].description == "H")
        #expect(routes[1].id == "route.options.b")
        #expect(routes[1].description == nil)
    }

    @Test("构建器是值语义：副本互不影响")
    func builderHasValueSemantics() {
        let base = WebRouteBuilder(prefix: "p").get("/a") { _ in .text("a") }
        let extended = base.post("/b") { _ in .text("b") }

        #expect(base.build().count == 1)
        #expect(extended.build().count == 2)
        #expect(base.prefix == "p")
        #expect(WebRouteBuilder(prefix: "q").build().isEmpty)
    }
}

// MARK: - Registry / Protocol Defaults

@Suite("WebRouteRegistry 与协议默认实现")
struct WebServerProtocolDefaultsTests {
    /// 只实现协议必需成员的最小服务：默认实现全部由扩展提供。
    private final class MinimalExtendedServer: WebServerExtendedProviding, @unchecked Sendable {
        let port = 0
        private(set) var isRunning = false
        var authPolicy = WebAuthPolicy.none
        var requestLogSink: (any WebRequestLogSink)?
        private var summaries: [WebRouteSummary] = []

        func register(_ routes: [WebRoute], forPlugin pluginID: String) {
            summaries = routes.map {
                WebRouteSummary(
                    pluginID: pluginID,
                    routeID: $0.id,
                    method: $0.method.rawValue,
                    path: $0.path,
                    description: $0.description
                )
            }
        }

        func unregister(pluginID: String) { summaries = [] }
        func start() async throws { isRunning = true }
        func stop() async { isRunning = false }
        func registeredRouteSummaries() -> [WebRouteSummary] { summaries }
    }

    @Test("扩展协议默认实现为空操作，路由计数走摘要")
    func extendedDefaults() {
        let server = MinimalExtendedServer()

        // 默认实现是空操作：不修改已存储的属性。
        server.setAuthPolicy(.required)
        #expect(server.authPolicy == WebAuthPolicy.none)
        server.setRequestLogSink(WebInMemoryRequestLogSink())
        #expect(server.requestLogSink == nil)

        // 默认 registeredRouteCount 由 registeredRouteSummaries() 派生。
        #expect(server.registeredRouteCount == 0)
        server.register(
            [
                WebRoute(id: "a", method: .get, path: "/a") { _ in .text("a") },
                WebRoute(id: "b", method: .post, path: "/b", description: "B") { _ in .text("b") },
            ],
            forPlugin: "p"
        )
        #expect(server.registeredRouteCount == 2)
        #expect(server.registeredRouteCount == server.registeredRouteSummaries().count)

        let summary = server.registeredRouteSummaries().first { $0.routeID == "b" }
        #expect(summary?.pluginID == "p")
        #expect(summary?.method == "POST")
        #expect(summary?.path == "/b")
        #expect(summary?.description == "B")

        // 摘要可编解码。
        let data = try? JSONEncoder().encode(server.registeredRouteSummaries())
        #expect(data != nil)
        if let data {
            let decoded = try? JSONDecoder().decode([WebRouteSummary].self, from: data)
            #expect(decoded == server.registeredRouteSummaries())
        }
    }

    @Test("默认观察者句柄为空实现")
    func defaultObserverHandle() async throws {
        let server: any WebServerProviding = MinimalExtendedServer()
        let handle = server.addWebServerObserver { _ in }
        // 空句柄取消是安全的。
        handle.cancel()
        handle.cancel()

        let noop = NoopWebServerObserverHandle()
        noop.cancel()

        // 事件枚举的相等性。
        #expect(WebServerEvent.started(port: 1) == WebServerEvent.started(port: 1))
        #expect(WebServerEvent.started(port: 1) != WebServerEvent.started(port: 2))
        #expect(WebServerEvent.stopped == WebServerEvent.stopped)
        #expect(WebServerEvent.routesChanged(pluginID: "p") != .stopped)

        try await server.start()
        #expect(server.isRunning)
        await server.stop()
        #expect(!server.isRunning)
    }

    @Test("路由表支持整体清空")
    func registryRemoveAll() {
        let registry = WebRouteRegistry()
        registry.register([WebRoute(id: "a", method: .get, path: "/a") { _ in .text("a") }], forPlugin: "p")
        registry.register(
            [
                WebRoute(id: "b", method: .get, path: "/b") { _ in .text("b") },
                WebRoute(id: "c", method: .get, path: "/c") { _ in .text("c") },
            ],
            forPlugin: "q"
        )
        #expect(registry.routeCount == 3)
        #expect(Set(registry.pluginIDs) == ["p", "q"])

        registry.removeAll()
        #expect(registry.routeCount == 0)
        #expect(registry.pluginIDs.isEmpty)
        #expect(registry.snapshot().isEmpty)
        #expect(registry.summaries().isEmpty)

        // 清空一个已空的表是安全的。
        registry.removeAll()
        #expect(registry.routeCount == 0)
    }

    @Test("注销从未注册的插件是安全的")
    func registryUnregisterUnknownPlugin() {
        let registry = WebRouteRegistry()
        registry.unregister(pluginID: "ghost")
        #expect(registry.routeCount == 0)
    }
}

// MARK: - Default Implementation Extras

@Suite("DefaultWebServerProviding 补充")
@MainActor
struct DefaultWebServerProvidingCoverageTests {
    private final class EventBox: @unchecked Sendable {
        private let lock = NSLock()
        private var events: [WebServerEvent] = []

        func append(_ event: WebServerEvent) {
            lock.lock()
            events.append(event)
            lock.unlock()
        }

        var all: [WebServerEvent] {
            lock.lock()
            defer { lock.unlock() }
            return events
        }
    }

    @Test("观察者句柄可重复取消且取消后不再收到事件")
    func observerHandleCancellation() {
        let box = EventBox()
        let server = DefaultWebServerProviding(port: 1234)
        let handle = server.addWebServerObserver { box.append($0) }

        server.register([WebRoute(id: "a", method: .get, path: "/a") { _ in .text("a") }], forPlugin: "p")
        #expect(box.all.count == 1)

        handle.cancel()
        // 重复取消走已取消分支，是幂等安全的。
        handle.cancel()
        handle.cancel()

        server.unregister(pluginID: "p")
        #expect(box.all.count == 1)
    }

    @Test("路由处理器收到完整的请求上下文")
    func handlerReceivesFullRequest() async throws {
        let server = DefaultWebServerProviding()
        server.register(
            [WebRoute(id: "theme.get", method: .get, path: "/api/theme/:id", description: "Get theme") { request in
                let id = try request.requirePathParameter("id")
                let q = try request.requireQueryParameter("q")
                let header = request.headers["x-api-key"] ?? "none"
                let body = String(data: request.body, encoding: .utf8) ?? ""
                return .text("\(request.method.rawValue)|\(request.path)|\(id)|\(q)|\(header)|\(body)")
            }],
            forPlugin: "theme"
        )

        let response = try await server.handle(
            WebRouteRequest(
                method: .get,
                path: "/api/theme/dark",
                queryParameters: ["q": "lumi"],
                headers: ["x-api-key": "k"],
                body: Data("payload".utf8)
            )
        )
        #expect(response.statusCode == 200)
        #expect(String(data: response.body, encoding: .utf8) == "GET|/api/theme/dark|dark|lumi|k|payload")
    }

    @Test("段数不同的路径不匹配")
    func rejectsDifferentSegmentCount() async throws {
        let server = DefaultWebServerProviding()
        server.register(
            [WebRoute(id: "a", method: .get, path: "/api/theme/:id") { _ in .text("a") }],
            forPlugin: "theme"
        )

        let short = try await server.handle(WebRouteRequest(method: .get, path: "/api/theme"))
        #expect(short.statusCode == 404)

        let long = try await server.handle(WebRouteRequest(method: .get, path: "/api/theme/dark/extra"))
        #expect(long.statusCode == 404)

        let literalMismatch = try await server.handle(WebRouteRequest(method: .get, path: "/api/other/dark"))
        #expect(literalMismatch.statusCode == 404)
    }

    @Test("未命中时默认端口与初始状态")
    func initialState() {
        let server = DefaultWebServerProviding()
        #expect(server.port == 8765)
        #expect(!server.isRunning)
        #expect(server.onActivity == nil)
    }
}
