; ===========================================================================
;  FILE : PbFw_Module_YAML.pb
;  NAME : Module Lightweight YAML to JSON Converter [YAML::]
;  DESC : Converts structured YAML schema and report files into valid JSON
;  DESC : Pure PureBasic implementation with zero external DLL dependencies
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/12/08
; VERSION  :  0.10  Developer Version
; COMPILER :  PB 6.0 and higher
; OS       :  all
; LICENCE  :  MIT License see https://opensource.org
;             or \eERPpb\LICENSE
; ===========================================================================
; ChangeLog:
;{
; 2026/12/08  S.Maag: Initial integration
;}
; ============================================================================

; XIncludeFile "PbFw_Module_YAML.pb"   ; YAML::     YAML-to-JSON Converter

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

XIncludeFile "PbFw_Module_PX.pb"

DeclareModule YAML
  EnableExplicit
  Declare.s ToJSON(YamlText$)
  Declare.i LoadYAMLasJSON(FileName$, JsonID = #PB_Any)
EndDeclareModule

Module YAML
  EnableExplicit
  ;UseModule PX

  ; ======================================================================
  ; NAME: _StripComment
  ; DESC: Removes inline YAML comments starting with '#' while respecting
  ;       single/double quoted strings and escaped quotes.
  ; VAR(Line$): Single line of YAML text
  ; RET.s: Cleaned line without trailing comments or whitespace
  ; ======================================================================
  Procedure.s _StripComment(Line$)
    Protected *p.PX::pChar = @Line$
    Protected inQuote.c = 0
    Protected prevChar.c = 0
    Protected pos.i = 0

    While *p\c
      If (*p\c = '"' Or *p\c = 39) And prevChar <> '\' ; " or ' (not escaped)
        If inQuote = 0
          inQuote = *p\c
        ElseIf inQuote = *p\c
          inQuote = 0
        EndIf
      ElseIf *p\c = '#' And inQuote = 0
        ProcedureReturn RTrim(Left(Line$, pos))
      EndIf
      prevChar = *p\c
      PX::CInc(*p)
      pos + 1
    Wend
    ProcedureReturn RTrim(Line$)
  EndProcedure

  ; ======================================================================
  ; NAME: SplitFlowItems
  ; DESC: Splits a comma-separated YAML flow collection into individual items
  ;       while ignoring commas inside single or double quotes.
  ; VAR(List Items.s()): Target list receiving trimmed items
  ; VAR(Text$):          Inner content of { ... } or [ ... ]
  ; ======================================================================
  Procedure SplitFlowItems(List Items.s(), Text$)
    Protected *p.PX::pChar = @Text$
    Protected inQuote.c = 0
    Protected prevChar.c = 0
    Protected startPos.i = 1
    Protected pos.i = 1
    Protected token$

    ClearList(Items())

    While *p\c
      If (*p\c = '"' Or *p\c = 39) And prevChar <> '\'
        If inQuote = 0
          inQuote = *p\c
        ElseIf inQuote = *p\c
          inQuote = 0
        EndIf
      ElseIf *p\c = ',' And inQuote = 0
        token$ = Trim(Mid(Text$, startPos, pos - startPos))
        If token$ <> ""
          AddElement(Items())
          Items() = token$
        EndIf
        startPos = pos + 1
      EndIf
      prevChar = *p\c
      PX::CInc(*p)
      pos + 1
    Wend

    token$ = Trim(Mid(Text$, startPos))
    If token$ <> ""
      AddElement(Items())
      Items() = token$
    EndIf
  EndProcedure

  ; ======================================================================
  ; NAME: _FormatScalar
  ; DESC: Formats a raw YAML scalar value into a valid JSON primitive
  ;       (null, boolean, or escaped double-quoted string).
  ; VAR(Val$): Raw scalar string value from YAML
  ; RET.s: JSON-formatted scalar representation
  ; ======================================================================
  Procedure.s _FormatScalar(Val$)
    Val$ = Trim(Val$)
    If Val$ = "" : ProcedureReturn "null" : EndIf
    If LCase(Val$) = "true" Or LCase(Val$) = "false" : ProcedureReturn LCase(Val$) : EndIf
    
    ; Strip surrounding quotes if present
    If (Left(Val$, 1) = ~"\"" And Right(Val$, 1) = ~"\"") Or (Left(Val$, 1) = "'" And Right(Val$, 1) = "'")
      Val$ = Mid(Val$, 2, Len(Val$) - 2)
    EndIf
    
    ; Escape backslashes and double quotes for valid JSON
    Val$ = ReplaceString(Val$, ~"\\", ~"\\\\")
    Val$ = ReplaceString(Val$, ~"\"", ~"\\\"")
    ProcedureReturn ~"\"" + Val$ + ~"\""
  EndProcedure

  ; ======================================================================
  ; NAME: _ParseFlowValue
  ; DESC: Converts inline YAML flow collections ({ key: val } or [a, b])
  ;       or scalar values into their corresponding JSON syntax.
  ; VAR(Val$): Raw value portion right of the colon
  ; RET.s: Valid JSON object, array, or scalar string
  ; ======================================================================
  Procedure.s _ParseFlowValue(Val$)
    Protected NewList Pairs.s()
    Protected inner$, out$, k$, v$, colonPos.i

    Val$ = Trim(Val$)
    ; Inline Map: { type: INT, pk: true, comment: "CU, AL, AG, MS" }
    If Left(Val$, 1) = "{" And Right(Val$, 1) = "}"
      inner$ = Mid(Val$, 2, Len(Val$) - 2)
      SplitFlowItems(Pairs(), inner$)
      out$ = "{"
      ForEach Pairs()
        colonPos = FindString(Pairs(), ":")
        If colonPos
          k$ = Trim(Left(Pairs(), colonPos - 1))
          v$ = Trim(Mid(Pairs(), colonPos + 1))
          If out$ <> "{" : out$ + ", " : EndIf
          out$ + ~"\"" + k$ + ~"\": " + _FormatScalar(v$)
        EndIf
      Next
      ProcedureReturn out$ + "}"
    EndIf

    ; Inline Array: [col1, col2]
    If Left(Val$, 1) = "[" And Right(Val$, 1) = "]"
      inner$ = Mid(Val$, 2, Len(Val$) - 2)
      SplitFlowItems(Pairs(), inner$)
      out$ = "["
      ForEach Pairs()
        If out$ <> "[" : out$ + ", " : EndIf
        out$ + _FormatScalar(Pairs())
      Next
      ProcedureReturn out$ + "]"
    EndIf

    ProcedureReturn _FormatScalar(Val$)
  EndProcedure

  ; ======================================================================
  ; NAME: ToJSON
  ; DESC: Parses an indentation-based YAML string into a complete,
  ;       well-formed JSON string.
  ; VAR(YamlText$): Full YAML content as string
  ; RET.s: Complete JSON string ready for PureBasic ParseJSON()
  ; ======================================================================
    ; In Module YAML: ToJSON(YamlText$) ersetzen durch diese erweiterte Version:
  Procedure.s ToJSON(YamlText$)
    Protected NewList Lines.s()
    Protected Dim IndentStack.i(32)
    Protected Dim HasItem.i(32)
    Protected Dim IsArray.i(32) ; Merkt sich, ob die Ebene '{' oder '[' ist
    Protected depth.i = 0, indent.i, colonPos.i
    Protected clean$, key$, val$, item$, json$

    YamlText$ = ReplaceString(YamlText$, #CRLF$, #LF$)
    PX::SplitStringList(Lines(), YamlText$, #LF$, #False)

    IndentStack(0) = -1
    IsArray(0) = #False
    json$ = "{"

    ForEach Lines()
      clean$ = _StripComment(Lines())
      If Trim(clean$) = "" : Continue : EndIf

      indent = Len(clean$) - Len(LTrim(clean$))
      clean$ = Trim(clean$)

      ; Offene Blöcke schließen (Arrays nur bei echt kleinerer Einrückung, Objekte bei <=)
      While depth > 0 And ((IsArray(depth) And indent < IndentStack(depth)) Or (Not IsArray(depth) And indent <= IndentStack(depth)))
        If IsArray(depth)
          json$ + #LF$ + Space(depth * 2) + "]"
        Else
          json$ + #LF$ + Space(depth * 2) + "}"
        EndIf
        depth - 1
      Wend

      ; Fall A: Listen-Eintrag "- wert"
      If Left(clean$, 2) = "- " Or clean$ = "-"
        item$ = Trim(Mid(clean$, 3))
        ; Falls das Array noch nicht geöffnet wurde (weil vorher "key:" kam)
        If Not IsArray(depth)
          ; Das zuvor geöffnete "{" in "[" umwandeln
          If Right(json$, 1) = "{"
            json$ = Left(json$, Len(json$) - 1) + "["
            IsArray(depth) = #True
            IndentStack(depth) = indent
          EndIf
        EndIf
        If HasItem(depth) : json$ + "," : EndIf
        HasItem(depth) = #True
        json$ + #LF$ + Space((depth + 1) * 2) + _ParseFlowValue(item$)
        Continue
      EndIf

      ; Fall B: Key-Value Paar "key: val"
      colonPos = FindString(clean$, ":")
      If colonPos
        key$ = Trim(Left(clean$, colonPos - 1))
        val$ = Trim(Mid(clean$, colonPos + 1))

        If HasItem(depth) : json$ + "," : EndIf
        HasItem(depth) = #True

        If val$ = ""
          depth + 1
          IndentStack(depth) = indent
          HasItem(depth) = #False
          IsArray(depth) = #False
          json$ + #LF$ + Space(depth * 2) + ~"\"" + key$ + ~"\": {"
        Else
          json$ + #LF$ + Space((depth + 1) * 2) + ~"\"" + key$ + ~"\": " + _ParseFlowValue(val$)
        EndIf
      EndIf
    Next

    While depth > 0
      If IsArray(depth)
        json$ + #LF$ + Space(depth * 2) + "]"
      Else
        json$ + #LF$ + Space(depth * 2) + "}"
      EndIf
      depth - 1
    Wend

    ProcedureReturn json$ + #LF$ + "}"
  EndProcedure

  ; ======================================================================
  ; NAME: LoadYAMLasJSON
  ; DESC: Reads a UTF-8 YAML file from disk, converts it to JSON, and
  ;       parses it into a native PureBasic JSON object.
  ; VAR(FileName$): Path to the .yaml file
  ; VAR(JsonID):    PureBasic JSON number or #PB_Any (default)
  ; RET.i: JSON handle on success (or non-zero if fixed ID), 0 on error
  ; ======================================================================
  Procedure.i LoadYAMLasJSON(FileName$, JsonID = #PB_Any)
    Protected fID.i = ReadFile(#PB_Any, FileName$, #PB_UTF8)
    Protected content$, jsonStr$, res.i
    If fID
      content$ = ReadString(fID, #PB_File_IgnoreEOL | #PB_UTF8)
      CloseFile(fID)
      jsonStr$ = ToJSON(content$)
      res = ParseJSON(JsonID, jsonStr$)
      If res = 0
        Debug "JSON Parse Error: " + JSONErrorMessage() + " at line " + Str(JSONErrorLine())
      EndIf
      ProcedureReturn res
    EndIf
    ProcedureReturn 0
  EndProcedure
  

EndModule


; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 171
; Folding = --
; DPIAware
; CPU = 5
; CompileSourceDirectory