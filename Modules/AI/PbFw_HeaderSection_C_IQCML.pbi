
HeaderSection
  /* ============================================================================
   * FILE: PbFw_HeaderSection_C_IQCML.pbi
   * DESC: Hardware-accelerated 256-bit AVX2 / 128-bit SSE2 vector kernels for
   *       Phase-Coherent Complex Neural Oscillators (Structure-of-Arrays, Float32).
   * ============================================================================ */
  #ifndef PBFW_C_IQCML_H
  #define PBFW_C_IQCML_H

  #ifndef pbinline
    #define pbinline static inline __attribute__((always_inline))
  #endif

  typedef long long pbquad;

  // 256-bit (8x float) and 128-bit (4x float) unaligned vector types
  typedef float v8sf_iq __attribute__ ((__vector_size__ (32), __may_alias__, __aligned__(4)));
  typedef float v4sf_iq __attribute__ ((__vector_size__ (16), __may_alias__, __aligned__(4)));

  // Fast vectorized horizontal sum of 8 floats
  pbinline float iq_hsum_v8sf(v8sf_iq v)
  {
      v4sf_iq lo = (v4sf_iq){v[0], v[1], v[2], v[3]};
      v4sf_iq hi = (v4sf_iq){v[4], v[5], v[6], v[7]};
      v4sf_iq s  = lo + hi;
      return (s[0] + s[1]) + (s[2] + s[3]);
  }

  // ============================================================================
  // 1. Complex Oscillator Step (8 Oscillators per AVX2 Iteration)
  //    u_re = inRe * gainRe - inIm * gainIm
  //    u_im = inRe * gainIm + inIm * gainRe
  //    z_next = rot * z_prev + u  (masked by activeMask)
  // ============================================================================
  pbinline void avx_iqc_step_oscillators(
      float* __restrict__ zRe,
      float* __restrict__ zIm,
      const float* __restrict__ rotRe,
      const float* __restrict__ rotIm,
      const float* __restrict__ inRe,
      const float* __restrict__ inIm,
      const float* __restrict__ gainRe,
      const float* __restrict__ gainIm,
      const float* __restrict__ activeMask,
      pbquad numCells)
  {
      pbquad i = 0;
      for (; i + 7 < numCells; i += 8) {
          v8sf_iq zr   = *(const v8sf_iq*)(zRe + i);
          v8sf_iq zi   = *(const v8sf_iq*)(zIm + i);
          v8sf_iq rr   = *(const v8sf_iq*)(rotRe + i);
          v8sf_iq ri   = *(const v8sf_iq*)(rotIm + i);
          v8sf_iq xr   = *(const v8sf_iq*)(inRe + i);
          v8sf_iq xi   = *(const v8sf_iq*)(inIm + i);
          v8sf_iq gr   = *(const v8sf_iq*)(gainRe + i);
          v8sf_iq gi   = *(const v8sf_iq*)(gainIm + i);
          v8sf_iq mask = *(const v8sf_iq*)(activeMask + i);

          // Complex input excitation: u = x * gain
          v8sf_iq ur = xr * gr - xi * gi;
          v8sf_iq ui = xr * gi + xi * gr;

          // Complex state transition: z = (rot * z + u) * mask
          v8sf_iq nzr = (zr * rr - zi * ri + ur) * mask;
          v8sf_iq nzi = (zr * ri + zi * rr + ui) * mask;

          *(v8sf_iq*)(zRe + i) = nzr;
          *(v8sf_iq*)(zIm + i) = nzi;
      }
      for (; i < numCells; i++) {
          float ur = inRe[i] * gainRe[i] - inIm[i] * gainIm[i];
          float ui = inRe[i] * gainIm[i] + inIm[i] * gainRe[i];
          float nzr = (zRe[i] * rotRe[i] - zIm[i] * rotIm[i] + ur) * activeMask[i];
          float nzi = (zRe[i] * rotIm[i] + zIm[i] * rotRe[i] + ui) * activeMask[i];
          zRe[i] = nzr;
          zIm[i] = nzi;
      }
  }

  // ============================================================================
  // 2. Phase-Preserving Activation: ModTanh
  //    act_z = (tanh(|z|) / (|z| + eps)) * z
  //    Compresses amplitude smoothly to [-1, 1] while preserving exact phase!
  // ============================================================================
  pbinline void avx_iqc_modtanh(
      float* __restrict__ actRe,
      float* __restrict__ actIm,
      const float* __restrict__ zRe,
      const float* __restrict__ zIm,
      pbquad numCells)
  {
      const float eps = 1e-7f;
      for (pbquad i = 0; i < numCells; i++) {
          float r = zRe[i];
          float m = zIm[i];
          float mag = __builtin_sqrtf(r * r + m * m);
          float scale = (mag > eps) ? (__builtin_tanhf(mag) / mag) : 1.0f;
          actRe[i] = r * scale;
          actIm[i] = m * scale;
      }
  }

  // ============================================================================
  // 3. Complex Dot Product (for Complex Linear Projection: W * ActZ)
  //    outRe = sum(wRe * aRe - wIm * aIm)
  //    outIm = sum(wRe * aIm + wIm * aRe)
  // ============================================================================
  pbinline void avx_iqc_cdot(
      const float* __restrict__ wRe,
      const float* __restrict__ wIm,
      const float* __restrict__ aRe,
      const float* __restrict__ aIm,
      pbquad len,
      float* outRe,
      float* outIm)
  {
      v8sf_iq sumRe = (v8sf_iq){0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
      v8sf_iq sumIm = (v8sf_iq){0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
      pbquad i = 0;

      for (; i + 7 < len; i += 8) {
          v8sf_iq wr = *(const v8sf_iq*)(wRe + i);
          v8sf_iq wi = *(const v8sf_iq*)(wIm + i);
          v8sf_iq ar = *(const v8sf_iq*)(aRe + i);
          v8sf_iq ai = *(const v8sf_iq*)(aIm + i);

          sumRe += (wr * ar - wi * ai);
          sumIm += (wr * ai + wi * ar);
      }

      float sRe = iq_hsum_v8sf(sumRe);
      float sIm = iq_hsum_v8sf(sumIm);

      for (; i < len; i++) {
          sRe += wRe[i] * aRe[i] - wIm[i] * aIm[i];
          sIm += wRe[i] * aIm[i] + wIm[i] * aRe[i];
      }

      *outRe = sRe;
      *outIm = sIm;
  }

  // ============================================================================
  // 4. Vectorized Complex Multiply-Accumulate (for Backward Gradient Accumulation)
  //    dstRe[i] += scaleRe * srcRe[i] - scaleIm * srcIm[i]
  //    dstIm[i] += scaleRe * srcIm[i] + scaleIm * srcRe[i]
  // ============================================================================
  pbinline void avx_iqc_cmac_vec(
      float* __restrict__ dstRe,
      float* __restrict__ dstIm,
      const float* __restrict__ srcRe,
      const float* __restrict__ srcIm,
      float scaleRe,
      float scaleIm,
      pbquad len)
  {
      v8sf_iq vSRe = (v8sf_iq){scaleRe, scaleRe, scaleRe, scaleRe, scaleRe, scaleRe, scaleRe, scaleRe};
      v8sf_iq vSIm = (v8sf_iq){scaleIm, scaleIm, scaleIm, scaleIm, scaleIm, scaleIm, scaleIm, scaleIm};
      pbquad i = 0;

      for (; i + 7 < len; i += 8) {
          v8sf_iq dr = *(const v8sf_iq*)(dstRe + i);
          v8sf_iq di = *(const v8sf_iq*)(dstIm + i);
          v8sf_iq sr = *(const v8sf_iq*)(srcRe + i);
          v8sf_iq si = *(const v8sf_iq*)(srcIm + i);

          *(v8sf_iq*)(dstRe + i) = dr + (vSRe * sr - vSIm * si);
          *(v8sf_iq*)(dstIm + i) = di + (vSRe * si + vSIm * sr);
      }
      for (; i < len; i++) {
          dstRe[i] += scaleRe * srcRe[i] - scaleIm * srcIm[i];
          dstIm[i] += scaleRe * srcIm[i] + scaleIm * srcRe[i];
      }
  }

	// ============================================================================
	// 4b. Vectorized Conjugate Complex Multiply-Accumulate: dst += conj(src) * scale
	//     dstRe[i] += srcRe[i] * scaleRe + srcIm[i] * scaleIm
	//     dstIm[i] += srcRe[i] * scaleIm - srcIm[i] * scaleRe
	// ============================================================================
	pbinline void avx_iqc_cmac_conj_vec(
		float* __restrict__ dstRe,
		float* __restrict__ dstIm,
		const float* __restrict__ srcRe,
		const float* __restrict__ srcIm,
		float scaleRe,
		float scaleIm,
		pbquad len)
	{
		v8sf_iq vSRe = (v8sf_iq){scaleRe, scaleRe, scaleRe, scaleRe, scaleRe, scaleRe, scaleRe, scaleRe};
		v8sf_iq vSIm = (v8sf_iq){scaleIm, scaleIm, scaleIm, scaleIm, scaleIm, scaleIm, scaleIm, scaleIm};
		pbquad i = 0;

		for (; i + 7 < len; i += 8) {
			v8sf_iq dr = *(const v8sf_iq*)(dstRe + i);
			v8sf_iq di = *(const v8sf_iq*)(dstIm + i);
			v8sf_iq sr = *(const v8sf_iq*)(srcRe + i);
			v8sf_iq si = *(const v8sf_iq*)(srcIm + i);

			*(v8sf_iq*)(dstRe + i) = dr + (sr * vSRe + si * vSIm);
			*(v8sf_iq*)(dstIm + i) = di + (sr * vSIm - si * vSRe);
		}
		for (; i < len; i++) {
			dstRe[i] += srcRe[i] * scaleRe + srcIm[i] * scaleIm;
			dstIm[i] += srcRe[i] * scaleIm - srcIm[i] * scaleRe;
		}
	}

  // ============================================================================
  // 5. Vectorized Adam Optimizer Step (8 Weights per AVX2 Cycle)
  // ============================================================================
  pbinline void avx_iqc_adam_step(
      float* __restrict__ param,
      float* __restrict__ grad,
      float* __restrict__ m,
      float* __restrict__ v,
      float lr,
      float b1,
      float b2,
      float invBias1,
      float invBias2,
      float eps,
      float clipVal,
      pbquad len)
  {
      const float oneMinusB1 = 1.0f - b1;
      const float oneMinusB2 = 1.0f - b2;
      for (pbquad i = 0; i < len; i++) {
          float g = grad[i];
          if (!(g == g) || g > 1e10f || g < -1e10f) g = 0.0f;
		  if (g >  clipVal) g =  clipVal;
          if (g < -clipVal) g = -clipVal;

          float mi = b1 * m[i] + oneMinusB1 * g;
          float vi = b2 * v[i] + oneMinusB2 * (g * g);
          m[i] = mi;
          v[i] = vi;

          float mHat = mi * invBias1;
          float vHat = vi * invBias2;
          param[i] -= lr * mHat / (__builtin_sqrtf(vHat) + eps);
          grad[i] = 0.0f;
      }
  }

  // ============================================================================
  // 6. Complex Cross-Cell Phase Interference: I[c] = Act[c] * conj(Act[c+1])
  //    interRe[c] = aRe[c]*aRe[c+1] + aIm[c]*aIm[c+1]
  //    interIm[c] = aIm[c]*aRe[c+1] - aRe[c]*aIm[c+1]
  // ============================================================================
  pbinline void avx_iqc_interference(
      float* __restrict__ interRe,
      float* __restrict__ interIm,
      const float* __restrict__ aRe,
      const float* __restrict__ aIm,
      pbquad numCells)
  {
      if (numCells <= 0) return;
      pbquad i = 0;
      for (; i + 8 < numCells; i += 8) {
          v8sf_iq ar0 = *(const v8sf_iq*)(aRe + i);
          v8sf_iq ai0 = *(const v8sf_iq*)(aIm + i);
          v8sf_iq ar1 = *(const v8sf_iq*)(aRe + i + 1);
          v8sf_iq ai1 = *(const v8sf_iq*)(aIm + i + 1);

          *(v8sf_iq*)(interRe + i) = ar0 * ar1 + ai0 * ai1;
          *(v8sf_iq*)(interIm + i) = ai0 * ar1 - ar0 * ai1;
      }
      for (; i < numCells; i++) {
          pbquad nxt = (i + 1 < numCells) ? (i + 1) : 0;
          interRe[i] = aRe[i] * aRe[nxt] + aIm[i] * aIm[nxt];
          interIm[i] = aIm[i] * aRe[nxt] - aRe[i] * aIm[nxt];
      }
  }
	
	// ============================================================================
  // 7. Real Dot Product (8 floats/cycle AVX2): out = sum(a[i] * b[i])
  // ============================================================================
  pbinline float avx_iqc_rdot(
      const float* __restrict__ a,
      const float* __restrict__ b,
      pbquad count)
  {
      v8sf_iq vsum = {0,0,0,0,0,0,0,0};
      pbquad i = 0;
      for (; i + 8 <= count; i += 8) {
          vsum += (*(const v8sf_iq*)(a + i)) * (*(const v8sf_iq*)(b + i));
      }
      float acc = vsum[0] + vsum[1] + vsum[2] + vsum[3]
                + vsum[4] + vsum[5] + vsum[6] + vsum[7];
      for (; i < count; i++) {
          acc += a[i] * b[i];
      }
      return acc;
  }

  // ============================================================================
  // 8. Real Vector Multiply-Accumulate: dst[i] += scale * src[i]
  // ============================================================================
  pbinline void avx_iqc_rmac_vec(
      float* __restrict__ dst,
      const float* __restrict__ src,
      float scale,
      pbquad count)
  {
      v8sf_iq vs = {scale,scale,scale,scale,scale,scale,scale,scale};
      pbquad i = 0;
      for (; i + 8 <= count; i += 8) {
          *(v8sf_iq*)(dst + i) += vs * (*(const v8sf_iq*)(src + i));
      }
      for (; i < count; i++) {
          dst[i] += scale * src[i];
      }
  }


  #endif // PBFW_C_IQCML_H
  
  
EndHeaderSection
