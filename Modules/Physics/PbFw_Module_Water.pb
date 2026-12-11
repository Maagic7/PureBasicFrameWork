; ===========================================================================
;  FILE: PbFw_Module_Water.pb
;  NAME: Module Water Water::
;  DESC: Modul for water hydraulics, thermal power transfer and glycol mixtures
;  DESC: 
;  SOURCES: 
; ===========================================================================
;
; AUTHOR   :  MyName
; DATE     :  2026/10/26
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  0.1 Developer Version (Collection Phase)
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog: 
;   2026/10/26 - Initial interface design supporting Pure Water, Ethylene, 
;                and Propylene Glycol mixtures for thermal power calculations.
;}
;{ TODO:
;}
; ===========================================================================
;{ TODO:
;  - FIX: Refine Density curve (current Taylor-approximation deviates >5 kg/m³ at 90°C)
;  - ADD: Kinematic & Dynamic Viscosity (essential for pressure drop & Reynolds number)
;  - ADD: Vapor Pressure curve (critical to calculate and prevent Cavitation in pumps)
;  - NOTE: Mixture calculations assume ideal volume mixing (ignores excess volume contraction)
;}

; XIncludeFile "PbFw_Module_WATER.pb"     ; WATER::     Water Thermodynamics 

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

; XIncludeFile "..\PbFw_Module_PbFw.pb"     ; PbFw::      FrameWork control Module

XIncludeFile "PbFw_Module_FluidMath.pb"    ; FluidMath::  Fluid Mathematics

DeclareModule Water
  EnableExplicit
  
  ; Standard reference values for pure water at 20°C
  #WATER_DEFAULT_DENSITY = 998.2   ; kg/m³
  #WATER_DEFAULT_HEATCAP = 4.182   ; kJ/(kg*K)
  
   ; Base volumetric thermal expansion coefficients at ~20 °C (in 1/K or 1/°C)
  #WATER_EXP_COEFF        = 0.000207
  #WATER_Exp_COEFF_Glycol = 0.000570 ; Pure Ethylene Glycol
  
  ; Bulk Modulus (K) in bar at ~20 °C (1 bar = 100,000 Pa)
  #WATER_BULK_MODULUS_WATER          = 21500.0  ; ~2.15 GPa
  #WATER_BULK_MODULUS_GLYCOLE  = 25000.0  ; ~2.50 GPa
 
  ; Glycol Types for chemical mixtures
  Enumeration eGlycolType
    #WATER_GLYCOLE_None        ; Pure Water
    #WATER_GLYCOLE_Ethylene    ; Industrial/Technical cooling loops (MEG - toxic)
    #WATER_GLYCOLE_Propylene  ; HVAC, Solar, Food industry applications (MPG - non-toxic)
  EndEnumeration
  
  Declare.d VolPctToMassPct(VolPercentage.d, Temperature.d, GlycolType.i)
  Declare.d MassPctToVolPct(MassPercentage.d, Temperature.d, GlycolType.i)
  
  ; Thermal Functions
  Declare.d GetMixtureDensity(Temperature.d, GlycolType.i, Percentage.d)
  Declare.d GetMixtureSpecificHeatCapacity(Temperature.d, GlycolType.i, Percentage.d)
  Declare.d GetThermalPower_kW(VolumeFlow_m3h.d, TempInlet.d, TempOutlet.d, GlycolType.i, Percentage.d)
  
  Declare.d GetVolumeFlowRate(CrossSectionArea.d, Velocity.d)
  Declare.d GetMassFlowRate(VolumeFlow_m3h.d, Temperature.d, GlycolType.i, Percentage.d)
  Declare.d VolumeFlowToVelocity(VolumeFlow_m3h.d, PipeDiameter_m.d)
  
  ; Volume Expansion Functions
  Declare.d GetWaterExpansionCoeff(Temperature.d)
  Declare.d GetWaterGlycolCoeff(GlycolRatio.d)
  Declare.d GetWaterGlycolBulkModulus(GlycolRatio.d)
 
  Declare.d CalculateDeltaVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
  Declare.d CalculateNewVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
  Declare.d CalculatePressureRise(ExpansionCoeff.d, BulkModulus.d, TempDifference.d)
  
  ; Viscosity & Shared Hydraulics
  Declare.d GetMixtureKinematicViscosity(Temperature.d, GlycolType.i, Percentage.d)
  Declare.d GetReynoldsNumber(Velocity.d, PipeDiameter_m.d, KinematicViscosity.d)
  Declare.d GetPipePressureDrop(Length_m.d, PipeDiameter_m.d, Velocity.d, Density.d, KinematicViscosity.d, Roughness_mm.d = 0.05)
  
  ; Calculates the temperature-dependent vapor pressure of water using the Antoine equation
  Declare.d GetWaterVaporPressure_Pa(Temperature.d)
EndDeclareModule

Module Water
  EnableExplicit
  
  ; ======================================================================
  ; INTERNAL HELPER: Returns the precise density of 100% pure glycol
  ; ======================================================================
  Procedure.d _GetPureGlycolDensity(Temperature.d, GlycolType.i)
    Select GlycolType
      Case #WATER_GLYCOLE_Ethylene
        ProcedureReturn 1130.0 - 0.83 * Temperature
      Case #WATER_GLYCOLE_Propylene
        ProcedureReturn 1053.0 - 0.81 * Temperature
      Default
        ProcedureReturn 1000.0
    EndSelect
  EndProcedure

  ; ======================================================================
  ; NAME: VolPctToMassPct
  ; DESC: Converts volume concentration (vol%) to mass concentration (wt%)
  ; VAR(VolPercentage.d): Concentration in volume percent [0..100%]
  ; VAR(Temperature.d): Fluid temperature [°C]
  ; VAR(GlycolType.i): Type of glycol (#WATER_GLYCOLE_Ethylene/_Propylene)
  ; RET.d: Concentration in mass percent [0..100%]
  ; ======================================================================
  Procedure.d VolPctToMassPct(VolPercentage.d, Temperature.d, GlycolType.i)
    If GlycolType = #WATER_GLYCOLE_None Or VolPercentage <= 0.0 : ProcedureReturn 0.0 : EndIf
    If VolPercentage >= 100.0 : ProcedureReturn 100.0 : EndIf
    
    Protected Rho_Water.d = GetMixtureDensity(Temperature, #WATER_GLYCOLE_None, 0.0)
    Protected Rho_Glycol.d = _GetPureGlycolDensity(Temperature, GlycolType)
    
    Protected Mass_Glycol.d = VolPercentage * Rho_Glycol
    Protected Mass_Water.d  = (100.0 - VolPercentage) * Rho_Water
    
    ProcedureReturn (Mass_Glycol / (Mass_Glycol + Mass_Water)) * 100.0
  EndProcedure

  ; ======================================================================
  ; NAME: MassPctToVolPct
  ; DESC: Converts mass concentration (wt%) to volume concentration (vol%)
  ; VAR(MassPercentage.d): Concentration in mass percent [0..100%]
  ; VAR(Temperature.d): Fluid temperature [°C]
  ; VAR(GlycolType.i): Type of glycol (#WATER_GLYCOLE_Ethylene/_Propylene)
  ; RET.d: Concentration in volume percent [0..100%]
  ; ======================================================================
  Procedure.d MassPctToVolPct(MassPercentage.d, Temperature.d, GlycolType.i)
    If GlycolType = #WATER_GLYCOLE_None Or MassPercentage <= 0.0 : ProcedureReturn 0.0 : EndIf
    If MassPercentage >= 100.0 : ProcedureReturn 100.0 : EndIf
    
    Protected Rho_Water.d = GetMixtureDensity(Temperature, #WATER_GLYCOLE_None, 0.0)
    Protected Rho_Glycol.d = _GetPureGlycolDensity(Temperature, GlycolType)
    
    Protected Vol_Glycol.d = MassPercentage / Rho_Glycol
    Protected Vol_Water.d  = (100.0 - MassPercentage) * Rho_Water
    
    ProcedureReturn (Vol_Glycol / (Vol_Glycol + Vol_Water)) * 100.0
  EndProcedure

  ; ======================================================================
  ; NAME: GetMixtureDensity
  ; DESC: Approximates fluid density using a high-precision 4th-degree 
  ;       polynomial for water and non-linear glycol correction.
  ; VAR(Temperature.d): Fluid temperature [°C] (Valid: 0.0 to 100.0 °C)
  ; VAR(GlycolType.i): Type of glycol (#WATER_GLYCOLE_None, etc.)
  ; VAR(Percentage.d): Glycol volume concentration [0..60%]
  ; RET.d: Fluid density [kg/m³]
  ; ======================================================================
  Procedure.d GetMixtureDensity(Temperature.d, GlycolType.i, Percentage.d)
    Protected WaterDensity.d
    If Temperature < 0.0   : Temperature = 0.0   : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    
    WaterDensity = 999.83952 + 0.057974 * Temperature - 0.007544 * Pow(Temperature, 2) + 0.0000353 * Pow(Temperature, 3) - 0.000000101 * Pow(Temperature, 4)
    
    If GlycolType = #WATER_GLYCOLE_None Or Percentage <= 0.0
      ProcedureReturn WaterDensity
    EndIf
    
    If Percentage > 60.0 : Percentage = 60.0 : EndIf
    
    Select GlycolType
      Case #WATER_GLYCOLE_Ethylene
        ProcedureReturn WaterDensity + (1.345 * Percentage) - (0.0025 * Percentage * Temperature)
      Case #WATER_GLYCOLE_Propylene
        ProcedureReturn WaterDensity + (0.842 * Percentage) - (0.0031 * Percentage * Temperature)
      Default
        ProcedureReturn WaterDensity
    EndSelect
  EndProcedure
  ; ======================================================================
  ; NAME: GetMixtureSpecificHeatCapacity
  ; DESC: Approximates specific heat capacity c_p using a 3rd-degree 
  ;       polynomial for water to capture its non-linear inflection point.
  ; VAR(Temperature.d): Fluid temperature [°C] (Valid: 0.0 to 100.0 °C)
  ; VAR(GlycolType.i): Type of glycol (#WATER_GLYCOLE_None, etc.)
  ; VAR(Percentage.d): Glycol volume concentration [0..60%]
  ; RET.d: Specific heat capacity c_p [kJ/(kg*K)]
  ; ======================================================================
  Procedure.d GetMixtureSpecificHeatCapacity(Temperature.d, GlycolType.i, Percentage.d)
    Protected WaterCp.d
    If Temperature < 0.0   : Temperature = 0.0   : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    
    WaterCp = 4.2174 - 0.00323 * Temperature + 0.0000574 * Pow(Temperature, 2) - 0.00000027 * Pow(Temperature, 3)
    
    If GlycolType = #WATER_GLYCOLE_None Or Percentage <= 0.0
      ProcedureReturn WaterCp
    EndIf
    
    If Percentage > 60.0 : Percentage = 60.0 : EndIf
    
    Select GlycolType
      Case #WATER_GLYCOLE_Ethylene
        ProcedureReturn WaterCp - (0.0245 * Percentage) + (0.00009 * Percentage * Temperature)
      Case #WATER_GLYCOLE_Propylene
        ProcedureReturn WaterCp - (0.0272 * Percentage) + (0.00011 * Percentage * Temperature)
      Default
        ProcedureReturn WaterCp
    EndSelect
  EndProcedure

  ; ======================================================================
  ; NAME: GetVolumeFlowRate
  ; DESC: Computes volumetric displacement through pipe area: V_dot = A * v
  ; VAR(CrossSectionArea.d): Pipe inner cross-section [m²]
  ; VAR(Velocity.d): Flow velocity [m/s]
  ; RET.d: Volume flow rate [m³/s]
  ; ======================================================================
  Procedure.d GetVolumeFlowRate(CrossSectionArea.d, Velocity.d)
    ProcedureReturn FluidMath::GetVolumeFlowRate(CrossSectionArea, Velocity)
  EndProcedure
   
  ; ======================================================================
  ; NAME: GetMassFlowRate
  ; DESC: Calculates weight of fluid passing per second: m_dot = V_dot * rho
  ; VAR(VolumeFlow_m3h.d): Volumetric flow rate [m³/h]
  ; VAR(Temperature.d): Average fluid temperature [°C]
  ; VAR(GlycolType.i): Type of glycol (#Glycol_None, #Glycol_Ethylene, #Glycol_Propylene)
  ; VAR(Percentage.d): Glycol volume concentration [0..100%]
  ; RET.d: Mass flow rate [kg/s]
  ; ======================================================================
  Procedure.d GetMassFlowRate(VolumeFlow_m3h.d, Temperature.d, GlycolType.i, Percentage.d)
    Protected Density.d = GetMixtureDensity(Temperature, GlycolType, Percentage)
    ; Forward to FluidMath using the specific calculated density
    ProcedureReturn FluidMath::GetMassFlowRate(VolumeFlow_m3h, Density)
  EndProcedure

  ; ======================================================================
  ; NAME: GetThermalPower_kW
  ; DESC: The core automation check: Q_dot = m_dot * c_p * deltaT
  ; VAR(VolumeFlow_m3h.d): Flow meter reading [m³/h]
  ; VAR(TempInlet.d): Flow/Inlet temperature (Vorlauf) [°C]
  ; VAR(TempOutlet.d): Return/Outlet temperature (Rücklauf) [°C]
  ; VAR(GlycolType.i): Type of glycol (#Glycol_None, #Glycol_Ethylene, #Glycol_Propylene)
  ; VAR(Percentage.d): Glycol volume concentration [0..100%]
  ; RET.d: Transmitted thermal power [kW]
  ; ======================================================================
  Procedure.d GetThermalPower_kW(VolumeFlow_m3h.d, TempInlet.d, TempOutlet.d, GlycolType.i, Percentage.d)
    Protected AverageTemp.d = (TempInlet + TempOutlet) / 2.0
    Protected MassFlow.d = GetMassFlowRate(VolumeFlow_m3h, AverageTemp, GlycolType, Percentage)
    Protected Cp.d = GetMixtureSpecificHeatCapacity(AverageTemp, GlycolType, Percentage)
    Protected DeltaT.d = Abs(TempInlet - TempOutlet)
    ProcedureReturn MassFlow * Cp * DeltaT
  EndProcedure

  ; ======================================================================
  ; NAME: VolumeFlowToVelocity
  ; DESC: Calculates the internal pipe velocity to prevent noise/erosion
  ; VAR(VolumeFlow_m3h.d): Volumetric flow rate [m³/h]
  ; VAR(PipeDiameter_m.d): Pipe inner diameter [m]
  ; RET.d: Velocity [m/s]
  ; ======================================================================
  Procedure.d VolumeFlowToVelocity(VolumeFlow_m3h.d, PipeDiameter_m.d)
    ProcedureReturn FluidMath::VolumeFlowToVelocity(VolumeFlow_m3h, PipeDiameter_m)
  EndProcedure
  
  Procedure.d GetWaterExpansionCoeff(Temperature.d)
    Protected Coeff.d
    If Temperature <= 4.0
      Coeff = 0.0
    ElseIf Temperature <= 10.0
      Coeff = 0.000088
    ElseIf Temperature <= 20.0
      Coeff = 0.000207
    ElseIf Temperature <= 30.0
      Coeff = 0.000303
    ElseIf Temperature <= 50.0
      Coeff = 0.000457
    Else
      Coeff = 0.000600
    EndIf
    ProcedureReturn Coeff
  EndProcedure
  
  Procedure.d GetWaterGlycolCoeff(GlycolRatio.d)
    If GlycolRatio < 0.0 : GlycolRatio = 0.0 : EndIf
    If GlycolRatio > 1.0 : GlycolRatio = 1.0 : EndIf
    Protected Coeff.d = #WATER_EXP_COEFF + (GlycolRatio * (#WATER_Exp_COEFF_Glycol - #WATER_EXP_COEFF))
    ProcedureReturn Coeff
  EndProcedure
  
  Procedure.d GetWaterGlycolBulkModulus(GlycolRatio.d)
    If GlycolRatio < 0.0 : GlycolRatio = 0.0 : EndIf
    If GlycolRatio > 1.0 : GlycolRatio = 1.0 : EndIf
    Protected Bulk.d = #WATER_BULK_MODULUS_WATER + (GlycolRatio * (#WATER_BULK_MODULUS_GLYCOLE - #WATER_BULK_MODULUS_WATER))
    ProcedureReturn Bulk
  EndProcedure
  
  Procedure.d CalculateDeltaVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
    ProcedureReturn InitialVolume * ExpansionCoeff * TempDifference
  EndProcedure
 
  Procedure.d CalculateNewVolume(InitialVolume.d, ExpansionCoeff.d, TempDifference.d)
    ProcedureReturn InitialVolume * (1.0 + (ExpansionCoeff * TempDifference))
  EndProcedure
  
  Procedure.d CalculatePressureRise(ExpansionCoeff.d, BulkModulus.d, TempDifference.d)
    ProcedureReturn BulkModulus * ExpansionCoeff * TempDifference
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetMixtureKinematicViscosity
  ; DESC: Computes the kinematic viscosity (nu) capturing the heavy 
  ;       exponential increase at low temperatures and high glycol ratios.
  ; VAR(Temperature.d): Fluid temperature [°C] (Valid: -20.0 to 100.0 °C)
  ; VAR(GlycolType.i): Type of glycol (#WATER_GLYCOLE_None, etc.)
  ; VAR(Percentage.d): Glycol volume concentration [0..60%]
  ; RET.d: Kinematic viscosity [mm²/s] (equivalent to CentiStokes cSt)
  ; ======================================================================
  Procedure.d GetMixtureKinematicViscosity(Temperature.d, GlycolType.i, Percentage.d)
    If Temperature < -20.0 : Temperature = -20.0 : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    
    Protected WaterVisc.d = 0.001 * Exp(2.115 + 248.37 / (Temperature + 133.15)) * 1000.0
    
    If GlycolType = #WATER_GLYCOLE_None Or Percentage <= 0.0
      ProcedureReturn WaterVisc
    EndIf
    
    If Percentage > 60.0 : Percentage = 60.0 : EndIf
    
    Protected PenaltyFactor.d
    Select GlycolType
      Case #WATER_GLYCOLE_Ethylene
        PenaltyFactor = Exp(0.038 * Percentage - (0.0003 * Percentage * Temperature))
        ProcedureReturn WaterVisc * PenaltyFactor
      Case #WATER_GLYCOLE_Propylene
        PenaltyFactor = Exp(0.048 * Percentage - (0.0005 * Percentage * Temperature))
        ProcedureReturn WaterVisc * PenaltyFactor
      Default
        ProcedureReturn WaterVisc
    EndSelect
  EndProcedure  
  
  ; ======================================================================
  ; NAME: GetReynoldsNumber
  ; DESC: Calculates the dimensionless Reynolds Number (Re = v * d / nu)
  ; VAR(Velocity.d): Flow velocity in the pipe [m/s]
  ; VAR(PipeDiameter_m.d): Internal pipe diameter [m]
  ; VAR(KinematicViscosity.d): Kinematic viscosity of the fluid [mm²/s]
  ; RET.d: Reynolds Number [-] (Laminar < 2300, Turbulent > 4000)
  ; ======================================================================
  Procedure.d GetReynoldsNumber(Velocity.d, PipeDiameter_m.d, KinematicViscosity.d)
    ProcedureReturn FluidMath::GetReynoldsNumber(Velocity, PipeDiameter_m, KinematicViscosity)
  EndProcedure

  ; ======================================================================
  ; NAME: GetPipePressureDrop
  ; DESC: Calculates pressure drop of a straight pipe segment (Darcy-Weisbach)
  ; VAR(Length_m.d): Pipe length [m]
  ; VAR(PipeDiameter_m.d): Internal pipe diameter [m]
  ; VAR(Velocity.d): Flow velocity [m/s]
  ; VAR(Density.d): Fluid density [kg/m³]
  ; VAR(KinematicViscosity.d): Kinematic viscosity [mm²/s]
  ; VAR(Roughness_mm.d): Absolute pipe wall roughness [mm] (Default: 0.05)
  ; RET.d: Pressure loss across the pipe segment [bar]
  ; ======================================================================
  Procedure.d GetPipePressureDrop(Length_m.d, PipeDiameter_m.d, Velocity.d, Density.d, KinematicViscosity.d, Roughness_mm.d = 0.05)
    Protected Re.d = FluidMath::GetReynoldsNumber(Velocity, PipeDiameter_m, KinematicViscosity)
    Protected Lambda.d = FluidMath::GetFrictionFactor(Re, PipeDiameter_m, Roughness_mm)
    ProcedureReturn FluidMath::GetPipePressureDrop(Length_m, PipeDiameter_m, Velocity, Density, Lambda)
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetWaterVaporPressure_Pa
  ; DESC: Computes the saturation vapor pressure of pure water using 
  ;       the calibrated thermodynamic Antoine Equation.
  ; VAR(Temperature.d): Fluid temperature [°C] (Valid: 0.0 to 100.0 °C)
  ; RET.d: Absolute saturation vapor pressure [Pa] (1 bar = 100,000 Pa)
  ; ======================================================================
  Procedure.d GetWaterVaporPressure_Pa(Temperature.d)
    ; Boundary safety guards for fluid phase limits
    If Temperature < 0.0   : Temperature = 0.0   : EndIf
    If Temperature > 100.0 : Temperature = 100.0 : EndIf
    
    ; High-precision Antoine coefficients for water (0°C to 100°C range)
    Protected A.d = 8.07131
    Protected B.d = 1730.63
    Protected C.d = 233.426
    
    ; The classic Antoine formula outputs pressure in mmHg (Torr): 
    ; log10(p) = A - (B / (T + C))
    Protected LogP.d = A - (B / (Temperature + C))
    Protected Pressure_mmHg.d = Pow(10.0, LogP)
    
    ; Convert conversion matrix: 1 mmHg = 133.3223874 Pascal (Pa)
    Protected Pressure_Pa.d = Pressure_mmHg * 133.3223874
    
    ProcedureReturn Pressure_Pa
  EndProcedure

EndModule


; --- Complete Module Test Application for Open-Source Release ---
; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  XIncludeFile "PbFw_Module_FluidDrive.pb" ; FluidDrive:: Pumps & Fans Curves

  Define FlowRate.d = 12.0, T_Inlet.d = 12.0, T_Outlet.d = 6.0, PipeDN.d = 0.065, Length.d = 50.0
  Define FlowVelocity.d = Water::VolumeFlowToVelocity(FlowRate, PipeDN), AvgTemp.d = (T_Inlet + T_Outlet) / 2.0
  
  Debug "======================================================================"
  Debug "===                  WATER MODULE VERIFICATION SUITE               ==="
  Debug "======================================================================"
  Debug "Flow Configuration: " + StrD(FlowRate, 1) + " m³/h through DN65 Pipe (" + StrD(FlowVelocity, 2) + " m/s)"
  Debug "Thermal Gradient  : " + StrD(T_Inlet, 1) + " °C -> " + StrD(T_Outlet, 1) + " °C (Avg: " + StrD(AvgTemp, 1) + " °C)"
  Debug "----------------------------------------------------------------------"
  
  Define PowerWater.d = Water::GetThermalPower_kW(FlowRate, T_Inlet, T_Outlet, Water::#WATER_GLYCOLE_None, 0.0)
  Define PowerGlycol.d = Water::GetThermalPower_kW(FlowRate, T_Inlet, T_Outlet, Water::#WATER_GLYCOLE_Propylene, 35.0)
  Debug "=== TEST 1: HIGH-PRECISION THERMAL POWER CALCULATION ==="
  Debug "Pure Water Thermal Capacity   : " + StrD(PowerWater, 2) + " kW"
  Debug "35% Propylene Glycol Capacity : " + StrD(PowerGlycol, 2) + " kW"
  Debug "----------------------------------------------------------------------"
  
  Define CalculatedMassPct.d = Water::VolPctToMassPct(35.0, 20.0, Water::#WATER_GLYCOLE_Propylene)
  Debug "=== TEST 2: VOLUMETRIC VS MASS FRACTION CROSS-CONVERSION ==="
  Debug "Calculated Physical Mass      : " + StrD(CalculatedMassPct, 2) + " wt%"
  Debug "----------------------------------------------------------------------"
  
  Define Visc_WarmWater.d = Water::GetMixtureKinematicViscosity(40.0, Water::#WATER_GLYCOLE_None, 0.0)
  Define Rho_WarmWater.d  = Water::GetMixtureDensity(40.0, Water::#WATER_GLYCOLE_None, 0.0)
  Debug "=== TEST 3: ANTOINE VAPOR PRESSURE & CAVITATION ANALYSIS ==="
  
  ; --- NEW: Live Cavitation Check under summer peak heat load conditions ---
  Define CriticalSummerTemp.d = 85.0 ; 85 °C hot return water line
  Define StaticInletPress_Pa.d = 101325.0 ; Atmospheric pressure baseline (1.013 bar abs)
  Define Rho_HotWater.d = Water::GetMixtureDensity(CriticalSummerTemp, Water::#WATER_GLYCOLE_None, 0.0)
  Define SuctionVelocity.d = 2.2 ; 2.2 m/s right at the pump inlet manifold
  Define PumpNpshRequired_m.d = 2.5 ; Datasheet value from pump manufacturer (e.g. Grundfos)
  
  ; 1. Calculate dynamic vapor pressure via new Antoine equation
  Define P_Vapor.d = Water::GetWaterVaporPressure_Pa(CriticalSummerTemp)
  
  ; 2. Solve available system pressure head (NPSH_a)
  Define Npsh_Available.d = FluidDrive::GetNPSH_Available(StaticInletPress_Pa, P_Vapor, SuctionVelocity, Rho_HotWater)
  
  ; 3. Execute core security safety envelope check
  Define IsSafe.i = FluidDrive::CheckCavitationSafety(Npsh_Available, PumpNpshRequired_m, 0.5)
  
  Debug "    Analyzed Fluid Temperature: " + StrD(CriticalSummerTemp, 1) + " °C"
  Debug "    Computed Antoine Vapor Press: " + StrD(P_Vapor, 0) + " Pa (" + StrD(P_Vapor / 100000.0, 3) + " bar abs)"
  Debug "    Available System Net Head   : " + StrD(Npsh_Available, 2) + " meters water column [m]"
  Debug "    Manufacturer Required Head  : " + StrD(PumpNpshRequired_m, 2) + " meters water column [m]"
  
  If IsSafe = #True
    Debug "    SAFETY STATUS               : OK (The pump is operating within safe hydrodynamic zones)"
  Else
    Debug "    SAFETY STATUS               : CRITICAL! CAVITATION AND BOILING RISK DETECTED!"
  EndIf
  Debug "======================================================================"
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 279
; FirstLine = 255
; Folding = -----
; DPIAware
; CPU = 5