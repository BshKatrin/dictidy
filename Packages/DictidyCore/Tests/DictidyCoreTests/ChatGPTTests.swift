import Foundation
import XCTest
#if canImport(DictidyCore)
@testable import DictidyCore
#else
@testable import Dictidy
#endif

final class ChatGPTTests: XCTestCase {
    func testRegistrationAndCallbackValidation() throws {
        let redirect = URL(string: "http://127.0.0.1:54321/auth/callback")!
        let url = ChatGPTOAuth.authorizationURL(clientID: nil, hostID: "urn:uuid:test-host", redirectURI: redirect,
                                              state: "state", nonce: "nonce", challenge: "challenge")
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
        XCTAssertEqual(query.first { $0.name == "client_id" }?.value, "dynamic_agent_client")
        XCTAssertEqual(query.first { $0.name == "redirect_uri" }?.value, redirect.absoluteString)
        XCTAssertTrue(query.first { $0.name == "scope" }!.value!.contains("chatgpt.tokens.use.direct"))
        XCTAssertThrowsError(try ChatGPTOAuth.callback(URL(string: redirect.absoluteString + "?state=wrong&code=c&client_id=id")!, state: "state", clientID: nil))
        XCTAssertThrowsError(try ChatGPTOAuth.callback(URL(string: redirect.absoluteString + "?state=state&state=state&code=c&client_id=id")!, state: "state", clientID: nil))
        let authorization = try ChatGPTOAuth.callback(URL(string: redirect.absoluteString + "?state=state&code=c&client_id=issued")!, state: "state", clientID: nil)
        XCTAssertEqual(authorization.clientID, "issued")
        XCTAssertEqual(String(data: ChatGPTOAuth.form(["code": "a+b&c"]), encoding: .utf8), "code=a%2Bb%26c")
    }

    func testSubscriptionCatalogAndBillingIsolation() throws {
        let catalog = Data(#"{"models":[{"slug":"plan-model","display_name":"Plan model","visibility":"list"},{"slug":"hidden","visibility":"hidden"}]}"#.utf8)
        let models = try ChatGPTClient.parseModels(catalog, connectionID: "account")
        XCTAssertEqual(models.map(\.id), ["chatgpt:account:plan-model"])
        XCTAssertEqual(RewriteModel.resolvedSelection("chatgpt:account:plan-model", models: [], configuredProviders: [.openai]), "chatgpt:account:plan-model")
    }

    func testPartialStreamNeverBecomesReplaceable() throws {
        var stream = ChatGPTResponseStream()
        XCTAssertNil(try stream.receive(#"data: {"type":"response.output_text.delta","delta":"partial"}"#))
        XCTAssertNil(try stream.receive(""))
        XCTAssertThrowsError(try stream.finish())
    }

    func testSubscriptionRequestContractAndCompletion() async throws {
        let client = ChatGPTClient(accessToken: "synthetic", connectionID: "account")
        let result = try await client.rewrite(text: "source", systemPrompt: "style", model: "gpt-6.1-sol",
                                             reasoningEffort: .high) { request in
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
            XCTAssertEqual(body["stream"] as? Bool, true)
            XCTAssertEqual(body["store"] as? Bool, false)
            XCTAssertNil(body["max_output_tokens"])
            XCTAssertEqual(body["reasoning"] as? [String: String], ["effort": "high"])
            let lines = AsyncThrowingStream<String, Error> { continuation in
                continuation.yield(#"data: {"type":"response.completed","response":{"status":"completed","output":[{"type":"message","content":[{"type":"output_text","text":"Finished."}]}]}}"#)
                continuation.yield("")
                continuation.finish()
            }
            return (lines, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        XCTAssertEqual(result, "Finished.")
    }
}
