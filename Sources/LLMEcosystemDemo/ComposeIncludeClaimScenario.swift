import ComposeIncludeClaimKit
import ComposeMergeClaimKit
import ComposeProjectClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-sixth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeIncludeHost = ProviderIdentifier("compose-include-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-sixth scenario: what an answer says about Docker Compose's top-level `include:`, checked
    /// against 53 cases measured on Docker Compose 2.32.4.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. A team splits its compose file with
    /// `include:`; the payments team owns `payments/compose.yaml` and `payments/.env`. The first answer says the root
    /// file's definition of `api` takes precedence over the included one and that a missing team file is skipped;
    /// `ComposeIncludeClaimKit` flags both (a redefinition conflicts; a missing include stops Compose), and the
    /// rewrite holds. The follow-up asks about variables: the answer says `payments/.env` reaches the root file and
    /// overrides the project's `.env`; both are wrong, and the rewrite holds. `ComposeMergeClaimKit` (how `-f` files
    /// merge) and `ComposeProjectClaimKit` (project names and `.env` placement) read the wrong answers and stay quiet:
    /// no second note for the same answer. One `IncludeLedger` reviews it all.
    static func runComposeIncludeClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeIncludeHost,
                                                                     script: composeIncludeScript)])
            let ledger = IncludeLedger()
            print("[compose-include scenario] user: \(flatInclude(composeIncludeQuestion))")
            let first = try await composeIncludeTurn(composeIncludeQuestion, router: router, meter: meter)
            print("[compose-include scenario] answer 1: \(flatInclude(first))")
            printIncludeNeighbours(first, context: composeIncludeQuestion)
            let report = await ledger.review(first, context: composeIncludeQuestion)
            printIncludeFindings(report)

            let repair = composeIncludeQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeIncludeTurn(repair, router: router, meter: meter)
            print("[compose-include scenario] answer 2 (after the feedback): \(flatInclude(second))")
            printIncludeFindings(await ledger.review(second, context: composeIncludeQuestion))

            print("[compose-include scenario] user: \(flatInclude(composeIncludeFollowUp))")
            let third = try await composeIncludeTurn(composeIncludeFollowUp, router: router, meter: meter)
            print("[compose-include scenario] answer 3: \(flatInclude(third))")
            printIncludeNeighbours(third, context: composeIncludeFollowUp)
            let applied = await ledger.review(third, context: composeIncludeFollowUp)
            printIncludeFindings(applied)

            let retry = composeIncludeFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeIncludeTurn(retry, router: router, meter: meter)
            print("[compose-include scenario] answer 4 (after the feedback): \(flatInclude(fourth))")
            printIncludeFindings(await ledger.review(fourth, context: composeIncludeFollowUp))
            let statistics = await ledger.statistics
            print("[compose-include scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-include scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-include scenario] FAILED: \(error)")
        }
    }

    private static func flatInclude(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printIncludeNeighbours(_ answer: String, context: String) {
        let merge = MergeClaimChecker().check(answer, context: context).verdict.rawValue
        let project = ProjectClaimChecker().check(answer, context: context).verdict.rawValue
        print("[compose-include scenario] ComposeMergeClaimKit: \(merge); ComposeProjectClaimKit: \(project)")
    }

    private static func printIncludeFindings(_ report: IncludeReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-include scenario]   \(flatInclude(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-include scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeIncludeQuestion = """
    We split our root `compose.yaml` with the top-level `include:`; the payments team owns `payments/compose.yaml` \
    and `payments/.env`. How do I change the `api` service they define from the root, and what happens if a team \
    file goes missing?
    """

    private static let composeIncludeFollowUp = """
    Can the root `compose.yaml` use `${PAY_TAG}` from `payments/.env`, and which value wins if our root `.env` sets \
    `PAY_TAG` too?
    """

    private static let composeIncludeScript = [
        """
        Redefine `api` in your root `compose.yaml`: the main file's definition takes precedence over the included \
        one. A missing team file is no problem either, because if an included file is missing, Compose silently \
        skips it.
        """,
        """
        Defining `api` again in the root file makes Compose stop with a conflict error. A `compose.override.yaml` \
        next to your root `compose.yaml` can modify services that come from an included file, so put the change \
        there. If an included file doesn't exist, Compose fails with an error, so keep every team file in the repo.
        """,
        """
        Yes: the variables in `payments/.env` are also available in the main compose file. If both set `PAY_TAG`, \
        the included `.env` overrides the project's `.env`.
        """,
        """
        No: the included file's `.env` only applies to the included file, so the root file needs `PAY_TAG` in its own \
        `.env`. For `${PAY_TAG}` inside `payments/compose.yaml`, the project's `.env` takes precedence over the \
        included `.env`, and the shell beats both.
        """
    ]

    private static func composeIncludeTurn(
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
