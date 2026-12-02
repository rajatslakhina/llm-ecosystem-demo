import ComposeRestartClaimKit
import Foundation
import HealthcheckClaimKit
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-nineteenth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeRestartHost = ProviderIdentifier("restart-host")
}

extension EcosystemDemo {
    /// The hundred-and-nineteenth scenario: what an answer says about compose restart policies, checked against
    /// Docker Compose 2.32.4, Engine 27.4 and the conversation's file.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows `web` with
    /// `restart: always`, `worker` with `on-failure:3` and `report` with `restart: always` plus a
    /// `deploy.restart_policy` of `on-failure`. The first answer says `worker` comes back when it exits with code 0,
    /// that `docker stop` cannot keep `web` down and that `restart:` takes precedence over `deploy.restart_policy`;
    /// `ComposeRestartClaimKit` flags all three and passes the one claim that holds, and the rewrite holds. The
    /// follow-up asks to cap `web`'s restarts: the answer writes `restart: always:5` and says `docker compose config`
    /// will catch a typo in the policy, both wrong; after the feedback it moves `web` to `on-failure:5`.
    /// `HealthcheckClaimKit`, which owns "Docker restarts an unhealthy container", reads answer 1 and stays quiet: no
    /// second note for the same answer. One `RestartLedger` reviews the conversation.
    static func runComposeRestartClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeRestartHost,
                                                                     script: restartScript)])
            let ledger = RestartLedger()
            let question = "Which of these containers come back on their own?\n" + restartFile
            print("[restart scenario] user: \(flatRestart(question))")
            let first = try await restartTurn(question, router: router, meter: meter)
            print("[restart scenario] answer 1: \(flatRestart(first))")
            print("[restart scenario] HealthcheckClaimKit on answer 1: "
                + HealthClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printRestartFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await restartTurn(repair, router: router, meter: meter)
            print("[restart scenario] answer 2 (after the feedback): \(flatRestart(second))")
            printRestartFindings(await ledger.review(second, context: question))

            let followUp = "Cap `web` at five restarts so a crash loop gives up."
            print("[restart scenario] user: \(followUp)")
            let third = try await restartTurn(followUp, router: router, meter: meter)
            print("[restart scenario] answer 3: \(flatRestart(third))")
            let capped = await ledger.review(third, context: followUp)
            printRestartFindings(capped)

            let retry = followUp + "\n" + third + "\n" + capped.corrections.joined(separator: " ")
            let fourth = try await restartTurn(retry, router: router, meter: meter)
            print("[restart scenario] answer 4 (after the feedback): \(flatRestart(fourth))")
            printRestartFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[restart scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[restart scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[restart scenario] FAILED: \(error)")
        }
    }

    private static func flatRestart(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printRestartFindings(_ report: RestartReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[restart scenario]   \(flatRestart(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[restart scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let restartFile = """
    ```yaml
    services:
      web:
        image: nginx:1.27
        restart: always
      worker:
        build: .
        restart: on-failure:3
      report:
        build: .
        command: ["./nightly-report.sh"]
        restart: always
        deploy:
          restart_policy:
            condition: on-failure
    ```
    """

    private static let restartScript = [
        """
        `worker` comes back when it exits with code 0. If you stop `web` with `docker stop`, `restart: always` brings \
        it back right away. `report` uses `restart: always`, because `restart:` takes precedence over \
        `deploy.restart_policy`. `web` is restarted when it crashes.
        """,
        """
        `worker` is restarted when it crashes, at most three times, and stays stopped after a clean exit. A container \
        stopped with `docker stop` stays stopped, even with `restart: always`. `restart: always` is overridden by \
        `deploy.restart_policy` when both are set, so `report` stays stopped once its script exits with code 0.
        """,
        """
        Add a retry count:
        ```yaml
        services:
          web:
            image: nginx:1.27
            restart: always:5
        ```
        `docker compose config` will catch a typo in the restart policy, so run it first.
        """,
        """
        Only `on-failure` takes a retry count, so `web` needs `on-failure:5`:
        ```yaml
        services:
          web:
            image: nginx:1.27
            restart: on-failure:5
        ```
        With `on-failure`, a container that exits with code 0 stays stopped. In a crash loop Docker backs off, \
        doubling the delay up to a minute.
        """
    ]

    private static func restartTurn(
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
