; ===========================================================================
;  FILE: PbFw_Module_Alcohol.pb
;  NAME: Module ALC (ALC::)
;  DESC: Thermophysical and hydraulic properties for pure alcohols and
;        alcohol-water mixtures (Ethanol, Methanol, Propanol, Isopropanol).
;  LANG: English code and comments
; ===========================================================================
;
; AUTHOR   :  MyName
; DATE     :  2026/11/11
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  0.5 Developer Version
; COMPILER :  PureBasic 6.0+
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

XIncludeFile "PbFw_Module_FluidMath.pb"     ; FluidMath:: Fluid Mathematics

DeclareModule ALC
  EnableExplicit

  ; Standard reference values for pure Ethanol at 20 °C
  #ALC_DEFAULT_DENSITY      = 789.4     ; kg/m³ (Ethanol at 20 °C)
  #ALC_DEFAULT_HEATCAP      = 2.440     ; kJ/(kg*K) (Ethanol at 20 °C)
  #ALC_EXP_COEFF            = 0.00112   ; 1/K (Volumetric thermal expansion at 20 °C)
  #ALC_BULK_MODULUS         = 10600.0   ; bar (~1.06 GPa for Ethanol at 20 °C)

  ; Reference water properties at 20 °C for internal mixture interpolation
  #ALC_WATER_REF_EXP_COEFF  = 0.000207  ; 1/K
  #ALC_WATER_REF_BULK_MOD   = 21500.0   ; bar (~2.15 GPa)

  ; Supported Alcohol Types
  Enumeration eAlcoholType
    #ALC_None         ; 100% Pure Water (0% Alcohol)
    #ALC_Ethanol      ; Ethyl alcohol (C2H5OH)
    #ALC_Methanol     ; Methyl alcohol (CH3OH)
    #ALC_Propanol     ; 1-Propanol / n-Propanol (C3H8O)
    #ALC_Isopropanol  ; 2-Propanol / IPA (C3H8O)
  EndEnumeration

  ; Concentration Conversion Functions (0..100%)
  Declare.d VolPctToMassPct(VolPercentage.d, Temperature.d, AlcoholType.i)
  Declare.d MassPctToVolPct(MassPercentage.d, Temperature.d, AlcoholType.i)

  ; Thermophysical & Hydraulic Functions (Temperature in °C, Percentage in Vol-%)
  Declare.d GetMixtureDensity(Temperature.d, AlcoholType.i, VolPercentage.d)
  Declare.d GetMixtureSpecificHeatCapacity(Temperature.d, AlcoholType.i, VolPercentage.d)
  Declare.d GetMixtureKinematicViscosity(Temperature.d, AlcoholType.i, VolPercentage.d)
  Declare.d GetThermalPower_kW(VolumeFlow_m3h.d, TempInlet.d, TempOutlet.d, AlcoholType.i, VolPercentage.d)

  ; Thermal Expansion & Compressibility Functions
  Declare.d GetAlcoholExpansionCoeff(Temperature.d, AlcoholType.i = #ALC_Ethanol)
  Declare.d GetMixtureExpansionCoeff(Temperature.d, AlcoholType.i, VolPercentage.d)
  Declare.d GetAlcoholBulkModulus(AlcoholType.i = #ALC_Ethanol)
  Declare.d GetMixtureBulkModulus(AlcoholType.i, VolPercentage.d)

  Declare.d CalculateDeltaVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
  Declare.d CalculateNewVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
  Declare.d CalculatePressureRise(ExpansionCoeff.d, BulkModulus_bar.d, TempDifference.d)

  ; Phase Change & Safety Limit Functions
  Declare.d GetFreezingPoint_C(AlcoholType.i, VolPercentage.d)
  Declare.d GetBoilingPoint_C(AlcoholType.i, VolPercentage.d)
  Declare.d GetFlashPoint_C(AlcoholType.i, VolPercentage.d)
  
  ; Dilution & Blending Functions (Accounts for Volume Contraction)
  Declare.d CalculateWaterToAdd_L(InitialVolume_L.d, InitialVolPct.d, TargetVolPct.d, Temperature.d = 20.0, AlcoholType.i = #ALC_Ethanol)
  Declare.d CalculateFinalVolume_L(InitialVolume_L.d, InitialVolPct.d, TargetVolPct.d, Temperature.d = 20.0, AlcoholType.i = #ALC_Ethanol)
  ; Density-to-Concentration Reverse Lookup (Pycnometer / Weighing Method)
  Declare.d GetVolPctFromMassAndVolume(Mass_g.d, Volume_mL.d, Temperature.d = 20.0, AlcoholType.i = #ALC_Ethanol)

EndDeclareModule

Module ALC
  EnableExplicit

  ; ======================================================================
  ; INTERNAL HELPER: Density of 100% pure water [kg/m³] (0..100 °C)
  ; ======================================================================
  Procedure.d _GetPureWaterDensity(Temperature.d)
    If Temperature < 0.0   : Temperature = 0.0   : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    ProcedureReturn 999.83952 + 0.057974 * Temperature - 0.007544 * Pow(Temperature, 2) + 0.0000353 * Pow(Temperature, 3) - 0.000000101 * Pow(Temperature, 4)
  EndProcedure

  ; ======================================================================
  ; INTERNAL HELPER: Specific heat capacity of pure water [kJ/(kg*K)]
  ; ======================================================================
  Procedure.d _GetPureWaterCp(Temperature.d)
    If Temperature < 0.0   : Temperature = 0.0   : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    ProcedureReturn 4.2174 - 0.00323 * Temperature + 0.0000574 * Pow(Temperature, 2) - 0.00000027 * Pow(Temperature, 3)
  EndProcedure

  ; ======================================================================
  ; INTERNAL HELPER: Density of 100% pure alcohol [kg/m³] (-40..+80 °C)
  ; ======================================================================
  Procedure.d _GetPureAlcoholDensity(Temperature.d, AlcoholType.i)
    Select AlcoholType
      Case #ALC_Ethanol
        ProcedureReturn 806.25 - 0.835 * Temperature - 0.00045 * Pow(Temperature, 2)
      Case #ALC_Methanol
        ProcedureReturn 810.10 - 0.928 * Temperature - 0.00038 * Pow(Temperature, 2)
      Case #ALC_Propanol
        ProcedureReturn 819.30 - 0.785 * Temperature - 0.00035 * Pow(Temperature, 2)
      Case #ALC_Isopropanol
        ProcedureReturn 801.10 - 0.798 * Temperature - 0.00062 * Pow(Temperature, 2)
      Default
        ProcedureReturn _GetPureWaterDensity(Temperature)
    EndSelect
  EndProcedure

  ; ======================================================================
  ; INTERNAL HELPER: Specific heat capacity of 100% pure alcohol [kJ/(kg*K)]
  ; ======================================================================
  Procedure.d _GetPureAlcoholCp(Temperature.d, AlcoholType.i)
    Select AlcoholType
      Case #ALC_Ethanol
        ProcedureReturn 2.260 + 0.0086 * Temperature + 0.000022 * Pow(Temperature, 2)
      Case #ALC_Methanol
        ProcedureReturn 2.395 + 0.0056 * Temperature + 0.000015 * Pow(Temperature, 2)
      Case #ALC_Propanol
        ProcedureReturn 2.210 + 0.0088 * Temperature + 0.000020 * Pow(Temperature, 2)
      Case #ALC_Isopropanol
        ProcedureReturn 2.325 + 0.0115 * Temperature + 0.000035 * Pow(Temperature, 2)
      Default
        ProcedureReturn _GetPureWaterCp(Temperature)
    EndSelect
  EndProcedure

  ; ======================================================================
  ; NAME: VolPctToMassPct
  ; DESC: Converts volume concentration (vol%) to mass concentration (wt%)
  ; ======================================================================
  Procedure.d VolPctToMassPct(VolPercentage.d, Temperature.d, AlcoholType.i)
    If AlcoholType = #ALC_None Or VolPercentage <= 0.0 : ProcedureReturn 0.0 : EndIf
    If VolPercentage >= 100.0 : ProcedureReturn 100.0 : EndIf

    Protected Rho_Water.d   = _GetPureWaterDensity(Temperature)
    Protected Rho_Alcohol.d = _GetPureAlcoholDensity(Temperature, AlcoholType)

    Protected Mass_Alcohol.d = VolPercentage * Rho_Alcohol
    Protected Mass_Water.d   = (100.0 - VolPercentage) * Rho_Water

    ProcedureReturn (Mass_Alcohol / (Mass_Alcohol + Mass_Water)) * 100.0
  EndProcedure

  ; ======================================================================
  ; NAME: MassPctToVolPct
  ; DESC: Converts mass concentration (wt%) to volume concentration (vol%)
  ; ======================================================================
  Procedure.d MassPctToVolPct(MassPercentage.d, Temperature.d, AlcoholType.i)
    If AlcoholType = #ALC_None Or MassPercentage <= 0.0 : ProcedureReturn 0.0 : EndIf
    If MassPercentage >= 100.0 : ProcedureReturn 100.0 : EndIf

    Protected Rho_Water.d   = _GetPureWaterDensity(Temperature)
    Protected Rho_Alcohol.d = _GetPureAlcoholDensity(Temperature, AlcoholType)

    Protected Vol_Alcohol.d = MassPercentage / Rho_Alcohol
    Protected Vol_Water.d   = (100.0 - MassPercentage) / Rho_Water

    ProcedureReturn (Vol_Alcohol / (Vol_Alcohol + Vol_Water)) * 100.0
  EndProcedure

  ; ======================================================================
  ; NAME: GetMixtureDensity
  ; DESC: Calculates fluid density [kg/m³] for alcohol-water mixtures (0..100 vol%)
  ;       Includes excess volume contraction correction for alcohol-water blends.
  ; ======================================================================
  Procedure.d GetMixtureDensity(Temperature.d, AlcoholType.i, VolPercentage.d)
    Protected Rho_Water.d = _GetPureWaterDensity(Temperature)

    If AlcoholType = #ALC_None Or VolPercentage <= 0.0
      ProcedureReturn Rho_Water
    EndIf

    If VolPercentage >= 100.0
      ProcedureReturn _GetPureAlcoholDensity(Temperature, AlcoholType)
    EndIf

    Protected Rho_Alcohol.d = _GetPureAlcoholDensity(Temperature, AlcoholType)
    Protected Phi.d = VolPercentage / 100.0

    ; Ideal volume-weighted density plus empirical volume-contraction excess term
    Protected IdealDensity.d = (1.0 - Phi) * Rho_Water + Phi * Rho_Alcohol
    Protected ContractionBonus.d = 18.5 * Sin(#PI * Phi) * (1.0 - 0.004 * Temperature)

    ProcedureReturn IdealDensity + ContractionBonus
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetMixtureSpecificHeatCapacity
  ; DESC: Calculates specific heat capacity c_p [kJ/(kg*K)] for 0..100 vol%
  ;       Uses mass fraction weighting + non-linear hydrogen-bond peak below 30%.
  ; ======================================================================
  Procedure.d GetMixtureSpecificHeatCapacity(Temperature.d, AlcoholType.i, VolPercentage.d)
    Protected Cp_Water.d = _GetPureWaterCp(Temperature)

    If AlcoholType = #ALC_None Or VolPercentage <= 0.0
      ProcedureReturn Cp_Water
    EndIf

    If VolPercentage >= 100.0
      ProcedureReturn _GetPureAlcoholCp(Temperature, AlcoholType)
    EndIf

    Protected Cp_Alcohol.d = _GetPureAlcoholCp(Temperature, AlcoholType)
    Protected MassPct.d    = VolPctToMassPct(VolPercentage, Temperature, AlcoholType)
    Protected w.d          = MassPct / 100.0

    ; Thermodynamic Cp mixing requires mass fraction (w), plus slight positive anomaly at low alcohol %
    Protected LinearMassCp.d = (1.0 - w) * Cp_Water + w * Cp_Alcohol
    Protected ExcessCp.d     = 0.14 * Sin(#PI * Pow(w, 0.65)) * (1.0 - 0.006 * Temperature)

    ProcedureReturn LinearMassCp + ExcessCp
  EndProcedure

  ; ======================================================================
  ; NAME: GetMixtureKinematicViscosity
  ; DESC: Approximates kinematic viscosity [mm²/s = cSt] for pipe flow
  ;       calculations (e.g., FluidMath::GetReynoldsNumber).
  ;       Note: Alcohol-water mixtures exhibit a viscosity peak around 40-50 vol%.
  ; ======================================================================
  Procedure.d GetMixtureKinematicViscosity(Temperature.d, AlcoholType.i, VolPercentage.d)
    If VolPercentage < 0.0   : VolPercentage = 0.0   : EndIf
    If VolPercentage > 100.0 : VolPercentage = 100.0 : EndIf

    ; Pure water kinematic viscosity approximation [mm²/s]
    Protected Nu_Water.d = 1.787 / (1.0 + 0.0337 * Temperature + 0.000221 * Pow(Temperature, 2))
    If AlcoholType = #ALC_None Or VolPercentage <= 0.0
      ProcedureReturn Nu_Water
    EndIf

    ; Pure alcohol kinematic viscosity [mm²/s] via Arrhenius-type exponential fit
    Protected Nu_Alcohol.d
    Select AlcoholType
      Case #ALC_Ethanol
        Nu_Alcohol = 2.22 * Exp(-0.0188 * Temperature)
      Case #ALC_Methanol
        Nu_Alcohol = 0.98 * Exp(-0.0132 * Temperature)
      Case #ALC_Propanol
        Nu_Alcohol = 4.65 * Exp(-0.0245 * Temperature)
      Case #ALC_Isopropanol
        Nu_Alcohol = 5.70 * Exp(-0.0295 * Temperature)
      Default
        Nu_Alcohol = Nu_Water
    EndSelect

    If VolPercentage >= 100.0
      ProcedureReturn Nu_Alcohol
    EndIf

    ; Logarithmic mixing rule + water-alcohol association peak (strongest at low temperatures)
    Protected Phi.d = VolPercentage / 100.0
    Protected BaseLogNu.d = (1.0 - Phi) * Log(Nu_Water) + Phi * Log(Nu_Alcohol)
    Protected PeakBoost.d = (0.68 - 0.0055 * Temperature) * Sin(#PI * Phi)
    If PeakBoost < 0.0 : PeakBoost = 0.0 : EndIf

    ProcedureReturn Exp(BaseLogNu + PeakBoost)
  EndProcedure

  ; ======================================================================
  ; NAME: GetThermalPower_kW
  ; DESC: Computes transmitted thermal power Q_dot = m_dot * c_p * deltaT [kW]
  ; ======================================================================
  Procedure.d GetThermalPower_kW(VolumeFlow_m3h.d, TempInlet.d, TempOutlet.d, AlcoholType.i, VolPercentage.d)
    Protected AverageTemp.d = (TempInlet + TempOutlet) / 2.0
    Protected Density.d     = GetMixtureDensity(AverageTemp, AlcoholType, VolPercentage)
    Protected MassFlow.d    = FluidMath::GetMassFlowRate(VolumeFlow_m3h, Density)
    Protected Cp.d          = GetMixtureSpecificHeatCapacity(AverageTemp, AlcoholType, VolPercentage)
    Protected DeltaT.d      = Abs(TempInlet - TempOutlet)
    ProcedureReturn MassFlow * Cp * DeltaT
  EndProcedure

  ; ======================================================================
  ; NAME: GetAlcoholExpansionCoeff
  ; DESC: Volumetric thermal expansion coefficient beta [1/K] of pure alcohol
  ; ======================================================================
  Procedure.d GetAlcoholExpansionCoeff(Temperature.d, AlcoholType.i = #ALC_Ethanol)
    Protected BaseCoeff.d
    Select AlcoholType
      Case #ALC_Ethanol     : BaseCoeff = 0.00112 ; 1/K at 20 °C
      Case #ALC_Methanol    : BaseCoeff = 0.00149 ; 1/K at 20 °C
      Case #ALC_Propanol    : BaseCoeff = 0.00099 ; 1/K at 20 °C
      Case #ALC_Isopropanol : BaseCoeff = 0.00110 ; 1/K at 20 °C
      Default               : BaseCoeff = #ALC_WATER_REF_EXP_COEFF
    EndSelect

    ; Slight increase with rising temperature (~0.25% per Kelvin)
    ProcedureReturn BaseCoeff * (1.0 + 0.0025 * (Temperature - 20.0))
  EndProcedure

  ; ======================================================================
  ; NAME: GetMixtureExpansionCoeff
  ; DESC: Volumetric thermal expansion coefficient [1/K] for 0..100 vol%
  ; ======================================================================
  Procedure.d GetMixtureExpansionCoeff(Temperature.d, AlcoholType.i, VolPercentage.d)
    If VolPercentage < 0.0   : VolPercentage = 0.0   : EndIf
    If VolPercentage > 100.0 : VolPercentage = 100.0 : EndIf

    Protected CoeffWater.d = #ALC_WATER_REF_EXP_COEFF * (1.0 + 0.015 * (Temperature - 20.0))
    If CoeffWater < 0.0 : CoeffWater = 0.0 : EndIf

    If AlcoholType = #ALC_None Or VolPercentage = 0.0
      ProcedureReturn CoeffWater
    EndIf

    Protected CoeffAlcohol.d = GetAlcoholExpansionCoeff(Temperature, AlcoholType)
    Protected Ratio.d        = VolPercentage / 100.0

    ProcedureReturn CoeffWater + Ratio * (CoeffAlcohol - CoeffWater)
  EndProcedure

  ; ======================================================================
  ; NAME: GetAlcoholBulkModulus
  ; DESC: Isothermal bulk modulus K [bar] of pure alcohol at ~20 °C
  ; ======================================================================
  Procedure.d GetAlcoholBulkModulus(AlcoholType.i = #ALC_Ethanol)
    Select AlcoholType
      Case #ALC_Ethanol     : ProcedureReturn 10600.0 ; ~1.06 GPa
      Case #ALC_Methanol    : ProcedureReturn 9700.0  ; ~0.97 GPa
      Case #ALC_Propanol    : ProcedureReturn 11200.0 ; ~1.12 GPa
      Case #ALC_Isopropanol : ProcedureReturn 10200.0 ; ~1.02 GPa
      Default               : ProcedureReturn #ALC_WATER_REF_BULK_MOD
    EndSelect
  EndProcedure

  ; ======================================================================
  ; NAME: GetMixtureBulkModulus
  ; DESC: Bulk modulus K [bar] for alcohol-water mixtures (0..100 vol%)
  ; ======================================================================
  Procedure.d GetMixtureBulkModulus(AlcoholType.i, VolPercentage.d)
    If AlcoholType = #ALC_None Or VolPercentage <= 0.0 : ProcedureReturn #ALC_WATER_REF_BULK_MOD : EndIf
    If VolPercentage >= 100.0 : ProcedureReturn GetAlcoholBulkModulus(AlcoholType) : EndIf

    Protected Ratio.d = VolPercentage / 100.0
    Protected K_Alc.d = GetAlcoholBulkModulus(AlcoholType)
    ProcedureReturn #ALC_WATER_REF_BULK_MOD + Ratio * (K_Alc - #ALC_WATER_REF_BULK_MOD)
  EndProcedure

  ; ======================================================================
  ; THERMAL VOLUME & PRESSURE CHANGE HELPERS
  ; ======================================================================
  Procedure.d CalculateDeltaVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
    ProcedureReturn InitialVolume * ExpansionCoeff * TempDifference
  EndProcedure

  Procedure.d CalculateNewVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
    ProcedureReturn InitialVolume * (1.0 + (ExpansionCoeff * TempDifference))
  EndProcedure

  Procedure.d CalculatePressureRise(ExpansionCoeff.d, BulkModulus_bar.d, TempDifference.d)
    ; Returns pressure rise in [bar] for a completely rigid closed volume
    ProcedureReturn BulkModulus_bar * ExpansionCoeff * TempDifference
  EndProcedure

  ; ======================================================================
  ; NAME: GetFreezingPoint_C
  ; DESC: Approximates the freezing / crystallization temperature [°C]
  ;       of aqueous alcohol cooling brines (0..100 vol%).
  ; ======================================================================
  Procedure.d GetFreezingPoint_C(AlcoholType.i, VolPercentage.d)
    If AlcoholType = #ALC_None Or VolPercentage <= 0.0 : ProcedureReturn 0.0 : EndIf
    If VolPercentage > 100.0 : VolPercentage = 100.0 : EndIf

    Protected p.d = VolPercentage
    Select AlcoholType
      Case #ALC_Ethanol
        If p <= 60.0
          ProcedureReturn -0.32 * p - 0.0065 * Pow(p, 2)
        Else
          ProcedureReturn -42.6 - 1.78 * (p - 60.0)
        EndIf
      Case #ALC_Methanol
        If p <= 60.0
          ProcedureReturn -0.48 * p - 0.0075 * Pow(p, 2)
        Else
          ProcedureReturn -55.8 - 1.04 * (p - 60.0)
        EndIf
      Case #ALC_Propanol
        If p <= 40.0
          ProcedureReturn -0.35 * p
        ElseIf p <= 75.0
          ProcedureReturn -14.0 - 0.15 * (p - 40.0)
        Else
          ProcedureReturn -19.25 - 4.27 * (p - 75.0)
        EndIf
      Case #ALC_Isopropanol
        If p <= 60.0
          ProcedureReturn -0.30 * p - 0.0020 * Pow(p, 2)
        Else
          ProcedureReturn -25.2 - 1.59 * (p - 60.0)
        EndIf
    EndSelect
    ProcedureReturn 0.0
  EndProcedure

  ; ======================================================================
  ; NAME: GetBoilingPoint_C
  ; DESC: Approximates the atmospheric boiling point [°C] at 1013.25 mbar
  ; ======================================================================
  Procedure.d GetBoilingPoint_C(AlcoholType.i, VolPercentage.d)
    If AlcoholType = #ALC_None Or VolPercentage <= 0.0 : ProcedureReturn 100.0 : EndIf
    If VolPercentage > 100.0 : VolPercentage = 100.0 : EndIf

    Protected T_BoilPure.d
    Select AlcoholType
      Case #ALC_Ethanol     : T_BoilPure = 78.3
      Case #ALC_Methanol    : T_BoilPure = 64.7
      Case #ALC_Propanol    : T_BoilPure = 97.2
      Case #ALC_Isopropanol : T_BoilPure = 82.5
      Default               : ProcedureReturn 100.0
    EndSelect

    Protected Phi.d = VolPercentage / 100.0
    ProcedureReturn 100.0 - (100.0 - T_BoilPure) * Pow(Phi, 0.42)
  EndProcedure

  ; ======================================================================
  ; NAME: GetFlashPoint_C
  ; DESC: Approximates the closed-cup flash point [°C] for safety/ATEX checks.
  ;       Returns 999.0 if the mixture is non-flammable (below ~5 vol%).
  ; ======================================================================
  Procedure.d GetFlashPoint_C(AlcoholType.i, VolPercentage.d)
    If AlcoholType = #ALC_None Or VolPercentage < 5.0 : ProcedureReturn 999.0 : EndIf
    If VolPercentage > 100.0 : VolPercentage = 100.0 : EndIf

    Protected FP_Pure.d
    Select AlcoholType
      Case #ALC_Ethanol     : FP_Pure = 13.0
      Case #ALC_Methanol    : FP_Pure = 11.0
      Case #ALC_Propanol    : FP_Pure = 22.0
      Case #ALC_Isopropanol : FP_Pure = 12.0
      Default               : ProcedureReturn 999.0
    EndSelect

    ProcedureReturn FP_Pure + 45.0 * Exp(-0.032 * VolPercentage)
  EndProcedure
  
   ; ======================================================================
  ; NAME: CalculateWaterToAdd_L
  ; DESC: Calculates the exact volume of pure water [L] required to dilute
  ;       an alcohol-water mixture to a desired target strength [vol%].
  ;       Accounts for volume contraction using exact mass conservation.
  ; VAR(InitialVolume_L.d): Volume of starting spirit/alcohol [L]
  ; VAR(InitialVolPct.d): Starting alcohol strength [vol%] (e.g. 96.0)
  ; VAR(TargetVolPct.d): Desired target strength [vol%] (e.g. 40.0)
  ; VAR(Temperature.d): Mixing temperature [°C] (Default: 20.0 °C)
  ; VAR(AlcoholType.i): Type of alcohol (Default: #ALC_Ethanol)
  ; RET.d: Volume of pure water to add [L] (returns 0.0 on invalid input)
  ; ======================================================================
  Procedure.d CalculateWaterToAdd_L(InitialVolume_L.d, InitialVolPct.d, TargetVolPct.d, Temperature.d = 20.0, AlcoholType.i = #ALC_Ethanol)
    If InitialVolume_L <= 0.0 Or TargetVolPct <= 0.0 Or TargetVolPct >= InitialVolPct
      ProcedureReturn 0.0
    EndIf
    If InitialVolPct > 100.0 : InitialVolPct = 100.0 : EndIf

    ; 1. Calculate initial total mass [kg] and pure alcohol mass [kg]
    Protected Rho_Initial.d = GetMixtureDensity(Temperature, AlcoholType, InitialVolPct)
    Protected Mass_Initial.d = InitialVolume_L * Rho_Initial

    Protected WtPct_Initial.d = VolPctToMassPct(InitialVolPct, Temperature, AlcoholType)
    Protected Mass_PureAlcohol.d = Mass_Initial * (WtPct_Initial / 100.0)

    ; 2. Calculate required total mass [kg] for the target concentration
    Protected WtPct_Target.d = VolPctToMassPct(TargetVolPct, Temperature, AlcoholType)
    If WtPct_Target <= 0.0 : ProcedureReturn 0.0 : EndIf

    Protected Mass_TargetTotal.d = Mass_PureAlcohol / (WtPct_Target / 100.0)

    ; 3. Convert required water mass [kg] to water volume [L] at given temperature
    Protected Mass_WaterToAdd.d = Mass_TargetTotal - Mass_Initial
    If Mass_WaterToAdd <= 0.0 : ProcedureReturn 0.0 : EndIf

    Protected Rho_Water.d = _GetPureWaterDensity(Temperature)
    ProcedureReturn (Mass_WaterToAdd / Rho_Water) * 1000.0
  EndProcedure

  ; ======================================================================
  ; NAME: CalculateFinalVolume_L
  ; DESC: Calculates the actual resulting volume [L] after dilution,
  ;       which is slightly less than (InitialVolume + WaterToAdd) due to
  ;       volume contraction.
  ; ======================================================================
  Procedure.d CalculateFinalVolume_L(InitialVolume_L.d, InitialVolPct.d, TargetVolPct.d, Temperature.d = 20.0, AlcoholType.i = #ALC_Ethanol)
    If InitialVolume_L <= 0.0 Or TargetVolPct <= 0.0 Or TargetVolPct > InitialVolPct
      ProcedureReturn 0.0
    EndIf
    If TargetVolPct = InitialVolPct : ProcedureReturn InitialVolume_L : EndIf

    Protected WaterToAdd_L.d = CalculateWaterToAdd_L(InitialVolume_L, InitialVolPct, TargetVolPct, Temperature, AlcoholType)
    Protected Rho_Initial.d    = GetMixtureDensity(Temperature, AlcoholType, InitialVolPct)
    Protected Rho_Water.d      = _GetPureWaterDensity(Temperature)
    Protected Rho_Target.d     = GetMixtureDensity(Temperature, AlcoholType, TargetVolPct)

    ; Total mass after mixing [g] divided by target density [kg/m³ = g/L]
    Protected TotalMass_g.d = (InitialVolume_L * Rho_Initial) + (WaterToAdd_L * Rho_Water)
    ProcedureReturn TotalMass_g / Rho_Target
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetVolPctFromMassAndVolume
  ; DESC: Determines the alcohol concentration [vol%] from measured sample
  ;       mass [g], volume [mL], and temperature [°C] (Pycnometer method).
  ;       Note: Valid for pure alcohol-water distillates without sugar/extract.
  ; VAR(Mass_g.d): Net mass of the liquid sample [g]
  ; VAR(Volume_mL.d): Exact volume of the liquid sample [mL]
  ; VAR(Temperature.d): Sample temperature during measurement [°C]
  ; VAR(AlcoholType.i): Type of alcohol (Default: #ALC_Ethanol)
  ; RET.d: Alcohol concentration [vol%] (0.0..100.0), or -1.0 if out of range
  ; ======================================================================
  Procedure.d GetVolPctFromMassAndVolume(Mass_g.d, Volume_mL.d, Temperature.d = 20.0, AlcoholType.i = #ALC_Ethanol)
    If Mass_g <= 0.0 Or Volume_mL <= 0.0 : ProcedureReturn -1.0 : EndIf

    ; Measured density in [kg/m³] (Note: 1 g/mL = 1000 kg/m³)
    Protected MeasuredDensity.d = (Mass_g / Volume_mL) * 1000.0

    Protected DensityWater.d   = GetMixtureDensity(Temperature, #ALC_None, 0.0)
    Protected DensityPureAlc.d = GetMixtureDensity(Temperature, AlcoholType, 100.0)

    ; Check physical plausibility bounds (with small measurement tolerance of +/- 2 kg/m³)
    If MeasuredDensity > DensityWater + 2.0 Or MeasuredDensity < DensityPureAlc - 2.0
      ProcedureReturn -1.0
    EndIf
    If MeasuredDensity >= DensityWater   : ProcedureReturn 0.0   : EndIf
    If MeasuredDensity <= DensityPureAlc : ProcedureReturn 100.0 : EndIf

    ; Binary search (bisection) over 0.0 to 100.0 vol% (40 iterations -> < 1e-10 precision)
    Protected Low.d = 0.0
    Protected High.d = 100.0
    Protected Mid.d, CalcDensity.d
    Protected i.i

    For i = 1 To 40
      Mid = (Low + High) * 0.5
      CalcDensity = GetMixtureDensity(Temperature, AlcoholType, Mid)

      If CalcDensity > MeasuredDensity
        Low = Mid
      Else
        High = Mid
      EndIf
    Next

    ProcedureReturn (Low + High) * 0.5
  EndProcedure

EndModule

; --- Complete Module Test Application ---
CompilerIf #PB_Compiler_IsMainFile
  Debug "=== Ethanol-Water (40 vol%) at 20 °C ==="
  Debug "Mass-%: " + StrD(ALC::VolPctToMassPct(40.0, 20.0, ALC::#ALC_Ethanol), 2) + " wt%"
  Debug "Density: " + StrD(ALC::GetMixtureDensity(20.0, ALC::#ALC_Ethanol, 40.0), 2) + " kg/m³"
  Debug "Cp: " + StrD(ALC::GetMixtureSpecificHeatCapacity(20.0, ALC::#ALC_Ethanol, 40.0), 3) + " kJ/(kg*K)"
  Debug "Kin. Viscosity: " + StrD(ALC::GetMixtureKinematicViscosity(20.0, ALC::#ALC_Ethanol, 40.0), 3) + " mm²/s"
  Debug "Freezing Point: " + StrD(ALC::GetFreezingPoint_C(ALC::#ALC_Ethanol, 40.0), 1) + " °C"
  Debug "Boiling Point: " + StrD(ALC::GetBoilingPoint_C(ALC::#ALC_Ethanol, 40.0), 1) + " °C"
  Debug "Flash Point: " + StrD(ALC::GetFlashPoint_C(ALC::#ALC_Ethanol, 40.0), 1) + " °C"
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 441
; FirstLine = 138
; Folding = -----
; DPIAware
; CPU = 5