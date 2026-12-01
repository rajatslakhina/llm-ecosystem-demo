import ComposeClaimKit
import ComposeDependsOnClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-eighteenth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeDependsOnHost = ProviderIdentifier("depends-on-host")
}

extension EcosystemDemo {
    /// The hundred-and-eighteenth scenario: what an answer says compose `depends_on` does, checked against Docker
    /// Compose 2.32.4 and the conversation's file.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows `web` waiting for
    /// a `migrate` job (`service_completed_successfully`) and a healthy `db` (`service_healthy`, `restart: true`), and
    /// `worker` with the short form. The first answer says `worker` waits until `db` is healthy, that `restart: true`
    /// restarts `web` when `db` crashes and that Compose skips the finished migration next time;
    /// `ComposeDependsOnClaimKit` flags all three and passes the one claim that holds, and the rewrite holds. The
    /// follow-up asks for a one-minute wait: the answer puts `timeout: 60s` under the dependency and says `condition`
    /// is optional in the long form, both wrong; after the feedback it moves the wait into `db`'s healthcheck.
    /// `ComposeClaimKit`, which owns "`depends_on` waits until ready" and `service_healthy` on a service without a
    /// healthcheck, reads answers 1 and 3: quiet on the first, and on the third it flags that other mistake
    /// (answer 3's `db` has no healthcheck), which this kit leaves to it. One `DependsOnLedger` reviews the
    /// conversation.
    static func runComposeDependsOnClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeDependsOnHost,
                                                                     script: dependsOnScript)])
            let ledger = DependsOnLedger()
            let question = "My app runs a migration first. What do these depends_on settings do?\n" + dependsOnFile
            print("[depends_on scenario] user: \(flatDependsOn(question))")
            let first = try await dependsOnTurn(question, router: router, meter: meter)
            print("[depends_on scenario] answer 1: \(flatDependsOn(first))")
            print("[depends_on scenario] ComposeClaimKit on answer 1: "
                + ComposeClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printDependsOnFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await dependsOnTurn(repair, router: router, meter: meter)
            print("[depends_on scenario] answer 2 (after the feedback): \(flatDependsOn(second))")
            printDependsOnFindings(await ledger.review(second, context: question))

            let followUp = "Write `worker`'s entry so it waits for a healthy `db`, at most about a minute."
            print("[depends_on scenario] user: \(followUp)")
            let third = try await dependsOnTurn(followUp, router: router, meter: meter)
            print("[depends_on scenario] answer 3: \(flatDependsOn(third))")
            print("[depends_on scenario] ComposeClaimKit on answer 3: "
                + ComposeClaimChecker().check(third, context: followUp).verdict.rawValue)
            let timing = await ledger.review(third, context: followUp)
            printDependsOnFindings(timing)

            let retry = followUp + "\n" + third + "\n" + timing.corrections.joined(separator: " ")
            let fourth = try await dependsOnTurn(retry, router: router, meter: meter)
            print("[depends_on scenario] answer 4 (after the feedback): \(flatDependsOn(fourth))")
            printDependsOnFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[depends_on scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[depends_on scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[depends_on scenario] FAILED: \(error)")
        }
    }

    private static func flatDependsOn(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printDependsOnFindings(_ report: DependsOnReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[depends_on scenario]   \(flatDependsOn(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[depends_on scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let dependsOnFile = """
    ```yaml
    services:
      web:
        build: .
        depends_on:
          migrate:
            condition: service_completed_successfully
          db:
            condition: service_healthy
            restart: true
      migrate:
        build: .
        command: ["npm", "run", "migrate"]
        depends_on:
          db:
            condition: service_healthy
      worker:
        build: .
        depends_on: [db]
      db:
        image: postgres:18
        healthcheck:
          test: ["CMD-SHELL", "pg_isready -U postgres"]
          interval: 5s
          retries: 5
    ```
    """

    private static let dependsOnScript = [
        """
        `worker` waits until `db` is healthy, and `web` waits until `migrate` has finished. With `restart: true`, \
        Compose restarts `web` when `db` crashes. Compose also remembers that `migrate` finished and skips it on \
        later `docker compose up` runs.
        """,
        """
        `web` waits until `migrate` has finished. `worker` waits for `db` to start, not for its healthcheck. \
        `docker compose restart db` restarts `web` too. `restart: true` only follows explicit Compose operations. \
        `migrate` runs again on every `docker compose up`.
        """,
        """
        Give the entry a condition and a timeout:
        ```yaml
        services:
          worker:
            build: .
            depends_on:
              db:
                condition: service_healthy
                timeout: 60s
          db:
            image: postgres:18
        ```
        In the long form `condition` is optional and defaults to `service_started`.
        """,
        """
        A dependency takes only `condition`, `required` and `restart`, so the wait goes in `db`'s healthcheck:
        ```yaml
        services:
          worker:
            build: .
            depends_on:
              db:
                condition: service_healthy
          db:
            image: postgres:18
            healthcheck:
              test: ["CMD-SHELL", "pg_isready -U postgres"]
              interval: 5s
              retries: 12
        ```
        With `service_healthy`, if `db` never becomes healthy, `docker compose up` fails.
        """
    ]

    private static func dependsOnTurn(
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
