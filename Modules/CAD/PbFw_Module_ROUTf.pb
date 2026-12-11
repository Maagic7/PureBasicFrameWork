; ===========================================================================
; FILE : PbFw_Module_ROUTf.pb
; NAME : Module Interactive Routing Engine [ROUTf::]
; DESC : Single precision CAD Routing, Dynamic Constraints and Netlist Control
; DESC : 
; DESC : For double precision Routing use [ROUTd::]
; DEPENDENCIES: Requires CADf:: Module for geometric baseline mathematics
; ===========================================================================

; ===========================================================================
; MODULE ARCHITECTURE & SYSTEM USAGE: ROUTf (INTERACTIVE ROUTING ENGINE)
; ===========================================================================
; PURPOSE:
;   The ROUTf module serves as the dynamic interaction layer and logical 
;   nervous system of the CAD application. It bridges the gap between raw user 
;   input (mouse, keyboard) and the stateless mathematical geometry core (CADf).
;   Its primary responsibility is managing the active state of layout construction 
;   and maintaining the electrical intelligence of the project.
;
; CORE FUNCTIONS & RESPONSIBILITIES:
;   1. INTERACTIVE STATE MACHINE: Manages the active drawing states, such as 
;      initializing a trace on click, tracking cursor movement via 45°/90° 
;      rubberbanding preview logic, and committing finished nodes into the system.
;   2. ELECTRICAL NETLIST CONTROL: Stores the structural network maps (Nets) 
;      that define which component pins must connect to one another.
;   3. CONTEXT-AWARE DESIGN RULE CHECK (DRC): Interrogates the netlist to 
;      filter physical spatial violations. It automatically suppresses collision 
;      alerts if overlapping copper elements share the identical Net ID, allowing 
;      intentional routing joins while instantly flagging true short-circuits.
;
; DESIGN PRINCIPLE:
;   Unlike the purely mathematical CADf module, ROUTf is stateful. It tracks the 
;   operator's workflow in real time, manipulates the active database, and holds 
;   the semantic logic of the circuits, ensuring the interface behaves like an 
;   industry-grade interactive layout editor.
; ===========================================================================

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------
XIncludeFile "..\PbFw_Module_PX.pb"        ; PX::       Purebasic Extention Module
XIncludeFile "..\PbFw_Module_Debug.pb"     ; DBG::      Debug Module
XIncludeFile "..\Math\PbFw_Module_VECf.pb" ; VECf::     single precicion Vector Module
XIncludeFile "..\Math\PbFw_Module_M2Df.pb" ; M2Df::     Math 2D Core Engine

;- ----------------------------------------------------------------------
;- Declare Module
;- ----------------------------------------------------------------------

DeclareModule ROUTf
  EnableExplicit
 
  ; --- Netlist Structures ---
  Structure TNetPin
    ComponentRef.s  ; e.g., "R1", "IC1"
    PinName.s       ; e.g., "1", "GND"
    PinId.i         ; Unique ID matching the physical geometry anchor
  EndStructure

  Structure TNet
    Id.i            ; Unique Net ID
    Name.s          ; Net Name (e.g., "GND", "VCC")
    List Pins.TNetPin()
  EndStructure

  Structure TNetlist
    Map Nets.TNet() ; Dynamic lookup via Net-Name
  EndStructure

  ; --- Core Routing Functions ---
  Declare.i Handle_Routing_Interaction(*MousePt.TPoint2D, MouseLeftClick.i)
  
  ; --- Netlist Management ---
  Declare.i Netlist_Initialize(*Netlist.TNetlist)
  Declare.i Netlist_AddPin(*Netlist.TNetlist, NetName.s, ComponentRef.s, PinName.s, PinId.i)
  Declare.i Netlist_CheckShortCircuit(*Track1.M2Df::TTrack, *Track2.M2Df::TTrack)

EndDeclareModule

Module ROUTf
  EnableExplicit
  UseModule VECf
  ; UseModule CADf
  
  ; --- Private Module States ---
  Global _IsRouting.i = #False
  Global _ActiveTrack.M2Df::TTrack
  Global _CurrentTrackWidth.f = 2.0 ; Default 2.0mm trace thickness
  Global _NextTrackId.i = 1
  Global _ActiveNetId.i = 0
  
  ; ===========================================================================
  ; CAD: INTERACTIVE USER INTERFACE ENGINE (RUBBERBAND TRACK STATE MACHINE)
  ; ===========================================================================
  
  Procedure.i Handle_Routing_Interaction(*MousePt.TPoint2D, MouseLeftClick.i)
    ; ===========================================================================
    ; CAD APPLICATION CONTEXT & USAGE:
    ; ===========================================================================
    ; 1. INTERACTIVE ROUTING STATE MACHINE & USER INPUT ENGINE:
    ;    Acts as the primary behavioral controller for manual trace placement. 
    ;    It tracks the editor's current state (idle vs. active routing), capturing 
    ;    real-time mouse coordinates and left-click events to seamlessly initialize, 
    ;    preview, and commit track segments to the CAD layout canvas.
    ;
    ; 2. DYNAMIC PREVIEW & CAD-CHAINING CONTROLLER:
    ;    Drives the real-time rubberbanding preview loop by passing coordinates 
    ;    to orthogonal constraints and drawing pipelines before updating the canvas. 
    ;    Upon committing a trace, it instantly transforms the endpoint into the 
    ;    start anchor for the next segment, enabling continuous professional chaining.
    ; ===========================================================================
    Protected SnappedMouse.TPoint2D
    
    If _IsRouting = #False
      ; --- STATE 1: Initialize routing path on first click ---
      If MouseLeftClick
        _IsRouting = #True
        _ActiveTrack\PtA\x = *MousePt\x
        _ActiveTrack\PtA\y = *MousePt\y
        _ActiveTrack\PtB\x = *MousePt\x
        _ActiveTrack\PtB\y = *MousePt\y
        _ActiveTrack\Width = _CurrentTrackWidth
        _ActiveTrack\NetId = _ActiveNetId
      EndIf
      
    Else
      ; --- STATE 2: Live preview processing (Rubberbanding) ---
      ; Force the current mouse coordinate into a clean 45-degree angle grid
      M2Df::Track_Constraint45(@SnappedMouse, @_ActiveTrack\PtA, *MousePt)
      
      _ActiveTrack\PtB\x = SnappedMouse\x
      _ActiveTrack\PtB\y = SnappedMouse\y
      
      ; --- STATE 3: Commit trace segment to layout on second click ---
      If MouseLeftClick
        ; Protect against committing zero-length elements to the database
        If (_ActiveTrack\PtB\x <> _ActiveTrack\PtA\x) Or (_ActiveTrack\PtB\y <> _ActiveTrack\PtA\y)
          
          ; Allocate memory for the permanent track container
          Protected *NewTrack.M2Df::TTrack = AllocateMemory(SizeOf(M2Df::TTrack))
          If *NewTrack
            CopyStructure(_ActiveTrack, *NewTrack, M2Df::TTrack)
            *NewTrack\Id = _NextTrackId
            _NextTrackId + 1
            
            ; Dynamic Track-Chaining: End point becomes the new segment anchor
            _ActiveTrack\PtA\x = _ActiveTrack\PtB\x
            _ActiveTrack\PtA\y = _ActiveTrack\PtB\y
            
            ; [Developer Note]: Insert your global framework push command here:
            ; ListAdd(GlobalTrackList(), *NewTrack)
          EndIf
        EndIf
      EndIf
    EndIf
    
    ProcedureReturn _IsRouting
  EndProcedure

  ; ===========================================================================
  ; HANDBOOK: NETLIST STORAGE INTERFACE (INITIALIZATION ENGINE)
  ; ===========================================================================
  Procedure.i Netlist_Initialize(*Netlist.TNetlist)
    ClearMap(*Netlist\Nets())
    ProcedureReturn #True
  EndProcedure

  ; ===========================================================================
  ; HANDBOOK: NETLIST EXPANSION INTERFACE (LOGICAL PIN NODE INSERTER)
  ; ===========================================================================
  Procedure.i Netlist_AddPin(*Netlist.TNetlist, NetName.s, ComponentRef.s, PinName.s, PinId.i)
    Protected.i TargetNetId
    
    If NetName = "" : ProcedureReturn #False : EndIf
    
    ; Find existing net or generate a new net node element automatically
    If FindMapElement(*Netlist\Nets(), NetName) = 0
      AddMapElement(*Netlist\Nets(), NetName)
      *Netlist\Nets()\Name = NetName
      *Netlist\Nets()\Id = MapSize(*Netlist\Nets())
    EndIf
    
    ; Append physical pin node details to the electrical net list
    AddElement(*Netlist\Nets()\Pins())
    *Netlist\Nets()\Pins()\ComponentRef = ComponentRef
    *Netlist\Nets()\Pins()\PinName      = PinName
    *Netlist\Nets()\Pins()\PinId        = PinId
    
    ProcedureReturn #True
  EndProcedure

  ; ===========================================================================
  ; HANDBOOK: INTELLIGENT DRC CONTEXT PARSER (SHORT-CIRCUIT FIREWALL)
  ; ===========================================================================
  Procedure.i Netlist_CheckShortCircuit(*Track1.M2Df::TTrack, *Track2.M2Df::TTrack)
    ; ===========================================================================
    ; CAD APPLICATION CONTEXT & USAGE:
    ; ===========================================================================
    ; 1. ELECTRICAL TOPOLOGY SHORT-CIRCUIT PROXIMITY SCREENING:
    ;    Acts as the primary logical firewall for the automated Design Rule Check 
    ;    (DRC). It compares netlist network profiles to isolate legitimate copper 
    ;    merges from illegal physical tracking shorts, completely ignoring copper 
    ;    overlap alerts if two intersecting segments share an identical Net ID.
    ;
    ; 2. ISOLATION PLANE & LAYER SEPARATION FILTERING:
    ;    Optimizes background verification passes by filtering out geometric cross-layer 
    ;    intersections. If trace segments inhabit distinct physical copper layers 
    ;    (e.g., Top Layer vs. Bottom Layer), it skips heavy volumetric collision 
    ;    routines entirely, validating spatial safety only when layers match.
    ; ===========================================================================
    
    Protected.f CombinedClearance
    
    ; 1. Electrical Equivalence Check: Nodes on identical nets cannot short-circuit
    If *Track1\NetId = *Track2\NetId
      ProcedureReturn #False
    EndIf
    
    ; 2. Structural Layer Check: Traces on different layers cannot cross electrically
    If *Track1\Layer <> *Track2\Layer
      ProcedureReturn #False
    EndIf
    
    ; 3. Physical Geometry Clearance Check: Bound logic to the stateless CADf math
    CombinedClearance = (*Track1\Width * 0.5) + (*Track2\Width * 0.5)
    
    ; Verify copper collision boundaries via Capsule calculations
    If M2Df::Capsule_PointDistance(*Track2\PtA, *Track1\PtA, *Track1\PtB, CombinedClearance) = 0.0 Or
       M2Df::Capsule_PointDistance(*Track2\PtB, *Track1\PtA, *Track1\PtB, CombinedClearance) = 0.0
      ProcedureReturn #True ; DRC ALARM: Verified short-circuit connection detected!
    EndIf
    
    ProcedureReturn #False ; Traces are electrically clear
  EndProcedure

EndModule

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 228
; FirstLine = 189
; Folding = --
; DPIAware
; CPU = 5