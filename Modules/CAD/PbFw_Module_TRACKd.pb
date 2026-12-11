  ;- ----------------------------------------------------------------------
  ;- TRACK EXTENSION ENGINE (INTERACTIVE BRIDGE MODULE)
  ;- ----------------------------------------------------------------------
  
; ===========================================================================
; CAD APPLICATION CONTEXT & USAGE:
; ===========================================================================
; 1. FRONTEND VS. BACKEND SEPARATION (PHYSICAL TRACK ENVELOPE):
;    While the PureBasic VectorDrawing library renders traces using decorative 
;    path commands (`VectorSourceLineWidth`), it possesses no logical awareness 
;    of spatial occupancy. This engine bridges that gap by treating thick tracks 
;    as analytical mathematical capsules (`CADf::Capsule`).
;
; 2. ADVANCED INTERACTIVE DRC SHORT-CIRCUIT SAFETY DETECTOR:
;    Instead of relying on zero-width centerline intersections, this routine 
;    evaluates the true physical volumetric boundaries of copper expansion. 
;    It ensures that parallel data buses or high-voltage lines running side-by-side 
;    are instantly flagged if their physical outer outer hulls touch or violate 
;    insulation thresholds, providing production-safe layout verification.
; ===========================================================================

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

;XIncludeFile "..\PbFw_Module_PbFw.pb"         ; PbFw::     FrameWork control Module
;XIncludeFile "..\PbFw_Module_PX.pb"           ; PX::       Purebasic Extention Module
;XIncludeFile "..\PbFw_Module_Debug.pb"        ; DBG::      Debug Module
XIncludeFile "..\Math\PbFw_Module_VECd.pb"     ; VECd::     double precicion Vector Module
XIncludeFile "..\Math\PbFw_Module_M2Dd.pb"

DeclareModule TRACKd
  EnableExplicit
  ; ----------------------------------------------------------------------
  ; PHYSICAL LAYER OBJECT STRUCTURES
  ; ----------------------------------------------------------------------
  
  ; Represents a physical pin, via anchor, or schematic junction node
  Structure TPin
    Id.i          ; Unique identifier for netlist binding
    Pos.VECd::TPoint2D  ; Absolute world coordinate position
    Layer.i       ; PCB Layer (e.g., #Layer_Top, #Layer_Bottom)
    DrillRadius.f ; Inner hole size (0.0 for SMD pads)
    OuterRadius.f ; Copper diameter boundary
  EndStructure
  
  ; Represents a real, physical routed trace (Track) on the board or layout
  Structure TTrack
    Id.i          ; Unique identifier for DRC flagging
    NetId.i       ; Electrical net association (e.g., GND, VCC, Signal_1)
    PtA.VECd::TPoint2D  ; Start coordinate of the track centerline
    PtB.VECd::TPoint2D  ; End coordinate of the track centerline
    Width.f       ; Physical copper width/thickness of the trace
    Layer.i       ; Active routing layer
  EndStructure
  
  Structure TTrackPolygon
    Vertex.VECd::TPoint2D[4] ; The 4 absolute corner points of the thick track boundary
  EndStructure

  ; Snap the cursor precisely to the outer physical edge of a thick trac
  Declare.i Track_SnapToEdge(*OutPt.VECd::TPoint2D, *Pt.VECd::TPoint2D, *Track.TTrack)
  ; Constrain a dynamic target point to perfect 45 or 90 degree angles relative to a start anchor
  Declare.i Track_Constraint45(*OutPt.VECd::TPoint2D, *StartPt.VECd::TPoint2D, *MousePt.VECd::TPoint2D)
  Declare.i Track_CheckCollision(*Track1.TTrack, *Track2.TTrack, MinClearance.d = 0.0)

EndDeclareModule
  
Module TRACKd
  EnableExplicit  
  ; 1. PHYSICAL TRACK HIT-TESTING (Selection & Hovering)
  Procedure.i Track_IsMouseOver(*Track.TTrack, *MousePt.VECd::TPoint2D)
    Protected.d HalfWidth = *Track\Width * 0.5
    
    ; A thick track is mathematically a capsule around its centerline
    ProcedureReturn M2Dd::Capsule_IsPointInside(*MousePt, @*Track\PtA, @*Track\PtB, HalfWidth)
  EndProcedure
  
  ; 2. PHYSICAL TRACK-TO-TRACK COLLISION (The Ultimate DRC Short-Circuit Check)
  Procedure.i Track_CheckCollision1(*Track1.TTrack, *Track2.TTrack)
    Protected.d CombinedClearance
    
    ; Layer verification: tracks on different copper layers cannot short-circuit
    If *Track1\Layer <> *Track2\Layer
      ProcedureReturn #False
    EndIf
    
    ; Calculate the minimum safety distance allowed between the two unsheathed centerlines
    CombinedClearance = (*Track1\Width * 0.5) + (*Track2\Width * 0.5)
    
    ; Check if the closest point between the two track paths violates the copper boundary.
    ; To do this, we measure the clearance from Track2's endpoints to Track1's capsule shield.
    If M2Dd::Capsule_PointDistance(@*Track2\PtA, @*Track1\PtA, @*Track1\PtB, CombinedClearance) = 0.0 Or
       M2Dd::Capsule_PointDistance(@*Track2\PtB, @*Track1\PtA, @*Track1\PtB, CombinedClearance) = 0.0
      ProcedureReturn #True ; DRC ALARM: Physical copper violation detected!
    EndIf
    
    ProcedureReturn #False ; Clear: Tracks respect safety boundaries
  EndProcedure
  
  ; ===========================================================================
  ; CAD : GEOMETRIC GENERATION INTERFACE (TRACK FACTORY)
  ; ===========================================================================
  Procedure.i Track_Create(*NewTrack.TTrack, Id.i, NetId.i, StartX.d, StartY.d, EndX.d, EndY.d, Width.d, Layer.i)
    ; ===========================================================================
    ; CAD APPLICATION CONTEXT & USAGE:
    ; ===========================================================================
    ; 1. OBJECT FACTORY & SANITIZATION STAGE:
    ;    Acts as the primary initialization gate for creating physical trace layers. 
    ;    It enforces strict structural integrity by blocking degenerate entries, 
    ;    such as traces with zero width or overlapping start/end vertices, which 
    ;    would cause mathematical instabilities inside the DRC engine.
    ;
    ; 2. NETLIST & GRAPHICS INTERACTION PRIMITIVE:
    ;    Standardizes how the user interface generates trace nodes during live routing. 
    ;    It binds absolute world coordinates instantly to the logical net structure, 
    ;    preparing the object for downstream viewport rendering and analytical clipping.
    ; ===========================================================================
    Protected.d dx, dy
    
    ; Validate clearance parameters
    If Width <= 0.0
      ProcedureReturn #False
    EndIf
    
    ; Check for degenerate geometry (zero-length protection)
    dx = EndX - StartX
    dy = EndY - StartY
    If (dx * dx + dy * dy) = 0.0
      ProcedureReturn #False ; A trace must have a physical length
    EndIf
    
    ; Populate the structural properties of the physical trace
    *NewTrack\Id    = Id
    *NewTrack\NetId = NetId
    *NewTrack\PtA\x = StartX
    *NewTrack\PtA\y = StartY
    *NewTrack\PtB\x = EndX
    *NewTrack\PtB\y = EndY
    *NewTrack\Width = Width
    *NewTrack\Layer = Layer
    
    ProcedureReturn #True
  EndProcedure

  ; ===========================================================================
  ; CAD: GEOMETRIC TRANSFER FUNCTION (STROKE-TO-POLYGON CONVERTER)
  ; ===========================================================================
  
  Procedure.i Track_To_Polygon(*OutPoly.TTrackPolygon, *Track.TTrack)
    ; ===========================================================================
    ; CAD APPLICATION CONTEXT & USAGE:
    ; ===========================================================================
    ; 1. STRUCTURAL GEOMETRY TRANSFER INTERFACE:
    ;    Acts as the analytical converter that transforms an abstract, zero-width 
    ;    logical track path (`TTrack`) into a fully defined, solid 2D bounding 
    ;    polygon (`TTrackPolygon`). This is essential for manufacturing exports 
    ;    such as Gerber apertures, CNC isolation milling paths, and DXF HULL geometry.
    ;
    ; 2. VECTOR STROKE TO SHAPE CONVERSION:
    ;    While rendering engines simulate thickness using pixel shading, this routine 
    ;    materializes the actual physical volume of the copper. It provides the 
    ;    exact vertex data needed to pass thick traces into heavy geometric sub-systems 
    ;    like ray-casters, arbitrary area clippers, and complex mesh triangulators.
    ; ===========================================================================
    Protected.d dx, dy, length, nx, ny, halfWidth
    
    halfWidth = *Track\Width * 0.5
    
    ; Calculate direction vector of the track centerline
    dx = *Track\PtB\x - *Track\PtA\x
    dy = *Track\PtB\y - *Track\PtA\y
    
    length = Sqr(dx*dx + dy*dy)
    
    ; Prevent calculation if the track segment has zero length
    If length = 0.0
      ProcedureReturn #False
    EndIf
    
    ; Calculate the normalized perpendicular normal vector (pointing right)
    nx = dy / length
    ny = -dx / length
    
    ; --- Transfer Step: Generate the 4 corners of the solid copper rectangle ---
    
    ; Corner 1: Top-Left (Shifted left from Start Point A)
    *OutPoly\Vertex[0]\x = *Track\PtA\x - nx * halfWidth
    *OutPoly\Vertex[0]\y = *Track\PtA\y - ny * halfWidth
    
    ; Corner 2: Top-Right (Shifted left from End Point B)
    *OutPoly\Vertex[1]\x = *Track\PtB\x - nx * halfWidth
    *OutPoly\Vertex[1]\y = *Track\PtB\y - ny * halfWidth
    
    ; Corner 3: Bottom-Right (Shifted right from End Point B)
    *OutPoly\Vertex[2]\x = *Track\PtB\x + nx * halfWidth
    *OutPoly\Vertex[2]\y = *Track\PtB\y + ny * halfWidth
    
    ; Corner 4: Bottom-Left (Shifted right from Start Point A)
    *OutPoly\Vertex[3]\x = *Track\PtA\x + nx * halfWidth
    *OutPoly\Vertex[3]\y = *Track\PtA\y + ny * halfWidth
    
    ProcedureReturn #True
  EndProcedure
  
  ; ===========================================================================
  ; CAD : INTERACTIVE SNAPPING INTERFACE (TRACK-TO-EDGE SNAPPER)
  ; ===========================================================================
  
  Procedure.i Track_SnapToEdge(*OutPt.VECd::TPoint2D, *Pt.VECd::TPoint2D, *Track.TTrack)
    ; ===========================================================================
    ; CAD APPLICATION CONTEXT & USAGE:
    ; ===========================================================================
    ; 1. PHYSICAL TRACE BORDER SNAPPING:
    ;    Essential for micro-alignment and precision sketching. While classic wireframe 
    ;    snappers lock strictly onto the abstract, invisible centerline path of a trace, 
    ;    this procedure projects the coordinates onto the actual physical volumetric 
    ;    outer copper hull, matching exactly where the mask layer boundary sits.
    ;
    ; 2. BUNDLE ROUTING & T-JUNCTION ANCHORING:
    ;    Enables operators to snap and attach secondary interconnect lines, mechanical 
    ;    shield brackets, or architectural partition structures flush and parallel against 
    ;    the real physical outer casing profile of a heavy trace, ensuring gap-free 
    ;    boundary junctions across the layout canvas.
    ; ===========================================================================
    
    Protected.d dx, dy, length, nx, ny, halfWidth
    Protected NearPtA.VECd::TPoint2D, NearPtB.VECd::TPoint2D
    Protected.d distASq, distBSq
    
    ; Clear output coordinates
    *OutPt\x = 0.0 : *OutPt\y = 0.0
    
    halfWidth = *Track\Width * 0.5
    
    ; Calculate the direction vector of the track centerline
    dx = *Track\PtB\x - *Track\PtA\x
    dy = *Track\PtB\y - *Track\PtA\y
    length = Sqr(dx*dx + dy*dy)
    
    ; Prevent calculation if the track segment has zero length
    If length = 0.0
      ProcedureReturn #False
    EndIf
    
    ; Calculate the normalized perpendicular normal vector (pointing right)
    nx = dy / length
    ny = -dx / length
    
    ; Step 1: Project the test point onto the uninflected track center axis line
    Protected CenterNear.VECd::TPoint2D
    M2Dd::Line_PointNear(@CenterNear, *Pt, @*Track\PtA, @*Track\PtB)
    
    ; Step 2: Extrapolate the exact parallel outer left and right border coordinates
    NearPtA\x = CenterNear\x - nx * halfWidth
    NearPtA\y = CenterNear\y - ny * halfWidth
    
    NearPtB\x = CenterNear\x + nx * halfWidth
    NearPtB\y = CenterNear\y + ny * halfWidth
    
    ; Step 3: Use high-speed squared distance checking to see which boundary line is closer
    dx = *Pt\x - NearPtA\x : dy = *Pt\y - NearPtA\y
    distASq = dx*dx + dy*dy
    
    dx = *Pt\x - NearPtB\x : dy = *Pt\y - NearPtB\y
    distBSq = dx*dx + dy*dy
    
    ; Step 4: Lock the snap point onto the absolute closer physical copper edge
    If distASq < distBSq
      *OutPt\x = NearPtA\x
      *OutPt\y = NearPtA\y
    Else
      *OutPt\x = NearPtB\x
      *OutPt\y = NearPtB\y
    EndIf
    
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i Track_CheckCollision(*Track1.TTrack, *Track2.TTrack, MinClearance.d = 0.0)
    Protected.d RequiredDistance, ActualDistance
  
    ; 1. Layer verification: Tracks on different copper layers cannot short-circuit
    If *Track1\Layer <> *Track2\Layer
      ProcedureReturn #False
    EndIf
  
    ; 2. Calculate minimum required center-to-center distance (copper radii + DRC clearance)
    RequiredDistance = (*Track1\Width * 0.5) + (*Track2\Width * 0.5) + MinClearance
  
    ; 3. Compute true segment-to-segment distance across the entire track length
    ActualDistance = M2Dd::LineSegments_Distance(@*Track1\PtA, @*Track1\PtB, @*Track2\PtA, @*Track2\PtB)
  
    ; 4. Trigger DRC alarm if physical copper hulls touch or violate clearance threshold
    If ActualDistance < RequiredDistance
      ProcedureReturn #True ; DRC ALARM: Copper collision or clearance violation!
    EndIf
  
    ProcedureReturn #False ; Clear: Tracks respect safety boundaries
  EndProcedure
   
  ;- ----------------------------------------------------------------------
  ;- Application Interaction Functions
  ;- ----------------------------------------------------------------------
  
  ; Inside your mouse loop while dragging a track:
  ; If IsRouting
  ;   Protected SnappedMouse.TPoint2D
  ;   
  ;   ; Force mouse coordinates into the 45-degree raster relative to the track start point
  ;   CADf::Track_Constraint45(@SnappedMouse, @ActiveTrack\PtA, @MousePt)
  ;   
  ;   ; Now pass the snapped point to your preview rendering and DRC checks!
  ;   ActiveTrack\PtB\x = SnappedMouse\x
  ;   ActiveTrack\PtB\y = SnappedMouse\y
  ; EndIf
  
  Procedure.i Track_Constraint45(*OutPt.VECd::TPoint2D, *StartPt.VECd::TPoint2D, *MousePt.VECd::TPoint2D)
    ; ===========================================================================
    ; CAD HANDBOOK CONTEXT & USAGE:
    ; ===========================================================================
    ; 1. ANGLING ENFORCEMENT & INTERACTIVE ROUTING STEERING:
    ;    The primary interface controller for enforcing professional layout habits. 
    ;    As the user drags a new track across the canvas, this function filters 
    ;    the raw mouse delta, instantly locking the track vector into clean, 
    ;    geometric 45-degree or 90-degree paths.
    ;
    ; 2. SIGNAL INTEGRITY & CLEAN SCHEMATICS ENFORCEMENT:
    ;    Crucial for electrical CAD to eliminate unstable, arbitrary trace slants 
    ;    which cause impedance mismatches, and vital for architectural layouts 
    ;    to guarantee perfectly square wall corners and parallel partitions.
    ; ===========================================================================
    Protected.d dx, dy, length, angle, snappedAngle
    
    ; Clear output coordinates
    *OutPt\x = *StartPt\x
    *OutPt\y = *StartPt\y
    
    ; Calculate the raw vector from the starting anchor to the current mouse position
    dx = *MousePt\x - *StartPt\x
    dy = *MousePt\y - *StartPt\y
    length = Sqr(dx*dx + dy*dy)
    
    ; If the mouse is exactly on the start point, the direction is undefined
    If length = 0.0
      ProcedureReturn #True
    EndIf
    
    ; Get the absolute polar angle of the mouse vector
    angle = ATan2(dx, dy)
    
    ; --- Snapping Stage: Round the angle to the nearest 45-degree interval (PI / 4) ---
    ; (#PI / 4.0 = 0.7853981)
    snappedAngle = Round(angle / (#PI * 0.25), #PB_Round_Nearest) * (#PI * 0.25)
    
    ; --- Re-projection Stage: Extrapolate the new constrained world coordinates ---
    *OutPt\x = *StartPt\x + length * Cos(snappedAngle)
    *OutPt\y = *StartPt\y + length * Sin(snappedAngle)
    
    ProcedureReturn #True
  EndProcedure
EndModule
; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 291
; FirstLine = 287
; Folding = --
; EnableXP
; DPIAware