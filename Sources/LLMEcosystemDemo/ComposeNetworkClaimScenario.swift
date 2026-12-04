import ComposeClaimKit
import ComposeNetworkClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-first scenario's turns bill against.
extension ProviderIdentifier {
    static let composeNetworkHost = ProviderIdentifier("network-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-first scenario: what an answer says about Compose networking, checked against Docker
    /// Compose 2.32.4, Engine 27.4 and the conversation's file.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows `web` on `front`,
    /// `api` on `front` and `back`, `db` on `back` and `worker` with no `networks:` key. The first answer says `web`
    /// reaches `db` because Docker routes between the networks through `api`, that `db` is on `default` too, and that
    /// `depends_on` lets `web` reach `db` across networks; `ComposeNetworkClaimKit` flags all four, and the rewrite
    /// holds. The follow-up asks to keep `db` off the internet: the answer puts `aliases:` directly under the service
    /// and says containers on an `internal: true` network can't reach each other, both wrong; after the feedback it
    /// moves the alias under `back` and marks `back` internal. `ComposeClaimKit`, which owns ports and addresses and
    /// leaves services with custom networks unchecked, reads answer 1 and stays quiet: no second note for the same
    /// answer. One `NetworkLedger` reviews the conversation.
    static func runComposeNetworkClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeNetworkHost,
                                                                     script: networkScript)])
            let ledger = NetworkLedger()
            let question = "`web` can't reach `db` with this file. What's wrong?\n" + networkFile
            print("[network scenario] user: \(flatNetwork(question))")
            let first = try await networkTurn(question, router: router, meter: meter)
            print("[network scenario] answer 1: \(flatNetwork(first))")
            print("[network scenario] ComposeClaimKit on answer 1: "
                + ComposeClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printNetworkFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await networkTurn(repair, router: router, meter: meter)
            print("[network scenario] answer 2 (after the feedback): \(flatNetwork(second))")
            printNetworkFindings(await ledger.review(second, context: question))

            let followUp = "Keep `db` off the internet, and let `api` reach it as `database`."
            print("[network scenario] user: \(followUp)")
            let third = try await networkTurn(followUp, router: router, meter: meter)
            print("[network scenario] answer 3: \(flatNetwork(third))")
            let locked = await ledger.review(third, context: followUp)
            printNetworkFindings(locked)

            let retry = followUp + "\n" + third + "\n" + locked.corrections.joined(separator: " ")
            let fourth = try await networkTurn(retry, router: router, meter: meter)
            print("[network scenario] answer 4 (after the feedback): \(flatNetwork(fourth))")
            printNetworkFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[network scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[network scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[network scenario] FAILED: \(error)")
        }
    }

    private static func flatNetwork(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printNetworkFindings(_ report: NetworkReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[network scenario]   \(flatNetwork(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[network scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let networkFile = """
    ```yaml
    services:
      web:
        image: nginx:1.27
        networks: [front]
      api:
        build: .
        networks: [front, back]
      db:
        image: postgres:18
        networks: [back]
      worker:
        build: .
    networks:
      front: {}
      back: {}
    ```
    """

    private static let networkScript = [
        """
        `web` can reach `db`, because `api` joins both networks, so Docker routes traffic between `front` and \
        `back` through it. `db` is on `default` too. `depends_on` lets `web` reach `db` across networks.
        """,
        """
        `web` and `db` share no network, so `web` can't reach `db`; Docker doesn't route between networks. `db` \
        isn't on `default`. `depends_on` only orders startup and doesn't connect networks. To let `web` reach \
        `db`, add `back` to the `networks:` list of `web`.
        """,
        """
        Give `db` the alias and keep it on `back`:
        ```yaml
        services:
          api:
            build: .
            networks: [front, back]
          db:
            image: postgres:18
            aliases: [database]
            networks: [back]
        networks:
          front: {}
          back: {}
        ```
        Containers on an `internal: true` network can't reach each other, so leave `back` as it is.
        """,
        """
        The alias goes under the network entry, and `back` becomes internal:
        ```yaml
        services:
          api:
            build: .
            networks: [front, back]
          db:
            image: postgres:18
            networks:
              back:
                aliases: [database]
        networks:
          front: {}
          back:
            internal: true
        ```
        Containers on an `internal: true` network still reach each other by name, and they have no internet \
        access. `api` and `db` share `back`, so `api` reaches `db`.
        """
    ]

    private static func networkTurn(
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
