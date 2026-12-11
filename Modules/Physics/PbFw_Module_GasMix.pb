; ==============================================================================
;  Module:       GasMix (Gas Mixtures, Wood Gas / Syngas & Le Chatelier LEL)
;  Filename:     PbFw_Module_GasMix.pb
;  Dependencies: GasDB:: and GasMath::
; ==============================================================================

XIncludeFile "PbFw_Module_GasDB.pb"
XIncludeFile "PbFw_Module_GasMath.pb"

DeclareModule GasMix
  EnableExplicit

  ; --- Single Component in a Gas Mixture ---
  Structure MixComponent
    Formula.s         ; Gas key from GasDB:: (e.g., "CO", "H2", "CH4", "N2", "CO2")
    VolFraction.d     ; Volume / mole fraction (0.0 to 1.0, sum should be 1.0)
  EndStructure

  ; --- Calculated Properties of the Complete Mixture ---
  Structure MixtureResult
    TotalVolFraction.d      ; Sum of fractions (check for 1.0)
    MolarMassKgMol.d        ; Resulting molar mass in kg/mol
    NormalDensityKgM3.d     ; Density at STP (0°C, 1.01325 bar) in kg/m³
    IsentropicExponent.d    ; Resulting kappa (cp/cv)
    LowerHeatingValueMJm3.d ; LHV (Hu) at STP in MJ/Nm³
    LEL_VolFraction.d       ; Mixture Lower Explosive Limit (Le Chatelier)
    IsFlammable.i           ; #True if mixture can form an explosive atmosphere
    StoichAirRatio.d        ; Minimum stoichiometric air requirement L_min in Nm³_air / Nm³_gas
EndStructure

  ; --- Public Function Declarations ---
  Declare.i CalculateMixture(List Components.MixComponent(), *OutResult.MixtureResult)
  Declare CreateStandardWoodGas(List OutComponents.MixComponent(), CO_Pct.d = 21.0, H2_Pct.d = 18.0, CH4_Pct.d = 2.0, CO2_Pct.d = 11.0, N2_Pct.d = 48.0)
  
  ; --- Add to Structure MixtureResult in DeclareModule GasMix ---
  ; StoichAirRatio.d        ; Minimum stoichiometric air requirement L_min in Nm³_air / Nm³_gas

  ; --- Add to Public Function Declarations in DeclareModule GasMix ---
  Declare.d CalcStoichAirRatio(List Components.MixComponent(), OxygenAirFraction.d = 0.20946)
  Declare.d RequiredGasFlowNm3h(TargetPowerKW.d, LowerHeatingValueMJm3.d, Efficiency.d = 1.0)
  Declare.d RequiredCombustionAirNm3h(GasFlowNm3h.d, StoichAirRatio.d, ExcessAirLambda.d = 1.25)
EndDeclareModule

Module GasMix
  EnableExplicit

  ; Helper: Lower Heating Value (LHV / Hu) at STP in MJ/Nm³
  Procedure.d GetComponentLHV_MJm3(Formula.s)
    Select UCase(Trim(Formula))
      Case "H2"    : ProcedureReturn 10.783
      Case "CO"    : ProcedureReturn 12.633
      Case "CH4"   : ProcedureReturn 35.883
      Case "C2H6"  : ProcedureReturn 64.345
      Case "C3H8"  : ProcedureReturn 93.215
      Case "C2H4"  : ProcedureReturn 59.457
      Case "C2H2"  : ProcedureReturn 56.480
      Case "H2S"   : ProcedureReturn 23.370
      Default      : ProcedureReturn 0.0
    EndSelect
  EndProcedure

  Procedure CreateStandardWoodGas(List OutComponents.MixComponent(), CO_Pct.d = 21.0, H2_Pct.d = 18.0, CH4_Pct.d = 2.0, CO2_Pct.d = 11.0, N2_Pct.d = 48.0)
  ; ============================================================================
  ; NAME: CreateStandardWoodGas
  ; DESC: Populates a component list with typical downdraft wood gas composition.
  ; ============================================================================
    ClearList(OutComponents())
    AddElement(OutComponents()) : OutComponents()\Formula = "CO"  : OutComponents()\VolFraction = CO_Pct  / 100.0
    AddElement(OutComponents()) : OutComponents()\Formula = "H2"  : OutComponents()\VolFraction = H2_Pct  / 100.0
    AddElement(OutComponents()) : OutComponents()\Formula = "CH4" : OutComponents()\VolFraction = CH4_Pct / 100.0
    AddElement(OutComponents()) : OutComponents()\Formula = "CO2" : OutComponents()\VolFraction = CO2_Pct / 100.0
    AddElement(OutComponents()) : OutComponents()\Formula = "N2"  : OutComponents()\VolFraction = N2_Pct  / 100.0
  EndProcedure
  
  Procedure.i CalculateMixture(List Components.MixComponent(), *OutResult.MixtureResult)
  ; ============================================================================
  ; NAME: CalculateMixture
  ; DESC: Calculates physical, energetic, and Ex-protection properties for a 
  ;       multi-component gas mixture (e.g., Wood Gas / Syngas).
  ; ============================================================================
    If *OutResult = 0 Or ListSize(Components()) = 0 : ProcedureReturn #False : EndIf
    ClearStructure(*OutResult, MixtureResult)

    Protected GasInfo.GasDB::GasData
    Protected SumFraction.d   = 0.0
    Protected MixMolarMass.d  = 0.0
    Protected MixLHV.d        = 0.0
    Protected LeChatelierSum.d = 0.0
    Protected CpCvWeighted.d  = 0.0

    ForEach Components()
      If Components()\VolFraction > 0.0
        If GasDB::GetGas(Components()\Formula, @GasInfo)
          SumFraction  + Components()\VolFraction
          MixMolarMass + (Components()\VolFraction * GasInfo\MolarMassKgMol)
          CpCvWeighted + (Components()\VolFraction * GasInfo\IsentropicExponent)
          MixLHV       + (Components()\VolFraction * GetComponentLHV_MJm3(Components()\Formula))

          ; Le Chatelier rule for flammable components (EN 1839 / IEC 60079)
          If GasInfo\IsFlammable And GasInfo\LEL_VolFraction > 0.0
            LeChatelierSum + (Components()\VolFraction / GasInfo\LEL_VolFraction)
          EndIf
        EndIf
      EndIf
    Next

    If SumFraction <= 0.0 : ProcedureReturn #False : EndIf

    *OutResult\TotalVolFraction      = SumFraction
    *OutResult\MolarMassKgMol        = MixMolarMass
    *OutResult\IsentropicExponent    = CpCvWeighted
    *OutResult\NormalDensityKgM3     = GasMath::GasDensity(GasMath::#STP_PRESSURE_PASCAL, GasMath::#STP_TEMPERATURE_KELVIN, MixMolarMass, 1.0)
    *OutResult\LowerHeatingValueMJm3 = MixLHV

    If LeChatelierSum > 0.0
      *OutResult\LEL_VolFraction = 1.0 / LeChatelierSum
      *OutResult\IsFlammable     = #True
    Else
      *OutResult\LEL_VolFraction = 0.0
      *OutResult\IsFlammable     = #False
    EndIf

    ProcedureReturn #True
  EndProcedure
  
  Procedure.d CalcStoichAirRatio(List Components.MixComponent(), OxygenAirFraction.d = 0.20946)
  ; ============================================================================
  ; NAME: CalcStoichAirRatio
  ; DESC: Calculates the minimum stoichiometric dry air requirement L_min
  ;       (in Nm³ air per Nm³ fuel gas) from gas composition.
  ; ============================================================================
    If OxygenAirFraction <= 0.0 : ProcedureReturn 0.0 : EndIf

    Protected O2_Required.d = 0.0
    Protected O2_InGas.d    = 0.0
    Protected x.d

    ForEach Components()
      x = Components()\VolFraction
      If x > 0.0
        Select UCase(Trim(Components()\Formula))
          Case "H2"    : O2_Required + (0.5 * x)  ; H2 + 0.5 O2 -> H2O
          Case "CO"    : O2_Required + (0.5 * x)  ; CO + 0.5 O2 -> CO2
          Case "CH4"   : O2_Required + (2.0 * x)  ; CH4 + 2 O2 -> CO2 + 2 H2O
          Case "C2H6"  : O2_Required + (3.5 * x)  ; C2H6 + 3.5 O2 -> 2 CO2 + 3 H2O
          Case "C3H8"  : O2_Required + (5.0 * x)  ; C3H8 + 5 O2 -> 3 CO2 + 4 H2O
          Case "C2H4"  : O2_Required + (3.0 * x)  ; C2H4 + 3 O2 -> 2 CO2 + 2 H2O
          Case "C2H2"  : O2_Required + (2.5 * x)  ; C2H2 + 2.5 O2 -> 2 CO2 + H2O
          Case "H2S"   : O2_Required + (1.5 * x)  ; H2S + 1.5 O2 -> SO2 + H2O
          Case "O2"    : O2_InGas    + x          ; Internal oxygen reduces external air need
        EndSelect
      EndIf
    Next

    Protected NetO2.d = O2_Required - O2_InGas
    If NetO2 <= 0.0 : ProcedureReturn 0.0 : EndIf

    ProcedureReturn NetO2 / OxygenAirFraction
  EndProcedure

  Procedure.d RequiredGasFlowNm3h(TargetPowerKW.d, LowerHeatingValueMJm3.d, Efficiency.d = 1.0)
  ; ============================================================================
  ; NAME: RequiredGasFlowNm3h
  ; DESC: Calculates required fuel gas volumetric flow in Nm³/h for a given
  ;       thermal or electrical power output and efficiency.
  ; ============================================================================
    If TargetPowerKW <= 0.0 Or LowerHeatingValueMJm3 <= 0.0 Or Efficiency <= 0.0
      ProcedureReturn 0.0
    EndIf
    ; 1 kWh = 3.6 MJ -> LHV in kWh/Nm³ = LowerHeatingValueMJm3 / 3.6
    Protected LHV_kWh_Nm3.d = LowerHeatingValueMJm3 / 3.6
    ProcedureReturn TargetPowerKW / (LHV_kWh_Nm3 * Efficiency)
  EndProcedure

  Procedure.d RequiredCombustionAirNm3h(GasFlowNm3h.d, StoichAirRatio.d, ExcessAirLambda.d = 1.25)
  ; ============================================================================
  ; NAME: RequiredCombustionAirNm3h
  ; DESC: Calculates actual combustion air volume flow in Nm³/h for a given
  ;       excess air ratio (Lambda, typically 1.2 - 1.4 for wood gas engines).
  ; ============================================================================
    If GasFlowNm3h <= 0.0 Or StoichAirRatio <= 0.0 Or ExcessAirLambda <= 0.0
      ProcedureReturn 0.0
    EndIf
    ProcedureReturn GasFlowNm3h * StoichAirRatio * ExcessAirLambda
  EndProcedure
EndModule

;- --- Verification Test: Wood Gas CHP (BHKW) Sizing ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("GasMix - Wood Gas CHP & Combustion Air Check")

  NewList WoodGas.GasMix::MixComponent()
  Define Res.GasMix::MixtureResult

  ; Standard wood gas (21% CO, 18% H2, 2% CH4, 11% CO2, 48% N2)
  GasMix::CreateStandardWoodGas(WoodGas())

  If GasMix::CalculateMixture(WoodGas(), @Res)
    Define L_min.d      = GasMix::CalcStoichAirRatio(WoodGas())
    Define TargetElKW.d = 100.0 ; 100 kW electrical CHP unit
    Define ElecEff.d    = 0.30  ; 30% electrical efficiency
    Define Lambda.d     = 1.30  ; Lean-burn wood gas engine (Lambda = 1.3)

    Define GasNeed.d    = GasMix::RequiredGasFlowNm3h(TargetElKW, Res\LowerHeatingValueMJm3, ElecEff)
    Define AirNeed.d    = GasMix::RequiredCombustionAirNm3h(GasNeed, L_min, Lambda)

    PrintN("--- Wood Gas CHP Sizing (100 kW_el) ---")
    PrintN("Heating Value Hu : " + StrD(Res\LowerHeatingValueMJm3, 2) + " MJ/Nm³ (" + StrD(Res\LowerHeatingValueMJm3 / 3.6, 2) + " kWh/Nm³)")
    PrintN("Stoich. Air L_min: " + StrD(L_min, 3) + " Nm³ air / Nm³ gas")
    PrintN("Wood Gas Flow    : " + StrD(GasNeed, 1) + " Nm³/h")
    PrintN("Combustion Air   : " + StrD(AirNeed, 1) + " Nm³/h (at Lambda = " + StrD(Lambda, 2) + ")")
    PrintN("Total Mixture    : " + StrD(GasNeed + AirNeed, 1) + " Nm³/h (before turbo/mixer)")
  EndIf

  Input()
CompilerEndIf

;- --- Verification Test ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("GasMix Module - Wood Gas Analysis")

  NewList WoodGas.GasMix::MixComponent()
  Define Res.GasMix::MixtureResult

  ; Standard wood gas (21% CO, 18% H2, 2% CH4, 11% CO2, 48% N2)
  GasMix::CreateStandardWoodGas(WoodGas())

  If GasMix::CalculateMixture(WoodGas(), @Res)
    PrintN("--- Wood Gas (Holzgas) Properties ---")
    PrintN("Molar Mass      : " + StrD(Res\MolarMassKgMol * 1000.0, 2) + " g/mol")
    PrintN("Normal Density  : " + StrD(Res\NormalDensityKgM3, 3) + " kg/Nm³")
    PrintN("Heating Value Hu: " + StrD(Res\LowerHeatingValueMJm3, 2) + " MJ/Nm³ (" + StrD(Res\LowerHeatingValueMJm3 / 3.6, 2) + " kWh/Nm³)")
    PrintN("Mixture LEL     : " + StrD(Res\LEL_VolFraction * 100.0, 2) + " Vol.-%")
  EndIf

  Input()
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 74
; FirstLine = 54
; Folding = --
; EnableXP
; DPIAware