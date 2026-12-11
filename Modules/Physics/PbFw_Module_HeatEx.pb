; ===========================================================================
;  FILE: PbFw_Module_HeatEx.pb
;  NAME: Module THeatEx [HeatEx::]
;  DESC: Thermodynamic solver for heat exchangers (Counter- & Co-Current)
;  DESC: Supports dynamic LMTD and epsilon-NTU performance modeling
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/11/07
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  0.1 Developer Version (Architecture Phase)
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

; XIncludeFile "PbFw_Module_HeatEx.pb"     ; HeatEx:: Heat Exchanger Solver

XIncludeFile "PbFw_Module_FluidMath.pb"
XIncludeFile "PbFw_Module_WATER.pb"     ; WATER:: WATER Module
XIncludeFile "PbFw_Module_HOil.pb"      ; HOil::  Hydraulic Oil Module

DeclareModule HeatEx
  EnableExplicit
  
  ; Heat Exchanger Flow Configuration Types
  Enumeration FlowArrangement
    #HEX_FLOW_CounterCurrent  ; Counter-flow layout (Gegenstrom - High efficiency)
    #HEX_FLOW_CoCurrent       ; Parallel-flow layout (Gleichstrom)
  EndEnumeration

  ; Data structure representing a single thermal fluid stream side
  Structure THXStream
    MassFlow_kgs.d      ; Mass flow rate passing through the side [kg/s]
    Cp_kJkgK.d          ; Specific heat capacity of the active medium [kJ/(kg*K)]
    TempIn_C.d          ; Entering fluid temperature [°C]
    TempOut_C.d         ; Leaving fluid temperature [°C]
    CapacityRate_kWK.d  ; Thermal stream capacity rate: W = m_dot * c_p [kW/K]
  EndStructure

  ; Core device data structure holding sizing and boundary parameters
  Structure THeatEx
    Name.s              ; Device model reference (e.g., "Kelvion WP410-40")
    Arrangement.i       ; #HEX_FLOW_CounterCurrent or #HEX_FLOW_CoCurrent
    UA_kWK.d            ; Overall heat transfer coefficient times area product [kW/K]
    Area_m2.d           ; Physical heat transferring surface area [m²]
    U_kWm2K.d           ; Global heat transfer coefficient (k-Wert) [kW/(m²*K)]
    
    ; Associated fluid side streams
    HotSide.THXStream
    ColdSide.THXStream
    
    ; Computed Operating Metrics
    ThermalPower_kW.d   ; Total calculated heat transfer capacity [kW]
    LMTD_K.d            ; Logarithmic Mean Temperature Difference [K]
    Effectiveness.d     ; Thermal efficiency ratio epsilon [0.0 .. 1.0]
  EndStructure

  ; Public Functions - Thermodynamic Sizing Engine (100% Intellisense ready)
  Declare.d CalculateLMTD(TempHotIn.d, TempHotOut.d, TempColdIn.d, TempColdOut.d, Arrangement.i = #HEX_FLOW_CounterCurrent)
  Declare.d CalculateStreamCapacityRate(*Stream.THXStream)
  Declare.i SizingUA(*HX.THeatEx)
  Declare.i SolveOperatingPoint(*HX.THeatEx)
  
  ; Bridge Functions - Automatically converts and binds external fluid states to a HEX stream
  Declare.i BindWaterStream(*Stream.THXStream, VolumeFlow_m3h.d, TemperatureIn_C.d, GlycolType.i = 0, Percentage.d = 0.0)
  Declare.i BindOilStream(*Stream.THXStream, VolumeFlow_m3h.d, TemperatureIn_C.d)

EndDeclareModule

Module HeatEx
  EnableExplicit
  
  ; ======================================================================
  ; NAME: CalculateLMTD
  ; DESC: Computes the Logarithmic Mean Temperature Difference (LMTD / dt_ln).
  ;       Captures non-linear driving force behavior across the heat transfer matrix.
  ; VAR(TempHotIn.d / TempHotOut.d): Hot fluid entry and exit temperatures [°C]
  ; VAR(TempColdIn.d / TempColdOut.d): Cold fluid entry and exit temperatures [°C]
  ; VAR(Arrangement.i): Flow layout (#HEX_FLOW_CounterCurrent or #HEX_FLOW_CoCurrent)
  ; RET.d: Logarithmic mean temperature driving force [K]
  ; ======================================================================
  Procedure.d CalculateLMTD(TempHotIn.d, TempHotOut.d, TempColdIn.d, TempColdOut.d, Arrangement.i = #HEX_FLOW_CounterCurrent)
    Protected dT1.d = 0.0
    Protected dT2.d = 0.0
    
    ; Define terminal temperature differences based on flow layout
    If Arrangement = #HEX_FLOW_CounterCurrent
      dT1 = TempHotIn - TempColdOut
      dT2 = TempHotOut - TempColdIn
    Else
      dT1 = TempHotIn - TempColdIn
      dT2 = TempHotOut - TempColdOut
    EndIf
    
    ; Prevent mathematical division bounds violations
    If dT1 <= 0.0 Or dT2 <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    ; Analytical LMTD evaluation: If temperatures approach perfect parallel steps
    If Abs(dT1 - dT2) < 0.01
      ProcedureReturn (dT1 + dT2) / 2.0 ; Arithmetic mean approximation for linear edge cases
    Else
      ProcedureReturn (dT1 - dT2) / Log(dT1 / dT2)
    EndIf
  EndProcedure

  ; ======================================================================
  ; NAME: CalculateStreamCapacityRate
  ; DESC: Helper function to compute the stream energy weight (W = m_dot * c_p)
  ; VAR(*Stream.THXStream): Pointer to target side stream structure
  ; RET.d: Computed thermal capacity rate [kW/K]
  ; ======================================================================
  Procedure.d CalculateStreamCapacityRate(*Stream.THXStream)
    If *Stream = 0 : ProcedureReturn 0.0 : EndIf
    *Stream\CapacityRate_kWK = *Stream\MassFlow_kgs * *Stream\Cp_kJkgK
    ProcedureReturn *Stream\CapacityRate_kWK
  EndProcedure
  
    ; ======================================================================
  ; NAME: SizingUA
  ; DESC: Calculates the required UA product (heat transfer size) based 
  ;       on the LMTD method. Used for initial engineering design.
  ; VAR(*HX.THeatEx): Pointer to the active heat exchanger dataset
  ; RET.i: #True if sizing was mathematically successful
  ; ======================================================================
  Procedure.i SizingUA(*HX.THeatEx)
    If *HX = 0 : ProcedureReturn #False : EndIf
    
    ; 1. Calculate stream capacity rates
    CalculateStreamCapacityRate(*HX\HotSide)
    CalculateStreamCapacityRate(*HX\ColdSide)
    
    ; 2. Compute LMTD baseline driving force
    *HX\LMTD_K = CalculateLMTD(*HX\HotSide\TempIn_C,  *HX\HotSide\TempOut_C, 
                                *HX\ColdSide\TempIn_C, *HX\ColdSide\TempOut_C, 
                                *HX\Arrangement)
    
    If *HX\LMTD_K <= 0.0 : ProcedureReturn #False : EndIf
    
    ; 3. Calculate thermodynamic total heat balance from the hot side
    ;    Q = m_dot * c_p * (T_in - T_out)
    *HX\ThermalPower_kW = *HX\HotSide\CapacityRate_kWK * (*HX\HotSide\TempIn_C - *HX\HotSide\TempOut_C)
    
    ; 4. Sizing: UA = Q / LMTD
    *HX\UA_kWK = Abs(*HX\ThermalPower_kW) / *HX\LMTD_K
    
    ; If physical area and k-value (U) are supplied, balance the equation
    If *HX\U_kWm2K > 0.0
      *HX\Area_m2 = *HX\UA_kWK / *HX\U_kWm2K
    EndIf
    
    ProcedureReturn #True
  EndProcedure

  ; ======================================================================
  ; NAME: SolveOperatingPoint
  ; DESC: Predicts actual thermal performance and leaving temperatures 
  ;       for a known physical hardware apparatus using the epsilon-NTU method.
  ; VAR(*HX.THeatEx): Pointer to the hardware dataset with known UA
  ; RET.i: #True if thermal operating state was successfully solved
  ; ======================================================================
  Procedure.i SolveOperatingPoint(*HX.THeatEx)
    If *HX = 0 Or *HX\UA_kWK <= 0.0 : ProcedureReturn #False : EndIf
    
    ; 1. Update stream base capacity rates
    Protected C_hot.d  = CalculateStreamCapacityRate(*HX\HotSide)
    Protected C_cold.d = CalculateStreamCapacityRate(*HX\ColdSide)
    
    If C_hot <= 0.0 Or C_cold <= 0.0 : ProcedureReturn #False : EndIf
    
    ; 2. Determine minimum and maximum capacity rates
    Protected C_min.d, C_max.d
    If C_hot < C_cold
      C_min = C_hot
      C_max = C_cold
    Else
      C_min = C_cold
      C_max = C_hot
    EndIf
    
    ; 3. Compute capacity ratio (C_R) and Number of Transfer Units (NTU)
    Protected Cr.d  = C_min / C_max
    Protected NTU.d = *HX\UA_kWK / C_min
    
    ; 4. Calculate Effectiveness (Epsilon) based on flow arrangement layout
    Protected Eff.d = 0.0
    Protected ExpTerm.d
    
    Select *HX\Arrangement
      Case #HEX_FLOW_CounterCurrent
        If Cr < 0.999
          ExpTerm = Exp(-NTU * (1.0 - Cr))
          Eff = (1.0 - ExpTerm) / (1.0 - Cr * ExpTerm)
        Else
          ; Special analytical limit solution for exactly matched balancing streams (Cr = 1.0)
          Eff = NTU / (1.0 + NTU)
        EndIf
        
      Case #HEX_FLOW_CoCurrent
        Eff = (1.0 - Exp(-NTU * (1.0 + Cr))) / (1.0 + Cr)
        
      Default
        ProcedureReturn #False
    EndSelect
    
    *HX\Effectiveness = Eff
    
    ; 5. Calculate maximum theoretical and actual physical heat transfer rate
    ;    Q_max = C_min * (T_hot_in - T_cold_in)
    Protected Q_max.d = C_min * (*HX\HotSide\TempIn_C - *HX\ColdSide\TempIn_C)
    *HX\ThermalPower_kW = Eff * Q_max
    
    ; 6. Evaluate absolute leaving temperatures for both fluid sides
    *HX\HotSide\TempOut_C  = *HX\HotSide\TempIn_C  - (*HX\ThermalPower_kW / C_hot)
    *HX\ColdSide\TempOut_C = *HX\ColdSide\TempIn_C + (*HX\ThermalPower_kW / C_cold)
    
    ; 7. Re-calculate driving LMTD for completeness
    *HX\LMTD_K = CalculateLMTD(*HX\HotSide\TempIn_C,  *HX\HotSide\TempOut_C, 
                                *HX\ColdSide\TempIn_C, *HX\ColdSide\TempOut_C, 
                                *HX\Arrangement)
    
    ProcedureReturn #True
  EndProcedure
  
  ; ======================================================================
  ; NAME: BindWaterStream
  ; DESC: Bridges the Water module to the HeatEx engine. Converts volume flow [m³/h]
  ;       to thermodynamic mass flow [kg/s] and binds c_p dynamically.
  ; VAR(*Stream.THXStream): Pointer to the target heat exchanger side stream
  ; VAR(VolumeFlow_m3h.d): Volumetric flow rate from flow meter [m³/h]
  ; VAR(TemperatureIn_C.d): Fluid entering temperature [°C]
  ; VAR(GlycolType.i): Type of glycol (#WATER_GLYCOLE_None, etc.)
  ; VAR(Percentage.d): Glycol volume concentration [0..60%]
  ; RET.i: #True if fluid properties were successfully bridged
  ; ======================================================================
  Procedure.i BindWaterStream(*Stream.THXStream, VolumeFlow_m3h.d, TemperatureIn_C.d, GlycolType.i = 0, Percentage.d = 0.0)
    If *Stream = 0 Or VolumeFlow_m3h <= 0.0 : ProcedureReturn #False : EndIf
    
    ; 1. Fetch dynamic density and specific heat capacity from Water module
    Protected Rho.d = Water::GetMixtureDensity(TemperatureIn_C, GlycolType, Percentage)
    Protected Cp.d  = Water::GetMixtureSpecificHeatCapacity(TemperatureIn_C, GlycolType, Percentage)
    
    ; 2. Convert volumetric flow rate to mass flow per second: m_dot = (V_dot / 3600) * rho
    *Stream\MassFlow_kgs = (VolumeFlow_m3h / 3600.0) * Rho
    *Stream\Cp_kJkgK     = Cp
    *Stream\TempIn_C     = TemperatureIn_C
    
    ProcedureReturn #True
  EndProcedure

  ; ======================================================================
  ; NAME: BindOilStream
  ; DESC: Bridges the HOil module to the HeatEx engine. Converts volume flow [m³/h]
  ;       to mass flow [kg/s] using specialized hydraulic oil density formulas.
  ; VAR(*Stream.THXStream): Pointer to the target heat exchanger side stream
  ; VAR(VolumeFlow_m3h.d): Volumetric flow rate [m³/h]
  ; VAR(TemperatureIn_C.d): Hydraulic oil entering temperature [°C]
  ; RET.i: #True if fluid properties were successfully bridged
  ; ======================================================================
  Procedure.i BindOilStream(*Stream.THXStream, VolumeFlow_m3h.d, TemperatureIn_C.d)
    If *Stream = 0 Or VolumeFlow_m3h <= 0.0 : ProcedureReturn #False : EndIf
    
    ; 1. Fetch dynamic density from HOil module
    Protected Rho.d = HOil::GetOilDensity(TemperatureIn_C)
    
    ; 2. Fetch specific heat capacity for standard mineral oil (scaled dynamically)
    ;    Typical mineral oil: c_p ≈ 1.80 + 0.0038 * T
    Protected Cp.d  = 1.80 + (0.0038 * TemperatureIn_C)
    
    ; 3. Map physical parameters into the HEX architecture
    *Stream\MassFlow_kgs = (VolumeFlow_m3h / 3600.0) * Rho
    *Stream\Cp_kJkgK     = Cp
    *Stream\TempIn_C     = TemperatureIn_C
    
    ProcedureReturn #True
  EndProcedure

EndModule 

; Note: Handled by compiler block structures

; --- Complete Module Test Application for Open-Source Release ---
; ============================================================================
; --- COMPLETE MODIFIED TEST APPLICATION AT THE END OF THE FILE ---
; ============================================================================
CompilerIf #PB_Compiler_IsMainFile
  
  ; 1. Allocate a clean virtual heat exchanger apparatus
  Define.HeatEx::THeatEx PlateHEX
  PlateHEX\Name        = "Kelvion WP410-40 Plate Heat Exchanger"
  PlateHEX\Arrangement = HeatEx::#HEX_FLOW_CounterCurrent
  PlateHEX\UA_kWK      = 14.0 ; We lock the fixed hardware size from our sizing test [kW/K]
  
  Debug "======================================================================"
  Debug "===             HEATEX DYNAMIC BRIDGE VERIFICATION SUITE           ==="
  Debug "======================================================================"
  Debug "Device Registered: " + PlateHEX\Name
  Debug "----------------------------------------------------------------------"
  Debug ""
  
  ; ============================================================================
  ; SIMULATION: LIVE COUPLING USING THE NEW FLUID BRIDGES
  ; ============================================================================
  ; Condition: We have a volumetric flow meter reading in m³/h from the system.
  ; No manual mass or c_p calculations needed anymore!
  
  Define PrimaryVolumeFlow.d   = 8.6  ; 8.6 m³/h hot water loop circuit
  Define PrimaryInletTemp.d    = 70.0 ; 70 °C boiler flow temperature
  
  Define SecondaryVolumeFlow.d = 6.2  ; 6.2 m³/h cold brine loop circuit
  Define SecondaryInletTemp.d  = 12.0 ; 12 °C ground source return temperature
  
  ; Step A: Run the bridges to dynamically extract densities and convert units
  HeatEx::BindWaterStream(PlateHEX\HotSide, PrimaryVolumeFlow, PrimaryInletTemp, Water::#WATER_GLYCOLE_None, 0.0)
  HeatEx::BindWaterStream(PlateHEX\ColdSide, SecondaryVolumeFlow, SecondaryInletTemp, Water::#WATER_GLYCOLE_Propylene, 35.0)
  
  ; Step B: Solve the operational point using the epsilon-NTU engine
  Define Success.i = HeatEx::SolveOperatingPoint(PlateHEX)
  
  ; 2. Log out the fully balanced thermodynamic results
  Debug "=== LIVE SIMULATION RESULTS USING MODULE BRIDGES ==="
  Debug "Calculated Heat Load     : " + StrD(PlateHEX\ThermalPower_kW, 1) + " kW"
  Debug "Thermal Effectiveness (ε): " + StrD(PlateHEX\Effectiveness * 100, 1) + " %"
  Debug "Log Mean Temp Diff (LMTD): " + StrD(PlateHEX\LMTD_K, 2) + " K"
  Debug "----------------------------------------------------------------------"
  Debug "PREDICTED REAL-WORLD OUTLET TEMPERATURES:"
  Debug "Hot Side Outlet (Vorlauf Return): " + StrD(PlateHEX\HotSide\TempOut_C, 2) + " °C"
  Debug "Cold Side Outlet (Brine Heating): " + StrD(PlateHEX\ColdSide\TempOut_C, 2) + " °C"
  Debug "======================================================================"

CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 236
; FirstLine = 226
; Folding = --
; DPIAware
; CPU = 5