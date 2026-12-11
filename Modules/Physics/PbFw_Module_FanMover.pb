; ===========================================================================
;  FILE: PbFw_Module_FanMover.pb
;  NAME: Module FanMover [FanMover::]
;  DESC: Aerodynamic solver for ventilation fans and air handling units (AHU)
;  DESC: Computes SFP classes according to DIN EN 16798-3 and density shifts.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/11/07
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  1.0 Release Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

; XIncludeFile "PbFw_Module_FanMover.pb"   ; FanMover:: Ventilation Fans

XIncludeFile "PbFw_Module_FluidDrive.pb"  ; FluidDrive:: Core Polynomial Engine

DeclareModule FanMover
  EnableExplicit
  
  Enumeration SfpClass
    #FAN_SFP_1 = 1  
    #FAN_SFP_2 = 2  
    #FAN_SFP_3 = 3  
    #FAN_SFP_4 = 4  
    #FAN_SFP_5 = 5  
    #FAN_SFP_6 = 6  
  EndEnumeration

  Structure FanUnit
    Name.s              
    VolumeFlow_m3h.d    
    TotalPressure_Pa.d  
    
    ; --- NEW: Actual operating fluid density [kg/m³] ---
    ActualDensity.d     
    
    FanEfficiency.d     
    MotorEfficiency.d   
    
    ShaftPower_W.d      
    ElectricalPower_W.d 
    SfpValue_Ws_m3.d    
    SfpRating.i         
  EndStructure

  Declare.i CalculateFanPower(*Fan.FanUnit, ReferenceDensity.d = 1.20)
  Declare.i GetSfpClass(SfpValue_Ws_m3.d)
  Declare.d AdjustPressureForDensity(ReferencePressure_Pa.d, ActualDensity.d, ReferenceDensity.d = 1.20)
  
EndDeclareModule

Module FanMover
  EnableExplicit

  ; ======================================================================
  ; NAME: CalculateFanPower
  ; DESC: Computes fan power metrics, now dynamically scaled by air density.
  ; ======================================================================
  Procedure.i CalculateFanPower(*Fan.FanUnit, ReferenceDensity.d = 1.20)
    If *Fan = 0 Or *Fan\VolumeFlow_m3h <= 0.0 : ProcedureReturn #False : EndIf
    If *Fan\FanEfficiency <= 0.0   : *Fan\FanEfficiency = 0.01   : EndIf
    If *Fan\MotorEfficiency <= 0.0 : *Fan\MotorEfficiency = 0.01 : EndIf
    
    ; Fallback if no density was supplied to the structure
    If *Fan\ActualDensity <= 0.0 : *Fan\ActualDensity = ReferenceDensity : EndIf
    
    Protected Flow_m3s.d = *Fan\VolumeFlow_m3h / 3600.0
    
    ; 1. Calculate baseline electric power using the standard formula
    Protected BasePower_W.d = FluidDrive::GetElectricalPower_W(*Fan\VolumeFlow_m3h, *Fan\TotalPressure_Pa, *Fan\FanEfficiency * *Fan\MotorEfficiency)
    
    ; 2. --- NEW: Scale power consumption by actual aerodynamic fluid density ratio ---
    *Fan\ElectricalPower_W = BasePower_W * (*Fan\ActualDensity / ReferenceDensity)
    
    ; 3. Back-calculate shaft power
    *Fan\ShaftPower_W = *Fan\ElectricalPower_W * *Fan\MotorEfficiency
    
    ; 4. Compute SFP index and category rating
    *Fan\SfpValue_Ws_m3 = *Fan\ElectricalPower_W / Flow_m3s
    *Fan\SfpRating = GetSfpClass(*Fan\SfpValue_Ws_m3)
    
    ProcedureReturn #True
  EndProcedure

  Procedure.i GetSfpClass(SfpValue_Ws_m3.d)
    If SfpValue_Ws_m3 < 500.0       : ProcedureReturn #FAN_SFP_1
    ElseIf SfpValue_Ws_m3 < 750.0   : ProcedureReturn #FAN_SFP_2
    ElseIf SfpValue_Ws_m3 < 1250.0  : ProcedureReturn #FAN_SFP_3
    ElseIf SfpValue_Ws_m3 < 2000.0  : ProcedureReturn #FAN_SFP_4
    ElseIf SfpValue_Ws_m3 < 3000.0  : ProcedureReturn #FAN_SFP_5
    Else                            : ProcedureReturn #FAN_SFP_6
    EndIf
  EndProcedure

  Procedure.d AdjustPressureForDensity(ReferencePressure_Pa.d, ActualDensity.d, ReferenceDensity.d = 1.20)
    If ReferenceDensity <= 0.0 : ProcedureReturn ReferencePressure_Pa : EndIf
    ProcedureReturn ReferencePressure_Pa * (ActualDensity / ReferenceDensity)
  EndProcedure
EndModule


; --- Complete Module Test Application for Open-Source Release ---
; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  
  ; Allocate a clean virtual fan unit dataset
  Define.FanMover::FanUnit SupplyFan
  SupplyFan\Name            = "Trox-X-Fans Centrifugal High-Efficiency"
  
  ; Operational specifications for a commercial office ventilation loop
  SupplyFan\VolumeFlow_m3h  = 4500.0  ; 4,500 m³/h target air change rate
  Define BasePressure_Pa.d  = 650.0   ; 650 Pa pressure loss at standard conditions (filters + ducts)
  
  ; Fan impeller and motor inverter wire-to-shaft efficiency coefficients
  SupplyFan\FanEfficiency   = 0.72    ; 72% high-performance aerodynamic impeller yield
  SupplyFan\MotorEfficiency = 0.88    ; 88% premium IE4 electric motor / VFD driver yield
  
  Debug "======================================================================"
  Debug "===             AERODYNAMIC AHU FAN PERFORMANCE TEST               ==="
  Debug "======================================================================"
  Debug "Device Registered: " + SupplyFan\Name
  Debug "Target Air Flow  : " + StrD(SupplyFan\VolumeFlow_m3h, 0) + " m³/h"
  Debug "----------------------------------------------------------------------"
  Debug ""
  
  ; ============================================================================
  ; CASE 1: WINTER OPERATION MODE (COLD INTAKE AIR = HIGH DENSITY)
  ; ============================================================================
  Define WinterDensity.d = 1.29 ; Air density at sub-zero outdoor winter intake [kg/m³]
  
  ; Recalculate network pressure drop because denser air creates higher resistance!
  SupplyFan\TotalPressure_Pa = FanMover::AdjustPressureForDensity(BasePressure_Pa, WinterDensity)
  
  ; --- NEW FIX: Inject actual density into the structure before solving ---
  SupplyFan\ActualDensity = WinterDensity
  
  ; Execute energy performance sizing calculations
  FanMover::CalculateFanPower(SupplyFan)
  
  Debug "=== CASE 1: HEAVY WINTER INTAKE BOUNDARIES ==="
  Debug "    Operating Air Density  : " + StrD(WinterDensity, 2) + " kg/m³"
  Debug "    Scaled Duct Net Loss   : " + StrD(SupplyFan\TotalPressure_Pa, 1) + " Pa (Elevated load)"
  Debug "    Grid Electrical Power  : " + StrD(SupplyFan\ElectricalPower_W, 1) + " Watts consumed"
  Debug "    SFP Evaluation Metric  : " + StrD(SupplyFan\SfpValue_Ws_m3, 1) + " W/(m³/s)"
  Debug "    DIN EN 16798-3 Rating  : SFP Class " + Str(SupplyFan\SfpRating)
  Debug "**********************************************************************"
  Debug ""
  
  ; ============================================================================
  ; CASE 2: SUMMER OPERATION MODE (WARM EXHAUST AIR = LOW DENSITY)
  ; ============================================================================
  Define SummerDensity.d = 1.12 ; Air density at heated peak summer extract levels [kg/m³]
  
  ; Recalculate pressure drop: thinner air passes through ducts with lower friction
  SupplyFan\TotalPressure_Pa = FanMover::AdjustPressureForDensity(BasePressure_Pa, SummerDensity)
  
  ; --- NEW FIX: Inject actual density into the structure before solving ---
  SupplyFan\ActualDensity = SummerDensity
  
  ; Re-solve the identical hardware unit performance metrics
  FanMover::CalculateFanPower(SupplyFan)
  
  Debug "=== CASE 2: THIN SUMMER EXHAUST BOUNDARIES ==="
  Debug "    Operating Air Density  : " + StrD(SummerDensity, 2) + " kg/m³"
  Debug "    Scaled Duct Net Loss   : " + StrD(SupplyFan\TotalPressure_Pa, 1) + " Pa (Reduced load)"
  Debug "    Grid Electrical Power  : " + StrD(SupplyFan\ElectricalPower_W, 1) + " Watts consumed"
  Debug "    SFP Evaluation Metric  : " + StrD(SupplyFan\SfpValue_Ws_m3, 1) + " W/(m³/s)"
  Debug "    DIN EN 16798-3 Rating  : SFP Class " + Str(SupplyFan\SfpRating)
  Debug "======================================================================"

CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 138
; Folding = --
; DPIAware
; CPU = 5