; ===========================================================================
;  FILE : PbFw_Module_Menu.pb
;  NAME : Module Menu Menu::
;  DESC : Helper Functions for Creating Menues
;  DESC : 
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2023/11/17
; VERSION  :  0.0 Brainstorming Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
; ChangeLog: 
;{
; 
;}
;{ TODO:
;}
; ===========================================================================

;- ----------------------------------------------------------------------
;- Include Files
;-  ----------------------------------------------------------------------
XIncludeFile "PbFw_Module_PbFw.pb"            ; PbFw::  FrameWork control Module
XIncludeFile "PbFw_Module_PX.pb"              ; PX::    Purebasic Extention Module
XIncludeFile "PbFw_Module_CodeCreation.pb"    ; CC::    Code creation Module

DeclareModule Menu
  
  EnableExplicit 
  
  Enumeration eMenuEntryType
    #Menu_EntryType_unknown    = 0
    #Menu_EntryType_Menu
    #Menu_EntryType_MenuBar
    #Menu_EntryType_OpenSubMenu
    #Menu_EntryType_CloseSubMenu
  EndEnumeration
  
  EnumerationBinary eMenuFlags
    #Menu_Flag_Hide       ; H
    #Menu_Flag_Disabled   ; D
    #Menu_Flag_Checked    ; C
  EndEnumeration
  
  Prototype.i InvokeEventProc()

  Structure TMenuEntry
    Key$          ; our internal Key for identification use
    Titel.s       ; Menu Titel, Caption
    ShortCut.s    ; ShortCut for Keyboard  "[SHIFT+F6]"  (but it is just the Text to see, Function must bei programmed!)
    VarText.s     ; Variable Text
    ItemID.i      ; The PB MenuItemID (MenuTitel(#ID_myMenu,)
    ImageID.i     ; Image ID if it is a ImageMenu (0 = StandardMenu)
    Type.i        ; Typ of Menu Entry (Enumeration EMenuEntryType)
    Flags.i       ; Flags(eMenuFlags): Hide, Disabled, Checked
    ref_mnuPB.i   ; Reference Menu ID: The MenuID of the Menu created with CreateMenu or CreateImageMenu. It must be set by code when creating!
    EventProc.InvokeEventProc   ; Address of MenuEventPocedure: direct call over Prototype InvokeEventProc
  EndStructure
  
  Structure TMenuTitle
    ref_mnuPB.i   ; Reference Menu ID: The MenuID from CreateMenu(#Menu, WindowID)
    xHide.i       ; #TRUE = Hide the Menu, #FALSE = Show the Menu
    Key$          ; our internal Key     "mnuFile"
    Titel.s       ; Menu Titel, Caption   "File"
    List lstMnu.TMenuEntry()    ; List with Menu Entries
  EndStructure
  
  ; This is the base Structure for Menus used in forms
  ; use it:  Structure TFrmDropDown Extends TMenu
  Structure TMenu
    mnuPB.i         ; The PureBasic #MenuID
    xInit.i         ; _menuIdxMax is initalized
    _mnuIdxMax.i    ; max Index of the following MenuEntries-Array
    MenuEntries.Menu::TMenuTitle[0]  ; this is the virtual Array access for the following Menus 
    ; here starts the Menu Titles like File.TMenuTitle, Edit.TMenuTitle
  EndStructure
    
  Structure TToolBarButton
    ButtonID.i
    ImageID.i
    Key$       ; our internal Key for identification use
  EndStructure  
  
  Structure TToolBar
    ID.i
    Key$       ; our internal Key for identification use
    List btnList.TToolBarButton()
  EndStructure
    
  Structure TGadget
    ID.i
    Text.s
    ToolTip.s
  EndStructure
  
  Declare.i Menu_LoadFromDataSection(*mnu.TMenuTitle, *pMenuData, *CallBackProc=0)
  Declare MenuDebug(*mnu.TMenuTitle, ConsoleDebug=#False)
  Declare.i Init_TFrmMenu(*drpdwn.TMenu, SizeOf_TFrmMenu)
  Declare.i Menu_AddTitle(*mnu.TMenuTitle, mnuPB)
  Declare.i Menu_AddAllTitles(*mnu.TMenu, mnuPB)
  Declare.i Menu_CreatePbCode(*mnu.TMenuTitle, wndPB)

EndDeclareModule

Module Menu
  
  EnableExplicit
  
  PbFw::ListModule(#PB_Compiler_Module)  ; Lists the Module in the ModuleList (for statistics)
  
  ;- ------------------------------
  ;- Private Functions
  ;- ------------------------------
  
  Procedure _GetNewMenuItemID()
  ; ============================================================================
  ; NAME: GetNewMenuID
  ; DESC: Gets a new MenuID for Menu-Entries and ToolBar-Buttons
  ; DESC: Clicks on both are handeled in PureBasic with EventMenu()
  ; DESC: The MenuID we'll get back in the EventLoop with MenuClicked = EventMenu()
  ; ============================================================================
    Static NewMenuItemID    ; The first MenuID will be 1 because we always add 1
    
    NewMenuItemID + 1
    ProcedureReturn NewMenuItemID
  EndProcedure
    
  Macro _mac_MoveReadPointer(pPointer, StringVar)
    pPointer = pPointer + Len(StringVar) * SizeOf(Character) + SizeOf(Character)
  EndMacro
  
  Prototype.s _InvokeDataCallBack(EntryName.s, n=0)    

  Procedure _LoadMenuEntryData(*pDataSection, *mnuEntry.TMenuEntry, *CallBackProc=0)
  ; ============================================================================
  ; NAME: _LoadMenuEntryData
  ; DESC: Load Datas of one MenuEntry from Datasection (like: File_Open or File_Close)
  ; DESC: Loading the EntryData is splitted from Menu_LoadFromDatasection
  ; DESC: because of easier loading with a Recursive Call of _LoadMenuEntryData
  ; VAR(*pDataSection): Pointer to DataSection. Start of EntryData
  ; VAR(*mnuEntry.TMenuEntry): a MenuEntry variable to receive the Datas
  ; RET.i : The new *pDataSection DataSection Pointer to continoue reading 
  ; ============================================================================
    Protected first$, txt$, xReadMore=#True
    Protected *pC.PX::pChar
    
    Debug "Procedure _LoadMenuEntryData"
    
    ; --------------------------------------------------
    ; Read the first Element
    ; --------------------------------------------------
    first$ = PeekS(*pDataSection)
    _mac_MoveReadPointer(*pDataSection, first$)
        
    ; Format of the MenuEntry in the Datasection
    ; [ControlString], [EntryName, EntryTitel, [ShortCut], [variable Text]]
    With *mnuEntry
      
      Select first$   ; check the first String in Line to see which type of entry we have
          
        Case #LF$             ; OpenSubMenu
          ; Debug "#LF$"
          ; If it is a SubMenu we need the MenuEntryData following #LF$
          ; The easy way to get this Data is a recursive call of _LoadMenuEntryData
          *pDataSection = _LoadMenuEntryData(*pDataSection, *mnuEntry, *CallBackProc)  ; Load the following MenuEntryData         
          \Type = #Menu_EntryType_OpenSubMenu           ; we have to correct the Type to OpenSubMenu
          
        Case #CR$             ; CloseSubMenu
          ; Debug "#CR$"
          \Type = #Menu_EntryType_CloseSubMenu
           
        Case "-"              ; MenuBar
          ; Debug "- MenuBar"
          \Type = #Menu_EntryType_MenuBar
          
        Case #EOT$            ; EndOfMenu -> Do Nothing
          ; Debug "#EOT$"
          \Type = #Menu_EntryType_unknown
         
        Default
         ; Debug first$
          
          \Key$ = first$
          \Type = #Menu_EntryType_Menu
          
          ; --------------------------------------------------
          ; Read the Menu Titel
          ; --------------------------------------------------
          txt$ = PeekS(*pDataSection)
          _mac_MoveReadPointer(*pDataSection, txt$)
          \Titel = txt$
          
          ; --------------------------------------------------
          ; Read the Menu ShortCut and/or variable Text
          ; --------------------------------------------------
          While xReadMore
            txt$ = PeekS(*pDataSection)
            *pC = @txt$
            
            Select *pC\c[0]  ; first Character
                
              Case '['            ; ShortCut
                _mac_MoveReadPointer(*pDataSection, txt$)
                \ShortCut = PX::TextBetween(txt$, "[", "]")
               
              Case '%'            ; options
                
                If *pC\c[1] = '\'
                  \VarText = txt$
                  
                  Select *pC\c[2]
                      
                    Case 'f', 'F'
                    ; --------------------------------------------------
                    ; Parse Flags %\f=CDH
                    ; --------------------------------------------------
                      If *pC\c[3] = '='
                        PX::CINC(*pC, 4)       ; Set Pointer to first Flag CDH
                        While *pC\c            ; While Not EndOfString
                          Select *pC\c
                            Case 'c', 'C'   ; Checked
                              \Flags + #Menu_Flag_Checked  
                              ; Debug "!!! Flag Checked " + txt$
                              
                            Case 'd', 'D'   ; Disabled
                              \Flags + #Menu_Flag_Disabled 
                              ; Debug "!!! Flag Disabled " + txt$
                            
                            Case 'h', 'H'   ; Hide
                              \Flags + #Menu_Flag_Hide 
                              ; Debug "!!! Flag Hide " + txt$                           
                          EndSelect                         
                          PX::CINC(*pC)    ; Pointer to next char
                        Wend
                        
                      Else
                        ; Syntax Error: '=' missing  
                        Debug "Syntax Error: '=' missing  "
                      EndIf
                      
                    Case 'i', 'I'   
                    ; --------------------------------------------------
                    ; Parse Image %\i=
                    ; --------------------------------------------------
                      If *pC\c[3] = '='
                        PX::CINC(*pC, 4)       ; Set Pointer to first Flag CDH
                        \ImageID = Val(PeekS(*pC))    ; ImageNo
                        
                      Else
                        
                      EndIf
                      
                    Case 'm', 'M'   
                    ; --------------------------------------------------
                    ; Parse variable MenuEntries  %\m=10 -> reserve 10 Entries
                    ; --------------------------------------------------
                      If *pC\c[3] = '='
                        PX::CINC(*pC, 4)       ; Set Pointer to first Flag CDH
                      Else
                        
                      EndIf
                     
                  EndSelect                  
                  
                Else
                  xReadMore = #False 
                EndIf
                
                _mac_MoveReadPointer(*pDataSection, txt$)
            
              Default             ; we are at the next MenuEntry -> Exit
                xReadMore = #False               
            EndSelect                   
          Wend        
      EndSelect    
      
      Debug \Key$ + " : " + \Titel + ": " + \ShortCut + " : " + \VarText + " : " + Str(\Type)
    EndWith
  
    ProcedureReturn *pDataSection   ; Return the actual ReadPointer of DataSection
  EndProcedure
  
  ;- ------------------------------
  ;- Public Functions
  ;- ------------------------------
  
  Procedure.i Menu_LoadFromDataSection(*mnu.TMenuTitle, *pMenuData, *CallBackProc=0)
  ; ============================================================================
  ; NAME: Menu_LoadFromDataSection
  ; DESC: Load the MenuData from Datasection for 1 Menu (like: File or Edit Menu)
  ; VAR(*mnu.TMenu): The main Menu variable like FrmDropDown\File
  ; VAR(*pMenuData): Pointer to start of MenuData in Datasection (?mnuFile)
  ; RET.i : No of MenuEntries = ListSize(FrmDropDown\File\lstMnu())
  ; ============================================================================
    Protected L, N
    Protected *pRdDS          ;  DataSection ReadPointer
    Protected mnuEntry.TMenuEntry
    Protected prefix$
    Protected NewList lstPrefix.s()
    
    If *pMenuData = 0 Or *pMenuData = 0
      ProcedureReturn 0  
    EndIf
    
    *pRdDS = *pMenuData     ; ReadPointer for DataSection = Start of Menu
    
    ; Read the frist line, what is the Menu Titel
    *pRdDS = _LoadMenuEntryData(*pRdDS, mnuEntry, *CallBackProc)  ; read Data and set new ReadPointer      
    *mnu\Key$ = mnuEntry\Key$
    *mnu\Titel = mnuEntry\Titel
    
    AddElement(lstPrefix())
    lstPrefix()=*mnu\Key$
    
    prefix$ = PX::JoinStringList(lstPrefix())
    Debug "Prefix = " + prefix$
    
    ; Read the MenuEntries
    Repeat  
      ClearStructure(mnuEntry, TMenuEntry)    ; first clear all MenuEntryData in our Structure Variable
      
      ; Read the MenuEntryData
      *pRdDS = _LoadMenuEntryData(*pRdDS, mnuEntry, *CallBackProc)  ; read Data and set new ReadPointer      
      
      Select mnuEntry\Type
          
        Case #Menu_EntryType_unknown
          Break         ; Exit Repeat  #EOT$ reached
          
        Case #Menu_EntryType_OpenSubMenu
            
          AddElement(lstPrefix())             ; Add new SubMenuName to PrefixList
          lstPrefix() = mnuEntry\Key$         ; Create the new Prefix for Key
          
          mnuEntry\Key$ = prefix$ + mnuEntry\Key$
          prefix$ = PX::JoinStringList(lstPrefix()) ; make one String of all Prefixes
          
        Case #Menu_EntryType_CloseSubMenu
          mnuEntry\Key$ ="/CloseSubMenu"
          
          LastElement(lstPrefix())
          DeleteElement(lstPrefix())          ; If SubMenu Close, remove the SubMenu-Key from Prefixes
          prefix$ = PX::JoinStringList(lstPrefix()) ; make one String of all Prefixes
                  
        Case #Menu_EntryType_MenuBar
          mnuEntry\Key$ ="/MenuBar"
          
        Default
          mnuEntry\ItemID = _GetNewMenuItemID()
          mnuEntry\Key$ = prefix$ + mnuEntry\Key$
          
      EndSelect  
      
      If mnuEntry\Type
        AddElement(*mnu\lstMnu())
        *mnu\lstMnu() = mnuEntry
      EndIf
      
    ForEver       
    
    MenuDebug(*mnu, #True)
    
    ProcedureReturn ListSize(*mnu\lstMnu())   ; Return the number of MenuEntries
  EndProcedure
  
  Procedure MenuDebug(*mnu.TMenuTitle, ConsoleDebug=#False)
    
    If #False ; ConsoleDebug
      OpenConsole("Debug")
      With *mnu
        PrintN("-----------------------")
        PrintN("Key  = " + \Key$)
        PrintN("Titel = " + \Titel)
        PrintN("-----------------------")
        ForEach \lstMnu()
          If \lstMnu()\Type = #Menu_EntryType_OpenSubMenu
            PrintN("/OpenSubmenu")
          EndIf
          
          PrintN("EntryName = " + \lstMnu()\Key$ + " : " + "Title = " + \lstMnu()\Titel + " : " + Str(\lstMnu()\Type)  ) 
        Next
        PrintN("-----------------------")
      EndWith
      
    Else
      
      With *mnu
        Debug "-----------------------"
        Debug "Key  = " + \Key$
        Debug "Titel = " + \Titel
        Debug "-----------------------"
        ForEach \lstMnu()
          If \lstMnu()\Type = #Menu_EntryType_OpenSubMenu
            Debug "/OpenSubmenu"
          EndIf
          
          Debug "EntryName = " + \lstMnu()\Key$ + " : " + "Title = " + \lstMnu()\Titel + " : " + Str(\lstMnu()\Type)   
        Next
        Debug "-----------------------" 
      EndWith
    EndIf
  EndProcedure
  
  Procedure.i Init_TFrmMenu(*FrmMenuBase.TMenu, SizeOf_TFrmMenu)
  ; ============================================================================
  ; NAME: Init_TFrmMenu
  ; DESC: 
  ; VAR(*FrmMenuBase.TFrmMenuBase): The FormMenu
  ; VAR(SizeOf_TFrmMenu): The Size of Structure TFrmMenu; SizeOf(FrmDropDown)
  ; RET.i : No of MenuEntries.TMenu
  ; ============================================================================
    Protected N  ; No of Menus in the Structure
    
    N = (SizeOf_TFrmMenu-(*FrmMenuBase\MenuEntries - *FrmMenuBase))/SizeOf(Menu::TMenuTitle)
    *FrmMenuBase\_mnuIdxMax = N-1
    *FrmMenuBase\xInit = #True
    ProcedureReturn N
  EndProcedure
  
  Procedure.i Menu_AddTitle(*mnu.TMenuTitle, mnuPB)
  ; ============================================================================
  ; NAME: Menu_AddTitle
  ; DESC:
  ; VAR(*mnu.TMenu): The main Menu variable like FrmDropDown\File
  ; VAR(mnuPB): The PB MenuID
  ; RET.i : No of MenuEntries = ListSize(FrmDropDown\File\lstMnu())
  ; ============================================================================
    Protected I
    Protected *m.TMenuEntry
    
    Debug "Procedure.i Menu_Create"
   
    If *mnu And IsMenu(mnuPB)    ; Pointer ok. and wndPB is a Window
      With *mnu
        ; \ID = CreateMenu(#PB_Any, WindowID(wndPB))  
        \ref_mnuPB = mnuPB        ; Set the Reference to the MenuID
       
        MenuTitle(\Titel)         ; Create the MenuHeadLine
        Debug "Add Menu " + \Titel
                  
        ForEach \lstMnu()
          *m = \lstMnu()
          *m\ref_mnuPB = mnuPB
          
          Select *m\Type
              
            Case #Menu_EntryType_Menu
              
              If (*m\Flags & #Menu_Flag_Hide) = 0
                MenuItem(*m\ItemID, *m\Titel)
                If *m\Flags & #Menu_Flag_Disabled
                  DisableMenuItem(mnuPB, *m\ItemID, #True)
                EndIf
                
                If (*m\Flags & #Menu_Flag_Checked)
                  SetMenuItemState(mnuPB, *m\ItemID, 1)
                EndIf
              EndIf              
              
            Case #Menu_EntryType_MenuBar
              MenuBar()
              
            Case #Menu_EntryType_OpenSubMenu
              OpenSubMenu(*m\Titel)
              
            Case #Menu_EntryType_CloseSubMenu
              CloseSubMenu()
              
          EndSelect           
        Next  
      EndWith     
    Else
      ProcedureReturn 0     
    EndIf
    
    ProcedureReturn #True  
  EndProcedure
  
  Procedure.i Menu_AddAllTitles(*mnu.TMenu, mnuPB)
  ; ============================================================================
  ; NAME: Menu_AddAllTitles
  ; DESC:
  ; VAR(*mnu.TMenu): The Menu Structure extented form TMenu)
  ; VAR(mnuPB): The PB MenuID
  ; RET.i : No of MenuEntries = ListSize(FrmDropDown\File\lstMnu())
  ; ============================================================================
    Protected I
    
    If *mnu\_mnuIdxMax > 0
      For I = 0 To *mnu\_mnuIdxMax
        Menu_AddTitle(*mnu\MenuEntries[I], mnuPB) 
      Next
    Else
      MessageRequester("Error Message for the Programer", "the Menu Structure is not initalized, Call Menu::Init_TFrmMenu() first")  
    EndIf
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i Menu_CreatePbCode(*mnu.TMenuTitle, wndPB)
  ; ============================================================================
  ; NAME: Menu_Create
  ; DESC: 
  ; VAR(*mnu.TMenu): The main Menu variable like FrmDropDown\File
  ; VAR(wndPB): The PureBasic #Window in which to create the menu
  ; RET.i : No of MenuEntries = ListSize(FrmDropDown\File\lstMnu())
  ; ============================================================================
    Protected I, xOk
    Protected *m.TMenuEntry
    Protected l$
    
    If *mnu And IsWindow(wndPB)     ; Pointer ok. and wndPB is a Window
      With *mnu
        CC::ClearCode()       
        ; \ID = CreateMenu(#PB_Any, WindowID(wndPB))  
        L$ = "ID = CreateMenu(#PB_Any, WindowID(wndPB))"
        CC::ADD(l$)
        
        ; MenuTitle(\Titel)
        l$ = "MenuTitle(" + PX::QuoteString(\Titel) + ")"
        CC::ADD(l$)
        
        If \ref_mnuPB            ; Menu created
          xOk = #True
          
          ForEach \lstMnu()
            *m = \lstMnu()
             
            Select *m\Type
                
              Case #Menu_EntryType_Menu
                
                If (*m\Flags & #Menu_Flag_Hide) = 0
                 ;MenuItem(*m\ItemID, *m\Titel)
                 l$ = "MenuItem(" + Str(*m\ItemID) + ", " + PX::QuoteString(*m\Titel) + ")"
                 CC::ADD(l$)
                 
;                   If *m\Flags & #Menu_Flag_Disabled
;                     DisableMenuItem(\ID, *m\ItemID, #True)
;                   EndIf
                EndIf
                
              Case #Menu_EntryType_MenuBar
                ; MenuBar()
                l$ = "MenuBar()"
                CC::ADD(l$)
                
              Case #Menu_EntryType_OpenSubMenu
                ; OpenSubMenu(*m\Titel)
                l$ = "OpenSubMenu(" + PX::QuoteString(*m\Titel) + ")"
                CC::ADD(l$)
                
              Case #Menu_EntryType_CloseSubMenu
                ; CloseSubMenu()
                l$ = "CloseSubMenu()"
                CC::ADD(l$)
               
            EndSelect           
          Next
        EndIf
      EndWith 
      Debug "CopyToClipboard"
      CC::CopyToClipBoard()
   EndIf
    
    If xOk
      ProcedureReturn #True  
    Else
      ProcedureReturn 0
    EndIf 
    
  EndProcedure
  
  
EndModule

CompilerIf  #PB_Compiler_IsMainFile
  
  EnableExplicit
  
  UseModule Menu
  
  ; Menus like in PB-IDE
  Structure TFrmDropDownMenu Extends TMenu
    File.TMenu
    Edit.TMenu
    From.TMenu
    Compiler.TMenu
    Debugger.TMenu
    Tools.TMenu
    Help. TMenu
  EndStructure 
    
  Global mnuDropDown.TFrmDropDownMenu
  Init_TFrmMenu(mnuDropDown, SizeOf(TFrmDropDownMenu))
  
  Define I, J, K, N, *ptr
  
  ; get NuberOfMenus
  
  With mnuDropDown
    \mnuPB = 99
    Debug "File"
    Debug @\MenuEntries[0]
    Debug @\File
    
    Debug "Edit"
    Debug @\MenuEntries[1]
    Debug @\Edit
    
    Debug mnuDropDown\_mnuIdxMax
  EndWith
  
  DataSection
    mnuFile:
    Data$ "mnuFile", "File"
    Data$   "_New",  "New", "[Ctrl+N]"
    Data$   "_Open", "Open...", "[Ctrl+O]"
    Data$   "_Save", "Save", "[Ctrl+S]"
    Data$   "_SaveAs", "Save As..."
    Data$   "_SaveAll", "Save All"
    Data$   "_Reload", "Reload"
    Data$   "_Close", "Close", "[Ctrl+W]"
    Data$   "_CloseAll", "Close All"
    Data$   "_ViewChanges", "View Changes"
    Data$   "-"
    Data$   "_ShowInFolder", "Show in Folder"
    Data$   "-"
    Data$   #LF$, "_FileFormat", "File Format"
    Data$     "_EncodingPlainText", "Encoding: Plain Text"
    Data$     "_EncodingUtf8", "Encoding Utf8"
    Data$     "-"
    Data$     "_NewLineCRLF", "Newline: Windows (CRLF)"
    Data$     "_NewLineLF", "Newline: Linux (LF)"
    Data$     "_NewlineCR", "Newline: MaxOS (CR)"       
    Data$   #CR$
    Data$   "-" 
    Data$   "_Prferences", "Preferences..."
    Data$   "-"
    Data$   "_SessionHistory", "Session History"
    Data$   #LF$, "_RecentFiles", "Recent Files"
    Data$     "_RecentFiles01", "File 1", "%\h"
    Data$     "_RecentFiles02", "File 2", "%\h"  
    Data$     "_RecentFiles03", "File 3", "%\h"  
    Data$     "_RecentFiles04", "File 4", "%\h"  
    Data$     "_RecentFiles05", "File 5", "%\h"  
    Data$     "_RecentFiles06", "File 6", "%\h"  
    Data$     "_RecentFiles07", "File 7", "%\h"  
    Data$     "_RecentFiles08", "File 8", "%\h"  
    Data$     "_RecentFiles09", "File 9", "%\h"  
    Data$     "_RecentFiles10", "File 10", "%\h"  
    Data$   #CR$
    Data$   "-"
    Data$   "_Quit", "Quit"
    Data$ #EOT$  
    
    mnuEdit:    
    Data$ "mnuEdit", "Edit"
    Data$   "_Undo", "Undo", "[Ctrl+Z]"
    Data$   "_Redo", "Redo", "[Ctrl+Y]"
    Data$   "-"
    Data$   "_Cut", "Cut", "[Ctrl+X]"
    Data$   "_Copy", "Copy", "[Ctrl+C]"
    Data$   "_Paste", "Paste", "[Ctrl+V]"
    Data$   "_PasteAsComment", "Paste as comment", "[Ctrl+Shift+V]"
    Data$   "-"
    Data$   "_InsertComments", "Insert comments", "[Ctrl+B]"
    Data$   "_RemoveComments", "Remove comments", "[Ctrl+Shift+B]"
    Data$   "_FormatIntendation", "Format intendation", "[Ctrl+I]"
    Data$   "-"
    Data$   "_SelectAll", "Select All", "[Ctrl+A]"
    Data$   "-"
    Data$   "_Goto", "Goto...", "[Ctrl+G]"
    Data$   "_GotoMatchingKeyword", "Goto matching Keyword", "[Ctrl+K]"
    Data$   "_GotoRecentLine", "Goto recent Line", "[Ctrl+L]"
    Data$   "-"
    Data$   "_ToggleCurrentFold", "Toggle current fold", "[F4]"
    Data$   "_ToggleAllFolds", "Toggle all folds", "[Ctrl+F4]"
    Data$   "-"
    Data$   "_AddRemoveMarker", "Add/Remove Marker", "[Ctrl+F2]"
    Data$   "_JumpToMarker", "Jump to Marker", "[F2]"
    Data$   "_ClearMarkers", "Clear Markers"
    Data$   "-"
    Data$   "_FindReplace", "Find/Replace", "[Ctrl+F]"
    Data$   "_FindNext", "Find Next", "[F3]"
    Data$   "_FindPrevious", "Find Previous", "[Shift+F3]"
    Data$   "_FindInFiles", "Find in Files...", "[Ctrl+Shift+F]"
    Data$   "_Replace", "Replace...", "[Ctrl+H]"   
    Data$ #EOT$
  EndDataSection
  
  UnuseModule Menu
CompilerEndIf

  
 
; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 363
; FirstLine = 342
; Folding = ---
; Optimizer
; CPU = 5