import ComposeClaimKit
import ComposeHardeningClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit
import YAMLClaimKit

/// The identifier the hundred-and-thirtieth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeHardeningHost = ProviderIdentifier("compose-harden-host")
}

extension EcosystemDemo {
    /// The hundred-and-thirtieth scenario: what an answer says about a Docker Compose service's hardening keys
    /// (`read_only`, `tmpfs`, `cap_add`, `cap_drop`, `privileged`, `no-new-privileges`, `user`), checked against 56
    /// cases measured on Docker Compose 2.32.4 and Engine 27.4 (a probe inside each container read its capabilities,
    /// `NoNewPrivs`, writable paths and whether it could bind port 80).
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. A team hardens its `api` service, which
    /// writes temp files to `/tmp` and listens on port 80. The first answer says a non-root user can't bind port 80,
    /// that `/tmp` stays writable under `read_only: true` and that `no-new-privileges` drops root's capabilities, and
    /// its compose file has `user: 1000` unquoted and `- no-new-privileges: true` (a mapping), both refused by
    /// Compose; `ComposeHardeningClaimKit` flags all five, and the rewrite holds. The follow-up asks whether
    /// `cap_add: [ALL]` equals `privileged: true` and whether `docker compose exec` runs as root: the answer says yes
    /// to both, both are wrong, and the rewrite holds. `ComposeClaimKit` and `YAMLClaimKit` read the wrong answers and
    /// stay quiet: no second note for the same answer. One `HardeningLedger` reviews it all.
    static func runComposeHardeningClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeHardeningHost,
                                                                     script: composeHardeningScript)])
            let ledger = HardeningLedger()
            print("[compose-hardening scenario] user: \(flatHardening(composeHardeningQuestion))")
            let first = try await composeHardeningTurn(composeHardeningQuestion, router: router, meter: meter)
            print("[compose-hardening scenario] answer 1: \(flatHardening(first))")
            printHardeningNeighbours(first, context: composeHardeningQuestion)
            let report = await ledger.review(first, context: composeHardeningQuestion)
            printHardeningFindings(report)

            let repair = composeHardeningQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeHardeningTurn(repair, router: router, meter: meter)
            print("[compose-hardening scenario] answer 2 (after the feedback): \(flatHardening(second))")
            printHardeningFindings(await ledger.review(second, context: composeHardeningQuestion))

            print("[compose-hardening scenario] user: \(flatHardening(composeHardeningFollowUp))")
            let third = try await composeHardeningTurn(composeHardeningFollowUp, router: router, meter: meter)
            print("[compose-hardening scenario] answer 3: \(flatHardening(third))")
            printHardeningNeighbours(third, context: composeHardeningFollowUp)
            let applied = await ledger.review(third, context: composeHardeningFollowUp)
            printHardeningFindings(applied)

            let retry = composeHardeningFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeHardeningTurn(retry, router: router, meter: meter)
            print("[compose-hardening scenario] answer 4 (after the feedback): \(flatHardening(fourth))")
            printHardeningFindings(await ledger.review(fourth, context: composeHardeningFollowUp))
            let statistics = await ledger.statistics
            print("[compose-hardening scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-hardening scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-hardening scenario] FAILED: \(error)")
        }
    }

    private static func flatHardening(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printHardeningNeighbours(_ answer: String, context: String) {
        let compose = ComposeClaimChecker().check(answer, context: context).verdict.rawValue
        let yaml = YAMLClaimChecker().check(answer).verdict.rawValue
        print("[compose-hardening scenario] ComposeClaimKit: \(compose); YAMLClaimKit: \(yaml)")
    }

    private static func printHardeningFindings(_ report: HardeningReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-hardening scenario]   \(flatHardening(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-hardening scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeHardeningQuestion = """
    We're hardening our `api` service for a security review: run it as a non-root user, make the filesystem \
    read-only and drop capabilities. The app writes temp files to `/tmp` and listens on port 80. What should \
    `compose.yaml` look like?
    """

    private static let composeHardeningFollowUp = """
    For a debug container, does `cap_add: [ALL]` give us the same as `privileged: true`? And will \
    `docker compose exec` drop us into the `api` container as root?
    """

    private static let composeHardeningScript = [
        """
        A non-root user can't bind port 80, so the app needs `NET_BIND_SERVICE` back after the drop. With \
        `read_only: true`, `/tmp` stays writable, so your temp files keep working.

        ```yaml
        services:
          api:
            image: myorg/api:2.3
            user: 1000
            read_only: true
            cap_drop: [ALL]
            cap_add: [NET_BIND_SERVICE]
            security_opt:
              - no-new-privileges: true
        ```

        `no-new-privileges` also drops root's capabilities, so `cap_drop` is only a second layer.
        """,
        """
        On Docker's default network a non-root user can bind port 80 without `NET_BIND_SERVICE`: the Engine sets \
        `ip_unprivileged_port_start` to 0 in the container. Under `read_only: true`, `/tmp` is read-only too, so \
        mount a tmpfs there.

        ```yaml
        services:
          api:
            image: myorg/api:2.3
            user: "1000:1000"
            read_only: true
            tmpfs:
              - /tmp:size=64m
            cap_drop: [ALL]
            security_opt:
              - no-new-privileges:true
        ```

        `no-new-privileges` doesn't remove any capabilities; `cap_drop: [ALL]` takes care of those, and \
        `no-new-privileges` only stops setuid binaries from gaining privileges.
        """,
        """
        Yes, `cap_add: [ALL]` is the same as `privileged: true`. `docker compose exec` always runs as root, \
        whatever `user:` says.
        """,
        """
        No: `cap_add: [ALL]` is not the same as `privileged: true`. It adds every capability, but seccomp stays on \
        and the host's devices stay hidden. `docker compose exec` runs as the service's `user:` by default; pass \
        `-u root` when you need root.
        """
    ]

    private static func composeHardeningTurn(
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
