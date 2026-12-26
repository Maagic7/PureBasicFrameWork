
HeaderSection

/* ============================================================================
 * FILE: PbFw_HeaderSection_C_Complex.pbi
 * DESC: Inline C SIMD/Vector Header Section for Module Complex [Complex::].
 * ============================================================================
 * Purpose:
 *   Provides hardware-accelerated 128-bit (SSE2 / NEON) and 256-bit (AVX)
 *   inline C functions for complex double-precision arithmetic (TComplex =
 *   2x double: [re, im]) when compiling with PureBasic's C-Backend.
 *
 * Benefits:
 *   - Packs real and imaginary parts into single 128-bit vector registers
 *     (v2df_c) for parallel load, store, addition, subtraction, and sign-flip.
 *   - Uses 256-bit vector cross-products (v4df_c) for single-step complex
 *     multiplication, division, and array batch processing (FFT / convolution).
 *   - Uses unaligned vector attributes (__aligned__(4)) so standard PureBasic
 *     structures and arrays never trigger alignment segfaults.
 *   - Marked with always_inline to eliminate function call overhead inside
 *     tight DSP and FFT inner loops.
 * ============================================================================ */

  #ifndef PBFW_C_COMPLEX_H
  #define PBFW_C_COMPLEX_H

  #ifndef pbinline
    #define pbinline static inline __attribute__((always_inline))
  #endif

  typedef long long pbquad;
  typedef long long pbint;

  // Portable 128-bit (1x TComplex: 2x double) & 256-bit (2x TComplex: 4x double) vector types
  // Unaligned (__aligned__(4)) so unaligned PB structures never cause segfaults
  typedef double    v2df_c __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__(4)));
  typedef long long v2di_c __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__(4)));
  typedef double    v4df_c __attribute__ ((__vector_size__ (32), __may_alias__, __aligned__(4)));

  pbinline double c_fast_sqrt_sd(double x)
  {
  #if defined(__x86_64__) || defined(_M_X64)
      typedef double v2df_tmp __attribute__((__vector_size__(16)));
      return __builtin_ia32_sqrtsd((v2df_tmp){x, 0.0})[0];
  #else
      return __builtin_sqrt(x);
  #endif
  }

  // ======================================================================
  // 128-Bit / 256-Bit SIMD Complex Operations (TComplex: [re, im])
  // ======================================================================

  // CSet: *OUT = {re, im}
  pbinline void sse_cset_pd(double* out, double re, double im)
  {
      *(v2df_c*)out = (v2df_c){re, im};
  }

  // CAdd: *OUT = *Z1 + *Z2
  pbinline void sse_cadd_pd(double* out, const double* z1, const double* z2)
  {
      *(v2df_c*)out = *(const v2df_c*)z1 + *(const v2df_c*)z2;
  }

  // CSub: *OUT = *Z1 - *Z2
  pbinline void sse_csub_pd(double* out, const double* z1, const double* z2)
  {
      *(v2df_c*)out = *(const v2df_c*)z1 - *(const v2df_c*)z2;
  }

  // CModQ: *OUT = {re^2, im^2}
  pbinline void sse_cmodq_pd(double* out, const double* z)
  {
      const v2df_c vz = *(const v2df_c*)z;
      *(v2df_c*)out = vz * vz;
  }

  // CAbs: returns sqrt(re^2 + im^2)
  pbinline double sse_cabs_pd(const double* z)
  {
      const v2df_c vz = *(const v2df_c*)z;
      const v2df_c sq = vz * vz;
      return c_fast_sqrt_sd(sq[0] + sq[1]);
  }

  // CConj: *InOut = {re, -im} via sign-bit XOR
  pbinline void sse_cconj_pd(double* inout)
  {
      const v2di_c signMask = (v2di_c){0LL, (long long)0x8000000000000000ULL};
      *(v2di_c*)inout ^= signMask;
  }

  // CMul: *OUT = {x1*x2 - y1*y2, x1*y2 + y1*x2}
  pbinline void sse_cmul_pd(double* out, const double* z1, const double* z2)
  {
      const v2df_c a = *(const v2df_c*)z1; // {x1, y1}
      const v2df_c b = *(const v2df_c*)z2; // {x2, y2}

      // Vectorized 256-bit cross-product terms: {x1*x2, x1*y2} and {-y1*y2, y1*x2}
      const v4df_c t1 = (v4df_c){a[0], a[0], -a[1], a[1]} * (v4df_c){b[0], b[1], b[1], b[0]};
      *(v2df_c*)out = (v2df_c){t1[0] + t1[2], t1[1] + t1[3]};
  }

  // CPow2: *OUT = {x^2 - y^2, 2*x*y}
  pbinline void sse_cpow2_pd(double* out, const double* z)
  {
      const v2df_c a  = *(const v2df_c*)z; // {x, y}
      const v2df_c sq = a * a;             // {x^2, y^2}
      *(v2df_c*)out = (v2df_c){sq[0] - sq[1], (a[0] + a[0]) * a[1]};
  }

  // CDiv: *OUT = (Z1 * conj(Z2)) / |Z2|^2
  pbinline void sse_cdiv_pd(double* out, const double* z1, const double* z2)
  {
      const v2df_c a  = *(const v2df_c*)z1; // {x1, y1}
      const v2df_c b  = *(const v2df_c*)z2; // {x2, y2}
      const v2df_c b2 = b * b;
      const double denom = 1.0 / (b2[0] + b2[1]);

      const v4df_c num = (v4df_c){a[0], a[1], a[1], -a[0]} * (v4df_c){b[0], b[1], b[0], b[1]};
      *(v2df_c*)out = (v2df_c){num[0] + num[1], num[2] + num[3]} * denom;
  }

  // CInv: *OUT = {x / r^2, y / r^2} (matches existing CInv sign convention)
  pbinline void sse_cinv_pd(double* out, const double* z)
  {
      const v2df_c a  = *(const v2df_c*)z;
      const v2df_c a2 = a * a;
      const double r  = a2[0] + a2[1];
      *(v2df_c*)out = a / r;
  }

  // CExp: *OUT = exp(re) * {cos(im), sin(im)}
  pbinline void sse_cexp_pd(double* out, const double* z)
  {
      const v2df_c a = *(const v2df_c*)z;
      const double expRe = __builtin_exp(a[0]);
      double s, c;
  #if defined(__GNUC__) && !defined(__clang__)
      __builtin_sincos(a[1], &s, &c);
  #else
      s = __builtin_sin(a[1]);
      c = __builtin_cos(a[1]);
  #endif
      *(v2df_c*)out = (v2df_c){c, s} * expRe;
  }

  // CEq: returns 1 if |x1-x2| < eps && |y1-y2| < eps, else 0
  pbinline int sse_ceq_pd(const double* z1, const double* z2, double eps)
  {
      const v2df_c diff = *(const v2df_c*)z1 - *(const v2df_c*)z2;
      return (__builtin_fabs(diff[0]) < eps && __builtin_fabs(diff[1]) < eps) ? 1 : 0;
  }

  // ======================================================================
  // Batch Array Operations (2x TComplex = 4x double per 256-bit AVX step)
  // ======================================================================

  // Bulk CAdd on arrays of TComplex (count = number of TComplex elements)
  pbinline void avx_cadd_array_pd(double* out, const double* z1, const double* z2, pbquad count)
  {
      pbquad i = 0;
      for (; i + 1 < count; i += 2) {
          *(v4df_c*)(out + i * 2) = *(const v4df_c*)(z1 + i * 2) + *(const v4df_c*)(z2 + i * 2);
      }
      if (i < count) {
          *(v2df_c*)(out + i * 2) = *(const v2df_c*)(z1 + i * 2) + *(const v2df_c*)(z2 + i * 2);
      }
  }

  // Bulk CSub on arrays of TComplex
  pbinline void avx_csub_array_pd(double* out, const double* z1, const double* z2, pbquad count)
  {
      pbquad i = 0;
      for (; i + 1 < count; i += 2) {
          *(v4df_c*)(out + i * 2) = *(const v4df_c*)(z1 + i * 2) - *(const v4df_c*)(z2 + i * 2);
      }
      if (i < count) {
          *(v2df_c*)(out + i * 2) = *(const v2df_c*)(z1 + i * 2) - *(const v2df_c*)(z2 + i * 2);
      }
  }

  // Bulk CMul on arrays of TComplex (ideal for FFT frequency-domain filtering/convolution)
  /*
	pbinline void avx_cmul_array_pd(double* out, const double* z1, const double* z2, pbquad count)
  {
      for (pbquad i = 0; i < count; i++) {
          const v2df_c a = *(const v2df_c*)(z1 + i * 2);
          const v2df_c b = *(const v2df_c*)(z2 + i * 2);
          const v4df_c t = (v4df_c){a[0], a[0], -a[1], a[1]} * (v4df_c){b[0], b[1], b[1], b[0]};
          *(v2df_c*)(out + i * 2) = (v2df_c){t[0] + t[2], t[1] + t[3]};
      }
  }
	*/
	
	// new version which process 2 TComplex in one operation
  // Bulk CMul on arrays of TComplex (2x TComplex = 4x double per 256-bit AVX step)
  pbinline void avx_cmul_array_pd(double* out, const double* z1, const double* z2, pbquad count)
  {
      pbquad i = 0;
      for (; i + 1 < count; i += 2) {
          const v4df_c a = *(const v4df_c*)(z1 + i * 2); // {x0, y0, x1, y1}
          const v4df_c b = *(const v4df_c*)(z2 + i * 2); // {u0, v0, u1, v1}

          const v4df_c a_re   = (v4df_c){ a[0], a[0],  a[2], a[2]};
          const v4df_c a_im   = (v4df_c){-a[1], a[1], -a[3], a[3]};
          const v4df_c b_swap = (v4df_c){ b[1], b[0],  b[3], b[2]};

          *(v4df_c*)(out + i * 2) = (a_re * b) + (a_im * b_swap);
      }
      if (i < count) {
          const v2df_c a = *(const v2df_c*)(z1 + i * 2);
          const v2df_c b = *(const v2df_c*)(z2 + i * 2);
          const v4df_c t = (v4df_c){a[0], a[0], -a[1], a[1]} * (v4df_c){b[0], b[1], b[1], b[0]};
          *(v2df_c*)(out + i * 2) = (v2df_c){t[0] + t[2], t[1] + t[3]};
      }
  }


  // Bulk Scale on array of TComplex (*OUT[i] = *Z[i] * scalar)
  pbinline void avx_cscale_array_pd(double* out, const double* z, double scale, pbquad count)
  {
      pbquad i = 0;
      for (; i + 1 < count; i += 2) {
          *(v4df_c*)(out + i * 2) = *(const v4df_c*)(z + i * 2) * scale;
      }
      if (i < count) {
          *(v2df_c*)(out + i * 2) = *(const v2df_c*)(z + i * 2) * scale;
      }
  }

  #endif // PBFW_C_COMPLEX_H
EndHeaderSection
