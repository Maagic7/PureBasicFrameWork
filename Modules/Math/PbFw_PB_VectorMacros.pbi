; **********************************************************************
;  PbFw_PB_VectorMacros.pbi
;  Typ-agnostic PureBasic Fallback-Makros for VECf & VECd
;  (combatible with ARM64 Mac, Raspberry Pi, x86 & Auto-Vectorization)
; **********************************************************************

; ATTENTION! Set the correct real Macro before including this file
; Macro real
;   d
; EndMacro
; Macro real
;   f
; EndMacro

Macro mac_vecAdd(_vOut, _vA, _vB)
  _vOut\x = _vA\x + _vB\x
  _vOut\y = _vA\y + _vB\y
  _vOut\z = _vA\z + _vB\z
  _vOut\w = _vA\w + _vB\w
EndMacro

Macro mac_vecSub(_vOut, _vA, _vB)
  _vOut\x = _vA\x - _vB\x
  _vOut\y = _vA\y - _vB\y
  _vOut\z = _vA\z - _vB\z
  _vOut\w = _vA\w - _vB\w
EndMacro

Macro mac_vecMul(_vOut, _vA, _vB)
  _vOut\x = _vA\x * _vB\x
  _vOut\y = _vA\y * _vB\y
  _vOut\z = _vA\z * _vB\z
  _vOut\w = _vA\w * _vB\w
EndMacro

Macro mac_vecDiv(_vOut, _vA, _vB)
  _vOut\x = _vA\x / _vB\x
  _vOut\y = _vA\y / _vB\y
  _vOut\z = _vA\z / _vB\z
  _vOut\w = _vA\w / _vB\w
EndMacro

; Bitwise AND using PX::pAny (\l[0..3] for 32-bit Float, \q[0..3] for 64-bit Double)
Macro mac_vecAnd(_vOut, _vA, _vB)
  Protected *_pOut.PX::pAny = _vOut
  Protected *_pA.PX::pAny = _vA
  Protected *_pB.PX::pAny = _vB
  CompilerIf SizeOf(TVector) = 16
    *_pOut\l[0] = *_pA\l[0] & *_pB\l[0]
    *_pOut\l[1] = *_pA\l[1] & *_pB\l[1]
    *_pOut\l[2] = *_pA\l[2] & *_pB\l[2]
    *_pOut\l[3] = *_pA\l[3] & *_pB\l[3]
  CompilerElse
    *_pOut\q[0] = *_pA\q[0] & *_pB\q[0]
    *_pOut\q[1] = *_pA\q[1] & *_pB\q[1]
    *_pOut\q[2] = *_pA\q[2] & *_pB\q[2]
    *_pOut\q[3] = *_pA\q[3] & *_pB\q[3]
  CompilerEndIf
EndMacro

; Bitwise OR using PX::pAny
Macro mac_vecOr(_vOut, _vA, _vB)
  Protected *_pOut.PX::pAny = _vOut
  Protected *_pA.PX::pAny = _vA
  Protected *_pB.PX::pAny = _vB
  CompilerIf SizeOf(TVector) = 16
    *_pOut\l[0] = *_pA\l[0] | *_pB\l[0]
    *_pOut\l[1] = *_pA\l[1] | *_pB\l[1]
    *_pOut\l[2] = *_pA\l[2] | *_pB\l[2]
    *_pOut\l[3] = *_pA\l[3] | *_pB\l[3]
  CompilerElse
    *_pOut\q[0] = *_pA\q[0] | *_pB\q[0]
    *_pOut\q[1] = *_pA\q[1] | *_pB\q[1]
    *_pOut\q[2] = *_pA\q[2] | *_pB\q[2]
    *_pOut\q[3] = *_pA\q[3] | *_pB\q[3]
  CompilerEndIf
EndMacro

; Bitwise XOR using PX::pAny
Macro mac_vecXor(_vOut, _vA, _vB)
  Protected *_pOut.PX::pAny = _vOut
  Protected *_pA.PX::pAny = _vA
  Protected *_pB.PX::pAny = _vB
  CompilerIf SizeOf(TVector) = 16
    *_pOut\l[0] = *_pA\l[0] ! *_pB\l[0]
    *_pOut\l[1] = *_pA\l[1] ! *_pB\l[1]
    *_pOut\l[2] = *_pA\l[2] ! *_pB\l[2]
    *_pOut\l[3] = *_pA\l[3] ! *_pB\l[3]
  CompilerElse
    *_pOut\q[0] = *_pA\q[0] ! *_pB\q[0]
    *_pOut\q[1] = *_pA\q[1] ! *_pB\q[1]
    *_pOut\q[2] = *_pA\q[2] ! *_pB\q[2]
    *_pOut\q[3] = *_pA\q[3] ! *_pB\q[3]
  CompilerEndIf
EndMacro

Macro mac_vecSqrt(_vOut, _vA)
  _vOut\x = Sqr(_vA\x)
  _vOut\y = Sqr(_vA\y)
  _vOut\z = Sqr(_vA\z)
  _vOut\w = Sqr(_vA\w)
EndMacro

Macro mac_vecRcp(_vOut, _vA)
  _vOut\x = 1.0 / _vA\x
  _vOut\y = 1.0 / _vA\y
  _vOut\z = 1.0 / _vA\z
  _vOut\w = 1.0 / _vA\w
EndMacro

Macro mac_vecRsqrt(_vOut, _vA)
  _vOut\x = 1.0 / Sqr(_vA\x)
  _vOut\y = 1.0 / Sqr(_vA\y)
  _vOut\z = 1.0 / Sqr(_vA\z)
  _vOut\w = 1.0 / Sqr(_vA\w)
EndMacro

Macro mac_vecMin(_vOut, _vA, _vB)
  If _vA\x < _vB\x : _vOut\x = _vA\x : Else : _vOut\x = _vB\x : EndIf
  If _vA\y < _vB\y : _vOut\y = _vA\y : Else : _vOut\y = _vB\y : EndIf
  If _vA\z < _vB\z : _vOut\z = _vA\z : Else : _vOut\z = _vB\z : EndIf
  If _vA\w < _vB\w : _vOut\w = _vA\w : Else : _vOut\w = _vB\w : EndIf
EndMacro

Macro mac_vecMax(_vOut, _vA, _vB)
  If _vA\x > _vB\x : _vOut\x = _vA\x : Else : _vOut\x = _vB\x : EndIf
  If _vA\y > _vB\y : _vOut\y = _vA\y : Else : _vOut\y = _vB\y : EndIf
  If _vA\z > _vB\z : _vOut\z = _vA\z : Else : _vOut\z = _vB\z : EndIf
  If _vA\w > _vB\w : _vOut\w = _vA\w : Else : _vOut\w = _vB\w : EndIf
EndMacro

Macro mac_vecDot(_vA, _vB)
  ProcedureReturn (_vA\x * _vB\x) + (_vA\y * _vB\y) + (_vA\z * _vB\z)
EndMacro

Macro mac_vecLength(_vA)
  ProcedureReturn Sqr((_vA\x * _vA\x) + (_vA\y * _vA\y) + (_vA\z * _vA\z))
EndMacro

Macro mac_vecNormalize(_vOut, _vA)
  Protected.real _lenSq = (_vA\x * _vA\x) + (_vA\y * _vA\y) + (_vA\z * _vA\z)
  If _lenSq > 0.0
    Protected _invLen.real = 1.0 / Sqr(_lenSq)
    _vOut\x = _vA\x * _invLen
    _vOut\y = _vA\y * _invLen
    _vOut\z = _vA\z * _invLen
    _vOut\w = _vA\w * _invLen
  Else
    _vOut\x = 0.0 : _vOut\y = 0.0 : _vOut\z = 0.0 : _vOut\w = 0.0
  EndIf
EndMacro

Macro mac_vecCross(_vOut, _vA, _vB)
  Protected _tmpV.TVector
  _tmpV\x = (_vA\y * _vB\z) - (_vA\z * _vB\y)
  _tmpV\y = (_vA\z * _vB\x) - (_vA\x * _vB\z)
  _tmpV\z = (_vA\x * _vB\y) - (_vA\y * _vB\x)
  _tmpV\w = 0.0
  CopyStructure(_tmpV, _vOut, TVector)
EndMacro

Macro mac_vecLerp(_vOut, _vA, _vB, _t)
  _vOut\x = _vA\x + ((_vB\x - _vA\x) * _t)
  _vOut\y = _vA\y + ((_vB\y - _vA\y) * _t)
  _vOut\z = _vA\z + ((_vB\z - _vA\z) * _t)
  _vOut\w = _vA\w + ((_vB\w - _vA\w) * _t)
EndMacro

Macro mac_matIdentity(_mOut)
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = 1.0
  _mOut\m22 = 1.0
  _mOut\m33 = 1.0
  _mOut\m44 = 1.0
EndMacro

Macro mac_matTranslation(_mOut, _x, _y, _z)
  mac_matIdentity(_mOut)
  _mOut\m41 = _x
  _mOut\m42 = _y
  _mOut\m43 = _z
EndMacro

Macro mac_matScale(_mOut, _sx, _sy, _sz)
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = _sx
  _mOut\m22 = _sy
  _mOut\m33 = _sz
  _mOut\m44 = 1.0
EndMacro

Macro mac_matRotationX(_mOut, _angleRad)
  Protected.real _s = Sin(_angleRad), _c.real = Cos(_angleRad)
  mac_matIdentity(_mOut)
  _mOut\m22 = _c  : _mOut\m23 = _s
  _mOut\m32 = -_s : _mOut\m33 = _c
EndMacro

Macro mac_matRotationY(_mOut, _angleRad)
  Protected.real _s = Sin(_angleRad)
  Protected.real _c = Cos(_angleRad)
  mac_matIdentity(_mOut)
  _mOut\m11 = _c : _mOut\m13 = -_s
  _mOut\m31 = _s : _mOut\m33 = _c
EndMacro

Macro mac_matRotationZ(_mOut, _angleRad)
  Protected.real _s = Sin(_angleRad)
  Protected.real _c = Cos(_angleRad)
  mac_matIdentity(_mOut)
  _mOut\m11 = _c  : _mOut\m12 = _s
  _mOut\m21 = -_s : _mOut\m22 = _c
EndMacro

Macro mac_matTranspose(_mOut, _mIn)
  Protected _tmpM.TMatrix
  _tmpM\m11 = _mIn\m11 : _tmpM\m12 = _mIn\m21 : _tmpM\m13 = _mIn\m31 : _tmpM\m14 = _mIn\m41
  _tmpM\m21 = _mIn\m12 : _tmpM\m22 = _mIn\m22 : _tmpM\m23 = _mIn\m32 : _tmpM\m24 = _mIn\m42
  _tmpM\m31 = _mIn\m13 : _tmpM\m32 = _mIn\m23 : _tmpM\m33 = _mIn\m33 : _tmpM\m34 = _mIn\m43
  _tmpM\m41 = _mIn\m14 : _tmpM\m42 = _mIn\m24 : _tmpM\m43 = _mIn\m34 : _tmpM\m44 = _mIn\m44
  CopyStructure(_tmpM, _mOut, TMatrix)
EndMacro

Macro mac_matVecMul(_vOut, _vIn, _mIn)
  Protected _tmpV.TVector
  _tmpV\x = (_vIn\x * _mIn\m11) + (_vIn\y * _mIn\m21) + (_vIn\z * _mIn\m31) + (_vIn\w * _mIn\m41)
  _tmpV\y = (_vIn\x * _mIn\m12) + (_vIn\y * _mIn\m22) + (_vIn\z * _mIn\m32) + (_vIn\w * _mIn\m42)
  _tmpV\z = (_vIn\x * _mIn\m13) + (_vIn\y * _mIn\m23) + (_vIn\z * _mIn\m33) + (_vIn\w * _mIn\m43)
  _tmpV\w = (_vIn\x * _mIn\m14) + (_vIn\y * _mIn\m24) + (_vIn\z * _mIn\m34) + (_vIn\w * _mIn\m44)
  CopyStructure(_tmpV, _vOut, TVector)
EndMacro

Macro mac_matMul(_mOut, _mA, _mB)
  Protected _tmpM.TMatrix, _r.i
  For _r = 0 To 3
    _tmpM\v[_r]\x = (_mA\v[_r]\x * _mB\m11) + (_mA\v[_r]\y * _mB\m21) + (_mA\v[_r]\z * _mB\m31) + (_mA\v[_r]\w * _mB\m41)
    _tmpM\v[_r]\y = (_mA\v[_r]\x * _mB\m12) + (_mA\v[_r]\y * _mB\m22) + (_mA\v[_r]\z * _mB\m32) + (_mA\v[_r]\w * _mB\m42)
    _tmpM\v[_r]\z = (_mA\v[_r]\x * _mB\m13) + (_mA\v[_r]\y * _mB\m23) + (_mA\v[_r]\z * _mB\m33) + (_mA\v[_r]\w * _mB\m43)
    _tmpM\v[_r]\w = (_mA\v[_r]\x * _mB\m14) + (_mA\v[_r]\y * _mB\m24) + (_mA\v[_r]\z * _mB\m34) + (_mA\v[_r]\w * _mB\m44)
  Next
  CopyStructure(_tmpM, _mOut, TMatrix)
EndMacro

Macro mac_matInverse(_mOut, _mIn)
  Protected _inv.TMatrix
  _inv\m11 =  _mIn\m22*_mIn\m33*_mIn\m44 - _mIn\m22*_mIn\m34*_mIn\m43 - _mIn\m32*_mIn\m23*_mIn\m44 + _mIn\m32*_mIn\m24*_mIn\m43 + _mIn\m42*_mIn\m23*_mIn\m34 - _mIn\m42*_mIn\m24*_mIn\m33
  _inv\m21 = -_mIn\m21*_mIn\m33*_mIn\m44 + _mIn\m21*_mIn\m34*_mIn\m43 + _mIn\m31*_mIn\m23*_mIn\m44 - _mIn\m31*_mIn\m24*_mIn\m43 - _mIn\m41*_mIn\m23*_mIn\m34 + _mIn\m41*_mIn\m24*_mIn\m33
  _inv\m31 =  _mIn\m21*_mIn\m32*_mIn\m44 - _mIn\m21*_mIn\m34*_mIn\m42 - _mIn\m31*_mIn\m22*_mIn\m44 + _mIn\m31*_mIn\m24*_mIn\m42 + _mIn\m41*_mIn\m22*_mIn\m34 - _mIn\m41*_mIn\m24*_mIn\m32
  _inv\m41 = -_mIn\m21*_mIn\m32*_mIn\m43 + _mIn\m21*_mIn\m33*_mIn\m42 + _mIn\m31*_mIn\m22*_mIn\m43 - _mIn\m31*_mIn\m23*_mIn\m42 - _mIn\m41*_mIn\m22*_mIn\m33 + _mIn\m41*_mIn\m23*_mIn\m32

  Protected _det.real = _mIn\m11*_inv\m11 + _mIn\m12*_inv\m21 + _mIn\m13*_inv\m31 + _mIn\m14*_inv\m41
  If Abs(_det) <= #DET_EPSILON
    ProcedureReturn #False
  EndIf

  _inv\m12 = -_mIn\m12*_mIn\m33*_mIn\m44 + _mIn\m12*_mIn\m34*_mIn\m43 + _mIn\m32*_mIn\m13*_mIn\m44 - _mIn\m32*_mIn\m14*_mIn\m43 - _mIn\m42*_mIn\m13*_mIn\m34 + _mIn\m42*_mIn\m14*_mIn\m33
  _inv\m22 =  _mIn\m11*_mIn\m33*_mIn\m44 - _mIn\m11*_mIn\m34*_mIn\m43 - _mIn\m31*_mIn\m13*_mIn\m44 + _mIn\m31*_mIn\m14*_mIn\m43 + _mIn\m41*_mIn\m13*_mIn\m34 - _mIn\m41*_mIn\m14*_mIn\m33
  _inv\m32 = -_mIn\m11*_mIn\m32*_mIn\m44 + _mIn\m11*_mIn\m34*_mIn\m42 + _mIn\m31*_mIn\m12*_mIn\m44 - _mIn\m31*_mIn\m14*_mIn\m42 - _mIn\m41*_mIn\m12*_mIn\m34 + _mIn\m41*_mIn\m14*_mIn\m32
  _inv\m42 =  _mIn\m11*_mIn\m32*_mIn\m43 - _mIn\m11*_mIn\m33*_mIn\m42 - _mIn\m31*_mIn\m12*_mIn\m43 + _mIn\m31*_mIn\m13*_mIn\m42 + _mIn\m41*_mIn\m12*_mIn\m33 - _mIn\m41*_mIn\m13*_mIn\m32

  _inv\m13 =  _mIn\m12*_mIn\m23*_mIn\m44 - _mIn\m12*_mIn\m24*_mIn\m43 - _mIn\m22*_mIn\m13*_mIn\m44 + _mIn\m22*_mIn\m14*_mIn\m43 + _mIn\m42*_mIn\m13*_mIn\m24 - _mIn\m42*_mIn\m14*_mIn\m23
  _inv\m23 = -_mIn\m11*_mIn\m23*_mIn\m44 + _mIn\m11*_mIn\m24*_mIn\m43 + _mIn\m21*_mIn\m13*_mIn\m44 - _mIn\m21*_mIn\m14*_mIn\m43 - _mIn\m41*_mIn\m13*_mIn\m24 + _mIn\m41*_mIn\m14*_mIn\m23
  _inv\m33 =  _mIn\m11*_mIn\m22*_mIn\m44 - _mIn\m11*_mIn\m24*_mIn\m42 - _mIn\m21*_mIn\m12*_mIn\m44 + _mIn\m21*_mIn\m14*_mIn\m42 + _mIn\m41*_mIn\m12*_mIn\m24 - _mIn\m41*_mIn\m14*_mIn\m22
  _inv\m43 = -_mIn\m11*_mIn\m22*_mIn\m43 + _mIn\m11*_mIn\m23*_mIn\m42 + _mIn\m21*_mIn\m12*_mIn\m43 - _mIn\m21*_mIn\m13*_mIn\m42 - _mIn\m41*_mIn\m12*_mIn\m23 + _mIn\m41*_mIn\m13*_mIn\m22

  _inv\m14 = -_mIn\m12*_mIn\m23*_mIn\m34 + _mIn\m12*_mIn\m24*_mIn\m33 + _mIn\m22*_mIn\m13*_mIn\m34 - _mIn\m22*_mIn\m14*_mIn\m33 - _mIn\m32*_mIn\m13*_mIn\m24 + _mIn\m32*_mIn\m14*_mIn\m23
  _inv\m24 =  _mIn\m11*_mIn\m23*_mIn\m34 - _mIn\m11*_mIn\m24*_mIn\m33 - _mIn\m21*_mIn\m13*_mIn\m34 + _mIn\m21*_mIn\m14*_mIn\m33 + _mIn\m31*_mIn\m13*_mIn\m24 - _mIn\m31*_mIn\m14*_mIn\m23
  _inv\m34 = -_mIn\m11*_mIn\m22*_mIn\m34 + _mIn\m11*_mIn\m24*_mIn\m32 + _mIn\m21*_mIn\m12*_mIn\m34 - _mIn\m21*_mIn\m14*_mIn\m32 - _mIn\m31*_mIn\m12*_mIn\m24 + _mIn\m31*_mIn\m14*_mIn\m22
  _inv\m44 =  _mIn\m11*_mIn\m22*_mIn\m33 - _mIn\m11*_mIn\m23*_mIn\m32 - _mIn\m21*_mIn\m12*_mIn\m33 + _mIn\m21*_mIn\m13*_mIn\m32 + _mIn\m31*_mIn\m12*_mIn\m23 - _mIn\m31*_mIn\m13*_mIn\m22

  Protected.real _invDet = 1.0 / _det
  Protected.i _r
  For _r = 0 To 3
    _mOut\v[_r]\x = _inv\v[_r]\x * _invDet
    _mOut\v[_r]\y = _inv\v[_r]\y * _invDet
    _mOut\v[_r]\z = _inv\v[_r]\z * _invDet
    _mOut\v[_r]\w = _inv\v[_r]\w * _invDet
  Next
  ProcedureReturn #True
EndMacro

; Batch / Array Fallback Macros (type-agnostic for VECf & VECd)

Macro mac_vecAddArray(_pOut, _pA, _pB, _count)
  Protected.i I
  Protected *_dst.TVector = _pOut
  Protected *_srcA.TVector = _pA
  Protected *_srcB.TVector = _pB
  For I = 1 To _count
    *_dst\x = *_srcA\x + *_srcB\x
    *_dst\y = *_srcA\y + *_srcB\y
    *_dst\z = *_srcA\z + *_srcB\z
    *_dst\w = *_srcA\w + *_srcB\w
    *_dst + SizeOf(TVector) : *_srcA + SizeOf(TVector) : *_srcB + SizeOf(TVector)
  Next
EndMacro

Macro mac_vecSubArray(_pOut, _pA, _pB, _count)
  Protected.i I
  Protected *_dst.TVector = _pOut
  Protected *_srcA.TVector = _pA
  Protected *_srcB.TVector = _pB
  For I = 1 To _count
    *_dst\x = *_srcA\x - *_srcB\x
    *_dst\y = *_srcA\y - *_srcB\y
    *_dst\z = *_srcA\z - *_srcB\z
    *_dst\w = *_srcA\w - *_srcB\w
    *_dst + SizeOf(TVector) : *_srcA + SizeOf(TVector) : *_srcB + SizeOf(TVector)
  Next
EndMacro

Macro mac_vecMulArray(_pOut, _pA, _pB, _count)
  Protected.i I
  Protected *_dst.TVector = _pOut
  Protected *_srcA.TVector = _pA
  Protected *_srcB.TVector = _pB
  For I = 1 To _count
    *_dst\x = *_srcA\x * *_srcB\x
    *_dst\y = *_srcA\y * *_srcB\y
    *_dst\z = *_srcA\z * *_srcB\z
    *_dst\w = *_srcA\w * *_srcB\w
    *_dst + SizeOf(TVector) : *_srcA + SizeOf(TVector) : *_srcB + SizeOf(TVector)
  Next
EndMacro

Macro mac_vecScaleArray(_pOut, _pA, _scale, _count)
  Protected.i I
  Protected *_dst.TVector = _pOut
  Protected *_srcA.TVector = _pA
  For I = 1 To _count
    *_dst\x = *_srcA\x * _scale
    *_dst\y = *_srcA\y * _scale
    *_dst\z = *_srcA\z * _scale
    *_dst\w = *_srcA\w * _scale
    *_dst + SizeOf(TVector) : *_srcA + SizeOf(TVector)
  Next
EndMacro

Macro mac_matVecMulArray(_pOut, _pIn, _mIn, _count)
  Protected.i I
  Protected *_dst.TVector = _pOut
  Protected *_src.TVector = _pIn, _tmpV.TVector
  For I = 1 To _count
    _tmpV\x = (*_src\x * _mIn\m11) + (*_src\y * _mIn\m21) + (*_src\z * _mIn\m31) + (*_src\w * _mIn\m41)
    _tmpV\y = (*_src\x * _mIn\m12) + (*_src\y * _mIn\m22) + (*_src\z * _mIn\m32) + (*_src\w * _mIn\m42)
    _tmpV\z = (*_src\x * _mIn\m13) + (*_src\y * _mIn\m23) + (*_src\z * _mIn\m33) + (*_src\w * _mIn\m43)
    _tmpV\w = (*_src\x * _mIn\m14) + (*_src\y * _mIn\m24) + (*_src\z * _mIn\m34) + (*_src\w * _mIn\m44)
    CopyStructure(@_tmpV, *_dst, TVector)
    *_dst + SizeOf(TVector) : *_src + SizeOf(TVector)
  Next
EndMacro

; Quaternion Macros (type-agnostic for VECf & VECd)

Macro mac_quatIdentity(_qOut)
  _qOut\x = 0.0 
  _qOut\y = 0.0 
  _qOut\z = 0.0 
  _qOut\w = 1.0
EndMacro

Macro mac_quatNormalize(_qOut, _qIn)
  Protected.real _lenSq, _invLen
  _lenSq = (_qIn\x * _qIn\x) + (_qIn\y * _qIn\y) + (_qIn\z * _qIn\z) + (_qIn\w * _qIn\w)
  If _lenSq > 0.0
    _invLen = 1.0 / Sqr(_lenSq)
    _qOut\x = _qIn\x * _invLen
    _qOut\y = _qIn\y * _invLen
    _qOut\z = _qIn\z * _invLen
    _qOut\w = _qIn\w * _invLen
  Else
    mac_quatIdentity(_qOut)
  EndIf
EndMacro

Macro mac_quatMul(_qOut, _q1, _q2)
  Protected _tmpQ.TVector
  _tmpQ\x = (_q1\w * _q2\x) + (_q1\x * _q2\w) + (_q1\y * _q2\z) - (_q1\z * _q2\y)
  _tmpQ\y = (_q1\w * _q2\y) - (_q1\x * _q2\z) + (_q1\y * _q2\w) + (_q1\z * _q2\x)
  _tmpQ\z = (_q1\w * _q2\z) + (_q1\x * _q2\y) - (_q1\y * _q2\x) + (_q1\z * _q2\w)
  _tmpQ\w = (_q1\w * _q2\w) - (_q1\x * _q2\x) - (_q1\y * _q2\y) - (_q1\z * _q2\z)
  CopyStructure(@_tmpQ, _qOut, TVector)
EndMacro

Macro mac_quatFromAxisAngle(_qOut, _axis, _angleRad)
  Protected.real _halfAngle, _s
  _halfAngle = _angleRad * 0.5
  _s = Sin(_halfAngle)
  _qOut\x = _axis\x * _s
  _qOut\y = _axis\y * _s
  _qOut\z = _axis\z * _s
  _qOut\w = Cos(_halfAngle)
EndMacro

Macro mac_quatFromEuler(_qOut, _pitchX, _yawY, _rollZ)
  Protected.real _cx = Cos(_pitchX * 0.5), _sx = Sin(_pitchX * 0.5)
  Protected.real _cy = Cos(_yawY * 0.5),   _sy = Sin(_yawY * 0.5)
  Protected.real _cz = Cos(_rollZ * 0.5),  _sz = Sin(_rollZ * 0.5)
  _qOut\x = (_sx * _cy * _cz) + (_cx * _sy * _sz)
  _qOut\y = (_cx * _sy * _cz) - (_sx * _cy * _sz)
  _qOut\z = (_cx * _cy * _sz) - (_sx * _sy * _cz)
  _qOut\w = (_cx * _cy * _cz) + (_sx * _sy * _sz)
EndMacro

Macro mac_quatSlerp(_qOut, _q1, _q2, _t)
  Protected.real _cosTheta = (_q1\x * _q2\x) + (_q1\y * _q2\y) + (_q1\z * _q2\z) + (_q1\w * _q2\w)
  Protected _q2Copy.TVector
  CopyStructure(_q2, @_q2Copy, TVector)
  If _cosTheta < 0.0
    _cosTheta = -_cosTheta
    _q2Copy\x = -_q2Copy\x : _q2Copy\y = -_q2Copy\y : _q2Copy\z = -_q2Copy\z : _q2Copy\w = -_q2Copy\w
  EndIf
  Protected.real _scale0, _scale1
  If _cosTheta > 0.9995
    _scale0 = 1.0 - _t
    _scale1 = _t
  Else
    Protected.real _theta = ACos(_cosTheta)
    Protected.real _sinTheta = Sin(_theta)
    _scale0 = Sin((1.0 - _t) * _theta) / _sinTheta
    _scale1 = Sin(_t * _theta) / _sinTheta
  EndIf
  _qOut\x = (_scale0 * _q1\x) + (_scale1 * _q2Copy\x)
  _qOut\y = (_scale0 * _q1\y) + (_scale1 * _q2Copy\y)
  _qOut\z = (_scale0 * _q1\z) + (_scale1 * _q2Copy\z)
  _qOut\w = (_scale0 * _q1\w) + (_scale1 * _q2Copy\w)
EndMacro

Macro mac_quatToMatrix(_mOut, _qIn)
  Protected.real _x = _qIn\x, _y = _qIn\y, _z = _qIn\z, _w = _qIn\w
  Protected.real _x2 = _x + _x,  _y2 = _y + _y,  _z2 = _z + _z
  Protected.real _xx = _x * _x2, _xy = _x * _y2, _xz = _x * _z2
  Protected.real _yy = _y * _y2, _yz = _y * _z2, _zz = _z * _z2
  Protected.real _wx = _w * _x2, _wy = _w * _y2, _wz = _w * _z2
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = 1.0 - (_yy + _zz) : _mOut\m12 = _xy + _wz         : _mOut\m13 = _xz - _wy
  _mOut\m21 = _xy - _wz         : _mOut\m22 = 1.0 - (_xx + _zz) : _mOut\m23 = _yz + _wx
  _mOut\m31 = _xz + _wy         : _mOut\m32 = _yz - _wx         : _mOut\m33 = 1.0 - (_xx + _yy)
  _mOut\m44 = 1.0
EndMacro

; Camera & Projection Matrices (Left-Handed, Row-Major v * M)

Macro mac_matLookAtLH(_mOut, _eye, _target, _up)
  Protected _zAxis.TVector, _xAxis.TVector, _yAxis.TVector
  ; Forward axis: Normalize(target - eye)
  vecSub(@_zAxis, _target, _eye)
  vecNormalize(@_zAxis, @_zAxis)
  ; Right axis: Normalize(up x zAxis)
  vecCross(@_xAxis, _up, @_zAxis)
  vecNormalize(@_xAxis, @_xAxis)
  ; Recomputed orthogonal Up axis: zAxis x xAxis
  vecCross(@_yAxis, @_zAxis, @_xAxis)

  _mOut\m11 = _xAxis\x : _mOut\m12 = _yAxis\x : _mOut\m13 = _zAxis\x : _mOut\m14 = 0.0
  _mOut\m21 = _xAxis\y : _mOut\m22 = _yAxis\y : _mOut\m23 = _zAxis\y : _mOut\m24 = 0.0
  _mOut\m31 = _xAxis\z : _mOut\m32 = _yAxis\z : _mOut\m33 = _zAxis\z : _mOut\m34 = 0.0
  _mOut\m41 = -vecDot(@_xAxis, _eye)
  _mOut\m42 = -vecDot(@_yAxis, _eye)
  _mOut\m43 = -vecDot(@_zAxis, _eye)
  _mOut\m44 = 1.0
EndMacro

Macro mac_matPerspectiveFovLH(_mOut, _fovYRad, _aspect, _zNear, _zFar)
  Protected.real _yScale = 1.0 / Tan(_fovYRad * 0.5)
  Protected.real _xScale = _yScale / _aspect
  Protected.real _zRange = _zFar / (_zFar - _zNear)
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = _xScale
  _mOut\m22 = _yScale
  _mOut\m33 = _zRange
  _mOut\m34 = 1.0
  _mOut\m43 = -_zNear * _zRange
EndMacro

Macro mac_matOrthoLH(_mOut, _width, _height, _zNear, _zFar)
  Protected.real _zRange = 1.0 / (_zFar - _zNear)
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = 2.0 / _width
  _mOut\m22 = 2.0 / _height
  _mOut\m33 = _zRange
  _mOut\m43 = -_zNear * _zRange
  _mOut\m44 = 1.0
EndMacro

; Camera & Projection Matrices (Right-Handed, Row-Major v * M)

Macro mac_matLookAtRH(_mOut, _eye, _target, _up)
  Protected _zAxis.TVector, _xAxis.TVector, _yAxis.TVector
  ; Forward axis points away from target: Normalize(eye - target)
  vecSub(@_zAxis, _eye, _target)
  vecNormalize(@_zAxis, @_zAxis)
  ; Right axis: Normalize(up x zAxis)
  vecCross(@_xAxis, _up, @_zAxis)
  vecNormalize(@_xAxis, @_xAxis)
  ; Recomputed orthogonal Up axis: zAxis x xAxis
  vecCross(@_yAxis, @_zAxis, @_xAxis)

  _mOut\m11 = _xAxis\x : _mOut\m12 = _yAxis\x : _mOut\m13 = _zAxis\x : _mOut\m14 = 0.0
  _mOut\m21 = _xAxis\y : _mOut\m22 = _yAxis\y : _mOut\m23 = _zAxis\y : _mOut\m24 = 0.0
  _mOut\m31 = _xAxis\z : _mOut\m32 = _yAxis\z : _mOut\m33 = _zAxis\z : _mOut\m34 = 0.0
  _mOut\m41 = -vecDot(@_xAxis, _eye)
  _mOut\m42 = -vecDot(@_yAxis, _eye)
  _mOut\m43 = -vecDot(@_zAxis, _eye)
  _mOut\m44 = 1.0
EndMacro

Macro mac_matPerspectiveFovRH(_mOut, _fovYRad, _aspect, _zNear, _zFar)
  Protected.real _yScale = 1.0 / Tan(_fovYRad * 0.5)
  Protected.real _xScale = _yScale / _aspect
  Protected.real _zRange = _zFar / (_zNear - _zFar)
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = _xScale
  _mOut\m22 = _yScale
  _mOut\m33 = _zRange
  _mOut\m34 = -1.0
  _mOut\m43 = _zNear * _zRange
EndMacro

Macro mac_matOrthoRH(_mOut, _width, _height, _zNear, _zFar)
  Protected.real _zRange = 1.0 / (_zNear - _zFar)
  ClearStructure(_mOut, TMatrix)
  _mOut\m11 = 2.0 / _width
  _mOut\m22 = 2.0 / _height
  _mOut\m33 = _zRange
  _mOut\m43 = _zNear * _zRange
  _mOut\m44 = 1.0
EndMacro

; Frustum Culling Macros (Row-Major v * M, type-agnostic for VECf & VECd)

Macro mac_frustumExtract(_fOut, _mVP, _normalize)
  ; Left plane: Row4 + Row1
  _fOut\plane[0]\x = _mVP\m14 + _mVP\m11
  _fOut\plane[0]\y = _mVP\m24 + _mVP\m21
  _fOut\plane[0]\z = _mVP\m34 + _mVP\m31
  _fOut\plane[0]\w = _mVP\m44 + _mVP\m41

  ; Right plane: Row4 - Row1
  _fOut\plane[1]\x = _mVP\m14 - _mVP\m11
  _fOut\plane[1]\y = _mVP\m24 - _mVP\m21
  _fOut\plane[1]\z = _mVP\m34 - _mVP\m31
  _fOut\plane[1]\w = _mVP\m44 - _mVP\m41

  ; Bottom plane: Row4 + Row2
  _fOut\plane[2]\x = _mVP\m14 + _mVP\m12
  _fOut\plane[2]\y = _mVP\m24 + _mVP\m22
  _fOut\plane[2]\z = _mVP\m34 + _mVP\m32
  _fOut\plane[2]\w = _mVP\m44 + _mVP\m42

  ; Top plane: Row4 - Row2
  _fOut\plane[3]\x = _mVP\m14 - _mVP\m12
  _fOut\plane[3]\y = _mVP\m24 - _mVP\m22
  _fOut\plane[3]\z = _mVP\m34 - _mVP\m32
  _fOut\plane[3]\w = _mVP\m44 - _mVP\m42

  ; Near plane: Row3 (for [0..1] depth) or Row4 + Row3 (valid for both if normalized)
  _fOut\plane[4]\x = _mVP\m14 + _mVP\m13
  _fOut\plane[4]\y = _mVP\m24 + _mVP\m23
  _fOut\plane[4]\z = _mVP\m34 + _mVP\m33
  _fOut\plane[4]\w = _mVP\m44 + _mVP\m43

  ; Far plane: Row4 - Row3
  _fOut\plane[5]\x = _mVP\m14 - _mVP\m13
  _fOut\plane[5]\y = _mVP\m24 - _mVP\m23
  _fOut\plane[5]\z = _mVP\m34 - _mVP\m33
  _fOut\plane[5]\w = _mVP\m44 - _mVP\m43

  If _normalize
    Protected.i _p
    Protected.real _invLen
    For _p = 0 To 5
      _invLen = vecLength(@_fOut\plane[_p])
      If _invLen > 0.0
        _invLen = 1.0 / _invLen
        _fOut\plane[_p]\x * _invLen
        _fOut\plane[_p]\y * _invLen
        _fOut\plane[_p]\z * _invLen
        _fOut\plane[_p]\w * _invLen
      EndIf
    Next
  EndIf
EndMacro

Macro mac_frustumTestPoint(_fIn, _pt)
  Protected.i _p
  Protected.real _dist
  For _p = 0 To 5
    _dist = vecDot(@_fIn\plane[_p], _pt) + _fIn\plane[_p]\w
    If _dist < 0.0
      ProcedureReturn #CULL_OUTSIDE
    EndIf
  Next
  ProcedureReturn #CULL_INSIDE
EndMacro

Macro mac_frustumTestSphere(_fIn, _center, _radius)
  Protected.i _p, _res = #CULL_INSIDE
  Protected.real _dist
  For _p = 0 To 5
    _dist = vecDot(@_fIn\plane[_p], _center) + _fIn\plane[_p]\w
    If _dist < -_radius
      ProcedureReturn #CULL_OUTSIDE
    ElseIf _dist < _radius
      _res = #CULL_INTERSECT
    EndIf
  Next
  ProcedureReturn _res
EndMacro

Macro mac_frustumTestAABB(_fIn, _minB, _maxB)
  Protected.i _p, _res = #CULL_INSIDE
  Protected.real _px, _py, _pz, _nx, _ny, _nz
  For _p = 0 To 5
    ; Positive vertex (furthest along plane normal) & Negative vertex
    If _fIn\plane[_p]\x >= 0.0 : _px = _maxB\x : _nx = _minB\x : Else : _px = _minB\x : _nx = _maxB\x : EndIf
    If _fIn\plane[_p]\y >= 0.0 : _py = _maxB\y : _ny = _minB\y : Else : _py = _minB\y : _ny = _maxB\y : EndIf
    If _fIn\plane[_p]\z >= 0.0 : _pz = _maxB\z : _nz = _minB\z : Else : _pz = _minB\z : _nz = _maxB\z : EndIf

    If ((_fIn\plane[_p]\x * _px) + (_fIn\plane[_p]\y * _py) + (_fIn\plane[_p]\z * _pz) + _fIn\plane[_p]\w) < 0.0
      ProcedureReturn #CULL_OUTSIDE
    EndIf
    If ((_fIn\plane[_p]\x * _nx) + (_fIn\plane[_p]\y * _ny) + (_fIn\plane[_p]\z * _nz) + _fIn\plane[_p]\w) < 0.0
      _res = #CULL_INTERSECT
    EndIf
  Next
  ProcedureReturn _res
EndMacro

; 3D Mouse Picking & Ray Intersection Macros (type-agnostic for VECf & VECd)

Macro mac_rayFromScreen(_rOut, _mx, _my, _sw, _sh, _mView, _mProj)
  Protected _mVP.TMatrix, _mInvVP.TMatrix
  Protected.real _ndcX = ((2.0 * _mx) / _sw) - 1.0
  Protected.real _ndcY = 1.0 - ((2.0 * _my) / _sh) ; Top = +1, Bottom = -1

  matMul(@_mVP, _mView, _mProj)
  If matInverse(@_mInvVP, @_mVP) = #False
    ProcedureReturn #False
  EndIf

  ; Unproject Near point (z = 0.0 in [0..1] depth, also works for [-1..1]) & Far point (z = 1.0)
  Protected _pNear.TVector, _pFar.TVector
  _pNear\x = _ndcX : _pNear\y = _ndcY : _pNear\z = 0.0 : _pNear\w = 1.0
  _pFar\x  = _ndcX : _pFar\y  = _ndcY : _pFar\z  = 1.0 : _pFar\w  = 1.0

  matVecMul(@_pNear, @_pNear, @_mInvVP)
  matVecMul(@_pFar,  @_pFar,  @_mInvVP)

  ; Perspective divide (homogeneous clip -> world coordinates)
  If _pNear\w <> 0.0
    Protected.real _invW1 = 1.0 / _pNear\w
    _pNear\x * _invW1 : _pNear\y * _invW1 : _pNear\z * _invW1 : _pNear\w = 1.0
  EndIf
  If _pFar\w <> 0.0
    Protected.real _invW2 = 1.0 / _pFar\w
    _pFar\x * _invW2 : _pFar\y * _invW2 : _pFar\z * _invW2 : _pFar\w = 1.0
  EndIf

  CopyStructure(@_pNear, @_rOut\origin, TVector)
  vecSub(@_rOut\dir, @_pFar, @_pNear)
  _rOut\dir\w = 0.0
  vecNormalize(@_rOut\dir, @_rOut\dir)
  ProcedureReturn #True
EndMacro

Macro mac_rayIntersectSphere(_ray, _center, _radius, _pOutDist)
  Protected _oc.TVector
  vecSub(@_oc, @_ray\origin, _center)
  Protected.real _b = vecDot(@_oc, @_ray\dir)
  Protected.real _c = vecDot(@_oc, @_oc) - (_radius * _radius)
  Protected.real _disc = (_b * _b) - _c

  If 0.0 > _disc
    ProcedureReturn #False
  EndIf

  Protected.real _sqrtDisc = Sqr(_disc)
  Protected.real _t = -_b - _sqrtDisc
  If 0.0 > _t
    _t = -_b + _sqrtDisc
    If 0.0 > _t
      ProcedureReturn #False
    EndIf
  EndIf

  If _pOutDist
    _pOutDist\real = _t ; Note: Use .d in VECd wrapper or handle via macro parameter
  EndIf
  ProcedureReturn #True
EndMacro

; Slab method for Axis-Aligned Bounding Box (AABB)
Macro mac_rayIntersectAABB(_ray, _minB, _maxB, _pOutDist)
  Protected.real _tMin, _tMax = 1e30
  Protected.real _invD, _t1, _t2, _tmp

  ; X-Slab
  If Abs(_ray\dir\x) > #DET_EPSILON
    _invD = 1.0 / _ray\dir\x
    _t1 = (_minB\x - _ray\origin\x) * _invD
    _t2 = (_maxB\x - _ray\origin\x) * _invD
    If _t1 > _t2 : _tmp = _t1 : _t1 = _t2 : _t2 = _tmp : EndIf
    If _t1 > _tMin : _tMin = _t1 : EndIf
    If _tMax > _t2 : _tMax = _t2 : EndIf
    If _tMin > _tMax : ProcedureReturn #False : EndIf
  ElseIf (_minB\x > _ray\origin\x) Or (_ray\origin\x > _maxB\x)
    ProcedureReturn #False
  EndIf

  ; Y-Slab
  If Abs(_ray\dir\y) > #DET_EPSILON
    _invD = 1.0 / _ray\dir\y
    _t1 = (_minB\y - _ray\origin\y) * _invD
    _t2 = (_maxB\y - _ray\origin\y) * _invD
    If _t1 > _t2 : _tmp = _t1 : _t1 = _t2 : _t2 = _tmp : EndIf
    If _t1 > _tMin : _tMin = _t1 : EndIf
    If _tMax > _t2 : _tMax = _t2 : EndIf
    If _tMin > _tMax : ProcedureReturn #False : EndIf
  ElseIf (_minB\y > _ray\origin\y) Or (_ray\origin\y > _maxB\y)
    ProcedureReturn #False
  EndIf

  ; Z-Slab
  If Abs(_ray\dir\z) > #DET_EPSILON
    _invD = 1.0 / _ray\dir\z
    _t1 = (_minB\z - _ray\origin\z) * _invD
    _t2 = (_maxB\z - _ray\origin\z) * _invD
    If _t1 > _t2 : _tmp = _t1 : _t1 = _t2 : _t2 = _tmp : EndIf
    If _t1 > _tMin : _tMin = _t1 : EndIf
    If _tMax > _t2 : _tMax = _t2 : EndIf
    If _tMin > _tMax : ProcedureReturn #False : EndIf
  ElseIf (_minB\z > _ray\origin\z) Or (_ray\origin\z > _maxB\z)
    ProcedureReturn #False
  EndIf

  If _pOutDist
    _pOutDist\real = _tMin
  EndIf
  ProcedureReturn #True
EndMacro

; Plane stored as TVector (x, y, z = normal, w = distance)
Macro mac_rayIntersectPlane(_ray, _plane, _pOutDist)
  Protected.real _denom = vecDot(_plane, @_ray\dir)
  If Abs(_denom) <= #DET_EPSILON
    ProcedureReturn #False
  EndIf
  Protected.real _t = -(vecDot(_plane, @_ray\origin) + _plane\w) / _denom
  If 0.0 > _t
    ProcedureReturn #False
  EndIf
  If _pOutDist
    _pOutDist\real = _t
  EndIf
  ProcedureReturn #True
EndMacro

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 244
; FirstLine = 241
; Folding = ---------
; EnableXP
; DPIAware