; ===========================================================================
; FILE   : PbFw_Module_CDT2D.pb
; NAME   : Constrained 2D Polygon & Hole Triangulator [CDT2D::]
; DESC   : Tessellates arbitrary concave 2D polygons containing multiple
; DESC   : interior holes into clean, non-overlapping triangle meshes.
; DESC   : Built on top of Delau:: (S-Hull) and M2Dd:: (Polygon Containment).
;
; SOURCES:
;   Computational Geometry in C - Joseph O'Rourke
;   S-Hull Radial Propagation Algorithm - Dr. David Sinclair
;   Constrained Delaunay Triangulation (Edge-Flipping & Ray-Casting Filter)
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/12/04
; VERSION  :  0.5 Developer Version
; COMPILER :  PureBasic 6.0+
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog:
;
; 2026/12/04 S.Maag : Initial implementation combining Delau:: S-Hull meshing,
;                     convex-quad edge enforcement, and M2Dd:: centroid filtering
;
;}
;{ TODO:
;  - Optional Steiner-point insertion for ultra-long boundary edges
;}
; ===========================================================================
; ALGORITHM & CAD APPLICATION CONTEXT:
; ===========================================================================
; Standard unconstrained Delaunay triangulation always meshes the entire
; convex hull of a point cloud, filling in concave cutouts and interior
; holes. This module transforms unconstrained Delaunay output into a true
; constrained polygon mesh in three deterministic steps:
;
; 1. UNCONSTRAINED S-HULL TRIANGULATION (Delau::triangulate):
;    - Merges all outer boundary vertices and interior hole loop vertices into
;      a unified 2D point cloud and generates an initial Delaunay mesh.
;
; 2. BOUNDARY & HOLE EDGE ENFORCEMENT (_EnforceConstraintEdge):
;    - Verifies that every segment of the outer contour and all interior hole
;      loops exists as an actual topological edge in the mesh.
;    - Any crossing triangulation diagonals are iteratively flipped across
;      convex quads until all boundary edges are strictly preserved.
;
; 3. POST-TRIANGULATION CENTROID FILTERING (M2Dd::Polygon_IsPointInside):
;    - Evaluates the geometric center (centroid) of every generated triangle
;      against the input contours using even-odd ray-casting:
;      * Triangles whose centroid lies OUTSIDE OuterLoop are discarded
;        (removes convex-hull bridging across concave notches).
;      * Triangles whose centroid lies INSIDE any Hole loop are discarded
;        (carves out mounting holes, slots, and interior board cutouts).
;
; 4. WINDING ORDER & TOPOLOGY RULES (SOLID SHELL VS. INTERIOR HOLE):
;    - In CAD / CAM / STEP / Gerber geometry, loop classification follows two
;      complementary rules:
;      a) Explicit Topological Role (STEP FACE_OUTER_BOUND vs. FACE_BOUND):
;         STEP BRep faces explicitly tag the primary boundary as FACE_OUTER_BOUND
;         (solid material) and any inner cutouts as FACE_BOUND (voids/holes).
;      b) Signed Area / Winding-Order Rule (DXF / Gerber / OpenGL):
;         * Counter-Clockwise (CCW, positive signed area) = Solid Outer Shell
;         * Clockwise (CW, negative signed area)          = Interior Hole / Void
;      c) Even-Odd Containment Rule (Nested Islands):
;         Any contour enclosed an odd number of times (1, 3, ...) is a hole/void;
;         any contour enclosed an even number of times (0, 2, ...) is solid
;         material (e.g., an isolated copper island inside a cutout void).
;    - Note: CDT_TriangulatePolygon uses even-odd ray-casting on centroids, so
;      it works reliably regardless of whether input loops are CW or CCW.
;
; 5. ECAD / 3D STEP VIEWER USE CASES:
;    - Planar STEP Face Tessellation: Converts flat STEP faces (ADVANCED_FACE)
;      with multiple circular or polygonal cutouts into clean 3D render meshes.
;    - PCB Copper Pour & Board Outline Meshing: Triangulates complex board
;      shapes with drill holes, slots, and anti-pad clearances for 3D previews.
; ===========================================================================

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

XIncludeFile "PbFw_Module_M2Dd.pb"     ; M2Dd::     2D CAD Geometry Engine (already includes VECd::)
XIncludeFile "PbFw_Module_Delaunay.pb" ; Delau::    2D Delaunay Triangulation Engine

DeclareModule CDT2D

  EnableExplicit
  UseModule VECd

  ; ===========================================================================
  ; CLOSED POLYGON LOOP STRUCTURE (OUTER BOUNDARY OR INTERIOR HOLE)
  ; ===========================================================================
  Structure TPolyLoop
    List Pts.TPoint2D()
  EndStructure

  ; ===========================================================================
  ; OUTPUT 2D MESH TRIANGLE STRUCTURE
  ; ===========================================================================
  Structure TMeshTriangle2D
    PtA.TPoint2D
    PtB.TPoint2D
    PtC.TPoint2D
  EndStructure

  ; --- Public API Declarations ---
  Declare.i CDT_TriangulatePolygon(List OuterLoop.TPoint2D(), List Holes.TPolyLoop(), List OutTriangles.TMeshTriangle2D())

EndDeclareModule

Module CDT2D

  EnableExplicit

  Procedure _EnforceConstraintEdge(*pc.Delau::Triangulation, *pA.Delau::Point2DPC, *pB.Delau::Point2DPC)
    Protected NewList *crossingEdges.Delau::Edge2D()
    Protected *e.Delau::Edge2D, *p0.Delau::Point2DPC, *p1.Delau::Point2DPC
    Protected.TPoint2D a1, b1, a2, b2, hit
    Protected guard.i = 0

    ForEach *pA\edges()
      If *pA\edges()\p[0] = *pB Or *pA\edges()\p[1] = *pB : ProcedureReturn #True : EndIf
    Next

    a1\x = *pA\x : a1\y = *pA\y
    b1\x = *pB\x : b1\y = *pB\y

    ForEach *pc\edges()
      *e  = @*pc\edges()
      *p0 = *e\p[0] : *p1 = *e\p[1]
      If *p0 = *pA Or *p0 = *pB Or *p1 = *pA Or *p1 = *pB : Continue : EndIf
      a2\x = *p0\x : a2\y = *p0\y
      b2\x = *p1\x : b2\y = *p1\y
      If M2Dd::LineSegments_Intersect(@hit, @a1, @b1, @a2, @b2)
        AddElement(*crossingEdges()) : *crossingEdges() = *e
      EndIf
    Next

    While ListSize(*crossingEdges()) > 0 And guard < 2000
      guard + 1
      FirstElement(*crossingEdges())
      *e = *crossingEdges()
      DeleteElement(*crossingEdges())
      If *e\t[0] = 0 Or *e\t[1] = 0 : Continue : EndIf

      Protected *opp0.Delau::Point2DPC = 0, *opp1.Delau::Point2DPC = 0, idx0.i, idx1.i, k.i
      For k = 0 To 2
        If *e\t[0]\p[k] <> *e\p[0] And *e\t[0]\p[k] <> *e\p[1] : *opp0 = *e\t[0]\p[k] : idx0 = k : EndIf
        If *e\t[1]\p[k] <> *e\p[0] And *e\t[1]\p[k] <> *e\p[1] : *opp1 = *e\t[1]\p[k] : idx1 = k : EndIf
      Next
      If *opp0 = 0 Or *opp1 = 0 : Continue : EndIf

      If Delau::isRightHand(*opp0, *e\p[0], *opp1) <> Delau::isRightHand(*opp0, *e\p[1], *opp1)
        For k = 0 To 1
          ForEach *e\p[k]\edges()
            If *e\p[k]\edges() = *e : DeleteElement(*e\p[k]\edges()) : Break : EndIf
          Next
        Next
        *e\p[0] = *opp0 : AddElement(*opp0\edges()) : *opp0\edges() = *e
        *e\p[1] = *opp1 : AddElement(*opp1\edges()) : *opp1\edges() = *e
        *e\t[0]\p[(idx0 + 2) % 3] = *opp1
        *e\t[1]\p[(idx1 + 2) % 3] = *opp0

        Protected *e0.Delau::Edge2D = *e\t[1]\e[(idx1 + 2) % 3]
        Protected *e1.Delau::Edge2D = *e\t[0]\e[(idx0 + 2) % 3]
        *e\t[0]\e[(idx0 + 1) % 3] = *e0
        *e\t[1]\e[(idx1 + 1) % 3] = *e1
        *e\t[0]\e[(idx0 + 2) % 3] = *e
        *e\t[1]\e[(idx1 + 2) % 3] = *e

        For k = 0 To 1
          If *e0\t[k] = *e\t[1] : *e0\t[k] = *e\t[0] : EndIf
          If *e1\t[k] = *e\t[0] : *e1\t[k] = *e\t[1] : EndIf
        Next

        If *opp0 <> *pA And *opp0 <> *pB And *opp1 <> *pA And *opp1 <> *pB
          a2\x = *opp0\x : a2\y = *opp0\y
          b2\x = *opp1\x : b2\y = *opp1\y
          If M2Dd::LineSegments_Intersect(@hit, @a1, @b1, @a2, @b2)
            AddElement(*crossingEdges()) : *crossingEdges() = *e
          EndIf
        EndIf
      Else
        AddElement(*crossingEdges()) : *crossingEdges() = *e
      EndIf
    Wend
    ProcedureReturn #True
  EndProcedure

  Procedure.i CDT_TriangulatePolygon(List OuterLoop.TPoint2D(), List Holes.TPolyLoop(), List OutTriangles.TMeshTriangle2D())
    ; ======================================================================
    ; NAME: CDT_TriangulatePolygon
    ; DESC: Tessellates a concave 2D polygon with optional interior holes into valid triangles.
    ; VAR(List OuterLoop.TPoint2D()):          Closed outer boundary loop vertices
    ; VAR(List Holes.TPolyLoop()):             Optional linked list of interior hole loops
    ; VAR(List OutTriangles.TMeshTriangle2D()): Output list populated with valid mesh triangles
    ; RET.i: Number of valid triangles generated (0 on invalid input)
    ; ======================================================================
    ClearList(OutTriangles())
    Protected outerCnt.i = ListSize(OuterLoop())
    If outerCnt < 3 : ProcedureReturn 0 : EndIf

    Protected totalPts.i = outerCnt
    ForEach Holes()
      totalPts + ListSize(Holes()\Pts())
    Next

    Protected pc.Delau::Triangulation
    pc\n = totalPts
    ReDim pc\points(totalPts - 1)

    ; 1. Load outer loop and hole vertices into Delaunay point cloud
    Protected idx.i = 0, i.i, hStart.i, hCnt.i
    ForEach OuterLoop()
      pc\points(idx)\x = OuterLoop()\x : pc\points(idx)\y = OuterLoop()\y
      idx + 1
    Next
    ForEach Holes()
      ForEach Holes()\Pts()
        pc\points(idx)\x = Holes()\Pts()\x : pc\points(idx)\y = Holes()\Pts()\y
        idx + 1
      Next
    Next

    If Not Delau::triangulate(@pc, 0) : ProcedureReturn 0 : EndIf

    ; 2. Enforce all outer boundary and interior hole edges
    For i = 0 To outerCnt - 1
      _EnforceConstraintEdge(@pc, @pc\points(i), @pc\points((i + 1) % outerCnt))
    Next
    hStart = outerCnt
    ForEach Holes()
      hCnt = ListSize(Holes()\Pts())
      For i = 0 To hCnt - 1
        _EnforceConstraintEdge(@pc, @pc\points(hStart + i), @pc\points(hStart + ((i + 1) % hCnt)))
      Next
      hStart + hCnt
    Next

    ; 3. Filter triangles: keep only those inside OuterLoop AND outside all Holes
    Protected.TPoint2D triA, triB, triC, centroid
    Protected insideHole.i
    ForEach pc\triangles()
      triA\x = pc\triangles()\p[0]\x : triA\y = pc\triangles()\p[0]\y
      triB\x = pc\triangles()\p[1]\x : triB\y = pc\triangles()\p[1]\y
      triC\x = pc\triangles()\p[2]\x : triC\y = pc\triangles()\p[2]\y
      M2Dd::Triangle_Center(@centroid, @triA, @triB, @triC)

      If M2Dd::Polygon_IsPointInside(@centroid, OuterLoop())
        insideHole = #False
        ForEach Holes()
          If M2Dd::Polygon_IsPointInside(@centroid, Holes()\Pts())
            insideHole = #True : Break
          EndIf
        Next
        If Not insideHole
          AddElement(OutTriangles())
          OutTriangles()\PtA = triA : OutTriangles()\PtB = triB : OutTriangles()\PtC = triC
        EndIf
      EndIf
    Next

    Delau::clearTriangulation(@pc)
    ProcedureReturn ListSize(OutTriangles())
  EndProcedure

EndModule

;- ----------------------------------------------------------------------
;- Unit-Test Suite
;- ----------------------------------------------------------------------
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("CDT2D Constrained Triangulation Test")
  PrintN("=== Running CDT2D Polygon & Hole Triangulation Tests ===")

  NewList PlateOuter.VECd::TPoint2D()
  NewList PlateHoles.CDT2D::TPolyLoop()
  NewList MeshTris.CDT2D::TMeshTriangle2D()

  ; 1. Define 100x100 Outer PCB Outline (Area = 10,000)
  AddElement(PlateOuter()) : PlateOuter()\x = 0.0   : PlateOuter()\y = 0.0
  AddElement(PlateOuter()) : PlateOuter()\x = 100.0 : PlateOuter()\y = 0.0
  AddElement(PlateOuter()) : PlateOuter()\x = 100.0 : PlateOuter()\y = 100.0
  AddElement(PlateOuter()) : PlateOuter()\x = 0.0   : PlateOuter()\y = 100.0

  ; 2. Define 20x20 Interior Cutout Hole at (40..60, 40..60) (Area = 400)
  AddElement(PlateHoles())
  AddElement(PlateHoles()\Pts()) : PlateHoles()\Pts()\x = 40.0 : PlateHoles()\Pts()\y = 40.0
  AddElement(PlateHoles()\Pts()) : PlateHoles()\Pts()\x = 60.0 : PlateHoles()\Pts()\y = 40.0
  AddElement(PlateHoles()\Pts()) : PlateHoles()\Pts()\x = 60.0 : PlateHoles()\Pts()\y = 60.0
  AddElement(PlateHoles()\Pts()) : PlateHoles()\Pts()\x = 40.0 : PlateHoles()\Pts()\y = 60.0

  ; 3. Run Constrained Triangulation with Hole Filtering
  Define triCount.i = CDT2D::CDT_TriangulatePolygon(PlateOuter(), PlateHoles(), MeshTris())

  ; 4. Sum individual triangle areas to verify hole was cleanly subtracted (Expected: 9,600.0)
  Define.d totalMeshArea = 0.0
  ForEach MeshTris()
    totalMeshArea + Abs(M2Dd::Triangle_Area(@MeshTris()\PtA, @MeshTris()\PtB, @MeshTris()\PtC))
  Next

  If triCount = 8 And Abs(totalMeshArea - 9600.0) < 0.001
    PrintN("[PASS] CDT_TriangulatePolygon (8 triangles, exact meshed area = " + StrD(totalMeshArea, 2) + ")")
  Else
    PrintN("[FAIL] CDT_TriangulatePolygon (Tris=" + Str(triCount) + ", Area=" + StrD(totalMeshArea, 2) + ")")
  EndIf

  PrintN("Press ENTER to exit...")
  Input()
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 66
; FirstLine = 37
; Folding = --
; EnableXP
; DPIAware