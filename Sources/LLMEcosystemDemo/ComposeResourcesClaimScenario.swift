import ComposeClaimKit
import ComposeResourcesClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit
import UnitClaimKit

/// The identifier the hundred-and-twenty-eighth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeResourcesHost = ProviderIdentifier("compose-limits-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-eighth scenario: what an answer says about a Docker Compose service's resource limits,
    /// checked against 53 cases measured on Docker Compose 2.32.4 and Engine 27.4 (`docker inspect` of each
    /// container's `HostConfig`).
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. An `api` container keeps dying with
    /// exit code 137 on a single host without Swarm. The first answer says `docker compose up` ignores
    /// `deploy.resources.limits` (only Swarm applies it) and that a memory limit turns swap off;
    /// `ComposeResourcesClaimKit` flags both, and the rewrite holds. The follow-up asks about a leftover
    /// `mem_limit: 1g` next to a `512M` deploy limit and a memory reservation: the answer says the deploy value takes
    /// precedence and that the reservation guarantees the memory; both are wrong (different values stop Compose; a
    /// reservation sets nothing aside), and the rewrite holds. `ComposeClaimKit` (ports, substitution, `depends_on`)
    /// and `UnitClaimKit` (unit conversions) read the wrong answers and stay quiet: no second note for the same
    /// answer. One `ResourcesLedger` reviews it all.
    static func runComposeResourcesClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeResourcesHost,
                                                                     script: composeResourcesScript)])
            let ledger = ResourcesLedger()
            print("[compose-resources scenario] user: \(flatResources(composeResourcesQuestion))")
            let first = try await composeResourcesTurn(composeResourcesQuestion, router: router, meter: meter)
            print("[compose-resources scenario] answer 1: \(flatResources(first))")
            printResourcesNeighbours(first, context: composeResourcesQuestion)
            let report = await ledger.review(first, context: composeResourcesQuestion)
            printResourcesFindings(report)

            let repair = composeResourcesQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeResourcesTurn(repair, router: router, meter: meter)
            print("[compose-resources scenario] answer 2 (after the feedback): \(flatResources(second))")
            printResourcesFindings(await ledger.review(second, context: composeResourcesQuestion))

            print("[compose-resources scenario] user: \(flatResources(composeResourcesFollowUp))")
            let third = try await composeResourcesTurn(composeResourcesFollowUp, router: router, meter: meter)
            print("[compose-resources scenario] answer 3: \(flatResources(third))")
            printResourcesNeighbours(third, context: composeResourcesFollowUp)
            let applied = await ledger.review(third, context: composeResourcesFollowUp)
            printResourcesFindings(applied)

            let retry = composeResourcesFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeResourcesTurn(retry, router: router, meter: meter)
            print("[compose-resources scenario] answer 4 (after the feedback): \(flatResources(fourth))")
            printResourcesFindings(await ledger.review(fourth, context: composeResourcesFollowUp))
            let statistics = await ledger.statistics
            print("[compose-resources scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-resources scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-resources scenario] FAILED: \(error)")
        }
    }

    private static func flatResources(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printResourcesNeighbours(_ answer: String, context: String) {
        let compose = ComposeClaimChecker().check(answer, context: context).verdict.rawValue
        let units = UnitClaimChecker().check(answer).verdict.rawValue
        print("[compose-resources scenario] ComposeClaimKit: \(compose); UnitClaimKit: \(units)")
    }

    private static func printResourcesFindings(_ report: ResourcesReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-resources scenario]   \(flatResources(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-resources scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeResourcesQuestion = """
    Our `api` container keeps dying with exit code 137. We run plain `docker compose up` on one host, no Swarm. \
    Where do the memory and CPU caps go, and does a memory limit stop the container from swapping?
    """

    private static let composeResourcesFollowUp = """
    We still have `mem_limit: 1g` next to a `512M` deploy limit, and a 1g memory reservation. Which limit applies, \
    and is the reserved memory set aside for `api`?
    """

    private static let composeResourcesScript = [
        """
        `docker compose up` ignores `deploy.resources.limits`: it only applies in Swarm mode, so set `mem_limit` and \
        `cpus` on the service instead. A memory limit also turns swap off, so the container cannot page out.
        """,
        """
        Plain `docker compose up` applies `deploy.resources.limits`, so put the caps there. A memory limit alone \
        does not turn swap off; set `memswap_limit` equal to the limit if you want no swap.
        """,
        """
        When both are set, `deploy.resources.limits.memory` takes precedence over `mem_limit`, so `api` gets 512M. \
        The memory reservation guarantees `api` that 1g.
        """,
        """
        With different values in `mem_limit` and `deploy.resources.limits.memory`, Compose stops with "can't set \
        distinct values"; keep one of them. A memory reservation is only a soft limit, and nothing is set aside.
        """
    ]

    private static func composeResourcesTurn(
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
