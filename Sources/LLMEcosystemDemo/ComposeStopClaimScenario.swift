import ComposeRestartClaimKit
import ComposeStopClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twentieth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeStopHost = ProviderIdentifier("stop-host")
}

extension EcosystemDemo {
    /// The hundred-and-twentieth scenario: what an answer says about stopping containers, checked against Docker
    /// Compose 2.32.4, Engine 27.4 and the conversation's file.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows `web` with
    /// `stop_signal: SIGQUIT`, `worker` (a Python process) with `stop_grace_period: 45s` and `db` on postgres. The
    /// first answer says `docker compose down` kills the containers immediately, that `worker` gets the default 10
    /// seconds and that the worker, as PID 1, is terminated by SIGTERM like any other process; `ComposeStopClaimKit`
    /// flags all three and passes the one claim that holds (`web` gets SIGQUIT), and the rewrite holds. The follow-up
    /// asks for two minutes for `db`: the answer writes `stop_grace_period: 2 minutes` and says `docker compose kill`
    /// waits for that grace period too, both wrong; after the feedback it writes `2m` and moves to `docker compose
    /// stop`. `ComposeRestartClaimKit`, which owns whether a stopped container comes back, reads answer 1 and stays
    /// quiet: no second note for the same answer. One `StopLedger` reviews the conversation.
    static func runComposeStopClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeStopHost,
                                                                     script: stopScript)])
            let ledger = StopLedger()
            let question = "Why does `docker compose down` hang with this file?\n" + stopFile
            print("[stop scenario] user: \(flatStop(question))")
            let first = try await stopTurn(question, router: router, meter: meter)
            print("[stop scenario] answer 1: \(flatStop(first))")
            print("[stop scenario] ComposeRestartClaimKit on answer 1: "
                + RestartClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printStopFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await stopTurn(repair, router: router, meter: meter)
            print("[stop scenario] answer 2 (after the feedback): \(flatStop(second))")
            printStopFindings(await ledger.review(second, context: question))

            let followUp = "Give `db` two minutes to flush before it is killed."
            print("[stop scenario] user: \(followUp)")
            let third = try await stopTurn(followUp, router: router, meter: meter)
            print("[stop scenario] answer 3: \(flatStop(third))")
            let slow = await ledger.review(third, context: followUp)
            printStopFindings(slow)

            let retry = followUp + "\n" + third + "\n" + slow.corrections.joined(separator: " ")
            let fourth = try await stopTurn(retry, router: router, meter: meter)
            print("[stop scenario] answer 4 (after the feedback): \(flatStop(fourth))")
            printStopFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[stop scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[stop scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[stop scenario] FAILED: \(error)")
        }
    }

    private static func flatStop(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printStopFindings(_ report: StopReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[stop scenario]   \(flatStop(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[stop scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let stopFile = """
    ```yaml
    services:
      web:
        image: nginx:1.27
        stop_signal: SIGQUIT
      worker:
        build: .
        command: ["python", "worker.py"]
        stop_grace_period: 45s
      db:
        image: postgres:18
    ```
    """

    private static let stopScript = [
        """
        `docker compose down` kills the containers immediately, so `worker` loses its batch. `worker` gets the \
        default 10 seconds before the SIGKILL. Your Python worker runs as PID 1, so SIGTERM terminates it like any \
        other process. `web` gets SIGQUIT.
        """,
        """
        `docker compose down` sends each container its stop signal first and sends SIGKILL only after the grace \
        period. `worker` gets 45 seconds before the SIGKILL. As PID 1, the Python worker ignores SIGTERM unless it \
        installs a handler, so it waits out all 45 seconds; with `init: true`, tini forwards the signal to it.
        """,
        """
        Give `db` two minutes:
        ```yaml
        services:
          db:
            image: postgres:18
            stop_grace_period: 2 minutes
        ```
        `docker compose kill` also waits for that grace period, so either command is safe.
        """,
        """
        Durations need a unit with no space, so `db` gets `2m`:
        ```yaml
        services:
          db:
            image: postgres:18
            stop_grace_period: 2m
        ```
        `docker compose kill` sends SIGKILL right away, so use `docker compose stop` or `down`.
        """
    ]

    private static func stopTurn(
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
