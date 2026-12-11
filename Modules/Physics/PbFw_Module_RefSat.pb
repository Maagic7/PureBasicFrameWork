; ==============================================================================
;  Module:       RefSat (Refrigerant Saturation P-T: Wagner & Antoine Equations)
;  Filename:     PbFw_Module_RefSat.pb
;  Dependencies: Standalone
; ==============================================================================

DeclareModule RefSat
  EnableExplicit

  ; --- Calculation Method Constants ---
  Enumeration
    #Method_Auto    ; Uses Wagner if available, falls back to Antoine
    #Method_Wagner  ; High-precision 4-parameter Wagner equation (NIST)
    #Method_Antoine ; Fast 3-parameter Antoine equation
  EndEnumeration

  ; --- Wagner Equation Coefficients (2.5 - 5 Form) ---
  Structure WagnerCoeff
    Code.s
    Tc_K.d
    Pc_Bar.d
    A.d
    B.d
    C.d
    D.d
    MinTempK.d
  EndStructure

  ; --- Antoine Equation Coefficients (P in bar abs, T in Kelvin) ---
  Structure AntoineCoeff
    Code.s
    A.d
    B.d
    C.d
    MinTempK.d
    MaxTempK.d
  EndStructure

  ; --- Single Table Row for PLC Export ---
  Structure PT_Point
    PressureBarAbs.d
    PressureBarRel.d
    TempKelvin.d
    TempCelsius.d
  EndStructure

  Declare Init()
  Declare.d SaturationPressureBar(Code.s, TempKelvin.d, Method.i = #Method_Auto)
  Declare.d SaturationTempK(Code.s, PressureBarAbs.d, Method.i = #Method_Auto)
  Declare.i GeneratePT_Table(Code.s, StartBarAbs.d, EndBarAbs.d, StepBar.d, List OutTable.PT_Point(), Method.i = #Method_Auto, AmbientBar.d = 1.01325)
  
  ; --- Public Export Declarations (add to DeclareModule RefSat) ---
  Declare.i ExportTableToCSV(Filename.s, List Table.PT_Point(), Separator.s = ";")
  Declare.i ExportTableToPLC_ST(Filename.s, List Table.PT_Point(), ArrayName.s = "R290_SatTempC", Decimals.i = 2)

EndDeclareModule

Module RefSat
  EnableExplicit

  Global NewMap WagnerMap.WagnerCoeff()
  Global NewMap AntoineMap.AntoineCoeff()
  Global IsInitialized.i = #False

  Procedure AddWagner(Code.s, Tc_K.d, Pc_Bar.d, A.d, B.d, C.d, D.d, MinTempC.d)
    Protected Key.s = UCase(Trim(Code))
    WagnerMap(Key)\Code     = Key
    WagnerMap(Key)\Tc_K     = Tc_K
    WagnerMap(Key)\Pc_Bar   = Pc_Bar
    WagnerMap(Key)\A        = A
    WagnerMap(Key)\B        = B
    WagnerMap(Key)\C        = C
    WagnerMap(Key)\D        = D
    WagnerMap(Key)\MinTempK = MinTempC + 273.15
  EndProcedure

  Procedure AddAntoine(Code.s, A.d, B.d, C.d, MinC.d, MaxC.d)
    Protected Key.s = UCase(Trim(Code))
    AntoineMap(Key)\Code     = Key
    AntoineMap(Key)\A        = A
    AntoineMap(Key)\B        = B
    AntoineMap(Key)\C        = C
    AntoineMap(Key)\MinTempK = MinC + 273.15
    AntoineMap(Key)\MaxTempK = MaxC + 273.15
  EndProcedure

  Procedure Init()
    ClearMap(WagnerMap())
    ClearMap(AntoineMap())

    ; 1. High-Precision Wagner Constants (NIST / Poling)
    AddWagner("R290",    369.89, 42.512, -6.76368,  1.55481, -1.58720, -2.02400, -100.0)
    AddWagner("R600A",   407.81, 36.290, -6.95579,  1.50090, -2.52717, -1.49776,  -90.0)
    AddWagner("R717",    405.40, 113.33, -7.29650,  1.61805, -1.95654, -2.11411,  -75.0)
    AddWagner("R744",    304.13, 73.773, -7.06020,  1.93912, -1.64635, -3.29956,  -56.5)
    AddWagner("R32",     351.26, 57.820, -7.05860,  1.58760, -2.18520, -2.41050,  -80.0)
    AddWagner("R134A",   374.21, 40.593, -7.68655,  2.31179, -2.03955, -3.58376,  -80.0)
    AddWagner("R1234YF", 367.85, 33.822, -7.42150,  1.94520, -2.48100, -2.91500,  -70.0)

    ; 2. Fast Antoine Constants (HVAC&R range, includes blends like R410A)
    AddAntoine("R290",  4.01158, 834.260, -22.763, -45.0, 70.0)
    AddAntoine("R32",   4.21840, 821.500, -25.100, -50.0, 65.0)
    AddAntoine("R134A", 4.18520, 915.400, -28.600, -40.0, 75.0)
    AddAntoine("R717",  4.48540, 926.132, -32.980, -40.0, 70.0)
    AddAntoine("R744",  4.68500, 765.000, -18.500, -55.0, 25.0)
    AddAntoine("R410A", 4.23100, 830.200, -24.800, -50.0, 60.0)

    IsInitialized = #True
  EndProcedure

  Procedure.d SaturationPressureBar(Code.s, TempKelvin.d, Method.i = #Method_Auto)
    If Not IsInitialized : Init() : EndIf
    If TempKelvin <= 0.0 : ProcedureReturn 0.0 : EndIf

    Protected Key.s = UCase(Trim(Code))
    Protected UseWagner.i = #False

    If Method = #Method_Wagner Or (Method = #Method_Auto And FindMapElement(WagnerMap(), Key))
      UseWagner = #True
    EndIf

    If UseWagner And FindMapElement(WagnerMap(), Key)
      If TempKelvin > WagnerMap()\Tc_K : ProcedureReturn 0.0 : EndIf
      Protected Tr.d  = TempKelvin / WagnerMap()\Tc_K
      Protected Tau.d = 1.0 - Tr
      Protected ExpVal.d = (WagnerMap()\A * Tau + WagnerMap()\B * Pow(Tau, 1.5) + WagnerMap()\C * Pow(Tau, 2.5) + WagnerMap()\D * Pow(Tau, 5.0)) / Tr
      ProcedureReturn WagnerMap()\Pc_Bar * Exp(ExpVal)
    ElseIf (Method = #Method_Antoine Or Method = #Method_Auto) And FindMapElement(AntoineMap(), Key)
      Protected Denom.d = TempKelvin + AntoineMap()\C
      If Denom = 0.0 : ProcedureReturn 0.0 : EndIf
      ProcedureReturn Pow(10.0, AntoineMap()\A - (AntoineMap()\B / Denom))
    EndIf

    ProcedureReturn 0.0
  EndProcedure

  Procedure.d SaturationTempK(Code.s, PressureBarAbs.d, Method.i = #Method_Auto)
    If Not IsInitialized : Init() : EndIf
    If PressureBarAbs <= 0.0 : ProcedureReturn 0.0 : EndIf

    Protected Key.s = UCase(Trim(Code))
    Protected UseWagner.i = #False

    If Method = #Method_Wagner Or (Method = #Method_Auto And FindMapElement(WagnerMap(), Key))
      UseWagner = #True
    EndIf

    If UseWagner And FindMapElement(WagnerMap(), Key)
      If PressureBarAbs > WagnerMap()\Pc_Bar : ProcedureReturn 0.0 : EndIf
      Protected LowT.d  = WagnerMap()\MinTempK
      Protected HighT.d = WagnerMap()\Tc_K
      Protected MidT.d, i.i
      For i = 1 To 50
        MidT = 0.5 * (LowT + HighT)
        If SaturationPressureBar(Key, MidT, #Method_Wagner) < PressureBarAbs
          LowT = MidT
        Else
          HighT = MidT
        EndIf
      Next
      ProcedureReturn 0.5 * (LowT + HighT)
    ElseIf (Method = #Method_Antoine Or Method = #Method_Auto) And FindMapElement(AntoineMap(), Key)
      Protected Denom.d = AntoineMap()\A - Log10(PressureBarAbs)
      If Denom = 0.0 : ProcedureReturn 0.0 : EndIf
      ProcedureReturn (AntoineMap()\B / Denom) - AntoineMap()\C
    EndIf

    ProcedureReturn 0.0
  EndProcedure

  Procedure.i GeneratePT_Table(Code.s, StartBarAbs.d, EndBarAbs.d, StepBar.d, List OutTable.PT_Point(), Method.i = #Method_Auto, AmbientBar.d = 1.01325)
    ClearList(OutTable())
    If StepBar <= 0.0 Or EndBarAbs < StartBarAbs : ProcedureReturn 0 : EndIf

    Protected Steps.i = Round((EndBarAbs - StartBarAbs) / StepBar, #PB_Round_Nearest)
    Protected i.i, CurrentP.d, TempK.d

    For i = 0 To Steps
      CurrentP = StartBarAbs + (i * StepBar)
      TempK    = SaturationTempK(Code, CurrentP, Method)
      If TempK > 0.0
        AddElement(OutTable())
        OutTable()\PressureBarAbs = CurrentP
        OutTable()\PressureBarRel = CurrentP - AmbientBar
        OutTable()\TempKelvin     = TempK
        OutTable()\TempCelsius    = TempK - 273.15
      EndIf
    Next

    ProcedureReturn ListSize(OutTable())
  EndProcedure
  
  Procedure.i ExportTableToCSV(Filename.s, List Table.PT_Point(), Separator.s = ";")
  ; ============================================================================
  ; NAME: ExportTableToCSV
  ; DESC: Exports a generated P-T saturation table to a CSV file.
  ; RET.i: #True on success, #False on error
  ; ============================================================================
    If ListSize(Table()) = 0 : ProcedureReturn #False : EndIf

    Protected FileID.i = CreateFile(#PB_Any, Filename)
    If FileID = 0 : ProcedureReturn #False : EndIf

    WriteStringN(FileID, "Index" + Separator + "P_abs_bar" + Separator + "P_rel_bar" + Separator + "Temp_K" + Separator + "Temp_C")

    Protected Idx.i = 0
    ForEach Table()
      WriteStringN(FileID, Str(Idx) + Separator + StrD(Table()\PressureBarAbs, 4) + Separator + StrD(Table()\PressureBarRel, 4) + Separator + StrD(Table()\TempKelvin, 4) + Separator + StrD(Table()\TempCelsius, 3))
      Idx + 1
    Next

    CloseFile(FileID)
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i ExportTableToPLC_ST(Filename.s, List Table.PT_Point(), ArrayName.s = "R290_SatTempC", Decimals.i = 2)
  ; ============================================================================
  ; NAME: ExportTableToPLC_ST
  ; DESC: Exports the temperature curve as an IEC 61131-3 ST / Siemens SCL array.
  ; RET.i: #True on success, #False on error
  ; ============================================================================
    Protected Count.i = ListSize(Table())
    If Count = 0 : ProcedureReturn #False : EndIf

    FirstElement(Table())
    Protected StartP.d = Table()\PressureBarAbs
    LastElement(Table())
    Protected EndP.d   = Table()\PressureBarAbs
    Protected StepP.d  = 0.0
    If Count > 1 : StepP = (EndP - StartP) / (Count - 1) : EndIf

    Protected FileID.i = CreateFile(#PB_Any, Filename)
    If FileID = 0 : ProcedureReturn #False : EndIf

    WriteStringN(FileID, "// Auto-generated by PbFw RefSat Module")
    WriteStringN(FileID, "// Range: " + StrD(StartP, 3) + " to " + StrD(EndP, 3) + " bar abs (Step: " + StrD(StepP, 4) + " bar)")
    If StepP > 0.0
      WriteStringN(FileID, "// PLC Index Formula: Idx := REAL_TO_INT(ROUND((P_abs - " + StrD(StartP, 4) + ") / " + StrD(StepP, 4) + "));")
    EndIf
    WriteStringN(FileID, ArrayName + " : ARRAY[0.." + Str(Count - 1) + "] OF REAL := [")

    Protected Idx.i = 0
    Protected LineStr.s = "    "
    ForEach Table()
      LineStr + StrD(Table()\TempCelsius, Decimals)
      If Idx < Count - 1 : LineStr + ", " : EndIf
      Idx + 1
      If (Idx % 10) = 0 Or Idx = Count
        WriteStringN(FileID, LineStr)
        LineStr = "    "
      EndIf
    Next

    WriteStringN(FileID, "];")
    CloseFile(FileID)
    ProcedureReturn #True
  EndProcedure

EndModule

;- --- Verification Test ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("RefSat - Wagner vs. Antoine Comparison")

  Define P_Test.d = 5.879 ; bar abs for R290 (Propane)
  Define T_Wagner.d  = RefSat::SaturationTempK("R290", P_Test, RefSat::#Method_Wagner) - 273.15
  Define T_Antoine.d = RefSat::SaturationTempK("R290", P_Test, RefSat::#Method_Antoine) - 273.15

  PrintN("R290 @ " + StrD(P_Test, 3) + " bar abs:")
  PrintN("Wagner  Temp : " + StrD(T_Wagner, 3) + " °C (NIST Reference)")
  PrintN("Antoine Temp : " + StrD(T_Antoine, 3) + " °C (Fast Approximation)")
  Input()
  
  NewList ExportList.RefSat::PT_Point()
  If RefSat::GeneratePT_Table("R290", 1.00, 15.00, 0.01, ExportList()) > 0
    RefSat::ExportTableToCSV("R290_Table.csv", ExportList())
    RefSat::ExportTableToPLC_ST("R290_PLC.scl", ExportList(), "R290_SatTempC", 2)
    MessageRequester("RefSat Export", "CSV and PLC SCL files successfully generated!")
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 192
; FirstLine = 180
; Folding = --
; EnableXP
; DPIAware