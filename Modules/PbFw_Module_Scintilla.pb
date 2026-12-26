; ===========================================================================
;  FILE : PbFw_Module_Scintilla.pb  [PART 1 / 3 : DeclareModule]
;  NAME : Scintilla Wrapper Module [SCI::]
;  DESC : Industrial Multi-Document Scintilla Wrapper with Container Lexer,
;         Multi-Line Comment State, Folding, Bookmarks, and Theme Support.
; ===========================================================================
;  AUTHOR   : Stefan Maag
;  DATE     : 2026/11/13
;  COAUTHOR : AI Assistant (Gemini)
;  VERSION  : 0.80 alpha
;  COMPILER : PB 6.10 - 6.30+
;  OS       : All (Windows, Linux, macOS)
;  LICENCE  : MIT License
; ===========================================================================

; ===========================================================================
;  KEY FEATURES & ARCHITECTURE HIGHLIGHTS:
;  ---------------------------------------------------------------------------
;  1. High-Speed Direct C-Calls (FastCall / DirectFunc):
;     - Uses #SCI_GETDIRECTFUNCTION & #SCI_GETDIRECTPOINTER to bypass OS
;       window message queues, providing up to 50x faster lexing on large files.
;  2. Zero-Copy Multi-Document Switching:
;     - Manages multiple TSciDocument instances inside a single ScintillaGadget
;       via #SCI_SETDOCPOINTER (preserves individual undo history, caret
;       position, scroll state, bookmarks, and fold levels in 0 ms).
;  3. Universal Built-In Container Lexer (#SCLEX_CONTAINER):
;     - 100% self-contained without external Lexilla.dll dependency.
;     - Dynamic keyword maps (4 style sets), configurable comment markers,
;       multi-line block comment state tracking (#SCI_SETLINESTATE), string
;       escape handling, hex/binary literals, and automatic code folding.
;  4. Industrial Defensive Safety (100% IMA-Safe):
;     - SafeSend dispatcher validates gadget handles before every call.
;     - Safe document reference counting (#SCI_ADDREFDOCUMENT / Release)
;       prevents dangling pointers when closing active tabs or windows.
;  5. Integrated Editor Comfort & Themes:
;     - Auto-indent on newline, live brace matching, dynamic line-number
;       margin width, bookmark navigation, UTF-8/ASCII/UTF-16 BOM auto-load,
;       search/replace (including regex), and Dark/Light theme presets.
; ===========================================================================

; ===========================================================================
;  DESIGN PHILOSOPHY & USAGE GUIDE:
;  ---------------------------------------------------------------------------
;  1. View / Document Separation (MVC-Inspired Architecture):
;     - TSCI represents the visible editor control (the "View" / Gadget).
;     - TSciDocument represents an in-memory text buffer (the "Model").
;     - You can host dozens of open files in a single ScintillaGadget and
;       switch between them in 0 ms via SwitchDocument(*Sci, *Doc).
;     - Note: Always keep track of your created *Doc pointers in a List or Map
;       and release them via FreeDocument() before calling Free(*Sci).
;
;  2. Language-Agnostic Lexing via Rules & Keyword Maps:
;     - Instead of hardcoded language parsers, syntax rules are defined in
;       TSciSetup\Rules (comment chars, prefixes, fold words, case sensitivity).
;     - Keywords are registered dynamically via SetKeywords(*Sci, Set 0..3, "...").
;     - To switch languages at runtime (e.g. PureBasic -> C/GLSL -> G-Code):
;       Update *Sci\Setup\Rules -> ApplySetup() -> ClearKeywords() -> SetKeywords().
;
;  3. Basic Quick-Start Workflow:
;     Step 1: *Sci = SCI::Create(x, y, w, h)  [or SCI::Attach(ExistingGadget)]
;     Step 2: SCI::SetKeywords(*Sci, 0, "Procedure EndProcedure If EndIf ...")
;     Step 3: SCI::LoadFile(*Sci, "source.pb") [or SCI::SetText(*Sci, Code$)]
;     Step 4: Optional tabs: *Doc2 = SCI::NewDocument(*Sci, #True)
;     Step 5: On exit: SCI::FreeDocument(*Sci, *Doc2) : SCI::Free(*Sci)
;
;  4. Host Event Integration:
;     - Pass an optional @MyNotifyCallback(*Sci, *scinotify) to Create/Attach
;       to react to #SCN_UPDATEUI (cursor position, modified status) without
;       touching the internal ScintillaCallBack.
; ===========================================================================

XIncludeFile "PbFw_Module_YAML.pb"

DeclareModule SCI
  EnableExplicit

  ;- Scintilla Style & Margin Constants
  #STYLE_DEFAULT      = 32
  #STYLE_LINENUMBER   = 33
  #STYLE_BRACELIGHT   = 34
  #STYLE_BRACEBAD     = 35
  #STYLE_INDENTGUIDE  = 37

  #MARGIN_LINENUMBERS = 0
  #MARGIN_SYMBOLS     = 1
  #MARGIN_FOLDING     = 2

  #MARKER_BOOKMARK    = 0

  ;- Custom Lexer Style IDs (0..31)
  Enumeration 0
    #LEXSTYLE_DEFAULT      ; 0: Normal text & whitespace
    #LEXSTYLE_COMMENT      ; 1: Line & block comments
    #LEXSTYLE_NUMBER       ; 2: Numbers, Hex, Binary, Float
    #LEXSTYLE_KEYWORD0     ; 3: Primary keywords (Control flow, Procedures)
    #LEXSTYLE_KEYWORD1     ; 4: Secondary keywords (Compiler directives)
    #LEXSTYLE_KEYWORD2     ; 5: Built-in functions / API commands
    #LEXSTYLE_KEYWORD3     ; 6: Custom user types / modules
    #LEXSTYLE_STRING       ; 7: Quoted strings & characters
    #LEXSTYLE_OPERATOR     ; 8: Operators & punctuation
    #LEXSTYLE_IDENTIFIER   ; 9: Variables & identifiers
    #LEXSTYLE_CONSTANT     ; 10: Constants (#PB_Any)
  EndEnumeration

  ;- Prototype for Optional Host Notification Callback
  Prototype ProtoHostNotify(*Sci, *scinotify.SCNotification)
  PrototypeC.i ProtoSciDirect(DirectPtr.i, Msg.i, wParam.i = 0, lParam.i = 0)

  ;- Structures
  Structure TSciDocument
    DocPointer.i           ; Internal Scintilla document pointer
    FileName$              ; Full file path or empty string
    Encoding.i             ; #PB_UTF8, #PB_Ascii, #PB_Unicode
    NewLineType.i          ; #SC_EOL_CRLF, #SC_EOL_LF, #SC_EOL_CR
    LastLineCount.i        ; Cached line count for margin width calculation
    ReadOnly.i             ; #True if document is locked
    UserData.i             ; Custom pointer for host application
  EndStructure

  Structure TSciLexerRules
    Enabled.i              ; #True to activate built-in container lexer
    CaseSensitive.i        ; #False for PureBasic, #True for C/GLSL/etc.
    LineComment$           ; e.g. ";" for PB or "//" for C/GLSL
    BlockCommentStart$     ; e.g. "/*" or "(*" or "{" (empty if unsupported)
    BlockCommentEnd$       ; e.g. "*/" or "*)" or "}" (empty if unsupported)
    StringDelimiters$      ; e.g. ~"\"" for PB, "'" for Pascal/TIA, ~"\"'" for C
    StringEscapeChar$      ; e.g. "~" for PB, "\" for C/GLSL, "$" for TIA
    ConstantPrefix$        ; e.g. "#"
    HexPrefix$             ; e.g. "$" or "0x"
    BinPrefix$             ; e.g. "%" or "0b"
    FoldOpenWords$         ; Space-separated fold openers
    FoldCloseWords$        ; Space-separated fold closers
    FoldCommentOpen$       ; e.g. ";{"
    FoldCommentClose$      ; e.g. ";}"
  EndStructure
  
  Structure TSciSetup
    FontName.s
    FontSize.i
    TabWidth.i
    UseTabs.i
    LineNumbers.i
    SymbolMargin.i
    FoldingMargin.i
    FoldingMarginWidth.i
    CaretLineVisible.i
    AutoIndent.i
    BraceMatching.i
    WordWrap.i
    Rules.TSciLexerRules
  EndStructure

  Structure TSciColorSetup
    ; Editor Colors
    BackColor.i
    ForeColor.i
    CaretColor.i
    CaretLineBack.i
    SelectionBack.i
    SelectionFore.i
    BraceLightFore.i
    BraceLightBack.i
    BraceBadFore.i

    ; Margin & Marker Colors
    LineNumberBack.i
    LineNumberFore.i
    FoldMarginBack.i
    FoldMarginHiBack.i
    FoldMarkerFore.i
    FoldMarkerBack.i
    BookmarkFore.i
    BookmarkBack.i

    ; Syntax Colors (Foreground)
    Comment.i
    Number.i
    Keyword0.i
    Keyword1.i
    Keyword2.i
    Keyword3.i
    String.i
    Operator.i
    Identifier.i
    Constant.i
  EndStructure
  
  Structure TSCI
    Gadget.i                       ; PureBasic ScintillaGadget ID
    *ActiveDoc.TSciDocument        ; Currently displayed document
    *HostCallback.ProtoHostNotify  ; Optional host event forwarder
    DirectFunc.ProtoSciDirect      ; Direct C function pointer for fast calls
    DirectPtr.i                    ; Direct C++ Scintilla object pointer
    Setup.TSciSetup                ; Active editor & lexer setup
    Colors.TSciColorSetup          ; Active color theme
    Map KeywordMap.i()             ; Lookup: Word -> StyleID
    Map FoldOpenMap.i()            ; Lookup: Word -> 1
    Map FoldCloseMap.i()           ; Lookup: Word -> 1
  EndStructure
  
  ;- Public API Declarations

  ; ======================================================================
  ; NAME: Create
  ; DESC: Creates a new ScintillaGadget and initializes a TSCI controller instance
  ; VAR(x): Gadget X position [px]
  ; VAR(y): Gadget Y position [px]
  ; VAR(Width): Gadget width [px]
  ; VAR(Height): Gadget height [px]
  ; VAR(*Setup.TSciSetup): Optional editor and lexer setup (0 = PureBasic defaults)
  ; VAR(*HostCallback.ProtoHostNotify): Optional host notification callback
  ; RET.i: Pointer to initialized TSCI instance, or 0 on failure
  ; ======================================================================
  Declare.i Create(x, y, Width, Height, *Setup.TSciSetup = 0, *HostCallback.ProtoHostNotify = 0)

  ; ======================================================================
  ; NAME: Attach
  ; DESC: Attaches a TSCI controller instance to an existing ScintillaGadget
  ; VAR(Gadget): Existing PureBasic ScintillaGadget ID
  ; VAR(*Setup.TSciSetup): Optional editor and lexer setup (0 = PureBasic defaults)
  ; VAR(*HostCallback.ProtoHostNotify): Optional host notification callback
  ; RET.i: Pointer to initialized TSCI instance, or 0 on failure
  ; ======================================================================
  Declare.i Attach(Gadget, *Setup.TSciSetup = 0, *HostCallback.ProtoHostNotify = 0)

  ; ======================================================================
  ; NAME: Free
  ; DESC: Releases the active document reference, unbinds the gadget, and frees the TSCI instance
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare Free(*Sci.TSCI)

  ; ======================================================================
  ; NAME: NewDocument
  ; DESC: Allocates a new internal Scintilla document buffer for multi-tab switching
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(SwitchTo): #True to immediately activate the new document in the gadget
  ; RET.i: Pointer to created TSciDocument structure, or 0 on failure
  ; ======================================================================
  Declare.i NewDocument(*Sci.TSCI, SwitchTo = #True)

  ; ======================================================================
  ; NAME: SwitchDocument
  ; DESC: Switches the visible Scintilla view to another TSciDocument in zero-copy time
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(*Doc.TSciDocument): Target document structure to display
  ; RET.i: #True on success, #False on invalid pointers
  ; ======================================================================
  Declare.i SwitchDocument(*Sci.TSCI, *Doc.TSciDocument)

  ; ======================================================================
  ; NAME: FreeDocument
  ; DESC: Releases Scintilla's internal document reference and frees the TSciDocument wrapper
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(*Doc.TSciDocument): Document structure to release
  ; ======================================================================
  Declare FreeDocument(*Sci.TSCI, *Doc.TSciDocument)

  ; ======================================================================
  ; NAME: GetDefaultPureBasicSetup
  ; DESC: Fills a TSciSetup structure with default PureBasic 6.x editor and lexer rules
  ; VAR(*Setup.TSciSetup): Target setup structure to populate
  ; ======================================================================
  Declare GetDefaultPureBasicSetup(*Setup.TSciSetup)

  ; ======================================================================
  ; NAME: GetDarkTheme
  ; DESC: Fills a TSciColorSetup structure with a modern dark syntax color palette
  ; VAR(*Colors.TSciColorSetup): Target color setup structure to populate
  ; ======================================================================
  Declare GetDarkTheme(*Colors.TSciColorSetup)

  ; ======================================================================
  ; NAME: GetLightTheme
  ; DESC: Fills a TSciColorSetup structure with a clean light syntax color palette
  ; VAR(*Colors.TSciColorSetup): Target color setup structure to populate
  ; ======================================================================
  Declare GetLightTheme(*Colors.TSciColorSetup)

  ; ======================================================================
  ; NAME: ApplySetup
  ; DESC: Applies editor settings, margins, markers, and lexer rules to the TSCI instance
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(*Setup.TSciSetup): Setup configuration to apply (0 = PureBasic defaults)
  ; RET.i: #True on success, #False on invalid instance
  ; ======================================================================
  Declare.i ApplySetup(*Sci.TSCI, *Setup.TSciSetup)

  ; ======================================================================
  ; NAME: SetColorSetup
  ; DESC: Applies font, margin, marker, and syntax highlight colors and re-lexes the document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(*Colors.TSciColorSetup): Color theme structure to apply (0 = Dark Theme)
  ; RET.i: #True on success, #False on invalid instance
  ; ======================================================================
  Declare.i SetColorSetup(*Sci.TSCI, *Colors.TSciColorSetup)

  ; ======================================================================
  ; NAME: SetKeywords
  ; DESC: Registers a space-separated list of keywords into the internal container lexer map
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(KeywordSet): Keyword group index (0..3 corresponding to #LEXSTYLE_KEYWORD0..3)
  ; VAR(Keywords$): Space-separated list of keywords
  ; RET.i: #True on success, #False if parameters are out of range
  ; ======================================================================
  Declare.i SetKeywords(*Sci.TSCI, KeywordSet, Keywords$)

  ; ======================================================================
  ; NAME: ClearKeywords
  ; DESC: Removes all registered keywords from the internal lexer lookup map
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare ClearKeywords(*Sci.TSCI)

  ; ======================================================================
  ; NAME: ReLexDocument
  ; DESC: Forces a full syntax highlighting and fold-level pass over the entire active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare ReLexDocument(*Sci.TSCI)

  ; ======================================================================
  ; NAME: LoadFile
  ; DESC: Loads a text file (auto-detecting UTF-8, ASCII, or UTF-16 BOM) into the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(FileName$): Full path to the source file
  ; RET.i: #True if the file was loaded successfully, #False otherwise
  ; ======================================================================
  Declare.i LoadFile(*Sci.TSCI, FileName$)

  ; ======================================================================
  ; NAME: SaveFile
  ; DESC: Saves the active document content as UTF-8 to disk and updates the save point
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(FileName$): Target file path (empty = uses ActiveDoc\FileName$)
  ; RET.i: #True if saved successfully, #False otherwise
  ; ======================================================================
  Declare.i SaveFile(*Sci.TSCI, FileName$ = "")

  ; ======================================================================
  ; NAME: IsModified
  ; DESC: Checks whether the active document has unsaved changes since the last save point
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: #True if modified, #False if unmodified
  ; ======================================================================
  Declare.i IsModified(*Sci.TSCI)

  ; ======================================================================
  ; NAME: SetSavePoint
  ; DESC: Marks the current undo state of the active document as unmodified
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare SetSavePoint(*Sci.TSCI)
  
    ; ======================================================================
  ; NAME: SetText
  ; DESC: Replaces the entire active document content with a UTF-8 converted string and re-lexes
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Text$): New document text content
  ; RET.i: #True on success, #False on invalid pointer or memory allocation error
  ; ======================================================================
  Declare.i SetText(*Sci.TSCI, Text$)

  ; ======================================================================
  ; NAME: GetText
  ; DESC: Retrieves the complete text content of the active document as a PureBasic string
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.s: Full document text content (empty string if empty or invalid)
  ; ======================================================================
  Declare.s GetText(*Sci.TSCI)

  ; ======================================================================
  ; NAME: GetSelectedText
  ; DESC: Retrieves the currently selected text range from the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.s: Currently selected text (empty string if no selection exists)
  ; ======================================================================
  Declare.s GetSelectedText(*Sci.TSCI)

  ; ======================================================================
  ; NAME: InsertText
  ; DESC: Replaces the current selection or inserts UTF-8 text at the caret position
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Text$): String to insert
  ; RET.i: #True on success, #False if invalid or empty
  ; ======================================================================
  Declare.i InsertText(*Sci.TSCI, Text$)

  ; ======================================================================
  ; NAME: Undo
  ; DESC: Reverts the last editing action in the active document's undo buffer
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare Undo(*Sci.TSCI)

  ; ======================================================================
  ; NAME: Redo
  ; DESC: Re-applies the previously undone editing action in the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare Redo(*Sci.TSCI)

  ; ======================================================================
  ; NAME: Cut
  ; DESC: Cuts the current selection to the system clipboard
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare Cut(*Sci.TSCI)

  ; ======================================================================
  ; NAME: Copy
  ; DESC: Copies the current selection to the system clipboard
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare Copy(*Sci.TSCI)

  ; ======================================================================
  ; NAME: Paste
  ; DESC: Pastes text from the system clipboard at the current caret position
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare Paste(*Sci.TSCI)

  ; ======================================================================
  ; NAME: SelectAll
  ; DESC: Selects the entire text content of the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare SelectAll(*Sci.TSCI)

  ; ======================================================================
  ; NAME: DuplicateLine
  ; DESC: Duplicates the line currently containing the caret directly below itself
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare DuplicateLine(*Sci.TSCI)

  ; ======================================================================
  ; NAME: DeleteLine
  ; DESC: Deletes the entire line currently containing the caret
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  Declare DeleteLine(*Sci.TSCI)

  ; ======================================================================
  ; NAME: SetZoom
  ; DESC: Sets the editor font zoom offset in points and updates the line number margin width
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(ZoomLevel): Zoom offset in points (-10 to +20, 0 = default size)
  ; ======================================================================
  Declare SetZoom(*Sci.TSCI, ZoomLevel)

  ; ======================================================================
  ; NAME: GetZoom
  ; DESC: Returns the current editor zoom offset in points
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: Current zoom level offset [pt]
  ; ======================================================================
  Declare.i GetZoom(*Sci.TSCI)

  ; ======================================================================
  ; NAME: FindText
  ; DESC: Searches for a text pattern in the active document and selects the match
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Text$): Search pattern string
  ; VAR(Flags): Scintilla search flags (e.g. #SCFIND_MATCHCASE, #SCFIND_WHOLEWORD, #SCFIND_REGEXP)
  ; VAR(WrapAround): #True to continue searching from the top if end of document is reached
  ; RET.i: Zero-based byte position of the match, or -1 if not found
  ; ======================================================================
  Declare.i FindText(*Sci.TSCI, Text$, Flags = 0, WrapAround = #True)

  ; ======================================================================
  ; NAME: ReplaceText
  ; DESC: Finds the next occurrence of Search$ and replaces it with Replace$
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Search$): Search pattern string
  ; VAR(Replace$): Replacement string
  ; VAR(Flags): Scintilla search flags
  ; RET.i: Zero-based byte position of the replaced match, or -1 if not found
  ; ======================================================================
  Declare.i ReplaceText(*Sci.TSCI, Search$, Replace$, Flags = 0)

  ; ======================================================================
  ; NAME: ReplaceAll
  ; DESC: Replaces all occurrences of Search$ with Replace$ as a single atomic undo action
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Search$): Search pattern string
  ; VAR(Replace$): Replacement string
  ; VAR(Flags): Scintilla search flags
  ; RET.i: Total number of replacements performed
  ; ======================================================================
  Declare.i ReplaceAll(*Sci.TSCI, Search$, Replace$, Flags = 0)

  ; ======================================================================
  ; NAME: GotoLine
  ; DESC: Unfolds any collapsed parent blocks and scrolls the view to the specified line
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Line): Zero-based target line index
  ; ======================================================================
  Declare GotoLine(*Sci.TSCI, Line)

  ; ======================================================================
  ; NAME: GetLineCount
  ; DESC: Returns the total number of lines in the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: Total line count (minimum 1)
  ; ======================================================================
  Declare.i GetLineCount(*Sci.TSCI)

  ; ======================================================================
  ; NAME: GetCaretPosition
  ; DESC: Returns the current zero-based byte offset of the caret in the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: Zero-based byte position
  ; ======================================================================
  Declare.i GetCaretPosition(*Sci.TSCI)

  ; ======================================================================
  ; NAME: GetCaretLine
  ; DESC: Returns the zero-based line index where the caret is currently located
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: Zero-based line number
  ; ======================================================================
  Declare.i GetCaretLine(*Sci.TSCI)

  ; ======================================================================
  ; NAME: GetCaretColumn
  ; DESC: Returns the zero-based column index of the caret taking tab widths into account
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: Zero-based column number
  ; ======================================================================
  Declare.i GetCaretColumn(*Sci.TSCI)

  ; ======================================================================
  ; NAME: ToggleFold
  ; DESC: Expands or collapses the foldable code block starting at the given line
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Line): Zero-based fold header line index
  ; ======================================================================
  Declare ToggleFold(*Sci.TSCI, Line)

  ; ======================================================================
  ; NAME: FoldAll
  ; DESC: Expands, contracts, or toggles all foldable code blocks in the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Action): Fold action (#SC_FOLDACTION_CONTRACT, #SC_FOLDACTION_EXPAND, #SC_FOLDACTION_TOGGLE)
  ; ======================================================================
  Declare FoldAll(*Sci.TSCI, Action = #SC_FOLDACTION_TOGGLE)

  ; ======================================================================
  ; NAME: ToggleBookmark
  ; DESC: Adds or removes a bookmark marker on the specified line
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(Line): Zero-based line index (-1 = current caret line)
  ; ======================================================================
  Declare ToggleBookmark(*Sci.TSCI, Line = -1)

  ; ======================================================================
  ; NAME: NextBookmark
  ; DESC: Jumps to the next bookmarked line in the document (wraps around to top)
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(FromLine): Zero-based start line (-1 = line after current caret line)
  ; RET.i: Zero-based line index of the found bookmark, or -1 if none exists
  ; ======================================================================
  Declare.i NextBookmark(*Sci.TSCI, FromLine = -1)
  
  ; ======================================================================
  ; NAME: PrevBookmark
  ; DESC: Jumps to the previous bookmarked line in the document (wraps around to bottom)
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(FromLine): Zero-based start line (-1 = line before current caret line)
  ; RET.i: Zero-based line index of the found bookmark, or -1 if none exists
  ; ======================================================================
  Declare.i PrevBookmark(*Sci.TSCI, FromLine = -1)
  
  ; ======================================================================
  ; NAME: ClearAllBookmarks
  ; DESC: Removes all bookmark markers from the active document
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; ======================================================================
  
  Declare ClearAllBookmarks(*Sci.TSCI)
  ; ======================================================================
  ; NAME: AutoComplete
  ; DESC: Displays Scintilla's auto-completion popup list matching the current word prefix
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(WordList$): Space-separated sorted list of completion candidates
  ; ======================================================================
  
  Declare AutoComplete(*Sci.TSCI, WordList$)
  
  Declare SetFontSize(*Sci.TSCI, Size.i)
  Declare SetFont(*Sci.TSCI, FontName$, Size.i)
  
  ; ======================================================================
  ; NAME: SetZoom
  ; DESC: Sets the zoom level (-10 to +20, 0 = default font size)
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(ZoomLevel.i): Zoom offset in points
  ; ======================================================================
  Declare SetZoom(*Sci.TSCI, ZoomLevel.i)

  ; ======================================================================
  ; NAME: GetZoom
  ; DESC: Returns the current zoom level
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; RET.i: Current zoom offset
  ; ======================================================================
  Declare.i GetZoom(*Sci.TSCI)

  ; ======================================================================
  ; NAME: ScintillaCallBack
  ; DESC: Central Scintilla event callback handling styling, folding, auto-indent, and brace matching
  ; VAR(Gadget): PureBasic ScintillaGadget ID
  ; VAR(*scinotify.SCNotification): Pointer to Scintilla notification event structure
  ; ======================================================================
  Declare ScintillaCallBack(Gadget, *scinotify.SCNotification)
  
  ; ======================================================================
  ; NAME: LoadLanguage
  ; DESC: Loads complete language definition (lexer rules, keywords, folding) from a YAML file
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(FileName$): Path to the .yaml language definition file
  ; RET.i: #True on success, #False on file/parse error
  ; ======================================================================
  Declare.i LoadLanguage(*Sci.TSCI, FileName$)

EndDeclareModule

Module SCI
  EnableExplicit

  ;- Internal Macros
;   Macro SendMsg(SciPtr, Msg, wParam = 0, lParam = 0)
;     ScintillaSendMessage(SciPtr\Gadget, Msg, wParam, lParam)
;   EndMacro
  ;- Expression-Safe Hardened Macro
;   Macro SendMsg(SciPtr, Msg, wParam = 0, lParam = 0)
;     (Bool(IsGadget(SciPtr\Gadget)) * ScintillaSendMessage(SciPtr\Gadget, Msg, wParam, lParam))
;   EndMacro
  
   ;- Safe Scintilla Message Dispatcher (100% IMA-safe)
  Procedure.i SafeSend(*Sci.TSCI, Msg, wParam = 0, lParam = 0)
    If *Sci And IsGadget(*Sci\Gadget)
      If *Sci\DirectFunc And *Sci\DirectPtr
        ProcedureReturn *Sci\DirectFunc(*Sci\DirectPtr, Msg, wParam, lParam)
      EndIf
      ProcedureReturn ScintillaSendMessage(*Sci\Gadget, Msg, wParam, lParam)
    EndIf
    ProcedureReturn 0
  EndProcedure

  Macro SendMsg(SciPtr, Msg, wParam = 0, lParam = 0)
    SafeSend(SciPtr, Msg, wParam, lParam)
  EndMacro

  ;- Internal Helpers
  Procedure UpdateLineNumberWidth(*Sci.TSCI, Force.i = #False)
    If *Sci = 0 : ProcedureReturn : EndIf

    If Not *Sci\Setup\LineNumbers
      SendMsg(*Sci, #SCI_SETMARGINWIDTHN, #MARGIN_LINENUMBERS, 0)
      ProcedureReturn
    EndIf

    Protected LineCount = SendMsg(*Sci, #SCI_GETLINECOUNT)
    If Not Force And *Sci\ActiveDoc And LineCount = *Sci\ActiveDoc\LastLineCount
      ProcedureReturn
    EndIf

    If *Sci\ActiveDoc
      *Sci\ActiveDoc\LastLineCount = LineCount
    EndIf

    Protected Sample$ = "_" + Str(LineCount) + "_"
    Protected *Buf = UTF8(Sample$)
    Protected Width = 32
    If *Buf
      Width = SendMsg(*Sci, #SCI_TEXTWIDTH, #STYLE_LINENUMBER, *Buf)
      FreeMemory(*Buf)
    EndIf

    If Width < 30 : Width = 30 : EndIf
    SendMsg(*Sci, #SCI_SETMARGINWIDTHN, #MARGIN_LINENUMBERS, Width)
  EndProcedure

  Procedure RebuildFoldMaps(*Sci.TSCI)
    If *Sci = 0 : ProcedureReturn : EndIf
    ClearMap(*Sci\FoldOpenMap())
    ClearMap(*Sci\FoldCloseMap())

    Protected Count, i, Word$
    If *Sci\Setup\Rules\FoldOpenWords$ <> ""
      Count = CountString(*Sci\Setup\Rules\FoldOpenWords$, " ") + 1
      For i = 1 To Count
        Word$ = Trim(StringField(*Sci\Setup\Rules\FoldOpenWords$, i, " "))
        If Word$ <> ""
          If Not *Sci\Setup\Rules\CaseSensitive : Word$ = LCase(Word$) : EndIf
          *Sci\FoldOpenMap(Word$) = 1
        EndIf
      Next
    EndIf

    If *Sci\Setup\Rules\FoldCloseWords$ <> ""
      Count = CountString(*Sci\Setup\Rules\FoldCloseWords$, " ") + 1
      For i = 1 To Count
        Word$ = Trim(StringField(*Sci\Setup\Rules\FoldCloseWords$, i, " "))
        If Word$ <> ""
          If Not *Sci\Setup\Rules\CaseSensitive : Word$ = LCase(Word$) : EndIf
          *Sci\FoldCloseMap(Word$) = 1
        EndIf
      Next
    EndIf
  EndProcedure

  Procedure.i IsWordChar(Char.a)
    If (Char >= 'a' And Char <= 'z') Or (Char >= 'A' And Char <= 'Z') Or
       (Char >= '0' And Char <= '9') Or Char = '_' Or Char > 127
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure

  Procedure.i IsDigitChar(Char.a)
    If Char >= '0' And Char <= '9'
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure

  Procedure.i IsHexChar(Char.a)
    If (Char >= '0' And Char <= '9') Or (Char >= 'a' And Char <= 'f') Or (Char >= 'A' And Char <= 'F')
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure

   ;- Container Lexer & Folder
  Procedure StyleRange(*Sci.TSCI, StartPos, EndPos)
    If *Sci = 0 Or Not *Sci\Setup\Rules\Enabled : ProcedureReturn : EndIf
    If Not IsGadget(*Sci\Gadget) Or *Sci\DirectFunc = 0 Or *Sci\DirectPtr = 0 : ProcedureReturn : EndIf

    Macro FastSend(Msg, wParam = 0, lParam = 0)
      *Sci\DirectFunc(*Sci\DirectPtr, Msg, wParam, lParam)
    EndMacro

    Protected StartLine = FastSend(#SCI_LINEFROMPOSITION, StartPos)
    Protected EndLine   = FastSend(#SCI_LINEFROMPOSITION, EndPos)
    Protected MaxLines  = FastSend(#SCI_GETLINECOUNT)
    If EndLine >= MaxLines : EndLine = MaxLines - 1 : EndIf

    Protected Line, LineStart, LineEnd, LineLen, NextLineStart
    Protected i, TokenStart, TokenLen, FoldDelta
    Protected *LinePtr.Ascii, *Cur.Ascii, *Scan.Ascii
    Protected Ch.a, QuoteChar.a, Word$, Lookup$, StyleID, RestText$
    Protected PrevFoldLevel, CurFoldLevel, NextFoldLevel, InBlockComment
    
    Protected CommentLen   = Len(*Sci\Setup\Rules\LineComment$)
    Protected Comment1.a   = Asc(*Sci\Setup\Rules\LineComment$)
    Protected BlockStart$  = *Sci\Setup\Rules\BlockCommentStart$
    Protected BlockEnd$    = *Sci\Setup\Rules\BlockCommentEnd$
    Protected BlockS1.a    = Asc(BlockStart$)
    Protected BlockE1.a    = Asc(BlockEnd$)
    Protected BlockSLen    = Len(BlockStart$)
    Protected BlockELen    = Len(BlockEnd$)
    Protected EscChar.a    = Asc(*Sci\Setup\Rules\StringEscapeChar$)
    Protected ConstPref.a  = Asc(*Sci\Setup\Rules\ConstantPrefix$)
    Protected HexPref.a    = Asc(*Sci\Setup\Rules\HexPrefix$)
    Protected BinPref.a    = Asc(*Sci\Setup\Rules\BinPrefix$)

    If StartLine > 0
      PrevFoldLevel  = FastSend(#SCI_GETFOLDLEVEL, StartLine - 1) & #SC_FOLDLEVELNUMBERMASK
      InBlockComment = FastSend(#SCI_GETLINESTATE, StartLine - 1)
    Else
      PrevFoldLevel  = #SC_FOLDLEVELBASE
      InBlockComment = 0
    EndIf

    For Line = StartLine To EndLine
      LineStart = FastSend(#SCI_POSITIONFROMLINE, Line)
      LineEnd   = FastSend(#SCI_GETLINEENDPOSITION, Line)
      LineLen   = LineEnd - LineStart
      FoldDelta = 0

      FastSend(#SCI_STARTSTYLING, LineStart, 0)

      If LineLen <= 0
        FastSend(#SCI_SETLINESTATE, Line, InBlockComment)
        FastSend(#SCI_SETFOLDLEVEL, Line, PrevFoldLevel | #SC_FOLDLEVELWHITEFLAG)
        Continue
      EndIf

      *LinePtr = FastSend(#SCI_GETRANGEPOINTER, LineStart, LineLen)
      If *LinePtr = 0 : Continue : EndIf

      i = 0
      While i < LineLen
        *Cur = *LinePtr + i
        Ch = *Cur\a

        ; 0. Active Multi-Line Block Comment
        If InBlockComment
          TokenStart = i
          While i < LineLen
            *Scan = *LinePtr + i
            If BlockELen > 0 And *Scan\a = BlockE1 And (i + BlockELen <= LineLen)
              If BlockELen = 1 Or PeekS(*Scan, BlockELen, #PB_UTF8) = BlockEnd$
                i + BlockELen
                InBlockComment = 0
                Break
              EndIf
            EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_COMMENT)

        ; 1. Whitespace
        ElseIf Ch = ' ' Or Ch = 9
          TokenStart = i
          While i < LineLen
            *Scan = *LinePtr + i
            If *Scan\a <> ' ' And *Scan\a <> 9 : Break : EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_DEFAULT)

        ; 2. Start of Multi-Line Block Comment (e.g. "/*")
        ElseIf BlockSLen > 0 And Ch = BlockS1 And (i + BlockSLen <= LineLen) And (BlockSLen = 1 Or PeekS(*Cur, BlockSLen, #PB_UTF8) = BlockStart$)
          TokenStart = i
          i + BlockSLen
          InBlockComment = 1
          While i < LineLen
            *Scan = *LinePtr + i
            If BlockELen > 0 And *Scan\a = BlockE1 And (i + BlockELen <= LineLen)
              If BlockELen = 1 Or PeekS(*Scan, BlockELen, #PB_UTF8) = BlockEnd$
                i + BlockELen
                InBlockComment = 0
                Break
              EndIf
            EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_COMMENT)

         ; 3. Line Comment (e.g. ";" or "//")
        ElseIf CommentLen > 0 And Ch = Comment1 And (i + CommentLen <= LineLen) And (CommentLen = 1 Or PeekS(*Cur, CommentLen, #PB_UTF8) = *Sci\Setup\Rules\LineComment$)
          If *Sci\Setup\Rules\FoldCommentOpen$ <> "" Or *Sci\Setup\Rules\FoldCommentClose$ <> ""
            Protected CheckLen = LineLen - i
            If CheckLen > 64 : CheckLen = 64 : EndIf
            RestText$ = Trim(PeekS(*Cur, CheckLen, #PB_UTF8))
            If *Sci\Setup\Rules\FoldCommentOpen$ <> "" And Left(RestText$, Len(*Sci\Setup\Rules\FoldCommentOpen$)) = *Sci\Setup\Rules\FoldCommentOpen$
              FoldDelta + 1
            ElseIf *Sci\Setup\Rules\FoldCommentClose$ <> "" And Left(RestText$, Len(*Sci\Setup\Rules\FoldCommentClose$)) = *Sci\Setup\Rules\FoldCommentClose$
              FoldDelta - 1
            EndIf
          EndIf
          FastSend(#SCI_SETSTYLING, LineLen - i, #LEXSTYLE_COMMENT)
          i = LineLen

        ; 4. Strings with optional escape char
        ElseIf FindString(*Sci\Setup\Rules\StringDelimiters$, Chr(Ch)) > 0
          QuoteChar = Ch
          TokenStart = i
          i + 1
          While i < LineLen
            *Scan = *LinePtr + i
            If EscChar > 0 And *Scan\a = EscChar And i + 1 < LineLen
              i + 2
              Continue
            EndIf
            If *Scan\a = QuoteChar
              i + 1
              Break
            EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_STRING)

        ; 5. Constants (#...)
        ElseIf ConstPref > 0 And Ch = ConstPref
          TokenStart = i
          i + 1
          While i < LineLen
            *Scan = *LinePtr + i
            If Not IsWordChar(*Scan\a) : Break : EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_CONSTANT)

        ; 6. Single-char Hex Prefix ($...)
        ElseIf HexPref > 0 And Ch = HexPref And Len(*Sci\Setup\Rules\HexPrefix$) = 1
          TokenStart = i
          i + 1
          While i < LineLen
            *Scan = *LinePtr + i
            If Not IsHexChar(*Scan\a) : Break : EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_NUMBER)

        ; 7. Single-char Binary Prefix (%...)
        ElseIf BinPref > 0 And Ch = BinPref And Len(*Sci\Setup\Rules\BinPrefix$) = 1 And i + 1 < LineLen
          *Scan = *LinePtr + i + 1
          If *Scan\a = '0' Or *Scan\a = '1'
            TokenStart = i
            i + 1
            While i < LineLen
              *Scan = *LinePtr + i
              If *Scan\a <> '0' And *Scan\a <> '1' : Break : EndIf
              i + 1
            Wend
            FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_NUMBER)
          Else
            FastSend(#SCI_SETSTYLING, 1, #LEXSTYLE_OPERATOR)
            i + 1
          EndIf

        ; 8. Standard Numbers (0-9, 0xFF, 0b1010, Floats)
        ElseIf IsDigitChar(Ch)
          TokenStart = i
          While i < LineLen
            *Scan = *LinePtr + i
            If Not (IsHexChar(*Scan\a) Or *Scan\a = '.' Or *Scan\a = 'x' Or *Scan\a = 'X' Or *Scan\a = 'b' Or *Scan\a = 'B') : Break : EndIf
            i + 1
          Wend
          FastSend(#SCI_SETSTYLING, i - TokenStart, #LEXSTYLE_NUMBER)

        ; 9. Words (Keywords & Identifiers)
        ElseIf IsWordChar(Ch)
          TokenStart = i
          While i < LineLen
            *Scan = *LinePtr + i
            If Not IsWordChar(*Scan\a) : Break : EndIf
            i + 1
          Wend
          TokenLen = i - TokenStart
          Word$ = PeekS(*LinePtr + TokenStart, TokenLen, #PB_UTF8)
          If *Sci\Setup\Rules\CaseSensitive
            Lookup$ = Word$
          Else
            Lookup$ = LCase(Word$)
          EndIf

          StyleID = *Sci\KeywordMap(Lookup$)
          If StyleID > 0
            FastSend(#SCI_SETSTYLING, TokenLen, StyleID)
          Else
            FastSend(#SCI_SETSTYLING, TokenLen, #LEXSTYLE_IDENTIFIER)
          EndIf

          If *Sci\FoldOpenMap(Lookup$)
            FoldDelta + 1
          ElseIf *Sci\FoldCloseMap(Lookup$)
            FoldDelta - 1
          EndIf

        ; 10. Operators & Punctuation
        Else
          If Ch = '{' And *Sci\FoldOpenMap("{") : FoldDelta + 1 : EndIf
          If Ch = '}' And *Sci\FoldCloseMap("}") : FoldDelta - 1 : EndIf
          FastSend(#SCI_SETSTYLING, 1, #LEXSTYLE_OPERATOR)
          i + 1
        EndIf
      Wend

      NextLineStart = FastSend(#SCI_POSITIONFROMLINE, Line + 1)
      If NextLineStart > LineEnd
        FastSend(#SCI_SETSTYLING, NextLineStart - LineEnd, #LEXSTYLE_DEFAULT)
      EndIf

      FastSend(#SCI_SETLINESTATE, Line, InBlockComment)

      CurFoldLevel = PrevFoldLevel
      NextFoldLevel = PrevFoldLevel + FoldDelta
      If NextFoldLevel < #SC_FOLDLEVELBASE : NextFoldLevel = #SC_FOLDLEVELBASE : EndIf

      If FoldDelta > 0
        FastSend(#SCI_SETFOLDLEVEL, Line, CurFoldLevel | #SC_FOLDLEVELHEADERFLAG)
      Else
        FastSend(#SCI_SETFOLDLEVEL, Line, CurFoldLevel)
      EndIf
      PrevFoldLevel = NextFoldLevel
    Next
    
    UndefineMacro FastSend
  EndProcedure

  Procedure HandleBraceMatch(*Sci.TSCI)
    If *Sci = 0 Or Not *Sci\Setup\BraceMatching : ProcedureReturn : EndIf

    Protected Pos = SendMsg(*Sci, #SCI_GETCURRENTPOS)
    Protected CharBefore = 0, CharAfter = 0, BracePos = -1

    If Pos > 0 : CharBefore = SendMsg(*Sci, #SCI_GETCHARAT, Pos - 1) : EndIf
    CharAfter = SendMsg(*Sci, #SCI_GETCHARAT, Pos)

    If CharBefore = '(' Or CharBefore = ')' Or CharBefore = '[' Or CharBefore = ']' Or CharBefore = '{' Or CharBefore = '}'
      BracePos = Pos - 1
    ElseIf CharAfter = '(' Or CharAfter = ')' Or CharAfter = '[' Or CharAfter = ']' Or CharAfter = '{' Or CharAfter = '}'
      BracePos = Pos
    EndIf

    If BracePos >= 0
      Protected MatchPos = SendMsg(*Sci, #SCI_BRACEMATCH, BracePos, 0)
      If MatchPos >= 0
        SendMsg(*Sci, #SCI_BRACEHIGHLIGHT, BracePos, MatchPos)
      Else
        SendMsg(*Sci, #SCI_BRACEBADLIGHT, BracePos, 0)
      EndIf
    Else
      SendMsg(*Sci, #SCI_BRACEHIGHLIGHT, -1, -1)
    EndIf
  EndProcedure

  Procedure HandleAutoIndent(*Sci.TSCI, CharAdded)
    If *Sci = 0 Or Not *Sci\Setup\AutoIndent : ProcedureReturn : EndIf
    If CharAdded <> 10 And CharAdded <> 13 : ProcedureReturn : EndIf

    Protected CurPos  = SendMsg(*Sci, #SCI_GETCURRENTPOS)
    Protected CurLine = SendMsg(*Sci, #SCI_LINEFROMPOSITION, CurPos)
    If CurLine > 0
      Protected PrevIndent = SendMsg(*Sci, #SCI_GETLINEINDENTATION, CurLine - 1)
      If PrevIndent > 0
        SendMsg(*Sci, #SCI_SETLINEINDENTATION, CurLine, PrevIndent)
        Protected IndentPos = SendMsg(*Sci, #SCI_GETLINEINDENTPOSITION, CurLine)
        SendMsg(*Sci, #SCI_SETCURRENTPOS, IndentPos)
        SendMsg(*Sci, #SCI_SETANCHOR, IndentPos)
      EndIf
    EndIf
  EndProcedure
  
    ;- Public Presets & Themes
  Procedure GetDefaultPureBasicSetup(*Setup.TSciSetup)
    If *Setup = 0 : ProcedureReturn : EndIf
    *Setup\FontName           = "Consolas"
    *Setup\FontSize           = 12
    *Setup\TabWidth           = 2
    *Setup\UseTabs            = #False
    *Setup\LineNumbers        = #True
    *Setup\SymbolMargin       = #True
    *Setup\FoldingMargin      = #True
    *Setup\FoldingMarginWidth = 18
    *Setup\CaretLineVisible   = #True
    *Setup\AutoIndent         = #True
    *Setup\BraceMatching      = #True
    *Setup\WordWrap           = #SC_WRAP_NONE

    With *Setup\Rules
      \Enabled           = #True
      \CaseSensitive     = #False
      \LineComment$      = ";"
      \BlockCommentStart$= ""
      \BlockCommentEnd$  = ""
      \StringDelimiters$ = ~"\"'"
      \StringEscapeChar$ = ""
      \ConstantPrefix$   = "#"
      \HexPrefix$        = "$"
      \BinPrefix$        = "%"
      \FoldOpenWords$    = "Procedure ProcedureC ProcedureDLL ProcedureCDLL Macro Structure Interface Enumeration DeclareModule Module If Select For ForEach While Repeat With"
      \FoldCloseWords$   = "EndProcedure EndMacro EndStructure EndInterface EndEnumeration EndDeclareModule EndModule EndIf EndSelect Next Wend Until Forever EndWith"
      \FoldCommentOpen$  = ";{"
      \FoldCommentClose$ = ";}"
    EndWith
  EndProcedure

  Procedure GetDarkTheme(*Colors.TSciColorSetup)
    If *Colors = 0 : ProcedureReturn : EndIf
    With *Colors
      \BackColor        = RGB(30, 30, 30)
      \ForeColor        = RGB(220, 220, 220)
      \CaretColor       = RGB(255, 255, 255)
      \CaretLineBack    = RGB(42, 45, 50)
      \SelectionBack    = RGB(38, 79, 120)
      \SelectionFore    = RGB(255, 255, 255)
      \BraceLightFore   = RGB(255, 215, 0)
      \BraceLightBack   = RGB(65, 65, 65)
      \BraceBadFore     = RGB(255, 80, 80)

      \LineNumberBack   = RGB(37, 37, 38)
      \LineNumberFore   = RGB(133, 133, 133)
      \FoldMarginBack   = RGB(37, 37, 38)
      \FoldMarginHiBack = RGB(37, 37, 38)
      \FoldMarkerFore   = RGB(30, 30, 30)
      \FoldMarkerBack   = RGB(160, 160, 160)
      \BookmarkFore     = RGB(255, 255, 255)
      \BookmarkBack     = RGB(0, 122, 204)

      \Comment          = RGB(106, 153, 85)
      \Number           = RGB(181, 206, 168)
      \Keyword0         = RGB(86, 156, 214)
      \Keyword1         = RGB(197, 134, 192)
      \Keyword2         = RGB(220, 220, 170)
      \Keyword3         = RGB(78, 201, 176)
      \String           = RGB(206, 145, 120)
      \Operator         = RGB(212, 212, 212)
      \Identifier       = RGB(156, 220, 254)
      \Constant         = RGB(180, 140, 255)
    EndWith
  EndProcedure

  Procedure GetLightTheme(*Colors.TSciColorSetup)
    If *Colors = 0 : ProcedureReturn : EndIf
    With *Colors
      \BackColor        = RGB(255, 255, 255)
      \ForeColor        = RGB(30, 30, 30)
      \CaretColor       = RGB(0, 0, 0)
      \CaretLineBack    = RGB(240, 244, 248)
      \SelectionBack    = RGB(173, 214, 255)
      \SelectionFore    = RGB(0, 0, 0)
      \BraceLightFore   = RGB(0, 100, 0)
      \BraceLightBack   = RGB(210, 240, 210)
      \BraceBadFore     = RGB(220, 0, 0)

      \LineNumberBack   = RGB(243, 243, 243)
      \LineNumberFore   = RGB(110, 110, 110)
      \FoldMarginBack   = RGB(243, 243, 243)
      \FoldMarginHiBack = RGB(243, 243, 243)
      \FoldMarkerFore   = RGB(255, 255, 255)
      \FoldMarkerBack   = RGB(110, 110, 110)
      \BookmarkFore     = RGB(255, 255, 255)
      \BookmarkBack     = RGB(0, 102, 204)

      \Comment          = RGB(0, 128, 0)
      \Number           = RGB(9, 134, 88)
      \Keyword0         = RGB(0, 0, 255)
      \Keyword1         = RGB(175, 0, 219)
      \Keyword2         = RGB(121, 94, 38)
      \Keyword3         = RGB(38, 127, 153)
      \String           = RGB(163, 21, 21)
      \Operator         = RGB(50, 50, 50)
      \Identifier       = RGB(0, 16, 128)
      \Constant         = RGB(128, 0, 128)
    EndWith
  EndProcedure

  Procedure.i ApplySetup(*Sci.TSCI, *Setup.TSciSetup)
    If *Sci = 0 : ProcedureReturn #False : EndIf
    If *Setup
      CopyStructure(*Setup, *Sci\Setup, TSciSetup)
    Else
      GetDefaultPureBasicSetup(*Sci\Setup)
    EndIf

    RebuildFoldMaps(*Sci)

    SendMsg(*Sci, #SCI_SETCODEPAGE, #SC_CP_UTF8)
    SendMsg(*Sci, #SCI_SETILEXER, 0, 0)
    SendMsg(*Sci, #SCI_SETWRAPMODE, *Sci\Setup\WordWrap)

    ; Tab & Indentation
    SendMsg(*Sci, #SCI_SETTABWIDTH, *Sci\Setup\TabWidth)
    SendMsg(*Sci, #SCI_SETUSETABS, *Sci\Setup\UseTabs)
    SendMsg(*Sci, #SCI_SETINDENT, *Sci\Setup\TabWidth)
    SendMsg(*Sci, #SCI_SETTABINDENTS, #True)
    SendMsg(*Sci, #SCI_SETBACKSPACEUNINDENTS, #True)
    SendMsg(*Sci, #SCI_SETINDENTATIONGUIDES, #SC_IV_LOOKBOTH)

    ; Caret Line
    SendMsg(*Sci, #SCI_SETCARETLINEVISIBLE, *Sci\Setup\CaretLineVisible)

    ; Margin 0: Line Numbers
    SendMsg(*Sci, #SCI_SETMARGINTYPEN, #MARGIN_LINENUMBERS, #SC_MARGIN_NUMBER)
    If *Sci\ActiveDoc : *Sci\ActiveDoc\LastLineCount = -1 : EndIf
    UpdateLineNumberWidth(*Sci)

    ; Margin 1: Symbols / Bookmarks
    SendMsg(*Sci, #SCI_SETMARGINTYPEN, #MARGIN_SYMBOLS, #SC_MARGIN_SYMBOL)
    SendMsg(*Sci, #SCI_SETMARGINMASKN, #MARGIN_SYMBOLS, ~#SC_MASK_FOLDERS)
    SendMsg(*Sci, #SCI_SETMARGINSENSITIVEN, #MARGIN_SYMBOLS, #True)
    If *Sci\Setup\SymbolMargin
      SendMsg(*Sci, #SCI_SETMARGINWIDTHN, #MARGIN_SYMBOLS, 16)
    Else
      SendMsg(*Sci, #SCI_SETMARGINWIDTHN, #MARGIN_SYMBOLS, 0)
    EndIf

    ; Margin 2: Folding
    SendMsg(*Sci, #SCI_SETMARGINTYPEN, #MARGIN_FOLDING, #SC_MARGIN_SYMBOL)
    SendMsg(*Sci, #SCI_SETMARGINMASKN, #MARGIN_FOLDING, #SC_MASK_FOLDERS)
    SendMsg(*Sci, #SCI_SETMARGINSENSITIVEN, #MARGIN_FOLDING, #True)
    If *Sci\Setup\FoldingMargin
      SendMsg(*Sci, #SCI_SETMARGINWIDTHN, #MARGIN_FOLDING, *Sci\Setup\FoldingMarginWidth)
    Else
      SendMsg(*Sci, #SCI_SETMARGINWIDTHN, #MARGIN_FOLDING, 0)
    EndIf

    ; Folder & Bookmark Markers
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDER,        #SC_MARK_BOXPLUS)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDEROPEN,    #SC_MARK_BOXMINUS)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDERSUB,     #SC_MARK_VLINE)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDERTAIL,    #SC_MARK_LCORNER)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDEREND,     #SC_MARK_BOXPLUSCONNECTED)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDEROPENMID, #SC_MARK_BOXMINUSCONNECTED)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #SC_MARKNUM_FOLDERMIDTAIL, #SC_MARK_TCORNER)
    SendMsg(*Sci, #SCI_SETFOLDFLAGS, #SC_FOLDFLAG_LINEAFTER_CONTRACTED)
    SendMsg(*Sci, #SCI_MARKERDEFINE, #MARKER_BOOKMARK,          #SC_MARK_ROUNDRECT)

    ProcedureReturn SetColorSetup(*Sci, *Sci\Colors)
  EndProcedure
  
  Procedure.i SetColorSetup(*Sci.TSCI, *Colors.TSciColorSetup)
    If *Sci = 0 : ProcedureReturn #False : EndIf
    If *Colors
      CopyStructure(*Colors, *Sci\Colors, TSciColorSetup)
    Else
      GetDarkTheme(*Sci\Colors)
    EndIf

    Protected FontName$ = *Sci\Setup\FontName
    If FontName$ = "" : FontName$ = "Consolas" : EndIf
    CompilerIf #PB_Compiler_OS = #PB_OS_Linux
      FontName$ = "!" + FontName$
    CompilerEndIf

    Protected *FontBuf = UTF8(FontName$)
    If *FontBuf
      SendMsg(*Sci, #SCI_STYLESETFONT, #STYLE_DEFAULT, *FontBuf)
      FreeMemory(*FontBuf)
    EndIf

    SendMsg(*Sci, #SCI_STYLESETSIZE, #STYLE_DEFAULT, *Sci\Setup\FontSize)
    SendMsg(*Sci, #SCI_STYLESETFORE, #STYLE_DEFAULT, *Sci\Colors\ForeColor)
    SendMsg(*Sci, #SCI_STYLESETBACK, #STYLE_DEFAULT, *Sci\Colors\BackColor)
    SendMsg(*Sci, #SCI_STYLECLEARALL)

    ; Caret & Selection
    SendMsg(*Sci, #SCI_SETCARETFORE, *Sci\Colors\CaretColor)
    SendMsg(*Sci, #SCI_SETCARETLINEBACK, *Sci\Colors\CaretLineBack)
    SendMsg(*Sci, #SCI_SETSELBACK, #True, *Sci\Colors\SelectionBack)
    SendMsg(*Sci, #SCI_SETSELFORE, #True, *Sci\Colors\SelectionFore)

    ; Braces
    SendMsg(*Sci, #SCI_STYLESETFORE, #STYLE_BRACELIGHT, *Sci\Colors\BraceLightFore)
    SendMsg(*Sci, #SCI_STYLESETBACK, #STYLE_BRACELIGHT, *Sci\Colors\BraceLightBack)
    SendMsg(*Sci, #SCI_STYLESETBOLD, #STYLE_BRACELIGHT, #True)
    SendMsg(*Sci, #SCI_STYLESETFORE, #STYLE_BRACEBAD,   *Sci\Colors\BraceBadFore)
    SendMsg(*Sci, #SCI_STYLESETBOLD, #STYLE_BRACEBAD,   #True)

    ; Margins & Markers
    SendMsg(*Sci, #SCI_STYLESETBACK, #STYLE_LINENUMBER, *Sci\Colors\LineNumberBack)
    SendMsg(*Sci, #SCI_STYLESETFORE, #STYLE_LINENUMBER, *Sci\Colors\LineNumberFore)
    SendMsg(*Sci, #SCI_SETFOLDMARGINCOLOUR,   #True, *Sci\Colors\FoldMarginBack)
    SendMsg(*Sci, #SCI_SETFOLDMARGINHICOLOUR, #True, *Sci\Colors\FoldMarginHiBack)
    SendMsg(*Sci, #SCI_MARKERSETFORE, #MARKER_BOOKMARK, *Sci\Colors\BookmarkFore)
    SendMsg(*Sci, #SCI_MARKERSETBACK, #MARKER_BOOKMARK, *Sci\Colors\BookmarkBack)

    Protected m
    For m = #SC_MARKNUM_FOLDEREND To #SC_MARKNUM_FOLDEROPEN
      SendMsg(*Sci, #SCI_MARKERSETFORE, m, *Sci\Colors\FoldMarkerFore)
      SendMsg(*Sci, #SCI_MARKERSETBACK, m, *Sci\Colors\FoldMarkerBack)
    Next

    ; Lexer Styles
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_DEFAULT,    *Sci\Colors\ForeColor)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_COMMENT,    *Sci\Colors\Comment)
    SendMsg(*Sci, #SCI_STYLESETITALIC, #LEXSTYLE_COMMENT,  #True)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_NUMBER,     *Sci\Colors\Number)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_KEYWORD0,   *Sci\Colors\Keyword0)
    SendMsg(*Sci, #SCI_STYLESETBOLD, #LEXSTYLE_KEYWORD0,   #True)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_KEYWORD1,   *Sci\Colors\Keyword1)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_KEYWORD2,   *Sci\Colors\Keyword2)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_KEYWORD3,   *Sci\Colors\Keyword3)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_STRING,     *Sci\Colors\String)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_OPERATOR,   *Sci\Colors\Operator)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_IDENTIFIER, *Sci\Colors\Identifier)
    SendMsg(*Sci, #SCI_STYLESETFORE, #LEXSTYLE_CONSTANT,   *Sci\Colors\Constant)

    ReLexDocument(*Sci)
    ProcedureReturn #True
  EndProcedure

  ;- Lifecycle
  Procedure.i Attach(Gadget, *Setup.TSciSetup = 0, *HostCallback.ProtoHostNotify = 0)
    If Not IsGadget(Gadget) : ProcedureReturn 0 : EndIf

    Protected *Sci.TSCI = AllocateStructure(TSCI)
    If *Sci = 0 : ProcedureReturn 0 : EndIf

    *Sci\Gadget       = Gadget
    *Sci\DirectFunc = ScintillaSendMessage(Gadget, #SCI_GETDIRECTFUNCTION, 0, 0)
    *Sci\DirectPtr  = ScintillaSendMessage(Gadget, #SCI_GETDIRECTPOINTER, 0, 0)

    *Sci\HostCallback = *HostCallback
    SetGadgetData(Gadget, *Sci)

    Protected *Doc.TSciDocument = AllocateStructure(TSciDocument)
    If *Doc = 0
      FreeStructure(*Sci)
      ProcedureReturn 0
    EndIf

    *Doc\DocPointer = SendMsg(*Sci, #SCI_GETDOCPOINTER)
    SendMsg(*Sci, #SCI_ADDREFDOCUMENT, 0, *Doc\DocPointer)
    *Doc\Encoding      = #PB_UTF8
    *Doc\NewLineType   = #SC_EOL_CRLF
    *Doc\LastLineCount = -1
    *Sci\ActiveDoc     = *Doc

    GetDarkTheme(*Sci\Colors)
    ApplySetup(*Sci, *Setup)

    ProcedureReturn *Sci
  EndProcedure

  Procedure.i Create(x, y, Width, Height, *Setup.TSciSetup = 0, *HostCallback.ProtoHostNotify = 0)
    Protected Gadget = ScintillaGadget(#PB_Any, x, y, Width, Height, @ScintillaCallBack())
    If Gadget
      ProcedureReturn Attach(Gadget, *Setup, *HostCallback)
    EndIf
    ProcedureReturn 0
  EndProcedure

  Procedure Free(*Sci.TSCI)
    If *Sci
      If *Sci\ActiveDoc
        SendMsg(*Sci, #SCI_RELEASEDOCUMENT, 0, *Sci\ActiveDoc\DocPointer)
        FreeStructure(*Sci\ActiveDoc)
        *Sci\ActiveDoc = 0
      EndIf
      If IsGadget(*Sci\Gadget)
        SetGadgetData(*Sci\Gadget, 0)
      EndIf
      FreeStructure(*Sci)
    EndIf
  EndProcedure

  ;- Multi-Document Management
  Procedure.i NewDocument(*Sci.TSCI, SwitchTo = #True)
    If *Sci = 0 : ProcedureReturn 0 : EndIf
    Protected *Doc.TSciDocument = AllocateStructure(TSciDocument)
    If *Doc
      *Doc\DocPointer = SendMsg(*Sci, #SCI_CREATEDOCUMENT, 0, 0)
      If *Doc\DocPointer = 0
        FreeStructure(*Doc)
        ProcedureReturn 0
      EndIf
      *Doc\Encoding      = #PB_UTF8
      *Doc\NewLineType   = #SC_EOL_CRLF
      *Doc\LastLineCount = -1
      If SwitchTo
        SwitchDocument(*Sci, *Doc)
      EndIf
    EndIf
    ProcedureReturn *Doc
  EndProcedure

  Procedure.i SwitchDocument(*Sci.TSCI, *Doc.TSciDocument)
    If *Sci = 0 Or *Doc = 0 Or *Doc\DocPointer = 0 : ProcedureReturn #False : EndIf
    If *Sci\ActiveDoc = *Doc : ProcedureReturn #True : EndIf

    *Sci\ActiveDoc = *Doc
    SendMsg(*Sci, #SCI_SETDOCPOINTER, 0, *Doc\DocPointer)
    SendMsg(*Sci, #SCI_SETCODEPAGE, #SC_CP_UTF8)
    *Doc\LastLineCount = -1
    UpdateLineNumberWidth(*Sci)
    ProcedureReturn #True
  EndProcedure
  
   ;- Hardened FreeDocument (Prevents dangling DocPointer in Scintilla view)
  Procedure FreeDocument(*Sci.TSCI, *Doc.TSciDocument)
    If *Sci = 0 Or *Doc = 0 : ProcedureReturn : EndIf
    If *Sci\ActiveDoc = *Doc
      *Sci\ActiveDoc = 0
      ; Assign a fresh internal empty document before releasing the old pointer
      SendMsg(*Sci, #SCI_SETDOCPOINTER, 0, 0)
    EndIf
    If *Doc\DocPointer
      SendMsg(*Sci, #SCI_RELEASEDOCUMENT, 0, *Doc\DocPointer)
      *Doc\DocPointer = 0
    EndIf
    FreeStructure(*Doc)
  EndProcedure

  ;- Keyword Management
  Procedure.i SetKeywords(*Sci.TSCI, KeywordSet, Keywords$)
    If *Sci = 0 Or KeywordSet < 0 Or KeywordSet > 3 : ProcedureReturn #False : EndIf
    Protected StyleID = #LEXSTYLE_KEYWORD0 + KeywordSet
    Protected Count   = CountString(Keywords$, " ") + 1
    Protected i, Word$

    For i = 1 To Count
      Word$ = Trim(StringField(Keywords$, i, " "))
      If Word$ <> ""
        If Not *Sci\Setup\Rules\CaseSensitive
          Word$ = LCase(Word$)
        EndIf
        *Sci\KeywordMap(Word$) = StyleID
      EndIf
    Next
    ProcedureReturn #True
  EndProcedure

  Procedure ClearKeywords(*Sci.TSCI)
    If *Sci : ClearMap(*Sci\KeywordMap()) : EndIf
  EndProcedure

  Procedure ReLexDocument(*Sci.TSCI)
    If *Sci = 0 : ProcedureReturn : EndIf
    Protected Length = SendMsg(*Sci, #SCI_GETLENGTH)
    If Length > 0
      StyleRange(*Sci, 0, Length)
    EndIf
  EndProcedure
  
    ;- File & Text I/O
  Procedure.i LoadFile(*Sci.TSCI, FileName$)
    If *Sci = 0 Or FileName$ = "" : ProcedureReturn #False : EndIf

    Protected File = ReadFile(#PB_Any, FileName$)
    If File = 0 : ProcedureReturn #False : EndIf

    Protected Format = ReadStringFormat(File)
    Protected Length = Lof(File) - Loc(File)
    Protected Result = #False
    Protected *Buffer, *UTF8Buffer, Text$

    *Buffer = AllocateMemory(Length + 4)
    If *Buffer
      If Length > 0
        ReadData(File, *Buffer, Length)
      EndIf

      Select Format
        Case #PB_Ascii
          Text$ = PeekS(*Buffer, Length, #PB_Ascii)
          *UTF8Buffer = UTF8(Text$)
        Case #PB_Unicode
          Text$ = PeekS(*Buffer, Length / 2, #PB_Unicode)
          *UTF8Buffer = UTF8(Text$)
        Default
          Format = #PB_UTF8
          *UTF8Buffer = *Buffer
      EndSelect

      If *UTF8Buffer
        SendMsg(*Sci, #SCI_SETTEXT, 0, *UTF8Buffer)
        SendMsg(*Sci, #SCI_SETSAVEPOINT)
        SendMsg(*Sci, #SCI_EMPTYUNDOBUFFER)

        If *Sci\ActiveDoc
          *Sci\ActiveDoc\FileName$     = FileName$
          *Sci\ActiveDoc\Encoding      = Format
          *Sci\ActiveDoc\LastLineCount = -1
        EndIf

        UpdateLineNumberWidth(*Sci)
        ReLexDocument(*Sci)
        Result = #True

        If *UTF8Buffer <> *Buffer
          FreeMemory(*UTF8Buffer)
        EndIf
      EndIf
      FreeMemory(*Buffer)
    EndIf

    CloseFile(File)
    ProcedureReturn Result
  EndProcedure

  Procedure.i SaveFile(*Sci.TSCI, FileName$ = "")
    If *Sci = 0 : ProcedureReturn #False : EndIf
    If FileName$ = "" And *Sci\ActiveDoc
      FileName$ = *Sci\ActiveDoc\FileName$
    EndIf
    If FileName$ = "" : ProcedureReturn #False : EndIf

    Protected File = CreateFile(#PB_Any, FileName$)
    If File = 0 : ProcedureReturn #False : EndIf

    Protected Length = SendMsg(*Sci, #SCI_GETLENGTH)
    Protected Result = #False
    Protected *Buffer = AllocateMemory(Length + 2)

    If *Buffer
      SendMsg(*Sci, #SCI_GETTEXT, Length + 1, *Buffer)
      If WriteData(File, *Buffer, Length) = Length
        SendMsg(*Sci, #SCI_SETSAVEPOINT)
        If *Sci\ActiveDoc
          *Sci\ActiveDoc\FileName$ = FileName$
        EndIf
        Result = #True
      EndIf
      FreeMemory(*Buffer)
    EndIf

    CloseFile(File)
    ProcedureReturn Result
  EndProcedure

  Procedure.i IsModified(*Sci.TSCI)
    If *Sci = 0 : ProcedureReturn #False : EndIf
    ProcedureReturn Bool(SendMsg(*Sci, #SCI_GETMODIFY) <> 0)
  EndProcedure

  Procedure SetSavePoint(*Sci.TSCI)
    If *Sci : SendMsg(*Sci, #SCI_SETSAVEPOINT) : EndIf
  EndProcedure

  Procedure.i SetText(*Sci.TSCI, Text$)
    If *Sci = 0 : ProcedureReturn #False : EndIf
    Protected *Buf = UTF8(Text$)
    If *Buf = 0 : ProcedureReturn #False : EndIf

    SendMsg(*Sci, #SCI_SETTEXT, 0, *Buf)
    FreeMemory(*Buf)
    UpdateLineNumberWidth(*Sci)
    ReLexDocument(*Sci)
    ProcedureReturn #True
  EndProcedure

  Procedure.s GetText(*Sci.TSCI)
    If *Sci = 0 : ProcedureReturn "" : EndIf
    Protected Length = SendMsg(*Sci, #SCI_GETLENGTH)
    Protected Text$
    If Length > 0
      Protected *Buffer = AllocateMemory(Length + 2)
      If *Buffer
        SendMsg(*Sci, #SCI_GETTEXT, Length + 1, *Buffer)
        Text$ = PeekS(*Buffer, Length, #PB_UTF8)
        FreeMemory(*Buffer)
      EndIf
    EndIf
    ProcedureReturn Text$
  EndProcedure

  Procedure.s GetSelectedText(*Sci.TSCI)
    If *Sci = 0 : ProcedureReturn "" : EndIf
    Protected Length = SendMsg(*Sci, #SCI_GETSELTEXT, 0, 0)
    Protected Text$
    If Length > 0
      Protected *Buffer = AllocateMemory(Length + 2)
      If *Buffer
        SendMsg(*Sci, #SCI_GETSELTEXT, 0, *Buffer)
        Text$ = PeekS(*Buffer, -1, #PB_UTF8)
        FreeMemory(*Buffer)
      EndIf
    EndIf
    ProcedureReturn Text$
  EndProcedure

  Procedure.i InsertText(*Sci.TSCI, Text$)
    If *Sci = 0 Or Text$ = "" : ProcedureReturn #False : EndIf
    Protected *Buf = UTF8(Text$)
    If *Buf = 0 : ProcedureReturn #False : EndIf

    SendMsg(*Sci, #SCI_REPLACESEL, 0, *Buf)
    FreeMemory(*Buf)
    ProcedureReturn #True
  EndProcedure

  ;- Editing, Clipboard & Zoom
  Procedure Undo(*Sci.TSCI)          : If *Sci : SendMsg(*Sci, #SCI_UNDO)          : EndIf : EndProcedure
  Procedure Redo(*Sci.TSCI)          : If *Sci : SendMsg(*Sci, #SCI_REDO)          : EndIf : EndProcedure
  Procedure Cut(*Sci.TSCI)           : If *Sci : SendMsg(*Sci, #SCI_CUT)           : EndIf : EndProcedure
  Procedure Copy(*Sci.TSCI)          : If *Sci : SendMsg(*Sci, #SCI_COPY)          : EndIf : EndProcedure
  Procedure Paste(*Sci.TSCI)         : If *Sci : SendMsg(*Sci, #SCI_PASTE)         : EndIf : EndProcedure
  Procedure SelectAll(*Sci.TSCI)     : If *Sci : SendMsg(*Sci, #SCI_SELECTALL)     : EndIf : EndProcedure
  Procedure DuplicateLine(*Sci.TSCI) : If *Sci : SendMsg(*Sci, #SCI_LINEDUPLICATE) : EndIf : EndProcedure
  Procedure DeleteLine(*Sci.TSCI)    : If *Sci : SendMsg(*Sci, #SCI_LINEDELETE)    : EndIf : EndProcedure

  Procedure SetZoom(*Sci.TSCI, ZoomLevel)
    If *Sci
      SendMsg(*Sci, #SCI_SETZOOM, ZoomLevel)
      If *Sci\ActiveDoc : *Sci\ActiveDoc\LastLineCount = -1 : EndIf
      UpdateLineNumberWidth(*Sci)
    EndIf
  EndProcedure

  Procedure.i GetZoom(*Sci.TSCI)
    If *Sci : ProcedureReturn SendMsg(*Sci, #SCI_GETZOOM) : EndIf
    ProcedureReturn 0
  EndProcedure
  
    ;- Search & Replace
  Procedure.i FindText(*Sci.TSCI, Text$, Flags = 0, WrapAround = #True)
    If *Sci = 0 Or Text$ = "" : ProcedureReturn -1 : EndIf

    Protected CurrentPos = SendMsg(*Sci, #SCI_GETSELECTIONEND)
    Protected TextLength = SendMsg(*Sci, #SCI_GETLENGTH)
    Protected ByteLen    = StringByteLength(Text$, #PB_UTF8)
    Protected *Buf       = UTF8(Text$)
    Protected Result     = -1

    If *Buf
      SendMsg(*Sci, #SCI_SETSEARCHFLAGS, Flags)
      SendMsg(*Sci, #SCI_SETTARGETSTART, CurrentPos)
      SendMsg(*Sci, #SCI_SETTARGETEND, TextLength)
      Result = SendMsg(*Sci, #SCI_SEARCHINTARGET, ByteLen, *Buf)

      If Result = -1 And WrapAround And CurrentPos > 0
        SendMsg(*Sci, #SCI_SETTARGETSTART, 0)
        SendMsg(*Sci, #SCI_SETTARGETEND, CurrentPos)
        Result = SendMsg(*Sci, #SCI_SEARCHINTARGET, ByteLen, *Buf)
      EndIf

      If Result <> -1
        SendMsg(*Sci, #SCI_SETSEL, Result, Result + ByteLen)
        SendMsg(*Sci, #SCI_SCROLLCARET)
      EndIf
      FreeMemory(*Buf)
    EndIf
    ProcedureReturn Result
  EndProcedure

  Procedure.i ReplaceText(*Sci.TSCI, Search$, Replace$, Flags = 0)
    If *Sci = 0 Or Search$ = "" : ProcedureReturn -1 : EndIf
    Protected Result = FindText(*Sci, Search$, Flags, #True)
    If Result <> -1
      Protected *Buf = UTF8(Replace$)
      If *Buf
        SendMsg(*Sci, #SCI_REPLACETARGET, -1, *Buf)
        FreeMemory(*Buf)
      EndIf
    EndIf
    ProcedureReturn Result
  EndProcedure

  Procedure.i ReplaceAll(*Sci.TSCI, Search$, Replace$, Flags = 0)
    If *Sci = 0 Or Search$ = "" : ProcedureReturn 0 : EndIf
    Protected Count      = 0
    Protected Pos        = 0
    Protected DocLen     = 0
    Protected SearchLen  = StringByteLength(Search$, #PB_UTF8)
    Protected ReplaceLen = StringByteLength(Replace$, #PB_UTF8)
    Protected *SearchBuf = UTF8(Search$)
    Protected *ReplaceBuf= UTF8(Replace$)

    If *SearchBuf And *ReplaceBuf
      SendMsg(*Sci, #SCI_BEGINUNDOACTION)
      SendMsg(*Sci, #SCI_SETSEARCHFLAGS, Flags)

      Repeat
        DocLen = SendMsg(*Sci, #SCI_GETLENGTH)
        SendMsg(*Sci, #SCI_SETTARGETSTART, Pos)
        SendMsg(*Sci, #SCI_SETTARGETEND, DocLen)
        Pos = SendMsg(*Sci, #SCI_SEARCHINTARGET, SearchLen, *SearchBuf)
        If Pos = -1 : Break : EndIf

        SendMsg(*Sci, #SCI_REPLACETARGET, ReplaceLen, *ReplaceBuf)
        Pos + ReplaceLen
        Count + 1
      ForEver

      SendMsg(*Sci, #SCI_ENDUNDOACTION)
    EndIf

    If *SearchBuf  : FreeMemory(*SearchBuf)  : EndIf
    If *ReplaceBuf : FreeMemory(*ReplaceBuf) : EndIf
    ProcedureReturn Count
  EndProcedure

  ;- Navigation, Folding, Bookmarks & AutoComplete
  Procedure GotoLine(*Sci.TSCI, Line)
    If *Sci
      SendMsg(*Sci, #SCI_ENSUREVISIBLEENFORCEPOLICY, Line)
      SendMsg(*Sci, #SCI_GOTOLINE, Line)
    EndIf
  EndProcedure

  Procedure.i GetLineCount(*Sci.TSCI)
    If *Sci : ProcedureReturn SendMsg(*Sci, #SCI_GETLINECOUNT) : EndIf
    ProcedureReturn 0
  EndProcedure

  Procedure.i GetCaretPosition(*Sci.TSCI)
    If *Sci : ProcedureReturn SendMsg(*Sci, #SCI_GETCURRENTPOS) : EndIf
    ProcedureReturn 0
  EndProcedure

  Procedure.i GetCaretLine(*Sci.TSCI)
    If *Sci
      ProcedureReturn SendMsg(*Sci, #SCI_LINEFROMPOSITION, SendMsg(*Sci, #SCI_GETCURRENTPOS))
    EndIf
    ProcedureReturn 0
  EndProcedure

  Procedure.i GetCaretColumn(*Sci.TSCI)
    If *Sci
      ProcedureReturn SendMsg(*Sci, #SCI_GETCOLUMN, SendMsg(*Sci, #SCI_GETCURRENTPOS))
    EndIf
    ProcedureReturn 0
  EndProcedure

  Procedure ToggleFold(*Sci.TSCI, Line)
    If *Sci : SendMsg(*Sci, #SCI_TOGGLEFOLD, Line) : EndIf
  EndProcedure

  Procedure FoldAll(*Sci.TSCI, Action = #SC_FOLDACTION_TOGGLE)
    If *Sci : SendMsg(*Sci, #SCI_FOLDALL, Action) : EndIf
  EndProcedure

  Procedure ToggleBookmark(*Sci.TSCI, Line = -1)
    If *Sci = 0 : ProcedureReturn : EndIf
    If Line < 0 : Line = GetCaretLine(*Sci) : EndIf
    Protected Mask = SendMsg(*Sci, #SCI_MARKERGET, Line)
    If Mask & (1 << #MARKER_BOOKMARK)
      SendMsg(*Sci, #SCI_MARKERDELETE, Line, #MARKER_BOOKMARK)
    Else
      SendMsg(*Sci, #SCI_MARKERADD, Line, #MARKER_BOOKMARK)
    EndIf
  EndProcedure

  Procedure.i NextBookmark(*Sci.TSCI, FromLine = -1)
    If *Sci = 0 : ProcedureReturn -1 : EndIf
    If FromLine < 0 : FromLine = GetCaretLine(*Sci) + 1 : EndIf
    Protected Line = SendMsg(*Sci, #SCI_MARKERNEXT, FromLine, 1 << #MARKER_BOOKMARK)
    If Line = -1 And FromLine > 0
      Line = SendMsg(*Sci, #SCI_MARKERNEXT, 0, 1 << #MARKER_BOOKMARK)
    EndIf
    If Line >= 0 : GotoLine(*Sci, Line) : EndIf
    ProcedureReturn Line
  EndProcedure

  Procedure.i PrevBookmark(*Sci.TSCI, FromLine = -1)
    If *Sci = 0 : ProcedureReturn -1 : EndIf
    If FromLine < 0 : FromLine = GetCaretLine(*Sci) - 1 : EndIf
    Protected Line = -1
    If FromLine >= 0
      Line = SendMsg(*Sci, #SCI_MARKERPREVIOUS, FromLine, 1 << #MARKER_BOOKMARK)
    EndIf
    If Line = -1
      Line = SendMsg(*Sci, #SCI_MARKERPREVIOUS, GetLineCount(*Sci) - 1, 1 << #MARKER_BOOKMARK)
    EndIf
    If Line >= 0 : GotoLine(*Sci, Line) : EndIf
    ProcedureReturn Line
  EndProcedure

  Procedure ClearAllBookmarks(*Sci.TSCI)
    If *Sci : SendMsg(*Sci, #SCI_MARKERDELETEALL, #MARKER_BOOKMARK) : EndIf
  EndProcedure

  Procedure AutoComplete(*Sci.TSCI, WordList$)
    If *Sci = 0 Or WordList$ = "" : ProcedureReturn : EndIf
    Protected CurPos   = SendMsg(*Sci, #SCI_GETCURRENTPOS)
    Protected StartPos = SendMsg(*Sci, #SCI_WORDSTARTPOSITION, CurPos, #True)
    Protected *Buf     = UTF8(WordList$)
    If *Buf
      SendMsg(*Sci, #SCI_AUTOCSETIGNORECASE, Bool(Not *Sci\Setup\Rules\CaseSensitive))
      SendMsg(*Sci, #SCI_AUTOCSHOW, CurPos - StartPos, *Buf)
      FreeMemory(*Buf)
    EndIf
  EndProcedure
  
;   Procedure SetFontSize(*Sci.TSCI, Size.i)
;     If *Sci = 0 Or Size < 6 Or Size > 72 : ProcedureReturn : EndIf
;     *Sci\Setup\FontSize = Size
;     Protected i.i
;     For i = 0 To #STYLE_MAX
;       SendMsg(*Sci, #SCI_STYLESETSIZE, i, Size)
;     Next
;     UpdateLineNumberWidth(*Sci, #True)
;   EndProcedure
; 
;   Procedure SetFont(*Sci.TSCI, FontName$, Size.i)
;     If *Sci = 0 : ProcedureReturn : EndIf
;     Protected i.i
; 
;     If FontName$ <> ""
;       *Sci\Setup\FontName = FontName$
;       Protected *Buf = UTF8(FontName$)
;       If *Buf
;         For i = 0 To #STYLE_MAX
;           SendMsg(*Sci, #SCI_STYLESETFONT, i, *Buf)
;         Next
;         FreeMemory(*Buf)
;       EndIf
;     EndIf
; 
;     If Size >= 6 And Size <= 72
;       *Sci\Setup\FontSize = Size
;       For i = 0 To #STYLE_MAX
;         SendMsg(*Sci, #SCI_STYLESETSIZE, i, Size)
;       Next
;     EndIf
; 
;     UpdateLineNumberWidth(*Sci, #True)
;   EndProcedure
  
  Procedure SetFontSize(*Sci.TSCI, Size.i)
    If *Sci = 0 Or Size < 6 Or Size > 72 : ProcedureReturn : EndIf
    *Sci\Setup\FontSize = Size
    Protected i.i
    For i = 0 To 63
      SendMsg(*Sci, #SCI_STYLESETSIZE, i, Size)
    Next
    If *Sci\ActiveDoc : *Sci\ActiveDoc\LastLineCount = -1 : EndIf
    UpdateLineNumberWidth(*Sci)
  EndProcedure

  Procedure SetFont(*Sci.TSCI, FontName$, Size.i)
    If *Sci = 0 : ProcedureReturn : EndIf
    Protected i.i

    If FontName$ <> ""
      *Sci\Setup\FontName = FontName$
      Protected *Buf = UTF8(FontName$)
      If *Buf
        For i = 0 To 63
          SendMsg(*Sci, #SCI_STYLESETFONT, i, *Buf)
        Next
        FreeMemory(*Buf)
      EndIf
    EndIf

    If Size >= 6 And Size <= 72
      *Sci\Setup\FontSize = Size
      For i = 0 To 63
        SendMsg(*Sci, #SCI_STYLESETSIZE, i, Size)
      Next
    EndIf

    If *Sci\ActiveDoc : *Sci\ActiveDoc\LastLineCount = -1 : EndIf
    UpdateLineNumberWidth(*Sci)
  EndProcedure

  ;- Central Scintilla Notification Callback
  Procedure ScintillaCallBack(Gadget, *scinotify.SCNotification)
    Protected *Sci.TSCI = GetGadgetData(Gadget)
    If *Sci = 0 Or *scinotify = 0 : ProcedureReturn : EndIf

    Protected Line
    Select *scinotify\nmhdr\code
      Case #SCN_STYLENEEDED
        StyleRange(*Sci, SendMsg(*Sci, #SCI_GETENDSTYLED), *scinotify\position)

      Case #SCN_MARGINCLICK
        Line = SendMsg(*Sci, #SCI_LINEFROMPOSITION, *scinotify\position)
        If *scinotify\margin = #MARGIN_FOLDING
          SendMsg(*Sci, #SCI_TOGGLEFOLD, Line)
        ElseIf *scinotify\margin = #MARGIN_SYMBOLS
          ToggleBookmark(*Sci, Line)
        EndIf

      Case #SCN_CHARADDED
        HandleAutoIndent(*Sci, *scinotify\ch)

      Case #SCN_UPDATEUI
        HandleBraceMatch(*Sci)
        UpdateLineNumberWidth(*Sci)
        
      Case #SCN_ZOOM
        UpdateLineNumberWidth(*Sci)

    EndSelect

    If *Sci\HostCallback
      *Sci\HostCallback(*Sci, *scinotify)
    EndIf
  EndProcedure
    
  ; ======================================================================
  ; NAME: LoadLanguage
  ; DESC: Loads complete language definition (lexer rules, keywords, folding) from a YAML file
  ; VAR(*Sci.TSCI): Pointer to TSCI instance
  ; VAR(FileName$): Path to the .yaml language definition file
  ; RET.i: #True on success, #False on file/parse error
  ; ======================================================================
  Procedure.i LoadLanguage(*Sci.TSCI, FileName$)
    Debug FileName$
    
    If *Sci = 0 Or FileName$ = "" 
      Debug "Loadlanguage failed"
      ProcedureReturn #False 
    EndIf

    Protected JsonID = YAML::LoadYAMLasJSON(FileName$)
    If JsonID = 0 
      Debug "Could not load: " + FileName$  
      MessageRequester("error", "Could not load File : " +FileName$)
      ProcedureReturn #False 
    Else 
      Debug "File loaded: " + FileName$
    EndIf

    Protected Root = JSONValue(JsonID)
    Protected RulesNode, KwNode, SetNode, FoldNode, OpenNode, CloseNode
    Protected i, arrIdx, arrSize, words$

    ; 1. Lexer-Regeln aus "rules:" übernehmen (falls vorhanden)
    RulesNode = GetJSONMember(Root, "rules")
    If RulesNode And JSONType(RulesNode) = #PB_JSON_Object
      *Sci\Setup\Rules\Enabled = #True
      If GetJSONMember(RulesNode, "case_sensitive")
        *Sci\Setup\Rules\CaseSensitive = GetJSONBoolean(GetJSONMember(RulesNode, "case_sensitive"))
      EndIf
      If GetJSONMember(RulesNode, "line_comment")
        *Sci\Setup\Rules\LineComment$ = GetJSONString(GetJSONMember(RulesNode, "line_comment"))
      EndIf
      If GetJSONMember(RulesNode, "block_comment_start")
        *Sci\Setup\Rules\BlockCommentStart$ = GetJSONString(GetJSONMember(RulesNode, "block_comment_start"))
      EndIf
      If GetJSONMember(RulesNode, "block_comment_end")
        *Sci\Setup\Rules\BlockCommentEnd$ = GetJSONString(GetJSONMember(RulesNode, "block_comment_end"))
      EndIf
      If GetJSONMember(RulesNode, "string_delimiters")
        *Sci\Setup\Rules\StringDelimiters$ = GetJSONString(GetJSONMember(RulesNode, "string_delimiters"))
      EndIf
      If GetJSONMember(RulesNode, "escape_char")
        *Sci\Setup\Rules\StringEscapeChar$ = GetJSONString(GetJSONMember(RulesNode, "escape_char"))
      EndIf
      If GetJSONMember(RulesNode, "constant_prefix")
        *Sci\Setup\Rules\ConstantPrefix$ = GetJSONString(GetJSONMember(RulesNode, "constant_prefix"))
      EndIf
      If GetJSONMember(RulesNode, "hex_prefix")
        *Sci\Setup\Rules\HexPrefix$ = GetJSONString(GetJSONMember(RulesNode, "hex_prefix"))
      EndIf
      If GetJSONMember(RulesNode, "bin_prefix")
        *Sci\Setup\Rules\BinPrefix$ = GetJSONString(GetJSONMember(RulesNode, "bin_prefix"))
      EndIf
      If GetJSONMember(RulesNode, "fold_comment_open")
        *Sci\Setup\Rules\FoldCommentOpen$ = GetJSONString(GetJSONMember(RulesNode, "fold_comment_open"))
      EndIf
      If GetJSONMember(RulesNode, "fold_comment_close")
        *Sci\Setup\Rules\FoldCommentClose$ = GetJSONString(GetJSONMember(RulesNode, "fold_comment_close"))
      EndIf
    EndIf

    ; 2. Keywords aus "keywords:" übernehmen (falls vorhanden)
    KwNode = GetJSONMember(Root, "keywords")
    If KwNode And JSONType(KwNode) = #PB_JSON_Object
      ClearKeywords(*Sci)
      For i = 0 To 3
        SetNode = GetJSONMember(KwNode, "set" + Str(i))
        If SetNode
          Select JSONType(SetNode)
            Case #PB_JSON_String
              SetKeywords(*Sci, i, GetJSONString(SetNode))

            Case #PB_JSON_Array
              arrSize = JSONArraySize(SetNode)
              words$ = ""
              For arrIdx = 0 To arrSize - 1
                words$ + GetJSONString(GetJSONElement(SetNode, arrIdx)) + " "
              Next
              SetKeywords(*Sci, i, Trim(words$))
          EndSelect
        EndIf
      Next
    EndIf

    ; 3. Folding-Paare aus "folding:" übernehmen (falls vorhanden)
    FoldNode = GetJSONMember(Root, "folding")
    If FoldNode And JSONType(FoldNode) = #PB_JSON_Object
      OpenNode = GetJSONMember(FoldNode, "open")
      If OpenNode
        Select JSONType(OpenNode)
          Case #PB_JSON_String
            *Sci\Setup\Rules\FoldOpenWords$ = GetJSONString(OpenNode)
          Case #PB_JSON_Array
            words$ = ""
            For arrIdx = 0 To JSONArraySize(OpenNode) - 1
              words$ + GetJSONString(GetJSONElement(OpenNode, arrIdx)) + " "
            Next
            *Sci\Setup\Rules\FoldOpenWords$ = Trim(words$)
        EndSelect
      EndIf

      CloseNode = GetJSONMember(FoldNode, "close")
      If CloseNode
        Select JSONType(CloseNode)
          Case #PB_JSON_String
            *Sci\Setup\Rules\FoldCloseWords$ = GetJSONString(CloseNode)
          Case #PB_JSON_Array
            words$ = ""
            For arrIdx = 0 To JSONArraySize(CloseNode) - 1
              words$ + GetJSONString(GetJSONElement(CloseNode, arrIdx)) + " "
            Next
            *Sci\Setup\Rules\FoldCloseWords$ = Trim(words$)
        EndSelect
      EndIf
    EndIf

    RebuildFoldMaps(*Sci)
    FreeJSON(JsonID)
    ReLexDocument(*Sci)
    ProcedureReturn #True
  EndProcedure

EndModule

;- ===========================================================================
;- DEMO / TEST APPLICATION (Only compiled when file is executed directly)
;- ===========================================================================

CompilerIf #PB_Compiler_IsMainFile
  EnableExplicit
  #YAMLFolder = "D:\PureBasic\PbFrameWork\Modules\YAML\"
  Procedure HostNotifyCallback(*Sci.SCI::TSCI, *scinotify.SCNotification)
    If *Sci = 0 Or *scinotify = 0 : ProcedureReturn : EndIf

    If *scinotify\nmhdr\code = #SCN_UPDATEUI
      Define Line = SCI::GetCaretLine(*Sci) + 1
      Define Col  = SCI::GetCaretColumn(*Sci) + 1
      Define Mod$ = ""
      If SCI::IsModified(*Sci) : Mod$ = " *" : EndIf
      SetWindowTitle(0, "PbFw Scintilla Industrial Demo - Zeile: " + Str(Line) + " | Spalte: " + Str(Col) + Mod$)
    EndIf
  EndProcedure

  If OpenWindow(0, 100, 100, 1020, 620, "PbFw Scintilla Industrial Demo", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_ScreenCentered)
    ButtonGadget(1, 10,  8, 95,  26, "PureBasic")
    ButtonGadget(2, 110, 8, 95,  26, "FreePascal")
    ButtonGadget(3, 210, 8, 95,  26, "TIA SCL")
    ButtonGadget(4, 310, 8, 95,  26, "TIA AWL")
    ButtonGadget(5, 420, 8, 95,  26, "Dark Theme")
    ButtonGadget(6, 520, 8, 95,  26, "Light Theme")
    ButtonGadget(7, 625, 8, 105, 26, "Fold Toggle")
    ButtonGadget(8, 735, 8, 105, 26, "Bookmark +/-")
    ButtonGadget(9, 845, 8, 105, 26, "Next Bookmark")

    ; 1. Editor-Instanz mit Host-Callback erstellen
    Define *Editor.SCI::TSCI = SCI::Create(10, 42, 1000, 568, 0, @HostNotifyCallback())

    ; 2. Dokument 1: PureBasic (YAML laden)
    Define *DocPB.SCI::TSciDocument = *Editor\ActiveDoc
    SCI::LoadLanguage(*Editor, #YAMLFolder + "purebasic.yaml")
    Define CodePB$ = "; === Dokument 1: PureBasic Syntax, Folding & Bookmarks ===" + #LF$ +
                     "EnableExplicit" + #LF$ + #LF$ +
                     ";{ Faltbarer Abschnitt" + #LF$ +
                     "Procedure.i BerechneWert(Faktor.i, Offset.i = $FF)" + #LF$ +
                     "  Protected Ergebnis.i = (Faktor * 42) + %101010" + #LF$ +
                     "  If Ergebnis > 100" + #LF$ +
                     "    Debug " + #DQUOTE$ + "Wert: " + #DQUOTE$ + " + Str(Ergebnis)" + #LF$ +
                     "  EndIf" + #LF$ +
                     "  ProcedureReturn Ergebnis + #PB_Any" + #LF$ +
                     "EndProcedure" + #LF$ +
                     ";}" + #LF$
    SCI::SetText(*Editor, CodePB$)
    SCI::SetSavePoint(*Editor)

    ; 3. Dokument 2: FreePascal / Lazarus
    Define *DocPAS.SCI::TSciDocument = SCI::NewDocument(*Editor, #True)
    Define CodePAS$ = "{$region 'FreePascal Test'}" + #LF$ +
                      "unit DemoUnit;" + #LF$ +
                      "interface" + #LF$ +
                      "type" + #LF$ +
                      "  TMyClass = class(TObject)" + #LF$ +
                      "  public" + #LF$ +
                      "    procedure Run(const Msg: string);" + #LF$ +
                      "  end;" + #LF$ +
                      "implementation" + #LF$ +
                      "{ Block-Kommentar }" + #LF$ +
                      "procedure TMyClass.Run(const Msg: string);" + #LF$ +
                      "var" + #LF$ +
                      "  HexVal: Integer;" + #LF$ +
                      "begin" + #LF$ +
                      "  HexVal := $FF;" + #LF$ +
                      "  WriteLn('Hallo Pascal: ', Msg);" + #LF$ +
                      "end;" + #LF$ +
                      "{$endregion}" + #LF$
    SCI::SetText(*Editor, CodePAS$)
    SCI::SetSavePoint(*Editor)

    ; 4. Dokument 3: Siemens TIA SCL
    Define *DocSCL.SCI::TSciDocument = SCI::NewDocument(*Editor, #True)
    Define CodeSCL$ = ~"FUNCTION_BLOCK \"FB_MotorControl\"" + #LF$ +
                      "VAR_INPUT" + #LF$ +
                      "  bStart : Bool;" + #LF$ +
                      "END_VAR" + #LF$ +
                      "VAR_TEMP" + #LF$ +
                      "  iStep : Int;" + #LF$ +
                      "END_VAR" + #LF$ +
                      "BEGIN" + #LF$ +
                      "  (* Mehrzeiliger TIA-Kommentar *)" + #LF$ +
                      "  REGION Hauptablauf" + #LF$ +
                      "    IF #bStart THEN" + #LF$ +
                      ~"      \"DB_Status\".sMessage := 'Motor aktiv';" + #LF$ +
                      "      #iStep := 10;" + #LF$ +
                      "    END_IF;" + #LF$ +
                      "  END_REGION" + #LF$ +
                      "END_FUNCTION_BLOCK" + #LF$
    SCI::SetText(*Editor, CodeSCL$)
    SCI::SetSavePoint(*Editor)

    ; 5. Dokument 4: Siemens TIA AWL
    Define *DocAWL.SCI::TSciDocument = SCI::NewDocument(*Editor, #True)
    Define CodeAWL$ = ~"FUNCTION_BLOCK \"FB_LegacyAWL\"" + #LF$ +
                      "VAR_TEMP" + #LF$ +
                      "  bMerker : Bool;" + #LF$ +
                      "END_VAR" + #LF$ +
                      "BEGIN" + #LF$ +
                      "NETWORK" + #LF$ +
                      "TITLE = Freigabe pruefen" + #LF$ +
                      "  // Zeilenkommentar in AWL" + #LF$ +
                      ~"  U   \"DB_Global\".bFreigabe" + #LF$ +
                      "  UN  #bMerker" + #LF$ +
                      ~"  =   \"A_MotorEin\"" + #LF$ +
                      "END_FUNCTION_BLOCK" + #LF$
    SCI::SetText(*Editor, CodeAWL$)
    SCI::SetSavePoint(*Editor)

    ; Zurück auf PureBasic wechseln
    SCI::SwitchDocument(*Editor, *DocPB)
    SCI::LoadLanguage(*Editor, #YAMLFolder + "purebasic.yaml")

    Define Colors.SCI::TSciColorSetup

    Repeat
      Select WaitWindowEvent()
        Case #PB_Event_CloseWindow
          Break

        Case #PB_Event_SizeWindow
          ResizeGadget(*Editor\Gadget, 10, 42, WindowWidth(0) - 20, WindowHeight(0) - 52)

        Case #PB_Event_Gadget
          Select EventGadget()
            Case 1
              SCI::SwitchDocument(*Editor, *DocPB)
              SCI::LoadLanguage(*Editor, #YAMLFolder + "purebasic.yaml")
            Case 2
              SCI::SwitchDocument(*Editor, *DocPAS)
              SCI::LoadLanguage(*Editor, #YAMLFolder + "freepascal.yaml")
            Case 3
              SCI::SwitchDocument(*Editor, *DocSCL)
              SCI::LoadLanguage(*Editor, #YAMLFolder + "tia_scl.yaml")
            Case 4
              SCI::SwitchDocument(*Editor, *DocAWL)
              SCI::LoadLanguage(*Editor, #YAMLFolder + "tia_awl.yaml")
            Case 5
              SCI::GetDarkTheme(@Colors)
              SCI::SetColorSetup(*Editor, @Colors)
            Case 6
              SCI::GetLightTheme(@Colors)
              SCI::SetColorSetup(*Editor, @Colors)
            Case 7
              SCI::FoldAll(*Editor, #SC_FOLDACTION_TOGGLE)
            Case 8
              SCI::ToggleBookmark(*Editor)
            Case 9
              SCI::NextBookmark(*Editor)
          EndSelect
      EndSelect
    ForEver

    SCI::FreeDocument(*Editor, *DocPAS)
    SCI::FreeDocument(*Editor, *DocSCL)
    SCI::FreeDocument(*Editor, *DocAWL)
    SCI::Free(*Editor)
  EndIf
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 1035
; FirstLine = 1017
; Folding = ------------
; EnableXP
; DPIAware
; CPU = 5
; CompileSourceDirectory