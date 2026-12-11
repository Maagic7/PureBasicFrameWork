; ===========================================================================
;  FILE: PbFw_Module_Duct.pb
;  NAME: Module Duct [Duct::]
;  DESC: Modul for fluid dynamics, duct pressure loss & embedded fittings database
;  DESC: 
;  SOURCES: 
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/10/26
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  0.5 pretested Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog: 
;   2026/10/26 - Initial structured version including hydraulic conversions,
;                Reynolds turbulence analysis, and linear/local friction drops.
;}
;{ TODO:
;   - Cross-check duplicate constants when integrating with internal Fluid modules.
;}
; ===========================================================================

; Ensure dependent cross-modules are loaded before compiling this module
XIncludeFile "PbFw_Module_FluidMath.pb"
XIncludeFile "PbFw_Module_FluidDB.pb"

DeclareModule Duct
  EnableExplicit
  
  ; Standard absolute roughness (k) in mm for typical materials
  #ROUGHNESS_PVC_PLASTIC = 0.005 ; Smooth plastic pipes
  #ROUGHNESS_STEEL_STAIN = 0.015 ; Smooth stainless steel pipes (Modern Chimney/Kaminrohr)
  #ROUGHNESS_STEEL_GALV  = 0.15  ; Standard galvanized spiral seam ducts (Wickelfalzrohr)
  #ROUGHNESS_CONCRETE    = 2.0   ; Rough concrete shafts
  
  ; Dynamic viscosity of standard air at 20°C in Pa*s
  #AIR_VISCOSITY_20C = 0.0000182

  ; Public Functions - FluidDB Component Wrappers (100% Intellisense matching)
  Declare.i InitDatabase()
  Declare.d GetZetaByName(FittingName.s)
  Declare.i FilterFittings(GeometryFilter.i, List OutputList.FluidDB::DBFitting())

  ; Public Functions - Geometry & Fluids (Fully visible to Intellisense)
  Declare.d GetHydraulicDiameter(Width.d, Height.d)
  Declare.d GetRoundPipeArea(Diameter_m.d)
  Declare.d GetReynoldsNumber(Velocity.d, Diameter_m.d, AirDensity.d)
  Declare.d GetFrictionFactor(Reynolds.d, Roughness_mm.d, Diameter_m.d)
  Declare.d GetLinearPressureLoss(Length.d, Diameter_m.d, Velocity.d, FrictionFactor.d, AirDensity.d)
  Declare.d GetLocalPressureLoss(Zeta.d, Velocity.d, AirDensity.d)
  
EndDeclareModule

Module Duct
  EnableExplicit
  
  ; ======================================================================
  ; NAME: GetHydraulicDiameter
  ; DESC: Calculates the hydraulic diameter for rectangular ducts: D_h = 4*A / P
  ; VAR(Width.d): Duct inner width [m]
  ; VAR(Height.d): Duct inner height [m]
  ; RET.d: Hydraulic diameter [m] (Equivalent to a round pipe size)
  ; ======================================================================
  Procedure.d GetHydraulicDiameter(Width.d, Height.d)
    ProcedureReturn FluidMath::GetHydraulicDiameter(Width * Height, Width + Height)
  EndProcedure

  ; ======================================================================
  ; NAME: GetRoundPipeArea
  ; DESC: Calculates the cross-section area of a round pipe: A = PI * r²
  ; VAR(Diameter_m.d): Pipe inner diameter [m]
  ; RET.d: Cross-section area [m²]
  ; ======================================================================
  Procedure.d GetRoundPipeArea(Diameter_m.d)
    If Diameter_m <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn #PI * (Diameter_m * Diameter_m) / 4.0
  EndProcedure
  ; ======================================================================
  ; NAME: GetReynoldsNumber
  ; DESC: Calculates Reynolds number to check fluid turbulence state:
  ;       Re = (rho * v * d) / eta
  ; VAR(Velocity.d): Fluid speed inside the duct [m/s]
  ; VAR(Diameter_m.d): Round pipe or hydraulic diameter [m]
  ; VAR(AirDensity.d): Current air density [kg/m³]
  ; RET.d: Dimensionless Reynolds Number [-]
  ; ======================================================================
  Procedure.d GetReynoldsNumber(Velocity.d, Diameter_m.d, AirDensity.d)
    If AirDensity <= 0.0 Or #AIR_VISCOSITY_20C <= 0.0 : ProcedureReturn 0.0 : EndIf
    ; Kinematic viscosity nu = eta / rho
    Protected KinVisc.d = #AIR_VISCOSITY_20C / AirDensity
    ; Convert to mm²/s (multiply by 1,000,000) for FluidMath compatibility
    ProcedureReturn FluidMath::GetReynoldsNumber(Velocity, Diameter_m, KinVisc * 1000000.0)
  EndProcedure

  ; ======================================================================
  ; NAME: GetFrictionFactor
  ; DESC: Calculates lambda friction coefficient via FluidMath
  ; VAR(Reynolds.d): Reynolds number from GetReynoldsNumber() [-]
  ; VAR(Roughness_mm.d): Absolute material roughness [mm] (e.g., #ROUGHNESS_STEEL_GALV)
  ; VAR(Diameter_m.d): Duct diameter [m]
  ; RET.d: Dimensionless Darcy friction factor lambda [-]
  ; ======================================================================
  Procedure.d GetFrictionFactor(Reynolds.d, Roughness_mm.d, Diameter_m.d)
    ProcedureReturn FluidMath::GetFrictionFactor(Reynolds, Diameter_m, Roughness_mm)
  EndProcedure

  ; ======================================================================
  ; NAME: GetLinearPressureLoss
  ; DESC: Calculates Darcy-Weisbach pressure loss along straight duct stretches
  ; VAR(Length.d): Length of the straight duct line [m]
  ; VAR(Diameter_m.d): Round pipe or hydraulic diameter [m]
  ; VAR(Velocity.d): Air flow velocity [m/s]
  ; VAR(FrictionFactor.d): Lambda factor from GetFrictionFactor() [-]
  ; VAR(AirDensity.d): Current air density [kg/m³]
  ; RET.d: Dynamic straight pressure loss [Pa]
  ; ======================================================================
  Procedure.d GetLinearPressureLoss(Length.d, Diameter_m.d, Velocity.d, FrictionFactor.d, AirDensity.d)
    ; FluidMath returns bar -> convert back to Pascal (multiply by 100,000) for Duct compatibility
    Protected Loss_bar.d = FluidMath::GetPipePressureDrop(Length, Diameter_m, Velocity, AirDensity, FrictionFactor)
    ProcedureReturn Loss_bar * 100000.0
  EndProcedure

  ; ======================================================================
  ; NAME: GetLocalPressureLoss
  ; DESC: Calculates component pressure loss for local fittings via Zeta
  ; VAR(Zeta.d): Local resistance coefficient [-]
  ; VAR(Velocity.d): Air velocity inside the fitting [m/s]
  ; VAR(AirDensity.d): Current air density [kg/m³]
  ; RET.d: Component pressure drop [Pa]
  ; ======================================================================
  Procedure.d GetLocalPressureLoss(Zeta.d, Velocity.d, AirDensity.d)
    ; FluidMath returns bar -> convert back to Pascal (multiply by 100,000) for Duct compatibility
    Protected Loss_bar.d = FluidMath::GetLocalPressureDrop(Zeta, Velocity, AirDensity)
    ProcedureReturn Loss_bar * 100000.0
  EndProcedure

  ; ======================================================================
  ; NAME: InitDatabase
  ; DESC: Central router initializing the entrained core database engine
  ; RET.i: Number of loaded items
  ; ======================================================================
  Procedure.i InitDatabase()
    ProcedureReturn FluidDB::InitDatabase()
  EndProcedure

  ; ======================================================================
  ; NAME: GetZetaByName
  ; DESC: Central router looking up dynamic Zeta factors inside FluidDB
  ; VAR(FittingName.s): Name string to search for
  ; RET.d: Zeta coefficient, or 0.0 if not found
  ; ======================================================================
  Procedure.d GetZetaByName(FittingName.s)
    ProcedureReturn FluidDB::GetZetaByName(FittingName)
  EndProcedure

  ; ======================================================================
  ; NAME: FilterFittings
  ; DESC: Advanced filtering bridge pushing catalog extractions from FluidDB
  ;       to temporary storage lists for GUI selection controls.
  ; VAR(GeometryFilter.i): #Geom_Round or #Geom_Rect
  ; VAR(OutputList.FluidDB::DBFitting()): Target list to be synchronized
  ; RET.i: Number of items matched and copied
  ; ======================================================================
  Procedure.i FilterFittings(GeometryFilter.i, List OutputList.FluidDB::DBFitting())
    Protected TargetFilter.i
    
    ; Convert historical local geometry flags to central FluidDB system flags
    Select GeometryFilter
      Case 1 ; Historical equivalent for #Geom_Round
        TargetFilter = FluidDB::#DB_SYSTEM_DuctRound
      Case 2 ; Historical equivalent for #Geom_Rect
        TargetFilter = FluidDB::#DB_SYSTEM_DuctRect
      Default
        TargetFilter = FluidDB::#DB_SYSTEM_All
    EndSelect
    
    ProcedureReturn FluidDB::FilterFittings(TargetFilter, OutputList())
  EndProcedure
EndModule

; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  
  ; Fixed reference baseline for standard environmental fluid test conditions
  Define CurrentDensity.d = 1.20 ; Mimicking a typical calibrated indoor flow density
  
  ; ============================================================================
  ; TEST 7: HYDRAULIC RECTANGULAR TO ROUND CONVERSION
  ; ============================================================================
  Define DuctWidth.d  = 0.40  ; 400 mm
  Define DuctHeight.d = 0.30  ; 300 mm
  Define EquivDiameter.d = Duct::GetHydraulicDiameter(DuctWidth, DuctHeight)
  
  Debug "=== TEST 7: HYDRAULIC CONVERSION FOR RECTANGULAR DUCTS ==="
  Debug "Duct Geometry: " + StrD(DuctWidth*1000, 0) + "mm x " + StrD(DuctHeight*1000, 0) + "mm"
  Debug "Calculated Hydraulic Diameter: " + StrD(EquivDiameter, 3) + " m (Matches a " + StrD(EquivDiameter*1000, 1) + "mm round pipe)"
  Debug "**********************************************************************"
  
  ; ============================================================================
  ; TEST 8: TURBULENCE STATE AND FLOW FRICTION COEFFICIENT
  ; ============================================================================
  Define AirSpeed.d = 6.5 
  Define Re.d = Duct::GetReynoldsNumber(AirSpeed, EquivDiameter, CurrentDensity)
  Define Lambda.d = Duct::GetFrictionFactor(Re, Duct::#ROUGHNESS_STEEL_GALV, EquivDiameter)
  
  Debug "=== TEST 8: FLUID REGIME AND TURBULENCE ANALYSIS ==="
  Debug "Flow Velocity: " + StrD(AirSpeed, 1) + " m/s"
  Debug "Reynolds Number (Re): " + StrD(Re, 0)
  If Re > 2300.0
    Debug "-> Flow Regime: TURBULENT (Standard for air ventilation)"
  Else
    Debug "-> Flow Regime: LAMINAR"
  EndIf
  Debug "Calculated Darcy Friction Factor (Lambda): " + StrD(Lambda, 5)
  Debug "**********************************************************************"
  
  ; ============================================================================
  ; TEST 9: TOTAL NETWORK PRESSURE LOSS ESTIMATION (LIVE FIELD CALCULATION)
  ; ============================================================================
  Define StretchLength.d = 25.0 
  Define LinearLoss.d = Duct::GetLinearPressureLoss(StretchLength, EquivDiameter, AirSpeed, Lambda, CurrentDensity)
  
  Define TotalZeta.d = 3.0 * 0.3 ; 3 x 90-degree duct bends
  Define ComponentLoss.d = Duct::GetLocalPressureLoss(TotalZeta, AirSpeed, CurrentDensity)
  Define TotalLoss.d = LinearLoss + ComponentLoss
  
  Debug "=== TEST 9: COMPLETE SYSTEM PRESSURE DROP OVERVIEW ==="
  Debug "Straight Duct Section Run (" + StrD(StretchLength, 1) + "m): " + StrD(LinearLoss, 1) + " Pa loss"
  Debug "Local Fittings Resistance (3x 90° Bends):        " + StrD(ComponentLoss, 1) + " Pa loss"
  Debug "----------------------------------------------------------------------"
  Debug "TOTAL STATIC PRESS DROP REQUIRED BY FAN:          " + StrD(TotalLoss, 1) + " Pa"
  Debug "**********************************************************************"

  ; ============================================================================
  ; TEST 21: CENTRAL FLUIDDB INITIALIZATION VIA DUCT BRIDGE
  ; ============================================================================
  Define ItemsLoaded.i = Duct::InitDatabase()
  Debug "=== TEST 21: CENTRAL FLUIDDB INITIALIZATION VIA BRIDGE ==="
  Debug "Successfully loaded " + Str(ItemsLoaded) + " components from global FluidDB into memory."
  Debug "**********************************************************************"
  
  ; ============================================================================
  ; TEST 23: DYNAMIC GEOMETRY FILTERING FOR UI COMBOBOXES
  ; ============================================================================
  NewList GuiDropdownList.FluidDB::DBFitting()
  
  ; Pass the historical GeometryFilter flag (1 = Round) into the new filter bridge
  Define Matches.i = Duct::FilterFittings(1, GuiDropdownList())
  
  Debug "=== TEST 23: DYNAMIC GEOMETRY FILTERING FOR UI ==="
  Debug "Filtering centralized FluidDB for ROUND duct components... Found " + Str(Matches) + " items."
  ForEach GuiDropdownList()
    Debug "-> UI Entry: " + LSet(GuiDropdownList()\Name, 32) + " | Zeta: " + StrD(GuiDropdownList()\Zeta, 2)
  Next
  Debug "**********************************************************************"

CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 261
; Folding = ---
; DPIAware
; CPU = 5