; ===========================================================================
;  FILE: PbFw_Module_HOil.pb
;  NAME: Module Hydraulice Oil HOil::
;  DESC: Module for hydraulic mineral oils (ISO VG / HLP Standards)
; ===========================================================================

XIncludeFile "PbFw_Module_FluidMath.pb"

DeclareModule HOil
  EnableExplicit
  
  ; Constants
  #OIL_DEFAULT_DENSITY               = 875.0
  #OIL_EXP_COEFF                     = 0.000700
  #OIL_TEMP_CORRECTION               = 0.00000085
  #OIL_BULK_MODULUS_HYDRAULIC        = 16000.0
  
  Declare.d GetHydraulicOilCoeff(Temperature.d)
  Declare.d GetOilDensity(Temperature.d)
  
  Declare.d VolumeFlowToVelocity(VolumeFlow_m3h.d, PipeDiameter_m.d)

  ; Volume Expansion
  Declare.d CalculateDeltaVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
  Declare.d CalculateNewVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
  Declare.d CalculatePressureRise(ExpansionCoeff.d, BulkModulus.d, TempDifference.d)
  
  ;- Viscosity
  Declare.d GetOilKinematicViscosity(Temperature.d)
  Declare.d GetOilViscosityAdjustedForPressure(AtmosphericViscosity.d, Pressure_bar.d)
  Declare.d GetReynoldsNumber(Velocity.d, PipeDiameter_m.d, Temperature.d, Pressure_bar.d = 0.0)
  Declare.d GetPipePressureDrop(Length_m.d, PipeDiameter_m.d, Velocity.d, Temperature.d, Pressure_bar.d = 0.0, Roughness_mm.d = 0.02)
  
    ; Calculates the critical air saturation pressure (Ausgasungsdruck) based on temperature and dissolved gas volume
  Declare.d GetOilSaturationPressure_Pa(Temperature.d, DissolvedGasVolPct.d = 9.0)

EndDeclareModule

Module HOil
  EnableExplicit
  
  ;- --- Temperature Functions ---

  ; ======================================================================
  ; NAME: GetHydraulicOilCoeff
  ; DESC: Returns the hydraulic oil expansion coefficient adjusted for temperature
  ; VAR(Temperature.d): Fluid temperature [°C]
  ; RET.d: Volumetric expansion coefficient [1/K]
  ; ======================================================================
  Procedure.d GetHydraulicOilCoeff(Temperature.d)
    Protected DeltaT.d = Temperature - 20.0
    ProcedureReturn #OIL_EXP_COEFF + (DeltaT * #OIL_TEMP_CORRECTION)
  EndProcedure

  ; ======================================================================
  ; NAME: GetOilDensity
  ; DESC: Approximates mineral hydraulic oil density based on temperature
  ; VAR(Temperature.d): Fluid temperature [°C]
  ; RET.d: Oil density [kg/m³]
  ; ======================================================================
  Procedure.d GetOilDensity(Temperature.d)
    ProcedureReturn #OIL_DEFAULT_DENSITY - 0.65 * (Temperature - 15.0)
  EndProcedure
  
  ; ======================================================================
  ; NAME: VolumeFlowToVelocity
  ; DESC: Calculates the internal pipe velocity to prevent cavitation/erosion.
  ; VAR(VolumeFlow_m3h.d): Volumetric flow rate from system [m³/h]
  ; VAR(PipeDiameter_m.d): Pipe inner diameter [m]
  ; RET.d: Velocity [m/s]
  ; ======================================================================
  Procedure.d VolumeFlowToVelocity(VolumeFlow_m3h.d, PipeDiameter_m.d)
    ProcedureReturn FluidMath::VolumeFlowToVelocity(VolumeFlow_m3h, PipeDiameter_m)
  EndProcedure
 
  ;- --- Volume Expansion ---
  Procedure.d CalculateDeltaVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
    ProcedureReturn InitialVolume * ExpansionCoeff * TempDifference
  EndProcedure
  
  Procedure.d CalculateNewVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
    ProcedureReturn InitialVolume * (1.0 + (ExpansionCoeff * TempDifference))
  EndProcedure
  
  Procedure.d CalculatePressureRise(ExpansionCoeff.d, BulkModulus.d, TempDifference.d)
    ProcedureReturn BulkModulus * ExpansionCoeff * TempDifference
  EndProcedure
  
  ;- --- Viscosity ---
  
  ; ======================================================================
  ; NAME: GetOilKinematicViscosity
  ; DESC: Calculates viscosity (nu) using a Vogel-Equation tuned for ISO VG 46.
  ;       Captures the extreme thickening behavior of oil when cold.
  ; VAR(Temperature.d): Fluid temperature [°C] (Valid: -10.0 to 100.0 °C)
  ; RET.d: Kinematic viscosity [mm²/s] (cSt)
  ; ======================================================================
  Procedure.d GetOilKinematicViscosity(Temperature.d)
    If Temperature < -10.0 : Temperature = -10.0 : EndIf
    ProcedureReturn 0.0631 * Exp(985.3 / (Temperature + 97.4))
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetOilViscosityAdjustedForPressure
  ; DESC: Adjusts atmospheric viscosity for high-pressure loops (Barus Effect)
  ; VAR(AtmosphericViscosity.d): Kinematic viscosity at 0 bar gauge [mm²/s]
  ; VAR(Pressure_bar.d): Local operational line pressure [bar]
  ; RET.d: Pressure-adjusted kinematic viscosity [mm²/s]
  ; ======================================================================
  Procedure.d GetOilViscosityAdjustedForPressure(AtmosphericViscosity.d, Pressure_bar.d)
    If Pressure_bar <= 0.0 : ProcedureReturn AtmosphericViscosity : EndIf
    ProcedureReturn AtmosphericViscosity * Exp(0.0022 * Pressure_bar)
  EndProcedure
  
  
  ; ======================================================================
  ; NAME: GetReynoldsNumber
  ; DESC: Calculates the dimensionless Reynolds Number (Re = v * d / nu)
  ; ======================================================================
  Procedure.d GetReynoldsNumber(Velocity.d, PipeDiameter_m.d, Temperature.d, Pressure_bar.d = 0.0)
    Protected BaseVisc.d = GetOilKinematicViscosity(Temperature)
    Protected EffectiveVisc.d = GetOilViscosityAdjustedForPressure(BaseVisc, Pressure_bar)
    
    ; Route directly to FluidMath module
    ProcedureReturn FluidMath::GetReynoldsNumber(Velocity, PipeDiameter_m, EffectiveVisc)
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetPipePressureDrop
  ; DESC: Calculates pressure drop of a straight pipe segment (Darcy-Weisbach)
  ;       with embedded real-time Barus Effect viscosity corrections.
  ; VAR(Length_m.d): Pipe segment length [m]
  ; VAR(PipeDiameter_m.d): Internal pipe diameter [m]
  ; VAR(Velocity.d): Flow velocity [m/s]
  ; VAR(Density.d): Fluid density [kg/m³]
  ; VAR(KinematicViscosity.d): Base atmospheric viscosity [mm²/s]
  ; VAR(Pressure_bar.d): Operational baseline system gauge pressure [bar]
  ; VAR(Roughness_mm.d): Absolute pipe wall roughness [mm] (Default: 0.02)
  ; RET.d: Pressure loss across the pipe segment [bar]
  ; ======================================================================
  Procedure.d GetPipePressureDrop(Length_m.d, PipeDiameter_m.d, Velocity.d, Temperature.d, Pressure_bar.d = 0.0, Roughness_mm.d = 0.02)
    Protected Rho.d = GetOilDensity(Temperature)
    Protected BaseVisc.d = GetOilKinematicViscosity(Temperature)
    Protected EffectiveVisc.d = GetOilViscosityAdjustedForPressure(BaseVisc, Pressure_bar)
    
    ; Chain FluidMath formulas together
    Protected Re.d = FluidMath::GetReynoldsNumber(Velocity, PipeDiameter_m, EffectiveVisc)
    Protected Lambda.d = FluidMath::GetFrictionFactor(Re, PipeDiameter_m, Roughness_mm)
    
    ProcedureReturn FluidMath::GetPipePressureDrop(Length_m, PipeDiameter_m, Velocity, Rho, Lambda)
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetOilSaturationPressure_Pa
  ; DESC: Computes the critical pressure barrier where dissolved air starts
  ;       to outgas from mineral oil (Henry's Law saturation limit).
  ; VAR(Temperature.d): Fluid temperature [°C] (Valid: -10.0 to 100.0 °C)
  ; VAR(DissolvedGasVolPct.d): Amount of dissolved air in volume percent (Default: 9.0 vol%)
  ; RET.d: Critical pressure threshold [Pa]. Below this value, outgassing occurs!
  ; ======================================================================
  Procedure.d GetOilSaturationPressure_Pa(Temperature.d, DissolvedGasVolPct.d = 9.0)
    ; Guard boundaries for physical fluid runtime
    If Temperature < -10.0 : Temperature = -10.0 : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    If DissolvedGasVolPct < 0.0  : DissolvedGasVolPct = 0.0  : EndIf
    If DissolvedGasVolPct > 12.0 : DissolvedGasVolPct = 12.0 : EndIf
    
    ; Bunsen solubility coefficient alpha for air in mineral oil drops non-linearly with heat.
    ; At 20°C alpha is approx 0.09 (9%). At 80°C oil dissolves less gas, raising internal tension.
    Protected BunsenAlpha.d = 0.095 - (0.00015 * Temperature)
    
    ; Henry's Law: p_sat = V_gas / alpha * Atmospheric Baseline Pressure
    Protected ReferencePressure_Pa.d = 101325.0
    Protected SaturationPressure_Pa.d = (DissolvedGasVolPct / 100.0) / BunsenAlpha * ReferencePressure_Pa
    
    ; Pure thermal vapor pressure of heavy hydrocarbons (mineral oil base baseline is tiny but added)
    Protected OilVaporPress_Pa.d = 0.01 * Exp(0.045 * Temperature)
    
    ProcedureReturn SaturationPressure_Pa + OilVaporPress_Pa
  EndProcedure

  ; Expansion Wrappers
EndModule

; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  XIncludeFile "PbFw_Module_FluidDrive.pb" ; FluidDrive:: Pumps & Fans Curves
  
  ; Reference parameters for standard mineral oil loop testing
  Define T_Cold.d = 15.0, T_Hot.d = 65.0
  Define PipeDN.d = 0.032, TargetFlow.d = 4.5
  Define Length.d = 30.0, Roughness.d = 0.02
  
  Debug "======================================================================"
  Debug "===               HYDRAULIC OIL CORE VERIFICATION SUITE            ==="
  Debug "======================================================================"
  
  ; ============================================================================
  ; TEST 1: STOFFWERTE UND THERMO-PHYSIKALISCHE ANALYSE (ORIGINAL)
  ; ============================================================================
  Define Rho_C.d = HOil::GetOilDensity(T_Cold)
  Define Rho_H.d = HOil::GetOilDensity(T_Hot)
  Define Visc_C.d = HOil::GetOilKinematicViscosity(T_Cold)
  Define Visc_H.d = HOil::GetOilKinematicViscosity(T_Hot)
  
  Debug "=== TEST 1: THERMO-PHYSICAL PROPERTY EXPANSION ==="
  Debug "Cold State (" + StrD(T_Cold,1) + "°C) -> Density: " + StrD(Rho_C,1) + " kg/m³ | Visc: " + StrD(Visc_C,2) + " mm²/s"
  Debug "Hot State  (" + StrD(T_Hot,1) + "°C) -> Density: " + StrD(Rho_H,1) + " kg/m³ | Visc: " + StrD(Visc_H,2) + " mm²/s"
  Debug "----------------------------------------------------------------------"
  
  ; ============================================================================
  ; TEST 2: HOCHDRUCK-VISKOSITÄTSKORREKTUR (ORIGINAL)
  ; ============================================================================
  Define HighPressure.d = 250.0 ; 250 bar system pressure
  Define Visc_Press.d = HOil::GetOilViscosityAdjustedForPressure(Visc_H, HighPressure)
  
  Debug "=== TEST 2: HIGH-PRESSURE VISCOSITY PIEZO-CORRECTION ==="
  Debug "Viscosity at Atmospheric pressure (65°C): " + StrD(Visc_H, 2) + " mm²/s"
  Debug "Viscosity adjusted for " + StrD(HighPressure,0) + " bar (65°C)  : " + StrD(Visc_Press, 2) + " mm²/s"
  Debug "-> Viscosity amplification factor       : " + StrD(Visc_Press / Visc_H, 2) + "x thicker!"
  Debug "----------------------------------------------------------------------"
  
  ; ============================================================================
  ; TEST 3: STRÖMUNGSMECHANIK UND GERADER DRUCKVERLUST (ORIGINAL WRAPPER)
  ; ============================================================================
  Define Velocity.d = HOil::VolumeFlowToVelocity(TargetFlow, PipeDN)
  Define DP_System.d = HOil::GetPipePressureDrop(Length, PipeDN, Velocity, T_Hot, HighPressure, Rough)
  
  Debug "=== TEST 3: COMPONENT HYDRAULIC LINE LOSS ANALYSIS ==="
  Debug "Flow Configuration: " + StrD(TargetFlow, 1) + " m³/h through DN32 Pipe (" + StrD(Velocity, 2) + " m/s)"
  Debug "Linear Friction Drop over " + StrD(Length,0) + "m Section: " + StrD(DP_System, 4) + " bar"
  Debug "----------------------------------------------------------------------"

  ; ============================================================================
  ; TEST 4: HENRY-LUFTAUSGASUNG UND KAVITATIONSSCHUTZ (NEW)
  ; ============================================================================
  ; Boundary suction conditions at the pump manifold
  Define StaticSuctionPress_Pa.d = 92000.0 ; Slight vacuum at pump inlet port (0.92 bar abs)
  Define PumpNpshRequired_m.d = 3.0       ; Axial piston pump threshold [m]
  
  ; 1. Calculate the critical pressure barrier where dissolved air forces its way out
  Define P_Saturation.d = HOil::GetOilSaturationPressure_Pa(T_Hot, 9.0)
  
  ; 2. Solve available system pressure head (NPSH_a) using the critical outgassing limit
  Define Npsh_Available.d = FluidDrive::GetNPSH_Available(StaticSuctionPress_Pa, P_Saturation, Velocity, Rho_H)
  
  ; 3. Execute core security safety envelope check via FluidDrive engine
  Define IsSafe.i = FluidDrive::CheckCavitationSafety(Npsh_Available, PumpNpshRequired_m, 0.5)
  
  Debug "=== TEST 4: HYDRAULIC OIL OUTGASSING & BUBBLE SEPARATION ==="
  Debug "    Inlet Manifold Absolute Pressure : " + Str(StaticSuctionPress_Pa) + " Pa (" + StrD(StaticSuctionPress_Pa / 100000.0, 2) + " bar abs)"
  Debug "    CRITICAL OUTGASSING PRESSURE (p_sat): " + Str(P_Saturation) + " Pa (" + StrD(P_Saturation / 100000.0, 2) + " bar abs)"
  Debug "    Available System Net Head above Gas : " + StrD(Npsh_Available, 2) + " meters oil column [m]"
  Debug "    Manufacturer Required Pump Head     : " + StrD(PumpNpshRequired_m, 2) + " meters oil column [m]"
  
  If IsSafe = #True
    Debug "    HYDRAULIC DRIVE SAFETY ZONE        : OK (Oil flows homogeneously without bubble separation)"
  Else
    Debug "    HYDRAULIC DRIVE SAFETY ZONE        : CRITICAL! RISK OF MICRO-BUBBLE OUTGASSING & DIESEL-EFFECT!"
  EndIf
  Debug "======================================================================"
  
CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 186
; FirstLine = 179
; Folding = ---
; DPIAware
; CPU = 5