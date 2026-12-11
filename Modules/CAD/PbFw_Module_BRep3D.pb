; ===========================================================================
; FILE   : PbFw_Module_BRep3D.pb
; NAME   : Analytical 3D BRep Solid Geometry Model [BREP3D::]
; DESC   : Exact parametric Boundary Representation (BRep) data model storing
; DESC   : Solids, Closed Shells, Analytical Surfaces (Plane, Cylinder, Cone,
; DESC   : Sphere, Torus, B-Spline), and Curves independently of display meshes.
; COMPILER : PureBasic 6.0+
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/12/05
; VERSION  :  0.5 Developer Version
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

XIncludeFile "..\Math\PbFw_Module_M3Dd.pb" ; M3Dd::   3D Geometry Engine (includes VECd::)
XIncludeFile "..\Math\PbFw_Module_CDT2D.pb"; CDT2D::  Constrained 2D Polygon & Hole Triangulator
XIncludeFile "PbFw_Module_Mesh3D.pb"       ; MESH3D:: 3D Indexed CAD Mesh Container (includes SMAP:: & BVH3D::)

DeclareModule BREP3D

  EnableExplicit
  UseModule VECd
 
  ; --- Analytical Surface & Curve Enumerations ---
  Enumeration eBRepSurfaceType
    #SurfUnknown = 0
    #SurfPlane
    #SurfCylinder
    #SurfCone
    #SurfSphere
    #SurfTorus
    #SurfBSpline
  EndEnumeration

  Enumeration eBRepCurveType
    #CurveUnknown = 0
    #CurveLine
    #CurveCircle
    #CurveEllipse
    #CurveBSpline
  EndEnumeration

  ; ===========================================================================
  ; LOCAL 3D PLACEMENT FRAME (STEP AXIS2_PLACEMENT_3D EQUIVALENT)
  ; ===========================================================================
  Structure TBRepPlacement
    Origin.TVector
    AxisX.TVector
    AxisY.TVector
    AxisZ.TVector
  EndStructure

  ; ===========================================================================
  ; ANALYTICAL 3D CURVE & TOPOLOGICAL EDGE
  ; ===========================================================================
  Structure TBRepEdge
    Id.i
    StepEntityId.i
    CurveType.i            ; #CurveLine, #CurveCircle, #CurveEllipse, #CurveBSpline
    StartVertIdx.i         ; Index into TBRepModel\Vertices()
    EndVertIdx.i           ; Index into TBRepModel\Vertices()
    Placement.TBRepPlacement
    RadiusX.d              ; Primary radius (Circle / Ellipse major radius)
    RadiusY.d              ; Secondary radius (Ellipse minor radius)
    Degree.i               ; B-Spline polynomial degree
    Array CtrlPts.TVector(0)
    Array Weights.d(0)
    Array Knots.d(0)
  EndStructure

  Structure TBRepOrientedEdge
    EdgeIdx.i              ; Index into TBRepModel\Edges()
    SameSense.i            ; #True = forward (.T.), #False = reversed (.F.)
  EndStructure

  Structure TBRepLoop
    IsOuter.i              ; #True = Outer solid shell, #False = Interior hole/void
    Array CoEdges.TBRepOrientedEdge(0)
  EndStructure

  ; ===========================================================================
  ; ANALYTICAL 3D SURFACE FACE (STEP ADVANCED_FACE EQUIVALENT)
  ; ===========================================================================
  Structure TBRepFace
    Id.i
    StepEntityId.i
    SolidIdx.i             ; Parent Solid index (e.g., IC Body vs. Pin #1)
    SurfaceType.i          ; #SurfPlane, #SurfCylinder, #SurfCone, #SurfSphere, #SurfTorus
    SameSense.i            ; Normal orientation relative to analytical surface normal
    Placement.TBRepPlacement
    Radius1.d              ; Primary radius (Cylinder/Sphere/Torus major radius)
    Radius2.d              ; Secondary radius (Torus minor radius)
    SemiAngle.d            ; Cone half-angle in radians
    ColorRGBA.l            ; Surface display color
    Array Loops.TBRepLoop(0)
  EndStructure

  ; ===========================================================================
  ; CLOSED SOLID BODY (E.G. IC PACKAGE BODY, INDIVIDUAL PIN, HEATSINK)
  ; ===========================================================================
  Structure TBRepSolid
    Id.i
    Name.s
    ColorRGBA.l
    Bounds.M3Dd::TAABB3D
    Array FaceIndices.i(0) ; Indices into TBRepModel\Faces()
  EndStructure

  ; ===========================================================================
  ; ROOT ANALYTICAL BREP CAD MODEL
  ; ===========================================================================
  Structure TBRepModel
    Name.s
    Bounds.M3Dd::TAABB3D
    Array Vertices.TVector(0)
    VertexCount.i
    Array Edges.TBRepEdge(0)
    EdgeCount.i
    Array Faces.TBRepFace(0)
    FaceCount.i
    Array Solids.TBRepSolid(0)
    SolidCount.i
  EndStructure

  ; --- Public API Declarations ---
  Declare.i BRep_Create(Name.s = "")
  Declare.i BRep_Destroy(*Model.TBRepModel)
  Declare.i BRep_AddVertex(*Model.TBRepModel, x.d, y.d, z.d)
  Declare.i BRep_AddSolid(*Model.TBRepModel, Name.s, ColorRGBA.l = $FFB8BCC4)
  Declare.i BRep_TessellateToMesh(*Model.TBRepModel, CircleSteps.i = 24)

EndDeclareModule

Module BREP3D

  EnableExplicit
  UseModule VECd
  ;UseModule M3Dd

  ;- ----------------------------------------------------------------------
  ;- Lifecycle & Builders
  ;- ----------------------------------------------------------------------

  Procedure.i BRep_Create(Name.s = "")
    Protected *Model.TBRepModel = AllocateStructure(TBRepModel)
    If *Model = 0 : ProcedureReturn 0 : EndIf
    *Model\Name = Name
    *Model\Bounds\MinPt\x =  1e30 : *Model\Bounds\MinPt\y =  1e30 : *Model\Bounds\MinPt\z =  1e30 : *Model\Bounds\MinPt\w = 1.0
    *Model\Bounds\MaxPt\x = -1e30 : *Model\Bounds\MaxPt\y = -1e30 : *Model\Bounds\MaxPt\z = -1e30 : *Model\Bounds\MaxPt\w = 1.0
    Dim *Model\Vertices(1023)
    Dim *Model\Edges(1023)
    Dim *Model\Faces(255)
    Dim *Model\Solids(15)
    ProcedureReturn *Model
  EndProcedure

   Procedure.i BRep_Destroy(*Model.TBRepModel)
    If *Model = 0 : ProcedureReturn #False : EndIf
    FreeStructure(*Model)
    ProcedureReturn #True
  EndProcedure

  Procedure.i BRep_AddVertex(*Model.TBRepModel, x.d, y.d, z.d)
    If *Model = 0 : ProcedureReturn -1 : EndIf
    Protected idx.i = *Model\VertexCount
    If idx > ArraySize(*Model\Vertices()) : ReDim *Model\Vertices(idx * 2) : EndIf
    With *Model\Vertices(idx)
      \x = x : \y = y : \z = z : \w = 1.0
    EndWith
    M3Dd::Box3D_ExpandPoint(@*Model\Bounds, @*Model\Vertices(idx))
    *Model\VertexCount + 1
    ProcedureReturn idx
  EndProcedure

  Procedure.i BRep_AddSolid(*Model.TBRepModel, Name.s, ColorRGBA.l = $FFB8BCC4)
    If *Model = 0 : ProcedureReturn -1 : EndIf
    Protected idx.i = *Model\SolidCount
    If idx > ArraySize(*Model\Solids()) : ReDim *Model\Solids(idx * 2) : EndIf
    With *Model\Solids(idx)
      \Id        = idx
      \Name      = Name
      \ColorRGBA = ColorRGBA
      Dim \FaceIndices(0)
    EndWith
    *Model\SolidCount + 1
    ProcedureReturn idx
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Analytical Edge & Surface Tessellator (BRep -> MESH3D Render View)
  ;- ----------------------------------------------------------------------

  Procedure _EvalEdgePts(*Model.TBRepModel, EdgeIdx.i, SameSense.i, List OutPts.TVector(), CircleSteps.i)
    ClearList(OutPts())
    If EdgeIdx < 0 Or EdgeIdx >= *Model\EdgeCount : ProcedureReturn : EndIf
    Protected *E.TBRepEdge = @*Model\Edges(EdgeIdx)
    Protected.TVector pA = *Model\Vertices(*E\StartVertIdx), pB = *Model\Vertices(*E\EndVertIdx)
    If Not SameSense : Swap pA, pB : EndIf

    If (*E\CurveType = #CurveCircle Or *E\CurveType = #CurveEllipse) And *E\RadiusX > 0.0
      Protected *Ax.TBRepPlacement = @*E\Placement
      Protected.d rX = *E\RadiusX, rY = *E\RadiusY
      If rY <= 0.0 : rY = rX : EndIf
      Protected.d dxA = pA\x - *Ax\Origin\x, dyA = pA\y - *Ax\Origin\y, dzA = pA\z - *Ax\Origin\z
      Protected.d dxB = pB\x - *Ax\Origin\x, dyB = pB\y - *Ax\Origin\y, dzB = pB\z - *Ax\Origin\z
      Protected.d a1 = ATan2((dxA * *Ax\AxisX\x + dyA * *Ax\AxisX\y + dzA * *Ax\AxisX\z) / rX, (dxA * *Ax\AxisY\x + dyA * *Ax\AxisY\y + dzA * *Ax\AxisY\z) / rY)
      Protected.d a2 = ATan2((dxB * *Ax\AxisX\x + dyB * *Ax\AxisX\y + dzB * *Ax\AxisX\z) / rX, (dxB * *Ax\AxisY\x + dyB * *Ax\AxisY\y + dzB * *Ax\AxisY\z) / rY)
      Protected.d sweep = a2 - a1
      
      If Point3D_Distance(@pA, @pB) <= 1e-9
        If SameSense : sweep = 2.0 * #PI : Else : sweep = -2.0 * #PI : EndIf
      ElseIf SameSense
        While sweep <= 0.0 : sweep + 2.0 * #PI : Wend
      Else
        While sweep >= 0.0 : sweep - 2.0 * #PI : Wend
      EndIf
      
      Protected steps.i = Int(Round(Abs(sweep) / (2.0 * #PI) * CircleSteps, #PB_Round_Up))
      If steps < 2 : steps = 2 : EndIf
      Protected i.i, ang.d, ca.d, sa.d
      For i = 0 To steps
        ang = a1 + (sweep * i / steps) : ca = rX * Cos(ang) : sa = rY * Sin(ang)
        AddElement(OutPts())
        OutPts()\x = *Ax\Origin\x + ca * *Ax\AxisX\x + sa * *Ax\AxisY\x
        OutPts()\y = *Ax\Origin\y + ca * *Ax\AxisX\y + sa * *Ax\AxisY\y
        OutPts()\z = *Ax\Origin\z + ca * *Ax\AxisX\z + sa * *Ax\AxisY\z
        OutPts()\w = 1.0
      Next
      ProcedureReturn
    EndIf

    AddElement(OutPts()) : OutPts() = pA
    AddElement(OutPts()) : OutPts() = pB
  EndProcedure
  
  Procedure _TessellateCylinderFace(*Model.TBRepModel, *F.TBRepFace, *Mesh.MESH3D::TMesh3D, MatId.i, CircleSteps.i)
  ; ======================================================================
  ; NAME: _TessellateCylinderFace
  ; DESC: Tessellates an analytical cylindrical BRep face (#SurfCylinder) into
  ;       3D quad strips (2 triangles per angular step) by projecting its boundary
  ;       loops onto the cylinder's local (angle, axial-height) parameter space.
  ; VAR(*Model.TBRepModel): Pointer to parent analytical BRep solid model
  ; VAR(*F.TBRepFace):      Pointer to the cylindrical TBRepFace (Radius1 > 0)
  ; VAR(*Mesh.MESH3D::TMesh3D): Target 3D mesh receiving vertices and triangles
  ; VAR(MatId.i):           Material index for this face
  ; VAR(CircleSteps.i):     Angular subdivision count for a full 360-degree cylinder
  ; RET: None
  ; ======================================================================
    If *F\Radius1 <= 0.0 : ProcedureReturn : EndIf
    Protected *Ax.TBRepPlacement = @*F\Placement
    Protected.d R = *F\Radius1
    Protected.d zMin = 1e30, zMax = -1e30, aMin = 1e30, aMax = -1e30
    Protected lIdx.i, eIdx.i, i.i, isFullCircle.i = #False
    NewList segPts.TPoint3D()

    ; 1. Sample boundary loops to determine axial height span [zMin..zMax] & angular sweep
    For lIdx = 0 To ArraySize(*F\Loops())
      For eIdx = 0 To ArraySize(*F\Loops(lIdx)\CoEdges())
        Protected edgeId.i = *F\Loops(lIdx)\CoEdges(eIdx)\EdgeIdx
        If edgeId >= 0 And edgeId < *Model\EdgeCount
          If *Model\Edges(edgeId)\CurveType = #CurveCircle And Point3D_Distance(@*Model\Vertices(*Model\Edges(edgeId)\StartVertIdx), @*Model\Vertices(*Model\Edges(edgeId)\EndVertIdx)) <= 1e-9
            isFullCircle = #True
          EndIf
        EndIf
        _EvalEdgePts(*Model, edgeId, *F\Loops(lIdx)\CoEdges(eIdx)\SameSense, segPts(), CircleSteps)
        ForEach segPts()
          Protected.d dx = segPts()\x - *Ax\Origin\x, dy = segPts()\y - *Ax\Origin\y, dz = segPts()\z - *Ax\Origin\z
          Protected.d h  = dx * *Ax\AxisZ\x + dy * *Ax\AxisZ\y + dz * *Ax\AxisZ\z
          Protected.d u  = dx * *Ax\AxisX\x + dy * *Ax\AxisX\y + dz * *Ax\AxisX\z
          Protected.d v  = dx * *Ax\AxisY\x + dy * *Ax\AxisY\y + dz * *Ax\AxisY\z
          Protected.d ang = ATan2(u, v)
          If h < zMin : zMin = h : EndIf
          If h > zMax : zMax = h : EndIf
          If ang < aMin : aMin = ang : EndIf
          If ang > aMax : aMax = ang : EndIf
        Next
      Next
    Next

    If zMax <= zMin + 1e-9 : ProcedureReturn : EndIf
    If isFullCircle : aMin = 0.0 : aMax = 2.0 * #PI : EndIf
    Protected.d sweep = aMax - aMin
    If sweep <= 1e-9 : sweep = 2.0 * #PI : EndIf

    Protected steps.i = Int(Round(sweep / (2.0 * #PI) * CircleSteps, #PB_Round_Up))
    If steps < 3 : steps = 3 : EndIf

    ; 2. Generate bottom and top vertex rings on the analytical cylinder surface
    Protected Dim hBot.q(steps)
    Protected Dim hTop.q(steps)
    Protected.d theta, ca, sa, bx, by, bz

    For i = 0 To steps
      theta = aMin + (sweep * i / steps)
      ca = R * Cos(theta) : sa = R * Sin(theta)
      bx = *Ax\Origin\x + ca * *Ax\AxisX\x + sa * *Ax\AxisY\x
      by = *Ax\Origin\y + ca * *Ax\AxisX\y + sa * *Ax\AxisY\y
      bz = *Ax\Origin\z + ca * *Ax\AxisX\z + sa * *Ax\AxisY\z

      hBot(i) = MESH3D::Mesh_AddVertex(*Mesh, bx + zMin * *Ax\AxisZ\x, by + zMin * *Ax\AxisZ\y, bz + zMin * *Ax\AxisZ\z)
      hTop(i) = MESH3D::Mesh_AddVertex(*Mesh, bx + zMax * *Ax\AxisZ\x, by + zMax * *Ax\AxisZ\y, bz + zMax * *Ax\AxisZ\z)
    Next

    ; 3. Emit quad strip triangles respecting outward (pin) vs. inward (drill hole) winding
    For i = 0 To steps - 1
      If *F\SameSense
        MESH3D::Mesh_AddTriangle(*Mesh, hBot(i), hBot(i + 1), hTop(i + 1), *F\StepEntityId, MatId)
        MESH3D::Mesh_AddTriangle(*Mesh, hBot(i), hTop(i + 1), hTop(i),     *F\StepEntityId, MatId)
      Else
        MESH3D::Mesh_AddTriangle(*Mesh, hBot(i), hTop(i + 1), hBot(i + 1), *F\StepEntityId, MatId)
        MESH3D::Mesh_AddTriangle(*Mesh, hBot(i), hTop(i),     hTop(i + 1), *F\StepEntityId, MatId)
      EndIf
    Next
  EndProcedure

  Procedure.i BRep_TessellateToMesh(*Model.TBRepModel, CircleSteps.i = 24)
    ; ======================================================================
    ; NAME: BRep_TessellateToMesh
    ; DESC: Tessellates all analytical BRep faces (Planar with holes & Cylindrical)
    ;       into a baked MESH3D::TMesh3D render & ray-picking container.
    ; VAR(*Model.TBRepModel): Pointer to analytical BRep solid model
    ; VAR(CircleSteps.i):     Angular resolution for curved edges and cylinders
    ; RET.i: Pointer to a baked MESH3D::TMesh3D object, or 0 on failure
    ; ======================================================================
    If *Model = 0 Or *Model\FaceCount < 1 : ProcedureReturn 0 : EndIf
    Protected *Mesh.MESH3D::TMesh3D = MESH3D::Mesh_Create(*Model\Name, *Model\VertexCount * 2, *Model\FaceCount * 4)
    If *Mesh = 0 : ProcedureReturn 0 : EndIf

    Protected fIdx.i, lIdx.i, eIdx.i, matId.i, i.i
    Protected Plane.TPlane3D, Orig.TVector, AxU.TVector, AxV.TVector, pt2D.TPoint2D
    Protected.TVector vA, vB, vC
    Protected.q hA, hB, hC

    For fIdx = 0 To *Model\FaceCount - 1
      Protected *F.TBRepFace = @*Model\Faces(fIdx)
      matId = MESH3D::Mesh_AddMaterial(*Mesh, "FaceMat_" + Str(fIdx), *F\ColorRGBA)

      If *F\SurfaceType = #SurfPlane
        Plane\a = *F\Placement\AxisZ\x : Plane\b = *F\Placement\AxisZ\y : Plane\c = *F\Placement\AxisZ\z
        Plane\d = -(Plane\a * *F\Placement\Origin\x + Plane\b * *F\Placement\Origin\y + Plane\c * *F\Placement\Origin\z)
        If Not *F\SameSense : Plane\a = -Plane\a : Plane\b = -Plane\b : Plane\c = -Plane\c : Plane\d = -Plane\d : EndIf
        Plane3D_GetBasis(@Plane, @Orig, @AxU, @AxV)

        NewList Outer2D.TPoint2D()
        NewList Holes2D.CDT2D::TPolyLoop()
        NewList segPts.TVector()

        For lIdx = 0 To ArraySize(*F\Loops())
          If *F\Loops(lIdx)\IsOuter
            For eIdx = 0 To ArraySize(*F\Loops(lIdx)\CoEdges())
              _EvalEdgePts(*Model, *F\Loops(lIdx)\CoEdges(eIdx)\EdgeIdx, *F\Loops(lIdx)\CoEdges(eIdx)\SameSense, segPts(), CircleSteps)
              ForEach segPts()
                Plane3D_ProjectTo2D(@pt2D, @segPts(), @Orig, @AxU, @AxV)
                AddElement(Outer2D()) : Outer2D() = pt2D
              Next
            Next
          Else
            AddElement(Holes2D())
            For eIdx = 0 To ArraySize(*F\Loops(lIdx)\CoEdges())
              _EvalEdgePts(*Model, *F\Loops(lIdx)\CoEdges(eIdx)\EdgeIdx, *F\Loops(lIdx)\CoEdges(eIdx)\SameSense, segPts(), CircleSteps)
              ForEach segPts()
                Plane3D_ProjectTo2D(@pt2D, @segPts(), @Orig, @AxU, @AxV)
                AddElement(Holes2D()\Pts()) : Holes2D()\Pts() = pt2D
              Next
            Next
          EndIf
        Next

        NewList Tris2D.CDT2D::TMeshTriangle2D()
        If CDT2D::CDT_TriangulatePolygon(Outer2D(), Holes2D(), Tris2D()) > 0
          ForEach Tris2D()
            M3Dd::Plane3D_UnprojectTo3D(@vA, @Tris2D()\PtA, @Orig, @AxU, @AxV)
            M3Dd::Plane3D_UnprojectTo3D(@vB, @Tris2D()\PtB, @Orig, @AxU, @AxV)
            M3Dd::Plane3D_UnprojectTo3D(@vC, @Tris2D()\PtC, @Orig, @AxU, @AxV)
            hA = MESH3D::Mesh_AddVertex(*Mesh, vA\x, vA\y, vA\z)
            hB = MESH3D::Mesh_AddVertex(*Mesh, vB\x, vB\y, vB\z)
            hC = MESH3D::Mesh_AddVertex(*Mesh, vC\x, vC\y, vC\z)
            MESH3D::Mesh_AddTriangle(*Mesh, hA, hB, hC, *F\StepEntityId, matId)
          Next
        EndIf
        
      ElseIf *F\SurfaceType = #SurfCylinder
        _TessellateCylinderFace(*Model, *F, *Mesh, matId, CircleSteps)
      EndIf
    Next

    MESH3D::Mesh_BakeForGPU(*Mesh, #True)
    ProcedureReturn *Mesh
  EndProcedure

EndModule

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 18
; Folding = --
; EnableXP
; DPIAware