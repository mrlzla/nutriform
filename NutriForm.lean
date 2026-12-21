module

public import NutriForm.Numbers
public import NutriForm.CLI.Mediation
public import NutriForm.CLI.Causal
public import NutriForm.Validation.TrialEffectProofs
public import NutriForm.Validation.MediationProofs
public import NutriForm.Validation.SensitivityProofs
public import NutriForm.Validation.MediationScreenProofs
public import NutriForm.Validation.StudentTailProofs
public import NutriForm.Hash.SHA256
public import NutriForm.Records
public import NutriForm.Validation.GlucoseUpdateProofs
public import NutriForm.Validation.ReplayProofs
public import NutriForm.Validation.BandProofs
public import NutriForm.Validation.PredictionProofs
public import NutriForm.Validation.StudySelectionProofs
public import NutriForm.Validation.TissueFitProofs
public import NutriForm.Validation.MealSequenceProofs
public import NutriForm.Validation.LesionTransitionProofs
public import NutriForm.Validation.LongRiskProofs
public import NutriForm.Validation.TurnoverProofs
public import NutriForm.Validation.PersonalIntakeProofs
public import NutriForm.Validation.AdaptiveIntakeProofs
public import NutriForm.Validation.CalciumProofs
public import NutriForm.Validation.CalciumKineticsProofs
public import NutriForm.Validation.EstimateProofs
public import NutriForm.Validation.LesionRiskProofs
public import NutriForm.Validation.PancreasProofs
public import NutriForm.Validation.RegressionProofs
public import NutriForm.Validation.MediationRegressionProofs
public import NutriForm.Validation.RidgeProofs
public import NutriForm.Validation.LogisticProofs
public import NutriForm.Validation.TracerProofs
public import NutriForm.Validation.ChallengeProofs
public import NutriForm.Validation.DisposalProofs
public import NutriForm.Validation.AdiposeGridProofs
public import NutriForm.Validation.PersonalMassProofs
public import NutriForm.Validation.VerifiedLinearProofs
public import NutriForm.Validation.CertifiedLogisticProofs
public import NutriForm.CLI.Physiology
public import NutriForm.CLI.Personal
public import NutriForm.Validation.MealHistory
public import NutriForm.Validation.SensorPanel
public import NutriForm.Validation.EatingBehavior
public import NutriForm.Validation.IncidentDiabetes
public import NutriForm.CLI.Food
public import NutriForm.CLI.Claims
public import NutriForm.CLI.Omega
public import NutriForm.CLI.IR
public import NutriForm.CLI.Logistic
public import NutriForm.ClaimProofs
public import NutriForm.CLI.Diet
public import NutriForm.Validation.ArterialProofs
public import NutriForm.Validation.KineticProofs
public import NutriForm.Validation.ApoBProofs
public import NutriForm.Validation.PlaqueProofs
public import NutriForm.Validation.DairyMatrixProofs
public import NutriForm.Validation.OxidationProofs
public import NutriForm.Validation.ProcessingProofs
public import NutriForm.Validation.AdaptiveProofs
public import NutriForm.Food.PlanProofs
public import NutriForm.Validation.WholeDietProofs
public import NutriForm.Food.Proofs
public import NutriForm.CLI.Pathways
public import NutriForm.CLI.Interactions
public import NutriForm.CLI.Mechanisms
public import NutriForm.CLI.Meals
public import NutriForm.CLI.Regulation
public import NutriForm.CLI.Longitudinal
public import NutriForm.Validation.LongitudinalProofs
public import NutriForm.Validation.ResistanceLongProofs
public import NutriForm.Validation.DiabetesLongProofs
public import NutriForm.Validation.CardioLongProofs
public import NutriForm.Validation.FeedbackProofs
public import NutriForm.Validation.MealProofs
public import NutriForm.Validation.DoseResponseProofs
public import NutriForm.Validation.FiberKineticsProofs
public import NutriForm.Validation.FactorialProofs
public import NutriForm.Validation.UncertaintyProofs
public import NutriForm.Validation.InteractionProofs
public import NutriForm.Validation.FiberInteractionProofs
public import NutriForm.Validation.HFCSInteractionProofs
public import NutriForm.Validation.OrangeInteractionProofs
public import NutriForm.Glucose
public import NutriForm.Study
public import NutriForm.Findings
public import NutriForm.Causality
public import NutriForm.MacroProofs
public import NutriForm.UV
public import NutriForm.Insulin.IdentificationProofs
public import NutriForm.Insulin.ExperimentsProofs
public import NutriForm.Insulin.FeedingProofs
public import NutriForm.Insulin.DynamicsProofs
public import NutriForm.Validation.Proofs
public import NutriForm.Validation.BeverageProofs
public import NutriForm.Validation.SugarProofs
public import NutriForm.Insulin.ContextProofs
public import NutriForm.OutcomeTradeoff
import Lean.Util.CollectAxioms

open Lean in
/- Fail the build on a nonstandard axiom in any exported NutriForm declaration.
Use the dependency table since module imports can hide proof bodies. -/
run_cmd do
  let env ← getEnv
  let allowed := [``propext, ``Classical.choice, ``Quot.sound]
  let mut count : Nat := 0
  for mod in env.header.moduleNames, data in env.header.moduleData do
    if !(`NutriForm).isPrefixOf mod then continue
    for ci in data.constants do
      count := count + 1
      for ax in ← collectAxioms ci.name do
        unless allowed.contains ax do
          throwError "{ci.name} relies on forbidden axiom {ax}"
  if count == 0 then throwError "No NutriForm declarations found"
  logInfo m!"Audited {count} NutriForm declarations."
