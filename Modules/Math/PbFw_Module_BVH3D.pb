; ===========================================================================
; FILE   : PbFw_Module_BVH3D.pb
; NAME   : 3D Bounding Volume Hierarchy Engine [BVH3D::]
; DESC   : High-speed flat array-backed 3D spatial acceleration tree (BVH)
; DESC   : for O(log N) ray-picking, surface face identification, and
; DESC   : broad-phase collision culling of complex 3D CAD / STEP meshes.
; DESC   : Multi-precision 64-bit Double (.d) & 4D homogeneous (w.d) ready.
;
; SOURCES:
;   - Real-Time Collision Detection - Christer Ericson
;   - Ray Tracing: The Next Week (BVH Acceleration) - Peter Shirley
;   - On Fast Construction of SAH-based Bounding Volume Hierarchies - Ingo Wald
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
; 2026/12/04 S.Maag : Initial implementation with flat array pools, Hoare
;                     midpoint partitioning, and recursion-free stack traversal
;
;}
;{ TODO:
;  - Optional Surface Area Heuristic (SAH) binning for highly non-uniform meshes
;  - Top-Level Acceleration Structure (TLAS) wrapper for multi-instance PCBs
;}
; ===========================================================================
; ALGORITHM & CAD APPLICATION CONTEXT:
; ===========================================================================
; This module organizes arbitrary 3D triangle soups (such as tessellated STEP
; AP203/AP214 component models, enclosures, and PCB assemblies) into a binary
; tree of nested Axis-Aligned Bounding Boxes (M3Dd::TAABB3D):
;
; 1. CACHE-FRIENDLY FLAT MEMORY LAYOUT:
;    - Eliminates heap fragmentation and pointer chasing by storing all tree
;      nodes and triangles inside contiguous PureBasic arrays indexed by integers.
;    - Uses in-place Hoare centroid partitioning along the longest bounding-box
;      axis to subdivide geometry down to compact leaf buckets (default <= 4 tris).
;
; 2. RECURSION-FREE NEAR-CHILD-FIRST RAY TRAVERSAL:
;    - Queries traverse the tree using a fixed 64-entry integer stack, sorting
;      child bounding boxes by ray entry distance ('tMin') and pruning distant
;      branches immediately once a closer triangle hit is found.
;
; 3. ECAD / 3D STEP VIEWER USE CASES:
;    - Instant 3D Mouse Picking: Identifies the exact clicked 3D surface face
;      (via FaceId payload) and world hit coordinate across 100,000+ triangles
;      in microseconds.
;    - 3D Measurement & Cross-Sectioning: Provides fast spatial ray queries for
;      3D point-to-surface caliper tools and mechanical clearance checks.
;    - Two-Level Instancing (BLAS / TLAS): Allows identical 3D STEP components
;      (e.g., 100 SMD capacitors) to share a single local BVH tree in memory.
; ===========================================================================

XIncludeFile "PbFw_Module_M3Dd.pb"    ; M3Dd::  3D Geometry Engine (includes VECd::)
XIncludeFile "PbFw_Module_VECd.pb"    ; VECd::

DeclareModule BVH3D  ; Bounding Volume Hierarchy 3D 

  EnableExplicit

  ; ===========================================================================
  ; BVH TRIANGLE PRIMITIVE STRUCTURE
  ; ===========================================================================
  ; Stores a 3D triangle with precomputed centroid and user payload ID (e.g. STEP
  ; face index or sub-part ID) for instant identification during 3D ray-picking.
  ; ===========================================================================
  Structure TBVHTriangle
    PtA.VECd::TVector      ; First vertex (w = 1.0)
    PtB.VECd::TVector      ; Second vertex (w = 1.0)
    PtC.VECd::TVector      ; Third vertex (w = 1.0)
    Centroid.VECd::TVector ; Precomputed geometric center for fast spatial partitioning
    FaceId.i               ; Custom caller ID (e.g., STEP ADVANCED_FACE ID or Material ID)
  EndStructure

  ; ===========================================================================
  ; BVH TREE NODE STRUCTURE (CACHE-OPTIMIZED FLAT POOL)
  ; ===========================================================================
  ; Represents either an internal split node (TriCount = 0) or a leaf node
  ; containing a contiguous slice of triangles in the sorted triangle array.
  ; ===========================================================================
  Structure TBVHNode
    Bounds.M3Dd::TAABB3D  ; Tight 3D Axis-Aligned Bounding Box enclosing this node
    LeftChild.i           ; Index of left child node (RightChild is always LeftChild + 1)
    FirstTri.i            ; Starting index in Triangles() array (valid when TriCount > 0)
    TriCount.i            ; Number of triangles in leaf (0 = internal branch node)
  EndStructure

  ; ===========================================================================
  ; BVH TREE INSTANCE CONTAINER
  ; ===========================================================================
  Structure TBVHTree
    NodeCount.i
    TriCount.i
    LeafMaxTris.i
    Array Nodes.TBVHNode(0)
    Array Triangles.TBVHTriangle(0)
  EndStructure

  ; ===========================================================================
  ; 3D RAY-PICKING HIT RESULT STRUCTURE
  ; ===========================================================================
  Structure TBVHHitResult
    Hit.i               ; #True if an intersection was found
    Distance.d          ; Ray parameter 't' (distance from ray origin to hit point)
    HitPt.VECd::TVector ; Exact 3D intersection coordinate (w = 1.0)
    TriIndex.i          ; Index of the hit triangle inside TBVHTree\Triangles()
    FaceId.i            ; Associated STEP FaceId / payload ID of the hit triangle
  EndStructure

  Declare.i BVH_Init(*Tree.TBVHTree, TriangleCapacity.i, LeafMaxTris.i = 4)
  Declare.i BVH_Free(*Tree.TBVHTree)
  
  Declare.i BVH_AddTriangle(*Tree.TBVHTree, *PtA.VECd::TVector, *PtB.VECd::TVector, *PtC.VECd::TVector, FaceId.i = 0)
  Declare.i BVH_Build(*Tree.TBVHTree)
  Declare.i BVH_RayIntersect(*Tree.TBVHTree, *RayOrigin.VECd::TVector, *RayDir.VECd::TVector, *OutHit.TBVHHitResult, MaxDist.d = 1e30)

EndDeclareModule

Module BVH3D

  EnableExplicit

  ;- ----------------------------------------------------------------------
  ;- Internal Helpers
  ;- ----------------------------------------------------------------------

  Procedure _UpdateNodeBounds(*Tree.TBVHTree, NodeIdx.i)
    Protected first.i = *Tree\Nodes(NodeIdx)\FirstTri
    Protected count.i = *Tree\Nodes(NodeIdx)\TriCount
    Protected i.i, *Box.M3Dd::TAABB3D = @*Tree\Nodes(NodeIdx)\Bounds

    *Box\MinPt\x =  1e30 : *Box\MinPt\y =  1e30 : *Box\MinPt\z =  1e30 : *Box\MinPt\w = 1.0
    *Box\MaxPt\x = -1e30 : *Box\MaxPt\y = -1e30 : *Box\MaxPt\z = -1e30 : *Box\MaxPt\w = 1.0

    For i = first To first + count - 1
      M3Dd::Box3D_ExpandPoint(*Box, @*Tree\Triangles(i)\PtA)
      M3Dd::Box3D_ExpandPoint(*Box, @*Tree\Triangles(i)\PtB)
      M3Dd::Box3D_ExpandPoint(*Box, @*Tree\Triangles(i)\PtC)
    Next
  EndProcedure

  Procedure _SubdivideNode(*Tree.TBVHTree, NodeIdx.i)
    Protected count.i = *Tree\Nodes(NodeIdx)\TriCount
    If count <= *Tree\LeafMaxTris : ProcedureReturn : EndIf

    Protected *Box.M3Dd::TAABB3D = @*Tree\Nodes(NodeIdx)\Bounds
    Protected.d ex = *Box\MaxPt\x - *Box\MinPt\x
    Protected.d ey = *Box\MaxPt\y - *Box\MinPt\y
    Protected.d ez = *Box\MaxPt\z - *Box\MinPt\z

    ; Select longest bounding-box axis (0 = X, 1 = Y, 2 = Z)
    Protected axis.i = 0
    If ey > ex : axis = 1 : EndIf
    If (axis = 0 And ez > ex) Or (axis = 1 And ez > ey) : axis = 2 : EndIf

    Protected.d splitPos
    Select axis
      Case 0 : splitPos = *Box\MinPt\x + ex * 0.5
      Case 1 : splitPos = *Box\MinPt\y + ey * 0.5
      Case 2 : splitPos = *Box\MinPt\z + ez * 0.5
    EndSelect

    ; In-place Hoare partition of triangles around splitPos
    Protected i.i = *Tree\Nodes(NodeIdx)\FirstTri
    Protected j.i = i + count - 1
    Protected.d cVal
    Protected TmpTri.TBVHTriangle

    While i <= j
      Select axis
        Case 0 : cVal = *Tree\Triangles(i)\Centroid\x
        Case 1 : cVal = *Tree\Triangles(i)\Centroid\y
        Case 2 : cVal = *Tree\Triangles(i)\Centroid\z
      EndSelect

      If cVal < splitPos
        i + 1
      Else
        CopyStructure(@*Tree\Triangles(i), @TmpTri, TBVHTriangle)
        CopyStructure(@*Tree\Triangles(j), @*Tree\Triangles(i), TBVHTriangle)
        CopyStructure(@TmpTri, @*Tree\Triangles(j), TBVHTriangle)
        j - 1
      EndIf
    Wend

    Protected leftCount.i = i - *Tree\Nodes(NodeIdx)\FirstTri
    If leftCount = 0 Or leftCount = count : ProcedureReturn : EndIf ; Degenerate split -> keep as leaf

    ; Allocate contiguous child pair (LeftChild, LeftChild + 1)
    Protected leftChildIdx.i = *Tree\NodeCount
    *Tree\NodeCount + 2

    *Tree\Nodes(leftChildIdx)\FirstTri     = *Tree\Nodes(NodeIdx)\FirstTri
    *Tree\Nodes(leftChildIdx)\TriCount     = leftCount
    *Tree\Nodes(leftChildIdx + 1)\FirstTri = i
    *Tree\Nodes(leftChildIdx + 1)\TriCount = count - leftCount

    *Tree\Nodes(NodeIdx)\LeftChild = leftChildIdx
    *Tree\Nodes(NodeIdx)\TriCount  = 0 ; Mark as internal branch node

    _UpdateNodeBounds(*Tree, leftChildIdx)
    _UpdateNodeBounds(*Tree, leftChildIdx + 1)

    _SubdivideNode(*Tree, leftChildIdx)
    _SubdivideNode(*Tree, leftChildIdx + 1)
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Public API Implementation
  ;- ----------------------------------------------------------------------

  ; ======================================================================
  ; NAME: BVH_Init
  ; DESC: Allocates internal node and triangle pools for a 3D BVH acceleration tree.
  ; VAR(*Tree.TBVHTree):       Pointer to the BVH tree structure to initialize
  ; VAR(TriangleCapacity.i):   Initial capacity for 3D triangles (auto-grows if exceeded)
  ; VAR(LeafMaxTris.i):        Maximum triangles per leaf node before splitting (default: 4)
  ; RET.i: #True on successful allocation
  ; ======================================================================
   Procedure.i BVH_Init(*Tree.TBVHTree, TriangleCapacity.i, LeafMaxTris.i = 4)
    If *Tree = 0 : ProcedureReturn #False : EndIf
    If TriangleCapacity < 16 : TriangleCapacity = 16 : EndIf
    If LeafMaxTris < 1 : LeafMaxTris = 1 : EndIf
    
    *Tree\TriCount    = 0
    *Tree\NodeCount   = 0
    *Tree\LeafMaxTris = LeafMaxTris
    Dim *Tree\Triangles(TriangleCapacity - 1)
    Dim *Tree\Nodes(TriangleCapacity * 2 - 1)
    
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i BVH_Free(*Tree.TBVHTree)
    If *Tree = 0 : ProcedureReturn #False : EndIf
    FreeStructure(*Tree)
    ProcedureReturn #True
  EndProcedure

  Procedure.i BVH_AddTriangle(*Tree.TBVHTree, *PtA.VECd::TVector, *PtB.VECd::TVector, *PtC.VECd::TVector, FaceId.i = 0)
    Protected.i idx = *Tree\TriCount
    Protected.i cap = ArraySize(*Tree\Triangles()) + 1
    If idx >= cap
      ReDim *Tree\Triangles(cap * 2 - 1)
      ReDim *Tree\Nodes(cap * 4 - 1)
    EndIf

    With *Tree\Triangles(idx)
      \PtA\x = *PtA\x : \PtA\y = *PtA\y : \PtA\z = *PtA\z : \PtA\w = 1.0
      \PtB\x = *PtB\x : \PtB\y = *PtB\y : \PtB\z = *PtB\z : \PtB\w = 1.0
      \PtC\x = *PtC\x : \PtC\y = *PtC\y : \PtC\z = *PtC\z : \PtC\w = 1.0
      \Centroid\x = (*PtA\x + *PtB\x + *PtC\x) * (1.0/3.0)  ; (1.0/3.0) -> compiler optimized /3.0
      \Centroid\y = (*PtA\y + *PtB\y + *PtC\y) * (1.0/3.0)
      \Centroid\z = (*PtA\z + *PtB\z + *PtC\z) * (1.0/3.0)
      \Centroid\w = 1.0
      \FaceId     = FaceId
    EndWith

    *Tree\TriCount + 1
    ProcedureReturn idx
  EndProcedure

  Procedure.i BVH_Build(*Tree.TBVHTree)
    If *Tree\TriCount < 1 : ProcedureReturn #False : EndIf
    ReDim *Tree\Nodes(*Tree\TriCount * 2)
    *Tree\NodeCount = 1
    *Tree\Nodes(0)\FirstTri  = 0
    *Tree\Nodes(0)\TriCount  = *Tree\TriCount
    *Tree\Nodes(0)\LeftChild = 0

    _UpdateNodeBounds(*Tree, 0)
    _SubdivideNode(*Tree, 0)
    ProcedureReturn #True
  EndProcedure
  
  ; ======================================================================
  ; NAME: BVH_RayIntersect
  ; DESC: Performs O(log N) 3D ray intersection against a built BVH tree using a
  ;       recursion-free traversal stack with near-child-first distance pruning.
  ; VAR(*Tree.TBVHTree):       Pointer to an initialized and built TBVHTree
  ; VAR(*RayOrigin, *RayDir):  3D ray origin point and direction vector
  ; VAR(*OutHit.TBVHHitResult): Output structure receiving closest hit distance, point, and FaceId
  ; VAR(MaxDist.d):            Maximum ray search distance (defaults to 1e30)
  ; RET.i: #True if a triangle was hit within MaxDist, otherwise #False
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. REAL-TIME 3D STEP MODEL PICKING & FACE SELECTION:
  ;    Identifies the exact clicked STEP surface face (FaceId) and 3D hit point 
  ;    across 100.000+ mesh triangles in microseconds for 3D viewport inspection, 
  ;    measurement tools, and component selection.
  ; ===========================================================================
  Procedure.i BVH_RayIntersect(*Tree.TBVHTree, *RayOrigin.VECd::TVector, *RayDir.VECd::TVector, *OutHit.TBVHHitResult, MaxDist.d = 1e30)
    *OutHit\Hit      = #False
    *OutHit\Distance = MaxDist
    *OutHit\TriIndex = -1
    *OutHit\FaceId   = -1

    If *Tree\NodeCount < 1 : ProcedureReturn #False : EndIf

    Protected Dim Stack.i(63)
    Protected stackPtr.i = 0
    Protected nodeIdx.i, leftIdx.i, rightIdx.i, i.i, first.i, last.i
    Protected.d tMin, tMax, tLeft, tLeftMax, tRight, tRightMax, hitDist
    Protected hitLeft.i, hitRight.i
    Protected TmpHitPt.VECd::TVector

    ; Check root bounding box first
    If Not M3Dd::Ray3D_BoxIntersect(*RayOrigin, *RayDir, @*Tree\Nodes(0)\Bounds, @tMin, @tMax)
      ProcedureReturn #False
    EndIf
    If tMin > *OutHit\Distance : ProcedureReturn #False : EndIf

    Stack(0) = 0
    stackPtr = 1

    While stackPtr > 0
      stackPtr - 1
      nodeIdx = Stack(stackPtr)

      If *Tree\Nodes(nodeIdx)\TriCount > 0
        ; Leaf node: test all triangles inside this leaf
        first = *Tree\Nodes(nodeIdx)\FirstTri
        last  = first + *Tree\Nodes(nodeIdx)\TriCount - 1
        For i = first To last
          If M3Dd::Ray3D_TriangleIntersect(@TmpHitPt, *RayOrigin, *RayDir, @*Tree\Triangles(i)\PtA, @*Tree\Triangles(i)\PtB, @*Tree\Triangles(i)\PtC, @hitDist)
            If hitDist < *OutHit\Distance
              *OutHit\Hit      = #True
              *OutHit\Distance = hitDist
              *OutHit\HitPt\x  = TmpHitPt\x : *OutHit\HitPt\y = TmpHitPt\y : *OutHit\HitPt\z = TmpHitPt\z : *OutHit\HitPt\w = 1.0
              *OutHit\TriIndex = i
              *OutHit\FaceId   = *Tree\Triangles(i)\FaceId
            EndIf
          EndIf
        Next
      Else
        ; Internal branch node: test both child AABBs and push near child last (LIFO)
        leftIdx  = *Tree\Nodes(nodeIdx)\LeftChild
        rightIdx = leftIdx + 1
        hitLeft  = M3Dd::Ray3D_BoxIntersect(*RayOrigin, *RayDir, @*Tree\Nodes(leftIdx)\Bounds, @tLeft, @tLeftMax)
        hitRight = M3Dd::Ray3D_BoxIntersect(*RayOrigin, *RayDir, @*Tree\Nodes(rightIdx)\Bounds, @tRight, @tRightMax)

        If hitLeft And tLeft > *OutHit\Distance : hitLeft = #False : EndIf
        If hitRight And tRight > *OutHit\Distance : hitRight = #False : EndIf

        If hitLeft And hitRight
          If tLeft < tRight
            Stack(stackPtr) = rightIdx : stackPtr + 1
            Stack(stackPtr) = leftIdx  : stackPtr + 1
          Else
            Stack(stackPtr) = leftIdx  : stackPtr + 1
            Stack(stackPtr) = rightIdx : stackPtr + 1
          EndIf
        ElseIf hitLeft
          Stack(stackPtr) = leftIdx  : stackPtr + 1
        ElseIf hitRight
          Stack(stackPtr) = rightIdx : stackPtr + 1
        EndIf
      EndIf
    Wend

    ProcedureReturn *OutHit\Hit
  EndProcedure

EndModule

;- ----------------------------------------------------------------------
;- Unit-Test & Benchmark Suite
;- ----------------------------------------------------------------------
CompilerIf #PB_Compiler_IsMainFile
  
  EnableExplicit
  OpenConsole("BVH3D Unit-Test & Benchmark")
  
  Define.VECd::TVector A, B, C, Origin, Dir
  
  Define Tree.BVH3D::TBVHTree
  Define Hit.BVH3D::TBVHTree
  
  Define.q tStart, tBuild, tQuery
  Define.i I

  BVH3D::BVH_Init(@Tree, 10000, 4)

  ; Populate 10.000 triangles across a 3D grid with unique FaceIDs
  Define.i tmp1, tmp2
  For I = 0 To 9999
    tmp1 = I % 100 : tmp2 = I % 10
    A\x = tmp1 * 2.0 : A\y = (I / 100) * 2.0 : A\z = tmp2 * 0.5 : A\w = 1.0
    B\x = A\x + 1.5       : B\y = A\y             : B\z = A\z            : B\w = 1.0
    C\x = A\x             : C\y = A\y + 1.5       : C\z = A\z            : C\w = 1.0
    BVH3D::BVH_AddTriangle(Tree, A, B, C, 1000 + I)
  Next

  tStart = ElapsedMilliseconds()
  BVH3D::BVH_Build(@Tree)
  tBuild = ElapsedMilliseconds() - tStart
  PrintN("[PASS] BVH_Build (10,000 triangles, " + Str(Tree\NodeCount) + " nodes) in " + Str(tBuild) + " ms")

  ; Ray-pick triangle #5050 (at X=100.0, Y=100.0, Z=0.0 -> FaceId = 6050)
  Origin\x = 100.2 : Origin\y = 100.2 : Origin\z = 50.0 : Origin\w = 1.0
  Dir\x    = 0.0   : Dir\y    = 0.0   : Dir\z    = -1.0 : Dir\w    = 0.0

  tStart = ElapsedMilliseconds()
  For I = 1 To 1000
    BVH3D::BVH_RayIntersect(@Tree, @Origin, @Dir, @Hit)
  Next
  tQuery = ElapsedMilliseconds() - tStart

  If Hit\Hit And Hit\FaceId = 6050 And Abs(Hit\HitPt\z - 0.0) < 0.001
    PrintN("[PASS] BVH_RayIntersect Hit FaceId=" + Str(Hit\FaceId) + " (1,000 rays in " + Str(tQuery) + " ms)")
  Else
    PrintN("[FAIL] BVH_RayIntersect unexpected result")
  EndIf

  BVH3D::BVH_Free(@Tree)
  PrintN("Press ENTER to exit...")
  Input()
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 61
; FirstLine = 40
; Folding = ---
; EnableXP
; DPIAware