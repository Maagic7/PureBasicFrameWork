; ===========================================================================
;  FILE: PbFw_Module_ExpCalc.pb
;  NAME: Module ExpCalc [ExpCalc::]
;  DESC: Thermodynamic solver for diaphragm expansion vessels (MAG) 
;  DESC: Formulated according to DIN EN 12828 engineering benchmarks.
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

; XIncludeFile "PbFw_Module_ExpCalc.pb"    ; ExpCalc:: Expansion Vessel Sizing
XIncludeFile "PbFw_Module_WATER.pb"     ; WATER:: WATER Module

DeclareModule ExpCalc
  EnableExplicit
  
  ; Core structure holding sizing parameters and resulting vessel constraints
  Structure ExpansionVessel
    Name.s              ; Description reference (e.g., "Reflex N 50 / 6 bar")
    
    ; System Boundary Inputs
    SystemVolume_L.d    ; Total liquid capacity contained inside piping, buffer & components [L]
    StaticHeight_m.d    ; Vertical height between lowest MAG point and highest pipe index [m]
    SafetyValve_bar.d   ; Response pressure trigger of the mechanical safety valve [bar]
    
    ; Fluid Expansion Limits
    DensityMin.d        ; Liquid density at minimum filling/shut-down temperature [kg/m³]
    DensityMax.d        ; Liquid density at maximum operational peak temperature [kg/m³]
    
    ; Calculated Pressure Bounds (Gauge pressures)
    PreChargePress_bar.d ; Minimum required nitrogen pre-charge gas pressure (Gas-Vordruck p0) [bar]
    FillPressMin_bar.d   ; Minimum structural initial filling pressure (p_f) [bar]
    FinalPressMax_bar.d  ; Maximum allowable final operating peak pressure (p_e) [bar]
    
    ; Calculated Volume Results
    V_Expansion_L.d     ; Pure volume expansion profile change (V_e) [L]
    V_WaterReserve_L.d  ; Minimum structural safety water seal cushion (V_v) [L]
    PressureFactor.d    ; Diaphragm volumetric utilization expansion factor (eta) [-]
    V_NominalMin_L.d    ; Minimum physical gross size of the required vessel catalog rating (V_n) [L]
  EndStructure

  ; Public Functions - Mathematical MAG Sizing Engine (100% Intellisense ready)
  Declare.i SizeExpansionVessel(*MAG.ExpansionVessel)
  
EndDeclareModule

Module ExpCalc
  EnableExplicit
  
  ; Atmospheric baseline physical pressure reference constant
  #ATMOSPHERIC_PRESSURE_BAR = 1.01325
  ; ======================================================================
  ; NAME: SizeExpansionVessel
  ; DESC: Calculates the required diaphragm expansion vessel pressures and 
  ;       volumes according to the standard EN 12828 parameters.
  ; VAR(*MAG.ExpansionVessel): Pointer to the active expansion dataset
  ; RET.i: #True if sizing and pressure safety margins were successfully cleared
  ; ======================================================================
  Procedure.i SizeExpansionVessel(*MAG.ExpansionVessel)
    If *MAG = 0 Or *MAG\SystemVolume_L <= 0.0 : ProcedureReturn #False : EndIf
    If *MAG\DensityMin <= 0.0 Or *MAG\DensityMax <= 0.0 : ProcedureReturn #False : EndIf
    
    ; 1. Calculate pressures based on static height and safety bounds
    ; Hydrostatic pressure: 1 meter fluid column ≈ 0.1 bar
    Protected HydrostaticPress_bar.d = *MAG\StaticHeight_m / 10.0
    
    ; Nitrogen pre-charge gas pressure (p0): static height + 0.3 bar safety margin
    ; (Must be at least 0.5 bar to keep positive pressure at the top index)
    *MAG\PreChargePress_bar = HydrostaticPress_bar + 0.3
    If *MAG\PreChargePress_bar < 0.5 : *MAG\PreChargePress_bar = 0.5 : EndIf
    
    ; Initial cold filling pressure (p_f): pre-charge + 0.3 bar water seal buffer
    *MAG\FillPressMin_bar = *MAG\PreChargePress_bar + 0.3
    
    ; Maximum final operating pressure (p_e): safety valve minus safety margin
    ; Margins: 0.5 bar if valve <= 5 bar, else 10% of valve trigger
    If *MAG\SafetyValve_bar <= 5.0
      *MAG\FinalPressMax_bar = *MAG\SafetyValve_bar - 0.5
    Else
      *MAG\FinalPressMax_bar = *MAG\SafetyValve_bar * 0.90
    EndIf
    
    ; Check if pressure limits are physically valid
    If *MAG\FinalPressMax_bar <= *MAG\PreChargePress_bar : ProcedureReturn #False : EndIf
    
    ; 2. Calculate volume differences using high-precision densities
    ; V_e = V_system * ( (rho_min / rho_max) - 1 )
    *MAG\V_Expansion_L = *MAG\SystemVolume_L * ((*MAG\DensityMin / *MAG\DensityMax) - 1.0)
    
    ; Water seal reserve (V_v): 0.5% of system volume, minimum 3.0 Liters
    *MAG\V_WaterReserve_L = *MAG\SystemVolume_L * 0.005
    If *MAG\V_WaterReserve_L < 3.0 : *MAG\V_WaterReserve_L = 3.0 : EndIf
    
    ; 3. Compute the gas utilization factor (eta) via Boyle-Mariotte law
    ; Convert gauge pressures to absolute pressures (p_abs = p_gauge + p_atmo)
    Protected P0_abs.d = *MAG\PreChargePress_bar + #ATMOSPHERIC_PRESSURE_BAR
    Protected Pe_abs.d = *MAG\FinalPressMax_bar + #ATMOSPHERIC_PRESSURE_BAR
    
    *MAG\PressureFactor = (Pe_abs - P0_abs) / Pe_abs
    
    ; 4. Final Nominal Volume calculation (V_n)
    If *MAG\PressureFactor <= 0.0 : ProcedureReturn #False : EndIf
    *MAG\V_NominalMin_L = (*MAG\V_Expansion_L + *MAG\V_WaterReserve_L) / *MAG\PressureFactor
    
    ProcedureReturn #True
  EndProcedure
EndModule

EnableExplicit
; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  
  ; Allocate a clean virtual expansion vessel configuration data block
  Define.ExpCalc::ExpansionVessel BrineMAG
  BrineMAG\Name            = "Reflex N Series Membrane Vessel (Glycol Loop)"
  
  ; System boundaries for a commercial rooftop chiller cooling circuit layout
  BrineMAG\SystemVolume_L  = 1500.0  ; 1,500 Liters chiller network contents
  BrineMAG\StaticHeight_m  = 8.0     ; 8.0 meters vertical drop (Rooftor chiller to basement)
  BrineMAG\SafetyValve_bar = 3.0     ; Standard 3.0 bar chiller safety valve
  
  ; Dynamic operating temperature boundaries for a standard HVAC cooling plant
  ; In a cooling loop, the fluid expands when the plant is shut down in summer!
  Define MinOpTemp.d  = -10.0  ; Minimum winter runtime brine temperature [°C]
  Define MaxShutTemp.d = 45.0  ; Maximum summer shutdown ambient stagnation temp [°C]
  
  ; Concentrated Frost-Protection properties
  Define SelectedGlycol.i = Water::#WATER_GLYCOLE_Propylene ; Non-toxic MPG Brine
  Define GlycolRatio.d    = 40.0                            ; 40 % Volume Concentration
  
  ; Step 1: Extract real fluid densities dynamically using your Water module
  ; The engine automatically computes the high-density brine profile at -10°C
  ; and the expanded lower-density state during summer peak stagnation.
  BrineMAG\DensityMin = Water::GetMixtureDensity(MinOpTemp, SelectedGlycol, GlycolRatio)
  BrineMAG\DensityMax = Water::GetMixtureDensity(MaxShutTemp, SelectedGlycol, GlycolRatio)
  
  Debug "======================================================================"
  Debug "===             EXPANSION VESSEL (MAG) BRINE SOLVER TEST           ==="
  Debug "======================================================================"
  Debug "Target Hardware Class   : " + BrineMAG\Name
  Debug "System Fluid Context    : " + StrD(GlycolRatio,0) + "% Propylene Glycol (" + StrD(MinOpTemp,0) + "°C to " + StrD(MaxShutTemp,0) + "°C)"
  Debug "----------------------------------------------------------------------"
  
  ; Step 2: Run the DIN EN 12828 linear sizing matrix loop
  Define SizingSuccess.i = ExpCalc::SizeExpansionVessel(BrineMAG)
  
  Debug "=== HYDROSTATIC AND MECHANICAL PRESSURE PROFILE BOUNDS ==="
  Debug "    Gas Pre-Charge Pressure (Vordruck p0) : " + StrD(BrineMAG\PreChargePress_bar, 2) + " bar (gauge)"
  Debug "    Initial Cold Fill Pressure (p_fill)   : " + StrD(BrineMAG\FillPressMin_bar, 2) + " bar (gauge)"
  Debug "    Max Allowed Operating Press (Enddruck): " + StrD(BrineMAG\FinalPressMax_bar, 2) + " bar (gauge)"
  Debug "----------------------------------------------------------------------"
  
  Debug "=== VOLUMETRIC EXPANSION EXPANSION CALCULATIONS ==="
  Debug "    Brine Mixture Volume Swell (V_e)      : " + StrD(BrineMAG\V_Expansion_L, 2) + " Liters"
  Debug "    Structural Water Reserve (V_v)       : " + StrD(BrineMAG\V_WaterReserve_L, 2) + " Liters"
  Debug "    Diaphragm Gas Utilization (eta)       : " + StrD(BrineMAG\PressureFactor * 100, 1) + " % effective capacity"
  Debug "----------------------------------------------------------------------"
  Debug ">>> MINIMUM RECOMMENDED GROSS VESSEL SIZE (V_n) : " + StrD(BrineMAG\V_NominalMin_L, 1) + " Liters"
  Debug "======================================================================"

CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 157
; FirstLine = 84
; Folding = -
; DPIAware
; CPU = 5