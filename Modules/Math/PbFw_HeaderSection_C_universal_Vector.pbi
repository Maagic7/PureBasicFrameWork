; C-Header Section for universal Vector functions
; for Module VECf and VECd

; XIncludeFile "PbFw_C_universal_Vector.pbi"

HeaderSection
  #define pbinline static inline __attribute__((always_inline))

  typedef long long pbquad;
  typedef long long pbint;

  // Portable 128-bit vector extensions (4x 32-bit float & 4x 32-bit int for bitwise ops)
  typedef float v4sf __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__(4)));
  typedef int   v4si __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__(4)));

  // Portable 256-bit vector extensions (4x 64-bit double & 4x 64-bit integer for bitwise ops)
  // Unaligned (__aligned__(1)) so unaligned PB structures never cause segfaults
  typedef double    v4df __attribute__ ((__vector_size__ (32), __may_alias__, __aligned__(4)));
  typedef long long v4di __attribute__ ((__vector_size__ (32), __may_alias__, __aligned__(4)));

  // ======================================================================
  // Packed SINGLE FLOAT 128 Bit SSE
  // ======================================================================

  pbinline void sse_add_ps(float* out, const float* a, const float* b)
  {
      *(v4sf*)out = *(const v4sf*)a + *(const v4sf*)b;
  }

  pbinline void sse_sub_ps(float* out, const float* a, const float* b)
  {
      *(v4sf*)out = *(const v4sf*)a - *(const v4sf*)b;
  }

  pbinline void sse_mul_ps(float* out, const float* a, const float* b)
  {
      *(v4sf*)out = *(const v4sf*)a * *(const v4sf*)b;
  }

  pbinline void sse_div_ps(float* out, const float* a, const float* b)
  {
      *(v4sf*)out = *(const v4sf*)a / *(const v4sf*)b;
  }

  pbinline void sse_and_ps(float* out, const float* a, const float* b)
  {
      *(v4si*)out = *(const v4si*)a & *(const v4si*)b;
  }

  pbinline void sse_or_ps(float* out, const float* a, const float* b)
  {
      *(v4si*)out = *(const v4si*)a | *(const v4si*)b;
  }

  pbinline void sse_xor_ps(float* out, const float* a, const float* b)
  {
      *(v4si*)out = *(const v4si*)a ^ *(const v4si*)b;
  }

  pbinline void sse_sqrt_ps(float* out, const float* a)
  {
      const v4sf va = *(const v4sf*)a;
      *(v4sf*)out = (v4sf){ __builtin_sqrtf(va[0]), __builtin_sqrtf(va[1]), __builtin_sqrtf(va[2]), __builtin_sqrtf(va[3]) };
  }

  pbinline void sse_rcp_ps(float* out, const float* a)
  {
      *(v4sf*)out = (v4sf){1.0f, 1.0f, 1.0f, 1.0f} / *(const v4sf*)a;
  }

  pbinline void sse_rsqrt_ps(float* out, const float* a)
  {
      const v4sf va = *(const v4sf*)a;
      *(v4sf*)out = (v4sf){ 1.0f / __builtin_sqrtf(va[0]), 1.0f / __builtin_sqrtf(va[1]), 1.0f / __builtin_sqrtf(va[2]), 1.0f / __builtin_sqrtf(va[3]) };
  }

  pbinline void sse_min_ps(float* out, const float* a, const float* b)
  {
      const v4sf va = *(const v4sf*)a;
      const v4sf vb = *(const v4sf*)b;
      *(v4sf*)out = (v4sf){ vb[0] > va[0] ? va[0] : vb[0],
                            vb[1] > va[1] ? va[1] : vb[1],
                            vb[2] > va[2] ? va[2] : vb[2],
                            vb[3] > va[3] ? va[3] : vb[3] };
  }

  pbinline void sse_max_ps(float* out, const float* a, const float* b)
  {
      const v4sf va = *(const v4sf*)a;
      const v4sf vb = *(const v4sf*)b;
      *(v4sf*)out = (v4sf){ va[0] > vb[0] ? va[0] : vb[0],
                            va[1] > vb[1] ? va[1] : vb[1],
                            va[2] > vb[2] ? va[2] : vb[2],
                            va[3] > vb[3] ? va[3] : vb[3] };
  }

  pbinline float sse_dot3_ps(const float* a, const float* b)
  {
      v4sf mul = *(const v4sf*)a * *(const v4sf*)b;
      return mul[0] + mul[1] + mul[2];
  }

  pbinline float sse_length3_ps(const float* a)
  {
      const v4sf va = *(const v4sf*)a;
      v4sf mul = va * va;
      return __builtin_sqrtf(mul[0] + mul[1] + mul[2]);
  }

  pbinline void sse_normalize3_ps(float* out, const float* a)
  {
      const v4sf va = *(const v4sf*)a;
      v4sf mul = va * va;
      float sum = mul[0] + mul[1] + mul[2];
      if (sum > 0.0f) {
          float invLen = 1.0f / __builtin_sqrtf(sum);
          *(v4sf*)out = va * invLen;
      } else {
          *(v4sf*)out = (v4sf){0.0f, 0.0f, 0.0f, 0.0f};
      }
  }

  pbinline void sse_cross3_ps(float* out, const float* a, const float* b)
  {
      const v4sf va = *(const v4sf*)a;
      const v4sf vb = *(const v4sf*)b;
      v4sf a_yzx = (v4sf){va[1], va[2], va[0], 0.0f};
      v4sf b_zxy = (v4sf){vb[2], vb[0], vb[1], 0.0f};
      v4sf a_zxy = (v4sf){va[2], va[0], va[1], 0.0f};
      v4sf b_yzx = (v4sf){vb[1], vb[2], vb[0], 0.0f};
      *(v4sf*)out = (a_yzx * b_zxy) - (a_zxy * b_yzx);
  }

  pbinline void sse_lerp_ps(float* out, const float* a, const float* b, float t)
  {
      const v4sf va = *(const v4sf*)a;
      const v4sf vb = *(const v4sf*)b;
      *(v4sf*)out = va + ((vb - va) * t);
  }

  pbinline void sse_mat4_identity_ps(float* out)
  {
      *(v4sf*)(out + 0)  = (v4sf){1.0f, 0.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 4)  = (v4sf){0.0f, 1.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 8)  = (v4sf){0.0f, 0.0f, 1.0f, 0.0f};
      *(v4sf*)(out + 12) = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
  }

  pbinline void sse_mat4_transpose_ps(float* out, const float* m)
  {
      const v4sf r0 = *(const v4sf*)(m + 0);
      const v4sf r1 = *(const v4sf*)(m + 4);
      const v4sf r2 = *(const v4sf*)(m + 8);
      const v4sf r3 = *(const v4sf*)(m + 12);

      *(v4sf*)(out + 0)  = (v4sf){r0[0], r1[0], r2[0], r3[0]};
      *(v4sf*)(out + 4)  = (v4sf){r0[1], r1[1], r2[1], r3[1]};
      *(v4sf*)(out + 8)  = (v4sf){r0[2], r1[2], r2[2], r3[2]};
      *(v4sf*)(out + 12) = (v4sf){r0[3], r1[3], r2[3], r3[3]};
  }

  pbinline void sse_vec4_mat4_mul_ps(float* out, const float* v, const float* m)
  {
      const v4sf vv = *(const v4sf*)v;
      const v4sf r0 = *(const v4sf*)(m + 0);
      const v4sf r1 = *(const v4sf*)(m + 4);
      const v4sf r2 = *(const v4sf*)(m + 8);
      const v4sf r3 = *(const v4sf*)(m + 12);

      *(v4sf*)out = (vv[0] * r0) + (vv[1] * r1) + (vv[2] * r2) + (vv[3] * r3);
  }

  pbinline void sse_mat4_mul_ps(float* out, const float* a, const float* b)
  {
      const v4sf b0 = *(const v4sf*)(b + 0);
      const v4sf b1 = *(const v4sf*)(b + 4);
      const v4sf b2 = *(const v4sf*)(b + 8);
      const v4sf b3 = *(const v4sf*)(b + 12);

      const v4sf r0 = *(const v4sf*)(a + 0);
      const v4sf r1 = *(const v4sf*)(a + 4);
      const v4sf r2 = *(const v4sf*)(a + 8);
      const v4sf r3 = *(const v4sf*)(a + 12);

      v4sf o0 = (r0[0] * b0) + (r0[1] * b1) + (r0[2] * b2) + (r0[3] * b3);
      v4sf o1 = (r1[0] * b0) + (r1[1] * b1) + (r1[2] * b2) + (r1[3] * b3);
      v4sf o2 = (r2[0] * b0) + (r2[1] * b1) + (r2[2] * b2) + (r2[3] * b3);
      v4sf o3 = (r3[0] * b0) + (r3[1] * b1) + (r3[2] * b2) + (r3[3] * b3);

      *(v4sf*)(out + 0)  = o0;
      *(v4sf*)(out + 4)  = o1;
      *(v4sf*)(out + 8)  = o2;
      *(v4sf*)(out + 12) = o3;
  }

  pbinline void sse_mat4_translation_ps(float* out, float x, float y, float z)
  {
      *(v4sf*)(out + 0)  = (v4sf){1.0f, 0.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 4)  = (v4sf){0.0f, 1.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 8)  = (v4sf){0.0f, 0.0f, 1.0f, 0.0f};
      *(v4sf*)(out + 12) = (v4sf){x,    y,    z,    1.0f};
  }

  pbinline void sse_mat4_scale_ps(float* out, float sx, float sy, float sz)
  {
      *(v4sf*)(out + 0)  = (v4sf){sx,   0.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 4)  = (v4sf){0.0f, sy,   0.0f, 0.0f};
      *(v4sf*)(out + 8)  = (v4sf){0.0f, 0.0f, sz,   0.0f};
      *(v4sf*)(out + 12) = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
  }

  pbinline void sse_mat4_rot_x_ps(float* out, float s, float c)
  {
      *(v4sf*)(out + 0)  = (v4sf){1.0f, 0.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 4)  = (v4sf){0.0f, c,    s,    0.0f};
      *(v4sf*)(out + 8)  = (v4sf){0.0f, -s,   c,    0.0f};
      *(v4sf*)(out + 12) = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
  }

  pbinline void sse_mat4_rot_y_ps(float* out, float s, float c)
  {
      *(v4sf*)(out + 0)  = (v4sf){c,    0.0f, -s,   0.0f};
      *(v4sf*)(out + 4)  = (v4sf){0.0f, 1.0f, 0.0f, 0.0f};
      *(v4sf*)(out + 8)  = (v4sf){s,    0.0f, c,    0.0f};
      *(v4sf*)(out + 12) = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
  }

  pbinline void sse_mat4_rot_z_ps(float* out, float s, float c)
  {
      *(v4sf*)(out + 0)  = (v4sf){c,    s,    0.0f, 0.0f};
      *(v4sf*)(out + 4)  = (v4sf){-s,   c,    0.0f, 0.0f};
      *(v4sf*)(out + 8)  = (v4sf){0.0f, 0.0f, 1.0f, 0.0f};
      *(v4sf*)(out + 12) = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
  }
  
  pbinline int sse_mat4_inverse_ps(float* out, const float* m)
  {
      float inv[16];
      inv[0]  =  m[5]*m[10]*m[15] - m[5]*m[11]*m[14] - m[9]*m[6]*m[15] + m[9]*m[7]*m[14] + m[13]*m[6]*m[11] - m[13]*m[7]*m[10];
      inv[4]  = -m[4]*m[10]*m[15] + m[4]*m[11]*m[14] + m[8]*m[6]*m[15] - m[8]*m[7]*m[14] - m[12]*m[6]*m[11] + m[12]*m[7]*m[10];
      inv[8]  =  m[4]*m[9]*m[15]  - m[4]*m[11]*m[13] - m[8]*m[5]*m[15] + m[8]*m[7]*m[13] + m[12]*m[5]*m[11] - m[12]*m[7]*m[9];
      inv[12] = -m[4]*m[9]*m[14]  + m[4]*m[10]*m[13] + m[8]*m[5]*m[14] - m[8]*m[6]*m[13] - m[12]*m[5]*m[10] + m[12]*m[6]*m[9];

      float det = m[0]*inv[0] + m[1]*inv[4] + m[2]*inv[8] + m[3]*inv[12];
      if (__builtin_fabsf(det) <= 1e-7f) return 0;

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
      *(v4sf*)(out + 0)  = *(const v4sf*)(inv + 0)  * invDet;
      *(v4sf*)(out + 4)  = *(const v4sf*)(inv + 4)  * invDet;
      *(v4sf*)(out + 8)  = *(const v4sf*)(inv + 8)  * invDet;
      *(v4sf*)(out + 12) = *(const v4sf*)(inv + 12) * invDet;
      return 1;
  }

  pbinline void sse_add_array_ps(float* out, const float* a, const float* b, pbquad count)
  {
      v4sf* dst = (v4sf*)out;
      const v4sf* va = (const v4sf*)a;
      const v4sf* vb = (const v4sf*)b;
      for (pbquad i = 0; count - i > 0; i++) dst[i] = va[i] + vb[i];
  }

  pbinline void sse_sub_array_ps(float* out, const float* a, const float* b, pbquad count)
  {
      v4sf* dst = (v4sf*)out;
      const v4sf* va = (const v4sf*)a;
      const v4sf* vb = (const v4sf*)b;
      for (pbquad i = 0; count - i > 0; i++) dst[i] = va[i] - vb[i];
  }

  pbinline void sse_mul_array_ps(float* out, const float* a, const float* b, pbquad count)
  {
      v4sf* dst = (v4sf*)out;
      const v4sf* va = (const v4sf*)a;
      const v4sf* vb = (const v4sf*)b;
      for (pbquad i = 0; count - i > 0; i++) dst[i] = va[i] * vb[i];
  }

  pbinline void sse_scale_array_ps(float* out, const float* a, float scale, pbquad count)
  {
      v4sf* dst = (v4sf*)out;
      const v4sf* va = (const v4sf*)a;
      for (pbquad i = 0; count - i > 0; i++) dst[i] = va[i] * scale;
  }

  pbinline void sse_vec4_mat4_mul_array_ps(float* out, const float* v, const float* m, pbquad count)
  {
      const v4sf r0 = *(const v4sf*)(m + 0);
      const v4sf r1 = *(const v4sf*)(m + 4);
      const v4sf r2 = *(const v4sf*)(m + 8);
      const v4sf r3 = *(const v4sf*)(m + 12);
      v4sf* dst = (v4sf*)out;
      const v4sf* src = (const v4sf*)v;

      for (pbquad i = 0; count - i > 0; i++) {
          const v4sf vv = src[i];
          dst[i] = (vv[0] * r0) + (vv[1] * r1) + (vv[2] * r2) + (vv[3] * r3);
      }
  }

  pbinline void sse_quat_identity_ps(float* out)
  {
      *(v4sf*)out = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
  }

  pbinline void sse_quat_normalize_ps(float* out, const float* q)
  {
      const v4sf vq = *(const v4sf*)q;
      v4sf mul = vq * vq;
      float sum = mul[0] + mul[1] + mul[2] + mul[3];
      if (sum > 0.0f) {
          float invLen = 1.0f / __builtin_sqrtf(sum);
          *(v4sf*)out = vq * invLen;
      } else {
          *(v4sf*)out = (v4sf){0.0f, 0.0f, 0.0f, 1.0f};
      }
  }

  pbinline void sse_quat_mul_ps(float* out, const float* q1, const float* q2)
  {
      const v4sf a = *(const v4sf*)q1;
      const v4sf b = *(const v4sf*)q2;

      v4sf b_wzyx = (v4sf){b[3], b[2], b[1], b[0]};
      v4sf b_zwxy = (v4sf){b[2], b[3], b[0], b[1]};
      v4sf b_yxwz = (v4sf){b[1], b[0], b[3], b[2]};

      v4sf t0 = a[3] * b;
      v4sf t1 = (a[0] * b_wzyx) * (v4sf){ 1.0f, -1.0f,  1.0f, -1.0f};
      v4sf t2 = (a[1] * b_zwxy) * (v4sf){ 1.0f,  1.0f, -1.0f, -1.0f};
      v4sf t3 = (a[2] * b_yxwz) * (v4sf){-1.0f,  1.0f,  1.0f, -1.0f};

      *(v4sf*)out = t0 + t1 + t2 + t3;
  }

  pbinline void sse_quat_to_mat4_ps(float* out, const float* q)
  {
      float x = q[0], y = q[1], z = q[2], w = q[3];
      float x2 = x + x, y2 = y + y, z2 = z + z;
      float xx = x * x2, xy = x * y2, xz = x * z2;
      float yy = y * y2, yz = y * z2, zz = z * z2;
      float wx = w * x2, wy = w * y2, wz = w * z2;

      *(v4sf*)(out + 0)  = (v4sf){1.0f - (yy + zz), xy + wz,          xz - wy,          0.0f};
      *(v4sf*)(out + 4)  = (v4sf){xy - wz,          1.0f - (xx + zz), yz + wx,          0.0f};
      *(v4sf*)(out + 8)  = (v4sf){xz + wy,          yz - wx,          1.0f - (xx + yy), 0.0f};
      *(v4sf*)(out + 12) = (v4sf){0.0f,             0.0f,             0.0f,             1.0f};
  }


  // ======================================================================
  // Packed DOUBLE FLOAT 256 Bit AVX
  // ======================================================================


  pbinline double fast_sqrt_sd(double x)
  {
  #if defined(__x86_64__) || defined(_M_X64)
      typedef double v2df __attribute__((__vector_size__(16)));
      return __builtin_ia32_sqrtsd((v2df){x, 0.0})[0];
  #else
      return __builtin_sqrt(x);
  #endif
  }

  pbinline void avx_add_pd(double* out, const double* a, const double* b)
  {
      *(v4df*)out = *(const v4df*)a + *(const v4df*)b;
  }

  pbinline void avx_sub_pd(double* out, const double* a, const double* b)
  {
      *(v4df*)out = *(const v4df*)a - *(const v4df*)b;
  }

  pbinline void avx_mul_pd(double* out, const double* a, const double* b)
  {
      *(v4df*)out = *(const v4df*)a * *(const v4df*)b;
  }

  pbinline void avx_div_pd(double* out, const double* a, const double* b)
  {
      *(v4df*)out = *(const v4df*)a / *(const v4df*)b;
  }

  pbinline void avx_and_pd(double* out, const double* a, const double* b)
  {
      *(v4di*)out = *(const v4di*)a & *(const v4di*)b;
  }

  pbinline void avx_or_pd(double* out, const double* a, const double* b)
  {
      *(v4di*)out = *(const v4di*)a | *(const v4di*)b;
  }

  pbinline void avx_xor_pd(double* out, const double* a, const double* b)
  {
      *(v4di*)out = *(const v4di*)a ^ *(const v4di*)b;
  }

  pbinline void avx_sqrt_pd(double* out, const double* a)
  {
      const v4df va = *(const v4df*)a;
      *(v4df*)out = (v4df){fast_sqrt_sd(va[0]), fast_sqrt_sd(va[1]), fast_sqrt_sd(va[2]), fast_sqrt_sd(va[3])};
  }

  pbinline void avx_min_pd(double* out, const double* a, const double* b)
  {
      const v4df va = *(const v4df*)a;
      const v4df vb = *(const v4df*)b;
      *(v4df*)out = (v4df){ va[0] < vb[0] ? va[0] : vb[0],
                            va[1] < vb[1] ? va[1] : vb[1],
                            va[2] < vb[2] ? va[2] : vb[2],
                            va[3] < vb[3] ? va[3] : vb[3] };
  }
  
  pbinline void avx_max_pd(double* out, const double* a, const double* b)
  {
      const v4df va = *(const v4df*)a;
      const v4df vb = *(const v4df*)b;
      *(v4df*)out = (v4df){ va[0] > vb[0] ? va[0] : vb[0],
                            va[1] > vb[1] ? va[1] : vb[1],
                            va[2] > vb[2] ? va[2] : vb[2],
                            va[3] > vb[3] ? va[3] : vb[3] };
  }

  pbinline double avx_dot3_pd(const double* a, const double* b)
  {
      v4df mul = *(const v4df*)a * *(const v4df*)b;
      return mul[0] + mul[1] + mul[2];
  }

  pbinline double avx_length3_pd(const double* a)
  {
      const v4df va = *(const v4df*)a;
      v4df mul = va * va;
      return fast_sqrt_sd(mul[0] + mul[1] + mul[2]);
  }

  pbinline void avx_normalize3_pd(double* out, const double* a)
  {
      const v4df va = *(const v4df*)a;
      v4df mul = va * va;
      double sum = mul[0] + mul[1] + mul[2];
      if (sum > 0.0) {
          double invLen = 1.0 / fast_sqrt_sd(sum);
          *(v4df*)out = va * invLen;
      } else {
          *(v4df*)out = (v4df){0.0, 0.0, 0.0, 0.0};
      }
  }

  pbinline void avx_cross3_pd(double* out, const double* a, const double* b)
  {
      const v4df va = *(const v4df*)a;
      const v4df vb = *(const v4df*)b;
      v4df a_yzx = (v4df){va[1], va[2], va[0], 0.0};
      v4df b_zxy = (v4df){vb[2], vb[0], vb[1], 0.0};
      v4df a_zxy = (v4df){va[2], va[0], va[1], 0.0};
      v4df b_yzx = (v4df){vb[1], vb[2], vb[0], 0.0};
      *(v4df*)out = (a_yzx * b_zxy) - (a_zxy * b_yzx);
  }

  pbinline void avx_lerp_pd(double* out, const double* a, const double* b, double t)
  {
      const v4df va = *(const v4df*)a;
      const v4df vb = *(const v4df*)b;
      *(v4df*)out = va + ((vb - va) * t);
  }

  pbinline void avx_mat4_identity_pd(double* out)
  {
      *(v4df*)(out + 0)  = (v4df){1.0, 0.0, 0.0, 0.0};
      *(v4df*)(out + 4)  = (v4df){0.0, 1.0, 0.0, 0.0};
      *(v4df*)(out + 8)  = (v4df){0.0, 0.0, 1.0, 0.0};
      *(v4df*)(out + 12) = (v4df){0.0, 0.0, 0.0, 1.0};
  }

  pbinline void avx_mat4_transpose_pd(double* out, const double* m)
  {
      const v4df r0 = *(const v4df*)(m + 0);
      const v4df r1 = *(const v4df*)(m + 4);
      const v4df r2 = *(const v4df*)(m + 8);
      const v4df r3 = *(const v4df*)(m + 12);

      *(v4df*)(out + 0)  = (v4df){r0[0], r1[0], r2[0], r3[0]};
      *(v4df*)(out + 4)  = (v4df){r0[1], r1[1], r2[1], r3[1]};
      *(v4df*)(out + 8)  = (v4df){r0[2], r1[2], r2[2], r3[2]};
      *(v4df*)(out + 12) = (v4df){r0[3], r1[3], r2[3], r3[3]};
  }

  pbinline void avx_vec4_mat4_mul_pd(double* out, const double* v, const double* m)
  {
      const v4df vv = *(const v4df*)v;
      const v4df r0 = *(const v4df*)(m + 0);
      const v4df r1 = *(const v4df*)(m + 4);
      const v4df r2 = *(const v4df*)(m + 8);
      const v4df r3 = *(const v4df*)(m + 12);

      *(v4df*)out = (vv[0] * r0) + (vv[1] * r1) + (vv[2] * r2) + (vv[3] * r3);
  }

  pbinline void avx_mat4_mul_pd(double* out, const double* a, const double* b)
  {
      const v4df b0 = *(const v4df*)(b + 0);
      const v4df b1 = *(const v4df*)(b + 4);
      const v4df b2 = *(const v4df*)(b + 8);
      const v4df b3 = *(const v4df*)(b + 12);

      const v4df r0 = *(const v4df*)(a + 0);
      const v4df r1 = *(const v4df*)(a + 4);
      const v4df r2 = *(const v4df*)(a + 8);
      const v4df r3 = *(const v4df*)(a + 12);

      v4df o0 = (r0[0] * b0) + (r0[1] * b1) + (r0[2] * b2) + (r0[3] * b3);
      v4df o1 = (r1[0] * b0) + (r1[1] * b1) + (r1[2] * b2) + (r1[3] * b3);
      v4df o2 = (r2[0] * b0) + (r2[1] * b1) + (r2[2] * b2) + (r2[3] * b3);
      v4df o3 = (r3[0] * b0) + (r3[1] * b1) + (r3[2] * b2) + (r3[3] * b3);

      *(v4df*)(out + 0)  = o0;
      *(v4df*)(out + 4)  = o1;
      *(v4df*)(out + 8)  = o2;
      *(v4df*)(out + 12) = o3;
  }

  pbinline void avx_mat4_translation_pd(double* out, double x, double y, double z)
  {
      *(v4df*)(out + 0)  = (v4df){1.0, 0.0, 0.0, 0.0};
      *(v4df*)(out + 4)  = (v4df){0.0, 1.0, 0.0, 0.0};
      *(v4df*)(out + 8)  = (v4df){0.0, 0.0, 1.0, 0.0};
      *(v4df*)(out + 12) = (v4df){x,   y,   z,   1.0};
  }

  pbinline void avx_mat4_scale_pd(double* out, double sx, double sy, double sz)
  {
      *(v4df*)(out + 0)  = (v4df){sx,  0.0, 0.0, 0.0};
      *(v4df*)(out + 4)  = (v4df){0.0, sy,  0.0, 0.0};
      *(v4df*)(out + 8)  = (v4df){0.0, 0.0, sz,  0.0};
      *(v4df*)(out + 12) = (v4df){0.0, 0.0, 0.0, 1.0};
  }

  pbinline void avx_mat4_rot_x_pd(double* out, double s, double c)
  {
      *(v4df*)(out + 0)  = (v4df){1.0, 0.0, 0.0, 0.0};
      *(v4df*)(out + 4)  = (v4df){0.0, c,   s,   0.0};
      *(v4df*)(out + 8)  = (v4df){0.0, -s,  c,   0.0};
      *(v4df*)(out + 12) = (v4df){0.0, 0.0, 0.0, 1.0};
  }

  pbinline void avx_mat4_rot_y_pd(double* out, double s, double c)
  {
      *(v4df*)(out + 0)  = (v4df){c,   0.0, -s,  0.0};
      *(v4df*)(out + 4)  = (v4df){0.0, 1.0, 0.0, 0.0};
      *(v4df*)(out + 8)  = (v4df){s,   0.0, c,   0.0};
      *(v4df*)(out + 12) = (v4df){0.0, 0.0, 0.0, 1.0};
  }

  pbinline void avx_mat4_rot_z_pd(double* out, double s, double c)
  {
      *(v4df*)(out + 0)  = (v4df){c,   s,   0.0, 0.0};
      *(v4df*)(out + 4)  = (v4df){-s,  c,   0.0, 0.0};
      *(v4df*)(out + 8)  = (v4df){0.0, 0.0, 1.0, 0.0};
      *(v4df*)(out + 12) = (v4df){0.0, 0.0, 0.0, 1.0};
  }

  pbinline int avx_mat4_inverse_pd(double* out, const double* m)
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
      *(v4df*)(out + 0)  = *(const v4df*)(inv + 0)  * invDet;
      *(v4df*)(out + 4)  = *(const v4df*)(inv + 4)  * invDet;
      *(v4df*)(out + 8)  = *(const v4df*)(inv + 8)  * invDet;
      *(v4df*)(out + 12) = *(const v4df*)(inv + 12) * invDet;
      return 1;
  }

  pbinline void avx_add_array_pd(double* out, const double* a, const double* b, pbquad count)
  {
      v4df* dst = (v4df*)out;
      const v4df* va = (const v4df*)a;
      const v4df* vb = (const v4df*)b;
      for (pbquad i = 0; i < count; i++)
      {
          dst[i] = va[i] + vb[i];
      }
  }

  pbinline void avx_sub_array_pd(double* out, const double* a, const double* b, pbquad count)
  {
      v4df* dst = (v4df*)out;
      const v4df* va = (const v4df*)a;
      const v4df* vb = (const v4df*)b;
      for (pbquad i = 0; i < count; i++) {
          dst[i] = va[i] - vb[i];
      }
  }

  pbinline void avx_mul_array_pd(double* out, const double* a, const double* b, pbquad count)
  {
      v4df* dst = (v4df*)out;
      const v4df* va = (const v4df*)a;
      const v4df* vb = (const v4df*)b;
      for (pbquad i = 0; i < count; i++) {
          dst[i] = va[i] * vb[i];
      }
  }

  pbinline void avx_scale_array_pd(double* out, const double* a, double scale, pbquad count)
  {
      v4df* dst = (v4df*)out;
      const v4df* va = (const v4df*)a;
      for (pbquad i = 0; i < count; i++) {
          dst[i] = va[i] * scale;
      }
  }

  pbinline void avx_vec4_mat4_mul_array_pd(double* out, const double* v, const double* m, pbquad count)
  {
      const v4df r0 = *(const v4df*)(m + 0);
      const v4df r1 = *(const v4df*)(m + 4);
      const v4df r2 = *(const v4df*)(m + 8);
      const v4df r3 = *(const v4df*)(m + 12);
      v4df* dst = (v4df*)out;
      const v4df* src = (const v4df*)v;

      for (pbquad i = 0; i < count; i++) {
          const v4df vv = src[i];
          dst[i] = (vv[0] * r0) + (vv[1] * r1) + (vv[2] * r2) + (vv[3] * r3);
      }
  }

  pbinline void avx_quat_identity_pd(double* out)
  {
      *(v4df*)out = (v4df){0.0, 0.0, 0.0, 1.0};
  }

  pbinline void avx_quat_normalize_pd(double* out, const double* q)
  {
      const v4df vq = *(const v4df*)q;
      v4df mul = vq * vq;
      double sum = mul[0] + mul[1] + mul[2] + mul[3];
      if (sum > 0.0) {
          double invLen = 1.0 / fast_sqrt_sd(sum);
          *(v4df*)out = vq * invLen;
      } else {
          *(v4df*)out = (v4df){0.0, 0.0, 0.0, 1.0};
      }
  }

  pbinline void avx_quat_mul_pd(double* out, const double* q1, const double* q2)
  {
      const v4df a = *(const v4df*)q1;
      const v4df b = *(const v4df*)q2;

      v4df b_wzyx = (v4df){b[3], b[2], b[1], b[0]};
      v4df b_zwxy = (v4df){b[2], b[3], b[0], b[1]};
      v4df b_yxwz = (v4df){b[1], b[0], b[3], b[2]};

      v4df t0 = a[3] * b;
      v4df t1 = (a[0] * b_wzyx) * (v4df){ 1.0, -1.0,  1.0, -1.0};
      v4df t2 = (a[1] * b_zwxy) * (v4df){ 1.0,  1.0, -1.0, -1.0};
      v4df t3 = (a[2] * b_yxwz) * (v4df){-1.0,  1.0,  1.0, -1.0};

      *(v4df*)out = t0 + t1 + t2 + t3;
  }

  pbinline void avx_quat_to_mat4_pd(double* out, const double* q)
  {
      double x = q[0], y = q[1], z = q[2], w = q[3];
      double x2 = x + x, y2 = y + y, z2 = z + z;
      double xx = x * x2, xy = x * y2, xz = x * z2;
      double yy = y * y2, yz = y * z2, zz = z * z2;
      double wx = w * x2, wy = w * y2, wz = w * z2;

      *(v4df*)(out + 0)  = (v4df){1.0 - (yy + zz), xy + wz,          xz - wy,          0.0};
      *(v4df*)(out + 4)  = (v4df){xy - wz,          1.0 - (xx + zz), yz + wx,          0.0};
      *(v4df*)(out + 8)  = (v4df){xz + wy,          yz - wx,          1.0 - (xx + yy), 0.0};
      *(v4df*)(out + 12) = (v4df){0.0,             0.0,             0.0,             1.0};
  }

EndHeaderSection

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 235
; FirstLine = 221
; EnableXP
; DPIAware
; CPU = 5
; CompileSourceDirectory