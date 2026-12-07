import Foundation
import ProviderGatewayKit
import TokenMeterKit

/// The pricing table, lifted out of `EcosystemDemo` so that type stays inside SwiftLint's
/// 250-line body limit as scenarios keep being added. It crossed the limit on the
/// twenty-seventh; extracting the table is the fix, not raising the limit.
extension EcosystemDemo {
    /// Registers illustrative rates for every routed provider this demo uses.
    ///
    /// TokenMeterKit ships a small default catalog keyed on real model names like `gpt-4o`, but a
    /// host app routes against whatever identifiers its own providers use. Registering your own
    /// rates against those identifiers is the expected integration pattern rather than a
    /// workaround — and skipping it is why an unregistered provider silently reports $0.
    static func buildMeter() async -> TokenMeter {
        let registry = PricingRegistry()
        for (identifier, pricing) in rates {
            await registry.register(pricing, for: identifier.rawValue)
        }
        return TokenMeter(registry: registry)
    }

    static var rates: [(ProviderIdentifier, ModelPricing)] {
        [
            (.onDevice, ModelPricing(inputPerMillion: 0, outputPerMillion: 0)),
            (.cloud, ModelPricing(inputPerMillion: 3, outputPerMillion: 15)),
            (.selfHosted, ModelPricing(inputPerMillion: 1, outputPerMillion: 4)),
            (.promptTemplateHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.retryHost, ModelPricing(inputPerMillion: 1.5, outputPerMillion: 6)),
            (.compactionHost, ModelPricing(inputPerMillion: 2.5, outputPerMillion: 10)),
            (.memoryHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.routerHost, ModelPricing(inputPerMillion: 1.8, outputPerMillion: 7)),
            (.repairHost, ModelPricing(inputPerMillion: 2.2, outputPerMillion: 9)),
            (.streamHost, ModelPricing(inputPerMillion: 1.6, outputPerMillion: 6.5)),
            (.batchHost, ModelPricing(inputPerMillion: 2.6, outputPerMillion: 10.5)),
            (.realtimeHost, ModelPricing(inputPerMillion: 1.9, outputPerMillion: 7.5)),
            (.idempotencyHost, ModelPricing(inputPerMillion: 2.4, outputPerMillion: 9.5)),
            (.schemaHost, ModelPricing(inputPerMillion: 2.1, outputPerMillion: 8.5)),
            (.authorityHost, ModelPricing(inputPerMillion: 2.3, outputPerMillion: 9.2)),
            (.groundingHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.quotaHost, ModelPricing(inputPerMillion: 2.4, outputPerMillion: 9.6)),
            (.estimatorHost, ModelPricing(inputPerMillion: 2.8, outputPerMillion: 11.2)),
            (.profilerHost, ModelPricing(inputPerMillion: 2.8, outputPerMillion: 11.2)),
            (.consistencyHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.conflictHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.segmenterHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.citationHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.decontextHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.answerabilityHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.morphologyHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.sensitivityHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.independenceHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.temporalHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.abstentionHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.explorationHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.labelReturnHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.delaySignalHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.delayShapeHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.delayCurveHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.curveDivergenceHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.labelClockHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.selectionTrustHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.argumentAttributionHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.effectiveVoteHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.proxyLabelHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.sampleWidthHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.familyErrorHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.effectiveComparisonHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.observedNullHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.chanceAgreementHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.panelDesignHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.squareDesignHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.associationFitHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.associationTransportHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.exactAssociationHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.conditioningCostHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.unconditionalExactHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.totalFixedExactHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.restrictionRuleHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.repeatedSuccessHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.sequentialBoundHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.confidenceSequenceHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.sequentialContrastHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.splitContrastHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.promptCacheHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.compactionPlannerHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.fleetRolloutHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.toolIntegrityHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.scopeDriftHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.toolCallSchedulerHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.loopGuardHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.hedgePrimaryHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.hedgeBackupHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.cascadeSmallHost, ModelPricing(inputPerMillion: 1, outputPerMillion: 4)),
            (.cascadeMidHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.cascadeFrontierHost, ModelPricing(inputPerMillion: 15, outputPerMillion: 60)),
            (.streamReleaseHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.outcomeMonitorHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.verifiedCallHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.progressGateHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.contentBoundaryHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.trajectoryConsistencyHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.hiddenTextHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.sessionMaskHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.linkEgressHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.degenerationHost, ModelPricing(inputPerMillion: 1.1, outputPerMillion: 4.4)),
            (.degenerationFallback, ModelPricing(inputPerMillion: 3, outputPerMillion: 15)),
            (.continuationHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 15)),
            (.recoveryHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 15)),
            (.calibrationHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 15)),
            (.stanceGuardHost, ModelPricing(inputPerMillion: 3, outputPerMillion: 12)),
            (.numberBindingHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.instructionComplianceHost, ModelPricing(inputPerMillion: 2.5, outputPerMillion: 10)),
            (.calendarClaimHost, ModelPricing(inputPerMillion: 2, outputPerMillion: 8)),
            (.languageConfusionHost, ModelPricing(inputPerMillion: 1, outputPerMillion: 4)),
            (.packageClaimHost, ModelPricing(inputPerMillion: 1.5, outputPerMillion: 6)),
            (.arithmeticClaimHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.unitClaimHost, ModelPricing(inputPerMillion: 1.2, outputPerMillion: 4.8)),
            (.regexClaimHost, ModelPricing(inputPerMillion: 1.0, outputPerMillion: 4.0)),
            (.stringClaimHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.jsonClaimHost, ModelPricing(inputPerMillion: 1.0, outputPerMillion: 4.0)),
            (.yamlClaimHost, ModelPricing(inputPerMillion: 0.9, outputPerMillion: 3.6)),
            (.tomlClaimHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.sqlClaimHost, ModelPricing(inputPerMillion: 0.95, outputPerMillion: 3.8)),
            (.versionRangeHost, ModelPricing(inputPerMillion: 0.9, outputPerMillion: 3.6)),
            (.gitignoreHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.dockerignoreHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.dockerfileHost, ModelPricing(inputPerMillion: 0.9, outputPerMillion: 3.6)),
            (.entrypointHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.composeHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.composeMergeHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.composeCommandHost, ModelPricing(inputPerMillion: 0.9, outputPerMillion: 3.6)),
            (.healthcheckHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.composeVolumeHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.composeSecretHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.composeProfileHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.composeDependsOnHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.composeRestartHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2)),
            (.composeStopHost, ModelPricing(inputPerMillion: 0.9, outputPerMillion: 3.6)),
            (.composeNetworkHost, ModelPricing(inputPerMillion: 0.85, outputPerMillion: 3.4)),
            (.composePublishHost, ModelPricing(inputPerMillion: 0.8, outputPerMillion: 3.2))
        ]
    }
}
