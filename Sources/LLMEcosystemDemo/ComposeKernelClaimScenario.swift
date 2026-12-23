import ComposeClaimKit
import ComposeKernelClaimKit
import ComposeResourcesClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit
import YAMLClaimKit

/// The identifier the hundred-and-thirty-first scenario's turns bill against.
extension ProviderIdentifier {
    static let composeKernelHost = ProviderIdentifier("compose-kernel-host")
}

extension EcosystemDemo {
    /// The hundred-and-thirty-first scenario: what an answer says about a Docker Compose service's `ulimits`, `sysctls`
    /// and `shm_size`, checked against 92 cases measured on Docker Compose 2.32.4 and Engine 27.4 (a probe inside each
    /// container read `/proc/self/limits`, `/proc/sys`, `/dev/shm` and how many children it could fork).
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. A team moves a search stack to Compose:
    /// Elasticsearch wants `vm.max_map_count` and unlimited open files, a PDF renderer runs headless Chrome, and a
    /// gateway forks a worker per connection as root. The first answer says a bare `shm_size: 2048` is 2 GB and that
    /// `nproc` caps the root gateway, and its compose file has `nofile: -1`, `memlock` without `hard` and
    /// `vm.max_map_count` under `sysctls:` (Compose refuses one, the container fails to start on two);
    /// `ComposeKernelClaimKit` flags all five, and the rewrite holds. The follow-up asks whether the entrypoint can
    /// `sysctl -w` and whether `docker compose config` catches a `vm.*` sysctl: the answer says yes to both, both are
    /// wrong, and the rewrite holds. `ComposeClaimKit`, `ComposeResourcesClaimKit` and `YAMLClaimKit` read the wrong
    /// answers and stay quiet: no second note for the same answer. One `KernelLedger` reviews it all.
    static func runComposeKernelClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeKernelHost,
                                                                     script: composeKernelScript)])
            let ledger = KernelLedger()
            print("[compose-kernel scenario] user: \(flatKernel(composeKernelQuestion))")
            let first = try await composeKernelTurn(composeKernelQuestion, router: router, meter: meter)
            print("[compose-kernel scenario] answer 1: \(flatKernel(first))")
            printKernelNeighbours(first, context: composeKernelQuestion)
            let report = await ledger.review(first, context: composeKernelQuestion)
            printKernelFindings(report)

            let repair = composeKernelQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeKernelTurn(repair, router: router, meter: meter)
            print("[compose-kernel scenario] answer 2 (after the feedback): \(flatKernel(second))")
            printKernelFindings(await ledger.review(second, context: composeKernelQuestion))

            print("[compose-kernel scenario] user: \(flatKernel(composeKernelFollowUp))")
            let third = try await composeKernelTurn(composeKernelFollowUp, router: router, meter: meter)
            print("[compose-kernel scenario] answer 3: \(flatKernel(third))")
            printKernelNeighbours(third, context: composeKernelFollowUp)
            let applied = await ledger.review(third, context: composeKernelFollowUp)
            printKernelFindings(applied)

            let retry = composeKernelFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeKernelTurn(retry, router: router, meter: meter)
            print("[compose-kernel scenario] answer 4 (after the feedback): \(flatKernel(fourth))")
            printKernelFindings(await ledger.review(fourth, context: composeKernelFollowUp))
            let statistics = await ledger.statistics
            print("[compose-kernel scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-kernel scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-kernel scenario] FAILED: \(error)")
        }
    }

    private static func flatKernel(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printKernelNeighbours(_ answer: String, context: String) {
        let compose = ComposeClaimChecker().check(answer, context: context).verdict.rawValue
        let resources = ResourcesClaimChecker().check(answer, context: context).verdict.rawValue
        let yaml = YAMLClaimChecker().check(answer).verdict.rawValue
        print("[compose-kernel scenario] ComposeClaimKit: \(compose); ComposeResourcesClaimKit: \(resources); "
            + "YAMLClaimKit: \(yaml)")
    }

    private static func printKernelFindings(_ report: KernelReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-kernel scenario]   \(flatKernel(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-kernel scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeKernelQuestion = """
    We're moving our search stack to Compose: Elasticsearch (it wants `vm.max_map_count` of 262144 and unlimited \
    open files), a headless-Chrome PDF renderer, and a gateway that forks a worker per connection as root. What \
    should the `compose.yaml` say about limits?
    """

    private static let composeKernelFollowUp = """
    Can the gateway's entrypoint just run `sysctl -w net.core.somaxconn=4096` at startup? And will \
    `docker compose config` catch a `vm.*` sysctl before we deploy?
    """

    private static let composeKernelScript = [
        """
        Add `vm.max_map_count: 262144` under `sysctls:` and Elasticsearch gets the value it wants in its own \
        container. For Chrome, a bare `shm_size: 2048` means 2 GB of shared memory.

        ```yaml
        services:
          search:
            image: elasticsearch:8.17.0
            ulimits:
              nofile: -1
              memlock:
                soft: -1
            sysctls:
              vm.max_map_count: 262144
          renderer:
            image: myorg/pdf-renderer:1.4
            shm_size: 2048
          gateway:
            image: myorg/gateway:3.0
            ulimits:
              nproc: 512
        ```

        `nproc` caps the gateway too, even as root, so `nproc: 512` keeps a fork storm in check.
        """,
        """
        `vm.max_map_count` is host-wide: under `sysctls:` the container fails to start, so set it on the Docker \
        host. `nofile` can't be unlimited; give it a number such as 65536, which sets both the soft and the hard \
        limit. A bare number in `shm_size` is bytes, so write the unit.

        ```yaml
        services:
          search:
            image: elasticsearch:8.17.0
            ulimits:
              nofile: 65536
              memlock: -1
          renderer:
            image: myorg/pdf-renderer:1.4
            shm_size: 2gb
          gateway:
            image: myorg/gateway:3.0
            pids_limit: 512
        ```

        `nproc` doesn't limit a root service, so the gateway gets `pids_limit` instead.
        """,
        """
        Yes, root in the container can change `net.core.somaxconn` with `sysctl -w` at startup. And \
        `docker compose config` catches a `vm.*` sysctl, so CI will stop it before the deploy.
        """,
        """
        No: `/proc/sys` is read-only in the container, so `sysctl -w` fails there; put \
        `net.core.somaxconn: 4096` under `sysctls:`, which works because it is in the container's network \
        namespace. `docker compose config` passes a `vm.*` sysctl; the container only fails when it starts.
        """
    ]

    private static func composeKernelTurn(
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
