; ===========================================================================
;  FILE : PbFw_Module_IQC.pb
;  NAME : Complex Spectral AI with IQC Neurons [IQC::]
;  DESC : In-Phase / Quadrature Chirp-Gabor Neurons operating continuously
;         in the complex spectral/phase domain (Base: 4D, N = k * 4)
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  AI Assistant: Gemini
; DATE     :  2026/11/23
; VERSION  :  0.5  Developer Version
; COMPILER :  PureBasic 6.30+
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

XIncludeFile "PbFw_Module_AICore.pb"

DeclareModule IQC
  EnableExplicit

  ; --- Dimensionality Constant (N = #IQC_BLOCKS * 4) ---
  ; 1 = 4D, 2 = 8D, 4 = 16D, 8 = 32D
  #IQC_BLOCKS = 4
  #IQC_MAX_LAYERS = 8
  
  ; --- Network Operation Modes ---
  #MODE_PLANAR = 0
  #MODE_GABOR  = 1
  #MODE_DEEP2  = 2

  ; --- Channel & Cluster Control Flags (32-bit Bitmask) ---
  #FLAG_NONE   = 0
  #FLAG_MUTED  = 1 << 0 ; Bit 0: Suppress output in Forward pass
  #FLAG_LOCKED = 1 << 1 ; Bit 1: Freeze parameters in Train pass (anti-forgetting)
  #FLAG_PRUNED = 1 << 2 ; Bit 2: Permanently pruned low-energy channel
  #FLAG_HUB    = 1 << 3 ; Bit 3: Marked as heavy-tailed dominant hub

  ; --- Complex Phasor (8 Bytes) ---
  Structure TComplex
    re.f    ; Real part (In-Phase)
    im.f    ; Imaginary part (Quadrature)
  EndStructure

  ; --- Dual Complex Pair (16 Bytes, maps binary-identical onto TVecIQC) ---
  Structure TComplexPair
    c0.TComplex
    c1.TComplex
  EndStructure

  ; --- 16-Byte SIMD Base Vector (4 Floats) ---
  Structure TVecIQC
    StructureUnion
      x.f
      f0.f    ; Base Carrier Frequency (Hz)
    EndStructureUnion
    StructureUnion
      y.f
      fd.f    ; Frequency Drift (Chirp slope)
    EndStructureUnion
    StructureUnion
      z.f
      wRe.f   ; Complex Weight Real Part (In-Phase Gain)
    EndStructureUnion
    StructureUnion
      w.f
      wIm.f   ; Complex Weight Imaginary Part (Quadrature Gain)
    EndStructureUnion
  EndStructure

  ; --- 4D IQC Neuron (64 Bytes = Exact 1 CPU Cache Line) ---
  Structure TIQC4D
    spec.TVecIQC      ; [ f0, fd, wRe, wIm ]
    center.TVecIQC    ; [ cx, cy, cz, cw ]
    dir.TVecIQC       ; [ ux, uy, uz, uw ] (Normalized ||dir|| = 1)
    invS2.f           ; 1 / Sigma^2 (Gabor spatial spread)
    flags.l           ; 32-bit channel control bitmask
    clusterID.l       ; Cluster assignment ID for live-swap sorting
    lrScale.f         ; Per-neuron learning rate multiplier (0.0 = locked)
  EndStructure

  ; --- N-Dimensional IQC Neuron (N = #IQC_BLOCKS * 4) ---
  Structure TIQCND
    spec.TVecIQC                    ; [ f0, fd, wRe, wIm ]
    center.TVecIQC[#IQC_BLOCKS]     ; N-D Gabor center chained as 4D blocks
    dir.TVecIQC[#IQC_BLOCKS]        ; N-D wave direction chained as 4D blocks
    invS2.f                         ; 1 / Sigma^2
    flags.l                         ; 32-bit channel control bitmask
    clusterID.l                     ; Cluster assignment ID
    lrScale.f                       ; Learning rate multiplier
    lastU.f                         ; Cached projection u from ForwardLayer
    lastArg.f                       ; Cached local wave phase arg from ForwardLayer
    lastEnv.f                       ; Cached Gaussian envelope value from ForwardLayer
  EndStructure

  ; --- Cluster Descriptor (Maps contiguous slices in sorted Dense Array) ---
  Structure TIQCCluster
    clusterID.l
    flags.l
    startIdx.i        ; Start index inside the sorted Dense neuron array
    count.i           ; Number of neurons in this cluster
    bias.TComplex     ; Complex cluster bias (phase & amplitude offset)
    out.TComplex      ; Complex phasor output passed to the next layer
    threshold.f       ; Amplitude gating threshold (modReLU)
    energy.f          ; Cached signal energy (sum of wRe^2 + wIm^2)
    rawMag.f
  EndStructure

  ; --- 4D & N-D Network Containers ---
  Structure TIQCNet4D
    mode.i
    numNeurons.i
    outB.TComplex
    epochsTrained.i
    trainTimeMs.f
    Array neurons.TIQC4D(0)
  EndStructure

  Structure TIQCNetND
    dims.i                    ; Effective active dimensions (k * 4)
    numBlocks.i               ; Active 4D vector blocks (dims / 4)
    mode.i
    numNeurons.i
    numNeuronsL2.i
    outB.TComplex
    epochsTrained.i
    trainTimeMs.f
    Array neurons.TIQCND(0)
    Array W12.TComplex(0)     ; Complex coupling matrix L1 -> L2
    Array neuronsL2.TIQC4D(0) ; L2 operates on complex cluster phasors
  EndStructure

  ; --- Complex Vector Math Toolkit ---
  Declare ComplexDotND(*x.TVecIQC, *u.TVecIQC, numBlocks.i, *out.TComplex)
  Declare.f ComplexDistSqND(*x.TVecIQC, *c.TVecIQC, numBlocks.i)
  Declare ComplexModReLU(*z.TComplex, threshold.f)

  ; --- 4D Core Interface (64-Byte Cache-Line Basis) ---
  Declare Init_4D(*net.TIQCNet4D, numNeurons.i = 96, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3, activeDims.i = 2)
  Declare ForwardComplex_4D(*net.TIQCNet4D, *x.TVecIQC, *out.TComplex)
  Declare Train_4D(*net.TIQCNet4D, *ds.AICore::TDataND, epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0)
  Declare.f EvaluateMSE_4D(*net.TIQCNet4D, *ds.AICore::TDataND)

  ; --- N-Dimensional Interface (N = k * 4) ---
  Declare Init_nD(*net.TIQCNetND, dims.i, numNeurons.i = 96, mode.i = #MODE_GABOR, fMin.f = 0.8, fMax.f = 14.3, numL2.i = 16)
  Declare ForwardComplex_nD(*net.TIQCNetND, *x.TVecIQC, *out.TComplex)
  Declare.f Forward_nD(*net.TIQCNetND, Array x.f(1))
  Declare Train_nD(*net.TIQCNetND, *ds.AICore::TDataND, epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0)
  Declare.f EvaluateMSE_nD(*net.TIQCNetND, *ds.AICore::TDataND)
  
    ; --- Single Complex Spectral Layer (Arbitrary Depth N = k * 4) ---
  Structure TIQCLayer
    inDims.i                  ; Input dimensionality (must be k * 4)
    inBlocks.i                ; Number of input TVecIQC blocks (inDims / 4)
    mode.i                    ; #MODE_PLANAR or #MODE_GABOR
    isComplexIn.i
    isLastLayer.i
    numNeurons.i              ; Total neurons in this layer
    numClusters.i             ; Number of output clusters (must be even: 2*m)
    outBlocksCount.i          ; Output TVecIQC blocks (numClusters / 2)
    
    Array neurons.TIQCND(0)       ; Dense neuron array (sorted by clusterID)
    Array clusters.TIQCCluster(0) ; Cluster headers mapping slices of neurons()
    Array outBlocks.TVecIQC(0)    ; Packed TComplexPair outputs -> Input for Layer L+1!
    Array gradInBlocks.TVecIQC(0) ; Complex backprop error passed back to Layer L-1
  EndStructure

  ; --- Multi-Layer Deep Complex IQC Network ---
  Structure TIQCDeepNet
    numLayers.i
    outB.TComplex             ; Final readout bias
    outB_UV.TComplex
    epochsTrained.i
    trainTimeMs.f
    Array layers.TIQCLayer(0)
    Array readoutW.TComplex(0); Complex readout weights from last layer's clusters
    Array readoutW_UV.TComplex(0)
  EndStructure

  ; --- Deep Multi-Layer Interface ---
  Declare InitLayer(*layer.TIQCLayer, inDims.i, numNeurons.i, numClusters.i, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3, isComplexIn.i = #False, isLastLayer.i = #True)
  Declare ForwardLayer(*layer.TIQCLayer, *inBlocks.TVecIQC)
  Declare BackwardLayer(*layer.TIQCLayer, *inBlocks.TVecIQC, *gradOutClusters.TComplex, lr.f, trainDir.i = #True)
  
  ; --- Training Progress Callback Prototype ---
  ; Return #True to continue training, #False to abort immediately
  Prototype.i ProtoTrainCallback(currEpoch.i, totalEpochs.i, currMSE.f)

  Declare InitDeepNet(*deep.TIQCDeepNet, numLayers.i, inDims.i, neuronsPerLayer.i = 64, clustersPerLayer.i = 8, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3)
  Declare ForwardDeepNet(*deep.TIQCDeepNet, *inBlocks.TVecIQC, *out.TComplex)
  Declare TrainDeepNet(*deep.TIQCDeepNet, *ds.AICore::TDataND, epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0, *callback.ProtoTrainCallback = #Null)
  Declare.f EvaluateMSE_DeepNet(*deep.TIQCDeepNet, *ds.AICore::TDataND)
  
  Declare InitDeepNetColor(*deep.TIQCDeepNet, numLayers.i, inDims.i, neuronsPerLayer.i = 64, clustersPerLayer.i = 8, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3)
  Declare ForwardDeepNetColor(*deep.TIQCDeepNet, *inBlocks.TVecIQC, *outY.TComplex, *outUV.TComplex)
  Declare TrainDeepNetColor(*deep.TIQCDeepNet, *dsX.AICore::TDataND, Array targetU.f(1), Array targetV.f(1), epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0, *callback.ProtoTrainCallback = #Null)

EndDeclareModule

Module IQC
  EnableExplicit

  ; ============================================================================
  ; NAME: _RandUniform
  ; DESC: Generates a uniformly distributed random float in [minVal, maxVal]
  ; VAR(minVal.f) : Lower bound
  ; VAR(maxVal.f) : Upper bound
  ; RET: Random Float
  ; ============================================================================
  Procedure.f _RandUniform(minVal.f, maxVal.f)
    ProcedureReturn minVal + (Random(10000000) / 10000000.0) * (maxVal - minVal)
  EndProcedure

  ; ============================================================================
  ; NAME: _RandNormal
  ; DESC: Box-Muller transform for isotropic 4D/N-D direction vectors
  ; RET: Standard normal distributed Float
  ; ============================================================================
  Procedure.f _RandNormal()
    Protected u1.f = (Random(9999998) + 1) / 10000000.0
    Protected u2.f = Random(10000000) / 10000000.0
    ProcedureReturn Sqr(-2.0 * Log(u1)) * Cos(2.0 * #PI * u2)
  EndProcedure
  
  ; ============================================================================
  ; NAME: NormalizeComplexND
  ; DESC: Normalizes an N-D TVecIQC direction array to unit Euclidean L2 norm
  ; ============================================================================
   Procedure NormalizeComplexND(*vecBlocks.TVecIQC, blocks.i)
    Protected b.i, normSq.f = 0.0, invNorm.f
    Protected *pBlk.TVecIQC
    For b = 0 To blocks - 1
      *pBlk = *vecBlocks + b * SizeOf(TVecIQC)
      normSq + *pBlk\x * *pBlk\x + *pBlk\y * *pBlk\y + *pBlk\z * *pBlk\z + *pBlk\w * *pBlk\w
    Next
    If normSq > 0.000001
      invNorm = 1.0 / Sqr(normSq)
      For b = 0 To blocks - 1
        *pBlk = *vecBlocks + b * SizeOf(TVecIQC)
        *pBlk\x * invNorm
        *pBlk\y * invNorm
        *pBlk\z * invNorm
        *pBlk\w * invNorm
      Next
    EndIf
  EndProcedure
 
  CompilerIf #PB_Compiler_Backend = #PB_Backend_Asm And #PB_Compiler_Processor = #PB_Processor_x64
    
  ; ============================================================================
  ; NAME: ComplexDotND
  ; DESC: Computes Hermitian complex dot product Sum( x[k] * conj(u[k]) )
  ;       across packed 16-byte TVecIQC blocks (SSE3 x64 ASM
  ; VAR(*x.TVecIQC)   : Pointer to input complex phasor block array
  ; VAR(*u.TVecIQC)   : Pointer to neuron direction/weight block array
  ; VAR(numBlocks.i)  : Number of 16-byte TVecIQC blocks to process
  ; VAR(*out.TComplex): Pointer receiving the complex dot product
  ; RET: -
  ; ============================================================================
  Procedure ComplexDotND(*x.TVecIQC, *u.TVecIQC, numBlocks.i, *out.TComplex)
    If numBlocks > 0
      !mov rax, [p.p_x]           ; RAX = *x
      !mov rdx, [p.p_u]           ; RDX = *u
      !mov ecx, [p.v_numBlocks]   ; ECX = loop counter
      !xorps xmm4, xmm4           ; XMM4 = sumRe accumulator (4 floats)
      !xorps xmm5, xmm5           ; XMM5 = sumIm accumulator (4 floats)

      !ComplexDotND_Loop:
      !movups xmm0, [rax]         ; xmm0 = [xRe0, xIm0, xRe1, xIm1]
      !movups xmm1, [rdx]         ; xmm1 = [uRe0, uIm0, uRe1, uIm1]

      ; --- Real part: xRe*uRe + xIm*uIm ---
      !movaps xmm2, xmm0
      !mulps  xmm2, xmm1          ; [xRe0*uRe0, xIm0*uIm0, xRe1*uRe1, xIm1*uIm1]
      !addps  xmm4, xmm2          ; accumulate into sumRe

      ; --- Imaginary part: xIm*uRe - xRe*uIm ---
      !shufps xmm1, xmm1, 0xB1    ; xmm1 = [uIm0, uRe0, uIm1, uRe1] (10_11_00_01b)
      !mulps  xmm0, xmm1          ; [xRe0*uIm0, xIm0*uRe0, xRe1*uIm1, xIm1*uRe1]
      !hsubps xmm0, xmm0          ; [xRe0*uIm0 - xIm0*uRe0, xRe1*uIm1 - xIm1*uRe1, ...]
      !subps  xmm5, xmm0          ; negate -> (xIm*uRe - xRe*uIm) and accumulate

      !add rax, 16
      !add rdx, 16
      !dec ecx
      !jnz ComplexDotND_Loop

      ; Horizontal reduction of XMM4 (sumRe)
      !haddps xmm4, xmm4
      !haddps xmm4, xmm4

      ; Horizontal reduction of first 2 lanes of XMM5 (sumIm)
      !haddps xmm5, xmm5

      !mov rax, [p.p_out]
      !movss [rax], xmm4          ; *out\re = sumRe
      !movss [rax + 4], xmm5      ; *out\im = sumIm
    Else
      *out\re = 0.0
      *out\im = 0.0
    EndIf
  EndProcedure

  ; ============================================================================
  ; NAME: ComplexDistSqND
  ; DESC: Computes squared Hermitian distance Sum( |x[k] - c[k]|^2 )
  ;       across packed 16-byte TVecIQC blocks (SSE3 x64 ASM
  ; VAR(*x.TVecIQC)  : Pointer to input complex phasor block array
  ; VAR(*c.TVecIQC)  : Pointer to neuron Gabor center block array
  ; VAR(numBlocks.i) : Number of 16-byte TVecIQC blocks to process
  ; RET: Squared Euclidean/Hermitian distance (Float)
  ; ============================================================================
  Procedure.f ComplexDistSqND(*x.TVecIQC, *c.TVecIQC, numBlocks.i)
    Protected distSq.f = 0.0
     If numBlocks > 0
      !mov rax, [p.p_x]           ; RAX = *x
      !mov rdx, [p.p_c]           ; RDX = *c
      !mov ecx, [p.v_numBlocks]   ; ECX = loop counter
      !xorps xmm2, xmm2           ; XMM2 = squared distance accumulator

      !ComplexDistSqND_Loop:
      !movups xmm0, [rax]         ; xmm0 = x[0..3]
      !movups xmm1, [rdx]         ; xmm1 = c[0..3]
      !subps  xmm0, xmm1          ; xmm0 = x - c
      !mulps  xmm0, xmm0          ; xmm0 = (x - c)^2
      !addps  xmm2, xmm0          ; accumulate 4 squared diffs in parallel

      !add rax, 16
      !add rdx, 16
      !dec ecx
      !jnz ComplexDistSqND_Loop

      ; Horizontal sum of all 4 lanes in XMM2
      !haddps xmm2, xmm2
      !haddps xmm2, xmm2
      !movss [p.v_distSq], xmm2
    EndIf
    ProcedureReturn distSq
  EndProcedure
  
CompilerElse
  
  ; ============================================================================
  ; NAME: ComplexDotND
  ; DESC: Computes Hermitian complex dot product Sum( x[k] * conj(u[k]) )
  ;       across packed 16-byte TVecIQC blocks (2 complex phasors per block)
  ; VAR(*x.TVecIQC)   : Pointer to input complex phasor block array
  ; VAR(*u.TVecIQC)   : Pointer to neuron direction/weight block array
  ; VAR(numBlocks.i)  : Number of 16-byte TVecIQC blocks to process
  ; VAR(*out.TComplex): Pointer receiving the complex dot product
  ; RET: -
  ; ============================================================================
  Procedure ComplexDotND(*x.TVecIQC, *u.TVecIQC, numBlocks.i, *out.TComplex)
    Protected b.i, sumRe.f = 0.0, sumIm.f = 0.0
    Protected *px.TComplexPair = *x
    Protected *pu.TComplexPair = *u

    For b = 0 To numBlocks - 1
      sumRe + (*px\c0\re * *pu\c0\re) + (*px\c0\im * *pu\c0\im)
      sumIm + (*px\c0\im * *pu\c0\re) - (*px\c0\re * *pu\c0\im)

      sumRe + (*px\c1\re * *pu\c1\re) + (*px\c1\im * *pu\c1\im)
      sumIm + (*px\c1\im * *pu\c1\re) - (*px\c1\re * *pu\c1\im)

      *px + SizeOf(TVecIQC)
      *pu + SizeOf(TVecIQC)
    Next

    *out\re = sumRe
    *out\im = sumIm
  EndProcedure

  ; ============================================================================
  ; NAME: ComplexDistSqND
  ; DESC: Computes squared Hermitian distance Sum( |x[k] - c[k]|^2 )
  ;       across packed 16-byte TVecIQC blocks for the N-D Gabor envelope
  ; VAR(*x.TVecIQC)  : Pointer to input complex phasor block array
  ; VAR(*c.TVecIQC)  : Pointer to neuron Gabor center block array
  ; VAR(numBlocks.i) : Number of 16-byte TVecIQC blocks to process
  ; RET: Squared Euclidean/Hermitian distance (Float)
  ; ============================================================================
  Procedure.f ComplexDistSqND(*x.TVecIQC, *c.TVecIQC, numBlocks.i)
    Protected b.i, distSq.f = 0.0
    Protected dRe0.f, dIm0.f, dRe1.f, dIm1.f
    Protected *px.TComplexPair = *x
    Protected *pc.TComplexPair = *c

    For b = 0 To numBlocks - 1
      dRe0 = *px\c0\re - *pc\c0\re
      dIm0 = *px\c0\im - *pc\c0\im
      distSq + (dRe0 * dRe0) + (dIm0 * dIm0)

      dRe1 = *px\c1\re - *pc\c1\re
      dIm1 = *px\c1\im - *pc\c1\im
      distSq + (dRe1 * dRe1) + (dIm1 * dIm1)

      *px + SizeOf(TVecIQC)
      *pc + SizeOf(TVecIQC)
    Next

    ProcedureReturn distSq
  EndProcedure
CompilerEndIf

  ; ============================================================================
  ; NAME: ComplexModReLU
  ; DESC: Phase-preserving nonlinearity (modReLU). Gates weak signals by
  ;       amplitude threshold while preserving the exact phase angle
  ; VAR(*z.TComplex) : Pointer to TComplex phasor updated in-place
  ; VAR(threshold.f) : Amplitude gating threshold
  ; RET: -
  ; ============================================================================
  Procedure ComplexModReLU(*z.TComplex, threshold.f)
    Protected magSq.f = (*z\re * *z\re) + (*z\im * *z\im)
    If magSq <= (threshold * threshold)
      *z\re = 0.0 : *z\im = 0.0
      ProcedureReturn
    EndIf
    Protected mag.f = Sqr(magSq)
    Protected scale.f = (mag - threshold) / mag
    *z\re * scale : *z\im * scale
  EndProcedure

  ; ============================================================================
  ; NAME: Init_4D
  ; DESC: Initializes a 64-byte cache-line-aligned 4D IQC network using
  ;       Golden-Angle direction distribution and fMin = 0.0 (DC + spectral)
  ; VAR(*net.TIQCNet4D) : Pointer to 4D IQC network
  ; VAR(numNeurons.i)   : Number of 4D neurons
  ; VAR(mode.i)         : #MODE_PLANAR or #MODE_GABOR
  ; VAR(fMin.f)         : Lowest base carrier frequency (0.0 includes DC blobs)
  ; VAR(fMax.f)         : Highest base carrier frequency
  ; VAR(activeDims.i)   : Active input dimensions (2 for 2D images, 4 for full 4D)
  ; RET: -
  ; ============================================================================
  Procedure Init_4D(*net.TIQCNet4D, numNeurons.i = 96, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3, activeDims.i = 2)
    Protected j.i, ratio.f, initSigma.f, norm.f, th.f
    Protected goldenAngle.f = 2.39996323 ; ~137.508 deg (optimal uniform coverage)

    *net\mode          = mode
    *net\numNeurons    = numNeurons
    *net\outB\re       = 0.0
    *net\outB\im       = 0.0
    *net\epochsTrained = 0
    *net\trainTimeMs   = 0.0
    Dim *net\neurons(numNeurons - 1)

    For j = 0 To numNeurons - 1
      ratio     = Bool(numNeurons > 1) * (j / (numNeurons - 1.0))
      initSigma = 0.85 - ratio * 0.55

      With *net\neurons(j)
        \spec\f0   = fMin + ratio * (fMax - fMin)
        \spec\fd   = 0.0
        \spec\wRe  = _RandUniform(-0.12, 0.12)
        \spec\wIm  = _RandUniform(-0.12, 0.12)
        \invS2     = 1.0 / (initSigma * initSigma)
        \flags     = #FLAG_NONE
        \clusterID = 0
        \lrScale   = 1.0

        \center\x = _RandUniform(0.10, 0.90)
        \center\y = _RandUniform(0.10, 0.90)
        \center\z = Bool(activeDims >= 3) * _RandUniform(0.10, 0.90)
        \center\w = Bool(activeDims >= 4) * _RandUniform(0.10, 0.90)

        If activeDims <= 2
          ; Uniform 2D Golden-Angle spiral (no energy wasted in unused z/w dims)
          th     = j * goldenAngle
          \dir\x = Cos(th)
          \dir\y = Sin(th)
          \dir\z = 0.0
          \dir\w = 0.0
        Else
          ; Full 3D/4D isotropic distribution
          \dir\x = _RandNormal()
          \dir\y = _RandNormal()
          \dir\z = Bool(activeDims >= 3) * _RandNormal()
          \dir\w = Bool(activeDims >= 4) * _RandNormal()
          norm   = Sqr(\dir\x*\dir\x + \dir\y*\dir\y + \dir\z*\dir\z + \dir\w*\dir\w)
          If norm > 1e-6
            \dir\x / norm : \dir\y / norm : \dir\z / norm : \dir\w / norm
          Else
            \dir\x = 1.0
          EndIf
        EndIf
      EndWith
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: ForwardComplex_4D
  ; DESC: Computes the complex output phasor for a 4D input vector TVecIQC
  ; VAR(*net.TIQCNet4D) : Pointer to 4D IQC network
  ; VAR(*x.TVecIQC)     : Pointer to 4D input vector
  ; VAR(*out.TComplex)  : Pointer receiving complex output phasor
  ; RET: -
  ; ============================================================================
  Procedure ForwardComplex_4D(*net.TIQCNet4D, *x.TVecIQC, *out.TComplex)
    Protected j.i, u.f, arg.f, c.f, s.f, env.f, dx.f, dy.f, dz.f, dw.f, r2.f
    Protected sumRe.f = *net\outB\re, sumIm.f = *net\outB\im

    For j = 0 To *net\numNeurons - 1
      With *net\neurons(j)
        If Not (\flags & #FLAG_MUTED)
          If *net\mode = #MODE_GABOR
            dx = *x\x - \center\x : dy = *x\y - \center\y
            dz = *x\z - \center\z : dw = *x\w - \center\w
            r2 = dx*dx + dy*dy + dz*dz + dw*dw
            If r2 * \invS2 > 9.0 : Continue : EndIf
            env = Exp(-r2 * \invS2)
          Else
            env = 1.0
          EndIf

          u   = *x\x*\dir\x + *x\y*\dir\y + *x\z*\dir\z + *x\w*\dir\w
          arg = 2.0 * #PI * (\spec\f0 + \spec\fd * u) * u
          c   = env * Cos(arg)
          s   = env * Sin(arg)

          sumRe + (c * \spec\wRe - s * \spec\wIm)
          sumIm + (c * \spec\wIm + s * \spec\wRe)
        EndIf
      EndWith
    Next

    *out\re = sumRe
    *out\im = sumIm
  EndProcedure
  
  ; ============================================================================
  ; NAME: Train_4D
  ; DESC: Trains the 4D IQC network on AICore::TDataND (expects dims <= 4)
  ; VAR(*net.TIQCNet4D)     : Pointer to 4D IQC network
  ; VAR(*ds.AICore::TDataND): Pointer to N-D dataset (up to 4 dims)
  ; VAR(epochs.i)           : Number of training epochs
  ; VAR(lr.f)               : Initial learning rate
  ; VAR(trainDir.i)         : #True to adapt 4D wave direction vectors
  ; VAR(lrEnd.f)            : Final learning rate (if > 0)
  ; RET: -
  ; ============================================================================
  Procedure Train_4D(*net.TIQCNet4D, *ds.AICore::TDataND, epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0)
    Protected ep.i, i.i, j.i, d.i, baseIdx.i, dims.i = *ds\dims
    Protected xIn.TVecIQC, zPred.TComplex
    Protected err.f, u.f, arg.f, c.f, s.f, env.f, dx.f, dy.f, dz.f, dw.f, r2.f
    Protected dArg.f, dEnv.f, du.f, waveRe.f, stepLr.f, norm.f
    Protected currLr.f = lr, decayFactor.f = 1.0
    Protected tStart.q = ElapsedMilliseconds()

    If dims > 4 : dims = 4 : EndIf
    If lrEnd > 0.0 And lrEnd < lr And epochs > 1
      decayFactor = Pow(lrEnd / lr, 1.0 / (epochs - 1.0))
    EndIf

    For ep = 1 To epochs
      For i = 0 To *ds\samples - 1
        baseIdx = i * *ds\dims
        xIn\x = 0.0 : xIn\y = 0.0 : xIn\z = 0.0 : xIn\w = 0.0
        For d = 0 To dims - 1
          Select d
            Case 0 : xIn\x = *ds\X(baseIdx + 0)
            Case 1 : xIn\y = *ds\X(baseIdx + 1)
            Case 2 : xIn\z = *ds\X(baseIdx + 2)
            Case 3 : xIn\w = *ds\X(baseIdx + 3)
          EndSelect
        Next

        ForwardComplex_4D(*net, @xIn, @zPred)
        err = zPred\re - *ds\Target(i)
        *net\outB\re - currLr * err

        For j = 0 To *net\numNeurons - 1
          With *net\neurons(j)
            If Not (\flags & #FLAG_LOCKED) And \lrScale > 0.0
              If *net\mode = #MODE_GABOR
                dx = xIn\x - \center\x : dy = xIn\y - \center\y
                dz = xIn\z - \center\z : dw = xIn\w - \center\w
                r2 = dx*dx + dy*dy + dz*dz + dw*dw
                If r2 * \invS2 > 9.0 : Continue : EndIf
                env = Exp(-r2 * \invS2)
              Else
                env = 1.0
              EndIf

              stepLr = currLr * \lrScale
              u      = xIn\x*\dir\x + xIn\y*\dir\y + xIn\z*\dir\z + xIn\w*\dir\w
              arg    = 2.0 * #PI * (\spec\f0 + \spec\fd * u) * u
              c      = Cos(arg)
              s      = Sin(arg)

              waveRe = c * \spec\wRe - s * \spec\wIm
              dArg   = err * env * (-s * \spec\wRe - c * \spec\wIm)

              \spec\wRe - stepLr * err * env * c
              \spec\wIm + stepLr * err * env * s
              \spec\fd  - stepLr * dArg * (2.0 * #PI * u * u)

              If trainDir And dims > 1
                du = dArg * 2.0 * #PI * (\spec\f0 + 2.0 * \spec\fd * u)
                \dir\x - stepLr * 0.1 * du * xIn\x
                \dir\y - stepLr * 0.1 * du * xIn\y
                \dir\z - stepLr * 0.1 * du * xIn\z
                \dir\w - stepLr * 0.1 * du * xIn\w
                norm = Sqr(\dir\x*\dir\x + \dir\y*\dir\y + \dir\z*\dir\z + \dir\w*\dir\w)
                If norm > 1e-6
                  \dir\x / norm : \dir\y / norm : \dir\z / norm : \dir\w / norm
                EndIf
              EndIf

              If *net\mode = #MODE_GABOR
                dEnv = err * waveRe * env
                \center\x - stepLr * dEnv * (2.0 * dx * \invS2)
                \center\y - stepLr * dEnv * (2.0 * dy * \invS2)
                \center\z - stepLr * dEnv * (2.0 * dz * \invS2)
                \center\w - stepLr * dEnv * (2.0 * dw * \invS2)
                \invS2 + stepLr * dEnv * r2
                If \invS2 < 0.2 : \invS2 = 0.2 : ElseIf \invS2 > 35.0 : \invS2 = 35.0 : EndIf
              EndIf
            EndIf
          EndWith
        Next
      Next
      currLr * decayFactor
    Next

    *net\trainTimeMs   + (ElapsedMilliseconds() - tStart)
    *net\epochsTrained + epochs
  EndProcedure

  ; ============================================================================
  ; NAME: EvaluateMSE_4D
  ; DESC: Evaluates Mean Squared Error on AICore::TDataND (up to 4 dims)
  ; VAR(*net.TIQCNet4D)     : Pointer to 4D IQC network
  ; VAR(*ds.AICore::TDataND): Pointer to N-D dataset
  ; RET: Mean Squared Error (Float)
  ; ============================================================================
  Procedure.f EvaluateMSE_4D(*net.TIQCNet4D, *ds.AICore::TDataND)
    Protected i.i, d.i, baseIdx.i, dims.i = *ds\dims
    Protected xIn.TVecIQC, zPred.TComplex, diff.f, mse.f = 0.0
    If dims > 4 : dims = 4 : EndIf

    For i = 0 To *ds\samples - 1
      baseIdx = i * *ds\dims
      xIn\x = 0.0 : xIn\y = 0.0 : xIn\z = 0.0 : xIn\w = 0.0
      For d = 0 To dims - 1
        Select d
          Case 0 : xIn\x = *ds\X(baseIdx + 0)
          Case 1 : xIn\y = *ds\X(baseIdx + 1)
          Case 2 : xIn\z = *ds\X(baseIdx + 2)
          Case 3 : xIn\w = *ds\X(baseIdx + 3)
        EndSelect
      Next
      ForwardComplex_4D(*net, @xIn, @zPred)
      diff = zPred\re - *ds\Target(i)
      mse + diff * diff
    Next
    ProcedureReturn mse / *ds\samples
  EndProcedure

  ; ============================================================================
  ;  N-DIMENSIONAL IQC IMPLEMENTATION (N = k * 4 via TVecIQC blocks)
  ; ============================================================================

  ; ============================================================================
  ; NAME: Init_nD
  ; DESC: Initializes an N-dimensional IQC network packed into 4D TVecIQC blocks
  ; VAR(*net.TIQCNetND) : Pointer to N-D IQC network
  ; VAR(dims.i)         : Input dimensionality (padded internally to k * 4)
  ; VAR(numNeurons.i)   : Number of N-D IQC neurons
  ; VAR(mode.i)         : #MODE_PLANAR or #MODE_GABOR
  ; VAR(fMin.f)         : Lowest base frequency
  ; VAR(fMax.f)         : Highest base frequency
  ; VAR(numL2.i)        : Number of L2 neurons (if #MODE_DEEP2)
  ; RET: -
  ; ============================================================================
  Procedure Init_nD(*net.TIQCNetND, dims.i, numNeurons.i = 96, mode.i = #MODE_GABOR, fMin.f = 0.8, fMax.f = 14.3, numL2.i = 16)
    Protected j.i, b.i, idx.i, ratio.f, initSigma.f, norm.f
    Protected blocks.i = (dims + 3) / 4
    If blocks > #IQC_BLOCKS : blocks = #IQC_BLOCKS : EndIf

    *net\dims          = dims
    *net\numBlocks     = blocks
    *net\mode          = mode
    *net\numNeurons    = numNeurons
    *net\numNeuronsL2  = Bool(mode = #MODE_DEEP2) * numL2
    *net\outB\re       = 0.0
    *net\outB\im       = 0.0
    *net\epochsTrained = 0
    *net\trainTimeMs   = 0.0

    Dim *net\neurons(numNeurons - 1)
    Dim tmpDir.f(blocks * 4 - 1)

    For j = 0 To numNeurons - 1
      ratio     = Bool(numNeurons > 1) * (j / (numNeurons - 1.0))
      initSigma = 0.85 - ratio * 0.55

      With *net\neurons(j)
        \spec\f0   = fMin + ratio * (fMax - fMin)
        \spec\fd   = 0.0
        \spec\wRe  = _RandUniform(-0.12, 0.12)
        \spec\wIm  = _RandUniform(-0.12, 0.12)
        \invS2     = 1.0 / (initSigma * initSigma)
        \flags     = #FLAG_NONE
        \clusterID = 0
        \lrScale   = 1.0

        norm = 0.0
        For idx = 0 To blocks * 4 - 1
          If idx < dims
            tmpDir(idx) = _RandNormal()
            norm + tmpDir(idx) * tmpDir(idx)
          Else
            tmpDir(idx) = 0.0
          EndIf
        Next
        norm = Sqr(norm)
        If norm > 1e-6
          For idx = 0 To dims - 1 : tmpDir(idx) / norm : Next
        Else
          tmpDir(0) = 1.0
        EndIf

        For b = 0 To blocks - 1
          idx = b * 4
          \dir[b]\x = tmpDir(idx + 0) : \dir[b]\y = tmpDir(idx + 1)
          \dir[b]\z = tmpDir(idx + 2) : \dir[b]\w = tmpDir(idx + 3)

          \center[b]\x = Bool(idx + 0 < dims) * _RandUniform(0.15, 0.85)
          \center[b]\y = Bool(idx + 1 < dims) * _RandUniform(0.15, 0.85)
          \center[b]\z = Bool(idx + 2 < dims) * _RandUniform(0.15, 0.85)
          \center[b]\w = Bool(idx + 3 < dims) * _RandUniform(0.15, 0.85)
        Next
      EndWith
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: ForwardComplex_nD
  ; DESC: Computes the complex output phasor for an N-D input packed in TVecIQC
  ; VAR(*net.TIQCNetND) : Pointer to N-D IQC network
  ; VAR(*x.TVecIQC)     : Pointer to N-D input vector (4D-block aligned)
  ; VAR(*out.TComplex)  : Pointer receiving complex output phasor
  ; RET: -
  ; ============================================================================
  Procedure ForwardComplex_nD(*net.TIQCNetND, *x.TVecIQC, *out.TComplex)
    Protected j.i, u.f, arg.f, c.f, s.f, env.f, r2.f, dotRes.TComplex
    Protected sumRe.f = *net\outB\re, sumIm.f = *net\outB\im
    Protected blocks.i = *net\numBlocks

    For j = 0 To *net\numNeurons - 1
      With *net\neurons(j)
        If Not (\flags & #FLAG_MUTED)
          If *net\mode = #MODE_GABOR
            r2 = ComplexDistSqND(*x, @\center, blocks)
            If r2 * \invS2 > 9.0 : Continue : EndIf
            env = Exp(-r2 * \invS2)
          Else
            env = 1.0
          EndIf

          ComplexDotND(*x, @\dir, blocks, @dotRes)
          u   = dotRes\re
          arg = 2.0 * #PI * (\spec\f0 + \spec\fd * u) * u
          c   = env * Cos(arg)
          s   = env * Sin(arg)

          sumRe + (c * \spec\wRe - s * \spec\wIm)
          sumIm + (c * \spec\wIm + s * \spec\wRe)
        EndIf
      EndWith
    Next

    *out\re = sumRe
    *out\im = sumIm
  EndProcedure

  ; ============================================================================
  ; NAME: Forward_nD
  ; DESC: Compatibility wrapper accepting a flat PureBasic Float array x()
  ; VAR(*net.TIQCNetND) : Pointer to N-D IQC network
  ; VAR(Array x.f(1))   : 1D Float array containing the N-dimensional sample
  ; RET: Real signal projection (Float)
  ; ============================================================================
  Procedure.f Forward_nD(*net.TIQCNetND, Array x.f(1))
    Protected d.i, z.TComplex, dims.i = *net\dims
    Dim xPacked.TVecIQC(*net\numBlocks - 1)
    For d = 0 To dims - 1
      Select d & 3
        Case 0 : xPacked(d >> 2)\x = x(d)
        Case 1 : xPacked(d >> 2)\y = x(d)
        Case 2 : xPacked(d >> 2)\z = x(d)
        Case 3 : xPacked(d >> 2)\w = x(d)
      EndSelect
    Next
    ForwardComplex_nD(*net, @xPacked(0), @z)
    ProcedureReturn z\re
  EndProcedure

  ; ============================================================================
  ; NAME: Train_nD
  ; DESC: Trains the N-D IQC network on AICore::TDataND using 4D block operations
  ; VAR(*net.TIQCNetND)     : Pointer to N-D IQC network
  ; VAR(*ds.AICore::TDataND): Pointer to N-D dataset
  ; VAR(epochs.i)           : Number of training epochs
  ; VAR(lr.f)               : Initial learning rate
  ; VAR(trainDir.i)         : #True to adapt N-D wave direction vectors
  ; VAR(lrEnd.f)            : Final learning rate (if > 0)
  ; RET: -
  ; ============================================================================
  Procedure Train_nD(*net.TIQCNetND, *ds.AICore::TDataND, epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0)
    Protected ep.i, i.i, j.i, d.i, b.i, baseIdx.i
    Protected dims.i = *net\dims, blocks.i = *net\numBlocks
    Protected err.f, u.f, arg.f, c.f, s.f, env.f, r2.f
    Protected dArg.f, dEnv.f, du.f, waveRe.f, stepLr.f, norm.f
    Protected dotRes.TComplex, zPred.TComplex
    Protected currLr.f = lr, decayFactor.f = 1.0
    Protected tStart.q = ElapsedMilliseconds()

    Dim xPacked.TVecIQC(blocks - 1)
    If lrEnd > 0.0 And lrEnd < lr And epochs > 1
      decayFactor = Pow(lrEnd / lr, 1.0 / (epochs - 1.0))
    EndIf

    For ep = 1 To epochs
      For i = 0 To *ds\samples - 1
        baseIdx = i * dims
        For b = 0 To blocks - 1
          xPacked(b)\x = 0.0 : xPacked(b)\y = 0.0 : xPacked(b)\z = 0.0 : xPacked(b)\w = 0.0
        Next
        For d = 0 To dims - 1
          Select d & 3
            Case 0 : xPacked(d >> 2)\x = *ds\X(baseIdx + d)
            Case 1 : xPacked(d >> 2)\y = *ds\X(baseIdx + d)
            Case 2 : xPacked(d >> 2)\z = *ds\X(baseIdx + d)
            Case 3 : xPacked(d >> 2)\w = *ds\X(baseIdx + d)
          EndSelect
        Next

        ForwardComplex_nD(*net, @xPacked(0), @zPred)
        err = zPred\re - *ds\Target(i)
        *net\outB\re - currLr * err

        For j = 0 To *net\numNeurons - 1
          With *net\neurons(j)
            If Not (\flags & #FLAG_LOCKED) And \lrScale > 0.0
              If *net\mode = #MODE_GABOR
                r2 = ComplexDistSqND(@xPacked(0), @\center, blocks)
                If r2 * \invS2 > 9.0 : Continue : EndIf
                env = Exp(-r2 * \invS2)
              Else
                env = 1.0
              EndIf

              stepLr = currLr * \lrScale
              ComplexDotND(@xPacked(0), @\dir, blocks, @dotRes)
              u   = dotRes\re
              arg = 2.0 * #PI * (\spec\f0 + \spec\fd * u) * u
              c   = Cos(arg)
              s   = Sin(arg)

              waveRe = c * \spec\wRe - s * \spec\wIm
              dArg   = err * env * (-s * \spec\wRe - c * \spec\wIm)

              \spec\wRe - stepLr * err * env * c
              \spec\wIm + stepLr * err * env * s
              \spec\fd  - stepLr * dArg * (2.0 * #PI * u * u)

              If trainDir And dims > 1
                du   = dArg * 2.0 * #PI * (\spec\f0 + 2.0 * \spec\fd * u)
                norm = 0.0
                For b = 0 To blocks - 1
                  \dir[b]\x - stepLr * 0.1 * du * xPacked(b)\x
                  \dir[b]\y - stepLr * 0.1 * du * xPacked(b)\y
                  \dir[b]\z - stepLr * 0.1 * du * xPacked(b)\z
                  \dir[b]\w - stepLr * 0.1 * du * xPacked(b)\w
                  norm + (\dir[b]\x*\dir[b]\x) + (\dir[b]\y*\dir[b]\y) + (\dir[b]\z*\dir[b]\z) + (\dir[b]\w*\dir[b]\w)
                Next
                norm = Sqr(norm)
                If norm > 1e-6
                  For b = 0 To blocks - 1
                    \dir[b]\x / norm : \dir[b]\y / norm : \dir[b]\z / norm : \dir[b]\w / norm
                  Next
                EndIf
              EndIf

              If *net\mode = #MODE_GABOR
                dEnv = err * waveRe * env
                For b = 0 To blocks - 1
                  \center[b]\x - stepLr * dEnv * (2.0 * (xPacked(b)\x - \center[b]\x) * \invS2)
                  \center[b]\y - stepLr * dEnv * (2.0 * (xPacked(b)\y - \center[b]\y) * \invS2)
                  \center[b]\z - stepLr * dEnv * (2.0 * (xPacked(b)\z - \center[b]\z) * \invS2)
                  \center[b]\w - stepLr * dEnv * (2.0 * (xPacked(b)\w - \center[b]\w) * \invS2)
                Next
                \invS2 + stepLr * dEnv * r2
                If \invS2 < 0.2 : \invS2 = 0.2 : ElseIf \invS2 > 80.0 : \invS2 = 35.0 : EndIf
              EndIf
            EndIf
          EndWith
        Next
      Next
      currLr * decayFactor
    Next

    *net\trainTimeMs   + (ElapsedMilliseconds() - tStart)
    *net\epochsTrained + epochs
  EndProcedure

  ; ============================================================================
  ; NAME: EvaluateMSE_nD
  ; DESC: Evaluates Mean Squared Error on AICore::TDataND
  ; VAR(*net.TIQCNetND)     : Pointer to N-D IQC network
  ; VAR(*ds.AICore::TDataND): Pointer to N-D dataset
  ; RET: Mean Squared Error (Float)
  ; ============================================================================
  Procedure.f EvaluateMSE_nD(*net.TIQCNetND, *ds.AICore::TDataND)
    Protected i.i, d.i, baseIdx.i, dims.i = *net\dims
    Protected diff.f, mse.f = 0.0
    Dim xSample.f(dims - 1)

    For i = 0 To *ds\samples - 1
      baseIdx = i * dims
      For d = 0 To dims - 1
        xSample(d) = *ds\X(baseIdx + d)
      Next
      diff = Forward_nD(*net, xSample()) - *ds\Target(i)
      mse + diff * diff
    Next
    ProcedureReturn mse / *ds\samples
  EndProcedure
  
  ; ============================================================================
  ; NAME: InitLayer
  ; DESC: Initializes a single complex spectral TIQCLayer (inDims = k * 4)
  ;       and evenly assigns neurons to contiguous cluster slices
  ; VAR(*layer.TIQCLayer) : Pointer to the layer structure
  ; VAR(inDims.i)         : Input dimensionality (multiple of 4)
  ; VAR(numNeurons.i)     : Total neurons in this layer
  ; VAR(numClusters.i)    : Number of output clusters (even number, >= 2)
  ; VAR(mode.i)           : #MODE_PLANAR or #MODE_GABOR
  ; VAR(fMin.f)           : Lowest carrier frequency
  ; VAR(fMax.f)           : Highest carrier frequency
  ; RET: -
  ; ============================================================================
  Procedure InitLayer(*layer.TIQCLayer, inDims.i, numNeurons.i, numClusters.i, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3, isComplexIn.i = #False, isLastLayer.i = #True)
    Protected j.i, b.i, c.i, blocks.i, cIdx.i, endIdx.i
    Protected angle.f, radius.f, freq.f, fSpan.f = fMax - fMin

    If numClusters < 2 : numClusters = 2 : EndIf
    If numClusters & 1 : numClusters + 1 : EndIf
    If fSpan < 0.001 : fSpan = 0.001 : EndIf

    blocks = (inDims + 3) >> 2
    If blocks < 1 : blocks = 1 : EndIf
    If blocks > #IQC_BLOCKS : blocks = #IQC_BLOCKS : EndIf

    *layer\inDims         = inDims
    *layer\inBlocks       = blocks
    *layer\numNeurons     = numNeurons
    *layer\numClusters    = numClusters
    *layer\outBlocksCount = numClusters >> 1
    *layer\isComplexIn    = isComplexIn
    *layer\isLastLayer    = isLastLayer

    Dim *layer\neurons(numNeurons - 1)
    Dim *layer\clusters(numClusters - 1)
    Dim *layer\outBlocks(*layer\outBlocksCount - 1)
    Dim *layer\gradInBlocks(blocks - 1)

    For j = 0 To numNeurons - 1
      With *layer\neurons(j)
        \flags   = 0
        \lrScale = 1.0
        angle    = j * 2.399963229728653
        radius   = Sqr((j + 0.5) / numNeurons)
        freq     = fMin + radius * fSpan

        \spec\f0  = freq
        \spec\fd  = 0.0
        \spec\wRe = _RandUniform(-0.25, 0.25)
        \spec\wIm = _RandUniform(-0.25, 0.25)

        For b = 0 To blocks - 1
          \dir[b]\x = 0.0 : \dir[b]\y = 0.0 : \dir[b]\z = 0.0 : \dir[b]\w = 0.0
          \center[b]\x = 0.0 : \center[b]\y = 0.0 : \center[b]\z = 0.0 : \center[b]\w = 0.0
          If isComplexIn
            \dir[b]\x = Cos(angle + b * 0.7)
            \dir[b]\y = Sin(angle + b * 0.7)
            \dir[b]\z = Cos(angle * 1.3 + b * 1.1)
            \dir[b]\w = Sin(angle * 1.3 + b * 1.1)
          Else
            If (b * 4 + 0) < inDims : \dir[b]\x = Cos(angle + b) : \center[b]\x = _RandUniform(-0.85, 0.85) : EndIf
            If (b * 4 + 1) < inDims : \dir[b]\y = Sin(angle + b) : \center[b]\y = _RandUniform(-0.85, 0.85) : EndIf
            If (b * 4 + 2) < inDims : \dir[b]\z = _RandUniform(-0.5, 0.5) : \center[b]\z = _RandUniform(-0.85, 0.85) : EndIf
            If (b * 4 + 3) < inDims : \dir[b]\w = _RandUniform(-0.5, 0.5) : \center[b]\w = _RandUniform(-0.85, 0.85) : EndIf
          EndIf
        Next
        NormalizeComplexND(@\dir, blocks)

        If mode = #MODE_GABOR And Not isComplexIn
          \invS2 = 1.2 + Mod(j, 5) * 1.4
        Else
          \invS2 = 0.0
        EndIf
      EndWith
    Next

    For c = 0 To numClusters - 1
      cIdx   = (c * numNeurons) / numClusters
      endIdx = ((c + 1) * numNeurons) / numClusters - 1
      If endIdx < cIdx : endIdx = cIdx : EndIf
      With *layer\clusters(c)
        \flags     = 0
        \startIdx  = cIdx
        \count     = endIdx - cIdx + 1
        \bias\re   = 0.0
        \bias\im   = 0.0
        \threshold = 0.0
        \rawMag    = 0.0
      EndWith
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: ForwardLayer
  ; DESC: Evaluates all active clusters, applies phase-preserving modReLU with
  ;       soft amplitude bounding to prevent phase aliasing in deeper layers,
  ;       and packs outputs directly into outBlocks (TComplexPair)
  ; VAR(*layer.TIQCLayer) : Pointer to the layer structure
  ; VAR(*inBlocks.TVecIQC): Pointer to packed input TVecIQC blocks
  ; RET: -
  ; ============================================================================
 Procedure ForwardLayer(*layer.TIQCLayer, *inBlocks.TVecIQC)
    Protected c.i, j.i, b.i, endIdx.i, blocks.i = *layer\inBlocks
    Protected isCplx.i = *layer\isComplexIn, isLast.i = *layer\isLastLayer
    Protected u.f, uIm.f, arg.f, cVal.f, sVal.f, phiRe.f, phiIm.f
    Protected r2.f, env.f, sumRe.f, sumIm.f, mag.f, scaleOut.f
    Protected dx.f, dy.f, dz.f, dw.f
    Protected dotRes.TComplex
    Protected *pCluster.TIQCCluster, *pNeuron.TIQCND, *pIn.TVecIQC

    For c = 0 To *layer\numClusters - 1
      *pCluster = @*layer\clusters(c)
      If *pCluster\flags & #FLAG_MUTED
        *pCluster\out\re = 0.0 : *pCluster\out\im = 0.0 : *pCluster\rawMag = 0.0
        Continue
      EndIf

      sumRe  = *pCluster\bias\re
      sumIm  = *pCluster\bias\im
      endIdx = *pCluster\startIdx + *pCluster\count - 1

      For j = *pCluster\startIdx To endIdx
        *pNeuron = @*layer\neurons(j)
        If *pNeuron\flags & #FLAG_MUTED : Continue : EndIf

        env = 1.0
        If *pNeuron\invS2 > 0.0
          r2 = 0.0
          For b = 0 To blocks - 1
            *pIn = *inBlocks + b * SizeOf(TVecIQC)
            dx = *pIn\x - *pNeuron\center[b]\x
            dy = *pIn\y - *pNeuron\center[b]\y
            dz = *pIn\z - *pNeuron\center[b]\z
            dw = *pIn\w - *pNeuron\center[b]\w
            r2 + dx * dx + dy * dy + dz * dz + dw * dw
          Next
          If r2 * *pNeuron\invS2 > 9.0 : Continue : EndIf
          env = Exp(-r2 * *pNeuron\invS2)
        EndIf

        If isCplx
          ComplexDotND(*inBlocks, @*pNeuron\dir, blocks, @dotRes)
          u     = dotRes\re
          uIm   = dotRes\im
          arg   = 2.0 * #PI * (*pNeuron\spec\f0 + *pNeuron\spec\fd * u) * u
          cVal  = Cos(arg) : sVal = Sin(arg)
          ; Amplitude-preserving complex phasor modulation: (u + i*uIm) * e^(i*arg)
          phiRe = u * cVal - uIm * sVal
          phiIm = u * sVal + uIm * cVal
        Else
          u = 0.0
          For b = 0 To blocks - 1
            *pIn = *inBlocks + b * SizeOf(TVecIQC)
            u + *pIn\x * *pNeuron\dir[b]\x + *pIn\y * *pNeuron\dir[b]\y + *pIn\z * *pNeuron\dir[b]\z + *pIn\w * *pNeuron\dir[b]\w
          Next
          arg   = 2.0 * #PI * (*pNeuron\spec\f0 + *pNeuron\spec\fd * u) * u
          phiRe = Cos(arg)
          phiIm = Sin(arg)
        EndIf

        *pNeuron\lastU   = u
        *pNeuron\lastArg = arg
        *pNeuron\lastEnv = env

        sumRe + env * (*pNeuron\spec\wRe * phiRe - *pNeuron\spec\wIm * phiIm)
        sumIm + env * (*pNeuron\spec\wRe * phiIm + *pNeuron\spec\wIm * phiRe)
      Next

      mag = Sqr(sumRe * sumRe + sumIm * sumIm)
      *pCluster\rawMag = mag

      ; Keep last layer linear for full dynamic range; soft-saturate hidden layers above 2.0
      If isLast Or mag <= 2.0
        *pCluster\out\re = sumRe
        *pCluster\out\im = sumIm
      Else
        scaleOut = 2.0 / mag
        *pCluster\out\re = sumRe * scaleOut
        *pCluster\out\im = sumIm * scaleOut
      EndIf
    Next

    For c = 0 To *layer\numClusters - 1 Step 2
      *layer\outBlocks(c >> 1)\x = *layer\clusters(c)\out\re
      *layer\outBlocks(c >> 1)\y = *layer\clusters(c)\out\im
      *layer\outBlocks(c >> 1)\z = *layer\clusters(c + 1)\out\re
      *layer\outBlocks(c >> 1)\w = *layer\clusters(c + 1)\out\im
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: BackwardLayer
  ; DESC: Analytical complex backpropagation through ModTanh, complex phasor
  ;       coupling, adaptive f0/invS2, and frequency-invariant direction steps
  ; VAR(*layer.TIQCLayer)           : Pointer to the layer structure
  ; VAR(*inBlocks.TVecIQC)          : Pointer to input blocks used in Forward
  ; VAR(*gradOutClusters.TComplex)  : Array of complex errors per output cluster
  ; VAR(lr.f)                       : Current learning rate
  ; VAR(trainDir.i)                 : #True to adapt N-D direction vectors
  ; RET: -
  ; ============================================================================
  Procedure BackwardLayer(*layer.TIQCLayer, *inBlocks.TVecIQC, *gradOut.TComplex, lr.f, trainDir.i = #True)
    Protected c.i, j.i, b.i, endIdx.i, blocks.i = *layer\inBlocks
    Protected isCplx.i = *layer\isComplexIn, isLast.i = *layer\isLastLayer
    Protected mag.f, scaleOut.f, dSumRe.f, dSumIm.f
    Protected u.f, uIm.f, arg.f, env.f, cVal.f, sVal.f, phiRe.f, phiIm.f
    Protected wRe.f, wIm.f, dPhiRe.f, dPhiIm.f, dArg.f, dEnv.f, du.f, duIm.f
    Protected stepLr.f, freqNorm.f, dx.f, dy.f, dz.f, dw.f
    Protected dotRes.TComplex
    Protected *pCluster.TIQCCluster, *pNeuron.TIQCND, *pIn.TVecIQC, *pGrad.TComplex

    For b = 0 To blocks - 1
      *layer\gradInBlocks(b)\x = 0.0 : *layer\gradInBlocks(b)\y = 0.0
      *layer\gradInBlocks(b)\z = 0.0 : *layer\gradInBlocks(b)\w = 0.0
    Next

    For c = 0 To *layer\numClusters - 1
      *pCluster = @*layer\clusters(c)
      If *pCluster\flags & #FLAG_MUTED : Continue : EndIf

      *pGrad = *gradOut + c * SizeOf(TComplex)
      mag    = *pCluster\rawMag

      If isLast Or mag <= 2.0
        dSumRe = *pGrad\re
        dSumIm = *pGrad\im
      Else
        scaleOut = 2.0 / mag
        dSumRe = *pGrad\re * scaleOut
        dSumIm = *pGrad\im * scaleOut
      EndIf

      If Not (*pCluster\flags & #FLAG_LOCKED)
        *pCluster\bias\re - lr * dSumRe
        *pCluster\bias\im - lr * dSumIm
      EndIf

      endIdx = *pCluster\startIdx + *pCluster\count - 1
      For j = *pCluster\startIdx To endIdx
        *pNeuron = @*layer\neurons(j)
        If (*pNeuron\flags & #FLAG_MUTED) Or (*pNeuron\flags & #FLAG_LOCKED) : Continue : EndIf

        env = *pNeuron\lastEnv
        If env < 0.001 : Continue : EndIf

        u     = *pNeuron\lastU
        arg   = *pNeuron\lastArg
        cVal  = Cos(arg) : sVal = Sin(arg)
        phiRe = cVal : phiIm = sVal
        uIm   = 0.0

        If isCplx
          ComplexDotND(*inBlocks, @*pNeuron\dir, blocks, @dotRes)
          uIm   = dotRes\im
          phiRe = u * cVal - uIm * sVal
          phiIm = u * sVal + uIm * cVal
        EndIf

        wRe    = *pNeuron\spec\wRe
        wIm    = *pNeuron\spec\wIm
        stepLr = lr * *pNeuron\lrScale

        ; Update linear I/Q weights
        *pNeuron\spec\wRe - stepLr * env * (dSumRe * phiRe + dSumIm * phiIm)
        *pNeuron\spec\wIm - stepLr * env * (dSumIm * phiRe - dSumRe * phiIm)

        ; Gradient w.r.t. complex basis wave phi = phiRe + i*phiIm
        dPhiRe = env * (dSumRe * wRe + dSumIm * wIm)
        dPhiIm = env * (dSumIm * wRe - dSumRe * wIm)

        ; Phase gradient dArg & gentle chirp fd
        dArg = (dPhiIm * phiRe - dPhiRe * phiIm)
        *pNeuron\spec\fd - stepLr * 0.02 * dArg * 2.0 * #PI * u * u
        If *pNeuron\spec\fd > 3.0 : *pNeuron\spec\fd = 3.0 : ElseIf *pNeuron\spec\fd < -3.0 : *pNeuron\spec\fd = -3.0 : EndIf

        freqNorm = 1.0 / (1.0 + 2.0 * #PI * *pNeuron\spec\f0)
        du = dArg * 2.0 * #PI * (*pNeuron\spec\f0 + 2.0 * *pNeuron\spec\fd * u) * freqNorm

        If isCplx
          ; Exact derivative of (u + i*uIm) * (cVal + i*sVal) w.r.t. u and uIm
          du   + (dPhiRe * cVal + dPhiIm * sVal)
          duIm = (dPhiIm * cVal - dPhiRe * sVal)

          For b = 0 To blocks - 1
            *pIn = *inBlocks + b * SizeOf(TVecIQC)
            *layer\gradInBlocks(b)\x + (du * *pNeuron\dir[b]\x - duIm * *pNeuron\dir[b]\y)
            *layer\gradInBlocks(b)\y + (du * *pNeuron\dir[b]\y + duIm * *pNeuron\dir[b]\x)
            *layer\gradInBlocks(b)\z + (du * *pNeuron\dir[b]\z - duIm * *pNeuron\dir[b]\w)
            *layer\gradInBlocks(b)\w + (du * *pNeuron\dir[b]\w + duIm * *pNeuron\dir[b]\z)
            If trainDir
              *pNeuron\dir[b]\x - stepLr * 0.12 * (du * *pIn\x + duIm * *pIn\y)
              *pNeuron\dir[b]\y - stepLr * 0.12 * (du * *pIn\y - duIm * *pIn\x)
              *pNeuron\dir[b]\z - stepLr * 0.12 * (du * *pIn\z + duIm * *pIn\w)
              *pNeuron\dir[b]\w - stepLr * 0.12 * (du * *pIn\w - duIm * *pIn\z)
            EndIf
          Next
          If trainDir : NormalizeComplexND(@*pNeuron\dir, blocks) : EndIf
        Else
          For b = 0 To blocks - 1
            *pIn = *inBlocks + b * SizeOf(TVecIQC)
            *layer\gradInBlocks(b)\x + du * *pNeuron\dir[b]\x
            *layer\gradInBlocks(b)\y + du * *pNeuron\dir[b]\y
            *layer\gradInBlocks(b)\z + du * *pNeuron\dir[b]\z
            *layer\gradInBlocks(b)\w + du * *pNeuron\dir[b]\w
            If trainDir
              *pNeuron\dir[b]\x - stepLr * 0.65 * du * *pIn\x
              *pNeuron\dir[b]\y - stepLr * 0.65 * du * *pIn\y
              *pNeuron\dir[b]\z - stepLr * 0.65 * du * *pIn\z
              *pNeuron\dir[b]\w - stepLr * 0.65 * du * *pIn\w
            EndIf
          Next
          If trainDir : NormalizeComplexND(@*pNeuron\dir, blocks) : EndIf
        EndIf

       ; Gabor center position update (corrected sign & stronger step)
        If *pNeuron\invS2 > 0.0
          dEnv = (dSumRe * (wRe * phiRe - wIm * phiIm) + dSumIm * (wRe * phiIm + wIm * phiRe)) * env
          For b = 0 To blocks - 1
            *pIn = *inBlocks + b * SizeOf(TVecIQC)
            dx = *pIn\x - *pNeuron\center[b]\x
            dy = *pIn\y - *pNeuron\center[b]\y
            dz = *pIn\z - *pNeuron\center[b]\z
            dw = *pIn\w - *pNeuron\center[b]\w

            *pNeuron\center[b]\x = *pNeuron\center[b]\x - (stepLr * 0.65 * dEnv * 2.0 * dx * *pNeuron\invS2)
            *pNeuron\center[b]\y = *pNeuron\center[b]\y - (stepLr * 0.65 * dEnv * 2.0 * dy * *pNeuron\invS2)
            If *layer\inDims > 2
              *pNeuron\center[b]\z = *pNeuron\center[b]\z - (stepLr * 0.65 * dEnv * 2.0 * dz * *pNeuron\invS2)
              *pNeuron\center[b]\w = *pNeuron\center[b]\w - (stepLr * 0.65 * dEnv * 2.0 * dw * *pNeuron\invS2)
            EndIf
          Next
        EndIf
      Next
    Next
  EndProcedure
 
  ; ============================================================================
  ; NAME: InitDeepNet
  ; DESC: Initializes a multi-layer complex spectral network (TIQCDeepNet)
  ;       with progressive frequency scaling for stable 3+ layer phase composition
  ; VAR(*deep.TIQCDeepNet)  : Pointer to the deep network structure
  ; VAR(numLayers.i)        : Number of stacked complex layers (>= 1)
  ; VAR(inDims.i)           : Input dimensionality for Layer 0 (k * 4)
  ; VAR(neuronsPerLayer.i)  : Number of TIQCND neurons per layer
  ; VAR(clustersPerLayer.i) : Number of output clusters per layer (even, >= 2)
  ; VAR(mode.i)             : #MODE_PLANAR or #MODE_GABOR
  ; RET: -
  ; ============================================================================
  ;neu
  Procedure InitDeepNet(*deep.TIQCDeepNet, numLayers.i, inDims.i, neuronsPerLayer.i = 64, clustersPerLayer.i = 8, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3)
    Protected l.i, c.i, currInDims.i = inDims
    Protected fMaxUpper.f, isLast.i

    If numLayers < 1 : numLayers = 1 : EndIf
    If numLayers > #IQC_MAX_LAYERS : numLayers = #IQC_MAX_LAYERS : EndIf
    If clustersPerLayer < 2 : clustersPerLayer = 2 : EndIf
    If clustersPerLayer & 1 : clustersPerLayer + 1 : EndIf

    *deep\numLayers     = numLayers
    *deep\epochsTrained = 0
    *deep\trainTimeMs   = 0.0
    *deep\outB\re       = 0.0
    *deep\outB\im       = 0.0
    *deep\outB_UV\re    = 0.0
    *deep\outB_UV\im    = 0.0

    Dim *deep\layers(numLayers - 1)
    Dim *deep\readoutW(clustersPerLayer - 1)
    Dim *deep\readoutW_UV(clustersPerLayer - 1)

    For l = 0 To numLayers - 1
      isLast = Bool(l = numLayers - 1)
      If l = 0
        InitLayer(@*deep\layers(l), currInDims, neuronsPerLayer, clustersPerLayer, mode, fMin, fMax, #False, isLast)
      Else
        fMaxUpper = (fMax * 0.30) / Sqr(l)
        If fMaxUpper < 1.5 : fMaxUpper = 1.5 : EndIf
        InitLayer(@*deep\layers(l), currInDims, neuronsPerLayer, clustersPerLayer, #MODE_PLANAR, 0.1, fMaxUpper, #True, isLast)
      EndIf
      currInDims = clustersPerLayer * 2
    Next

    For c = 0 To clustersPerLayer - 1
      *deep\readoutW(c)\re    = _RandUniform(-0.15, 0.15)
      *deep\readoutW(c)\im    = _RandUniform(-0.15, 0.15)
      *deep\readoutW_UV(c)\re = _RandUniform(-0.15, 0.15)
      *deep\readoutW_UV(c)\im = _RandUniform(-0.15, 0.15)
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: ForwardDeepNet
  ; DESC: Propagates packed 4D input blocks forward through all complex layers
  ;       with complex residual phasor connections from Layer 0 to deeper layers
  ; VAR(*deep.TIQCDeepNet) : Pointer to the deep network structure
  ; VAR(*inBlocks.TVecIQC) : Pointer to packed input TVecIQC blocks
  ; VAR(*out.TComplex)     : Pointer receiving the final complex phasor
  ; RET: -
  ; ============================================================================
  Procedure ForwardDeepNet(*deep.TIQCDeepNet, *inBlocks.TVecIQC, *out.TComplex)
    Protected l.i, c.i, lastL.i = *deep\numLayers - 1
    Protected sumRe.f = *deep\outB\re
    Protected sumIm.f = *deep\outB\im
    Protected skipGain.f = 0.5
    Protected *pCluster.TIQCCluster, *pSkipCluster.TIQCCluster
    Protected *pOutPair.TComplexPair

    ; Layer 0 processes external input blocks (base spectral representation)
    ForwardLayer(@*deep\layers(0), *inBlocks)

    ; Deeper layers receive preceding layer's outBlocks + Residual Phasor from Layer 0
    For l = 1 To lastL
      ForwardLayer(@*deep\layers(l), @*deep\layers(l - 1)\outBlocks(0))

      ; Complex Residual Interference: z_total(l) = z(l) + skipGain * z(0)
      For c = 0 To *deep\layers(l)\numClusters - 1
        If c < *deep\layers(0)\numClusters
          *pCluster     = @*deep\layers(l)\clusters(c)
          *pSkipCluster = @*deep\layers(0)\clusters(c)

          If Not (*pCluster\flags & #FLAG_MUTED) And Not (*pSkipCluster\flags & #FLAG_MUTED)
            *pCluster\out\re + skipGain * *pSkipCluster\out\re
            *pCluster\out\im + skipGain * *pSkipCluster\out\im

            ; Sync packed outBlocks so Layer l+1 receives the interfered phasor
            *pOutPair = @*deep\layers(l)\outBlocks(c >> 1)
            If (c & 1) = 0
              *pOutPair\c0\re = *pCluster\out\re
              *pOutPair\c0\im = *pCluster\out\im
            Else
              *pOutPair\c1\re = *pCluster\out\re
              *pOutPair\c1\im = *pCluster\out\im
            EndIf
          EndIf
        EndIf
      Next
    Next

    ; Complex linear readout from the final layer's cluster phasors
    For c = 0 To *deep\layers(lastL)\numClusters - 1
      *pCluster = @*deep\layers(lastL)\clusters(c)
      sumRe + (*pCluster\out\re * *deep\readoutW(c)\re - *pCluster\out\im * *deep\readoutW(c)\im)
      sumIm + (*pCluster\out\re * *deep\readoutW(c)\im + *pCluster\out\im * *deep\readoutW(c)\re)
    Next

    *out\re = sumRe
    *out\im = sumIm
  EndProcedure

  ; ============================================================================
  ; NAME: TrainDeepNet
  ; DESC: Trains a multi-layer complex TIQCDeepNet end-to-end on AICore::TDataND
  ;       with residual skip-gradient routing from all deeper layers to Layer 0
  ; VAR(*deep.TIQCDeepNet)            : Pointer to the deep network structure
  ; VAR(*ds.AICore::TDataND)          : Pointer to the N-D training dataset
  ; VAR(epochs.i)                     : Number of training epochs
  ; VAR(lr.f)                         : Initial learning rate
  ; VAR(trainDir.i)                   : #True to adapt N-D direction vectors
  ; VAR(lrEnd.f)                      : Final learning rate (if > 0)
  ; VAR(*callback.ProtoTrainCallback) : Optional progress callback (#Null = off)
  ; RET: -
  ; ============================================================================
; ============================================================================
   Procedure TrainDeepNet(*deep.TIQCDeepNet, *ds.AICore::TDataND, epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0, *callback.ProtoTrainCallback = #Null)
    Protected ep.i, i.i, l.i, c.i, d.i, b.i, baseIdx.i
    Protected lastL.i = *deep\numLayers - 1
    Protected dims.i = *ds\dims
    Protected inBlocks0.i = *deep\layers(0)\inBlocks
    Protected clusters0.i = *deep\layers(0)\numClusters
    Protected lastClusters.i = *deep\layers(lastL)\numClusters
    Protected errRe.f, epMSE.f, cRe.f, cIm.f, wRe.f, wIm.f, layerLr.f
    Protected skipGain.f = 0.5
    Protected zOut.TComplex
    Protected currLr.f = lr, decayFactor.f = 1.0
    Protected tStart.q = ElapsedMilliseconds()
    Protected tLastCb.q = tStart
    Protected *pGradPair.TComplexPair

    Dim xPacked.TVecIQC(inBlocks0 - 1)
    Dim gradLast.TComplex(lastClusters - 1)
    Dim gradLayer0.TComplex(clusters0 - 1)

    If lrEnd > 0.0 And lrEnd < lr And epochs > 1
      decayFactor = Pow(lrEnd / lr, 1.0 / (epochs - 1.0))
    EndIf

    For ep = 1 To epochs
      epMSE = 0.0
      For i = 0 To *ds\samples - 1
        baseIdx = i * dims
        For b = 0 To inBlocks0 - 1
          xPacked(b)\x = 0.0 : xPacked(b)\y = 0.0 : xPacked(b)\z = 0.0 : xPacked(b)\w = 0.0
        Next
        For d = 0 To dims - 1
          If (d >> 2) < inBlocks0
            Select d & 3
              Case 0 : xPacked(d >> 2)\x = *ds\X(baseIdx + d)
              Case 1 : xPacked(d >> 2)\y = *ds\X(baseIdx + d)
              Case 2 : xPacked(d >> 2)\z = *ds\X(baseIdx + d)
              Case 3 : xPacked(d >> 2)\w = *ds\X(baseIdx + d)
            EndSelect
          EndIf
        Next

        ForwardDeepNet(*deep, @xPacked(0), @zOut)
        errRe = zOut\re - *ds\Target(i)
        epMSE + (errRe * errRe)

        *deep\outB\re - currLr * errRe

        For c = 0 To lastClusters - 1
          cRe = *deep\layers(lastL)\clusters(c)\out\re
          cIm = *deep\layers(lastL)\clusters(c)\out\im
          wRe = *deep\readoutW(c)\re
          wIm = *deep\readoutW(c)\im

          gradLast(c)\re = errRe * wRe
          gradLast(c)\im = -errRe * wIm

          *deep\readoutW(c)\re - currLr * errRe * cRe
          *deep\readoutW(c)\im + currLr * errRe * cIm
        Next

        If lastL = 0
          BackwardLayer(@*deep\layers(0), @xPacked(0), @gradLast(0), currLr, trainDir)
        Else
          For c = 0 To clusters0 - 1
            gradLayer0(c)\re = 0.0
            gradLayer0(c)\im = 0.0
            If c < lastClusters
              gradLayer0(c)\re + skipGain * gradLast(c)\re
              gradLayer0(c)\im + skipGain * gradLast(c)\im
            EndIf
          Next

          BackwardLayer(@*deep\layers(lastL), @*deep\layers(lastL - 1)\outBlocks(0), @gradLast(0), currLr, trainDir)

          For l = lastL - 1 To 1 Step -1
            For c = 0 To clusters0 - 1
              If c < *deep\layers(l)\numClusters
                *pGradPair = @*deep\layers(l + 1)\gradInBlocks(c >> 1)
                If (c & 1) = 0
                  gradLayer0(c)\re + skipGain * *pGradPair\c0\re
                  gradLayer0(c)\im + skipGain * *pGradPair\c0\im
                Else
                  gradLayer0(c)\re + skipGain * *pGradPair\c1\re
                  gradLayer0(c)\im + skipGain * *pGradPair\c1\im
                EndIf
              EndIf
            Next

            layerLr = currLr * Pow(0.65, lastL - l)
            BackwardLayer(@*deep\layers(l), @*deep\layers(l - 1)\outBlocks(0), @*deep\layers(l + 1)\gradInBlocks(0), layerLr, trainDir)
          Next

          For c = 0 To clusters0 - 1
            *pGradPair = @*deep\layers(1)\gradInBlocks(c >> 1)
            If (c & 1) = 0
              gradLayer0(c)\re + *pGradPair\c0\re
              gradLayer0(c)\im + *pGradPair\c0\im
            Else
              gradLayer0(c)\re + *pGradPair\c1\re
              gradLayer0(c)\im + *pGradPair\c1\im
            EndIf
          Next

          layerLr = currLr * Pow(0.65, lastL)
          BackwardLayer(@*deep\layers(0), @xPacked(0), @gradLayer0(0), layerLr, trainDir)
        EndIf
      Next

      *deep\epochsTrained + 1
      currLr * decayFactor

      If *callback And ((ElapsedMilliseconds() - tLastCb >= 80) Or ep = epochs)
        tLastCb = ElapsedMilliseconds()
        If *callback(ep, epochs, epMSE / *ds\samples) = #False
          Break
        EndIf
      EndIf
    Next

    *deep\trainTimeMs + (ElapsedMilliseconds() - tStart)
  EndProcedure

  ; ============================================================================
  ; NAME: InitDeepNetColor
  ; DESC: Initializes a multi-layer complex spectral network with dual readout
  ;       (Luminance Y + Complex Chrominance Phasor U + i*V)
  ; VAR(*deep.TIQCDeepNet)  : Pointer to the deep network structure
  ; VAR(numLayers.i)        : Number of stacked complex layers (>= 1)
  ; VAR(inDims.i)           : Input dimensionality for Layer 0 (k * 4)
  ; VAR(neuronsPerLayer.i)  : Number of TIQCND neurons per layer
  ; VAR(clustersPerLayer.i) : Number of output clusters per layer (even, >= 2)
  ; VAR(mode.i)             : #MODE_PLANAR or #MODE_GABOR
  ; RET: -
  ; ============================================================================
 Procedure InitDeepNetColor(*deep.TIQCDeepNet, numLayers.i, inDims.i, neuronsPerLayer.i = 64, clustersPerLayer.i = 8, mode.i = #MODE_GABOR, fMin.f = 0.0, fMax.f = 14.3)
    Protected c.i
    InitDeepNet(*deep, numLayers, inDims, neuronsPerLayer, clustersPerLayer, mode, fMin, fMax)

    *deep\outB_UV\re = 0.0
    *deep\outB_UV\im = 0.0
    Dim *deep\readoutW_UV(*deep\layers(numLayers - 1)\numClusters - 1)

    For c = 0 To *deep\layers(numLayers - 1)\numClusters - 1
      *deep\readoutW_UV(c)\re = _RandUniform(-0.15, 0.15)
      *deep\readoutW_UV(c)\im = _RandUniform(-0.15, 0.15)
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: ForwardDeepNetColor
  ; DESC: Evaluates all complex layers and computes both Luminance (zY\re) and
  ;       Complex Chrominance Phasor (zUV\re = U, zUV\im = V)
  ; VAR(*deep.TIQCDeepNet) : Pointer to the deep network structure
  ; VAR(*inBlocks.TVecIQC) : Pointer to packed input TVecIQC blocks
  ; VAR(*outY.TComplex)    : Pointer receiving Luminance phasor (Y = outY\re)
  ; VAR(*outUV.TComplex)   : Pointer receiving Chrominance phasor (U + i*V)
  ; RET: -
  ; ============================================================================
  Procedure ForwardDeepNetColor(*deep.TIQCDeepNet, *inBlocks.TVecIQC, *outY.TComplex, *outUV.TComplex)
    Protected c.i, lastL.i = *deep\numLayers - 1
    Protected sumU.f = *deep\outB_UV\re
    Protected sumV.f = *deep\outB_UV\im
    Protected *pCluster.TIQCCluster

    ; Propagate through all layers (including Layer 0 residual phasor interference)
    ForwardDeepNet(*deep, *inBlocks, *outY)

    ; Complex linear readout for Chrominance Phasor C = U + i*V
    For c = 0 To *deep\layers(lastL)\numClusters - 1
      *pCluster = @*deep\layers(lastL)\clusters(c)
      sumU + (*pCluster\out\re * *deep\readoutW_UV(c)\re - *pCluster\out\im * *deep\readoutW_UV(c)\im)
      sumV + (*pCluster\out\re * *deep\readoutW_UV(c)\im + *pCluster\out\im * *deep\readoutW_UV(c)\re)
    Next

    *outUV\re = sumU
    *outUV\im = sumV
  EndProcedure

  ; ============================================================================
  ; NAME: TrainDeepNetColor
  ; DESC: Trains a multi-layer complex TIQCDeepNet end-to-end on YUV color data
  ;       (Luminance Y + Complex Chrominance Phasor U + i*V)
  ; VAR(*deep.TIQCDeepNet)            : Pointer to the deep network structure
  ; VAR(*dsX.AICore::TDataND)         : Pointer to input coordinates (X) and Y targets
  ; VAR(*targetU.Float)               : Array of target U chrominance values
  ; VAR(*targetV.Float)               : Array of target V chrominance values
  ; VAR(epochs.i)                     : Number of training epochs
  ; VAR(lr.f)                         : Initial learning rate
  ; VAR(trainDir.i)                   : #True to adapt N-D direction vectors
  ; VAR(lrEnd.f)                      : Final learning rate (if > 0)
  ; VAR(*callback.ProtoTrainCallback) : Optional progress callback (#Null = off)
  ; RET: -
  ; ============================================================================
  Procedure TrainDeepNetColor(*deep.TIQCDeepNet, *dsX.AICore::TDataND, Array targetU.f(1), Array targetV.f(1), epochs.i = 150, lr.f = 0.01, trainDir.i = #True, lrEnd.f = -1.0, *callback.ProtoTrainCallback = #Null)
    Protected ep.i, i.i, l.i, c.i, d.i, b.i, baseIdx.i
    Protected lastL.i = *deep\numLayers - 1
    Protected dims.i = *dsX\dims
    Protected inBlocks0.i = *deep\layers(0)\inBlocks
    Protected clusters0.i = *deep\layers(0)\numClusters
    Protected lastClusters.i = *deep\layers(lastL)\numClusters
    Protected errY.f, errU.f, errV.f, epMSE.f, cRe.f, cIm.f, wRe.f, wIm.f, layerLr.f
    Protected skipGain.f = 0.5
    Protected zY.TComplex, zUV.TComplex
    Protected currLr.f = lr, decayFactor.f = 1.0
    Protected tStart.q = ElapsedMilliseconds()
    Protected tLastCb.q = tStart
    Protected *pGradPair.TComplexPair

    Dim xPacked.TVecIQC(inBlocks0 - 1)
    Dim gradLast.TComplex(lastClusters - 1)
    Dim gradLayer0.TComplex(clusters0 - 1)

    If lrEnd > 0.0 And lrEnd < lr And epochs > 1
      decayFactor = Pow(lrEnd / lr, 1.0 / (epochs - 1.0))
    EndIf

    For ep = 1 To epochs
      epMSE = 0.0
      For i = 0 To *dsX\samples - 1
        baseIdx = i * dims
        For b = 0 To inBlocks0 - 1
          xPacked(b)\x = 0.0 : xPacked(b)\y = 0.0 : xPacked(b)\z = 0.0 : xPacked(b)\w = 0.0
        Next
        For d = 0 To dims - 1
          If (d >> 2) < inBlocks0
            Select d & 3
              Case 0 : xPacked(d >> 2)\x = *dsX\X(baseIdx + d)
              Case 1 : xPacked(d >> 2)\y = *dsX\X(baseIdx + d)
              Case 2 : xPacked(d >> 2)\z = *dsX\X(baseIdx + d)
              Case 3 : xPacked(d >> 2)\w = *dsX\X(baseIdx + d)
            EndSelect
          EndIf
        Next

        ForwardDeepNetColor(*deep, @xPacked(0), @zY, @zUV)
        errY = zY\re  - *dsX\Target(i)
        errU = zUV\re - targetU(i)
        errV = zUV\im - targetV(i)
        epMSE + (errY * errY + errU * errU + errV * errV) / 3.0

        ; Update Y and complex U+iV readout biases
        *deep\outB\re    - currLr * errY
        *deep\outB_UV\re - currLr * errU
        *deep\outB_UV\im - currLr * errV

        For c = 0 To lastClusters - 1
          cRe = *deep\layers(lastL)\clusters(c)\out\re
          cIm = *deep\layers(lastL)\clusters(c)\out\im

          ; 1. Luminance Y gradient & weight update
          wRe = *deep\readoutW(c)\re
          wIm = *deep\readoutW(c)\im
          gradLast(c)\re = errY * wRe
          gradLast(c)\im = -errY * wIm
          *deep\readoutW(c)\re - currLr * errY * cRe
          *deep\readoutW(c)\im + currLr * errY * cIm

          ; 2. Complex Chrominance (U + i*V) gradient & complex weight update
          wRe = *deep\readoutW_UV(c)\re
          wIm = *deep\readoutW_UV(c)\im
          gradLast(c)\re + (errU * wRe + errV * wIm)
          gradLast(c)\im + (errV * wRe - errU * wIm)
          *deep\readoutW_UV(c)\re - currLr * (errU * cRe + errV * cIm)
          *deep\readoutW_UV(c)\im - currLr * (errV * cRe - errU * cIm)
        Next

        If lastL = 0
          BackwardLayer(@*deep\layers(0), @xPacked(0), @gradLast(0), currLr, trainDir)
        Else
          For c = 0 To clusters0 - 1
            gradLayer0(c)\re = 0.0
            gradLayer0(c)\im = 0.0
            If c < lastClusters
              gradLayer0(c)\re + skipGain * gradLast(c)\re
              gradLayer0(c)\im + skipGain * gradLast(c)\im
            EndIf
          Next

          BackwardLayer(@*deep\layers(lastL), @*deep\layers(lastL - 1)\outBlocks(0), @gradLast(0), currLr, trainDir)

          For l = lastL - 1 To 1 Step -1
            For c = 0 To clusters0 - 1
              If c < *deep\layers(l)\numClusters
                *pGradPair = @*deep\layers(l + 1)\gradInBlocks(c >> 1)
                If (c & 1) = 0
                  gradLayer0(c)\re + skipGain * *pGradPair\c0\re
                  gradLayer0(c)\im + skipGain * *pGradPair\c0\im
                Else
                  gradLayer0(c)\re + skipGain * *pGradPair\c1\re
                  gradLayer0(c)\im + skipGain * *pGradPair\c1\im
                EndIf
              EndIf
            Next

            layerLr = currLr * Pow(0.5, lastL - l)
            BackwardLayer(@*deep\layers(l), @*deep\layers(l - 1)\outBlocks(0), @*deep\layers(l + 1)\gradInBlocks(0), layerLr, trainDir)
          Next

          For c = 0 To clusters0 - 1
            *pGradPair = @*deep\layers(1)\gradInBlocks(c >> 1)
            If (c & 1) = 0
              gradLayer0(c)\re + *pGradPair\c0\re
              gradLayer0(c)\im + *pGradPair\c0\im
            Else
              gradLayer0(c)\re + *pGradPair\c1\re
              gradLayer0(c)\im + *pGradPair\c1\im
            EndIf
          Next

          layerLr = currLr * Pow(0.5, lastL)
          BackwardLayer(@*deep\layers(0), @xPacked(0), @gradLayer0(0), layerLr, trainDir)
        EndIf
      Next

      *deep\epochsTrained + 1
      currLr * decayFactor

      If *callback And ((ElapsedMilliseconds() - tLastCb >= 80) Or ep = epochs)
        tLastCb = ElapsedMilliseconds()
        If *callback(ep, epochs, epMSE / *dsX\samples) = #False
          Break
        EndIf
      EndIf
    Next

    *deep\trainTimeMs + (ElapsedMilliseconds() - tStart)
  EndProcedure
     
  ; ============================================================================
  ; NAME: EvaluateMSE_DeepNet
  ; DESC: Evaluates Mean Squared Error of the multi-layer complex network
  ; VAR(*deep.TIQCDeepNet)  : Pointer to the deep network structure
  ; VAR(*ds.AICore::TDataND): Pointer to the N-D dataset
  ; RET: Mean Squared Error (Float)
  ; ============================================================================
  Procedure.f EvaluateMSE_DeepNet(*deep.TIQCDeepNet, *ds.AICore::TDataND)
    Protected i.i, d.i, b.i, baseIdx.i, dims.i = *ds\dims
    Protected inBlocks0.i = *deep\layers(0)\inBlocks
    Protected diff.f, mse.f = 0.0, zOut.TComplex
    Dim xPacked.TVecIQC(inBlocks0 - 1)

    For i = 0 To *ds\samples - 1
      baseIdx = i * dims
      For b = 0 To inBlocks0 - 1
        xPacked(b)\x = 0.0 : xPacked(b)\y = 0.0 : xPacked(b)\z = 0.0 : xPacked(b)\w = 0.0
      Next
      For d = 0 To dims - 1
        If (d >> 2) < inBlocks0
          Select d & 3
            Case 0 : xPacked(d >> 2)\x = *ds\X(baseIdx + d)
            Case 1 : xPacked(d >> 2)\y = *ds\X(baseIdx + d)
            Case 2 : xPacked(d >> 2)\z = *ds\X(baseIdx + d)
            Case 3 : xPacked(d >> 2)\w = *ds\X(baseIdx + d)
          EndSelect
        EndIf
      Next
      ForwardDeepNet(*deep, @xPacked(0), @zOut)
      diff = zOut\re - *ds\Target(i)
      mse + diff * diff
    Next
    ProcedureReturn mse / *ds\samples
  EndProcedure

EndModule

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 1221
; FirstLine = 1190
; Folding = ------
; Optimizer
; EnableXP
; DPIAware