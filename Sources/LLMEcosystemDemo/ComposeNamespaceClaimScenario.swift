import ComposeClaimKit
import ComposeKernelClaimKit
import ComposeNamespaceClaimKit
import ComposeNetworkClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-thirty-second scenario's turns bill against.
extension ProviderIdentifier {
    static let composeNamespaceHost = ProviderIdentifier("compose-namespace-host")
}

extension EcosystemDemo {
    /// The hundred-and-thirty-second scenario: what an answer says about a Docker Compose service's `pid:`, `ipc:`,
    /// `uts:` and `cgroup:` keys, checked against 70 cases measured on Docker Compose 2.32.4 and Engine 27.4 (a probe
    /// in each service compared its `/proc/self/ns/*` inodes with the donor's and the Docker host's, and lifecycle
    /// cases restarted, stopped and recreated the donor).
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. A team adds a `py-spy` profiler sidecar
    /// that must see an API's processes and a video worker that shares the API's `/dev/shm`. The first answer says
    /// `pid: "service:api"` shares the API's network too, gives the video worker `ipc: "service:api"` without
    /// `ipc: shareable` on the API (it fails to start) and says its own `shm_size: 1g` sizes its `/dev/shm`;
    /// `ComposeNamespaceClaimKit` flags all three, and the rewrite holds. The follow-up asks whether
    /// `--force-recreate api` keeps the profiler working and whether `docker compose config` catches a bad `pid:`
    /// value: the answer says yes to both, both are wrong, and the rewrite holds. `ComposeClaimKit`,
    /// `ComposeNetworkClaimKit` and `ComposeKernelClaimKit` read the wrong answers and stay quiet: no second note for
    /// the same answer. One `NamespaceLedger` reviews it all.
    static func runComposeNamespaceClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeNamespaceHost,
                                                                     script: composeNamespaceScript)])
            let ledger = NamespaceLedger()
            print("[compose-namespace scenario] user: \(flatNamespace(composeNamespaceQuestion))")
            let first = try await composeNamespaceTurn(composeNamespaceQuestion, router: router, meter: meter)
            print("[compose-namespace scenario] answer 1: \(flatNamespace(first))")
            printNamespaceNeighbours(first, context: composeNamespaceQuestion)
            let report = await ledger.review(first, context: composeNamespaceQuestion)
            printNamespaceFindings(report)

            let repair = composeNamespaceQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeNamespaceTurn(repair, router: router, meter: meter)
            print("[compose-namespace scenario] answer 2 (after the feedback): \(flatNamespace(second))")
            printNamespaceFindings(await ledger.review(second, context: composeNamespaceQuestion))

            print("[compose-namespace scenario] user: \(flatNamespace(composeNamespaceFollowUp))")
            let third = try await composeNamespaceTurn(composeNamespaceFollowUp, router: router, meter: meter)
            print("[compose-namespace scenario] answer 3: \(flatNamespace(third))")
            printNamespaceNeighbours(third, context: composeNamespaceFollowUp)
            let applied = await ledger.review(third, context: composeNamespaceFollowUp)
            printNamespaceFindings(applied)

            let retry = composeNamespaceFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeNamespaceTurn(retry, router: router, meter: meter)
            print("[compose-namespace scenario] answer 4 (after the feedback): \(flatNamespace(fourth))")
            printNamespaceFindings(await ledger.review(fourth, context: composeNamespaceFollowUp))
            let statistics = await ledger.statistics
            print("[compose-namespace scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-namespace scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-namespace scenario] FAILED: \(error)")
        }
    }

    private static func flatNamespace(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printNamespaceNeighbours(_ answer: String, context: String) {
        let compose = ComposeClaimChecker().check(answer, context: context).verdict.rawValue
        let network = NetworkClaimChecker().check(answer, context: context).verdict.rawValue
        let kernel = KernelClaimChecker().check(answer, context: context).verdict.rawValue
        print("[compose-namespace scenario] ComposeClaimKit: \(compose); ComposeNetworkClaimKit: \(network); "
            + "ComposeKernelClaimKit: \(kernel)")
    }

    private static func printNamespaceFindings(_ report: NamespaceReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-namespace scenario]   \(flatNamespace(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-namespace scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeNamespaceQuestion = """
    We want a `py-spy` profiler sidecar that can see our API's processes and scrape its metrics on \
    `localhost:9100`, and a video worker that shares the API's `/dev/shm` for frames. How should the `compose.yaml` \
    wire them?
    """

    private static let composeNamespaceFollowUp = """
    If we redeploy the API with `docker compose up -d --force-recreate api`, does the profiler keep working? And \
    does `docker compose config` catch a bad `pid:` value before we push?
    """

    private static let composeNamespaceScript = [
        """
        Give the profiler sidecar `pid: "service:api"`: it shares the API's network too, so it can scrape \
        `localhost:9100`. The video worker joins with `ipc: "service:api"`.

        ```yaml
        services:
          api:
            image: myorg/api:2.3
          profiler:
            image: myorg/py-spy:0.4
            pid: "service:api"
          video:
            image: myorg/frames:1.1
            ipc: "service:api"
            shm_size: 1g
        ```

        `shm_size: 1g` on the video sidecar with `ipc: "service:api"` gives it a 1 GB `/dev/shm`.
        """,
        """
        `pid: "service:api"` doesn't share the network, so the profiler sidecar reaches the metrics at `api:9100` \
        instead. `ipc: "service:api"` needs `ipc: shareable` on the API, and the size of `/dev/shm` comes from the \
        API: `shm_size` on the video sidecar with `ipc: "service:api"` is ignored.

        ```yaml
        services:
          api:
            image: myorg/api:2.3
            ipc: shareable
            shm_size: 1g
          profiler:
            image: myorg/py-spy:0.4
            pid: "service:api"
          video:
            image: myorg/frames:1.1
            ipc: "service:api"
        ```

        With `pid: "service:api"`, the profiler sidecar sees the API's processes.
        """,
        """
        Yes: `--force-recreate api` recreates the profiler sidecar too, so it keeps sharing the new API's PID \
        namespace. And `docker compose config` catches a bad `pid:` value such as `pid: shared`, so CI stops it.
        """,
        """
        No: `--force-recreate api` leaves the profiler sidecar exited, because it was in the old API's PID \
        namespace; run a plain `docker compose up -d` afterwards. `docker compose config` passes `pid: shared`; only \
        creating the container fails.
        """
    ]

    private static func composeNamespaceTurn(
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
