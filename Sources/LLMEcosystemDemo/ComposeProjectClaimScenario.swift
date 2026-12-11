import ComposeMergeClaimKit
import ComposeProjectClaimKit
import EnvFileClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-fifth scenario's turns bill against.
extension ProviderIdentifier {
    static let composeProjectHost = ProviderIdentifier("compose-project-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-fifth scenario: what an answer says about how Docker Compose finds and names a project,
    /// checked against 107 cases measured on Docker Compose 2.32.4.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. Two developers cloned the same repo to
    /// `~/code/ShopAPI/` and `~/work/ShopAPI/` on one build host and keep restarting each other's containers. The first
    /// answer says Compose names the project after the full path, so two checkouts never collide, that the web
    /// container is `shopapi_web_1`, and that `-p Shop` works because Compose lowercases it; `ComposeProjectClaimKit`
    /// flags all three (same folder name, same project; hyphens in v2; `-p` refuses uppercase), and the rewrite
    /// holds. The follow-up moves the file into `deploy/` and asks about `COMPOSE_FILE`: the answer says `.env` is
    /// still read from the directory the command runs in and that `COMPOSE_FILE` is comma-separated, with a comma in
    /// its own `export` line; all three are wrong, and the rewrite holds. `EnvFileClaimKit` (env-file syntax) and
    /// `ComposeMergeClaimKit` (how `-f` files merge) read the wrong answers and stay quiet: no second note for the
    /// same answer. One `ProjectLedger` reviews it all.
    static func runComposeProjectClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .composeProjectHost,
                                                                     script: composeProjectScript)])
            let ledger = ProjectLedger()
            print("[compose-project scenario] user: \(flatProject(composeProjectQuestion))")
            let first = try await composeProjectTurn(composeProjectQuestion, router: router, meter: meter)
            print("[compose-project scenario] answer 1: \(flatProject(first))")
            printProjectNeighbours(first, context: composeProjectQuestion)
            let report = await ledger.review(first, context: composeProjectQuestion)
            printProjectFindings(report)

            let repair = composeProjectQuestion + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await composeProjectTurn(repair, router: router, meter: meter)
            print("[compose-project scenario] answer 2 (after the feedback): \(flatProject(second))")
            printProjectFindings(await ledger.review(second, context: composeProjectQuestion))

            print("[compose-project scenario] user: \(flatProject(composeProjectFollowUp))")
            let third = try await composeProjectTurn(composeProjectFollowUp, router: router, meter: meter)
            print("[compose-project scenario] answer 3: \(flatProject(third))")
            printProjectNeighbours(third, context: composeProjectFollowUp)
            let applied = await ledger.review(third, context: composeProjectFollowUp)
            printProjectFindings(applied)

            let retry = composeProjectFollowUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await composeProjectTurn(retry, router: router, meter: meter)
            print("[compose-project scenario] answer 4 (after the feedback): \(flatProject(fourth))")
            printProjectFindings(await ledger.review(fourth, context: composeProjectFollowUp))
            let statistics = await ledger.statistics
            print("[compose-project scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[compose-project scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[compose-project scenario] FAILED: \(error)")
        }
    }

    private static func flatProject(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printProjectNeighbours(_ answer: String, context: String) {
        let envFile = EnvFileClaimChecker().check(answer, context: context).verdict.rawValue
        let merge = MergeClaimChecker().check(answer, context: context).verdict.rawValue
        print("[compose-project scenario] EnvFileClaimKit: \(envFile); ComposeMergeClaimKit: \(merge)")
    }

    private static func printProjectFindings(_ report: ProjectReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[compose-project scenario]   \(flatProject(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[compose-project scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let composeProjectQuestion = """
    I cloned our repo to `~/code/ShopAPI/` and my teammate cloned it to `~/work/ShopAPI/` on the same build host. \
    The `compose.yaml`:

    ```yaml
    services:
      web:
        image: nginx:1.27
      db:
        image: postgres:17
    ```

    Every `docker compose up -d` from one of us restarts the other's containers. What are the containers called, \
    and can `-p Shop` keep us apart?
    """

    private static let composeProjectFollowUp = """
    We moved `compose.yaml` into `deploy/` and run `docker compose -f deploy/compose.yaml up -d` from the repo root, \
    where our `.env` holds `COMPOSE_PROJECT_NAME=shopapi-alice`. How do we add `compose.ci.yaml` through \
    `COMPOSE_FILE`?
    """

    private static let composeProjectScript = [
        """
        Compose names the project after the full path, so two checkouts never collide; your web container is \
        `shopapi_web_1`. `-p Shop` works too, because Compose lowercases it.
        """,
        """
        Both clones are folders named `ShopAPI`, so both get the project `shopapi` and share containers: the web \
        container is `shopapi-web-1` for both of you. `-p Shop` is refused with `invalid project name`; give each \
        clone its own lowercase name, for example `docker compose -p shopapi-alice up -d`.
        """,
        """
        Compose still reads the `.env` in the directory you run the command from, so your `COMPOSE_PROJECT_NAME` \
        applies. `COMPOSE_FILE` is comma-separated: `export COMPOSE_FILE=deploy/compose.yaml,deploy/compose.ci.yaml`.
        """,
        """
        With `-f deploy/compose.yaml` the project directory is `deploy/`, so Compose reads `.env` from the project \
        directory and the root file is not read: move the line to `deploy/.env`. `COMPOSE_FILE` is colon-separated \
        on Linux and macOS: `export COMPOSE_FILE=deploy/compose.yaml:deploy/compose.ci.yaml`.
        """
    ]

    private static func composeProjectTurn(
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
