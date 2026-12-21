import ComposeClaimKit
import ComposeLoggingClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit
import YAMLClaimKit

/// The identifier the hundred-and-twenty-ninth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeLoggingHost = ProviderIdentifier("compose-logs-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-ninth scenario: what an answer says about a Docker Compose service's `logging:` block,
    /// checked against 65 cases measured on Docker Compose 2.32.4 and Engine 27.4 (`docker inspect` of each
    /// container's `LogConfig`, `docker logs` and `docker compose logs`).
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. Container logs filled a VM's disk, and
    /// the team ships them to Graylog with the `gelf` driver. The first answer says Docker rotates `json-file` logs at
    /// 10 MB by default, that `docker logs` stops working with `gelf`, and that `docker compose restart` applies new
    /// log settings; `ComposeLoggingClaimKit` flags all three, and the rewrite holds. The follow-up asks whether
    /// option values need quotes and whether one top-level `logging:` block can cover every service: the answer says
    /// values must be quoted strings and that a top-level block applies to every service; both are wrong (a bare
    /// number is accepted; a top-level `logging:` is refused), and the rewrite holds. `ComposeClaimKit` (ports,
    /// substitution, `depends_on`) and `YAMLClaimKit` (YAML scalars) read the wrong answers and stay quiet: no second
    /// note for the same answer. One `LoggingLedger` reviews it all.
    static func runComposeLoggingClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeLoggingHost,
                                                                     script: composeLoggingScript)])
            let ledger = LoggingLedger()
            print("[compose-logging scenario] user: \(flatLogging(composeLoggingQuestion))")
            let first = try await composeLoggingTurn(composeLoggingQuestion, router: router, meter: meter)
            print("[compose-logging scenario] answer 1: \(flatLogging(first))")
            printLoggingNeighbours(first, context: composeLoggingQuestion)
            let report = await ledger.review(first, context: composeLoggingQuestion)
            printLoggingFindings(report)

            let repair = composeLoggingQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeLoggingTurn(repair, router: router, meter: meter)
            print("[compose-logging scenario] answer 2 (after the feedback): \(flatLogging(second))")
            printLoggingFindings(await ledger.review(second, context: composeLoggingQuestion))

            print("[compose-logging scenario] user: \(flatLogging(composeLoggingFollowUp))")
            let third = try await composeLoggingTurn(composeLoggingFollowUp, router: router, meter: meter)
            print("[compose-logging scenario] answer 3: \(flatLogging(third))")
            printLoggingNeighbours(third, context: composeLoggingFollowUp)
            let applied = await ledger.review(third, context: composeLoggingFollowUp)
            printLoggingFindings(applied)

            let retry = composeLoggingFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeLoggingTurn(retry, router: router, meter: meter)
            print("[compose-logging scenario] answer 4 (after the feedback): \(flatLogging(fourth))")
            printLoggingFindings(await ledger.review(fourth, context: composeLoggingFollowUp))
            let statistics = await ledger.statistics
            print("[compose-logging scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-logging scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-logging scenario] FAILED: \(error)")
        }
    }

    private static func flatLogging(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printLoggingNeighbours(_ answer: String, context: String) {
        let compose = ComposeClaimChecker().check(answer, context: context).verdict.rawValue
        let yaml = YAMLClaimChecker().check(answer).verdict.rawValue
        print("[compose-logging scenario] ComposeClaimKit: \(compose); YAMLClaimKit: \(yaml)")
    }

    private static func printLoggingFindings(_ report: LoggingReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-logging scenario]   \(flatLogging(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-logging scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeLoggingQuestion = """
    Our VM's disk filled with `api` container logs. We run `docker compose up -d` and send the logs to Graylog with \
    the `gelf` driver. How do we cap the logs, and will `docker logs` still work?
    """

    private static let composeLoggingFollowUp = """
    Do we have to quote `max-file: 3`, and can one `logging:` block at the top of the file cover every service?
    """

    private static let composeLoggingScript = [
        """
        Docker rotates `json-file` logs at 10 MB by default, so the `gelf` driver must have filled the disk. With \
        `gelf`, `docker logs` doesn't work anymore. After adding `max-size`, `docker compose restart` applies the new \
        log settings.
        """,
        """
        The default `json-file` driver does not rotate, so set `max-size` and `max-file` on it; the `gelf` driver \
        refuses them. `docker logs` still works with `gelf` thanks to dual logging. After editing `logging:`, \
        `docker compose up -d` recreates the container with the new settings.
        """,
        """
        Log option values must be quoted strings, so write `max-file: "3"`. A top-level `logging:` block applies to \
        every service.
        """,
        """
        Numbers don't need quotes: `max-file: 3` without quotes is accepted. A top-level `logging:` block is \
        refused; an `x-logging` anchor shared by the services works.
        """
    ]

    private static func composeLoggingTurn(
        _ prompt: String,
        router: ProviderRouter,
        meter: TokenMeter
    ) async throws -> String {
        let response = try await LLMSession(router: router).send(prompt)
        await meter.record(
            TokenUsage(promptTokens: prompt.count / 4, completionTokens: response.text.count / 4),
            for: response.providerID.rawValue
        )
        return response.text
    }
}
