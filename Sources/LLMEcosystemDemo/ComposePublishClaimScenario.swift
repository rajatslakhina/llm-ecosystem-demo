import ComposeClaimKit
import ComposePublishClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-second scenario's turns bill against.
extension ProviderIdentifier {
    static let composePublishHost = ProviderIdentifier("publish-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-second scenario: what an answer says about publishing ports with Docker Compose,
    /// checked against Docker Compose 2.32.4 and Engine 27.4.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows `web` on
    /// `"127.0.0.1:8080:80"` and a DNS server on `"53:53"`, and asks for three copies of `web` the user can open from
    /// a phone. The first answer says the replicas share host port 8080 behind Docker's load balancing, that the phone
    /// can still connect through the loopback binding, and that `"53:53"` publishes TCP and UDP;
    /// `ComposePublishClaimKit` flags all three, and the rewrite (a host range, `/udp` and `/tcp` entries) holds. The
    /// follow-up asks how to apply a port change and test with `docker compose run`: the answer says `restart` picks up
    /// the new mapping and `run` publishes the service's ports, both wrong; after the feedback it uses `up -d` and
    /// `--service-ports`. `ComposeClaimKit`, which owns mapping sides and addresses, reads answer 1 and stays quiet: no
    /// second note for the same answer. One `PublishLedger` reviews the conversation.
    static func runComposePublishClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composePublishHost,
                                                                     script: publishScript)])
            let ledger = PublishLedger()
            let question = "I want three copies of `web` that I can open from my phone. Here's my compose file:\n"
                + publishFile
            print("[publish scenario] user: \(flatPublish(question))")
            let first = try await publishTurn(question, router: router, meter: meter)
            print("[publish scenario] answer 1: \(flatPublish(first))")
            print("[publish scenario] ComposeClaimKit on answer 1: "
                + ComposeClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printPublishFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await publishTurn(repair, router: router, meter: meter)
            print("[publish scenario] answer 2 (after the feedback): \(flatPublish(second))")
            printPublishFindings(await ledger.review(second, context: question))

            let followUp = "I changed `web` to `\"9090-9092:80\"` in the compose file. How do I apply that, and can I "
                + "test one copy with `docker compose run`?"
            print("[publish scenario] user: \(followUp)")
            let third = try await publishTurn(followUp, router: router, meter: meter)
            print("[publish scenario] answer 3: \(flatPublish(third))")
            let applied = await ledger.review(third, context: followUp)
            printPublishFindings(applied)

            let retry = followUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await publishTurn(retry, router: router, meter: meter)
            print("[publish scenario] answer 4 (after the feedback): \(flatPublish(fourth))")
            printPublishFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[publish scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[publish scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[publish scenario] FAILED: \(error)")
        }
    }

    private static func flatPublish(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printPublishFindings(_ report: PublishReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[publish scenario]   \(flatPublish(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[publish scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let publishFile = """
    ```yaml
    services:
      web:
        image: nginx:1.27
        ports:
          - "127.0.0.1:8080:80"
      dns:
        image: coredns/coredns:1.12.0
        ports:
          - "53:53"
    ```
    """

    private static let publishScript = [
        """
        Run `docker compose up -d --scale web=3`: the replicas share host port 8080 and Docker load-balances \
        between them. Because of the `127.0.0.1:8080:80` binding, your phone on the same Wi-Fi can still connect. \
        `"53:53"` publishes both TCP and UDP, so DNS queries get through.
        """,
        """
        Only one container can hold a host port, so with `"127.0.0.1:8080:80"` the second replica fails with \
        "port is already allocated". Use a range instead:
        ```yaml
        services:
          web:
            image: nginx:1.27
            ports:
              - "8080-8082:80"
          dns:
            image: coredns/coredns:1.12.0
            ports:
              - "53:53/udp"
              - "53:53/tcp"
        ```
        Each replica takes one free port from the range. `127.0.0.1:8080:80` is reachable only from the host \
        itself, while `8080-8082:80` binds all interfaces, so your phone can connect. Without a suffix an entry is \
        TCP only, which is why `dns` now lists `/udp` and `/tcp`.
        """,
        """
        Run `docker compose restart web`; it picks up the new port mapping from the compose file. For a quick \
        test, `docker compose run web` publishes the service's ports, same as `up`.
        """,
        """
        Run `docker compose up -d`: it sees the changed `ports:` and recreates `web` with the new mapping, while \
        `docker compose restart` keeps the old one. `docker compose run` doesn't publish the service's ports \
        unless you pass `--service-ports`, so use `docker compose run --service-ports web`.
        """
    ]

    private static func publishTurn(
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
