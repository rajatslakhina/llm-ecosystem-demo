import ComposeCommandClaimKit
import ComposeHardeningClaimKit
import ComposeHookClaimKit
import ComposeStopClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-thirty-third scenario's turns bill against.
extension ProviderIdentifier {
    static let composeHookHost = ProviderIdentifier("compose-hook-host")
}

extension EcosystemDemo {
    /// The hundred-and-thirty-third scenario: what an answer says about a Docker Compose service's `post_start` and
    /// `pre_stop` hooks, checked against cases measured on Docker Compose 2.32.4 and Engine 27.4 (each hook and the
    /// service's own command wrote its uid, capabilities, working directory, environment, whether SIGTERM had
    /// arrived and a timestamp into a volume; lifecycle cases counted which commands ran each hook).
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. An API that runs as `user: "1000"`
    /// needs `/data` chowned when it starts and a Consul deregistration before it stops. The first answer says hooks
    /// run as root by default, that the entrypoint waits for `post_start`, and that `pre_stop` also runs when the
    /// container crashes, and its compose file gives the hook a string `command:` with `&&`; `ComposeHookClaimKit`
    /// flags all four, and the rewrite holds. The follow-up asks whether the chown runs again when `restart: always`
    /// brings the API back and whether a slow `pre_stop` eats into the grace period: the answer says yes to both,
    /// both are wrong, and the rewrite holds. `ComposeStopClaimKit`, `ComposeHardeningClaimKit` and
    /// `ComposeCommandClaimKit` read the answers and stay quiet: no second note for the same answer. One
    /// `HookLedger` reviews it all.
    static func runComposeHookClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeHookHost,
                                                                     script: composeHookScript)])
            let ledger = HookLedger()
            print("[compose-hook scenario] user: \(flatHook(composeHookQuestion))")
            let first = try await composeHookTurn(composeHookQuestion, router: router, meter: meter)
            print("[compose-hook scenario] answer 1: \(flatHook(first))")
            printHookNeighbours(first, context: composeHookQuestion)
            let report = await ledger.review(first, context: composeHookQuestion)
            printHookFindings(report)

            let repair = composeHookQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeHookTurn(repair, router: router, meter: meter)
            print("[compose-hook scenario] answer 2 (after the feedback): \(flatHook(second))")
            printHookNeighbours(second, context: composeHookQuestion)
            printHookFindings(await ledger.review(second, context: composeHookQuestion))

            print("[compose-hook scenario] user: \(flatHook(composeHookFollowUp))")
            let third = try await composeHookTurn(composeHookFollowUp, router: router, meter: meter)
            print("[compose-hook scenario] answer 3: \(flatHook(third))")
            printHookNeighbours(third, context: composeHookFollowUp)
            let applied = await ledger.review(third, context: composeHookFollowUp)
            printHookFindings(applied)

            let retry = composeHookFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeHookTurn(retry, router: router, meter: meter)
            print("[compose-hook scenario] answer 4 (after the feedback): \(flatHook(fourth))")
            printHookNeighbours(fourth, context: composeHookFollowUp)
            printHookFindings(await ledger.review(fourth, context: composeHookFollowUp))
            let statistics = await ledger.statistics
            print("[compose-hook scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-hook scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-hook scenario] FAILED: \(error)")
        }
    }

    private static func flatHook(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printHookNeighbours(_ answer: String, context: String) {
        let stop = StopClaimChecker().check(answer, context: context).verdict.rawValue
        let hardening = HardeningClaimChecker().check(answer, context: context).verdict.rawValue
        let command = CommandClaimChecker().check(answer, context: context).verdict.rawValue
        print("[compose-hook scenario] ComposeStopClaimKit: \(stop); ComposeHardeningClaimKit: \(hardening); "
            + "ComposeCommandClaimKit: \(command)")
    }

    private static func printHookFindings(_ report: HookReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-hook scenario]   \(flatHook(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-hook scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeHookQuestion = """
    Our `api` service runs as `user: "1000"`. We want a Compose `post_start` hook that fixes the ownership of \
    `/data`, and a `pre_stop` hook that deregisters the API from Consul. How should the `compose.yaml` look?
    """

    private static let composeHookFollowUp = """
    If the API crashes and `restart: always` brings it back, does the `post_start` chown run again? And does a \
    slow `pre_stop` hook eat into the 10 s stop grace period?
    """

    private static let composeHookScript = [
        """
        Add a `post_start` hook: hooks run as root by default, so it can `chown` the volume, and the entrypoint \
        waits until `post_start` has finished, so `/data` is ready before the server starts. The `pre_stop` hook \
        also runs when the container crashes, so Consul never keeps a dead entry.

        ```yaml
        services:
          api:
            image: myorg/api:4.1
            user: "1000"
            volumes:
              - data:/data
            post_start:
              - command: chown -R 1000:1000 /data && touch /data/.ready
            pre_stop:
              - command: ["/usr/local/bin/consul-deregister", "api"]
        volumes:
          data:
        ```
        """,
        """
        Hooks run as the service's user, so the `post_start` hook needs `user: root` to `chown` the volume. The \
        entrypoint does not wait for `post_start`: the server starts in parallel, so it must not depend on the \
        hook. `pre_stop` runs on `docker compose stop` and `down`; it is skipped when the container crashes, so \
        keep a Consul health check as well.

        ```yaml
        services:
          api:
            image: myorg/api:4.1
            user: "1000"
            volumes:
              - data:/data
            post_start:
              - command: ["sh", "-c", "chown -R 1000:1000 /data"]
                user: root
            pre_stop:
              - command: ["/usr/local/bin/consul-deregister", "api"]
        volumes:
          data:
        ```
        """,
        """
        Yes: `post_start` runs again every time the container restarts under `restart: always`. And the \
        `pre_stop` hook counts against `stop_grace_period`, so a slow deregister leaves the server less time to \
        shut down.
        """,
        """
        No: when `restart: always` brings the container back, Compose is not involved, so `post_start` does not \
        run again; `docker compose start` or a recreate runs it. And `pre_stop` does not count against \
        `stop_grace_period`: the stop signal comes after the hook, and the server still gets its full 10 s.
        """
    ]

    private static func composeHookTurn(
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
