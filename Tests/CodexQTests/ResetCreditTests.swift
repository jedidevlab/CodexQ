import Foundation
import Testing
@testable import CodexQ

struct ResetCreditDecodingTests {
    @Test("独立明细请求携带当前 ChatGPT 账户范围")
    func resetCreditDetailsRequestUsesAccountScope() throws {
        let auth = #"""
        {
          "tokens": {
            "access_token": "test-token",
            "account_id": "workspace-123"
          }
        }
        """#.data(using: .utf8)!

        let request = try ResetCreditDetailsClient.makeRequest(authData: auth)

        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-token")
        #expect(request.value(forHTTPHeaderField: "ChatGPT-Account-ID") == "workspace-123")
    }

    @Test("独立明细请求使用五秒超时避免阻塞额度刷新")
    func resetCreditDetailsRequestUsesShortTimeout() throws {
        let auth = #"""
        {
          "tokens": {
            "access_token": "test-token"
          }
        }
        """#.data(using: .utf8)!

        let request = try ResetCreditDetailsClient.makeRequest(authData: auth)

        #expect(request.timeoutInterval == 5)
    }

    @Test("FedRAMP 工作区的独立明细请求携带路由标记")
    func resetCreditDetailsRequestUsesFedRAMPRoute() throws {
        let claims = #"""
        {
          "https://api.openai.com/auth": {
            "chatgpt_account_is_fedramp": true
          }
        }
        """#.data(using: .utf8)!
        let payload = claims.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let auth = try JSONSerialization.data(withJSONObject: [
            "tokens": [
                "access_token": "test-token",
                "id_token": "header.\(payload).signature"
            ]
        ])

        let request = try ResetCreditDetailsClient.makeRequest(authData: auth)

        #expect(request.value(forHTTPHeaderField: "X-OpenAI-Fedramp") == "true")
    }

    @Test("独立接口的 snake_case 明细可转换为现有重置模型")
    func decodesResetCreditDetailsFallback() throws {
        let json = #"""
        {
          "available_count": 1,
          "total_earned_count": 1,
          "credits": [{
            "id": "credit-1",
            "reset_type": "codex_rate_limits",
            "status": "available",
            "title": "Full reset",
            "expires_at": "2026-07-27T00:00:00.000000Z"
          }]
        }
        """#.data(using: .utf8)!

        let response = try JSONDecoder().decode(
            RateLimitResetCreditDetailsResponse.self,
            from: json
        )
        let credit = try #require(response.summary.credits?.first)

        #expect(response.summary.availableCount == 1)
        #expect(credit.resetType == "codexRateLimits")
        #expect(credit.status == "available")
        #expect(credit.title == "Full reset")
        #expect(credit.expiresAt == Date(timeIntervalSince1970: 1_785_110_400))
    }

    @Test("codex 专用额度窗口不完整时回退到顶层额度窗口")
    func fallsBackWhenCodexLimitGroupIsIncomplete() throws {
        let json = #"""
        {
          "rateLimits": {
            "primary": {"usedPercent": 6, "windowDurationMins": 300},
            "secondary": {"usedPercent": 1, "windowDurationMins": 10080}
          },
          "rateLimitsByLimitId": {
            "codex": {
              "primary": {"usedPercent": 9, "windowDurationMins": 300}
            }
          }
        }
        """#.data(using: .utf8)!

        let response = try JSONDecoder().decode(RateLimitsResponse.self, from: json)
        let snapshot = try #require(response.quotaSnapshot)
        let fiveHour = try #require(snapshot.fiveHour)

        #expect(fiveHour.usedPercent == 6)
        #expect(snapshot.weekly?.usedPercent == 1)
    }

    @Test("额度响应解析可用次数和重置明细")
    func decodesResetCreditSummary() throws {
        let json = #"""
        {
          "rateLimits": {
            "primary": {"usedPercent": 6, "windowDurationMins": 300, "resetsAt": 1783663386},
            "secondary": {"usedPercent": 1, "windowDurationMins": 10080, "resetsAt": 1784250186}
          },
          "rateLimitResetCredits": {
            "availableCount": 2,
            "credits": [{
              "id": "credit-1",
              "resetType": "codexRateLimits",
              "status": "available",
              "title": "Full reset (Weekly + 5 hr)",
              "expiresAt": 1785109996,
              "grantedAt": 1782517996
            }]
          }
        }
        """#.data(using: .utf8)!

        let response = try JSONDecoder().decode(RateLimitsResponse.self, from: json)
        let snapshot = try #require(response.quotaSnapshot)

        #expect(snapshot.resetCredits?.availableCount == 2)
        #expect(snapshot.resetCredits?.credits?.first?.title == "Full reset (Weekly + 5 hr)")
        #expect(snapshot.resetCredits?.credits?.first?.expiresAt
            == Date(timeIntervalSince1970: 1_785_109_996))
    }

    @Test("旧缓存缺少重置字段时仍可解析")
    func decodesLegacySnapshotWithoutResetCredits() throws {
        let json = #"{"fiveHour":{"usedPercent":6,"resetsAt":null,"durationMinutes":300},"weekly":{"usedPercent":1,"resetsAt":null,"durationMinutes":10080}}"#.data(using: .utf8)!
        let snapshot = try JSONDecoder().decode(QuotaSnapshot.self, from: json)

        #expect(snapshot.resetCredits == nil)
    }

    @Test("额度响应缺少或返回空重置信息时保持兼容")
    func decodesMissingAndNullResetCredits() throws {
        let withoutField = #"{"rateLimits":{"primary":{"usedPercent":6,"windowDurationMins":300},"secondary":{"usedPercent":1,"windowDurationMins":10080}}}"#.data(using: .utf8)!
        let withNull = #"{"rateLimits":{"primary":{"usedPercent":6,"windowDurationMins":300},"secondary":{"usedPercent":1,"windowDurationMins":10080}},"rateLimitResetCredits":null}"#.data(using: .utf8)!

        for json in [withoutField, withNull] {
            let response = try JSONDecoder().decode(RateLimitsResponse.self, from: json)
            #expect(response.quotaSnapshot?.resetCredits == nil)
        }
    }

    @Test("服务端仅返回周限额时仍可解析")
    func decodesWeeklyOnlyRateLimitsResponse() throws {
        let json = #"{"rateLimits":{"limitId":"codex","primary":{"usedPercent":1,"windowDurationMins":10080,"resetsAt":1784508437},"secondary":null}}"#.data(using: .utf8)!

        let response = try JSONDecoder().decode(RateLimitsResponse.self, from: json)
        let snapshot = try #require(response.quotaSnapshot)

        #expect(snapshot.fiveHour == nil)
        #expect(snapshot.weekly?.usedPercent == 1)
    }

    @Test("缺少周限额的响应仍视为无效")
    func rejectsResponseWithoutWeeklyWindow() throws {
        let json = #"{"rateLimits":{"primary":{"usedPercent":6,"windowDurationMins":300}}}"#.data(using: .utf8)!

        let response = try JSONDecoder().decode(RateLimitsResponse.self, from: json)

        #expect(response.quotaSnapshot == nil)
    }

    @Test("只展示 available 状态但保留权威次数")
    func filtersAvailableDetailsWithoutChangingCount() {
        let summary = ResetCreditsSummary(
            availableCount: 3,
            credits: [
                ResetCredit(
                    id: "a",
                    resetType: "codexRateLimits",
                    status: "available",
                    title: nil,
                    expiresAt: nil
                ),
                ResetCredit(
                    id: "b",
                    resetType: "codexRateLimits",
                    status: "redeemed",
                    title: nil,
                    expiresAt: nil
                )
            ]
        )

        #expect(summary.availableCount == 3)
        #expect(summary.availableCredits.map(\.id) == ["a"])
    }
}

struct ResetCreditPresentationTests {
    @Test("展示内容优先使用后端标题并格式化到期日")
    func presentsBackendTitleAndExpiry() throws {
        let expiry = Date(timeIntervalSince1970: 1_784_260_800)
        let summary = ResetCreditsSummary(
            availableCount: 1,
            credits: [
                ResetCredit(
                    id: "a",
                    resetType: "codexRateLimits",
                    status: "available",
                    title: "Full reset",
                    expiresAt: expiry
                )
            ]
        )
        let presentation = ResetCreditPresentation(
            summary: summary,
            timeZone: TimeZone(secondsFromGMT: 8 * 60 * 60)!
        )

        #expect(presentation.countText == "可用 1 次")
        #expect(presentation.rows.first?.title == "Full reset")
        #expect(presentation.rows.first?.detail == "将于 7/17 12:00 到期")
    }

    @Test("标题缺失时使用中文兜底")
    func fallsBackWhenTitleIsMissing() {
        let known = ResetCredit(
            id: "a",
            resetType: "codexRateLimits",
            status: "available",
            title: nil,
            expiresAt: nil
        )
        let unknown = ResetCredit(
            id: "b",
            resetType: "unknown",
            status: "available",
            title: "  ",
            expiresAt: nil
        )
        let presentation = ResetCreditPresentation(
            summary: ResetCreditsSummary(
                availableCount: 2,
                credits: [known, unknown]
            )
        )

        #expect(presentation.rows.map(\.title) == ["完整额度重置", "额度重置"])
        #expect(presentation.rows.allSatisfy { $0.detail == "无到期时间" })
    }

    @Test("空状态区分无可用次数与无明细")
    func distinguishesEmptyStates() {
        #expect(ResetCreditPresentation(
            summary: ResetCreditsSummary(availableCount: 0, credits: [])
        ).emptyMessage == "暂无可用重置")
        #expect(ResetCreditPresentation(
            summary: ResetCreditsSummary(availableCount: 2, credits: nil)
        ).emptyMessage == "暂无详细信息")
    }
}

struct ResetCreditUISafetyTests {
    @Test("限额重置界面不接入消耗操作")
    func resetCreditUIContainsNoConsumeAction() throws {
        let source = try String(
            contentsOfFile: "Sources/CodexQ/Views/ResetCreditsSection.swift",
            encoding: .utf8
        )

        #expect(!source.contains("rateLimitResetCredit/consume"))
        #expect(!source.contains("使用重置"))
    }

    @Test("重置标题与到期时间同行并右对齐")
    func resetCreditRowKeepsExpiryAlongsideTitle() throws {
        let source = try String(
            contentsOfFile: "Sources/CodexQ/Views/ResetCreditsSection.swift",
            encoding: .utf8
        )

        #expect(source.contains("HStack(alignment: .firstTextBaseline, spacing: 8)"))
        #expect(source.contains(".layoutPriority(1)"))
        #expect(source.contains("Spacer(minLength: 8)"))
        #expect(source.contains(".fixedSize(horizontal: true, vertical: false)"))
        #expect(source.contains(".padding(.top, 6)"))
        #expect(source.contains("row.id == presentation.rows.last?.id ? 2 : 6"))
    }

    @Test("重置记录下方与分割线保持紧凑间距")
    func resetCreditRowUsesCompactBottomSpacing() throws {
        let source = try String(
            contentsOfFile: "Sources/CodexQ/Views/ResetCreditsSection.swift",
            encoding: .utf8
        )

        #expect(source.contains(".padding(.top, 6)"))
        #expect(source.contains("row.id == presentation.rows.last?.id ? 2 : 6"))
        #expect(!source.contains(".padding(.vertical, 1)"))
        #expect(!source.contains(".padding(.top, 5)"))
    }

    @Test("重置展开状态由弹窗持有以便关闭时复位")
    func resetCreditExpansionUsesExternalBinding() throws {
        let sectionSource = try String(
            contentsOfFile: "Sources/CodexQ/Views/ResetCreditsSection.swift",
            encoding: .utf8
        )
        let popoverSource = try String(
            contentsOfFile: "Sources/CodexQ/Views/QuotaPopoverView.swift",
            encoding: .utf8
        )

        #expect(sectionSource.contains("@Binding var isExpanded: Bool"))
        #expect(!sectionSource.contains("@State private var isExpanded"))
        #expect(popoverSource.contains("isExpanded: $isResetCreditsExpanded"))
    }

}
