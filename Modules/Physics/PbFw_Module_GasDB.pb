; ==============================================================================
;  Module:       GasDB (Technical & Flammable Gas Property Database)
;  Filename:     PbFw_Module_GasDB.pb
;  Dependencies: Standalone (can be used with GasMath::)
; ==============================================================================

DeclareModule GasDB
  EnableExplicit

  ; --- Data Structure for Technical & Flammable Gases ---
  Structure GasData
    Formula.s               ; Chemical formula / lookup key (e.g., "H2", "CH4")
    Name.s                  ; English technical name
    MolarMassKgMol.d        ; Molar mass M in kg/mol
    IsentropicExponent.d    ; Kappa (cp/cv), dimensionless
    LEL_VolFraction.d       ; Lower Explosive Limit (0.0 - 1.0, 0.0 = non-flammable)
    UEL_VolFraction.d       ; Upper Explosive Limit (0.0 - 1.0, 0.0 = non-flammable)
    ExplosionGroup.s        ; ATEX Gas Group: "IIA", "IIB", "IIC", or "N/A"
    TempClass.s             ; ATEX Temperature Class: "T1" to "T6", or "N/A"
    IsFlammable.i           ; #True or #False
    IsOxidizer.i            ; #True (e.g., O2) or #False
  EndStructure

  ; --- Public Function Declarations ---
  Declare Init()
  Declare.i GetGas(Formula.s, *OutGas.GasData)
  Declare.i AddCustomGas(Formula.s, Name.s, MolarMassKgMol.d, Kappa.d, LEL.d = 0.0, UEL.d = 0.0, ExGroup.s = "N/A", TempClass.s = "N/A", IsOxidizer.i = #False)

EndDeclareModule

Module GasDB
  EnableExplicit

  Global NewMap Gases.GasData()
  Global IsInitialized.i = #False

  Procedure.i AddCustomGas(Formula.s, Name.s, MolarMassKgMol.d, Kappa.d, LEL.d = 0.0, UEL.d = 0.0, ExGroup.s = "N/A", TempClass.s = "N/A", IsOxidizer.i = #False)
  ; ============================================================================
  ; NAME: AddCustomGas
  ; DESC: Adds or updates a gas entry in the internal database map.
  ; RET.i: #True if successfully added
  ; ============================================================================
    Protected Key.s = UCase(Trim(Formula))
    If Key = "" Or MolarMassKgMol <= 0.0 : ProcedureReturn #False : EndIf

    Gases(Key)\Formula            = Key
    Gases(Key)\Name               = Name
    Gases(Key)\MolarMassKgMol     = MolarMassKgMol
    Gases(Key)\IsentropicExponent = Kappa
    Gases(Key)\LEL_VolFraction    = LEL
    Gases(Key)\UEL_VolFraction    = UEL
    Gases(Key)\ExplosionGroup     = ExGroup
    Gases(Key)\TempClass          = TempClass
    Gases(Key)\IsOxidizer         = IsOxidizer
    
    If LEL > 0.0
      Gases(Key)\IsFlammable = #True
    Else
      Gases(Key)\IsFlammable = #False
    EndIf

    ProcedureReturn #True
  EndProcedure

  Procedure Init()
  ; ============================================================================
  ; NAME: Init
  ; DESC: Populates the database with standard industrial and flammable gases.
  ;       Values according to IEC 60079-20-1 / NIST.
  ; ============================================================================
    ClearMap(Gases())

    ; Inert & Atmospheric Gases
    AddCustomGas("N2",   "Nitrogen",        0.028013, 1.40, 0.0,   0.0,   "N/A", "N/A", #False)
    AddCustomGas("O2",   "Oxygen",          0.031999, 1.40, 0.0,   0.0,   "N/A", "N/A", #True)
    AddCustomGas("AR",   "Argon",           0.039948, 1.67, 0.0,   0.0,   "N/A", "N/A", #False)
    AddCustomGas("HE",   "Helium",          0.004003, 1.66, 0.0,   0.0,   "N/A", "N/A", #False)
    AddCustomGas("CO2",  "Carbon Dioxide",  0.044010, 1.29, 0.0,   0.0,   "N/A", "N/A", #False)
    AddCustomGas("AIR",  "Dry Air",         0.028965, 1.40, 0.0,   0.0,   "N/A", "N/A", #False)

    ; Flammable & Technical Gases (IEC 60079-20-1)
    AddCustomGas("H2",   "Hydrogen",        0.002016, 1.41, 0.040, 0.770, "IIC", "T1",  #False)
    AddCustomGas("CH4",  "Methane",         0.016043, 1.31, 0.044, 0.170, "IIA", "T1",  #False)
    AddCustomGas("C2H6", "Ethane",          0.030070, 1.19, 0.024, 0.143, "IIA", "T1",  #False)
    AddCustomGas("C3H8", "Propane",         0.044096, 1.13, 0.017, 0.109, "IIA", "T1",  #False)
    AddCustomGas("C4H10","n-Butane",        0.058122, 1.09, 0.014, 0.094, "IIA", "T2",  #False)
    AddCustomGas("C2H4", "Ethylene",        0.028054, 1.24, 0.023, 0.360, "IIB", "T2",  #False)
    AddCustomGas("C2H2", "Acetylene",       0.026038, 1.26, 0.023, 1.000, "IIC", "T2",  #False)
    AddCustomGas("CO",   "Carbon Monoxide", 0.028010, 1.40, 0.109, 0.760, "IIB", "T1",  #False)
    AddCustomGas("NH3",  "Ammonia",         0.017031, 1.31, 0.150, 0.336, "IIA", "T1",  #False)
    AddCustomGas("H2S",  "Hydrogen Sulfide",0.034081, 1.32, 0.040, 0.455, "IIB", "T3",  #False)

    IsInitialized = #True
  EndProcedure
  
    Procedure.i GetGas(Formula.s, *OutGas.GasData)
  ; ============================================================================
  ; NAME: GetGas
  ; DESC: Retrieves gas properties by chemical formula (e.g., "H2", "CH4").
  ;       Automatically initializes the database if not already done.
  ; VAR(Formula.s)       : Chemical formula string (case-insensitive)
  ; VAR(*OutGas.GasData) : Pointer to structure receiving the gas data
  ; RET.i                : #True if gas was found, #False otherwise
  ; ============================================================================
    If Not IsInitialized : Init() : EndIf
    If *OutGas = 0 : ProcedureReturn #False : EndIf

    Protected Key.s = UCase(Trim(Formula))
    If FindMapElement(Gases(), Key)
      CopyStructure(@Gases(), *OutGas, GasData)
      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

EndModule

;- --- Verification Test ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("GasDB Module - Lookup Check")

  Define MyGas.GasDB::GasData

  If GasDB::GetGas("H2", @MyGas)
    PrintN("Found Gas : " + MyGas\Name + " (" + MyGas\Formula + ")")
    PrintN("Molar Mass: " + StrD(MyGas\MolarMassKgMol * 1000.0, 3) + " g/mol")
    PrintN("Kappa     : " + StrD(MyGas\IsentropicExponent, 2))
    PrintN("LEL / UEL : " + StrD(MyGas\LEL_VolFraction * 100.0, 1) + "% / " + StrD(MyGas\UEL_VolFraction * 100.0, 1) + "%")
    PrintN("ATEX Class: " + MyGas\ExplosionGroup + " / " + MyGas\TempClass)
  Else
    PrintN("Gas not found!")
  EndIf

  Input()
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 136
; Folding = --
; EnableXP
; DPIAware