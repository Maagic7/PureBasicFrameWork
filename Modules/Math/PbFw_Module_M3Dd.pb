; ===========================================================================
; FILE : PbFw_Module_M3Dd.pb
; NAME : Math 3D Geometry Engine [M3Dd::]
; DESC : Double precision float 3D CAD Geometry & Ray-Picking Engine
; COMPILER : PureBasic 6.0+
; SOURCES: 
;  - Philip J. Schneider & David H. Eberly – Geometric Tools for Computer Graphics
;  - Christer Ericson – Real-Time Collision Detection
;  - https://www.geometrictools.com
;  - https://gamemath.com
; ===========================================================================

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------
XIncludeFile "..\PbFw_Module_PbFw.pb"      ; PbFw::     FrameWork control Module
XIncludeFile "..\PbFw_Module_Debug.pb"     ; DBG::      Debug Module
XIncludeFile "PbFw_Module_VECd.pb"         ; VECd::     Double precicion Vector Library

DeclareModule M3Dd

  EnableExplicit
   #M3D_Epsilon = 1e-12
   
  UseModule VECd

 ; ===========================================================================
  ; 3D IMPLICIT PLANE STRUCTURE (HESSE NORMAL FORM)
  ; ===========================================================================
  ; Represents an infinite flat 3D surface defined by the implicit plane equation
  ; a*x + b*y + c*z + d = 0, where (a, b, c) is the unit surface normal vector
  ; and 'd' is the signed perpendicular distance from the world origin.
  ;
  ; CAD APPLICATION CONTEXT & USAGE:
  ; 1. STEP BREP PLANAR FACE PROJECTION & TESSELLATION:
  ;    Defines local 2D coordinate planes for flat STEP faces (ADVANCED_FACE), 
  ;    enabling 3D face boundary loops to be projected into 2D for Delaunay 
  ;    triangulation and hole-cutout meshing.
  ;
  ; 2. 3D CROSS-SECTION SLICING & COPLANARITY CHECKS:
  ;    Acts as a cutting plane to slice 3D PCB assemblies for internal layer 
  ;    inspection and verifies whether mounting surfaces or rigid-flex board 
  ;    sections are coplanar.
  ; ===========================================================================
  Structure TPlane3D
    a.d ; X-component of the unit surface normal vector
    b.d ; Y-component of the unit surface normal vector
    c.d ; Z-component of the unit surface normal vector
    d.d ; Signed offset distance from the world origin
  EndStructure
  
  ; ===========================================================================
  ; 3D BOUNDING SPHERE STRUCTURE
  ; ===========================================================================
  ; Represents a spherical 3D volume defined by a 3D center coordinate and a 
  ; scalar radius. Rotation-invariant, making it ideal for rotating assemblies.
  ;
  ; CAD APPLICATION CONTEXT & USAGE:
  ; 1. ROTATION-INVARIANT BROAD-PHASE COLLISION & RAY PICKING:
  ;    Unlike TAABB3D, a bounding sphere does not need to be recomputed when a 
  ;    3D component is rotated at arbitrary angles. Used to rapidly reject 3D 
  ;    mouse-picking rays and distant components before triangle-level testing.
  ;
  ; 2. BGA SOLDER BALL & WIRE-BOND PROXIMITY MODELING:
  ;    Directly models spherical BGA solder bumps, dome LEDs, and clearance 
  ;    keep-out envelopes around sensitive 3D pins or RF antennas.
  ; ===========================================================================
  Structure TSphere3D
    Center.TVector  ; 3D center coordinates of the sphere (x, y, z, w=1.0)
    Radius.d        ; True spherical radius
  EndStructure
  
  ; ===========================================================================
  ; 3D AXIS-ALIGNED BOUNDING BOX (AABB3D) STRUCTURE
  ; ===========================================================================
  ; Represents a 3D rectangular bounding volume strictly aligned with the global 
  ; X, Y, and Z coordinate axes, defined solely by its minimum and maximum corners.
  ;
  ; CAD APPLICATION CONTEXT & USAGE:
  ; 1. 3D COMPONENT COLLISION & HEIGHT CLEARANCE (3D DRC):
  ;    Encloses complex 3D STEP/VRML component meshes (connectors, capacitors, 
  ;    heatsinks) into simple axis-aligned boxes for instant O(1) broad-phase 
  ;    overlap checks before running expensive triangle-mesh collision tests.
  ;
  ; 2. 3D VIEWPORT FRUSTUM CULLING & CAMERA AUTO-FIT:
  ;    Used by the 3D PCB renderer to discard off-screen components outside the 
  ;    camera view frustum and to compute the overall board bounding volume for 
  ;    "Zoom-to-Fit" viewport framing.
  ; ===========================================================================
  Structure TAABB3D
    MinPt.TVector   ; Minimum spatial corner (MinX, MinY, MinZ, w=1.0)
    MaxPt.TVector   ; Maximum spatial corner (MaxX, MaxY, MaxZ, w=1.0)
  EndStructure
  
  ; --- Point & Vector Functions ---
  Declare.d Point3D_Distance(*PtA.TVector, *PtB.TVector)
  Declare.i Point3D_Rotate(*OutPt.TVector, *Pt.TVector, *CenterPt.TVector, Rx.d, Ry.d, Rz.d)
  Declare.i Vec3D_Cross(*OutVec.TVector, *VecA.TVector, *VecB.TVector)
  Declare.d Vec3D_Dot(*VecA.TVector, *VecB.TVector)
  Declare.d Vec3D_Normalize(*Vec.TVector)

  ; --- Line & Segment Functions ---
  Declare.i Segment3D_PointNear(*OutPt.TVector, *Pt.TVector, *LPtA.TVector, *LPtB.TVector)
  Declare.d Segment3D_PointDistance(*Pt.TVector, *LPtA.TVector, *LPtB.TVector)
  Declare.d Segment3D_Distance(*L1PtA.TVector, *L1PtB.TVector, *L2PtA.TVector, *L2PtB.TVector)

  ; --- Plane Functions ---
  Declare.i Plane3D_FromPoints(*OutPlane.TPlane3D, *PtA.TVector, *PtB.TVector, *PtC.TVector)
  Declare.d Plane3D_PointDistance(*Pt.TVector, *Plane.TPlane3D)
  Declare.i Plane3D_IsCoplanar(*PtA.TVector, *PtB.TVector, *PtC.TVector, *PtD.TVector)
  Declare.i Plane3D_GetBasis(*Plane.TPlane3D, *OutOrigin.TVector, *OutAxisU.TVector, *OutAxisV.TVector)
  Declare.i Plane3D_ProjectTo2D(*OutPt2D.TPoint2D, *Pt3D.TVector, *Origin.TVector, *AxisU.TVector, *AxisV.TVector)
  Declare.i Plane3D_UnprojectTo3D(*OutPt3D.TVector, *Pt2D.TPoint2D, *Origin.TVector, *AxisU.TVector, *AxisV.TVector)
  
  ; --- Triangle Functions ---
  Declare.d Triangle3D_Area(*PtA.TVector, *PtB.TVector, *PtC.TVector)
  Declare.i Triangle3D_Normal(*OutNormal.TVector, *PtA.TVector, *PtB.TVector, *PtC.TVector)
  
  ; --- Sphere Functions ---
  Declare.i Sphere3D_IsPointInside(*Pt.TVector, *Center.TVector, Radius.d)
  Declare.i Sphere3D_Intersect(*Center1.TVector, Radius1.d, *Center2.TVector, Radius2.d)
  Declare.i Sphere3D_SegmentIntersect(*LPtA.TVector, *LPtB.TVector, *Center.TVector, Radius.d)
  
  ; --- 3D Bounding Box Functions ---
  Declare.i Box3D_Intersect(*Box1.TAABB3D, *Box2.TAABB3D)
  Declare.i Box3D_FromPoints(*OutBox.TAABB3D, List InPts.TVector())
  Declare.i Box3D_ExpandPoint(*Box.TAABB3D, *Pt.TVector)

  ; --- 3D Cubic Bezier Functions ---
  Declare.i Bezier3D_Cubic(*PtA.TVector, *Ctrl1.TVector, *Ctrl2.TVector, *PtB.TVector, Steps.i, List OutPts.TVector())
  Declare.d Bezier3D_CubicLength(*PtA.TVector, *Ctrl1.TVector, *Ctrl2.TVector, *PtB.TVector, Steps.i = 32)
  
  ; --- Ray3D Intersection ---
  Declare.i Ray3D_BoxIntersect(*RayOrigin.TVector, *RayDir.TVector, *Box.TAABB3D, *OutTMin.Double = 0, *OutTMax.Double = 0)
  Declare.i Ray3D_PlaneIntersect(*OutHitPt.TVector, *RayOrigin.TVector, *RayDir.TVector, *Plane.TPlane3D, *OutDist.Double = 0)
  Declare.i Ray3D_TriangleIntersect(*OutHitPt.TVector, *RayOrigin.TVector, *RayDir.TVector, *PtA.TVector, *PtB.TVector, *PtC.TVector, *OutDist.Double = 0)

EndDeclareModule

Module M3Dd

  EnableExplicit

  ;- ----------------------------------------------------------------------
  ;- Point & Vector Functions
  ;- ----------------------------------------------------------------------

  ; ======================================================================
  ; NAME: Point3D_Distance
  ; DESC: Computes the exact 3D Euclidean distance between two spatial points.
  ; VAR(*PtA.TPoint3D): Pointer to the first 3D point
  ; VAR(*PtB.TPoint3D): Pointer to the second 3D point
  ; RET.d: Spatial Euclidean distance as double
  ; ======================================================================
  Procedure.d Point3D_Distance(*PtA.TVector, *PtB.TVector)
    Protected.d dx = *PtB\x - *PtA\x
    Protected.d dy = *PtB\y - *PtA\y
    Protected.d dz = *PtB\z - *PtA\z
    ProcedureReturn Sqr(dx * dx + dy * dy + dz * dz)
  EndProcedure

  ; ======================================================================
  ; NAME: Point3D_Rotate
  ; DESC: Rotates a 3D point around a pivot center by Euler angles (Rx, Ry, Rz in radians).
  ; VAR(*OutPt.TPoint3D):    Pointer receiving rotated 3D world coordinates
  ; VAR(*Pt.TPoint3D):       Pointer to original 3D point
  ; VAR(*CenterPt.TPoint3D): Pointer to 3D rotation pivot center
  ; VAR(Rx.d, Ry.d, Rz.d):   Rotation angles around X, Y, and Z axes in radians
  ; RET.i: #True on completion
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. 3D STEP/VRML COMPONENT ORIENTATION & ENCLOSURE ALIGNMENT:
  ;    Transforms 3D mechanical component meshes, tall capacitors, and connectors 
  ;    into board space when orienting parts on tilted or rigid-flex PCB sections.
  ; ===========================================================================
  Procedure.i Point3D_Rotate(*OutPt.TVector, *Pt.TVector, *CenterPt.TVector, Rx.d, Ry.d, Rz.d)
    Protected.d x = *Pt\x - *CenterPt\x
    Protected.d y = *Pt\y - *CenterPt\y
    Protected.d z = *Pt\z - *CenterPt\z
    Protected.d sx = Sin(Rx), cx = Cos(Rx)
    Protected.d sy = Sin(Ry), cy = Cos(Ry)
    Protected.d sz = Sin(Rz), cz = Cos(Rz)

    Protected.d ty = y * cy - z * sy
    Protected.d tz = y * sy + z * cy
    Protected.d tx = x * cx - tz * sx

    *OutPt\z = *CenterPt\z + (x * sx + tz * cx)
    *OutPt\x = *CenterPt\x + (tx * cz - ty * sz)
    *OutPt\y = *CenterPt\y + (tx * sz + ty * cz)
    ProcedureReturn #True
  EndProcedure

  Procedure.i Vec3D_Cross(*OutVec.TVector, *VecA.TVector, *VecB.TVector)
    Protected.d x = *VecA\y * *VecB\z - *VecA\z * *VecB\y
    Protected.d y = *VecA\z * *VecB\x - *VecA\x * *VecB\z
    Protected.d z = *VecA\x * *VecB\y - *VecA\y * *VecB\x
    *OutVec\x = x : *OutVec\y = y : *OutVec\z = z
    ProcedureReturn #True
  EndProcedure

  Procedure.d Vec3D_Dot(*VecA.TVector, *VecB.TVector)
    ProcedureReturn *VecA\x * *VecB\x + *VecA\y * *VecB\y + *VecA\z * *VecB\z
  EndProcedure

  Procedure.d Vec3D_Normalize(*Vec.TVector)
    Protected.d mag = Sqr(*Vec\x * *Vec\x + *Vec\y * *Vec\y + *Vec\z * *Vec\z)
    If mag > #M3D_Epsilon
      *Vec\x / mag : *Vec\y / mag : *Vec\z / mag
    EndIf
    ProcedureReturn mag
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- 3D Segment Functions
  ;- ----------------------------------------------------------------------

  ; ======================================================================
  ; NAME: Segment3D_PointNear
  ; DESC: Projects a 3D query point onto a finite 3D line segment, clamping to endpoints.
  ; VAR(*OutPt.TPoint3D): Pointer receiving the nearest 3D coordinates on the segment
  ; VAR(*Pt.TPoint3D):    Pointer to the 3D query point
  ; VAR(*LPtA, *LPtB):    Start and end points of the 3D line segment
  ; RET.i: #True on completion
  ; ======================================================================
 Procedure.i Segment3D_PointNear(*OutPt.TVector, *Pt.TVector, *LPtA.TVector, *LPtB.TVector)
    Protected.d vx = *LPtB\x - *LPtA\x, vy = *LPtB\y - *LPtA\y, vz = *LPtB\z - *LPtA\z
    Protected.d wx = *Pt\x - *LPtA\x,   wy = *Pt\y - *LPtA\y,   wz = *Pt\z - *LPtA\z
    Protected.d c1 = vx * wx + vy * wy + vz * wz
    If c1 <= 0.0
      *OutPt\x = *LPtA\x : *OutPt\y = *LPtA\y : *OutPt\z = *LPtA\z
      ProcedureReturn #True
    EndIf
    Protected.d c2 = vx * vx + vy * vy + vz * vz
    If c2 <= c1
      *OutPt\x = *LPtB\x : *OutPt\y = *LPtB\y : *OutPt\z = *LPtB\z
      ProcedureReturn #True
    EndIf
    Protected.d t = c1 / c2
    *OutPt\x = *LPtA\x + t * vx
    *OutPt\y = *LPtA\y + t * vy
    *OutPt\z = *LPtA\z + t * vz
    ProcedureReturn #True
  EndProcedure

  Procedure.d Segment3D_PointDistance(*Pt.TVector, *LPtA.TVector, *LPtB.TVector)
    Protected NearPt.TVector
    Segment3D_PointNear(@NearPt, *Pt, *LPtA, *LPtB)
    ProcedureReturn Point3D_Distance(*Pt, @NearPt)
  EndProcedure

  ; ======================================================================
  ; NAME: Segment3D_Distance
  ; DESC: Computes the minimum 3D Euclidean distance between two finite 3D segments.
  ; VAR(*L1PtA, *L1PtB): Endpoints of the first 3D segment
  ; VAR(*L2PtA, *L2PtB): Endpoints of the second 3D segment
  ; RET.d: Shortest 3D spatial air-gap distance between both segments
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. 3D WIRE-BOND, LEAD & HARNESS CLEARANCE (3D DRC):
  ;    Verifies minimum 3D air-gap isolation between IC bond wires, THT component 
  ;    leads, and internal chassis struts in 3D assembly views.
  ; ===========================================================================
  Procedure.d Segment3D_Distance(*L1PtA.TVector, *L1PtB.TVector, *L2PtA.TVector, *L2PtB.TVector)
    Protected.d ux = *L1PtB\x - *L1PtA\x, uy = *L1PtB\y - *L1PtA\y, uz = *L1PtB\z - *L1PtA\z
    Protected.d vx = *L2PtB\x - *L2PtA\x, vy = *L2PtB\y - *L2PtA\y, vz = *L2PtB\z - *L2PtA\z
    Protected.d wx = *L1PtA\x - *L2PtA\x, wy = *L1PtA\y - *L2PtA\y, wz = *L1PtA\z - *L2PtA\z
    Protected.d a = ux * ux + uy * uy + uz * uz
    Protected.d b = ux * vx + uy * vy + uz * vz
    Protected.d c = vx * vx + vy * vy + vz * vz
    Protected.d d = ux * wx + uy * wy + uz * wz
    Protected.d e = vx * wx + vy * wy + vz * wz
    Protected.d dT = a * c - b * b
    Protected.d sc, sN, sD = dT, tc, tN, tD = dT

    If dT < #M3D_Epsilon
      sN = 0.0 : sD = 1.0 : tN = e : tD = c
    Else
      sN = (b * e - c * d) : tN = (a * e - b * d)
      If sN < 0.0 : sN = 0.0 : tN = e : tD = c : ElseIf sN > sD : sN = sD : tN = e + b : tD = c : EndIf
    EndIf

    If tN < 0.0
      tN = 0.0
      If -d < 0.0 : sN = 0.0 : ElseIf -d > a : sN = sD : Else : sN = -d : sD = a : EndIf
    ElseIf tN > tD
      tN = tD
      If (-d + b) < 0.0 : sN = 0.0 : ElseIf (-d + b) > a : sN = sD : Else : sN = (-d + b) : sD = a : EndIf
    EndIf

    If Abs(sN) < #M3D_Epsilon : sc = 0.0 : Else : sc = sN / sD : EndIf
    If Abs(tN) < #M3D_Epsilon : tc = 0.0 : Else : tc = tN / tD : EndIf

    Protected.d dx = wx + sc * ux - tc * vx
    Protected.d dy = wy + sc * uy - tc * vy
    Protected.d dz = wz + sc * uz - tc * vz
    ProcedureReturn Sqr(dx * dx + dy * dy + dz * dz)
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Plane Functions
  ;- ----------------------------------------------------------------------

  ; ======================================================================
  ; NAME: Plane3D_FromPoints
  ; DESC: Computes normalized implicit plane coefficients (a*x + b*y + c*z + d = 0)
  ;       from three non-collinear 3D vertices.
  ; VAR(*OutPlane.TPlane3D): Pointer receiving normalized plane equation coefficients
  ; VAR(*PtA, *PtB, *PtC):   Three 3D points defining the plane
  ; RET.i: #True if a valid plane was constructed, or #False if points are collinear
  ; ======================================================================
  Procedure.i Plane3D_FromPoints(*OutPlane.TPlane3D, *PtA.TVector, *PtB.TVector, *PtC.TVector)
    Protected.d ux = *PtB\x - *PtA\x, uy = *PtB\y - *PtA\y, uz = *PtB\z - *PtA\z
    Protected.d vx = *PtC\x - *PtA\x, vy = *PtC\y - *PtA\y, vz = *PtC\z - *PtA\z
    Protected.d nx = uy * vz - uz * vy
    Protected.d ny = uz * vx - ux * vz
    Protected.d nz = ux * vy - uy * vx
    Protected.d len = Sqr(nx * nx + ny * ny + nz * nz)
    If len <= #M3D_Epsilon : ProcedureReturn #False : EndIf

    *OutPlane\a = nx / len
    *OutPlane\b = ny / len
    *OutPlane\c = nz / len
    *OutPlane\d = -(*OutPlane\a * *PtA\x + *OutPlane\b * *PtA\y + *OutPlane\c * *PtA\z)
    ProcedureReturn #True
  EndProcedure

  Procedure.d Plane3D_PointDistance(*Pt.TVector, *Plane.TPlane3D)
    ; Signed perpendicular distance (requires normalized plane normal)
    ProcedureReturn *Plane\a * *Pt\x + *Plane\b * *Pt\y + *Plane\c * *Pt\z + *Plane\d
  EndProcedure

  Procedure.i Plane3D_IsCoplanar(*PtA.TVector, *PtB.TVector, *PtC.TVector, *PtD.TVector)
    Protected Plane.TPlane3D
    If Not Plane3D_FromPoints(@Plane, *PtA, *PtB, *PtC) : ProcedureReturn #True : EndIf
    ProcedureReturn Bool(Abs(Plane3D_PointDistance(*PtD, @Plane)) <= #M3D_Epsilon)
  EndProcedure
  
  ; ======================================================================
  ; NAME: Plane3D_GetBasis
  ; DESC: Constructs an orthonormal 2D coordinate frame (Origin, U-axis, V-axis) lying
  ;       directly on a normalized 3D plane for lossless 3D <-> 2D projection.
  ; VAR(*Plane.TPlane3D):      Pointer to normalized 3D plane (a, b, c, d)
  ; VAR(*OutOrigin.TPoint3D):  Pointer receiving the plane's closest point to world origin (w=1.0)
  ; VAR(*OutAxisU, *OutAxisV): Pointers receiving orthogonal unit tangent vectors (w=0.0)
  ; RET.i: #True on completion
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. STEP BREP FACE TESSELLATION BRIDGE (3D -> 2D DELAUNAY -> 3D):
  ;    Establishes a local 2D UV coordinate system on arbitrary tilted STEP faces 
  ;    so 3D boundary loops and cutout holes can be triangulated in 2D by Delau.
  ; ===========================================================================
  Procedure.i Plane3D_GetBasis(*Plane.TPlane3D, *OutOrigin.TVector, *OutAxisU.TVector, *OutAxisV.TVector)

    *OutOrigin\x = -*Plane\d * *Plane\a
    *OutOrigin\y = -*Plane\d * *Plane\b
    *OutOrigin\z = -*Plane\d * *Plane\c
    *OutOrigin\w = 1.0
  
    ; Choose non-parallel reference axis to build orthogonal U vector
    If Abs(*Plane\a) < 0.9
      *OutAxisU\x = 0.0 : *OutAxisU\y = -*Plane\c : *OutAxisU\z = *Plane\b
    Else
      *OutAxisU\x = *Plane\c : *OutAxisU\y = 0.0 : *OutAxisU\z = -*Plane\a
    EndIf
    *OutAxisU\w = 0.0
    Vec3D_Normalize(*OutAxisU)
  
    ; V = Normal x U
    Protected N.TVector
    N\x = *Plane\a : N\y = *Plane\b : N\z = *Plane\c : N\w = 0.0
    Vec3D_Cross(*OutAxisV, @N, *OutAxisU)
    *OutAxisV\w = 0.0
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i Plane3D_ProjectTo2D(*OutPt2D.TPoint2D, *Pt3D.TVector, *Origin.TVector, *AxisU.TVector, *AxisV.TVector)
    Protected.d dx = *Pt3D\x - *Origin\x, dy = *Pt3D\y - *Origin\y, dz = *Pt3D\z - *Origin\z
    *OutPt2D\x = dx * *AxisU\x + dy * *AxisU\y + dz * *AxisU\z
    *OutPt2D\y = dx * *AxisV\x + dy * *AxisV\y + dz * *AxisV\z
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i Plane3D_UnprojectTo3D(*OutPt3D.TVector, *Pt2D.TPoint2D, *Origin.TVector, *AxisU.TVector, *AxisV.TVector)
    *OutPt3D\x = *Origin\x + *Pt2D\x * *AxisU\x + *Pt2D\y * *AxisV\x
    *OutPt3D\y = *Origin\y + *Pt2D\x * *AxisU\y + *Pt2D\y * *AxisV\y
    *OutPt3D\z = *Origin\z + *Pt2D\x * *AxisU\z + *Pt2D\y * *AxisV\z
    *OutPt3D\w = 1.0
    ProcedureReturn #True
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Triangle Functions
  ;- ----------------------------------------------------------------------

  Procedure.d Triangle3D_Area(*PtA.TVector, *PtB.TVector, *PtC.TVector)
    Protected.d ux = *PtB\x - *PtA\x, uy = *PtB\y - *PtA\y, uz = *PtB\z - *PtA\z
    Protected.d vx = *PtC\x - *PtA\x, vy = *PtC\y - *PtA\y, vz = *PtC\z - *PtA\z
    Protected.d cx = uy * vz - uz * vy, cy = uz * vx - ux * vz, cz = ux * vy - uy * vx
    ProcedureReturn Sqr(cx * cx + cy * cy + cz * cz) * 0.5
  EndProcedure
  
  ; ======================================================================
  ; NAME: Triangle3D_Normal
  ; DESC: Computes the unit surface normal vector (w = 0.0) of a 3D triangle using CCW winding.
  ; VAR(*OutNormal.TVector3D): Pointer receiving normalized normal vector (w = 0.0)
  ; VAR(*PtA, *PtB, *PtC):     Three vertices of the 3D triangle in CCW order
  ; RET.i: #True if valid normal computed, or #False if triangle is degenerate
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. OPENGL / DIRECTX 3D MESH SHADING & LIGHTING:
  ;    Generates per-face surface normals required by the 3D PCB viewer shader 
  ;    pipeline to render realistic diffuse/specular lighting on STEP models.
  ; ===========================================================================
  Procedure.i Triangle3D_Normal(*OutNormal.TVector, *PtA.TVector, *PtB.TVector, *PtC.TVector)
    Protected.d ux = *PtB\x - *PtA\x, uy = *PtB\y - *PtA\y, uz = *PtB\z - *PtA\z
    Protected.d vx = *PtC\x - *PtA\x, vy = *PtC\y - *PtA\y, vz = *PtC\z - *PtA\z
    Protected.d nx = uy * vz - uz * vy
    Protected.d ny = uz * vx - ux * vz
    Protected.d nz = ux * vy - uy * vx
    Protected.d len = Sqr(nx * nx + ny * ny + nz * nz)
    If len <= #M3D_Epsilon : ProcedureReturn #False : EndIf
  
    *OutNormal\x = nx / len
    *OutNormal\y = ny / len
    *OutNormal\z = nz / len
    *OutNormal\w = 0.0
    ProcedureReturn #True
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Sphere Functions
  ;- ----------------------------------------------------------------------

  Procedure.i Sphere3D_IsPointInside(*Pt.TVector, *Center.TVector, Radius.d)
    If Radius <= 0.0 : ProcedureReturn #False : EndIf
    Protected.d dx = *Pt\x - *Center\x, dy = *Pt\y - *Center\y, dz = *Pt\z - *Center\z
    ProcedureReturn Bool((dx * dx + dy * dy + dz * dz) <= (Radius * Radius))
  EndProcedure

  ; ======================================================================
  ; NAME: Sphere3D_Intersect
  ; DESC: Performs a fast O(1) broad-phase 3D bounding-sphere collision check.
  ; VAR(*Center1.TPoint3D, Radius1.d): Center and radius of the first 3D sphere
  ; VAR(*Center2.TPoint3D, Radius2.d): Center and radius of the second 3D sphere
  ; RET.i: #True if the spheres overlap or touch, otherwise #False
  ; ======================================================================
  Procedure.i Sphere3D_Intersect(*Center1.TVector, Radius1.d, *Center2.TVector, Radius2.d)
    Protected.d dx = *Center2\x - *Center1\x, dy = *Center2\y - *Center1\y, dz = *Center2\z - *Center1\z
    Protected.d sumR = Radius1 + Radius2
    ProcedureReturn Bool((dx * dx + dy * dy + dz * dz) <= (sumR * sumR))
  EndProcedure

  Procedure.i Sphere3D_SegmentIntersect(*LPtA.TVector, *LPtB.TVector, *Center.TVector, Radius.d)
    If Radius < 0.0 : ProcedureReturn #False : EndIf
    ProcedureReturn Bool(Segment3D_PointDistance(*Center, *LPtA, *LPtB) <= Radius)
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- 3D Bounding Box
  ;- ----------------------------------------------------------------------

  Procedure.i Box3D_ExpandPoint(*Box.TAABB3D, *Pt.TVector)
    If *Pt\x < *Box\MinPt\x : *Box\MinPt\x = *Pt\x : EndIf
    If *Pt\y < *Box\MinPt\y : *Box\MinPt\y = *Pt\y : EndIf
    If *Pt\z < *Box\MinPt\z : *Box\MinPt\z = *Pt\z : EndIf
    If *Pt\x > *Box\MaxPt\x : *Box\MaxPt\x = *Pt\x : EndIf
    If *Pt\y > *Box\MaxPt\y : *Box\MaxPt\y = *Pt\y : EndIf
    If *Pt\z > *Box\MaxPt\z : *Box\MaxPt\z = *Pt\z : EndIf
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i Box3D_FromPoints(*OutBox.TAABB3D, List InPts.TVector())
    If ListSize(InPts()) < 1 : ProcedureReturn #False : EndIf
    FirstElement(InPts())
    *OutBox\MinPt\x = InPts()\x : *OutBox\MinPt\y = InPts()\y : *OutBox\MinPt\z = InPts()\z : *OutBox\MinPt\w = 1.0
    *OutBox\MaxPt\x = InPts()\x : *OutBox\MaxPt\y = InPts()\y : *OutBox\MaxPt\z = InPts()\z : *OutBox\MaxPt\w = 1.0
    While NextElement(InPts())
      Box3D_ExpandPoint(*OutBox, @InPts())
    Wend
    ProcedureReturn #True
  EndProcedure

  ; ======================================================================
  ; NAME: Box3D_Intersect
  ; DESC: Tests whether two 3D Axis-Aligned Bounding Boxes (AABB) overlap in X, Y, and Z.
  ; VAR(*Box1.TAABB3D, *Box2.TAABB3D): Pointers to the two 3D bounding boxes
  ; RET.i: #True if the 3D boxes overlap or touch, otherwise #False
  ; ===========================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. 3D COMPONENT HEIGHT & ENCLOSURE CLEARANCE (3D DRC):
  ;    Verifies that tall 3D PCB components do not collide with adjacent parts, 
  ;    shielding cans, or upper enclosure walls in 3D assembly checks.
  ; ===========================================================================
  Procedure.i Box3D_Intersect(*Box1.TAABB3D, *Box2.TAABB3D)

    ProcedureReturn Bool((*Box1\MinPt\x <= *Box2\MaxPt\x And *Box1\MaxPt\x >= *Box2\MinPt\x) And
                         (*Box1\MinPt\y <= *Box2\MaxPt\y And *Box1\MaxPt\y >= *Box2\MinPt\y) And
                         (*Box1\MinPt\z <= *Box2\MaxPt\z And *Box1\MaxPt\z >= *Box2\MinPt\z))
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- 3D Cubic Bezier Functions
  ;- ----------------------------------------------------------------------

  ; ======================================================================
  ; NAME: Bezier3D_Cubic
  ; DESC: Tessellates a 3D cubic Bezier curve into discrete 3D polyline points (w = 1.0).
  ; VAR(*PtA, *Ctrl1, *Ctrl2, *PtB): Start, two control points, and end point in 3D
  ; VAR(Steps.i):                    Number of line segments (Steps + 1 vertices)
  ; VAR(List OutPts.TPoint3D()):     Output linked list populated with 3D vertices
  ; RET.i: Number of generated points (0 if Steps < 1)
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. RIGID-FLEX BEND PATHS, WIRE HARNESSES & IC BOND WIRES:
  ;    Models smooth 3D trajectories for folded flex-PCB ribbons, chassis wire 
  ;    harnesses, and chip-on-board (COB) wire bond loops.
  ; ===========================================================================
  Procedure.i Bezier3D_Cubic(*PtA.TVector, *Ctrl1.TVector, *Ctrl2.TVector, *PtB.TVector, Steps.i, List OutPts.TVector())
    ClearList(OutPts())
    If Steps < 1 : ProcedureReturn 0 : EndIf

    Protected.d cx = 3.0 * (*Ctrl1\x - *PtA\x),        cy = 3.0 * (*Ctrl1\y - *PtA\y),        cz = 3.0 * (*Ctrl1\z - *PtA\z)
    Protected.d bx = 3.0 * (*Ctrl2\x - *Ctrl1\x) - cx, by = 3.0 * (*Ctrl2\y - *Ctrl1\y) - cy, bz = 3.0 * (*Ctrl2\z - *Ctrl1\z) - cz
    Protected.d ax = *PtB\x - *PtA\x - cx - bx,        ay = *PtB\y - *PtA\y - cy - by,        az = *PtB\z - *PtA\z - cz - bz
    Protected i.i, t.d, t2.d, t3.d

    For i = 0 To Steps
      t = i / Steps : t2 = t * t : t3 = t2 * t
      AddElement(OutPts())
      OutPts()\x = ax * t3 + bx * t2 + cx * t + *PtA\x
      OutPts()\y = ay * t3 + by * t2 + cy * t + *PtA\y
      OutPts()\z = az * t3 + bz * t2 + cz * t + *PtA\z
      OutPts()\w = 1.0
    Next
    ProcedureReturn ListSize(OutPts())
  EndProcedure

  Procedure.d Bezier3D_CubicLength(*PtA.TVector, *Ctrl1.TVector, *Ctrl2.TVector, *PtB.TVector, Steps.i = 32)
    NewList Curve.TVector()
    If Bezier3D_Cubic(*PtA, *Ctrl1, *Ctrl2, *PtB, Steps, Curve()) < 2 : ProcedureReturn 0.0 : EndIf
    Protected.d totalLen = 0.0
    Protected *PrevPt.TVector
    FirstElement(Curve()) : *PrevPt = @Curve()
    While NextElement(Curve())
      totalLen + Point3D_Distance(*PrevPt, @Curve())
      *PrevPt = @Curve()
    Wend
    ProcedureReturn totalLen
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- 3Ray3D Intersection
  ;- ----------------------------------------------------------------------
  
  ; ======================================================================
  ; NAME: Ray3D_PlaneIntersect
  ; DESC: Computes the exact 3D intersection point (w = 1.0) between a ray and an infinite plane.
  ; VAR(*OutHitPt.TPoint3D):  Output pointer receiving 3D hit coordinates (w = 1.0)
  ; VAR(*RayOrigin, *RayDir): 3D ray origin and direction vector
  ; VAR(*Plane.TPlane3D):     Target implicit 3D plane (a, b, c, d)
  ; VAR(*OutDist.Double):     Optional pointer receiving distance 't' along ray
  ; RET.i: #True if the ray intersects the plane in front of origin (t >= 0), else #False
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. 3D VIEWPORT WORKPLANE CURSOR PROJECTION:
  ;    Projects the 2D mouse cursor ray onto the tilted PCB surface plane (e.g. Z=0 
  ;    or Top/Bottom copper planes) during interactive 3D component dragging.
  ; ===========================================================================
  Procedure.i Ray3D_PlaneIntersect(*OutHitPt.TVector, *RayOrigin.TVector, *RayDir.TVector, *Plane.TPlane3D, *OutDist.Double = 0)
    Protected.d denom = *Plane\a * *RayDir\x + *Plane\b * *RayDir\y + *Plane\c * *RayDir\z
    If Abs(denom) <= #M3D_Epsilon : ProcedureReturn #False : EndIf
  
    Protected.d t = -(*Plane\a * *RayOrigin\x + *Plane\b * *RayOrigin\y + *Plane\c * *RayOrigin\z + *Plane\d) / denom
    If t < 0.0 : ProcedureReturn #False : EndIf
  
    *OutHitPt\x = *RayOrigin\x + *RayDir\x * t
    *OutHitPt\y = *RayOrigin\y + *RayDir\y * t
    *OutHitPt\z = *RayOrigin\z + *RayDir\z * t
    *OutHitPt\w = 1.0
    If *OutDist : *OutDist\d = t : EndIf
    ProcedureReturn #True
  EndProcedure
  
  ; ======================================================================
  ; NAME: Ray3D_TriangleIntersect
  ; DESC: Performs a 3D ray-to-triangle intersection test using the Möller–Trumbore
  ;       algorithm, computing hit coordinates (with w=1.0) and ray distance.
  ; VAR(*OutHitPt.TPoint3D):   Output pointer receiving 3D hit coordinates (w = 1.0)
  ; VAR(*RayOrigin.TPoint3D):  3D ray origin point
  ; VAR(*RayDir.TVector3D):    3D ray direction vector
  ; VAR(*PtA, *PtB, *PtC):     Three vertices of the target 3D triangle
  ; VAR(*OutDist.Double):      Optional pointer receiving distance 't' along ray
  ; RET.i: #True if the ray hits the triangle in forward direction (t >= 0), else #False
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. 3D VIEWER MOUSE PICKING & STEP MESH SELECTION:
  ;    Casts a 3D picking ray from the camera through the cursor position into 
  ;    triangulated 3D component models to select parts, pads, or enclosure faces.
  ; ===========================================================================
  Procedure.i Ray3D_TriangleIntersect(*OutHitPt.TVector, *RayOrigin.TVector, *RayDir.TVector, *PtA.TVector, *PtB.TVector, *PtC.TVector, *OutDist.Double = 0)

    Protected.d e1x = *PtB\x - *PtA\x, e1y = *PtB\y - *PtA\y, e1z = *PtB\z - *PtA\z
    Protected.d e2x = *PtC\x - *PtA\x, e2y = *PtC\y - *PtA\y, e2z = *PtC\z - *PtA\z
    Protected.d hx = *RayDir\y * e2z - *RayDir\z * e2y
    Protected.d hy = *RayDir\z * e2x - *RayDir\x * e2z
    Protected.d hz = *RayDir\x * e2y - *RayDir\y * e2x
    Protected.d a = e1x * hx + e1y * hy + e1z * hz
    If Abs(a) <= #M3D_Epsilon : ProcedureReturn #False : EndIf

    Protected.d f = 1.0 / a
    Protected.d sx = *RayOrigin\x - *PtA\x 
    Protected.d sy = *RayOrigin\y - *PtA\y
    Protected.d sz = *RayOrigin\z - *PtA\z
    Protected.d u = f * (sx * hx + sy * hy + sz * hz)
    
    If u < 0.0 Or u > 1.0 : ProcedureReturn #False : EndIf

    Protected.d qx = sy * e1z - sz * e1y 
    Protected.d qy = sz * e1x - sx * e1z
    Protected.d qz = sx * e1y - sy * e1x
    
    Protected.d v = f * (*RayDir\x * qx + *RayDir\y * qy + *RayDir\z * qz)
    
    If v < 0.0 Or (u + v) > 1.0 : ProcedureReturn #False : EndIf

    Protected.d t = f * (e2x * qx + e2y * qy + e2z * qz)
    If t < 0.0 : ProcedureReturn #False : EndIf

    *OutHitPt\x = *RayOrigin\x + *RayDir\x * t
    *OutHitPt\y = *RayOrigin\y + *RayDir\y * t
    *OutHitPt\z = *RayOrigin\z + *RayDir\z * t
    *OutHitPt\w = 1.0
    If *OutDist : *OutDist\d = t : EndIf
    ProcedureReturn #True
  EndProcedure

  ; ======================================================================
  ; NAME: Ray3D_BoxIntersect
  ; DESC: Performs a fast 3D Ray-AABB intersection test using Kay-Kajiya's slab method.
  ; VAR(*RayOrigin.TPoint3D): 3D ray origin coordinates
  ; VAR(*RayDir.TVector3D):   3D ray direction vector
  ; VAR(*Box.TAABB3D):        Target 3D Axis-Aligned Bounding Box
  ; VAR(*OutTMin, *OutTMax):  Optional pointers receiving entry and exit ray distances
  ; RET.i: #True if the ray intersects the box in forward direction (tMax >= 0), else #False
  ; ===========================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. 3D STEP MODEL BROAD-PHASE MOUSE PICKING:
  ;    Filters out thousands of 3D STEP triangles in nanoseconds by testing the 
  ;    camera picking ray against component bounding boxes first.
  ; ===========================================================================
  Procedure.i Ray3D_BoxIntersect(*RayOrigin.TVector, *RayDir.TVector, *Box.TAABB3D, *OutTMin.Double = 0, *OutTMax.Double = 0)
    Protected.d tMin = -Infinity(), tMax = Infinity(), t1, t2, invD
  
    If Abs(*RayDir\x) > #M3D_Epsilon
      invD = 1.0 / *RayDir\x
      t1 = (*Box\MinPt\x - *RayOrigin\x) * invD : t2 = (*Box\MaxPt\x - *RayOrigin\x) * invD
      If t1 > t2 : Swap t1, t2 : EndIf
      If t1 > tMin : tMin = t1 : EndIf
      If t2 < tMax : tMax = t2 : EndIf
      If tMin > tMax : ProcedureReturn #False : EndIf
    ElseIf *RayOrigin\x < *Box\MinPt\x Or *RayOrigin\x > *Box\MaxPt\x
      ProcedureReturn #False
    EndIf
  
    If Abs(*RayDir\y) > #M3D_Epsilon
      invD = 1.0 / *RayDir\y
      t1 = (*Box\MinPt\y - *RayOrigin\y) * invD : t2 = (*Box\MaxPt\y - *RayOrigin\y) * invD
      If t1 > t2 : Swap t1, t2 : EndIf
      If t1 > tMin : tMin = t1 : EndIf
      If t2 < tMax : tMax = t2 : EndIf
      If tMin > tMax : ProcedureReturn #False : EndIf
    ElseIf *RayOrigin\y < *Box\MinPt\y Or *RayOrigin\y > *Box\MaxPt\y
      ProcedureReturn #False
    EndIf
  
    If Abs(*RayDir\z) > #M3D_Epsilon
      invD = 1.0 / *RayDir\z
      t1 = (*Box\MinPt\z - *RayOrigin\z) * invD : t2 = (*Box\MaxPt\z - *RayOrigin\z) * invD
      If t1 > t2 : Swap t1, t2 : EndIf
      If t1 > tMin : tMin = t1 : EndIf
      If t2 < tMax : tMax = t2 : EndIf
      If tMin > tMax : ProcedureReturn #False : EndIf
    ElseIf *RayOrigin\z < *Box\MinPt\z Or *RayOrigin\z > *Box\MaxPt\z
      ProcedureReturn #False
    EndIf
  
    If tMax < 0.0 : ProcedureReturn #False : EndIf
    If *OutTMin : *OutTMin\d = tMin : EndIf
    If *OutTMax : *OutTMax\d = tMax : EndIf
    ProcedureReturn #True
  EndProcedure  

EndModule

CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("M3Dd Unit-Test Suite")
  PrintN("=== Running M3Dd 3D Geometry Tests ===")
  
  Define.VECd::TVector P0, P1, P2, Origin, HitPt
  Define.VECd::TVector RayDir
  Define.M3Dd::TPlane3D Plane
  Define.d dist

  ; 1. 3D Plane & Coplanarity
  P0\x = 0 : P0\y = 0  : P0\z = 5 : P0\w = 1
  P1\x = 10: P1\y = 0  : P1\z = 5 : P1\w = 1
  P2\x = 0 : P2\y = 10 : P2\z = 5 : P2\w = 1
  M3Dd::Plane3D_FromPoints(@Plane, @P0, @P1, @P2)
  Origin\x = 2 : Origin\y = 2 : Origin\z = 15 : Origin\w = 1
  If Abs(M3Dd::Plane3D_PointDistance(@Origin, @Plane) - 10.0) < 0.001
    PrintN("[PASS] Plane3D_PointDistance (Z=15 to Plane Z=5 -> 10.0)")
  EndIf

  ; 2. 3D Ray-Triangle Intersection (4D w=1.0 verification)
  RayDir\x = 0 : RayDir\y = 0 : RayDir\z = -1 : RayDir\w = 0
  If M3Dd::Ray3D_TriangleIntersect(@HitPt, @Origin, @RayDir, @P0, @P1, @P2, @dist)
    If Abs(HitPt\z - 5.0) < 0.001 And Abs(HitPt\w - 1.0) < 0.001 And Abs(dist - 10.0) < 0.001
      PrintN("[PASS] Ray3D_TriangleIntersect (Hit at Z=5, w=1.0, Dist=10)")
    EndIf
  EndIf

  ; 3. 3D Cubic Bezier Straight Line Length
  P0\x = 0 : P0\y = 0 : P0\z = 0
  P1\x = 3 : P1\y = 0 : P1\z = 0
  P2\x = 7 : P2\y = 0 : P2\z = 0
  Origin\x = 10 : Origin\y = 0 : Origin\z = 0
  If Abs(M3Dd::Bezier3D_CubicLength(@P0, @P1, @P2, @Origin, 20) - 10.0) < 0.001
    PrintN("[PASS] Bezier3D_CubicLength (Straight 3D line = 10.0)")
  EndIf
  
    ; --- 4. STEP Planar Projection Round-Trip (3D -> 2D -> 3D) ---
  Define.VECd::TVector PlaneOrigin, Test3D, Restored3D
  Define.VECd::TVector AxisU, AxisV, SurfNorm
  Define.VECd::TPoint2D Proj2D

  ; Define a tilted 3D plane (45-degree incline: normal (0, -sin(45), cos(45)), passing through (0,0,10))
  P0\x = 0.0 : P0\y = 0.0  : P0\z = 10.0 : P0\w = 1.0
  P1\x = 10.0: P1\y = 0.0  : P1\z = 10.0 : P1\w = 1.0
  P2\x = 0.0 : P2\y = 10.0 : P2\z = 20.0 : P2\w = 1.0

  M3Dd::Plane3D_FromPoints(@Plane, @P0, @P1, @P2)
  M3Dd::Plane3D_GetBasis(@Plane, @PlaneOrigin, @AxisU, @AxisV)

  ; Pick a point lying directly on that tilted plane: (5, 5, 15)
  Test3D\x = 5.0 : Test3D\y = 5.0 : Test3D\z = 15.0 : Test3D\w = 1.0
  M3Dd::Plane3D_ProjectTo2D(@Proj2D, @Test3D, @PlaneOrigin, @AxisU, @AxisV)
  M3Dd::Plane3D_UnprojectTo3D(@Restored3D, @Proj2D, @PlaneOrigin, @AxisU, @AxisV)

  If M3Dd::Point3D_Distance(@Test3D, @Restored3D) < 0.0001 And Abs(Restored3D\w - 1.0) < 0.0001
    PrintN("[PASS] Plane3D_ProjectTo2D <-> UnprojectTo3D (Lossless STEP Round-Trip)")
  Else
    PrintN("[FAIL] Plane3D_ProjectTo2D <-> UnprojectTo3D")
  EndIf

  ; --- 5. OpenGL Unit Normal Calculation ---
  P0\x = 0 : P0\y = 0 : P0\z = 0
  P1\x = 10: P1\y = 0 : P1\z = 0
  P2\x = 0 : P2\y = 10: P2\z = 0
  If M3Dd::Triangle3D_Normal(@SurfNorm, @P0, @P1, @P2)
    If Abs(SurfNorm\z - 1.0) < 0.0001 And Abs(SurfNorm\w) < 0.0001
      PrintN("[PASS] Triangle3D_Normal (CCW XY Triangle -> Normal = (0,0,1, w=0))")
    EndIf
  EndIf

  ; --- 6. Ray3D_BoxIntersect & Box3D_FromPoints ---
  NewList MeshPts.VECd::TVector()
  AddElement(MeshPts()) : MeshPts()\x = -5 : MeshPts()\y = -5 : MeshPts()\z = 0 : MeshPts()\w = 1
  AddElement(MeshPts()) : MeshPts()\x =  5 : MeshPts()\y =  5 : MeshPts()\z = 8 : MeshPts()\w = 1

  Define.M3Dd::TAABB3D CompBox
  Define.d tEnter, tExit
  M3Dd::Box3D_FromPoints(@CompBox, MeshPts())

  Origin\x = 0 : Origin\y = 0 : Origin\z = 20 : Origin\w = 1
  RayDir\x = 0 : RayDir\y = 0 : RayDir\z = -1 : RayDir\w = 0
  If M3Dd::Ray3D_BoxIntersect(@Origin, @RayDir, @CompBox, @tEnter, @tExit)
    If Abs(tEnter - 12.0) < 0.001 And Abs(tExit - 20.0) < 0.001
      PrintN("[PASS] Ray3D_BoxIntersect (tEnter=12.0 at Z=8, tExit=20.0 at Z=0)")
    EndIf
  EndIf

  ; --- 7. Ray3D_PlaneIntersect (Workplane Picking at Z=1.6mm) ---
  P0\x = 0 : P0\y = 0 : P0\z = 1.6
  P1\x = 10: P1\y = 0 : P1\z = 1.6
  P2\x = 0 : P2\y = 10: P2\z = 1.6
  M3Dd::Plane3D_FromPoints(@Plane, @P0, @P1, @P2)
  Origin\x = 25.0 : Origin\y = 40.0 : Origin\z = 50.0 : Origin\w = 1.0
  If M3Dd::Ray3D_PlaneIntersect(@HitPt, @Origin, @RayDir, @Plane)
    If Abs(HitPt\x - 25.0) < 0.001 And Abs(HitPt\y - 40.0) < 0.001 And Abs(HitPt\z - 1.6) < 0.001
      PrintN("[PASS] Ray3D_PlaneIntersect (Workplane Hit at 25.0, 40.0, 1.6)")
    EndIf
  EndIf

  PrintN("Press ENTER to exit...")
  Input()
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 15
; Folding = ------
; EnableXP
; DPIAware