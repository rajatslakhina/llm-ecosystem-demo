import TokenMeterKit

/// The scenario groupings, lifted out of `EcosystemDemo` itself. Each addition to this series
/// adds a line to one of these, and the struct body has a 250-line limit that adding the
/// forty-seventh scenario crossed.
extension EcosystemDemo {
    /// The two scenarios about whether a call is permitted at all. Grouped so that adding the
    /// second one did not push `main()` past SwiftLint's 50-line body limit.
    static func runAuthorityScenarios(meter: TokenMeter) async {
        await runToolAuthorityScenario(meter: meter)
        await runSelectionTrustScenario(meter: meter)
    }

    /// The scenarios about what happens after an answer ships: whether it was gated, whether a
    /// label ever came back, and how long that took. Grouped out of `main()` for the same reason
    /// the banner was — that function has a 50-line body limit and this series keeps adding to it.
    static func runFeedbackScenarios(meter: TokenMeter) async {
        await runConformalGateScenario(meter: meter)
        await runCensoredFeedbackScenario(meter: meter)
        await runExplorationChannelScenario(meter: meter)
        await runLabelReturnScenario(meter: meter)
        await runDelaySignalScenario(meter: meter)
        await runDelayShapeScenario(meter: meter)
        await runDelayCurveScenario(meter: meter)
        await runCurveDivergenceScenario(meter: meter)
        await runLabelClockScenario(meter: meter)
        await runArgumentAttributionScenario(meter: meter)
        await runEffectiveVoteScenario(meter: meter)
        await runProxyLabelScenario(meter: meter)
        await runSampleWidthScenario(meter: meter)
        await runFamilyErrorScenario(meter: meter)
        await runEffectiveComparisonScenario(meter: meter)
        await runObservedNullScenario(meter: meter)
        await runChanceAgreementScenario(meter: meter)
        await runPanelDesignScenario(meter: meter)
        await runSquareDesignScenario(meter: meter)
        await runAssociationFitScenario(meter: meter)
        await runAssociationTransportScenario(meter: meter)
        await runExactAssociationScenario(meter: meter)
        await runConditioningCostScenario(meter: meter)
        await runUnconditionalExactScenario(meter: meter)
        await runTotalFixedExactScenario(meter: meter)
        await runRestrictionRuleScenario(meter: meter)
        await runRepeatedSuccessScenario(meter: meter)
        await runSequentialBoundScenario(meter: meter)
        await runConfidenceSequenceScenario(meter: meter)
        await runSequentialContrastScenario(meter: meter)
        await runSplitContrastScenario(meter: meter)
        await runPromptCacheScenario(meter: meter)
        await runCompactionPlannerScenario(meter: meter)
        await runFleetRolloutScenario(meter: meter)
        await runToolIntegrityScenario(meter: meter)
        await runScopeDriftScenario(meter: meter)
        await runToolCallSchedulerScenario(meter: meter)
        await runLoopGuardScenario(meter: meter)
        await runHedgedRequestScenario(meter: meter)
        await runModelCascadeScenario(meter: meter)
        await runAnswerPathScenarios(meter: meter)
    }

    /// The scenarios about the answer on its way to the user, from scenario 77 on: what the stream
    /// shows, what the turn proves, and what the text carries. Split out of
    /// `runFeedbackScenarios` when the eighty-ninth scenario took it past the 50-line body limit;
    /// the order, and so the output, is unchanged.
    static func runAnswerPathScenarios(meter: TokenMeter) async {
        await runStreamReleaseScenario(meter: meter)
        await runOutcomeMonitorScenario(meter: meter)
        await runVerifiedCallScenario(meter: meter)
        await runProgressGateScenario(meter: meter)
        await runContentBoundaryScenario(meter: meter)
        await runTrajectoryConsistencyScenario(meter: meter)
        await runHiddenTextScenario(meter: meter)
        await runSessionMaskScenario(meter: meter)
        await runLinkEgressScenario(meter: meter)
        await runDegenerationGuardScenario(meter: meter)
        await runAnswerContinuationScenario(meter: meter)
        await runUsageRecoveryScenario(meter: meter)
        await runTokenCalibrationScenario(meter: meter)
        await runStanceGuardScenario(meter: meter)
        await runNumberBindingScenario(meter: meter)
        await runInstructionComplianceScenario(meter: meter)
        await runCalendarClaimScenario(meter: meter)
        await runLanguageConfusionScenario(meter: meter)
        await runPackageClaimScenario(meter: meter)
        await runArithmeticClaimScenario(meter: meter)
        await runUnitClaimScenario(meter: meter)
        await runRegexClaimScenario(meter: meter)
        await runStringClaimScenario(meter: meter)
        await runJSONClaimScenario(meter: meter)
        await runYAMLClaimScenario(meter: meter)
        await runTOMLClaimScenario(meter: meter)
        await runSQLClaimScenario(meter: meter)
        await runVersionRangeClaimScenario(meter: meter)
        await runGitignoreClaimScenario(meter: meter)
        await runDockerignoreClaimScenario(meter: meter)
        await runDockerfileClaimScenario(meter: meter)
        await runEntrypointClaimScenario(meter: meter)
        await runComposeScenarios(meter: meter)
    }

    /// The Docker Compose claim scenarios, from scenario 104 on. Split out of `runAnswerPathScenarios` when the
    /// hundred-and-twenty-ninth scenario took it past the 50-line body limit; the order, and so the output, is
    /// unchanged.
    static func runComposeScenarios(meter: TokenMeter) async {
        await runComposeClaimScenario(meter: meter)
        await runComposeMergeClaimScenario(meter: meter)
        await runComposeCommandClaimScenario(meter: meter)
        await runHealthcheckClaimScenario(meter: meter)
        await runComposeVolumeClaimScenario(meter: meter)
        await runComposeSecretClaimScenario(meter: meter)
        await runComposeProfileClaimScenario(meter: meter)
        await runComposeDependsOnClaimScenario(meter: meter)
        await runComposeRestartClaimScenario(meter: meter)
        await runComposeStopClaimScenario(meter: meter)
        await runComposeNetworkClaimScenario(meter: meter)
        await runComposePublishClaimScenario(meter: meter)
        await runComposeBuildClaimScenario(meter: meter)
        await runEnvFileClaimScenario(meter: meter)
        await runComposeProjectClaimScenario(meter: meter)
        await runComposeIncludeClaimScenario(meter: meter)
        await runComposeExtendsClaimScenario(meter: meter)
        await runComposeResourcesClaimScenario(meter: meter)
        await runComposeLoggingClaimScenario(meter: meter)
        await runComposeHardeningClaimScenario(meter: meter)
        await runComposeKernelClaimScenario(meter: meter)
        await runComposeNamespaceClaimScenario(meter: meter)
        await runComposeHookClaimScenario(meter: meter)
    }
}
