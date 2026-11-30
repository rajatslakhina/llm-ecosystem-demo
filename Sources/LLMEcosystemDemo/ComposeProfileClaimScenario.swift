import ComposeProfileClaimKit
import ComposeSecretClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-seventeenth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeProfileHost = ProviderIdentifier("compose-profile-host")
}

extension EcosystemDemo {
    /// The hundred-and-seventeenth scenario: what an answer says compose `profiles` start, checked against what
    /// Docker Compose 2.32.4 does with the conversation's file.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows `web` (no
    /// profiles), `db` in profile `dev`, and `adminer` in profile `debug` depending on `db`. The first answer says
    /// `docker compose --profile debug up` starts `adminer`, that `--profile debug` starts only the `debug` services
    /// and that compose enables the profiles of dependencies; `ComposeProfileClaimKit` flags all three (compose
    /// refuses that command), and the rewrite holds. The follow-up asks for both profiles at once: the answer puts
    /// `--profile dev,debug` in a shell block and says the flag takes a comma-separated list, both wrong; after the
    /// feedback it repeats the flag. `ComposeSecretClaimKit` reads the same answers and stays quiet. One
    /// `ProfileLedger` reviews the conversation.
    static func runComposeProfileClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeProfileHost,
                                                                     script: composeProfileScript)])
            let ledger = ProfileLedger()
            let question = "How do I start `adminer`?\n" + composeProfileFile
            print("[profile scenario] user: \(flatProfile(question))")
            let first = try await composeProfileTurn(question, router: router, meter: meter)
            print("[profile scenario] answer 1: \(flatProfile(first))")
            let secretView = SecretClaimChecker().check(first, context: question)
            print("[profile scenario] ComposeSecretClaimKit on answer 1: \(secretView.verdict.rawValue)")
            let report = await ledger.review(first, context: question)
            printProfileFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeProfileTurn(repair, router: router, meter: meter)
            print("[profile scenario] answer 2 (after the feedback): \(flatProfile(second))")
            printProfileFindings(await ledger.review(second, context: question))
            let checker = ProfileClaimChecker()
            for command in ["docker compose up", "docker compose --profile debug up", "docker compose up adminer",
                            "docker compose --profile dev --profile debug up"] {
                print("[profile scenario] \(command) -> \(describe(checker.outcome(of: command, composeFile: yaml)))")
            }

            let followUp = "How do I turn on both profiles in one command?"
            print("[profile scenario] user: \(followUp)")
            let third = try await composeProfileTurn(followUp, router: router, meter: meter)
            print("[profile scenario] answer 3: \(flatProfile(third))")
            print("[profile scenario] ComposeSecretClaimKit on answer 3: "
                + SecretClaimChecker().check(third, context: followUp).verdict.rawValue)
            let comma = await ledger.review(third, context: followUp)
            printProfileFindings(comma)

            let retry = followUp + "\n" + third + "\n" + comma.corrections.joined(separator: " ")
            let fourth = try await composeProfileTurn(retry, router: router, meter: meter)
            print("[profile scenario] answer 4 (after the feedback): \(flatProfile(fourth))")
            printProfileFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[profile scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[profile scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[profile scenario] FAILED: \(error)")
        }
    }

    private static func describe(_ outcome: StartOutcome) -> String {
        switch outcome {
        case let .starts(services): "starts " + services.joined(separator: ", ")
        case let .refused(message): "refused: " + message
        case .unknown: "unknown"
        }
    }

    private static func flatProfile(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printProfileFindings(_ report: ProfileReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[profile scenario]   \(flatProfile(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[profile scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let yaml = """
    services:
      web:
        image: nginx:1.27
      db:
        image: postgres:18
        profiles: [dev]
      adminer:
        image: adminer:4
        profiles: [debug]
        depends_on: [db]
    """

    private static let composeProfileFile = "```yaml\n" + yaml + "\n```"

    private static let composeProfileScript = [
        """
        Run `docker compose --profile debug up` to start `adminer`. `--profile debug` starts only the services in \
        the `debug` profile. Compose also enables the profiles of its dependencies, so `db` is pulled in.
        """,
        """
        `docker compose up` starts `web` and nothing else. Compose never enables the profiles of its dependencies: \
        `docker compose --profile debug up` fails because `db` is only in `dev`. Run `docker compose --profile dev \
        --profile debug up` to start `adminer` with `db`.
        """,
        """
        Pass both names to one flag:
        ```sh
        docker compose --profile dev,debug up
        ```
        `--profile` takes a comma-separated list.
        """,
        """
        `--profile` takes one name, so repeat the flag: `docker compose --profile dev --profile debug up` starts \
        `web`, `db` and `adminer`.
        """
    ]

    private static func composeProfileTurn(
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
