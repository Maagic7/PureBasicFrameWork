; ===========================================================================
; FILE : PbFw_Module_LAYER.pb
; NAME : PureBasic Framework : Module CAD Layer Management [LAYER::]
; DESC : CAD Layer Dictionary, State Control and Visibility Filter
; DESC : 
; DESC : Handles case-insensitive string-to-layer mappings for DXF imports
; DEPENDENCIES: None (Independent structural organization layer)
; ===========================================================================


; ===========================================================================
; MODULE ARCHITECTURE & SYSTEM USAGE: LAYER (CAD LAYER MANAGEMENT)
; ===========================================================================
; PURPOSE:
;   The LAYER module acts as the organizational backbone and structural 
;   dictionary of the CAD framework. In compliance with the universal AutoCAD 
;   DXF standard, every geometric entity must belong to a layer. This module 
;   manages the indexing, case-insensitive token mapping, visual states, and 
;   operational constraints of these overlapping drawing planes.
;
; CORE FUNCTIONS & RESPONSIBILITIES:
;   1. DXF STRING-TO-LAYER DICTIONARY: Provides high-speed token matching 
;      during DXF imports (e.g., parsing group code 8 strings like "WALLS" or 
;      "COPPER_TOP") and seamlessly registers new layers into the database.
;   2. VISIBILITY & SELECTION FILTERING: Controls the user interface states 
;      by toggling operational flags such as Visibility, Locking (read-only), 
;      and Plotability (manufacturing export exclusion) for individual planes.
;   3. VIEWPORT RENDER ACCELERATION: Serves as a high-speed execution gate 
;      for the main draw loop. If a layer is marked hidden, the rendering 
;      pipeline completely bypasses its elements, preventing wasted CPU/GPU cycles.
;
; DESIGN PRINCIPLE:
;   The LAYER module is an independent organizational layer. It maintains a clean 
;   separation between different semantic datasets (e.g., architectural walls, 
;   PCB traces, drilling footprints, or dimensions), ensuring multi-mode CAD files 
;   can be structured, filtered, and rendered with optimal performance.
; ===========================================================================

DeclareModule LAYER
  
  ; ===========================================================================
  ; CAD HANDBOOK: LOGICAL LAYER & VISUAL MANAGEMENT STRUCTURES
  ; ===========================================================================
  
  ; Flags representing the operational and visual states of a CAD layer
  #CAD_Layer_Visible   = 1 << 0  ; Layer is rendered on screen
  #CAD_Layer_Locked    = 1 << 1  ; Layer elements cannot be modified or deleted
  #CAD_Layer_Plotable  = 2 << 0  ; Layer is included in manufacturing/print exports
  
  Structure TLayer
    Id.i              ; Unique numeric layer index (internal tracking)
    Name.s            ; DXF standard layer identifier name (e.g., "0", "WALLS")
    Color.i           ; Default display color (RGB) mapped from DXF indexed colors
    LineWidth.f       ; Default stroke thickness for elements on this layer
    Flags.i           ; Combination of state flags (Visible, Locked, etc.)
  EndStructure
  
  Structure TLayerManager
    ActiveLayerId.i   ; The current active layer used for drawing new elements
    Map Layers.TLayer() ; Dynamic map using Layer Name as key for fast DXF mapping
  EndStructure
  
  Declare.i Initialize(*Manager.TLayerManager)
  Declare.i Add(*Manager.TLayerManager, LayerName.s, DefaultColor.i = $FFFFFF, Flags.i = #CAD_Layer_Visible | #CAD_Layer_Plotable)
  Declare.i SetState(*Manager.TLayerManager, LayerName.s, Flag.i, Enable.i)
  Declare.i IsVisible(*Manager.TLayerManager, LayerName.s)
  Declare.i SetActive(*Manager.TLayerManager, LayerName.s)
  
EndModule

DeclareModule LAYER
  
  Declare.i Initialize(*Manager.TLayerManager)
  Declare.i Add(*Manager.TLayerManager, LayerName.s, DefaultColor.i = $FFFFFF, Flags.i = #CAD_Layer_Visible | #CAD_Layer_Plotable)
  Declare.i SetState(*Manager.TLayerManager, LayerName.s, Flag.i, Enable.i)
  Declare.i IsVisible(*Manager.TLayerManager, LayerName.s)
  Declare.i SetActive(*Manager.TLayerManager, LayerName.s)
  
EndModule

Module LAYER
  ; ===========================================================================
  ; CAD HANDBOOK CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. NATIVE DXF LAYER DICTIONARY & APERTURE MAPPING:
  ;    Acts as the multi-layer coordinator for complex blueprint files. Every 
  ;    geometric vector entity imported from an external file is linked to its 
  ;    respective string-key via this system, allowing the application to instantly 
  ;    segregate structural elements like walls from active routing layers.
  ;
  ; 2. VIEWPORT PIPELINE FILTERING & PERFORMANCE CACHING:
  ;    Provides high-speed boolean evaluation gates (`LAYER::IsVisible`) used by 
  ;    the main canvas frame loop. If an entire layer is turned off by the user, 
  ;    the rendering engine completely bypasses all geometry data inside that group, 
  ;    saving precious GPU and CPU cycles during real-time zoom or pan operations.
  ; ===========================================================================

  ; Initialize the manager and enforce the DXF standard default layer "0"
  Procedure.i Initialize(*Manager.TLayerManager)
    ClearMap(*Manager\Layers())
    *Manager\ActiveLayerId = 0
    ; Layer "0" is the universal baseline required by every valid DXF specification
    Add(*Manager, "0", $FFFFFF)
    ProcedureReturn #True
  EndProcedure

  ; Append a new layer to the layout database
  Procedure.i Add(*Manager.TLayerManager, LayerName.s, DefaultColor.i = $FFFFFF, Flags.i = #CAD_Layer_Visible | #CAD_Layer_Plotable)
    If LayerName = "" : ProcedureReturn #False : EndIf
    
    ; Standardize casing to ensure seamless, case-insensitive DXF token matching
    LayerName = Upper(LayerName)
    
    ; If the layer already exists, do not overwrite it
    If FindMapElement(*Manager\Layers(), LayerName) = 0
      AddMapElement(*Manager\Layers(), LayerName)
      *Manager\Layers()\Name      = LayerName
      *Manager\Layers()\Color     = DefaultColor
      *Manager\Layers()\LineWidth = 0.25 ; Standard 0.25mm line baseline
      *Manager\Layers()\Flags     = Flags
      *Manager\Layers()\Id        = MapSize(*Manager\Layers())
    EndIf
    
    ProcedureReturn #True
  EndProcedure

  ; Toggle visual and operational flags dynamically (e.g., locking a layer)
  Procedure.i SetState(*Manager.TLayerManager, LayerName.s, Flag.i, Enable.i)
    LayerName = Upper(LayerName)
    If FindMapElement(*Manager\Layers(), LayerName)
      If Enable
        *Manager\Layers()\Flags | Flag
      Else
        *Manager\Layers()\Flags & ~Flag
      EndIf
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure

  ; High-speed evaluation used by the rendering loop to skip invisible layers
  Procedure.i IsVisible(*Manager.TLayerManager, LayerName.s)
    LayerName = Upper(LayerName)
    If FindMapElement(*Manager\Layers(), LayerName)
      If (*Manager\Layers()\Flags & #CAD_Layer_Visible)
        ProcedureReturn #True
      EndIf
    EndIf
    ProcedureReturn #False ; Hidden or non-existent layer
  EndProcedure

  ; Set the working active layer for the drawing context
  Procedure.i SetActive(*Manager.TLayerManager, LayerName.s)
    LayerName = Upper(LayerName)
    If FindMapElement(*Manager\Layers(), LayerName)
      *Manager\ActiveLayerId = *Manager\Layers()\Id
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure

EndModule

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 33
; FirstLine = 86
; Folding = --
; DPIAware
; CPU = 5