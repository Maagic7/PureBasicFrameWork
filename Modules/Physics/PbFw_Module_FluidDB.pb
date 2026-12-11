; ===========================================================================
;  FILE: PbFw_Module_FluidDB.pb
;  NAME: Module FluidDB [FluidDB::]
;  DESC: Central embedded database for hydraulic and ventilation fittings.
;  DESC: Segregates components by media and application environment type.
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

; XIncludeFile "PbFw_Module_FluidDB.pb"    ; FluidDB:: Global Component Registry

DeclareModule FluidDB
  EnableExplicit
  
  ; System Environment Classification Flags
  Enumeration ComponentType
    #DB_SYSTEM_All         = 0
    #DB_SYSTEM_DuctRound   = 1  ; Round air ventilation ducts (Wickelfalzrohr)
    #DB_SYSTEM_DuctRect    = 2  ; Rectangular air ventilation ducts
    #DB_SYSTEM_Hydraulic   = 3  ; Liquid pipes (Water / Hydraulic Mineral Oil)
  EndEnumeration

  ; Database entry memory layout structure
  Structure DBFitting
    Name.s
    Zeta.d
    SystemType.i ; Holds #DB_SYSTEM_DuctRound, #DB_SYSTEM_DuctRect, etc.
  EndStructure

  ; Public Functions - Core Database Engine (GUI & Solver Ready)
  Declare.i InitDatabase()
  Declare.d GetZetaByName(FittingName.s)
  Declare.i FilterFittings(SystemFilter.i, List OutputList.DBFitting())
    
  ; Master runtime collection list holding the pre-loaded elements
  Global NewList Fittings.DBFitting()
  
EndDeclareModule

Module FluidDB
  EnableExplicit
  
  ; ======================================================================
  ; NAME: InitDatabase
  ; DESC: Clears memory, restores pointer, and parses the embedded
  ;       DataSection into the global structured master list.
  ; RET.i: Total number of records successfully registered in memory.
  ; ======================================================================
  Procedure.i InitDatabase()
    ClearList(Fittings())
    Restore FluidZetaData
    
    Protected Count.i = 0, i.i
    Protected Name.s, Zeta.d, SystemType.i
    
    Read.i Count ; Read total record dimension header
    
    For i = 1 To Count
      Read.s Name
      Read.d Zeta
      Read.i SystemType
      
      AddElement(Fittings())
      Fittings()\Name       = Name
      Fittings()\Zeta       = Zeta
      Fittings()\SystemType = SystemType
    Next i
    
    ProcedureReturn Count
  EndProcedure
  ; ======================================================================
  ; NAME: GetZetaByName
  ; DESC: Searches the master registry for an exact name match and returns ζ.
  ; VAR(FittingName.s): Unique component descriptor string
  ; RET.d: Resistance coefficient Zeta [-], or 0.0 if not found
  ; ======================================================================
  Procedure.d GetZetaByName(FittingName.s)
    ForEach Fittings()
      If Fittings()\Name = FittingName
        ProcedureReturn Fittings()\Zeta
      EndIf
    Next
    ProcedureReturn 0.0
  EndProcedure

  ; ======================================================================
  ; NAME: FilterFittings
  ; DESC: Extracts components by their operational system classification.
  ; VAR(SystemFilter.i): #DB_SYSTEM_Hydraulic, _DuctRound, _DuctRect, or _All
  ; VAR(OutputList.DBFitting()): Target list to be filled with matches
  ; RET.i: Number of synchronized records copied
  ; ======================================================================
  Procedure.i FilterFittings(SystemFilter.i, List OutputList.DBFitting())
    ClearList(OutputList())
    Protected MatchCount.i = 0
    
    ForEach Fittings()
      If SystemFilter = #DB_SYSTEM_All Or Fittings()\SystemType = SystemFilter
        AddElement(OutputList())
        OutputList()\Name       = Fittings()\Name
        OutputList()\Zeta       = Fittings()\Zeta
        OutputList()\SystemType = Fittings()\SystemType
        MatchCount + 1
      EndIf
    Next
    
    ProcedureReturn MatchCount
  EndProcedure

  ; --- Centralized Database Grid holding standard engineering records ---
  DataSection
    FluidZetaData:
    Data.i 29 ; Total Number of elements registered
    
    ; === ROUND VENTILATION DUCT SYSTEM COMPONENTS ===
    Data.s "90° Bend (Sharp / Segmented)"   : Data.d 0.60 : Data.i #DB_SYSTEM_DuctRound
    Data.s "90° Bend (Standard R=D)"        : Data.d 0.30 : Data.i #DB_SYSTEM_DuctRound
    Data.s "90° Bend (Smooth R=1.5D)"       : Data.d 0.20 : Data.i #DB_SYSTEM_DuctRound
    Data.s "45° Bend (Standard)"            : Data.d 0.15 : Data.i #DB_SYSTEM_DuctRound
    Data.s "45° Bend (Smooth Run)"          : Data.d 0.10 : Data.i #DB_SYSTEM_DuctRound
    Data.s "T-Piece 90° (Branch Flow)"      : Data.d 1.20 : Data.i #DB_SYSTEM_DuctRound
    Data.s "T-Piece 90° (Straight Run)"     : Data.d 0.20 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Conical Reduction (Smooth)"     : Data.d 0.05 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Sudden Contraction (Sharp)"     : Data.d 0.50 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Duct Outlet Grid / Louver"      : Data.d 1.50 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Rain Cap (Kaminhaube)"          : Data.d 0.80 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Y-Piece 45° (Symmetrical)"      : Data.d 0.40 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Flexible Alum. Duct (per meter)": Data.d 0.90 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Disk Valve Exhaust (Abluft)"    : Data.d 1.80 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Disk Valve Supply (Zuluft Open)": Data.d 2.50 : Data.i #DB_SYSTEM_DuctRound
    Data.s "Silencer (Schalldaeupfer 1m)"   : Data.d 0.35 : Data.i #DB_SYSTEM_DuctRound
    
    ; === RECTANGULAR VENTILATION DUCT COMPONENTS ===
    Data.s "90° Mitred Bend (Sharp Corner)" : Data.d 1.20 : Data.i #DB_SYSTEM_DuctRect
    Data.s "90° Curved Bend (Standard)"     : Data.d 0.45 : Data.i #DB_SYSTEM_DuctRect
    Data.s "45° Mitred Bend"                : Data.d 0.50 : Data.i #DB_SYSTEM_DuctRect
    Data.s "45° Curved Bend"                : Data.d 0.20 : Data.i #DB_SYSTEM_DuctRect
    Data.s "T-Piece 90° (Branch Flow)"      : Data.d 1.50 : Data.i #DB_SYSTEM_DuctRect
    Data.s "T-Piece 90° (Straight Run)"     : Data.d 0.30 : Data.i #DB_SYSTEM_DuctRect
    Data.s "Symmetrical Transformation"     : Data.d 0.15 : Data.i #DB_SYSTEM_DuctRect
    Data.s "Air Intake / Exhaust Louver"    : Data.d 2.00 : Data.i #DB_SYSTEM_DuctRect
    Data.s "Duct Obstruction (Cylinder)"    : Data.d 0.35 : Data.i #DB_SYSTEM_DuctRect
    
    ; === HYDRAULIC PIPE SYSTEM COMPONENTS (WATER & MINERAL OIL) ===
    Data.s "Ball Valve (Kugelhahn Full Open)":Data.d 0.15 : Data.i #DB_SYSTEM_Hydraulic
    Data.s "Butterfly Valve (Klappe Open)"  : Data.d 0.40 : Data.i #DB_SYSTEM_Hydraulic
    Data.s "Check Valve (Rueckschlagventil)": Data.d 2.20 : Data.i #DB_SYSTEM_Hydraulic
    Data.s "Standard Gate Valve (Schieber)" : Data.d 0.25 : Data.i #DB_SYSTEM_Hydraulic
  EndDataSection
EndModule

; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  
  Debug "======================================================================"
  Debug "===                 FLUIDDB DATA ENGINE CORE VERIFICATION          ==="
  Debug "======================================================================"
  
  ; 1. Initialize the master database registry from DataSection
  Define RecordsLoaded.i = FluidDB::InitDatabase()
  
  Debug "Initializing core components... Success."
  Debug "Total Records synchronized into memory: " + Str(RecordsLoaded) + " registered items."
  Debug "----------------------------------------------------------------------"
  Debug ""
  
  ; ============================================================================
  ; TEST 1: ISOLATED NAME MATCHING AND METRIC EXTRACTION
  ; ============================================================================
  Define SearchItem.s = "Check Valve (Rueckschlagventil)"
  Define ExtractedZeta.d = FluidDB::GetZetaByName(SearchItem)
  
  Debug "=== TEST 1: POINT MATRIX RECORD EXTRACTION ==="
  Debug "Query Descriptor : '" + SearchItem + "'"
  Debug "Extracted Force ζ: " + StrD(ExtractedZeta, 2) + " (Dimensionless Boundary Factor)"
  Debug "----------------------------------------------------------------------"
  Debug ""
  
  ; ============================================================================
  ; TEST 2: GUI DROPDOWN CONSTRAINTS FILTERING (HYDRAULIC LOOP)
  ; ============================================================================
  ; We allocate a local runtime list for our user interface combobox
  NewList HydraulicComboList.FluidDB::DBFitting()
  
  ; Filter the global registry explicitly for liquid pipe components
  Define HydraulicCount.i = FluidDB::FilterFittings(FluidDB::#DB_SYSTEM_Hydraulic, HydraulicComboList())
  
  Debug "=== TEST 2: SYSTEM FILTERING FOR HYDRAULIC PIPING INTERFACES ==="
  Debug "Filtering target context: #DB_SYSTEM_Hydraulic -> Found " + Str(HydraulicCount) + " matches."
  Debug "Synchronizing UI drop-down entries..."
  
  ForEach HydraulicComboList()
    Debug "-> ComboBox Entry: " + LSet(HydraulicComboList()\Name, 35) + " | Zeta: " + StrD(HydraulicComboList()\Zeta, 2)
  Next
  Debug "----------------------------------------------------------------------"
  Debug ""
  
  ; ============================================================================
  ; TEST 3: GUI DROPDOWN CONSTRAINTS FILTERING (RECTANGULAR AIR VENTILATION)
  ; ============================================================================
  NewList RectDuctComboList.FluidDB::DBFitting()
  
  ; Filter the global registry explicitly for rectangular ventilation channels
  Define DuctCount.i = FluidDB::FilterFittings(FluidDB::#DB_SYSTEM_DuctRect, RectDuctComboList())
  
  Debug "=== TEST 3: SYSTEM FILTERING FOR RECTANGULAR AIR DUCT INTERFACES ==="
  Debug "Filtering target context: #DB_SYSTEM_DuctRect -> Found " + Str(DuctCount) + " matches."
  Debug "Synchronizing UI drop-down entries..."
  
  ForEach RectDuctComboList()
    Debug "-> ComboBox Entry: " + LSet(RectDuctComboList()\Name, 35) + " | Zeta: " + StrD(RectDuctComboList()\Zeta, 2)
  Next
  Debug "======================================================================"

CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 1
; Folding = --
; DPIAware
; CPU = 5