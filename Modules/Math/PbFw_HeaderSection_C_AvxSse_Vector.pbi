; C-Header Section for SSE AVX Vector functions
; x64 only!
; Beacuse gcc optimize as good with universal Vector
; better to use universal Vector functions
; for Module VECf and VECd

; XIncludeFile "PbFw_HeaderSection_C_AvxSse_Vector.pbi"

HeaderSection
  #define sseinline static inline __attribute__((always_inline))
 
  typedef long long pbquad;
  typedef long long pbint;

  // ======================================================================
  // Packed SINGKE FLOAT 128 Bit SSE
  // ======================================================================

  // 128-bit float vector definitions
  typedef float __m128 __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__(16)));
  typedef float __m128_u __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__ (1)));
  
  sseinline void sse_add_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b); 
      __builtin_ia32_storeups(out, __builtin_ia32_addps(xmm_a, xmm_b));
  }
  
  sseinline void sse_sub_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_subps(xmm_a, xmm_b));
  }
  
  sseinline void sse_mul_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_mulps(xmm_a, xmm_b));
  }
  
  sseinline void sse_div_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_divps(xmm_a, xmm_b));
  }
  
  sseinline void sse_and_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_andps(xmm_a, xmm_b));
  }
  
  sseinline void sse_or_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_orps(xmm_a, xmm_b));
  }
  
  sseinline void sse_xor_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_xorps(xmm_a, xmm_b));
  }
  
  sseinline void sse_sqrt_ps(float* out, const float* a)
  {
      __builtin_ia32_storeups(out, __builtin_ia32_sqrtps(__builtin_ia32_loadups(a)));
  }
  
  /* Reziproke value 1/x */
  sseinline void sse_rcp_ps(float* out, const float* a)
  {
      __builtin_ia32_storeups(out, __builtin_ia32_rcpps(__builtin_ia32_loadups(a)));
  }
  
  sseinline void sse_rsqrt_ps(float* out, const float* a)
  {
      __builtin_ia32_storeups(out, __builtin_ia32_rsqrtps(__builtin_ia32_loadups(a)));
  }
  
  sseinline void sse_min_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_minps(xmm_a, xmm_b));
  }
  
  sseinline void sse_max_ps(float* out, const float* a, const float* b)
  {
      __m128 xmm_a = __builtin_ia32_loadups(a);
      __m128 xmm_b = __builtin_ia32_loadups(b);
      __builtin_ia32_storeups(out, __builtin_ia32_maxps(xmm_a, xmm_b));
  }

  sseinline float sse_dot3_ps(const float* a, const float* b)
  {
      __m128 va = __builtin_ia32_loadups(a);
      __m128 vb = __builtin_ia32_loadups(b);
      __m128 mul = __builtin_ia32_mulps(va, vb);
      // x + y + z im Register ohne SSE3-Abhängigkeit zusammenfalten
      __m128 shuf_y = __builtin_ia32_shufps(mul, mul, 0x55); // [y, y, y, y]
      __m128 shuf_z = __builtin_ia32_shufps(mul, mul, 0xAA); // [z, z, z, z]
      __m128 sum = __builtin_ia32_addps(__builtin_ia32_addps(mul, shuf_y), shuf_z);
      return sum[0];
  }
  
  sseinline float sse_length3_ps(const float* a)
  {
      __m128 va = __builtin_ia32_loadups(a);
      __m128 mul = __builtin_ia32_mulps(va, va);
      __m128 shuf_y = __builtin_ia32_shufps(mul, mul, 0x55);
      __m128 shuf_z = __builtin_ia32_shufps(mul, mul, 0xAA);
      __m128 sum = __builtin_ia32_addps(__builtin_ia32_addps(mul, shuf_y), shuf_z);
      return __builtin_ia32_sqrtss(sum)[0];
  }
  
  sseinline void sse_normalize3_ps(float* out, const float* a)
  {
      __m128 va = __builtin_ia32_loadups(a);
      __m128 mul = __builtin_ia32_mulps(va, va);
      __m128 shuf_y = __builtin_ia32_shufps(mul, mul, 0x55);
      __m128 shuf_z = __builtin_ia32_shufps(mul, mul, 0xAA);
      __m128 sum = __builtin_ia32_addps(__builtin_ia32_addps(mul, shuf_y), shuf_z);
      if (sum[0] > 0.0f) {
          __m128 len = __builtin_ia32_sqrtps(sum);
          __builtin_ia32_storeups(out, __builtin_ia32_divps(va, len));
      } else {
          __builtin_ia32_storeups(out, (__m128){0.0f, 0.0f, 0.0f, 0.0f});
      }
  }
  
  sseinline void sse_cross3_ps(float* out, const float* a, const float* b)
  {
      __m128 va = __builtin_ia32_loadups(a);
      __m128 vb = __builtin_ia32_loadups(b);
      // (a.yzx * b.zxy) - (a.zxy * b.yzx), w bleibt 0
      __m128 a_yzx = __builtin_ia32_shufps(va, va, 0xC9); // (3<<6)|(0<<4)|(2<<2)|1
      __m128 b_zxy = __builtin_ia32_shufps(vb, vb, 0xD2); // (3<<6)|(1<<4)|(0<<2)|2
      __m128 a_zxy = __builtin_ia32_shufps(va, va, 0xD2);
      __m128 b_yzx = __builtin_ia32_shufps(vb, vb, 0xC9);
      __m128 res = __builtin_ia32_subps(__builtin_ia32_mulps(a_yzx, b_zxy), __builtin_ia32_mulps(a_zxy, b_yzx));
      res[3] = 0.0f;
      __builtin_ia32_storeups(out, res);
  }
  
  sseinline void sse_lerp_ps(float* out, const float* a, const float* b, float t)
  {
      __m128 va = __builtin_ia32_loadups(a);
      __m128 vb = __builtin_ia32_loadups(b);
      __m128 vt = (__m128){t, t, t, t};
      __m128 diff = __builtin_ia32_subps(vb, va);
      __builtin_ia32_storeups(out, __builtin_ia32_addps(va, __builtin_ia32_mulps(diff, vt)));
  }


  sseinline void sse_mat4_identity_ps(float* out)
  {
      __builtin_ia32_storeups(out + 0,  (__m128){1.0f, 0.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){0.0f, 1.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){0.0f, 0.0f, 1.0f, 0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
  }
  
  sseinline void sse_mat4_transpose_ps(float* out, const float* m)
  {
      __m128 r0 = __builtin_ia32_loadups(m + 0);
      __m128 r1 = __builtin_ia32_loadups(m + 4);
      __m128 r2 = __builtin_ia32_loadups(m + 8);
      __m128 r3 = __builtin_ia32_loadups(m + 12);
  
      __m128 t0 = __builtin_ia32_unpcklps(r0, r1); // [m11, m21, m12, m22]
      __m128 t1 = __builtin_ia32_unpckhps(r0, r1); // [m13, m23, m14, m24]
      __m128 t2 = __builtin_ia32_unpcklps(r2, r3); // [m31, m41, m32, m42]
      __m128 t3 = __builtin_ia32_unpckhps(r2, r3); // [m33, m43, m34, m44]
  
      __builtin_ia32_storeups(out + 0,  __builtin_ia32_movlhps(t0, t2));
      __builtin_ia32_storeups(out + 4,  __builtin_ia32_movhlps(t2, t0));
      __builtin_ia32_storeups(out + 8,  __builtin_ia32_movlhps(t1, t3));
      __builtin_ia32_storeups(out + 12, __builtin_ia32_movhlps(t3, t1));
  }
  
  // Vector * Matrix (Row-Vector v[1x4] * Matrix m[4x4])
  sseinline void sse_vec4_mat4_mul_ps(float* out, const float* v, const float* m)
  {
      __m128 vv = __builtin_ia32_loadups(v);
      __m128 r0 = __builtin_ia32_loadups(m + 0);
      __m128 r1 = __builtin_ia32_loadups(m + 4);
      __m128 r2 = __builtin_ia32_loadups(m + 8);
      __m128 r3 = __builtin_ia32_loadups(m + 12);
  
      __m128 vx = __builtin_ia32_shufps(vv, vv, 0x00);
      __m128 vy = __builtin_ia32_shufps(vv, vv, 0x55);
      __m128 vz = __builtin_ia32_shufps(vv, vv, 0xAA);
      __m128 vw = __builtin_ia32_shufps(vv, vv, 0xFF);
  
      __m128 res = __builtin_ia32_mulps(vx, r0);
      res = __builtin_ia32_addps(res, __builtin_ia32_mulps(vy, r1));
      res = __builtin_ia32_addps(res, __builtin_ia32_mulps(vz, r2));
      res = __builtin_ia32_addps(res, __builtin_ia32_mulps(vw, r3));
  
      __builtin_ia32_storeups(out, res);
  }
  
  // Matrix * Matrix (4x4 * 4x4)
  sseinline void sse_mat4_mul_ps(float* out, const float* a, const float* b)
  {
      __m128 b0 = __builtin_ia32_loadups(b + 0);
      __m128 b1 = __builtin_ia32_loadups(b + 4);
      __m128 b2 = __builtin_ia32_loadups(b + 8);
      __m128 b3 = __builtin_ia32_loadups(b + 12);
  
      __m128 r0 = __builtin_ia32_loadups(a + 0);
      __m128 r1 = __builtin_ia32_loadups(a + 4);
      __m128 r2 = __builtin_ia32_loadups(a + 8);
      __m128 r3 = __builtin_ia32_loadups(a + 12);
  
      __m128 o0 = __builtin_ia32_addps(
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r0, r0, 0x00), b0), __builtin_ia32_mulps(__builtin_ia32_shufps(r0, r0, 0x55), b1)),
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r0, r0, 0xAA), b2), __builtin_ia32_mulps(__builtin_ia32_shufps(r0, r0, 0xFF), b3)));
  
      __m128 o1 = __builtin_ia32_addps(
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r1, r1, 0x00), b0), __builtin_ia32_mulps(__builtin_ia32_shufps(r1, r1, 0x55), b1)),
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r1, r1, 0xAA), b2), __builtin_ia32_mulps(__builtin_ia32_shufps(r1, r1, 0xFF), b3)));
  
      __m128 o2 = __builtin_ia32_addps(
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r2, r2, 0x00), b0), __builtin_ia32_mulps(__builtin_ia32_shufps(r2, r2, 0x55), b1)),
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r2, r2, 0xAA), b2), __builtin_ia32_mulps(__builtin_ia32_shufps(r2, r2, 0xFF), b3)));
  
      __m128 o3 = __builtin_ia32_addps(
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r3, r3, 0x00), b0), __builtin_ia32_mulps(__builtin_ia32_shufps(r3, r3, 0x55), b1)),
          __builtin_ia32_addps(__builtin_ia32_mulps(__builtin_ia32_shufps(r3, r3, 0xAA), b2), __builtin_ia32_mulps(__builtin_ia32_shufps(r3, r3, 0xFF), b3)));
  
      __builtin_ia32_storeups(out + 0,  o0);
      __builtin_ia32_storeups(out + 4,  o1);
      __builtin_ia32_storeups(out + 8,  o2);
      __builtin_ia32_storeups(out + 12, o3);
  }

  sseinline void sse_mat4_translation_ps(float* out, float x, float y, float z)
  {
      __builtin_ia32_storeups(out + 0,  (__m128){1.0f, 0.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){0.0f, 1.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){0.0f, 0.0f, 1.0f, 0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){x,    y,    z,    1.0f});
  }
  
  sseinline void sse_mat4_scale_ps(float* out, float sx, float sy, float sz)
  {
      __builtin_ia32_storeups(out + 0,  (__m128){sx,   0.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){0.0f, sy,   0.0f, 0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){0.0f, 0.0f, sz,   0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
  }
  
  sseinline void sse_mat4_rot_x_ps(float* out, float s, float c)
  {
      __builtin_ia32_storeups(out + 0,  (__m128){1.0f, 0.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){0.0f, c,    s,    0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){0.0f, -s,   c,    0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
  }
  
  sseinline void sse_mat4_rot_y_ps(float* out, float s, float c)
  {
      __builtin_ia32_storeups(out + 0,  (__m128){c,    0.0f, -s,   0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){0.0f, 1.0f, 0.0f, 0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){s,    0.0f, c,    0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
  }
  
  sseinline void sse_mat4_rot_z_ps(float* out, float s, float c)
  {
      __builtin_ia32_storeups(out + 0,  (__m128){c,    s,    0.0f, 0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){-s,   c,    0.0f, 0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){0.0f, 0.0f, 1.0f, 0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
  }
  
  // Vollständige 4x4 Matrix-Invertierung (Cramer-Kofaktor + SSE-Skalierung)
  sseinline int sse_mat4_inverse_ps(float* out, const float* m)
  {
      float inv[16];
      inv[0]  =  m[5]*m[10]*m[15] - m[5]*m[11]*m[14] - m[9]*m[6]*m[15] + m[9]*m[7]*m[14] + m[13]*m[6]*m[11] - m[13]*m[7]*m[10];
      inv[4]  = -m[4]*m[10]*m[15] + m[4]*m[11]*m[14] + m[8]*m[6]*m[15] - m[8]*m[7]*m[14] - m[12]*m[6]*m[11] + m[12]*m[7]*m[10];
      inv[8]  =  m[4]*m[9]*m[15]  - m[4]*m[11]*m[13] - m[8]*m[5]*m[15] + m[8]*m[7]*m[13] + m[12]*m[5]*m[11] - m[12]*m[7]*m[9];
      inv[12] = -m[4]*m[9]*m[14]  + m[4]*m[10]*m[13] + m[8]*m[5]*m[14] - m[8]*m[6]*m[13] - m[12]*m[5]*m[10] + m[12]*m[6]*m[9];
  
      float det = m[0]*inv[0] + m[1]*inv[4] + m[2]*inv[8] + m[3]*inv[12];
      if (det > -1e-7f && det < 1e-7f) return 0;
  
      inv[1]  = -m[1]*m[10]*m[15] + m[1]*m[11]*m[14] + m[9]*m[2]*m[15] - m[9]*m[3]*m[14] - m[13]*m[2]*m[11] + m[13]*m[3]*m[10];
      inv[5]  =  m[0]*m[10]*m[15] - m[0]*m[11]*m[14] - m[8]*m[2]*m[15] + m[8]*m[3]*m[14] + m[12]*m[2]*m[11] - m[12]*m[3]*m[10];
      inv[9]  = -m[0]*m[9]*m[15]  + m[0]*m[11]*m[13] + m[8]*m[1]*m[15] - m[8]*m[3]*m[13] - m[12]*m[1]*m[11] + m[12]*m[3]*m[9];
      inv[13] =  m[0]*m[9]*m[14]  - m[0]*m[10]*m[13] - m[8]*m[1]*m[14] + m[8]*m[2]*m[13] + m[12]*m[1]*m[10] - m[12]*m[2]*m[9];
  
      inv[2]  =  m[1]*m[6]*m[15] - m[1]*m[7]*m[14] - m[5]*m[2]*m[15] + m[5]*m[3]*m[14] + m[13]*m[2]*m[7] - m[13]*m[3]*m[6];
      inv[6]  = -m[0]*m[6]*m[15] + m[0]*m[7]*m[14] + m[4]*m[2]*m[15] - m[4]*m[3]*m[14] - m[12]*m[2]*m[7] + m[12]*m[3]*m[6];
      inv[10] =  m[0]*m[5]*m[15] - m[0]*m[7]*m[13] - m[4]*m[1]*m[15] + m[4]*m[3]*m[13] + m[12]*m[1]*m[7] - m[12]*m[3]*m[5];
      inv[14] = -m[0]*m[5]*m[14] + m[0]*m[6]*m[13] + m[4]*m[1]*m[14] - m[4]*m[2]*m[13] - m[12]*m[1]*m[6] + m[12]*m[2]*m[5];
  
      inv[3]  = -m[1]*m[6]*m[11] + m[1]*m[7]*m[10] + m[5]*m[2]*m[11] - m[5]*m[3]*m[10] - m[9]*m[2]*m[7] + m[9]*m[3]*m[6];
      inv[7]  =  m[0]*m[6]*m[11] - m[0]*m[7]*m[10] - m[4]*m[2]*m[11] + m[4]*m[3]*m[10] + m[8]*m[2]*m[7] - m[8]*m[3]*m[6];
      inv[11] = -m[0]*m[5]*m[11] + m[0]*m[7]*m[9]  + m[4]*m[1]*m[11] - m[4]*m[3]*m[9]  - m[8]*m[1]*m[7] + m[8]*m[3]*m[5];
      inv[15] =  m[0]*m[5]*m[10] - m[0]*m[6]*m[9]  - m[4]*m[1]*m[10] + m[4]*m[2]*m[9]  + m[8]*m[1]*m[6] - m[8]*m[2]*m[5];
  
      float invDet = 1.0f / det;
      __m128 vInvDet = (__m128){invDet, invDet, invDet, invDet};
  
      __builtin_ia32_storeups(out + 0,  __builtin_ia32_mulps(__builtin_ia32_loadups(inv + 0),  vInvDet));
      __builtin_ia32_storeups(out + 4,  __builtin_ia32_mulps(__builtin_ia32_loadups(inv + 4),  vInvDet));
      __builtin_ia32_storeups(out + 8,  __builtin_ia32_mulps(__builtin_ia32_loadups(inv + 8),  vInvDet));
      __builtin_ia32_storeups(out + 12, __builtin_ia32_mulps(__builtin_ia32_loadups(inv + 12), vInvDet));
      return 1;
  }


  sseinline void sse_add_array_ps(float* out, const float* a, const float* b, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeups(out + idx, __builtin_ia32_addps(__builtin_ia32_loadups(a + idx), __builtin_ia32_loadups(b + idx)));
      }
  }
  
  sseinline void sse_sub_array_ps(float* out, const float* a, const float* b, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeups(out + idx, __builtin_ia32_subps(__builtin_ia32_loadups(a + idx), __builtin_ia32_loadups(b + idx)));
      }
  }
  
  sseinline void sse_mul_array_ps(float* out, const float* a, const float* b, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeups(out + idx, __builtin_ia32_mulps(__builtin_ia32_loadups(a + idx), __builtin_ia32_loadups(b + idx)));
      }
  }
  
  sseinline void sse_scale_array_ps(float* out, const float* a, float scale, pbquad count)
  {
      __m128 vs = (__m128){scale, scale, scale, scale};
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeups(out + idx, __builtin_ia32_mulps(__builtin_ia32_loadups(a + idx), vs));
      }
  }
  
  // Transforms an array of 4D row-vectors by a 4x4 matrix (matrix rows stay in registers!)
  sseinline void sse_vec4_mat4_mul_array_ps(float* out, const float* v, const float* m, pbquad count)
  {
      __m128 r0 = __builtin_ia32_loadups(m + 0);
      __m128 r1 = __builtin_ia32_loadups(m + 4);
      __m128 r2 = __builtin_ia32_loadups(m + 8);
      __m128 r3 = __builtin_ia32_loadups(m + 12);
  
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __m128 vv = __builtin_ia32_loadups(v + idx);
          __m128 res = __builtin_ia32_mulps(__builtin_ia32_shufps(vv, vv, 0x00), r0);
          res = __builtin_ia32_addps(res, __builtin_ia32_mulps(__builtin_ia32_shufps(vv, vv, 0x55), r1));
          res = __builtin_ia32_addps(res, __builtin_ia32_mulps(__builtin_ia32_shufps(vv, vv, 0xAA), r2));
          res = __builtin_ia32_addps(res, __builtin_ia32_mulps(__builtin_ia32_shufps(vv, vv, 0xFF), r3));
          __builtin_ia32_storeups(out + idx, res);
      }
  }

  // SSE 32-Bit Float Quaternions
  
  sseinline void sse_quat_identity_ps(float* out)
  {
      __builtin_ia32_storeups(out, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
  }
  
  // 4D Quaternion Normalize (includes w!)
  sseinline void sse_quat_normalize_ps(float* out, const float* q)
  {
      __m128 vq = __builtin_ia32_loadups(q);
      __m128 mul = __builtin_ia32_mulps(vq, vq);
      __m128 shuf1 = __builtin_ia32_shufps(mul, mul, 0xB1); // [y, x, w, z]
      __m128 sum1  = __builtin_ia32_addps(mul, shuf1);
      __m128 shuf2 = __builtin_ia32_shufps(sum1, sum1, 0x4E); // [w+z, z+w, y+x, x+y]
      __m128 sum2  = __builtin_ia32_addps(sum1, shuf2);
      if (sum2[0] > 0.0f) {
          __m128 len = __builtin_ia32_sqrtps(sum2);
          __builtin_ia32_storeups(out, __builtin_ia32_divps(vq, len));
      } else {
          __builtin_ia32_storeups(out, (__m128){0.0f, 0.0f, 0.0f, 1.0f});
      }
  }    

  // Hamilton Product (q1 * q2) in pure SSE registers
  sseinline void sse_quat_mul_ps(float* out, const float* q1, const float* q2)
  {
      __m128 a = __builtin_ia32_loadups(q1);
      __m128 b = __builtin_ia32_loadups(q2);
  
      __m128 aw = __builtin_ia32_shufps(a, a, 0xFF); // [aw, aw, aw, aw]
      __m128 ax = __builtin_ia32_shufps(a, a, 0x00); // [ax, ax, ax, ax]
      __m128 ay = __builtin_ia32_shufps(a, a, 0x55); // [ay, ay, ay, ay]
      __m128 az = __builtin_ia32_shufps(a, a, 0xAA); // [az, az, az, az]
  
      __m128 b_wzyx = __builtin_ia32_shufps(b, b, 0x1B); // [bw, bz, by, bx]
      __m128 b_zwxy = __builtin_ia32_shufps(b, b, 0xB1); // [bz, bw, bx, by]
      __m128 b_yxwz = __builtin_ia32_shufps(b, b, 0x4E); // [by, bx, bw, bz]
  
      __m128 t0 = __builtin_ia32_mulps(aw, b);
      __m128 t1 = __builtin_ia32_mulps(__builtin_ia32_mulps(ax, b_wzyx), (__m128){ 1.0f, -1.0f,  1.0f, -1.0f});
      __m128 t2 = __builtin_ia32_mulps(__builtin_ia32_mulps(ay, b_zwxy), (__m128){ 1.0f,  1.0f, -1.0f, -1.0f});
      __m128 t3 = __builtin_ia32_mulps(__builtin_ia32_mulps(az, b_yxwz), (__m128){-1.0f,  1.0f,  1.0f, -1.0f});
  
      __m128 res = __builtin_ia32_addps(__builtin_ia32_addps(t0, t1), __builtin_ia32_addps(t2, t3));
      __builtin_ia32_storeups(out, res);
  }
  
  // Convert unit quaternion To 4x4 Row-Major rotation matrix
  sseinline void sse_quat_to_mat4_ps(float* out, const float* q)
  {
      float x = q[0], y = q[1], z = q[2], w = q[3];
      float x2 = x + x, y2 = y + y, z2 = z + z;
      float xx = x * x2, xy = x * y2, xz = x * z2;
      float yy = y * y2, yz = y * z2, zz = z * z2;
      float wx = w * x2, wy = w * y2, wz = w * z2;
  
      __builtin_ia32_storeups(out + 0,  (__m128){1.0f - (yy + zz), xy + wz,          xz - wy,          0.0f});
      __builtin_ia32_storeups(out + 4,  (__m128){xy - wz,          1.0f - (xx + zz), yz + wx,          0.0f});
      __builtin_ia32_storeups(out + 8,  (__m128){xz + wy,          yz - wx,          1.0f - (xx + yy), 0.0f});
      __builtin_ia32_storeups(out + 12, (__m128){0.0f,             0.0f,             0.0f,             1.0f});
  }


  // ======================================================================
  // Packed DOUBLE FLOAT 256 Bit AVX
  // ======================================================================


  // For AVX in PB we have to use a pragama command to set gcc options 
  // as long as PB do not have an compiler optimation switch for avx we can not
  // use always_inline because this will cause an error if th calling procedure is outside the pragma command

  // #define avxinline static inline __attribute__((always_inline))
  #define avxinline static inline
  
  #pragma GCC push_options
  #pragma GCC target("avx")
  
  typedef double __m256d __attribute__ ((__vector_size__ (32), __may_alias__, __aligned__(32)));
  typedef double __m256d_u __attribute__ ((__vector_size__ (32), __may_alias__, __aligned__ (1)));
  
  avxinline void avx_add_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_addpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_sub_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_subpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_mul_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_mulpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_div_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_divpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_and_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_andpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_or_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_orpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_xor_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_xorpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_sqrt_pd(double* out, const double* a)
  {
      __builtin_ia32_storeupd256(out, __builtin_ia32_sqrtpd256(__builtin_ia32_loadupd256(a)));
  }
  
  avxinline void avx_min_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_minpd256(ymm_a, ymm_b));
  }
  
  avxinline void avx_max_pd(double* out, const double* a, const double* b)
  {
      __m256d ymm_a = __builtin_ia32_loadupd256(a);
      __m256d ymm_b = __builtin_ia32_loadupd256(b);
      __builtin_ia32_storeupd256(out, __builtin_ia32_maxpd256(ymm_a, ymm_b));
  }
  
  avxinline double avx_dot3_pd(const double* a, const double* b)
  {
      __m256d va = __builtin_ia32_loadupd256(a);
      __m256d vb = __builtin_ia32_loadupd256(b);
      __m256d mul = __builtin_ia32_mulpd256(va, vb);
      // Horizontale Addition für x + y + z (w wird ignoriert)
      return mul[0] + mul[1] + mul[2];
  }
  
  avxinline double avx_length3_pd(const double* a)
  {
      __m256d va = __builtin_ia32_loadupd256(a);
      __m256d mul = __builtin_ia32_mulpd256(va, va);
      double sum = mul[0] + mul[1] + mul[2];
      __m256d vsum = (__m256d){sum, 0.0, 0.0, 0.0};
      return __builtin_ia32_sqrtpd256(vsum)[0];
  }
  
  avxinline void avx_normalize3_pd(double* out, const double* a)
  {
      __m256d va = __builtin_ia32_loadupd256(a);
      __m256d mul = __builtin_ia32_mulpd256(va, va);
      double sum = mul[0] + mul[1] + mul[2];
      if (sum > 0.0) {
          __m256d vsum = (__m256d){sum, sum, sum, sum};
          __m256d vlen = __builtin_ia32_sqrtpd256(vsum);
          __builtin_ia32_storeupd256(out, __builtin_ia32_divpd256(va, vlen));
      } else {
          __builtin_ia32_storeupd256(out, (__m256d){0.0, 0.0, 0.0, 0.0});
      }
  }
  
  avxinline void avx_cross3_pd(double* out, const double* a, const double* b)
  {
      __m256d va = __builtin_ia32_loadupd256(a);
      __m256d vb = __builtin_ia32_loadupd256(b);
      // Cross-Lane Shuffle in AVX über Vektor-Indizierung (GCC erzeugt direkt vpermpd/vshufpd)
      __m256d a_yzx = (__m256d){va[1], va[2], va[0], 0.0};
      __m256d b_zxy = (__m256d){vb[2], vb[0], vb[1], 0.0};
      __m256d a_zxy = (__m256d){va[2], va[0], va[1], 0.0};
      __m256d b_yzx = (__m256d){vb[1], vb[2], vb[0], 0.0};
      __builtin_ia32_storeupd256(out, __builtin_ia32_subpd256(__builtin_ia32_mulpd256(a_yzx, b_zxy), __builtin_ia32_mulpd256(a_zxy, b_yzx)));
  }
  
  avxinline void avx_lerp_pd(double* out, const double* a, const double* b, double t)
  {
      __m256d va = __builtin_ia32_loadupd256(a);
      __m256d vb = __builtin_ia32_loadupd256(b);
      __m256d vt = (__m256d){t, t, t, t};
      __m256d diff = __builtin_ia32_subpd256(vb, va);
      __builtin_ia32_storeupd256(out, __builtin_ia32_addpd256(va, __builtin_ia32_mulpd256(diff, vt)));
  }

  avxinline void avx_mat4_identity_pd(double* out)
  {
      __builtin_ia32_storeupd256(out + 0,  (__m256d){1.0, 0.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){0.0, 1.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){0.0, 0.0, 1.0, 0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){0.0, 0.0, 0.0, 1.0});
  }
  
  avxinline void avx_mat4_transpose_pd(double* out, const double* m)
  {
      __m256d r0 = __builtin_ia32_loadupd256(m + 0);
      __m256d r1 = __builtin_ia32_loadupd256(m + 4);
      __m256d r2 = __builtin_ia32_loadupd256(m + 8);
      __m256d r3 = __builtin_ia32_loadupd256(m + 12);
  
      __builtin_ia32_storeupd256(out + 0,  (__m256d){r0[0], r1[0], r2[0], r3[0]});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){r0[1], r1[1], r2[1], r3[1]});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){r0[2], r1[2], r2[2], r3[2]});
      __builtin_ia32_storeupd256(out + 12, (__m256d){r0[3], r1[3], r2[3], r3[3]});
  }
  
  // Vector * Matrix (Row-Vector v[1x4] * Matrix m[4x4])
  avxinline void avx_vec4_mat4_mul_pd(double* out, const double* v, const double* m)
  {
      __m256d vv = __builtin_ia32_loadupd256(v);
      __m256d r0 = __builtin_ia32_loadupd256(m + 0);
      __m256d r1 = __builtin_ia32_loadupd256(m + 4);
      __m256d r2 = __builtin_ia32_loadupd256(m + 8);
      __m256d r3 = __builtin_ia32_loadupd256(m + 12);
  
      __m256d vx = (__m256d){vv[0], vv[0], vv[0], vv[0]};
      __m256d vy = (__m256d){vv[1], vv[1], vv[1], vv[1]};
      __m256d vz = (__m256d){vv[2], vv[2], vv[2], vv[2]};
      __m256d vw = (__m256d){vv[3], vv[3], vv[3], vv[3]};
  
      __m256d res = __builtin_ia32_mulpd256(vx, r0);
      res = __builtin_ia32_addpd256(res, __builtin_ia32_mulpd256(vy, r1));
      res = __builtin_ia32_addpd256(res, __builtin_ia32_mulpd256(vz, r2));
      res = __builtin_ia32_addpd256(res, __builtin_ia32_mulpd256(vw, r3));
  
      __builtin_ia32_storeupd256(out, res);
  }
  
  // Matrix * Matrix (4x4 * 4x4)
  avxinline void avx_mat4_mul_pd(double* out, const double* a, const double* b)
  {
      __m256d b0 = __builtin_ia32_loadupd256(b + 0);
      __m256d b1 = __builtin_ia32_loadupd256(b + 4);
      __m256d b2 = __builtin_ia32_loadupd256(b + 8);
      __m256d b3 = __builtin_ia32_loadupd256(b + 12);
  
      __m256d r0 = __builtin_ia32_loadupd256(a + 0);
      __m256d r1 = __builtin_ia32_loadupd256(a + 4);
      __m256d r2 = __builtin_ia32_loadupd256(a + 8);
      __m256d r3 = __builtin_ia32_loadupd256(a + 12);
  
      __m256d o0 = __builtin_ia32_addpd256(
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r0[0],r0[0],r0[0],r0[0]}, b0), __builtin_ia32_mulpd256((__m256d){r0[1],r0[1],r0[1],r0[1]}, b1)),
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r0[2],r0[2],r0[2],r0[2]}, b2), __builtin_ia32_mulpd256((__m256d){r0[3],r0[3],r0[3],r0[3]}, b3)));
  
      __m256d o1 = __builtin_ia32_addpd256(
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r1[0],r1[0],r1[0],r1[0]}, b0), __builtin_ia32_mulpd256((__m256d){r1[1],r1[1],r1[1],r1[1]}, b1)),
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r1[2],r1[2],r1[2],r1[2]}, b2), __builtin_ia32_mulpd256((__m256d){r1[3],r1[3],r1[3],r1[3]}, b3)));
  
      __m256d o2 = __builtin_ia32_addpd256(
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r2[0],r2[0],r2[0],r2[0]}, b0), __builtin_ia32_mulpd256((__m256d){r2[1],r2[1],r2[1],r2[1]}, b1)),
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r2[2],r2[2],r2[2],r2[2]}, b2), __builtin_ia32_mulpd256((__m256d){r2[3],r2[3],r2[3],r2[3]}, b3)));
  
      __m256d o3 = __builtin_ia32_addpd256(
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r3[0],r3[0],r3[0],r3[0]}, b0), __builtin_ia32_mulpd256((__m256d){r3[1],r3[1],r3[1],r3[1]}, b1)),
          __builtin_ia32_addpd256(__builtin_ia32_mulpd256((__m256d){r3[2],r3[2],r3[2],r3[2]}, b2), __builtin_ia32_mulpd256((__m256d){r3[3],r3[3],r3[3],r3[3]}, b3)));
  
      __builtin_ia32_storeupd256(out + 0,  o0);
      __builtin_ia32_storeupd256(out + 4,  o1);
      __builtin_ia32_storeupd256(out + 8,  o2);
      __builtin_ia32_storeupd256(out + 12, o3);
  }

  avxinline void avx_mat4_translation_pd(double* out, double x, double y, double z)
  {
      __builtin_ia32_storeupd256(out + 0,  (__m256d){1.0, 0.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){0.0, 1.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){0.0, 0.0, 1.0, 0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){x,   y,   z,   1.0});
  }
  
  avxinline void avx_mat4_scale_pd(double* out, double sx, double sy, double sz)
  {
      __builtin_ia32_storeupd256(out + 0,  (__m256d){sx,  0.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){0.0, sy,  0.0, 0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){0.0, 0.0, sz,  0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){0.0, 0.0, 0.0, 1.0});
  }
  
  avxinline void avx_mat4_rot_x_pd(double* out, double s, double c)
  {
      __builtin_ia32_storeupd256(out + 0,  (__m256d){1.0, 0.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){0.0, c,   s,   0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){0.0, -s,  c,   0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){0.0, 0.0, 0.0, 1.0});
  }
  
  avxinline void avx_mat4_rot_y_pd(double* out, double s, double c)
  {
      __builtin_ia32_storeupd256(out + 0,  (__m256d){c,   0.0, -s,  0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){0.0, 1.0, 0.0, 0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){s,   0.0, c,   0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){0.0, 0.0, 0.0, 1.0});
  }
  
  avxinline void avx_mat4_rot_z_pd(double* out, double s, double c)
  {
      __builtin_ia32_storeupd256(out + 0,  (__m256d){c,   s,   0.0, 0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){-s,  c,   0.0, 0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){0.0, 0.0, 1.0, 0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){0.0, 0.0, 0.0, 1.0});
  }
  
  // Vollständige 4x4 Matrix-Invertierung (Cramer-Kofaktor + AVX-Skalierung)
  avxinline int avx_mat4_inverse_pd(double* out, const double* m)
  {
      double inv[16];
      inv[0]  =  m[5]*m[10]*m[15] - m[5]*m[11]*m[14] - m[9]*m[6]*m[15] + m[9]*m[7]*m[14] + m[13]*m[6]*m[11] - m[13]*m[7]*m[10];
      inv[4]  = -m[4]*m[10]*m[15] + m[4]*m[11]*m[14] + m[8]*m[6]*m[15] - m[8]*m[7]*m[14] - m[12]*m[6]*m[11] + m[12]*m[7]*m[10];
      inv[8]  =  m[4]*m[9]*m[15]  - m[4]*m[11]*m[13] - m[8]*m[5]*m[15] + m[8]*m[7]*m[13] + m[12]*m[5]*m[11] - m[12]*m[7]*m[9];
      inv[12] = -m[4]*m[9]*m[14]  + m[4]*m[10]*m[13] + m[8]*m[5]*m[14] - m[8]*m[6]*m[13] - m[12]*m[5]*m[10] + m[12]*m[6]*m[9];
  
      double det = m[0]*inv[0] + m[1]*inv[4] + m[2]*inv[8] + m[3]*inv[12];
      if (det > -1e-14 && det < 1e-14) return 0;
  
      inv[1]  = -m[1]*m[10]*m[15] + m[1]*m[11]*m[14] + m[9]*m[2]*m[15] - m[9]*m[3]*m[14] - m[13]*m[2]*m[11] + m[13]*m[3]*m[10];
      inv[5]  =  m[0]*m[10]*m[15] - m[0]*m[11]*m[14] - m[8]*m[2]*m[15] + m[8]*m[3]*m[14] + m[12]*m[2]*m[11] - m[12]*m[3]*m[10];
      inv[9]  = -m[0]*m[9]*m[15]  + m[0]*m[11]*m[13] + m[8]*m[1]*m[15] - m[8]*m[3]*m[13] - m[12]*m[1]*m[11] + m[12]*m[3]*m[9];
      inv[13] =  m[0]*m[9]*m[14]  - m[0]*m[10]*m[13] - m[8]*m[1]*m[14] + m[8]*m[2]*m[13] + m[12]*m[1]*m[10] - m[12]*m[2]*m[9];
  
      inv[2]  =  m[1]*m[6]*m[15] - m[1]*m[7]*m[14] - m[5]*m[2]*m[15] + m[5]*m[3]*m[14] + m[13]*m[2]*m[7] - m[13]*m[3]*m[6];
      inv[6]  = -m[0]*m[6]*m[15] + m[0]*m[7]*m[14] + m[4]*m[2]*m[15] - m[4]*m[3]*m[14] - m[12]*m[2]*m[7] + m[12]*m[3]*m[6];
      inv[10] =  m[0]*m[5]*m[15] - m[0]*m[7]*m[13] - m[4]*m[1]*m[15] + m[4]*m[3]*m[13] + m[12]*m[1]*m[7] - m[12]*m[3]*m[5];
      inv[14] = -m[0]*m[5]*m[14] + m[0]*m[6]*m[13] + m[4]*m[1]*m[14] - m[4]*m[2]*m[13] - m[12]*m[1]*m[6] + m[12]*m[2]*m[5];
  
      inv[3]  = -m[1]*m[6]*m[11] + m[1]*m[7]*m[10] + m[5]*m[2]*m[11] - m[5]*m[3]*m[10] - m[9]*m[2]*m[7] + m[9]*m[3]*m[6];
      inv[7]  =  m[0]*m[6]*m[11] - m[0]*m[7]*m[10] - m[4]*m[2]*m[11] + m[4]*m[3]*m[10] + m[8]*m[2]*m[7] - m[8]*m[3]*m[6];
      inv[11] = -m[0]*m[5]*m[11] + m[0]*m[7]*m[9]  + m[4]*m[1]*m[11] - m[4]*m[3]*m[9]  - m[8]*m[1]*m[7] + m[8]*m[3]*m[5];
      inv[15] =  m[0]*m[5]*m[10] - m[0]*m[6]*m[9]  - m[4]*m[1]*m[10] + m[4]*m[2]*m[9]  + m[8]*m[1]*m[6] - m[8]*m[2]*m[5];
  
      double invDet = 1.0 / det;
      __m256d vInvDet = (__m256d){invDet, invDet, invDet, invDet};
  
      __builtin_ia32_storeupd256(out + 0,  __builtin_ia32_mulpd256(__builtin_ia32_loadupd256(inv + 0),  vInvDet));
      __builtin_ia32_storeupd256(out + 4,  __builtin_ia32_mulpd256(__builtin_ia32_loadupd256(inv + 4),  vInvDet));
      __builtin_ia32_storeupd256(out + 8,  __builtin_ia32_mulpd256(__builtin_ia32_loadupd256(inv + 8),  vInvDet));
      __builtin_ia32_storeupd256(out + 12, __builtin_ia32_mulpd256(__builtin_ia32_loadupd256(inv + 12), vInvDet));
      return 1;
  }
  
  avxinline void avx_add_array_pd(double* out, const double* a, const double* b, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeupd256(out + idx, __builtin_ia32_addpd256(__builtin_ia32_loadupd256(a + idx), __builtin_ia32_loadupd256(b + idx)));
      }
  }
  
  avxinline void avx_sub_array_pd(double* out, const double* a, const double* b, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeupd256(out + idx, __builtin_ia32_subpd256(__builtin_ia32_loadupd256(a + idx), __builtin_ia32_loadupd256(b + idx)));
      }
  }
  
  avxinline void avx_mul_array_pd(double* out, const double* a, const double* b, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeupd256(out + idx, __builtin_ia32_mulpd256(__builtin_ia32_loadupd256(a + idx), __builtin_ia32_loadupd256(b + idx)));
      }
  }
  
  avxinline void avx_scale_array_pd(double* out, const double* a, double scale, pbquad count)
  {
      __m256d vs = (__m256d){scale, scale, scale, scale};
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __builtin_ia32_storeupd256(out + idx, __builtin_ia32_mulpd256(__builtin_ia32_loadupd256(a + idx), vs));
      }
  }
  
  // Transforms an array of 4D row-vectors by a 4x4 matrix (matrix rows stay in ymm registers!)
  avxinline void avx_vec4_mat4_mul_array_pd(double* out, const double* v, const double* m, pbquad count)
  {
      __m256d r0 = __builtin_ia32_loadupd256(m + 0);
      __m256d r1 = __builtin_ia32_loadupd256(m + 4);
      __m256d r2 = __builtin_ia32_loadupd256(m + 8);
      __m256d r3 = __builtin_ia32_loadupd256(m + 12);
  
      for (pbquad i = 0; i < count; i++) {
          pbquad idx = i * 4;
          __m256d vv = __builtin_ia32_loadupd256(v + idx);
          __m256d res = __builtin_ia32_mulpd256((__m256d){vv[0], vv[0], vv[0], vv[0]}, r0);
          res = __builtin_ia32_addpd256(res, __builtin_ia32_mulpd256((__m256d){vv[1], vv[1], vv[1], vv[1]}, r1));
          res = __builtin_ia32_addpd256(res, __builtin_ia32_mulpd256((__m256d){vv[2], vv[2], vv[2], vv[2]}, r2));
          res = __builtin_ia32_addpd256(res, __builtin_ia32_mulpd256((__m256d){vv[3], vv[3], vv[3], vv[3]}, r3));
          __builtin_ia32_storeupd256(out + idx, res);
      }
  }

  // 256-Bit AVX Double Quaternions, must be inside #pragma GCC target("avx"))
  
  avxinline void avx_quat_identity_pd(double* out)
  {
      __builtin_ia32_storeupd256(out, (__m256d){0.0, 0.0, 0.0, 1.0});
  }
  
  // 4D Quaternion Normalize (includes w!)
  avxinline void avx_quat_normalize_pd(double* out, const double* q)
  {
      __m256d vq = __builtin_ia32_loadupd256(q);
      __m256d mul = __builtin_ia32_mulpd256(vq, vq);
      double sum = mul[0] + mul[1] + mul[2] + mul[3];
      if (sum > 0.0) {
          __m256d vsum = (__m256d){sum, sum, sum, sum};
          __m256d vlen = __builtin_ia32_sqrtpd256(vsum);
          __builtin_ia32_storeupd256(out, __builtin_ia32_divpd256(vq, vlen));
      } else {
          __builtin_ia32_storeupd256(out, (__m256d){0.0, 0.0, 0.0, 1.0});
      }
  }
  
  // Hamilton Product (q1 * q2) in pure AVX registers
  avxinline void avx_quat_mul_pd(double* out, const double* q1, const double* q2)
  {
      __m256d a = __builtin_ia32_loadupd256(q1);
      __m256d b = __builtin_ia32_loadupd256(q2);
  
      __m256d aw = (__m256d){a[3], a[3], a[3], a[3]};
      __m256d ax = (__m256d){a[0], a[0], a[0], a[0]};
      __m256d ay = (__m256d){a[1], a[1], a[1], a[1]};
      __m256d az = (__m256d){a[2], a[2], a[2], a[2]};
  
      __m256d b_wzyx = (__m256d){b[3], b[2], b[1], b[0]};
      __m256d b_zwxy = (__m256d){b[2], b[3], b[0], b[1]};
      __m256d b_yxwz = (__m256d){b[1], b[0], b[3], b[2]};
  
      __m256d t0 = __builtin_ia32_mulpd256(aw, b);
      __m256d t1 = __builtin_ia32_mulpd256(__builtin_ia32_mulpd256(ax, b_wzyx), (__m256d){ 1.0, -1.0,  1.0, -1.0});
      __m256d t2 = __builtin_ia32_mulpd256(__builtin_ia32_mulpd256(ay, b_zwxy), (__m256d){ 1.0,  1.0, -1.0, -1.0});
      __m256d t3 = __builtin_ia32_mulpd256(__builtin_ia32_mulpd256(az, b_yxwz), (__m256d){-1.0,  1.0,  1.0, -1.0});
  
      __m256d res = __builtin_ia32_addpd256(__builtin_ia32_addpd256(t0, t1), __builtin_ia32_addpd256(t2, t3));
      __builtin_ia32_storeupd256(out, res);
  }
  
  // Convert unit quaternion to 4x4 Row-Major rotation matrix
  avxinline void avx_quat_to_mat4_pd(double* out, const double* q)
  {
      double x = q[0], y = q[1], z = q[2], w = q[3];
      double x2 = x + x, y2 = y + y, z2 = z + z;
      double xx = x * x2, xy = x * y2, xz = x * z2;
      double yy = y * y2, yz = y * z2, zz = z * z2;
      double wx = w * x2, wy = w * y2, wz = w * z2;
  
      __builtin_ia32_storeupd256(out + 0,  (__m256d){1.0 - (yy + zz), xy + wz,          xz - wy,          0.0});
      __builtin_ia32_storeupd256(out + 4,  (__m256d){xy - wz,          1.0 - (xx + zz), yz + wx,          0.0});
      __builtin_ia32_storeupd256(out + 8,  (__m256d){xz + wy,          yz - wx,          1.0 - (xx + yy), 0.0});
      __builtin_ia32_storeupd256(out + 12, (__m256d){0.0,             0.0,             0.0,             1.0});
  }

  #pragma GCC pop_options

EndHeaderSection

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 9
; Folding = -
; EnableXP
; DPIAware