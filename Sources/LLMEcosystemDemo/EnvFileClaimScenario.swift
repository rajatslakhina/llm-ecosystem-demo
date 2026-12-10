import ComposeClaimKit
import EnvFileClaimKit
import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The identifier the hundred-and-twenty-fourth scenario's turns bill against.
extension ProviderIdentifier {
    static let envFileHost = ProviderIdentifier("env-file-host")
}

extension EcosystemDemo {
    /// The hundred-and-twenty-fourth scenario: what an answer says about env-file line syntax, checked against the
    /// two parsers Docker has, measured on Docker Compose 2.32.4 and Engine 27.4.
    ///
    /// `ProviderGatewayKit` carries four turns and `TokenMeterKit` meters them. The question shows an env file passed
    /// to `docker run --env-file` and says the database rejects the password. The first answer says `docker run`
    /// strips the quotes and drops the ` # ...` comment, so `DB_PASS` is `s3cret`; `EnvFileClaimKit` flags all three
    /// (the Docker CLI keeps everything after the `=`), and the rewrite holds. The follow-up moves the same file to
    /// Compose's `env_file:` and asks about a URL built from other keys: the answer says Compose resolves `${HOST}`
    /// even though `HOST` is set further down, and that unquoted `PRICE=a\$b` gives `a$b`; both are wrong, and the
    /// rewrite (move `HOST` up, write `$$`) holds. `ComposeClaimKit`, which owns what `.env` is for and which source
    /// wins, reads answer 1 and stays quiet: no second note for the same answer. One `EnvFileLedger` reviews it all.
    static func runEnvFileClaimScenario(meter: TokenMeter) async {
        do {
            let costBefore = await meter.totalCost()
            let router = ProviderRouter(providers: [ScriptedProvider(identifier: .envFileHost,
                                                                     script: envFileScript)])
            let ledger = EnvFileLedger()
            let question = "I start the API with `docker run --env-file app.env api` and Postgres rejects the "
                + "password. Here's app.env:\n" + envFile
            print("[env-file scenario] user: \(flatEnvFile(question))")
            let first = try await envFileTurn(question, router: router, meter: meter)
            print("[env-file scenario] answer 1: \(flatEnvFile(first))")
            print("[env-file scenario] ComposeClaimKit on answer 1: "
                + ComposeClaimChecker().check(first, context: question).verdict.rawValue)
            let report = await ledger.review(first, context: question)
            printEnvFileFindings(report)

            let repair = question + "\n" + first + "\n" + report.corrections.joined(separator: " ")
            let second = try await envFileTurn(repair, router: router, meter: meter)
            print("[env-file scenario] answer 2 (after the feedback): \(flatEnvFile(second))")
            printEnvFileFindings(await ledger.review(second, context: question))

            let followUp = "Now I moved it to Compose with `env_file: app.env` and added `API_URL=http://${HOST}:8080` "
                + "above `HOST=db`. Also `PRICE=a\\$b`. What do the containers get?"
            print("[env-file scenario] user: \(flatEnvFile(followUp))")
            let third = try await envFileTurn(followUp, router: router, meter: meter)
            print("[env-file scenario] answer 3: \(flatEnvFile(third))")
            let applied = await ledger.review(third, context: followUp)
            printEnvFileFindings(applied)

            let retry = followUp + "\n" + third + "\n" + applied.corrections.joined(separator: " ")
            let fourth = try await envFileTurn(retry, router: router, meter: meter)
            print("[env-file scenario] answer 4 (after the feedback): \(flatEnvFile(fourth))")
            printEnvFileFindings(await ledger.review(fourth, context: followUp))
            let statistics = await ledger.statistics
            print("[env-file scenario] ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, "
                + "\(statistics.flagged) flagged, \(statistics.repeated) repeated")
            print("[env-file scenario] metered: $\(await meter.totalCost() - costBefore)")
        } catch {
            print("[env-file scenario] FAILED: \(error)")
        }
    }

    private static func flatEnvFile(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " / ")
    }

    private static func printEnvFileFindings(_ report: EnvFileReport) {
        for finding in report.findings {
            let fix = finding.correction.map { " " + $0 } ?? ""
            print("[env-file scenario]   \(flatEnvFile(finding.claim.sentence)): \(finding.severity).\(fix)")
        }
        print("[env-file scenario] verdict \(report.verdict.rawValue) (\(report.summary))")
    }

    private static let envFile = """
    ```env
    DB_USER=api
    DB_PASS="s3cret" # rotated monthly
    ```
    """

    private static let envFileScript = [
        """
        `docker run --env-file` strips the quotes and drops the ` # rotated monthly` comment, so `DB_PASS` is \
        `s3cret`. The problem must be on the Postgres side.
        """,
        """
        `docker run --env-file` keeps everything after the `=`, so `DB_PASS` is `"s3cret" # rotated monthly`, \
        quotes and comment included. Write the value bare and put the comment on its own line:
        ```env
        DB_USER=api
        # rotated monthly
        DB_PASS=s3cret
        ```
        """,
        """
        Compose resolves `${HOST}` even though `HOST` is defined later in the file, so `API_URL` is fine. \
        `PRICE=a\\$b` gives `a$b`, because the backslash escapes the dollar sign.
        """,
        """
        Compose sees only keys above the line, so `${HOST}` is empty there: move `HOST=db` above `API_URL`. \
        Unquoted, `PRICE=a\\$b` gives `a\\`, because Compose substitutes `$b`; write `PRICE=a$$b` instead, \
        which gives `a$b`.
        """
    ]

    private static func envFileTurn(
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
