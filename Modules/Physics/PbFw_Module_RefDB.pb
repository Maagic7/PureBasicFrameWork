; ==============================================================================
;  Module:       RefDB (Refrigerant Property & Safety Database - ISO 817 / EN 378)
;  Filename:     PbFw_Module_RefDB.pb
;  Dependencies: Standalone (matches GasDB:: architecture)
; ==============================================================================

DeclareModule RefDB
  EnableExplicit

  ; --- Data Structure for Refrigerants (ISO 817 / EN 378) ---
  Structure RefrigerantData
    Code.s                  ; R-Number / lookup key (e.g., "R290", "R32", "R744")
    Name.s                  ; Technical / chemical name
    MolarMassKgMol.d        ; Molar mass M in kg/mol
    IsentropicExponent.d    ; Vapor adiabatic index kappa (cp/cv)
    NormalBoilingPointK.d   ; Boiling point at 1.01325 bar in Kelvin (K)
    SafetyClass.s           ; ASHRAE 34 / ISO 817 class ("A1", "A2L", "A3", "B2L")
    LEL_VolFraction.d       ; Lower Explosive Limit as volume fraction (0.0 = non-flammable)
    LEL_KgM3.d              ; Lower Explosive Limit in kg/m³ (EN 378)
    PracticalLimitKgM3.d    ; Practical limit according to EN 378-1 (kg/m³)
    GWP.i                   ; Global Warming Potential (100-yr)
    IsFlammable.i           ; #True or #False
  EndStructure

  ; --- Public Function Declarations ---
  Declare Init()
  Declare.i GetRefrigerant(Code.s, *OutRef.RefrigerantData)
  Declare.i AddCustomRefrigerant(Code.s, Name.s, MolarMassKgMol.d, Kappa.d, BoilingK.d, SafetyClass.s, LEL_Vol.d = 0.0, LEL_KgM3.d = 0.0, PracLimit.d = 0.0, GWP.i = 0)

EndDeclareModule

Module RefDB
  EnableExplicit

  Global NewMap Refrigerants.RefrigerantData()
  Global IsInitialized.i = #False

  Procedure.i AddCustomRefrigerant(Code.s, Name.s, MolarMassKgMol.d, Kappa.d, BoilingK.d, SafetyClass.s, LEL_Vol.d = 0.0, LEL_KgM3.d = 0.0, PracLimit.d = 0.0, GWP.i = 0)
  ; ============================================================================
  ; NAME: AddCustomRefrigerant
  ; DESC: Adds or updates a refrigerant entry in the internal database map.
  ; RET.i: #True if successfully added
  ; ============================================================================
    Protected Key.s = UCase(Trim(Code))
    If Key = "" Or MolarMassKgMol <= 0.0 : ProcedureReturn #False : EndIf

    Refrigerants(Key)\Code                = Key
    Refrigerants(Key)\Name                = Name
    Refrigerants(Key)\MolarMassKgMol      = MolarMassKgMol
    Refrigerants(Key)\IsentropicExponent  = Kappa
    Refrigerants(Key)\NormalBoilingPointK = BoilingK
    Refrigerants(Key)\SafetyClass         = UCase(Trim(SafetyClass))
    Refrigerants(Key)\LEL_VolFraction     = LEL_Vol
    Refrigerants(Key)\LEL_KgM3            = LEL_KgM3
    Refrigerants(Key)\PracticalLimitKgM3  = PracLimit
    Refrigerants(Key)\GWP                 = GWP

    If LEL_Vol > 0.0
      Refrigerants(Key)\IsFlammable = #True
    Else
      Refrigerants(Key)\IsFlammable = #False
    EndIf

    ProcedureReturn #True
  EndProcedure
  Procedure Init()
  ; ============================================================================
  ; NAME: Init
  ; DESC: Populates the database with standard HVAC&R refrigerants (ISO 817 / EN 378).
  ; ============================================================================
    ClearMap(Refrigerants())

    ; Natural Refrigerants (including Propane R290)
    AddCustomRefrigerant("R290",    "Propane (C3H8)",                 0.044096, 1.13, 231.04, "A3",  0.017, 0.038, 0.00800, 3)
    AddCustomRefrigerant("R600A",   "Isobutane (C4H10)",              0.058122, 1.10, 261.40, "A3",  0.015, 0.043, 0.01100, 3)
    AddCustomRefrigerant("R1270",   "Propylene (C3H6)",               0.042080, 1.15, 225.46, "A3",  0.020, 0.046, 0.00800, 2)
    AddCustomRefrigerant("R717",    "Ammonia (NH3)",                  0.017031, 1.31, 239.82, "B2L", 0.150, 0.116, 0.00035, 0)
    AddCustomRefrigerant("R744",    "Carbon Dioxide (CO2)",           0.044010, 1.29, 194.69, "A1",  0.000, 0.000, 0.07000, 1)

    ; HFC & HFO Refrigerants (A1 & A2L)
    AddCustomRefrigerant("R32",     "Difluoromethane (CH2F2)",        0.052024, 1.25, 221.50, "A2L", 0.144, 0.307, 0.06100, 675)
    AddCustomRefrigerant("R134A",   "1,1,1,2-Tetrafluoroethane",      0.102032, 1.12, 247.08, "A1",  0.000, 0.000, 0.25000, 1430)
    AddCustomRefrigerant("R1234YF", "2,3,3,3-Tetrafluoropropene",     0.114042, 1.09, 243.67, "A2L", 0.062, 0.289, 0.05800, 4)
    AddCustomRefrigerant("R1234ZE", "trans-1,3,3,3-Tetrafluoropropene",0.114042, 1.09, 254.18, "A2L", 0.065, 0.303, 0.06100, 7)

    ; Common Blends
    AddCustomRefrigerant("R410A",   "R32 / R125 (50/50 wt%)",         0.072585, 1.17, 221.71, "A1",  0.000, 0.000, 0.44000, 2088)
    AddCustomRefrigerant("R407C",   "R32/R125/R134a (23/25/52 wt%)",  0.086204, 1.14, 229.52, "A1",  0.000, 0.000, 0.31000, 1774)
    AddCustomRefrigerant("R454B",   "R32 / R1234yf (68.9/31.1 wt%)",  0.062610, 1.19, 222.25, "A2L", 0.112, 0.296, 0.05900, 466)

    IsInitialized = #True
  EndProcedure

  Procedure.i GetRefrigerant(Code.s, *OutRef.RefrigerantData)
  ; ============================================================================
  ; NAME: GetRefrigerant
  ; DESC: Retrieves refrigerant properties by R-designation (e.g., "R290", "R32").
  ;       Automatically initializes the database if not already done.
  ; VAR(Code.s)                  : Refrigerant code string (case-insensitive)
  ; VAR(*OutRef.RefrigerantData) : Pointer to structure receiving the data
  ; RET.i                        : #True if refrigerant was found, #False otherwise
  ; ============================================================================
    If Not IsInitialized : Init() : EndIf
    If *OutRef = 0 : ProcedureReturn #False : EndIf

    Protected Key.s = UCase(Trim(Code))
    If FindMapElement(Refrigerants(), Key)
      CopyStructure(@Refrigerants(), *OutRef, RefrigerantData)
      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

EndModule

;- --- Verification Test ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("RefDB Module - Lookup Check")

  Define MyRef.RefDB::RefrigerantData

  If RefDB::GetRefrigerant("R290", @MyRef)
    PrintN("Found Ref  : " + MyRef\Name + " (" + MyRef\Code + ")")
    PrintN("Molar Mass : " + StrD(MyRef\MolarMassKgMol * 1000.0, 3) + " g/mol")
    PrintN("Kappa      : " + StrD(MyRef\IsentropicExponent, 2))
    PrintN("Boiling Pt : " + StrD(MyRef\NormalBoilingPointK - 273.15, 2) + " °C")
    PrintN("LEL (Vol)  : " + StrD(MyRef\LEL_VolFraction * 100.0, 2) + " % (" + StrD(MyRef\LEL_KgM3, 3) + " kg/m³)")
    PrintN("EN378 Class: " + MyRef\SafetyClass + " (Prac. Limit: " + StrD(MyRef\PracticalLimitKgM3, 4) + " kg/m³)")
  Else
    PrintN("Refrigerant not found!")
  EndIf

  Input()
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 2
; Folding = --
; EnableXP
; DPIAware