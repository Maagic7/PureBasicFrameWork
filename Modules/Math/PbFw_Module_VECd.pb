; ===========================================================================
; FILE : PbFw_Module_VECTORd.pb
; NAME : PureBasic Framework : Module VECTORd [VECd::]
; DESC : Double precicion Vector Library
; DESC : using the MMX, SSE Registers, to speed up vector operations
; DESC : For single precicion Vectors use VECTORf [VECf::]
;   Lazarus Free Pascal SEE optimation
;     https://wiki.freepascal.org/SSE/de
;   PurePasic 3DDrawing Module
;     https://www.purebasic.fr/german/viewtopic.php?t=22128&hilit=3DDrawing
;   Orcacel SEE Dokumentation
;     https://docs.oracle.com/cd/E26502_01/html/E28388/eojde.html
;   AMD Software Optimization Guide for AMD64 Processors
;     https://www.amd.com/system/files/TechDocs/25112.PDF
;   A full description of the Intel Assembler Commands
;     https://hjlebbink.github.io/x86doc/
;   LMU Munich: Coumputer Grafics (Prof. Dr. Ing. Axel Hope)
;
;   Einführung in die Computergrafik
;   Thomas Jung
;   Geometrische Transformationen: https://www.youtube.com/watch?v=h7xqgVcRgXA
;   Verdeckung : https://www.youtube.com/watch?v=ZxX_lMRU2_o
;   Beleuchtung : https://www.youtube.com/watch?v=mYTy10L6osU

;   Prof. Dr. Phillip Jenke
;   Polygonale Netze: https://www.youtube.com/watch?v=cItuE_CUUgE&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=2 
;   Kamera:      https://www.youtube.com/watch?v=DqpgUiVDiQc&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=3
;   Szenengraph: https://www.youtube.com/watch?v=WaH2JP9lNs0&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=4
;   Geometrische Formen: https://www.youtube.com/watch?v=6uc7MHoz40I&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=5
;   Matrizen   : https://www.youtube.com/watch?v=iu833P760Bc&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=6
;   Transformationen: https://www.youtube.com/watch?v=2LpwLnj92UM&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=7
;   Rendering Pipeline: https://www.youtube.com/watch?v=NTbDKecTk_0&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=8
;   Baryzentrische Koordinaten: https://www.youtube.com/watch?v=aUBh02MOOk8&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=9
;   Halbkanten-Datenstruktur: https://www.youtube.com/watch?v=aX3wJz5eHkc&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=10
;   Glättung: https://www.youtube.com/watch?v=P97SJu6-N0A&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=11
;   SUBdivision: https://www.youtube.com/watch?v=gKiodYX1LZk&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=12
;   Fehlerquadriken: https://www.youtube.com/watch?v=nxYVdeuaDr4&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=13
;   Beleuchtungsmodelle: https://www.youtube.com/watch?v=UDR3MQdNLVI&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=14
;   Shading:  https://www.youtube.com/watch?v=Vv7cLcOzolA&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=15
;   Material: https://www.youtube.com/watch?v=eK8bzMWhsJQ&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=16
;   Schatten: https://www.youtube.com/watch?v=3ECs3GVHSbg&list=PLx-ZSX5Ln14w3l_Vwym9Iw4vHthOLN6TJ&index=17
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2022/12/04
; VERSION  :  0.61 Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog: 
; 2026/12/24 S.Maag : changed wrong float* to double*
; 2026/12/06 S.Maag : completely reworked version. Using C-Backend and C Vector optimation
;                     ASM Code completely removed. Standardisized function Names

; 2025/11/13 S.Maag : adapted to new PbFw_ASM_Macros.pbi Version which now need EnableASM
; 2024/09/08 S.Maag : added new Module local configurations
; 2024/08/15 S.Maag : added SeMatrixRotAxis and SetMatrixRotXYZ with direct calculation : 
;                     solved Code Error in Vector_Lerp and Vector_Remap
; 2024/07/23 S.Maag : changed wrong PS commands to PD commands in ASM Macros Vector Min, Max, MinMax
; 2024/02/24 S.Maag : included "PbFw_ASM_Macros.pbi"
; 2023/07/29 S.Maag : changed come comments
; 2023/03/19 S.Maag : added Vector_Lerp, Vector_InverseLerp, Vector_Rempap
; 2023/02/18 S.Maag : integrated FrameWork Contol Module PbFw::
; 2023/02/16 S.Maag : some Bugfixes 
; 2022/12/11 S.Maag : added SetMatrix-Functions
;}
;{ TODO:
;}
; ===========================================================================

; XIncludeFile "..\PbFw_Module_VECd.pb"        ; VECd::      Double precicion Vector Library

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------
XIncludeFile "..\PbFw_Module_PbFw.pb"         ; PbFw::     FrameWork control Module
XIncludeFile "..\PbFw_Module_Debug.pb"        ; DBG::      Debug Module

XIncludeFile "..\PbFw_Module_PX.pb"          ; PX::      Purebasic Extention Module

CompilerIf #PB_Compiler_Backend = #PB_Backend_C
   ; include the C Vector Functoions
  XIncludeFile "PbFw_HeaderSection_C_universal_Vector.pbi"  ; using universal Vector (should be cross Plattform)
  ;XIncludeFile "PbFw_HeaderSection_C_AvxSse_Vector.pbi"   ; using direct x64 Vector intrinsic (x64 only)
CompilerEndIf
  
DeclareModule VECd
    
  EnableExplicit
  
  Enumeration 1
    #Code_Classic    ; Classic PB Code
    #Code_C_Vector   ; x64 C intrinsics for SSE & AVX
    ;#Code_ASM_SseAvx ; x64 direct Assembler SSE & AVX
    ;#Code_ArmSimd    ; ARM Neon SIMD
  EndEnumeration
  
  CompilerIf #PB_Compiler_Backend = #PB_Backend_C
   #CompileCode = #Code_C_Vector 
   ;#CompileCode = #Code_Classic  
  CompilerElse
    #CompileCode = #Code_Classic  
  CompilerEndIf
  
  ; ----------------------------------------------------------------------
  ; set the correct real Type Macro for VectorMacros
  Macro real
    d
  EndMacro
  XIncludeFile "PbFw_PB_VectorMacros.pbi"
  ; ----------------------------------------------------------------------

  ; ----------------------------------------------------------------------
  ;- STRUCTURES and CONSTANTS
  ;- ----------------------------------------------------------------------
         
  Structure TPoint2D
    X.d          
    Y.d          
  EndStructure
  
  #VEC_X = 0
  #VEC_Y = 1
  #VEC_Z = 2
  #VEC_W = 3
   
  Structure TVector Align 8 ; Double precicion Vector [32 Bytes / 256 Bit]
    StructureUnion
      v.d[0]          ; virutal Array  v[0]=x, v[1]=y, v[2]=z, v[3]=w
      Pt2D.TPoint2D[0]
    EndStructureUnion
    x.d
    y.d
    z.d  
    w.d
  EndStructure
  
  Structure TQuaternion Extends TVector
  EndStructure

  Debug "SyzeOf(VECd::TVector) = " + SizeOf(TVector)
  
  ; we need this construction of a Matrix because in common C and Pascal Code 
  ; it's in this way
  ; ------------------
  ; m11  m12  m13  m14
  ; m21  m22  m23  m24
  ; m31  m32  m33  m34
  ; m41  m42  m43  m44
  ; ------------------
  ; This is the C-Definition of a TMatrix3D
  ;         struct
  ;             float m11;
  ;             float m12;
  ;             float m13;
  ;             float m21;
  ;             float m22;
  ;             float m23;
  ;             float m31;
  ;             float m32;
  ;             float m33;
     
  Structure TMatrix     ; Double precicion Matrix
    StructureUnion
      v.TVector[0]      ; Vector interpretation of the Matrix Structure
      Pt2D.TPoint2D[0]  ; Point interpretation of the Matrix Structure
    EndStructureUnion
    m11.d : m12.d : m13.d : m14.d    
    m21.d : m22.d : m23.d : m24.d
    m31.d : m32.d : m33.d : m34.d   
    m41.d : m42.d : m43.d : m44.d
  EndStructure

  Declare vecAdd(*out.TVector, *a.TVector, *b.TVector)
  Declare vecSub(*out.TVector, *a.TVector, *b.TVector)
  Declare vecMul(*out.TVector, *a.TVector, *b.TVector)
  Declare vecDiv(*out.TVector, *a.TVector, *b.TVector)
  Declare vecAnd(*out.TVector, *a.TVector, *b.TVector)
  Declare vecOr(*out.TVector, *a.TVector, *b.TVector)
  Declare vecXOr(*out.TVector, *a.TVector, *b.TVector)
  Declare vecSqrt(*out.TVector, *a.TVector)
  Declare vecMin(*out.TVector, *a.TVector, *b.TVector)
  Declare vecMax(*out.TVector, *a.TVector, *b.TVector)
  Declare.d vecDot(*a.TVector, *b.TVector)
  Declare.d vecLength(*a.TVector)
  Declare vecNormalize(*out.TVector, *a.TVector)
  Declare vecCross(*out.TVector, *a.TVector, *b.TVector)
  Declare vecLerp(*out.TVector, *a.TVector, *b.TVector, t.d)
  
  Declare matIdentity(*out.TMatrix)
  Declare matTranspose(*out.TMatrix, *m.TMatrix)
  Declare matMul(*out.TMatrix, *a.TMatrix, *b.TMatrix)
  Declare matVecMul(*out.TVector, *v.TVector, *m.TMatrix)
  Declare matTranslation(*out.TMatrix, x.d, y.d, z.d)
  Declare matScale(*out.TMatrix, sx.d, sy.d, sz.d)
  Declare matRotationX(*out.TMatrix, angleRad.d)
  Declare matRotationY(*out.TMatrix, angleRad.d)
  Declare matRotationZ(*out.TMatrix, angleRad.d)
  Declare.i matInverse(*out.TMatrix, *m.TMatrix)
  
  Declare vecAddArray(*out.TVector, *a.TVector, *b.TVector, count.i)
  Declare vecSubArray(*out.TVector, *a.TVector, *b.TVector, count.i)
  Declare vecMulArray(*out.TVector, *a.TVector, *b.TVector, count.i)
  Declare vecScaleArray(*out.TVector, *a.TVector, scale.d, count.i)
  Declare matVecMulArray(*out.TVector, *v.TVector, *m.TMatrix, count.i)
  
    ; Quaternion
  Declare quatIdentity(*out.TQuaternion)
  Declare quatNormalize(*out.TQuaternion, *q.TQuaternion)
  Declare quatMul(*out.TQuaternion, *q1.TQuaternion, *q2.TQuaternion)
  Declare quatFromAxisAngle(*out.TQuaternion, *axis.TVector, angleRad.d)
  Declare quatFromEuler(*out.TQuaternion, pitchX.d, yawY.d, rollZ.d)
  Declare quatSlerp(*out.TQuaternion, *q1.TQuaternion, *q2.TQuaternion, t.d)
  Declare quatToMatrix(*out.TMatrix, *q.TQuaternion)
  
  ;- Camera  
  ; Left Hand
  Declare matLookAtLH(*out.TMatrix, *eye.TVector, *target.TVector, *up.TVector)
  Declare matPerspectiveFovLH(*out.TMatrix, fovYRad.d, aspect.d, zNear.d, zFar.d)
  Declare matOrthoLH(*out.TMatrix, width.d, height.d, zNear.d, zFar.d)
  
  ; Right Hand
  Declare matLookAtRH(*out.TMatrix, *eye.TVector, *target.TVector, *up.TVector)
  Declare matPerspectiveFovRH(*out.TMatrix, fovYRad.d, aspect.d, zNear.d, zFar.d)
  Declare matOrthoRH(*out.TMatrix, width.d, height.d, zNear.d, zFar.d)
  
  ; Frustum Culling, Viewpoint Culling
  
  ; Frustum plane indices
  #FRUSTUM_LEFT   = 0
  #FRUSTUM_RIGHT  = 1
  #FRUSTUM_BOTTOM = 2
  #FRUSTUM_TOP    = 3
  #FRUSTUM_NEAR   = 4
  #FRUSTUM_FAR    = 5

  ; Visibility test return codes
  #CULL_OUTSIDE   = 0
  #CULL_INTERSECT = 1
  #CULL_INSIDE    = 2

  ; 6 planes stored as 4D TVectors (x, y, z = normal, w = distance)
  Structure TFrustum
    plane.TVector[6]
  EndStructure

  Declare frustumExtract(*out.TFrustum, *viewProj.TMatrix, normalizePlanes.i = #True)
  Declare.i frustumTestPoint(*frustum.TFrustum, *point.TVector)
  Declare.i frustumTestSphere(*frustum.TFrustum, *center.TVector, radius.d) ; Use radius.d in VECd
  Declare.i frustumTestAABB(*frustum.TFrustum, *minBox.TVector, *maxBox.TVector)
  
; 3D Ray for Mouse Picking & Raycasting
  Structure TRay
    origin.TVector ; Start point in world space (w = 1.0)
    dir.TVector    ; Normalized direction vector (w = 0.0)
  EndStructure

  Declare.i rayFromScreen(*outRay.TRay, mouseX.d, mouseY.d, screenW.d, screenH.d, *view.TMatrix, *proj.TMatrix)
  Declare.i rayIntersectSphere(*ray.TRay, *center.TVector, radius.d, *outDist.Double = 0)
  Declare.i rayIntersectAABB(*ray.TRay, *minBox.TVector, *maxBox.TVector, *outDist.Double = 0)
  Declare.i rayIntersectPlane(*ray.TRay, *plane.TVector, *outDist.Double = 0)
  
  ; How to use RayPicking
  ; Define ray.TRay, hitDist.f, hitPoint.TVector
  ; If rayFromScreen(ray, WindowMouseX(0), WindowMouseY(0), 1920, 1080, mView, mProj)
  ;   If rayIntersectSphere(ray, objCenter, objRadius, @hitDist)
  ;     ; Exakten 3D-Trefferpunkt berechnen: hitPoint = origin + dir * hitDist
  ;     hitPoint\x = ray\origin\x + (ray\dir\x * hitDist)
  ;     hitPoint\y = ray\origin\y + (ray\dir\y * hitDist)
  ;     hitPoint\z = ray\origin\z + (ray\dir\z * hitDist)
  ;     hitPoint\w = 1.0
  ;   EndIf
  ; EndIf
EndDeclareModule

Module VECd
  #DET_EPSILON = 1e-14 
  
  EnableExplicit
  #CheckPointer = #True
  
   Macro CheckPtr3(p1, p2, p3, _procName)
    CompilerIf #PB_Compiler_Debugger And #CheckPointer=#True
      If p1 = 0 Or p2 = 0 Or p3 = 0
        DebuggerError(#PB_Compiler_Module + "::" + _procName)
      EndIf
    CompilerEndIf
  EndMacro

  Macro CheckPtr2(p1, p2, _procName)
    CompilerIf #PB_Compiler_Debugger And #CheckPointer=#True
      If p1 = 0 Or p2 = 0
        DebuggerError(#PB_Compiler_Module +  "::" + _procName)
      EndIf
    CompilerEndIf
  EndMacro
  
  Macro CheckPtr1(p1, _procName)
    CompilerIf #PB_Compiler_Debugger And #CheckPointer=#True
      If p1 = 0
        DebuggerError(#PB_Compiler_Module + "::" + _procName)
      EndIf
    CompilerEndIf
  EndMacro

  Procedure vecAdd(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_add_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecAdd(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecSub(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_sub_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecSub(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecMul(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mul_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecMul(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecDiv(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_div_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecDiv(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecAnd(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_and_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecAnd(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecOr(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_or_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecOr(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecXOr(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_xor_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecXor(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecSqrt(*out.TVector, *a.TVector)
    CheckPtr2(*out, *a, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_sqrt_pd((double*)p_out, (const double*)p_a);
      CompilerDefault
        mac_vecSqrt(*out, *a)
    CompilerEndSelect
  EndProcedure

  Procedure vecMin(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_min_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecMin(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure vecMax(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_max_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecMax(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure.d vecDot(*a.TVector, *b.TVector)
    CheckPtr2(*a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !return avx_dot3_pd((const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecDot(*a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure.d vecLength(*a.TVector)
    CheckPtr1(*a, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !return avx_length3_pd((const double*)p_a);
      CompilerDefault
        mac_vecLength(*a)
    CompilerEndSelect
  EndProcedure

  Procedure vecNormalize(*out.TVector, *a.TVector)
    CheckPtr2(*out, *a, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_normalize3_pd((double*)p_out, (const double*)p_a);
      CompilerDefault
        mac_vecNormalize(*out, *a)
    CompilerEndSelect
  EndProcedure

  Procedure vecCross(*out.TVector, *a.TVector, *b.TVector)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_cross3_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_vecCross(*out, *a, *b)
    CompilerEndSelect
  EndProcedure
    
  Procedure vecLerp(*out.TVector, *a.TVector, *b.TVector, t.d)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_lerp_pd((double*)p_out, (const double*)p_a, (const double*)p_b, v_t);
      CompilerDefault
        mac_vecLerp(*out, *a, *b, t)
    CompilerEndSelect
  EndProcedure
  
  ;- ------------------------------
  ;- Matrix Functions
  ;- ------------------------------

  Procedure matIdentity(*out.TMatrix)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mat4_identity_pd((double*)p_out);
      CompilerDefault
        mac_matIdentity(*out)
    CompilerEndSelect
  EndProcedure

  Procedure matTranslation(*out.TMatrix, x.d, y.d, z.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mat4_translation_pd((double*)p_out, v_x, v_y, v_z);
      CompilerDefault
        mac_matTranslation(*out, x, y, z)
    CompilerEndSelect
  EndProcedure

  Procedure matScale(*out.TMatrix, sx.d, sy.d, sz.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mat4_scale_pd((double*)p_out, v_sx, v_sy, v_sz);
      CompilerDefault
        mac_matScale(*out, sx, sy, sz)
    CompilerEndSelect
  EndProcedure

  Procedure matRotationX(*out.TMatrix, angleRad.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        Define s.d = Sin(angleRad), c.d = Cos(angleRad)
        !avx_mat4_rot_x_pd((double*)p_out, v_s, v_c);
      CompilerDefault
        mac_matRotationX(*out, angleRad)
    CompilerEndSelect
  EndProcedure

  Procedure matRotationY(*out.TMatrix, angleRad.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        Define s.d = Sin(angleRad), c.d = Cos(angleRad)
        !avx_mat4_rot_y_pd((double*)p_out, v_s, v_c);
      CompilerDefault
        mac_matRotationY(*out, angleRad)
    CompilerEndSelect
  EndProcedure

  Procedure matRotationZ(*out.TMatrix, angleRad.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        Define s.d = Sin(angleRad), c.d = Cos(angleRad)
        !avx_mat4_rot_z_pd((double*)p_out, v_s, v_c);
      CompilerDefault
        mac_matRotationZ(*out, angleRad)
    CompilerEndSelect
  EndProcedure

  Procedure matTranspose(*out.TMatrix, *m.TMatrix)
    CheckPtr2(*out, *m, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mat4_transpose_pd((double*)p_out, (const double*)p_m);
      CompilerDefault
        mac_matTranspose(*out, *m)
    CompilerEndSelect
  EndProcedure

  Procedure matVecMul(*out.TVector, *v.TVector, *m.TMatrix)
    CheckPtr3(*out, *v, *m, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_vec4_mat4_mul_pd((double*)p_out, (const double*)p_v, (const double*)p_m);
      CompilerDefault
        mac_matVecMul(*out, *v, *m)
    CompilerEndSelect
  EndProcedure

  Procedure matMul(*out.TMatrix, *a.TMatrix, *b.TMatrix)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mat4_mul_pd((double*)p_out, (const double*)p_a, (const double*)p_b);
      CompilerDefault
        mac_matMul(*out, *a, *b)
    CompilerEndSelect
  EndProcedure

  Procedure.i matInverse(*out.TMatrix, *m.TMatrix)
    CheckPtr2(*out, *m, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !return avx_mat4_inverse_pd((double*)p_out, (const double*)p_m);
      CompilerDefault
        mac_matInverse(*out, *m)
    CompilerEndSelect
  EndProcedure
  
  Procedure vecAddArray(*out.TVector, *a.TVector, *b.TVector, count.i)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    If count <= 0 : ProcedureReturn : EndIf
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_add_array_pd((double*)p_out, (const double*)p_a, (const double*)p_b, v_count);
      CompilerDefault
        mac_vecAddArray(*out, *a, *b, count)
    CompilerEndSelect
  EndProcedure

  Procedure vecSubArray(*out.TVector, *a.TVector, *b.TVector, count.i)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    If count <= 0 : ProcedureReturn : EndIf
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_sub_array_pd((double*)p_out, (const double*)p_a, (const double*)p_b, v_count);
      CompilerDefault
        mac_vecSubArray(*out, *a, *b, count)
    CompilerEndSelect
  EndProcedure

  Procedure vecMulArray(*out.TVector, *a.TVector, *b.TVector, count.i)
    CheckPtr3(*out, *a, *b, #PB_Compiler_Procedure)
    If count <= 0 : ProcedureReturn : EndIf
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_mul_array_pd((double*)p_out, (const double*)p_a, (const double*)p_b, v_count);
      CompilerDefault
        mac_vecMulArray(*out, *a, *b, count)
    CompilerEndSelect
  EndProcedure

  Procedure vecScaleArray(*out.TVector, *a.TVector, scale.d, count.i)
    CheckPtr2(*out, *a, #PB_Compiler_Procedure)
    If count <= 0 : ProcedureReturn : EndIf
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_scale_array_pd((double*)p_out, (const double*)p_a, v_scale, v_count);
      CompilerDefault
        mac_vecScaleArray(*out, *a, scale, count)
    CompilerEndSelect
  EndProcedure

  Procedure matVecMulArray(*out.TVector, *v.TVector, *m.TMatrix, count.i)
    CheckPtr3(*out, *v, *m, #PB_Compiler_Procedure)
    If count <= 0 : ProcedureReturn : EndIf
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_vec4_mat4_mul_array_pd((double*)p_out, (const double*)p_v, (const double*)p_m, v_count);
      CompilerDefault
        mac_matVecMulArray(*out, *v, *m, count)
    CompilerEndSelect
  EndProcedure
  
  ;- ------------------------------
  ;- Quaternion
  ;- ------------------------------

  Procedure quatIdentity(*out.TQuaternion)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_quat_identity_pd((double*)p_out);
      CompilerDefault
        mac_quatIdentity(*out)
    CompilerEndSelect
  EndProcedure

  Procedure quatNormalize(*out.TQuaternion, *q.TQuaternion)
    CheckPtr2(*out, *q, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_quat_normalize_pd((double*)p_out, (const double*)p_q);
      CompilerDefault
        mac_quatNormalize(*out, *q)
    CompilerEndSelect
  EndProcedure

  Procedure quatMul(*out.TQuaternion, *q1.TQuaternion, *q2.TQuaternion)
    CheckPtr3(*out, *q1, *q2, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_quat_mul_pd((double*)p_out, (const double*)p_q1, (const double*)p_q2);
      CompilerDefault
        mac_quatMul(*out, *q1, *q2)
    CompilerEndSelect
  EndProcedure

  Procedure quatFromAxisAngle(*out.TQuaternion, *axis.TVector, angleRad.d)
    CheckPtr2(*out, *axis, #PB_Compiler_Procedure)
    mac_quatFromAxisAngle(*out, *axis, angleRad)
  EndProcedure

  Procedure quatFromEuler(*out.TQuaternion, pitchX.d, yawY.d, rollZ.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    mac_quatFromEuler(*out, pitchX, yawY, rollZ)
  EndProcedure

  Procedure quatSlerp(*out.TQuaternion, *q1.TQuaternion, *q2.TQuaternion, t.d)
    CheckPtr3(*out, *q1, *q2, #PB_Compiler_Procedure)
    mac_quatSlerp(*out, *q1, *q2, t)
  EndProcedure

  Procedure quatToMatrix(*out.TMatrix, *q.TQuaternion)
    CheckPtr2(*out, *q, #PB_Compiler_Procedure)
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        !avx_quat_to_mat4_pd((double*)p_out, (const double*)p_q);
      CompilerDefault
        mac_quatToMatrix(*out, *q)
    CompilerEndSelect
  EndProcedure
  
  ;- ------------------------------
  ;- Camera
  ;- ------------------------------
  
  Procedure matLookAtLH(*out.TMatrix, *eye.TVector, *target.TVector, *up.TVector)
    CheckPtr3(*out, *eye, *target, #PB_Compiler_Procedure)
    CheckPtr1(*up, #PB_Compiler_Procedure)
    mac_matLookAtLH(*out, *eye, *target, *up)
  EndProcedure

  Procedure matPerspectiveFovLH(*out.TMatrix, fovYRad.d, aspect.d, zNear.d, zFar.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    mac_matPerspectiveFovLH(*out, fovYRad, aspect, zNear, zFar)
  EndProcedure

  Procedure matOrthoLH(*out.TMatrix, width.d, height.d, zNear.d, zFar.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    mac_matOrthoLH(*out, width, height, zNear, zFar)
  EndProcedure
  
  Procedure matLookAtRH(*out.TMatrix, *eye.TVector, *target.TVector, *up.TVector)
    CheckPtr3(*out, *eye, *target, #PB_Compiler_Procedure)
    CheckPtr1(*up, #PB_Compiler_Procedure)
    mac_matLookAtRH(*out, *eye, *target, *up)
  EndProcedure

  Procedure matPerspectiveFovRH(*out.TMatrix, fovYRad.d, aspect.d, zNear.d, zFar.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    mac_matPerspectiveFovRH(*out, fovYRad, aspect, zNear, zFar)
  EndProcedure

  Procedure matOrthoRH(*out.TMatrix, width.d, height.d, zNear.d, zFar.d)
    CheckPtr1(*out, #PB_Compiler_Procedure)
    mac_matOrthoRH(*out, width, height, zNear, zFar)
  EndProcedure
  
  ;- ------------------------------
  ;- Frustum Culling
  ;- ------------------------------
  
  Procedure frustumExtract(*out.TFrustum, *viewProj.TMatrix, normalizePlanes.i = #True)
    CheckPtr2(*out, *viewProj, #PB_Compiler_Procedure)
    mac_frustumExtract(*out, *viewProj, normalizePlanes)
  EndProcedure

  Procedure.i frustumTestPoint(*frustum.TFrustum, *point.TVector)
    CheckPtr2(*frustum, *point, #PB_Compiler_Procedure)
    mac_frustumTestPoint(*frustum, *point)
  EndProcedure

  Procedure.i frustumTestSphere(*frustum.TFrustum, *center.TVector, radius.d) ; Use radius.d in VECd!
    CheckPtr2(*frustum, *center, #PB_Compiler_Procedure)
    mac_frustumTestSphere(*frustum, *center, radius)
  EndProcedure

  Procedure.i frustumTestAABB(*frustum.TFrustum, *minBox.TVector, *maxBox.TVector)
    CheckPtr3(*frustum, *minBox, *maxBox, #PB_Compiler_Procedure)
    mac_frustumTestAABB(*frustum, *minBox, *maxBox)
  EndProcedure
  
  ;- ------------------------------
  ;- Mouse Picking
  ;- ------------------------------
  
  Procedure.i rayFromScreen(*outRay.TRay, mouseX.d, mouseY.d, screenW.d, screenH.d, *view.TMatrix, *proj.TMatrix)
    CheckPtr3(*outRay, *view, *proj, #PB_Compiler_Procedure)
    mac_rayFromScreen(*outRay, mouseX, mouseY, screenW, screenH, *view, *proj)
  EndProcedure

  Procedure.i rayIntersectSphere(*ray.TRay, *center.TVector, radius.d, *outDist.Double = 0)
    CheckPtr2(*ray, *center, #PB_Compiler_Procedure)
    mac_rayIntersectSphere(*ray, *center, radius, *outDist)
  EndProcedure

  Procedure.i rayIntersectAABB(*ray.TRay, *minBox.TVector, *maxBox.TVector, *outDist.Double = 0)
    CheckPtr3(*ray, *minBox, *maxBox, #PB_Compiler_Procedure)
    mac_rayIntersectAABB(*ray, *minBox, *maxBox, *outDist)
  EndProcedure

  Procedure.i rayIntersectPlane(*ray.TRay, *plane.TVector, *outDist.Double = 0)
    CheckPtr2(*ray, *plane, #PB_Compiler_Procedure)
    mac_rayIntersectPlane(*ray, *plane, *outDist)
  EndProcedure

EndModule

;- ----------------------------------------
;- Unit TestCode
;- ----------------------------------------

CompilerIf #PB_Compiler_IsMainFile
  EnableExplicit
  UseModule VECd
  
  Procedure.i AssertVecEqual(Name.s, *actual.TVector, ex.d, ey.d, ez.d, ew.d, Tolerance.d = 0.000001)
    If Abs(*actual\x - ex) > Tolerance Or Abs(*actual\y - ey) > Tolerance Or Abs(*actual\z - ez) > Tolerance Or Abs(*actual\w - ew) > Tolerance
      PrintN("[FAIL] " + Name + " -> Got: (" + StrD(*actual\x, 6) + ", " + StrD(*actual\y, 6) + ", " + StrD(*actual\z, 6) + ", " + StrD(*actual\w, 6) + ") | Expected: (" + StrD(ex, 6) + ", " + StrD(ey, 6) + ", " + StrD(ez, 6) + ", " + StrD(ew, 6) + ")")
      ProcedureReturn 0
    EndIf
    PrintN("[PASS] " + Name)
    ProcedureReturn 1
  EndProcedure
  
  Procedure RunUnitTests()
  
    Define a.TVector, b.TVector, res.TVector
    Define passed.i = 0, total.i = 16
  
    ; set base values
    a\x = 16.0 : a\y = 25.0 : a\z = 36.0 : a\w = 100.0
    b\x = 4.0  : b\y = 5.0  : b\z = 6.0  : b\w = 20.0
  
    ; 1. Add_PD
    vecAdd(res, a, b)
    passed + AssertVecEqual("Add", res, 20.0, 30.0, 42.0, 120.0)
  
    ; 2. Sub_PD
    vecSub(res, a, b)
    passed + AssertVecEqual("Sub", res, 12.0, 20.0, 30.0, 80.0)
  
    ; 3. Mul_PD
    vecMul(res, a, b)
    passed + AssertVecEqual("Mul", res, 64.0, 125.0, 216.0, 2000.0)
  
    ; 4. Div_PD
    vecDiv(res, a, b)
    passed + AssertVecEqual("Div", res, 4.0, 5.0, 6.0, 5.0)
  
    ; 5. Sqrt_PD
    vecSqrt(res, a)
    passed + AssertVecEqual("Sqrt", res, 4.0, 5.0, 6.0, 10.0)
  
    ; 6. Min_PD
    a\x = 10.0 : a\y = 2.0 : a\z = 30.0 : a\w = 4.0
    b\x = 5.0  : b\y = 8.0 : b\z = 15.0 : b\w = 4.0
    vecMin(res, a, b)
    passed + AssertVecEqual("Min", res, 5.0, 2.0, 15.0, 4.0)
  
    ; 7. Max_PD
    vecMax(res, a, b)
    passed + AssertVecEqual("Max", res, 10.0, 8.0, 30.0, 4.0)
  
    ; 8-10. Bitwise Operations (64-Bit Quad-Masken für Double)
    Define maskAll.TVector, maskZero.TVector
    PokeQ(@maskAll\x, $FFFFFFFFFFFFFFFF) : PokeQ(@maskAll\y, $FFFFFFFFFFFFFFFF) : PokeQ(@maskAll\z, $FFFFFFFFFFFFFFFF) : PokeQ(@maskAll\w, $FFFFFFFFFFFFFFFF)
    PokeQ(@maskZero\x, 0)                : PokeQ(@maskZero\y, 0)                : PokeQ(@maskZero\z, 0)                : PokeQ(@maskZero\w, 0)
  
    vecAnd(res, a, maskAll)
    passed + AssertVecEqual("And", res, 10.0, 2.0, 30.0, 4.0)
  
    vecOr(res, a, maskZero)
    passed + AssertVecEqual("Or", res, 10.0, 2.0, 30.0, 4.0)
  
    vecXOr(res, a, a)
    passed + AssertVecEqual("Xor (Self-Zero)", res, 0.0, 0.0, 0.0, 0.0)
  
    ; Hot-Loop Test für den C-Output Check
    Define i.i
    For i = 1 To 1000
      vecMul(res, a, b)
      vecAdd(res, res, a)
    Next
    
    Define dzero.TVector, scalarRes.d, scalarExp.d
  
    ; 11. simdDot: (1*4) + (2*5) + (3*6) = 32.0 (w wird ignoriert)
    a\x = 1.0 : a\y = 2.0 : a\z = 3.0 : a\w = 99.0
    b\x = 4.0 : b\y = 5.0 : b\z = 6.0 : b\w = 88.0
    scalarRes = vecDot(@a, @b)
    scalarExp = 32.0
    If Abs(scalarRes - scalarExp) <= 0.000001
      PrintN("[PASS] vecDot")
      passed + 1
    Else
      PrintN("[FAIL] vecDot -> Got: " + StrD(scalarRes, 6) + " | Expected: " + StrD(scalarExp, 6))
    EndIf
  
    ; 12. simdLength: sqrt(3^2 + 4^2 + 12^2) = 13.0
    a\x = 3.0 : a\y = 4.0 : a\z = 12.0 : a\w = 50.0
    scalarRes = vecLength(@a)
    scalarExp = 13.0
    If Abs(scalarRes - scalarExp) <= 0.000001
      PrintN("[PASS] vecLength")
      passed + 1
    Else
      PrintN("[FAIL] vecLength -> Got: " + StrD(scalarRes, 6) + " | Expected: " + StrD(scalarExp, 6))
    EndIf
  
    ; 13. simdNormalize
    vecNormalize(@res, @a)
    passed + AssertVecEqual("vecNormalize", @res, 3.0/13.0, 4.0/13.0, 12.0/13.0, 50.0/13.0)
  
    ; 14. simdNormalize (Zero-Vector Guard)
    vecNormalize(@res, @dzero)
    passed + AssertVecEqual("vecNormalize (Zero)", @res, 0.0, 0.0, 0.0, 0.0)
  
    ; 15. simdCross: (1,0,0) x (0,1,0) = (0,0,1,0)
    a\x = 1.0 : a\y = 0.0 : a\z = 0.0 : a\w = 1.0
    b\x = 0.0 : b\y = 1.0 : b\z = 0.0 : b\w = 1.0
    vecCross(@res, @a, @b)
    passed + AssertVecEqual("vecCross", @res, 0.0, 0.0, 1.0, 0.0)
  
    ; 16. simdLerp: 25% zwischen (10,20,30,40) und (50,60,70,80) = (20,30,40,50)
    a\x = 10.0 : a\y = 20.0 : a\z = 30.0 : a\w = 40.0
    b\x = 50.0 : b\y = 60.0 : b\z = 70.0 : b\w = 80.0
    vecLerp(@res, @a, @b, 0.25)
    passed + AssertVecEqual("vecLerp", @res, 20.0, 30.0, 40.0, 50.0)
    
    PrintN("---------------------------------")
    PrintN("Result: " + Str(passed) + " / " + Str(total) + " AVX-Tests passed")
  
  EndProcedure
  
  Procedure.i AssertMatEqual(Name.s, *actual.TMatrix, *expected.TMatrix, Tolerance.d = 0.0001)
    Protected i.i
    For i = 0 To 3
      If Abs(*actual\v[i]\x - *expected\v[i]\x) > Tolerance Or
         Abs(*actual\v[i]\y - *expected\v[i]\y) > Tolerance Or
         Abs(*actual\v[i]\z - *expected\v[i]\z) > Tolerance Or
         Abs(*actual\v[i]\w - *expected\v[i]\w) > Tolerance
        PrintN("[FAIL] " + Name + " (Row " + Str(i) + ") -> Got: (" + StrD(*actual\v[i]\x, 4) + ", " + StrD(*actual\v[i]\y, 4) + ", " + StrD(*actual\v[i]\z, 4) + ", " + StrD(*actual\v[i]\w, 4) + ")")
        ProcedureReturn 0
      EndIf
    Next
    
    PrintN("[PASS] " + Name)
    ProcedureReturn 1
  EndProcedure
  
  Procedure RunMatrixUnitTests()
    Define passed.i = 0, total.i = 16
  
    PrintN("")
    PrintN("=== 4x4 Matrix Unit Tests ===")
  
    Define m1.TMatrix, m2.TMatrix, mRes.TMatrix, mExp.TMatrix
    Define vIn.TVector, vOut.TVector
    Define passed.i = 0, total.i = 11
  
    ; 1. matIdentity
    matIdentity(mRes)
    mExp\m11 = 1 : mExp\m22 = 1 : mExp\m33 = 1 : mExp\m44 = 1
    passed + AssertMatEqual("matIdentity", mRes, mExp)
  
    ; 2. matTranslation & matVecMul (Punkt (1,2,3,1) um (10,20,30) verschieben -> (11,22,33,1))
    matTranslation(m1, 10.0, 20.0, 30.0)
    vIn\x = 1.0 : vIn\y = 2.0 : vIn\z = 3.0 : vIn\w = 1.0
    matVecMul(vOut, vIn, m1)
    passed + AssertVecEqual("matTranslation + matVecMul", vOut, 11.0, 22.0, 33.0, 1.0)
  
    ; 3. matScale & In-Place matVecMul (Punkt (2,3,4,1) mit (2,3,4) skalieren -> (4,9,16,1))
    matScale(m2, 2.0, 3.0, 4.0)
    vOut\x = 2.0 : vOut\y = 3.0 : vOut\z = 4.0 : vOut\w = 1.0
    matVecMul(vOut, vOut, m2) ; Aliasing-Test: vOut gleichzeitig Quelle & Ziel
    passed + AssertVecEqual("matScale + In-Place matVecMul", vOut, 4.0, 9.0, 16.0, 1.0)
  
    ; 4. matRotationX (90 Grad: (0, 1, 0, 1) -> (0, 0, 1, 1))
    matRotationX(m1, #PI / 2.0)
    vIn\x = 0.0 : vIn\y = 1.0 : vIn\z = 0.0 : vIn\w = 1.0
    matVecMul(vOut, vIn, m1)
    passed + AssertVecEqual("matRotationX (90 deg)", vOut, 0.0, 0.0, 1.0, 1.0)
  
    ; 5. matRotationY (90 Grad: (1, 0, 0, 1) -> (0, 0, -1, 1))
    matRotationY(m1, #PI / 2.0)
    vIn\x = 1.0 : vIn\y = 0.0 : vIn\z = 0.0 : vIn\w = 1.0
    matVecMul(vOut, vIn, m1)
    passed + AssertVecEqual("matRotationY (90 deg)", vOut, 0.0, 0.0, -1.0, 1.0)
  
    ; 6. matRotationZ (90 Grad: (1, 0, 0, 1) -> (0, 1, 0, 1))
    matRotationZ(m1, #PI / 2.0)
    vIn\x = 1.0 : vIn\y = 0.0 : vIn\z = 0.0 : vIn\w = 1.0
    matVecMul(vOut, vIn, m1)
    passed + AssertVecEqual("matRotationZ (90 deg)", vOut, 0.0, 1.0, 0.0, 1.0)
  
    ; 7. matTranspose
    ClearStructure(@m1, TMatrix)
    m1\m12 = 5.0 : m1\m41 = 9.0 : m1\m33 = 7.0
    matTranspose(mRes, m1)
    ClearStructure(@mExp, TMatrix)
    mExp\m21 = 5.0 : mExp\m14 = 9.0 : mExp\m33 = 7.0
    passed + AssertMatEqual("matTranspose", mRes, mExp)
  
    ; 8. matMul (Scale(2,2,2) * Translation(10,20,30) auf (1,1,1,1) -> erst *2 = (2,2,2), dann +T = (12,22,32,1))
    matScale(m1, 2.0, 2.0, 2.0)
    matTranslation(m2, 10.0, 20.0, 30.0)
    matMul(mRes, m1, m2)
    vIn\x = 1.0 : vIn\y = 1.0 : vIn\z = 1.0 : vIn\w = 1.0
    matVecMul(vOut, vIn, mRes)
    passed + AssertVecEqual("matMul (Scale * Trans)", vOut, 12.0, 22.0, 32.0, 1.0)
  
    ; 9. matMul In-Place Aliasing (m1 = m1 * m2)
    matMul(m1, m1, m2)
    passed + AssertMatEqual("matMul (In-Place Aliasing)", m1, mRes)
  
    ; 10. matInverse (M * M^-1 == Identity, inklusive In-Place Test)
    Define mInv.TMatrix
    matIdentity(mExp)
    If matInverse(mInv, mRes)
      matMul(m2, mRes, mInv)
      passed + AssertMatEqual("matInverse (M * M^-1 = I)", m2, mExp)
    Else
      PrintN("[FAIL] matInverse (unerwartet singulaer)")
    EndIf
  
    ; 11. matInverse Singuläre Matrix (Det = 0 -> muss #False liefern)
    ClearStructure(@m1, TMatrix)
    If matInverse(mRes, m1) = #False
      PrintN("[PASS] matInverse (Singular Guard)")
      passed + 1
    Else
      PrintN("[FAIL] matInverse (Singular Guard hat #True geliefert)")
    EndIf
  
    PrintN("---------------------------------")
    PrintN("Matrix-Result: " + Str(passed) + " / " + Str(total) + " Tests passed")
  EndProcedure
  
  ; **********************************************************************
  ;  Performance Benchmark: SIMD (#Code_SseAvx) vs. PureBasic Fallback
  ;  IMPORTANT: Always compile WITHOUT Debugger and WITH Optimizer!
  ; **********************************************************************
  
  Procedure RunBenchmark_1()
    OpenConsole()
  
    CompilerIf #PB_Compiler_Debugger
      PrintN("[WARNING] Debugger is ENABLED! Disable Debugger for real benchmark results.")
      PrintN("")
    CompilerEndIf
  
    #ITERATIONS = 50000000 ; 50 Million iterations
  
    Define vA.TVector, vB.TVector, vRes.TVector
    Define mA.TMatrix, mB.TMatrix, mRes.TMatrix
    Define i.i, tStart.q, tElapsed.q
    Define preventOpt.d = 0.0
  
    ; Initialize test data
    vA\x = 1.5 : vA\y = 2.5 : vA\z = 3.5 : vA\w = 1.0
    vB\x = 0.5 : vB\y = 1.2 : vB\z = 0.8 : vB\w = 1.0
  
    matRotationY(mA, 0.785398)
    matTranslation(mB, 10.0, 20.0, 30.0)
  
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        PrintN("=== BENCHMARK MODE: Hardware SIMD (SSE / AVX) ===")
      CompilerDefault
        PrintN("=== BENCHMARK MODE: PureBasic Fallback Macros ===")
    CompilerEndSelect
  
    PrintN("Vector Size: " + Str(SizeOf(TVector) * 8) + "-bit | Iterations: " + Str(#ITERATIONS))
    PrintN("--------------------------------------------------")
  
    ; --------------------------------------------------------------------
    ; Test 1: Vector Add + Mul Chain (50M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS
      vecMul(vRes, vA, vB)
      vecAdd(vRes, vRes, vA)
      vA\x + 0.0000001 ; Prevent loop invariant hoisting
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vRes\x
    PrintN("1. vecMul + vecAdd (50M)   : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 2: Vector Normalize (25M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS / 2
      vecNormalize(vRes, vA)
      vA\y + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vRes\y
    PrintN("2. vecNormalize (25M)      : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 3: Vector * 4x4 Matrix Transform (50M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS
      matVecMul(vRes, vA, mA)
      vA\z + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vRes\z
    PrintN("3. matVecMul (50M)         : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 4: 4x4 Matrix * 4x4 Matrix Multiplication (25M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS / 2
      matMul(mRes, mA, mB)
      mA\m11 + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + mRes\m11
    PrintN("4. matMul 4x4 (25M)        : " + RSet(Str(tElapsed), 6) + " ms")
  
    PrintN("--------------------------------------------------")
    PrintN("Checksum (anti-DCE): " + StrD(preventOpt, 4))
    PrintN("Press ENTER to exit...")
    Input()
    CloseConsole()
  EndProcedure
  
  Procedure RunBenchmark()
    OpenConsole()
  
    CompilerIf #PB_Compiler_Debugger
      PrintN("[WARNING] Debugger is ENABLED! Disable Debugger for real benchmark results.")
      PrintN("")
    CompilerEndIf
  
    #ITERATIONS = 50000000 ; 50 Million iterations
  
    Define vA.TVector, vB.TVector, vRes.TVector
    Define mA.TMatrix, mB.TMatrix, mRes.TMatrix
    Define i.i, r.i, tStart.q, tElapsed.q
    Define preventOpt.d = 0.0
  
    ; Initialize test data
    vA\x = 1.5 : vA\y = 2.5 : vA\z = 3.5 : vA\w = 1.0
    vB\x = 0.5 : vB\y = 1.2 : vB\z = 0.8 : vB\w = 1.0
  
    matRotationY(mA, 0.785398)
    matTranslation(mB, 10.0, 20.0, 30.0)
  
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        PrintN("=== BENCHMARK MODE: Hardware SIMD (SSE / AVX) ===")
      CompilerDefault
        PrintN("=== BENCHMARK MODE: PureBasic Fallback Macros ===")
    CompilerEndSelect
  
    PrintN("Vector Size: " + Str(SizeOf(TVector) * 8) + "-bit | Iterations: " + Str(#ITERATIONS))
    PrintN("--------------------------------------------------")
  
    ; --------------------------------------------------------------------
    ; Test 1: Vector Add + Mul Chain (50M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS
      vecMul(vRes, vA, vB)
      vecAdd(vRes, vRes, vA)
      vA\x + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vRes\x + vRes\y + vRes\z + vRes\w
    PrintN("1. vecMul + vecAdd (50M)   : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 2: Vector Normalize (25M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS / 2
      vecNormalize(vRes, vA)
      vA\y + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vRes\x + vRes\y + vRes\z + vRes\w
    PrintN("2. vecNormalize (25M)      : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 3: Vector * 4x4 Matrix Transform (50M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS
      matVecMul(vRes, vA, mA)
      vA\z + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vRes\x + vRes\y + vRes\z + vRes\w
    PrintN("3. matVecMul (50M)         : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 4: 4x4 Matrix * 4x4 Matrix Multiplication (25M iterations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For i = 1 To #ITERATIONS / 2
      matMul(mRes, mA, mB)
      mA\m11 + 0.0000001
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    For r = 0 To 3
      preventOpt + mRes\v[r]\x + mRes\v[r]\y + mRes\v[r]\z + mRes\v[r]\w
     Next
    PrintN("4. matMul 4x4 (25M)        : " + RSet(Str(tElapsed), 6) + " ms")
  
    PrintN("--------------------------------------------------")
    PrintN("Checksum (anti-DCE): " + StrD(preventOpt, 4))
    PrintN("Press ENTER to exit...")
    Input()
    CloseConsole()
  EndProcedure
  
  ; **********************************************************************
  ;  Realistic Array / Mesh Benchmark: SIMD (#Code_C_SseAvx) vs. Fallback
  ;  IMPORTANT: Always compile WITHOUT Debugger and WITH Optimizer!
  ; **********************************************************************
  
  Procedure RunArrayBenchmark()
    OpenConsole()
  
    CompilerIf #PB_Compiler_Debugger
      PrintN("[WARNING] Debugger is ENABLED! Disable Debugger for real benchmark results.")
      PrintN("")
    CompilerEndIf
  
    #VEC_COUNT = 1000000 ; 1 Million vectors in RAM (16 MB Float / 32 MB Double)
    #PASSES    = 50      ; 50 passes = 50 Million total vector operations
  
    Dim vA.TVector(#VEC_COUNT - 1)
    Dim vB.TVector(#VEC_COUNT - 1)
    Dim vOut.TVector(#VEC_COUNT - 1)
  
    Define mWorld.TMatrix
    Define i.i, p.i, tStart.q, tElapsed.q
    Define preventOpt.d = 0.0
    
    Define tmp1, tmp2, tmp3
    ; Populate arrays with realistic test data
    For i = 0 To #VEC_COUNT - 1
      tmp1 = (i & 255)
      tmp2 = (i & 127)
      tmp3 = (i & 63)
      vA(i)\x = 1.0 + tmp1 * 0.01
      vA(i)\y = 2.0 + tmp2 * 0.02
      vA(i)\z = 3.0 + tmp3  * 0.03
      vA(i)\w = 1.0
  
      vB(i)\x = 0.5
      vB(i)\y = 1.5
      vB(i)\z = 2.5
      vB(i)\w = 1.0
    Next
  
    matRotationY(mWorld, 0.785398)
  
    CompilerSelect #CompileCode
      CompilerCase #Code_C_Vector
        PrintN("=== ARRAY BENCHMARK: Hardware SIMD (SSE / AVX) ===")
      CompilerDefault
        PrintN("=== ARRAY BENCHMARK: PureBasic Fallback Macros ===")
    CompilerEndSelect
  
    PrintN("Vector Size: " + Str(SizeOf(TVector) * 8) + "-bit | Elements: " + Str(#VEC_COUNT) + " | Passes: " + Str(#PASSES))
    PrintN("---------------------------------------------------------")
  
    ; --------------------------------------------------------------------
    ; Test 1: vecAddArray (50 passes * 1M vectors = 50M operations)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For p = 1 To #PASSES
      vecAddArray(@vOut(0), @vA(0), @vB(0), #VEC_COUNT)
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vOut(#VEC_COUNT - 1)\x + vOut(0)\y
    PrintN("1. vecAddArray (50M vecs)      : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 2: vecMulArray + vecScaleArray (50 passes * 1M vectors)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For p = 1 To #PASSES
      vecMulArray(@vOut(0), @vA(0), @vB(0), #VEC_COUNT)
      vecScaleArray(@vOut(0), @vOut(0), 0.95, #VEC_COUNT)
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vOut(#VEC_COUNT - 1)\z + vOut(0)\w
    PrintN("2. vecMul + ScaleArray (50M)   : " + RSet(Str(tElapsed), 6) + " ms")
  
    ; --------------------------------------------------------------------
    ; Test 3: matVecMulArray (50 passes * 1M vertices = 50M transforms)
    ; --------------------------------------------------------------------
    tStart = ElapsedMilliseconds()
    For p = 1 To #PASSES
      matVecMulArray(@vOut(0), @vA(0), @mWorld, #VEC_COUNT)
    Next
    tElapsed = ElapsedMilliseconds() - tStart
    preventOpt + vOut(#VEC_COUNT - 1)\x + vOut(#VEC_COUNT / 2)\z
    PrintN("3. matVecMulArray (50M verts)  : " + RSet(Str(tElapsed), 6) + " ms")
  
    PrintN("---------------------------------------------------------")
    PrintN("Checksum (anti-DCE): " + StrD(preventOpt, 4))
    PrintN("Press ENTER to exit...")
    Input()
    CloseConsole()
  EndProcedure
  
  Procedure RunQuaternionUnitTests()
    PrintN("")
    PrintN("=== Quaternion Unit Tests ===")
  
    Define q1.TQuaternion, q2.TQuaternion, qRes.TQuaternion
    Define axis.TVector, vIn.TVector, vOutQuat.TVector, vOutMat.TVector
    Define mQuat.TMatrix, mMat.TMatrix
    Define passed.i = 0, total.i = 8
  
    ; 1. quatIdentity -> (0, 0, 0, 1)
    quatIdentity(qRes)
    passed + AssertVecEqual("quatIdentity", qRes, 0.0, 0.0, 0.0, 1.0)
  
    ; 2. quatNormalize (2, 0, 0, 0) -> (1, 0, 0, 0) + Zero-Guard
    q1\x = 2.0 : q1\y = 0.0 : q1\z = 0.0 : q1\w = 0.0
    quatNormalize(qRes, q1)
    passed + AssertVecEqual("quatNormalize", qRes, 1.0, 0.0, 0.0, 0.0)
  
    ClearStructure(@q1, TQuaternion)
    quatNormalize(qRes, q1)
    passed + AssertVecEqual("quatNormalize (Zero Guard)", qRes, 0.0, 0.0, 0.0, 1.0)
  
    ; 3. quatFromAxisAngle (90 deg around Z-axis) + quatToMatrix vs. matRotationZ
    axis\x = 0.0 : axis\y = 0.0 : axis\z = 1.0 : axis\w = 0.0
    quatFromAxisAngle(q1, axis, #PI / 2.0)
    quatToMatrix(mQuat, q1)
    matRotationZ(mMat, #PI / 2.0)
  
    vIn\x = 1.0 : vIn\y = 0.0 : vIn\z = 0.0 : vIn\w = 1.0
    matVecMul(vOutQuat, vIn, mQuat)
    matVecMul(vOutMat,  vIn, mMat)
    passed + AssertVecEqual("quatFromAxisAngle + quatToMatrix", vOutQuat, vOutMat\x, vOutMat\y, vOutMat\z, 1.0)
  
    ; 4. quatMul (Combine two 45 deg Z-rotations -> 90 deg Z-rotation, incl. In-Place Aliasing)
    quatFromAxisAngle(q1, axis, #PI / 4.0)
    quatMul(qRes, q1, q1) ; 45 + 45 = 90 deg
    quatToMatrix(mQuat, qRes)
    matVecMul(vOutQuat, vIn, mQuat)
    passed + AssertVecEqual("quatMul (45 + 45 = 90 deg)", vOutQuat, 0.0, 1.0, 0.0, 1.0)
  
    ; In-Place Aliasing check: q1 = q1 * q1
    quatMul(q1, q1, q1)
    passed + AssertVecEqual("quatMul (In-Place Aliasing)", q1, qRes\x, qRes\y, qRes\z, qRes\w)
  
    ; 5. quatFromEuler vs. matRotationX * matRotationY * matRotationZ
    Define angleX.d = 0.4, angleY.d = 0.7, angleZ.d = 1.1
    Define mX.TMatrix, mY.TMatrix, mZ.TMatrix
    quatFromEuler(q1, angleX, angleY, angleZ)
    quatToMatrix(mQuat, q1)
  
    matRotationX(mX, angleX)
    matRotationY(mY, angleY)
    matRotationZ(mZ, angleZ)
    matMul(mMat, mX, mY)
    matMul(mMat, mMat, mZ)
  
    vIn\x = 2.0 : vIn\y = 3.0 : vIn\z = 4.0 : vIn\w = 1.0
    matVecMul(vOutQuat, vIn, mQuat)
    matVecMul(vOutMat,  vIn, mMat)
    passed + AssertVecEqual("quatFromEuler vs. Matrix XYZ", vOutQuat, vOutMat\x, vOutMat\y, vOutMat\z, 1.0)
  
    ; 6. quatSlerp (50% between 0 deg and 90 deg around Z -> 45 deg -> (cos(45), sin(45), 0))
    quatIdentity(q1)
    quatFromAxisAngle(q2, axis, #PI / 2.0)
    quatSlerp(qRes, q1, q2, 0.5)
    quatToMatrix(mQuat, qRes)
    vIn\x = 1.0 : vIn\y = 0.0 : vIn\z = 0.0 : vIn\w = 1.0
    matVecMul(vOutQuat, vIn, mQuat)
    passed + AssertVecEqual("quatSlerp (t = 0.5 -> 45 deg)", vOutQuat, Cos(#PI / 4.0), Sin(#PI / 4.0), 0.0, 1.0)
  
    PrintN("---------------------------------")
    PrintN("Quaternion-Result: " + Str(passed) + " / " + Str(total) + " Tests passed")
  EndProcedure
  
  Procedure RunCameraUnitTests()
    PrintN("")
    PrintN("=== Camera & Projection Unit Tests ===")
  
    Define mView.TMatrix, mProj.TMatrix
    Define eye.TVector, target.TVector, up.TVector
    Define vWorld.TVector, vClip.TVector
    Define passed.i = 0, total.i = 6
  
    up\x = 0.0 : up\y = 1.0 : up\z = 0.0 : up\w = 0.0
  
    ; 1. matLookAtLH: Eye at (0,0,-10) looking at (0,0,0) -> Point (0,0,0,1) must be at View Z = +10
    eye\x = 0.0 : eye\y = 0.0 : eye\z = -10.0 : eye\w = 1.0
    target\x = 0.0 : target\y = 0.0 : target\z = 0.0 : target\w = 1.0
    matLookAtLH(mView, eye, target, up)
    vWorld\x = 0.0 : vWorld\y = 0.0 : vWorld\z = 0.0 : vWorld\w = 1.0
    matVecMul(vClip, vWorld, mView)
    passed + AssertVecEqual("matLookAtLH", vClip, 0.0, 0.0, 10.0, 1.0)
  
    ; 2. matLookAtRH: Eye at (0,0,+10) looking at (0,0,0) -> Point (0,0,0,1) must be at View Z = -10
    eye\x = 0.0 : eye\y = 0.0 : eye\z = 10.0 : eye\w = 1.0
    matLookAtRH(mView, eye, target, up)
    matVecMul(vClip, vWorld, mView)
    passed + AssertVecEqual("matLookAtRH", vClip, 0.0, 0.0, -10.0, 1.0)
  
    ; 3. matPerspectiveFovLH (90 deg FOV, Aspect 1.0, Near 1.0, Far 100.0)
    ; Point at (5, 5, 5, 1) -> After perspective divide (x/w, y/w) must be (1.0, 1.0)
    matPerspectiveFovLH(mProj, #PI / 2.0, 1.0, 1.0, 100.0)
    vWorld\x = 5.0 : vWorld\y = 5.0 : vWorld\z = 5.0 : vWorld\w = 1.0
    matVecMul(vClip, vWorld, mProj)
    If Abs((vClip\x / vClip\w) - 1.0) <= 0.0001 And Abs((vClip\y / vClip\w) - 1.0) <= 0.0001 And Abs(vClip\w - 5.0) <= 0.0001
      PrintN("[PASS] matPerspectiveFovLH (NDC = 1.0, 1.0)")
      passed + 1
    Else
      PrintN("[FAIL] matPerspectiveFovLH -> NDC: (" + StrD(vClip\x / vClip\w, 4) + ", " + StrD(vClip\y / vClip\w, 4) + ")")
    EndIf
  
    ; 4. matPerspectiveFovRH (90 deg FOV, Aspect 1.0, Near 1.0, Far 100.0)
    ; Point at (5, 5, -5, 1) -> After perspective divide (x/w, y/w) must be (1.0, 1.0)
    matPerspectiveFovRH(mProj, #PI / 2.0, 1.0, 1.0, 100.0)
    vWorld\x = 5.0 : vWorld\y = 5.0 : vWorld\z = -5.0 : vWorld\w = 1.0
    matVecMul(vClip, vWorld, mProj)
    If Abs((vClip\x / vClip\w) - 1.0) <= 0.0001 And Abs((vClip\y / vClip\w) - 1.0) <= 0.0001 And Abs(vClip\w - 5.0) <= 0.0001
      PrintN("[PASS] matPerspectiveFovRH (NDC = 1.0, 1.0)")
      passed + 1
    Else
      PrintN("[FAIL] matPerspectiveFovRH -> NDC: (" + StrD(vClip\x / vClip\w, 4) + ", " + StrD(vClip\y / vClip\w, 4) + ")")
    EndIf
  
    ; 5. matOrthoLH (Width 100, Height 50, Near 0, Far 10 -> Point (50, 25, 10, 1) -> (1.0, 1.0, 1.0, 1.0))
    matOrthoLH(mProj, 100.0, 50.0, 0.0, 10.0)
    vWorld\x = 50.0 : vWorld\y = 25.0 : vWorld\z = 10.0 : vWorld\w = 1.0
    matVecMul(vClip, vWorld, mProj)
    passed + AssertVecEqual("matOrthoLH", vClip, 1.0, 1.0, 1.0, 1.0)
  
    ; 6. matOrthoRH (Width 100, Height 50, Near 0, Far 10 -> Point (50, 25, -10, 1) -> (1.0, 1.0, 1.0, 1.0))
    matOrthoRH(mProj, 100.0, 50.0, 0.0, 10.0)
    vWorld\x = 50.0 : vWorld\y = 25.0 : vWorld\z = -10.0 : vWorld\w = 1.0
    matVecMul(vClip, vWorld, mProj)
    passed + AssertVecEqual("matOrthoRH", vClip, 1.0, 1.0, 1.0, 1.0)
  
    PrintN("---------------------------------")
    PrintN("Camera-Result: " + Str(passed) + " / " + Str(total) + " Tests passed")
  EndProcedure
  
  Procedure RunFrustumUnitTests()
    PrintN("")
    PrintN("=== Frustum Culling Unit Tests ===")
  
    Define mView.TMatrix, mProj.TMatrix, mVP.TMatrix
    Define eye.TVector, target.TVector, up.TVector
    Define frustum.TFrustum
    Define pt.TVector, minBox.TVector, maxBox.TVector
    Define passed.i = 0, total.i = 7
  
    ; Camera at (0, 0, 0) looking along +Z (0, 0, 10), 90 deg FOV, Aspect 1.0, Near 1.0, Far 100.0
    eye\x = 0.0 : eye\y = 0.0 : eye\z = 0.0 : eye\w = 1.0
    target\x = 0.0 : target\y = 0.0 : target\z = 10.0 : target\w = 1.0
    up\x = 0.0 : up\y = 1.0 : up\z = 0.0 : up\w = 0.0
  
    matLookAtLH(mView, eye, target, up)
    matPerspectiveFovLH(mProj, #PI / 2.0, 1.0, 1.0, 100.0)
    matMul(mVP, mView, mProj)
    frustumExtract(frustum, mVP, #True)
  
    ; 1. frustumTestPoint (Inside: Z = 10, X = 0, Y = 0)
    pt\x = 0.0 : pt\y = 0.0 : pt\z = 10.0 : pt\w = 1.0
    If frustumTestPoint(frustum, pt) = #CULL_INSIDE
      PrintN("[PASS] frustumTestPoint (Inside)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestPoint (Inside)")
    EndIf
  
    ; 2. frustumTestPoint (Outside behind camera: Z = -5)
    pt\x = 0.0 : pt\y = 0.0 : pt\z = -5.0 : pt\w = 1.0
    If frustumTestPoint(frustum, pt) = #CULL_OUTSIDE
      PrintN("[PASS] frustumTestPoint (Outside)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestPoint (Outside)")
    EndIf
  
    ; 3. frustumTestSphere (Completely Inside: center (0,0,20), radius 2.0)
    pt\x = 0.0 : pt\y = 0.0 : pt\z = 20.0 : pt\w = 1.0
    If frustumTestSphere(frustum, pt, 2.0) = #CULL_INSIDE
      PrintN("[PASS] frustumTestSphere (Inside)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestSphere (Inside)")
    EndIf
  
    ; 4. frustumTestSphere (Intersecting Right Plane: at Z=10 frustum edge is X=10, center (11,0,10), radius 2.0)
    pt\x = 11.0 : pt\y = 0.0 : pt\z = 10.0 : pt\w = 1.0
    If frustumTestSphere(frustum, pt, 2.0) = #CULL_INTERSECT
      PrintN("[PASS] frustumTestSphere (Intersect)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestSphere (Intersect)")
    EndIf
  
    ; 5. frustumTestSphere (Completely Outside: center (20,0,10), radius 2.0)
    pt\x = 20.0 : pt\y = 0.0 : pt\z = 10.0 : pt\w = 1.0
    If frustumTestSphere(frustum, pt, 2.0) = #CULL_OUTSIDE
      PrintN("[PASS] frustumTestSphere (Outside)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestSphere (Outside)")
    EndIf
  
    ; 6. frustumTestAABB (Completely Inside: box (-2,-2,10) to (2,2,15))
    minBox\x = -2.0 : minBox\y = -2.0 : minBox\z = 10.0 : minBox\w = 1.0
    maxBox\x =  2.0 : maxBox\y =  2.0 : maxBox\z = 15.0 : maxBox\w = 1.0
    If frustumTestAABB(frustum, minBox, maxBox) = #CULL_INSIDE
      PrintN("[PASS] frustumTestAABB (Inside)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestAABB (Inside)")
    EndIf
  
    ; 7. frustumTestAABB (Intersecting Far Plane at Z=100: box (-1,-1,98) to (1,1,105))
    minBox\x = -1.0 : minBox\y = -1.0 : minBox\z = 98.0  : minBox\w = 1.0
    maxBox\x =  1.0 : maxBox\y =  1.0 : maxBox\z = 105.0 : maxBox\w = 1.0
    If frustumTestAABB(frustum, minBox, maxBox) = #CULL_INTERSECT
      PrintN("[PASS] frustumTestAABB (Intersect)")
      passed + 1
    Else
      PrintN("[FAIL] frustumTestAABB (Intersect)")
    EndIf
  
    PrintN("---------------------------------")
    PrintN("Frustum-Result: " + Str(passed) + " / " + Str(total) + " Tests passed")
  EndProcedure
  
  OpenConsole()
  PrintN("=== SIMDd (256-Bit AVX Double) Unit Tests ===")
  
  RunUnitTests()
  RunMatrixUnitTests()
  RunCameraUnitTests()
  
  Input()
  CloseConsole()
  
  RunBenchmark()
  ; RunArrayBenchmark()

CompilerEndIf
; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 45
; FirstLine = 23
; Folding = -------------
; Optimizer
; CPU = 5
; CompileSourceDirectory
; Compiler = PureBasic 6.50 - C Backend (Windows - x64)