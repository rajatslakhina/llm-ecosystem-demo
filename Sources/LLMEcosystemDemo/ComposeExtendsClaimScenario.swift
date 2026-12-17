import ComposeDependsOnClaimKit
import ComposeExtendsClaimKit
import ComposeMergeClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-seventh scenario's turns bill against.
extension ProviderIdentifier {
    static let composeExtendsHost = ProviderIdentifier("compose-extends-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-seventh scenario: what an answer says about a Docker Compose service's `extends:`,
    /// checked against 42 cases measured on Docker Compose 2.32.4.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. Several projects reuse an `app`
    /// service from `common/base.yaml` with `extends`. The first answer says the extending service inherits the
    /// base's `depends_on` and that the `.env` next to the base file fills its `${VAR}`s; `ComposeExtendsClaimKit`
    /// flags both (`depends_on` is not inherited; that `.env` is never read), and the rewrite holds. The follow-up
    /// asks about a new `command` and one more variable: the answer says the command is appended and that a local
    /// `environment` replaces the base's; both are wrong, and the rewrite holds. `ComposeMergeClaimKit` (how `-f`
    /// files merge) and `ComposeDependsOnClaimKit` (what `depends_on` waits for) read the wrong answers and stay
    /// quiet: no second note for the same answer. One `ExtendsLedger` reviews it all.
    static func runComposeExtendsClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeExtendsHost,
                                                                     script: composeExtendsScript)])
            let ledger = ExtendsLedger()
            print("[compose-extends scenario] user: \(flatExtends(composeExtendsQuestion))")
            let first = try await composeExtendsTurn(composeExtendsQuestion, router: router, meter: meter)
            print("[compose-extends scenario] answer 1: \(flatExtends(first))")
            printExtendsNeighbours(first, context: composeExtendsQuestion)
            let report = await ledger.review(first, context: composeExtendsQuestion)
            printExtendsFindings(report)

            let repair = composeExtendsQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeExtendsTurn(repair, router: router, meter: meter)
            print("[compose-extends scenario] answer 2 (after the feedback): \(flatExtends(second))")
            printExtendsFindings(await ledger.review(second, context: composeExtendsQuestion))

            print("[compose-extends scenario] user: \(flatExtends(composeExtendsFollowUp))")
            let third = try await composeExtendsTurn(composeExtendsFollowUp, router: router, meter: meter)
            print("[compose-extends scenario] answer 3: \(flatExtends(third))")
            printExtendsNeighbours(third, context: composeExtendsFollowUp)
            let applied = await ledger.review(third, context: composeExtendsFollowUp)
            printExtendsFindings(applied)

            let retry = composeExtendsFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeExtendsTurn(retry, router: router, meter: meter)
            print("[compose-extends scenario] answer 4 (after the feedback): \(flatExtends(fourth))")
            printExtendsFindings(await ledger.review(fourth, context: composeExtendsFollowUp))
            let statistics = await ledger.statistics
            print("[compose-extends scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-extends scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-extends scenario] FAILED: \(error)")
        }
    }

    private static func flatExtends(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printExtendsNeighbours(_ answer: String, context: String) {
        let merge = MergeClaimChecker().check(answer, context: context).verdict.rawValue
        let dependsOn = DependsOnClaimChecker().check(answer, context: context).verdict.rawValue
        print("[compose-extends scenario] ComposeMergeClaimKit: \(merge); ComposeDependsOnClaimKit: \(dependsOn)")
    }

    private static func printExtendsFindings(_ report: ExtendsReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-extends scenario]   \(flatExtends(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-extends scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeExtendsQuestion = """
    Every project's `compose.yaml` reuses the `app` service from `common/base.yaml` with `extends`. Does the \
    extending service get the base's `depends_on: [db]`, and which `.env` fills the `${VAR}`s in the base file?
    """

    private static let composeExtendsFollowUp = """
    `api` extends `app`. I need another start command and one more variable for it. What happens to the base's \
    `command` and `environment`?
    """

    private static let composeExtendsScript = [
        """
        Yes: `extends` copies the whole definition, so the extending service inherits `depends_on` from the base \
        and waits for `db`. The `.env` next to `common/base.yaml` is used to fill the `${VAR}`s in that file.
        """,
        """
        No: `depends_on` is not inherited through `extends`, so declare `depends_on: [db]` on the extending \
        service. A `.env` next to the base file is not read; the base file's `${VAR}`s come from the project's own \
        `.env` and the shell.
        """,
        """
        Set `command` on `api`: it is appended to the base's command. Setting `environment` on the extending \
        service replaces the base's environment entirely, so repeat the variables you still need.
        """,
        """
        Set `command` on `api`: it replaces the base's command, it is not appended. The `environment` maps are \
        merged key by key, so the base's other variables are kept and your value wins for a key both set.
        """
    ]

    private static func composeExtendsTurn(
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
