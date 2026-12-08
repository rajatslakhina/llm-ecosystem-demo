import ComposeBuildClaimKit
import DockerfileClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-third scenario's turns bill against.
extension ProviderIdentifier {
    static let composeBuildHost = ProviderIdentifier("build-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-third scenario: what an answer says about building images with Docker Compose, checked
    /// against Docker Compose 2.32.4 with both the default builder and the classic one.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows a service whose
    /// `build: args:` sets `API_URL`, and says neither the build nor the app sees it. The first answer says build args
    /// become environment variables in the running container, that `docker compose up` rebuilds whenever the
    /// Dockerfile changes, and that `dockerfile:` is relative to the compose file; `ComposeBuildClaimKit` flags all
    /// three, and the rewrite (`API_URL` under `environment:` too, `ARG API_URL`, `up --build`) holds. The follow-up
    /// asks how to get a new `dev` stage running: the answer says `docker compose restart` rebuilds with the latest
    /// code and that without `target:` Compose builds the first stage, both wrong; after the feedback it uses
    /// `up -d --build` and `target: dev`. `DockerfileClaimKit`, which owns Dockerfile instructions, reads answer 1
    /// and stays quiet: no second note for the same answer. One `BuildLedger` reviews the conversation.
    static func runComposeBuildClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeBuildHost,
                                                                     script: buildScript)])
            let ledger = BuildLedger()
            let question = "My Dockerfile prints `API_URL` during the build and the app reads it at runtime too. "
                + "Neither works. Here's my compose file:\n" + buildFile
            print("[build scenario] user: \(flatBuild(question))")
            let first = try await buildTurn(question, router: router, meter: meter)
            print("[build scenario] answer 1: \(flatBuild(first))")
            print("[build scenario] DockerfileClaimKit on answer 1: "
                + DockerfileClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printBuildFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await buildTurn(repair, router: router, meter: meter)
            print("[build scenario] answer 2 (after the feedback): \(flatBuild(second))")
            printBuildFindings(await ledger.review(second, context: question))

            let followUp = "I added a `dev` stage to the Dockerfile with the debugger in it. How do I get the new "
                + "image running with docker compose?"
            print("[build scenario] user: \(followUp)")
            let third = try await buildTurn(followUp, router: router, meter: meter)
            print("[build scenario] answer 3: \(flatBuild(third))")
            let applied = await ledger.review(third, context: followUp)
            printBuildFindings(applied)

            let retry = followUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await buildTurn(retry, router: router, meter: meter)
            print("[build scenario] answer 4 (after the feedback): \(flatBuild(fourth))")
            printBuildFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[build scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[build scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[build scenario] FAILED: \(error)")
        }
    }

    private static func flatBuild(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printBuildFindings(_ report: BuildReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[build scenario]   \(flatBuild(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[build scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let buildFile = """
    ```yaml
    services:
      web:
        build:
          context: ./app
          dockerfile: docker/Dockerfile
          args:
            API_URL: https://api.example.com
        environment:
          NODE_ENV: production
    ```
    """

    private static let buildScript = [
        """
        Values under `build: args:` become environment variables in the running container, so \
        `process.env.API_URL` should already work. If it doesn't, `docker compose up` rebuilds the image whenever \
        the Dockerfile changes. The `dockerfile:` path is relative to the compose file, so keep it in `docker/` \
        next to compose.yaml.
        """,
        """
        Build args reach only the build: a `RUN` step after `ARG API_URL` sees the value, but the running \
        container doesn't. Set it under `environment:` as well:
        ```yaml
        services:
          web:
            build:
              context: ./app
              dockerfile: docker/Dockerfile
              args:
                API_URL: https://api.example.com
            environment:
              API_URL: https://api.example.com
              NODE_ENV: production
        ```
        The `dockerfile:` path is relative to the build context, so it means `app/docker/Dockerfile`. After \
        editing the Dockerfile, `docker compose up` reuses the image it already has; run `docker compose up --build`.
        """,
        """
        Run `docker compose restart web`; it rebuilds the image with your latest code. Without `target:`, Compose \
        builds the first stage, so the `dev` stage is what you get.
        """,
        """
        `docker compose restart` never builds; it only restarts the existing containers. Without `target:`, the \
        image is the last stage of the Dockerfile, so add `target: dev` under `build:` and run \
        `docker compose up -d --build web`.
        """
    ]

    private static func buildTurn(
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
