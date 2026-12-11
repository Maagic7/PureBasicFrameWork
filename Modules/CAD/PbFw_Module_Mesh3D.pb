; ===========================================================================
; FILE   : PbFw_Module_Mesh3D.pb
; NAME   : 3D Indexed CAD Mesh Container Engine [MESH3D::]
; DESC   : Unified 3D geometry hub bridging SMAP:: generational SlotMaps,
; DESC   : OpenGL-ready dense VBO/EBO index arrays, STEP face materials,
; DESC   : M3Dd::TAABB3D bounds, and BVH3D:: ray-picking acceleration trees.
; COMPILER : PureBasic 6.0+
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/12/05
; VERSION  :  0.5 Developer Version
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog:
;
; 2026/12/05 S.Maag : Initial implementation of TMesh3D container with SMAP
;                     handle-to-index baking, OpenGL EBO export, and BVH3D sync
;
;}
;{ TODO:
;  - Optional vertex deduplication hash map (welding coincident STEP vertices)
;  - Smooth vertex normal averaging across shared CAD faces (Phong shading)
;}
; ===========================================================================
; ARCHITECTURE & CAD APPLICATION CONTEXT:
; ===========================================================================
; In a 3D ECAD / STEP viewer, file importers (STEP, STL, VRML, PCB generators)
; need safe, dynamic memory allocation with stable references, whereas GPUs
; (OpenGL/Vulkan) and ray-tracers (BVH3D) require flat, gapless, 64-byte aligned
; arrays indexed by zero-based 32-bit integers.
;
; This module acts as the central geometric hub decoupling CAD file parsers
; from the rendering and collision engines:
;
; 1. TWO-PHASE LIFECYCLE (SAFE CONSTRUCTION -> ZERO-COPY GPU BAKING):
;    - Construction Phase (#SMAP_SPARSE): Importers insert vertices via
;      Mesh_AddVertex() and receive immutable 64-bit generational handles (hPt.q).
;      Vertices can be deleted or cleaned up without invalidating triangle or
;      feature-edge topology references.
;    - Baking Phase (Mesh_BakeForGPU): Compacts all active vertices into a
;      gapless 64-byte aligned memory block (*Mesh\Vertices\Data), resolves all
;      64-bit handles to 32-bit indices inside GPU_TriIndices() for direct OpenGL
;      VBO/EBO DMA upload, and builds the BVH3D acceleration tree.
;
; 2. STEP BREP TOPOLOGY & MATERIAL PRESERVATION:
;    - Stores STEP surface face IDs (FaceId), CAD feature edges (Edges() for
;      crisp wireframe/silhouette overlays), and surface colors/materials
;      (Materials() mapped from STEP COLOUR_RGB entities).
;
; 3. COMPONENT INSTANCING (MEMORY EFFICIENCY FOR DENSE PCBS):
;    - A single TMesh3D instance (including its VBO, EBO, and BVH3D tree) can be
;      shared across hundreds of identical PCB components (e.g., SMD resistors,
;      capacitors, or pins), with each placed instance only storing a pointer to
;      the shared TMesh3D and its own 4x4 placement transformation matrix.
; ===========================================================================

XIncludeFile "..\PbFw_Module_SlotMap.pb"      ; SMAP::  Generational SlotMap Container
XIncludeFile "..\Math\PbFw_Module_M3Dd.pb"    ; M3Dd::  3D Geometry Engine (includes VECd::)
XIncludeFile "..\Math\PbFw_Module_BVH3D.pb"   ; BVH3D:: 3D Bounding Volume Hierarchy Engine

DeclareModule MESH3D

  EnableExplicit
  UseModule VECd
;   UseModule M3Dd

  ; ===========================================================================
  ; CAD SURFACE MATERIAL / COLOR DEFINITION (STEP COLOUR_RGB COMPATIBLE)
  ; ===========================================================================
  Structure TMeshMaterial
    Id.i
    Name.s
    Color.l ; Packed 32-bit RGBA color
    Roughness.f
    Metallic.f
  EndStructure

  ; ===========================================================================
  ; TOPOLOGICAL TRIANGLE RECORD (64-BIT HANDLE PHASE -> 32-BIT GPU EBO PHASE)
  ; ===========================================================================
  Structure TMeshTriRecord
    hPt.q[3]     ; Stable 64-bit SMAP vertex handles during CAD/STEP construction
    Idx.l[3]     ; Baked 32-bit dense array indices for OpenGL Element Buffer (EBO)
    Normal.TVector ; Unit surface normal (w = 0.0) for flat/CAD shading
    FaceId.i     ; STEP ADVANCED_FACE ID for selection & material lookup
    MaterialId.i ; Index into Materials() array
  EndStructure

  ; ===========================================================================
  ; TOPOLOGICAL CAD FEATURE EDGE RECORD (WIREFRAME / SILHOUETTE LINES)
  ; ===========================================================================
  Structure TMeshEdgeRecord
    hPt.q[2]     ; Stable 64-bit SMAP vertex handles
    Idx.l[2]     ; Baked 32-bit dense array indices for OpenGL GL_LINES EBO
    EdgeId.i     ; STEP EDGE_CURVE ID
  EndStructure

  ; ===========================================================================
  ; UNIFIED 3D INDEXED MESH CONTAINER
  ; ===========================================================================
  Structure TMesh3D
    Name.s
    IsBaked.i                 ; #True once vertices are compacted into Dense VBO layout
    *Vertices.SMAP::TSMap     ; 64-byte aligned pool of VECd::TPoint3D (x, y, z, w=1.0)
    Bounds.M3Dd::TAABB3D            ; Overall 3D Axis-Aligned Bounding Box
    BVH.BVH3D::TBVHTree       ; Spatial acceleration tree for O(log N) 3D mouse picking
    Array Triangles.TMeshTriRecord(0)
    TriCount.i
    Array Edges.TMeshEdgeRecord(0)
    EdgeCount.i
    Array Materials.TMeshMaterial(0)
    MaterialCount.i
    Array GPU_TriIndices.l(0) ; Flat contiguous 32-bit index buffer (3 * TriCount) for OpenGL
  EndStructure

  ; --- Lifecycle & Construction API ---
  Declare.i Mesh_Create(Name.s = "", InitialVerts.l = 1024, InitialTris.l = 1024)
  Declare.i Mesh_Destroy(*Mesh.TMesh3D)
  
  Declare.q Mesh_AddVertex(*Mesh.TMesh3D, x.d, y.d, z.d)
  Declare.i Mesh_AddTriangle(*Mesh.TMesh3D, hPtA.q, hPtB.q, hPtC.q, FaceId.i = 0, MaterialId.i = 0)
  Declare.i Mesh_AddEdge(*Mesh.TMesh3D, hPtA.q, hPtB.q, EdgeId.i = 0)
  Declare.i Mesh_AddMaterial(*Mesh.TMesh3D, Name.s, Color.l, Metallic.f = 0.0, Roughness.f = 0.5)

  ; --- GPU Baking & Query API ---
  Declare.i Mesh_BakeForGPU(*Mesh.TMesh3D, BuildBVH.i = #True)
  Declare.i Mesh_RayPick(*Mesh.TMesh3D, *RayOrigin.TVector, *RayDir.TVector, *OutHit.BVH3D::TBVHHitResult)

EndDeclareModule

Module MESH3D

  EnableExplicit
;  UseModule VECd
;   UseModule M3Dd

  ;- ----------------------------------------------------------------------
  ;- Lifecycle & Construction API
  ;- ----------------------------------------------------------------------

  Procedure.i Mesh_Create(Name.s = "", InitialVerts.l = 1024, InitialTris.l = 1024)
    ; ======================================================================
    ; NAME: Mesh_Create
    ; DESC: Allocates and initializes a new TMesh3D container with a 64-byte aligned
    ;       SMAP vertex pool in #SMAP_SPARSE mode for fast CAD/STEP construction.
    ; VAR(Name.s):         Optional component or part name (e.g. STEP PRODUCT name)
    ; VAR(InitialVerts.l): Initial vertex pool capacity (auto-grows as needed)
    ; VAR(InitialTris.l):  Initial triangle array capacity (auto-grows as needed)
    ; RET.i: Pointer to the newly allocated TMesh3D structure, or 0 on failure
    ; ======================================================================
    If InitialVerts < 16 : InitialVerts = 16 : EndIf
    If InitialTris < 16  : InitialTris  = 16 : EndIf

    Protected *Mesh.TMesh3D = AllocateStructure(TMesh3D)
    If *Mesh = 0 : ProcedureReturn 0 : EndIf

    *Mesh\Vertices = SMAP::New(SMAP::#SMAP_SPARSE, SizeOf(TVector), InitialVerts)
    If *Mesh\Vertices = 0
      FreeStructure(*Mesh)
      ProcedureReturn 0
    EndIf

    *Mesh\Name    = Name
    *Mesh\IsBaked = #False
    *Mesh\Bounds\MinPt\x =  1e30 : *Mesh\Bounds\MinPt\y =  1e30 : *Mesh\Bounds\MinPt\z =  1e30 : *Mesh\Bounds\MinPt\w = 1.0
    *Mesh\Bounds\MaxPt\x = -1e30 : *Mesh\Bounds\MaxPt\y = -1e30 : *Mesh\Bounds\MaxPt\z = -1e30 : *Mesh\Bounds\MaxPt\w = 1.0

    ReDim *Mesh\Triangles(InitialTris - 1)
    ReDim *Mesh\Edges(InitialTris - 1)
    ReDim *Mesh\Materials(7)
    ProcedureReturn *Mesh
  EndProcedure

  Procedure.i Mesh_Destroy(*Mesh.TMesh3D)
    If *Mesh = 0 : ProcedureReturn #False : EndIf
    If *Mesh\Vertices : SMAP::Destroy(*Mesh\Vertices) : EndIf
    BVH3D::BVH_Free(@*Mesh\BVH)
    FreeArray(*Mesh\Triangles())
    FreeArray(*Mesh\Edges())
    FreeArray(*Mesh\Materials())
    FreeArray(*Mesh\GPU_TriIndices())
    FreeStructure(*Mesh)
    ProcedureReturn #True
  EndProcedure

  Procedure.q Mesh_AddVertex(*Mesh.TMesh3D, x.d, y.d, z.d)
    ; ======================================================================
    ; NAME: Mesh_AddVertex
    ; DESC: Inserts a 3D vertex (with w=1.0) into the SMAP pool and updates mesh bounds.
    ; VAR(*Mesh.TMesh3D): Pointer to target mesh container
    ; VAR(x.d, y.d, z.d): 3D world or local component coordinates
    ; RET.q: Stable 64-bit generational vertex handle (0 on failure)
    ; ======================================================================
    If *Mesh = 0 : ProcedureReturn 0 : EndIf
    If *Mesh\IsBaked
      SMAP::ConvertToSparse(*Mesh\Vertices)
      *Mesh\IsBaked = #False
    EndIf

    Protected pt.TVector
    pt\x = x : pt\y = y : pt\z = z : pt\w = 1.0
    M3Dd::Box3D_ExpandPoint(@*Mesh\Bounds, @pt)
    ProcedureReturn SMAP::InsertItem(*Mesh\Vertices, @pt)
  EndProcedure

  Procedure.i Mesh_AddTriangle(*Mesh.TMesh3D, hPtA.q, hPtB.q, hPtC.q, FaceId.i = 0, MaterialId.i = 0)
    If *Mesh = 0 : ProcedureReturn -1 : EndIf
    Protected *pA.TVector = SMAP::GetItemPtr(*Mesh\Vertices, hPtA)
    Protected *pB.TVector = SMAP::GetItemPtr(*Mesh\Vertices, hPtB)
    Protected *pC.TVector = SMAP::GetItemPtr(*Mesh\Vertices, hPtC)
    If *pA = 0 Or *pB = 0 Or *pC = 0 : ProcedureReturn -1 : EndIf

    Protected idx.i = *Mesh\TriCount
    Protected cap.i = ArraySize(*Mesh\Triangles()) + 1
    If idx >= cap : ReDim *Mesh\Triangles(cap * 2 - 1) : EndIf

    With *Mesh\Triangles(idx)
      \hPt[0]     = hPtA
      \hPt[1]     = hPtB
      \hPt[2]     = hPtC
      \FaceId     = FaceId
      \MaterialId = MaterialId
      M3Dd::Triangle3D_Normal(@\Normal, *pA, *pB, *pC)
    EndWith

    *Mesh\TriCount + 1
    *Mesh\IsBaked = #False
    ProcedureReturn idx
  EndProcedure

  Procedure.i Mesh_AddEdge(*Mesh.TMesh3D, hPtA.q, hPtB.q, EdgeId.i = 0)
    If *Mesh = 0 : ProcedureReturn -1 : EndIf
    Protected idx.i = *Mesh\EdgeCount
    Protected cap.i = ArraySize(*Mesh\Edges()) + 1
    If idx >= cap : ReDim *Mesh\Edges(cap * 2 - 1) : EndIf

    With *Mesh\Edges(idx)
      \hPt[0] = hPtA
      \hPt[1] = hPtB
      \EdgeId = EdgeId
    EndWith

    *Mesh\EdgeCount + 1
    *Mesh\IsBaked = #False
    ProcedureReturn idx
  EndProcedure

  Procedure.i Mesh_AddMaterial(*Mesh.TMesh3D, Name.s, Color.l, Metallic.f = 0.0, Roughness.f = 0.5)
    If *Mesh = 0 : ProcedureReturn -1 : EndIf
    Protected idx.i = *Mesh\MaterialCount
    Protected cap.i = ArraySize(*Mesh\Materials()) + 1
    If idx >= cap : ReDim *Mesh\Materials(cap * 2 - 1) : EndIf

    With *Mesh\Materials(idx)
      \Id        = idx
      \Name      = Name
      \Color     = Color
      \Metallic  = Metallic
      \Roughness = Roughness
    EndWith

    *Mesh\MaterialCount + 1
    ProcedureReturn idx
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- GPU Baking & Spatial Query API
  ;- ----------------------------------------------------------------------

  ; ======================================================================
  ; NAME: Mesh_BakeForGPU
  ; DESC: Compacts vertices into a gapless 64-byte aligned OpenGL VBO buffer,
  ;       resolves 64-bit handles to 32-bit EBO indices, and builds the BVH3D tree.
  ; VAR(*Mesh.TMesh3D): Pointer to target mesh container
  ; VAR(BuildBVH.i):    #True to automatically build the BVH3D ray-picking tree
  ; RET.i: #True on successful bake, or #False if mesh is empty
  ; ======================================================================
  ; CAD APPLICATION CONTEXT & USAGE:
  ; ===========================================================================
  ; 1. STEP IMPORT TO GPU / BVH PIPELINE:
  ;    Called once after STEP BRep tessellation finishes. Produces a contiguous 
  ;    vertex array (*Mesh\Vertices\Data) and index array (*Mesh\GPU_TriIndices) 
  ;    ready for direct OpenGL VBO/EBO DMA upload and O(log N) mouse picking.
  ; ===========================================================================
  Procedure.i Mesh_BakeForGPU(*Mesh.TMesh3D, BuildBVH.i = #True)
     If *Mesh = 0 Or *Mesh\TriCount < 1 : ProcedureReturn #False : EndIf

    ; 1. Compact SMAP vertices into gapless DENSE layout
    If *Mesh\Vertices\Mode = SMAP::#SMAP_SPARSE
      SMAP::ConvertToDense(*Mesh\Vertices)
    EndIf

    ; 2. Resolve 64-bit handles to dense 32-bit indices & populate OpenGL EBO array
    ReDim *Mesh\GPU_TriIndices(*Mesh\TriCount * 3 - 1)
    Protected i.i, k.i, denseIdx.l
    For i = 0 To *Mesh\TriCount - 1
      For k = 0 To 2
        denseIdx = SMAP::GetItemIndex(*Mesh\Vertices, *Mesh\Triangles(i)\hPt[k])
        If denseIdx < 0 : denseIdx = 0 : EndIf
        *Mesh\Triangles(i)\Idx[k]          = denseIdx
        *Mesh\GPU_TriIndices(i * 3 + k)    = denseIdx
      Next
    Next

    ; 3. Resolve CAD feature edge handles to dense 32-bit indices
    For i = 0 To *Mesh\EdgeCount - 1
      For k = 0 To 1
        denseIdx = SMAP::GetItemIndex(*Mesh\Vertices, *Mesh\Edges(i)\hPt[k])
        If denseIdx < 0 : denseIdx = 0 : EndIf
        *Mesh\Edges(i)\Idx[k] = denseIdx
      Next
    Next

    ; 4. Build BVH3D spatial acceleration tree from compacted triangles
    If BuildBVH
      BVH3D::BVH_Free(@*Mesh\BVH)
      BVH3D::BVH_Init(@*Mesh\BVH, *Mesh\TriCount, 4)
      Protected *VertBuf = SMAP::GetRawDenseBuffer(*Mesh\Vertices)
      Protected *pA.TVector, *pB.TVector, *pC.TVector
      For i = 0 To *Mesh\TriCount - 1
        *pA = *VertBuf + (*Mesh\Triangles(i)\Idx[0] * SizeOf(TVector))
        *pB = *VertBuf + (*Mesh\Triangles(i)\Idx[1] * SizeOf(TVector))
        *pC = *VertBuf + (*Mesh\Triangles(i)\Idx[2] * SizeOf(TVector))
        BVH3D::BVH_AddTriangle(@*Mesh\BVH, *pA, *pB, *pC, *Mesh\Triangles(i)\FaceId)
      Next
      BVH3D::BVH_Build(@*Mesh\BVH)
    EndIf

    *Mesh\IsBaked = #True
    ProcedureReturn #True
  EndProcedure

  Procedure.i Mesh_RayPick(*Mesh.TMesh3D, *RayOrigin.TVector, *RayDir.TVector, *OutHit.BVH3D::TBVHHitResult)
    If *Mesh = 0 Or *OutHit = 0 : ProcedureReturn #False : EndIf
    If Not *Mesh\IsBaked : Mesh_BakeForGPU(*Mesh, #True) : EndIf
    ProcedureReturn BVH3D::BVH_RayIntersect(@*Mesh\BVH, *RayOrigin, *RayDir, *OutHit)
  EndProcedure

EndModule

;- ----------------------------------------------------------------------
;- Integration Unit-Test Suite
;- ----------------------------------------------------------------------
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("MESH3D Integration Unit-Test")
  PrintN("=== Running MESH3D Full Pipeline Integration Test ===")

  Define *CompMesh.MESH3D::TMesh3D = MESH3D::Mesh_Create("IC_QFP64", 16, 16)
  Define matBody.i = MESH3D::Mesh_AddMaterial(*CompMesh, "Epoxy_Black", RGBA(30, 30, 35, 255), 0.1, 0.7)

  ; Add 4 corner vertices + 1 temporary deleted vertex to test sparse->dense compaction
  Define.q v0, vTmp, v1, v2, v3
  v0   = MESH3D::Mesh_AddVertex(*CompMesh,  0.0,  0.0, 2.0)
  vTmp = MESH3D::Mesh_AddVertex(*CompMesh, 99.0, 99.0, 9.0)
  v1   = MESH3D::Mesh_AddVertex(*CompMesh, 10.0,  0.0, 2.0)
  v2   = MESH3D::Mesh_AddVertex(*CompMesh, 10.0, 10.0, 2.0)
  v3   = MESH3D::Mesh_AddVertex(*CompMesh,  0.0, 10.0, 2.0)
  SMAP::DeleteItem(*CompMesh\Vertices, vTmp) ; Force hole in SMAP before baking

  MESH3D::Mesh_AddTriangle(*CompMesh, v0, v1, v2, 501, matBody)
  MESH3D::Mesh_AddTriangle(*CompMesh, v0, v2, v3, 501, matBody)

  If MESH3D::Mesh_BakeForGPU(*CompMesh, #True) And SMAP::GetActiveCount(*CompMesh\Vertices) = 4
    PrintN("[PASS] Mesh_BakeForGPU (4 dense vertices, 6 EBO indices, BVH built)")
  EndIf

  Define.VECd::TVector RayOrig
  Define.VECd::TVector RayDir
  Define Hit.BVH3D::TBVHHitResult
  RayOrig\x = 5.0 : RayOrig\y = 5.0 : RayOrig\z = 20.0 : RayOrig\w = 1.0
  RayDir\x  = 0.0 : RayDir\y  = 0.0 : RayDir\z  = -1.0 : RayDir\w  = 0.0

  If MESH3D::Mesh_RayPick(*CompMesh, @RayOrig, @RayDir, @Hit) And Hit\FaceId = 501 And Abs(Hit\HitPt\z - 2.0) < 0.001
    PrintN("[PASS] Mesh_RayPick (Hit FaceId=" + Str(Hit\FaceId) + " at Z=" + StrD(Hit\HitPt\z, 2) + ")")
  EndIf

  MESH3D::Mesh_Destroy(*CompMesh)
  PrintN("Press ENTER to exit...")
  Input()
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 121
; FirstLine = 93
; Folding = ---
; EnableXP
; DPIAware