; ==============================================================================
;  Module:       GasMath (Technical Gases, Thermodynamics & Ex-Protection Basics)
;  Filename:     PbFw_Module_GasMath.pb
;  Dependencies: Requires UC Module for unit conversion in main application
; ==============================================================================

; XIncludeFile "PbFw_Module_TD.pb"           ; TD:: Basic Thermodynamics Core

DeclareModule GasMath
  EnableExplicit
  
  ; --- Physical Standard Reference Constants (DIN 1343 / ISO 2533) ---
  #STP_TEMPERATURE_KELVIN = 273.15    ; 0 °C in Kelvin (Normal cubic meter Nm³)
  #STP_PRESSURE_PASCAL    = 101325.0  ; 1.01325 bar (Standard Atmosphere)
  #R_UNIVERSAL            = 8.3144626 ; Universal gas constant in J/(mol·K)

  ; --- Data Structure for Technical & Flammable Gases ---
  Structure GasProperties
    Name.s
    MolarMassKgMol.d        ; Molar mass M in kg/mol (e.g., Methane = 0.01604)
    IsentropicExponent.d    ; Kappa (cp/cv), dimensionless (e.g., 1.4 for diatomic)
    LEL_VolFraction.d       ; Lower Explosive Limit as volume fraction (0.0 - 1.0, 0.0 = inert)
    UEL_VolFraction.d       ; Upper Explosive Limit as volume fraction (0.0 - 1.0, 0.0 = inert)
    SafetyFactorK.d         ; Safety factor for Ex-calculations (typically 0.25 to 0.5)
  EndStructure

  ; --- Public Function Declarations ---
  
  ; Gas Constants & Densities
  Declare.d SpecificGasConstant(MolarMassKgMol.d)
  Declare.d GasDensity(PressurePascal.d, TemperatureKelvin.d, MolarMassKgMol.d, CompressibilityZ.d = 1.0)
  
  ; Volume Flow Conversions (STP <-> Operating)
  Declare.d NormalToOperatingFlow(NormalFlowNm3s.d, OperatingPressurePascal.d, OperatingTemperatureKelvin.d, CompressibilityZ.d = 1.0)
  Declare.d OperatingToNormalFlow(OperatingFlowM3s.d, OperatingPressurePascal.d, OperatingTemperatureKelvin.d, CompressibilityZ.d = 1.0)
  
  ; Compressible Orifice & Leak Flow (IEC 60079-10-1 / ISO 9300)
  Declare.d CriticalPressureRatio(IsentropicExponent.d)
  Declare.d LeakMassFlowRate(UpstreamPressurePa.d, DownstreamPressurePa.d, TemperatureKelvin.d, OrificeAreaSqm.d, DischargeCoeffCd.d, MolarMassKgMol.d, IsentropicExponent.d)
  
  ; Explosion Protection (ATEX / IEC 60079-10-1 Basics)
  Declare.d MassFlowToNormalVolumeRate(MassFlowKgS.d, MolarMassKgMol.d)
  Declare.d MinVentilationFlowForLEL(ReleaseVolFlowNm3s.d, LEL_VolFraction.d, SafetyFactorK.d = 0.25)
  Declare.d HypotheticalExplosiveVolumeVz(MinVentilationFlowM3s.d, AirChangesPerSecond.d, VentilationEfficiencyFactorF.d = 1.0)

EndDeclareModule

Module GasMath
  EnableExplicit

  Procedure.d SpecificGasConstant(MolarMassKgMol.d)
  ; ============================================================================
  ; NAME: SpecificGasConstant
  ; DESC: Calculates the specific gas constant R_s from the molar mass.
  ; VAR(MolarMassKgMol.d): Molar mass of the gas in kg/mol
  ; RET.d                : Specific gas constant in J/(kg·K)
  ; ============================================================================
    If MolarMassKgMol <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn #R_UNIVERSAL / MolarMassKgMol
  EndProcedure

  Procedure.d GasDensity(PressurePascal.d, TemperatureKelvin.d, MolarMassKgMol.d, CompressibilityZ.d = 1.0)
  ; ============================================================================
  ; NAME: GasDensity
  ; DESC: Calculates the real or ideal gas density under given pressure and temperature.
  ; VAR(PressurePascal.d)   : Absolute pressure in Pascals (Pa)
  ; VAR(TemperatureKelvin.d): Absolute temperature in Kelvin (K)
  ; VAR(MolarMassKgMol.d)   : Molar mass of the gas in kg/mol
  ; VAR(CompressibilityZ.d) : Real gas factor Z (1.0 for ideal gas)
  ; RET.d                   : Gas density in kg/m³
  ; ============================================================================
    If TemperatureKelvin <= 0.0 Or CompressibilityZ <= 0.0 : ProcedureReturn 0.0 : EndIf
    Protected Rs.d = SpecificGasConstant(MolarMassKgMol)
    If Rs = 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn PressurePascal / (CompressibilityZ * Rs * TemperatureKelvin)
  EndProcedure

  Procedure.d NormalToOperatingFlow(NormalFlowNm3s.d, OperatingPressurePascal.d, OperatingTemperatureKelvin.d, CompressibilityZ.d = 1.0)
  ; ============================================================================
  ; NAME: NormalToOperatingFlow
  ; DESC: Converts a standard volumetric flow rate (STP: 0°C, 1.01325 bar) into 
  ;       actual operating volumetric flow rate (Nm³/s -> m³/s).
  ; VAR(NormalFlowNm3s.d)          : Standard flow rate in Nm³/s
  ; VAR(OperatingPressurePascal.d) : Actual absolute pressure in Pascals (Pa)
  ; VAR(OperatingTemperatureKelvin.d): Actual temperature in Kelvin (K)
  ; VAR(CompressibilityZ.d)        : Real gas factor Z at operating conditions (default 1.0)
  ; RET.d                          : Actual operating volumetric flow rate in m³/s
  ; ============================================================================
    If OperatingPressurePascal <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn NormalFlowNm3s * (#STP_PRESSURE_PASCAL / OperatingPressurePascal) * (OperatingTemperatureKelvin / #STP_TEMPERATURE_KELVIN) * CompressibilityZ
  EndProcedure

  Procedure.d OperatingToNormalFlow(OperatingFlowM3s.d, OperatingPressurePascal.d, OperatingTemperatureKelvin.d, CompressibilityZ.d = 1.0)
  ; ============================================================================
  ; NAME: OperatingToNormalFlow
  ; DESC: Converts an actual operating volumetric flow rate into standard 
  ;       volumetric flow rate at STP (0°C, 1.01325 bar) (m³/s -> Nm³/s).
  ; VAR(OperatingFlowM3s.d)        : Actual operating flow rate in m³/s
  ; VAR(OperatingPressurePascal.d) : Actual absolute pressure in Pascals (Pa)
  ; VAR(OperatingTemperatureKelvin.d): Actual temperature in Kelvin (K)
  ; VAR(CompressibilityZ.d)        : Real gas factor Z at operating conditions (default 1.0)
  ; RET.d                          : Standard volumetric flow rate in Nm³/s
  ; ============================================================================
    If OperatingTemperatureKelvin <= 0.0 Or CompressibilityZ <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn OperatingFlowM3s * (OperatingPressurePascal / #STP_PRESSURE_PASCAL) * (#STP_TEMPERATURE_KELVIN / OperatingTemperatureKelvin) / CompressibilityZ
  EndProcedure

  Procedure.d CriticalPressureRatio(IsentropicExponent.d)
  ; ============================================================================
  ; NAME: CriticalPressureRatio
  ; DESC: Calculates the critical pressure ratio (p_crit / p_0) at which sonic 
  ;       (choked) flow occurs in a nozzle or leak orifice.
  ; VAR(IsentropicExponent.d): Adiabatic index kappa (cp/cv), dimensionless
  ; RET.d                    : Critical pressure ratio (dimensionless, ~0.528 for air)
  ; ============================================================================
    If IsentropicExponent <= 1.0 : ProcedureReturn 0.0 : EndIf
    Protected Exponent.d = IsentropicExponent / (IsentropicExponent - 1.0)
    ProcedureReturn Pow(2.0 / (IsentropicExponent + 1.0), Exponent)
  EndProcedure

  Procedure.d LeakMassFlowRate(UpstreamPressurePa.d, DownstreamPressurePa.d, TemperatureKelvin.d, OrificeAreaSqm.d, DischargeCoeffCd.d, MolarMassKgMol.d, IsentropicExponent.d)
  ; ============================================================================
  ; NAME: LeakMassFlowRate
  ; DESC: Calculates the gas mass release rate through an orifice or leak 
  ;       according to IEC 60079-10-1 (handles choked and subsonic flow).
  ; VAR(UpstreamPressurePa.d)  : Internal vessel/pipe absolute pressure in Pa
  ; VAR(DownstreamPressurePa.d): Ambient/downstream absolute pressure in Pa
  ; VAR(TemperatureKelvin.d)   : Gas temperature inside vessel/pipe in K
  ; VAR(OrificeAreaSqm.d)      : Cross-sectional area of the leak/hole in m²
  ; VAR(DischargeCoeffCd.d)    : Discharge coefficient (typically 0.6 to 0.8 for sharp leaks)
  ; VAR(MolarMassKgMol.d)      : Molar mass of the gas in kg/mol
  ; VAR(IsentropicExponent.d)  : Adiabatic index kappa (cp/cv)
  ; RET.d                      : Mass release rate in kg/s
  ; ============================================================================
    If UpstreamPressurePa <= DownstreamPressurePa Or UpstreamPressurePa <= 0.0 Or TemperatureKelvin <= 0.0 Or OrificeAreaSqm <= 0.0
      ProcedureReturn 0.0
    EndIf
    
    Protected Rs.d = SpecificGasConstant(MolarMassKgMol)
    If Rs <= 0.0 Or IsentropicExponent <= 1.0 : ProcedureReturn 0.0 : EndIf

    Protected PressureRatio.d = DownstreamPressurePa / UpstreamPressurePa
    Protected CritRatio.d     = CriticalPressureRatio(IsentropicExponent)
    Protected FlowFactor.d    = 0.0
    Protected Term1.d, Term2.d

    If PressureRatio <= CritRatio
      ; Choked (sonic) flow condition
      Term1 = IsentropicExponent / (Rs * TemperatureKelvin)
      Term2 = Pow(2.0 / (IsentropicExponent + 1.0), (IsentropicExponent + 1.0) / (IsentropicExponent - 1.0))
      FlowFactor = Sqr(Term1 * Term2)
    Else
      ; Subsonic flow condition
      Term1 = (2.0 * IsentropicExponent) / (Rs * TemperatureKelvin * (IsentropicExponent - 1.0))
      Term2 = Pow(PressureRatio, 2.0 / IsentropicExponent) - Pow(PressureRatio, (IsentropicExponent + 1.0) / IsentropicExponent)
      FlowFactor = Sqr(Term1 * Term2)
    EndIf

    ProcedureReturn DischargeCoeffCd * OrificeAreaSqm * UpstreamPressurePa * FlowFactor
  EndProcedure
  
    Procedure.d MassFlowToNormalVolumeRate(MassFlowKgS.d, MolarMassKgMol.d)
  ; ============================================================================
  ; NAME: MassFlowToNormalVolumeRate
  ; DESC: Converts a gas mass flow rate into a standard volumetric flow rate (STP).
  ; VAR(MassFlowKgS.d)   : Mass flow rate in kg/s
  ; VAR(MolarMassKgMol.d): Molar mass of the gas in kg/mol
  ; RET.d                : Standard volumetric flow rate in Nm³/s
  ; ============================================================================
    Protected NormalDensity.d = GasDensity(#STP_PRESSURE_PASCAL, #STP_TEMPERATURE_KELVIN, MolarMassKgMol, 1.0)
    If NormalDensity <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn MassFlowKgS / NormalDensity
  EndProcedure

  Procedure.d MinVentilationFlowForLEL(ReleaseVolFlowNm3s.d, LEL_VolFraction.d, SafetyFactorK.d = 0.25)
  ; ============================================================================
  ; NAME: MinVentilationFlowForLEL
  ; DESC: Calculates the minimum required fresh air volumetric flow rate to dilute 
  ;       a flammable gas release below a safe fraction of the LEL (IEC 60079-10-1).
  ; VAR(ReleaseVolFlowNm3s.d): Flammable gas release rate in Nm³/s
  ; VAR(LEL_VolFraction.d)   : Lower Explosive Limit as volume fraction (e.g., 0.044 for 4.4%)
  ; VAR(SafetyFactorK.d)     : Safety factor k applied to LEL (typically 0.25 for continuous, 0.5 for secondary)
  ; RET.d                    : Minimum required fresh air flow rate in m³/s
  ; ============================================================================
    If LEL_VolFraction <= 0.0 Or SafetyFactorK <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn ReleaseVolFlowNm3s / (SafetyFactorK * LEL_VolFraction)
  EndProcedure

  Procedure.d HypotheticalExplosiveVolumeVz(MinVentilationFlowM3s.d, AirChangesPerSecond.d, VentilationEfficiencyFactorF.d = 1.0)
  ; ============================================================================
  ; NAME: HypotheticalExplosiveVolumeVz
  ; DESC: Estimates the hypothetical volume Vz of a potentially explosive atmosphere 
  ;       around a release source according to IEC 60079-10-1.
  ; VAR(MinVentilationFlowM3s.d)      : Minimum required ventilation rate Q_min in m³/s
  ; VAR(AirChangesPerSecond.d)        : Room air change rate C in 1/s (Air changes per hour / 3600)
  ; VAR(VentilationEfficiencyFactorF.d): Mixing efficiency factor f (1.0 = ideal, up to 5.0 = impeded)
  ; RET.d                             : Hypothetical explosive volume Vz in m³
  ; ============================================================================
    If AirChangesPerSecond <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn (VentilationEfficiencyFactorF * MinVentilationFlowM3s) / AirChangesPerSecond
  EndProcedure

EndModule

;- --- Verification Test ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("GasMath Module - Technical Gases & Ex-Protection Check")
  
  ; 1. Volume Flow Conversion Test (STP <-> Operating)
  Define FlowNormal.d    = 100.0 / 3600.0 ; 100 Nm³/h in Nm³/s
  Define OpPressure.d    = 500000.0       ; 5.0 bar abs
  Define OpTemp.d        = 313.15         ; 40 °C
  
  Define FlowOperating.d = GasMath::NormalToOperatingFlow(FlowNormal, OpPressure, OpTemp)
  Define FlowBackCheck.d = GasMath::OperatingToNormalFlow(FlowOperating, OpPressure, OpTemp)
  
  PrintN("--- Volume Flow Conversion (STP <-> Operating) ---")
  PrintN("Normal Flow (Input)   : " + StrD(FlowNormal * 3600.0, 2) + " Nm³/h")
  PrintN("Operating Flow (5 bar): " + StrD(FlowOperating * 3600.0, 2) + " m³/h")
  PrintN("Back-Check Normal     : " + StrD(FlowBackCheck * 3600.0, 2) + " Nm³/h")
  PrintN("")
  
  ; 2. Methane (CH4) Leak & Ex-Protection Calculation
  Define Methane.GasMath::GasProperties
  Methane\Name               = "Methane (CH4)"
  Methane\MolarMassKgMol     = 0.01604
  Methane\IsentropicExponent = 1.31
  Methane\LEL_VolFraction    = 0.044   ; 4.4 Vol.-%
  Methane\UEL_VolFraction    = 0.170   ; 17.0 Vol.-%
  Methane\SafetyFactorK      = 0.25    ; Continuous grade of release
  
  Define HoleArea.d = 1.0e-6 ; 1 mm² in m²
  Define Cd.d       = 0.7
  
  Define LeakMass.d   = GasMath::LeakMassFlowRate(OpPressure, 101325.0, 293.15, HoleArea, Cd, Methane\MolarMassKgMol, Methane\IsentropicExponent)
  Define LeakVolNm3.d = GasMath::MassFlowToNormalVolumeRate(LeakMass, Methane\MolarMassKgMol)
  Define MinAirFlow.d = GasMath::MinVentilationFlowForLEL(LeakVolNm3, Methane\LEL_VolFraction, Methane\SafetyFactorK)
  
  PrintN("--- Leak & Ex-Protection Simulation (" + Methane\Name + ") ---")
  PrintN("Leak Mass Flow Rate   : " + StrD(LeakMass * 1000.0, 4) + " g/s")
  PrintN("Leak Volume Flow      : " + StrD(LeakVolNm3 * 3600.0, 4) + " Nm³/h")
  PrintN("Min Ventilation Req.  : " + StrD(MinAirFlow * 3600.0, 2) + " m³/h")
  Input()
CompilerEndIf

 
; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 2
; Folding = ---
; EnableXP
; DPIAware