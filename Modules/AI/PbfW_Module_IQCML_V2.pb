; ============================================================================
; MODULE:    PbfW_Module_IQCML.pb
; AUTHOR:    S.Maag
; COAUTHOR:  AI Assistant Google Gemini
; DATE:      2026/12/26
; VERSION :  0.50  Developer Version
; LICENSE:   MIT / Open Source
;
; TITLE:     Dual-Mode Phase-Coherent Chirp-Gabor Neural Network v2 (SoA / AVX2)
;            with Block-Diagonal Sub-Band Isolation (Crosstalk Protection)
;
; PURPOSE:  Extends the Phase-Coherent Chirp-Gabor architecture with orthogonal
;           Block-Diagonal Sub-Band Isolation (subBandMode = #True):
;           preventing inter-cluster crosstalk when projecting oscillator
;           clusters back into the residual stream (analogous to OFDM guard
;           bands and 98% biological regulatory phase-timing isolation).
;
; KEY FEATURES:
;   - Dual-Mode Stream Architecture (Runtime Switchable):
;       * #IQCML_Mode_PhaseCoherent (0): Full complex stream (Re + i*Im) with
;         cross-cell phase interference I_c = A_c * conj(A_{next}) across layers.
;       * #IQCML_Mode_Envelope (1): Phase-invariant unit-phasor demodulation,
;         beat energy, and centered amplitude envelope (tanh(|z|) - 0.5).
;   - Block-Diagonal Sub-Band Isolation (subBandMode = #True / #False):
;       * Isolates each frequency cluster onto its own orthogonal dModel sub-band,
;         eliminating cross-domain crosstalk and reducing projection MACs by
;         (1 - 1/numClusters) (e.g. 75% fewer projection ops at 4 clusters).
;       * Intra-cluster circular cross-cell interference I_c = A_c * conj(A_{next})
;         keeps phase boundaries strictly confined within each sub-band.
;   - Hierarchical Frequency Bands:
;       * Layer 0: High carrier frequencies (0.15..1.95 rad/step), fast decay
;         (0.65..0.92) for local syntax, brackets, and rapid transitions.
;       * Layer 1+: Low carrier frequencies (0.005..0.355 rad/step), slow decay
;         (0.92..0.994) with cross-channel routing (c + l * 7) % dModel.
;   - Direct Complex Signal Interface (StepIQCMLComplex / TrainComplexSequenceIQCML)
;     for continuous FFT / Hilbert / I-Q frames without byte embeddings.
;   - Live Cluster Surgery (MuteClusterIQCML) via branchless SIMD activeMask.
;   - Self-contained binary serialization v4 (SaveModel / LoadModel, backward-compatible with v3).
;   - Exact Wirtinger T-BPTT & 256-bit AVX2 C-Backend SIMD intrinsics.
;   - Exact Wirtinger T-BPTT & 256-bit AVX2 C-Backend SIMD intrinsics.
; ===========================================================================
; ChangeLog:
;{
; 2026/12/26  S.Maag & AI Assistant (Google Gemini):
;   - Added Block-Diagonal Sub-Band Isolation (subBandMode = #True / #False) to
;     prevent inter-cluster crosstalk when projecting oscillator clusters back
;     into the residual stream (OFDM-style orthogonal sub-band separation).
;   - Restricted cross-cell phase interference I_c = Act[c] * conj(Act[next]) to
;     circular intra-cluster boundaries when subBandMode is enabled, preventing
;     phase bleed across cluster edges.
;   - Updated StepLayerSoA, BackwardLayerSoA, and AVX2 dot/MAC slice offsets to
;     process only active sub-band blocks, reducing projection MAC operations by
;     (1 - 1/numClusters) (75% reduction at 4 clusters) and speeding up training.
;   - Extended VerifyGradientsIQCML to validate analytical Wirtinger gradients in
;     block-diagonal sub-band mode.
;   - Upgraded binary serialization format (SaveModel / LoadModel) to Version 4
;     (storing subBandMode while maintaining backward compatibility with v3).
;   - Added A/B Showcase benchmark comparing Dense (0) vs. Sub-Band Isolated (1)
;     execution, confirming 100% unseen-identifier generalization ("CalcAvg") at
;     75% fewer projection parameters.
;}
; ============================================================================

; EMPIRICAL A/B BENCHMARK: SUB-BAND ISOLATION (dModel=48, 2x128 Oscillator Cells, 4 Clusters):

;   - Note on Architecture: Both modes use the exact same 2x128 oscillator neurons.
;     Sub-band isolation reduces only the projection/interference wiring weights
;     (synapses) between clusters and the residual stream by 75% (from 48x128 = 6.144
;     dense connections per matrix down to 4x(12x32) = 1.536 block-diagonal connections).

;   - subBandMode = 0 (Dense Full Wiring, 6,144 complex proj/inter weights/matrix):
;       * Epoch 040: Loss 0.0247 ( 5,515 ms)
;       * Epoch 080: Loss 0.0062 ( 9,328 ms)
;       * Epoch 120: Loss 0.0019 (12,905 ms)

;   - subBandMode = 1 (Block-Diagonal Sub-Band Isolation, same 2x128 cells, 1,536 active weights/matrix -> -75% wiring):
;       * Epoch 040: Loss 0.1444 ( 5,213 ms)
;       * Epoch 080: Loss 0.0236 ( 8,256 ms)
;       * Epoch 120: Loss 0.0104 (11,043 ms) -> ~14% faster AVX2 execution
;       * Generalization (unseen "CalcAvg"): 100% exact PureBasic code output
;         (reconstructs "(a + b) * 0.5" cleanly without cross-domain bleed)
;       * Live Sub-Band Surgery (Layer 0 Cluster 0 muted): Confirms strict physical
;         band localization—muting Sub-Band 0 cleanly removes local syntax carrier
;         waves without fallback redundancy from isolated bands 1..3.

;   - Conclusion: Keeping all 2x128 oscillator neurons active while isolating their
;     output wiring into orthogonal sub-bands eliminates 75% of projection/interference
;     synapses, accelerates AVX2 execution by ~14%, and prevents inter-cluster crosstalk
;     with zero loss in unseen-identifier generalization.

EnableExplicit

CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
  XIncludeFile "PbFw_HeaderSection_C_IQCML.pbi"
CompilerEndIf

DeclareModule IQCML
  EnableExplicit
  
  ; ==========================================================================
  ; Public Constants & Data Structures (32-Byte Aligned SoA Layout)
  ; ==========================================================================
  
  #IQCML_Mode_PhaseCoherent = 0  ; Full complex stream (Re + i*Im) across layers
  #IQCML_Mode_Envelope      = 1  ; Phase-invariant amplitude & envelope demodulation

  Structure TIQCCluster
    id.l
    cellStart.l
    cellCount.l
    avgEnergy.f
    avgPhaseCoh.f     ; Kuramoto phase coherence order parameter [0.0 .. 1.0]
    activeSteps.l
    muted.b
  EndStructure
  
  Structure pArray
    f.f[0]  
  EndStructure

  Structure TIQCMLLayerSoA
    layerIdx.l
    dModel.l
    numCells.l
    numClusters.l
    streamMode.l
    subBandMode.l     ; #True = Block-diagonal sub-band isolation, #False = Dense full projection
    stepIdx.l
  
    ; --- Oscillator Parameters ---
    *f0.pArray
    *fd.pArray
    *thetaDecay.pArray
    *gainRe.pArray
    *gainIm.pArray
    *inChan.pArray
    *clusterId.pArray
    *activeMask.pArray
  
    ; --- Runtime Complex States ---
    *zRe.pArray
    *zIm.pArray
    *rotRe.pArray
    *rotIm.pArray
    *cellInRe.pArray
    *cellInIm.pArray
    *actRe.pArray
    *actIm.pArray
  
    ; --- Complex Residual Projection ---
    *projWRe.pArray
    *projWIm.pArray
    *projBRe.pArray
    *projBIm.pArray
  
    ; --- Gradients & Adam First/Second Moments ---
    *gF0.pArray
    *gFd.pArray
    *gDecay.pArray
    *gGainRe.pArray
    *gGainIm.pArray
    *gProjWRe.pArray
    *gProjWIm.pArray
    *gProjBRe.pArray
    *gProjBIm.pArray
    *mF0.pArray
    *vF0.pArray
    *mFd.pArray
    *vFd.pArray
    *mDecay.pArray
    *vDecay.pArray
    *mGainRe.pArray
    *vGainRe.pArray
    *mGainIm.pArray
    *vGainIm.pArray
    *mProjWRe.pArray
    *vProjWRe.pArray
    *mProjWIm.pArray
    *vProjWIm.pArray
    *mProjBRe.pArray
    *vProjBRe.pArray
    *mProjBIm.pArray
    *vProjBIm.pArray
  
    ; --- T-BPTT Sequence History ---
    *histInRe.pArray
    *histInIm.pArray
    *histRotRe.pArray
    *histRotIm.pArray
    *histZRe.pArray
    *histZIm.pArray
    *histActRe.pArray
    *histActIm.pArray
  
    ; --- Complex Cross-Cell Phase Interference ---
    *interRe.pArray
    *interIm.pArray
    *interWRe.pArray
    *interWIm.pArray
    *gInterWRe.pArray
    *gInterWIm.pArray
    *mInterWRe.pArray
    *vInterWRe.pArray
    *mInterWIm.pArray
    *vInterWIm.pArray
    *histInterRe.pArray
    *histInterIm.pArray
  
    ; --- Per-Cell Local Phase-Lock Demodulator ---
    *demodRe.pArray
    *demodIm.pArray
    *gDemodRe.pArray
    *gDemodIm.pArray
    *mDemodRe.pArray
    *vDemodRe.pArray
    *mDemodIm.pArray
    *vDemodIm.pArray
    *mixVal.pArray
    *histMixVal.pArray
  
    ; --- Envelope Channel & Projection ---
    *envVal.pArray
    *histEnvVal.pArray
    *envWRe.pArray
    *gEnvWRe.pArray
    *mEnvWRe.pArray
    *vEnvWRe.pArray
  
    Array clusters.TIQCCluster(0)
  EndStructure
  
    Structure TIQCMLNet
    vocabSize.l
    dModel.l
    numLayers.l
    cellsPerLayer.l
    clustersPerLayer.l
    maxSeqLen.l
    adamStep.l
    streamMode.l
    subBandMode.l         ; #True = Block-diagonal sub-band isolation
    learningRate.f
  
    ; --- Complex Byte Embeddings & Phase-Sensitive Readout ---
    *embedRe.pArray
    *embedIm.pArray
    *gEmbedRe.pArray
    *gEmbedIm.pArray
    *mEmbedRe.pArray
    *vEmbedRe.pArray
    *mEmbedIm.pArray
    *vEmbedIm.pArray
  
    *readoutWRe.pArray
    *readoutWIm.pArray
    *readoutB.pArray
    *gReadoutWRe.pArray
    *gReadoutWIm.pArray
    *gReadoutB.pArray
    *mReadoutWRe.pArray
    *vReadoutWRe.pArray
    *mReadoutWIm.pArray
    *vReadoutWIm.pArray
    *mReadoutB.pArray
    *vReadoutB.pArray
  
    ; --- Top Stream History & Forward Buffers ---
    *histTopRe.pArray
    *histTopIm.pArray
    *curVecRe.pArray
    *curVecIm.pArray
    *logits.pArray
    *probs.pArray
  
    Array layers.TIQCMLLayerSoA(0)
  EndStructure

  ; ==========================================================================
  ; Public API Declarations
  ; ==========================================================================
  Declare.i CreateIQCMLNet(dModel.i = 32, numLayers.i = 2, cellsPerLayer.i = 64, clustersPerLayer.i = 8, maxSeqLen.i = 64, learningRate.f = 0.002, streamMode.i = #IQCML_Mode_PhaseCoherent, subBandMode.i = #True)
  Declare   FreeIQCMLNet(*net.TIQCMLNet)
  Declare   ResetIQCMLState(*net.TIQCMLNet)
  Declare   StepIQCML(*net.TIQCMLNet, token.i, histIdx.i = -1)
  Declare.f TrainSequenceIQCML(*net.TIQCMLNet, *seqBytes, seqLen.i)
  Declare   UpdateIQCMLClusters(*net.TIQCMLNet, muteThreshold.f = 0.0)
  Declare.i SampleNextTokenIQCML(*net.TIQCMLNet, temperature.f = 0.8)
  Declare.i VerifyGradientsIQCML(eps.d = 1e-4, subBandMode.i = #True)
  
  Declare.f TrainTextIQCML(*net.TIQCMLNet, text$, lr.f = -1.0)
  Declare.s GenerateIQCML(*net.TIQCMLNet, prompt$, maxNewTokens.i = 120, temperature.f = 0.12, stopToken$ = "")
  Declare   MuteClusterIQCML(*net.TIQCMLNet, layerIdx.i, clusterIdx.i, muteState.i)
   
  ; Direct complex signal interface for FFT / Hilbert / I-Q frames
  Declare   StepIQCMLComplex(*net.TIQCMLNet, *inRe, *inIm, histIdx.i = -1, *outRe = 0, *outIm = 0)
  Declare.f TrainComplexSequenceIQCML(*net.TIQCMLNet, *seqRe, *seqIm, seqLen.i, lr.f = -1.0)
  
  Declare.i SaveModel(*net.TIQCMLNet, filePath$)
  Declare.i LoadModel(filePath$)

EndDeclareModule

Module IQCML
  EnableExplicit
  
  ; ============================================================================
  ; Internal Helpers: 32-Byte Aligned Memory & Parameter Initialization
  ; ============================================================================

  Procedure.i AllocAligned32(ByteSize.i)
    Protected rawPtr.i, alignedPtr.i
    If ByteSize <= 0 : ByteSize = 32 : EndIf
    rawPtr = AllocateMemory(ByteSize + 32 + SizeOf(Integer), #PB_Memory_NoClear)
    If rawPtr = 0 : ProcedureReturn 0 : EndIf
    alignedPtr = (rawPtr + SizeOf(Integer) + 31) & ~31
    PokeI(alignedPtr - SizeOf(Integer), rawPtr)
    FillMemory(alignedPtr, ByteSize, 0)
    ProcedureReturn alignedPtr
  EndProcedure

  Procedure FreeAligned32(*AlignedPtr)
    Protected rawPtr.i
    If *AlignedPtr
      rawPtr = PeekI(*AlignedPtr - SizeOf(Integer))
      If rawPtr : FreeMemory(rawPtr) : EndIf
    EndIf
  EndProcedure

  Procedure.i AlignUp8(Value.i)
    If Value <= 0 : ProcedureReturn 8 : EndIf
    ProcedureReturn (Value + 7) & ~7
  EndProcedure

  Procedure.f RandUniform(MinVal.f, MaxVal.f)
    ProcedureReturn MinVal + (MaxVal - MinVal) * (Random(1000000) / 1000000.0)
  EndProcedure
  
  ; ============================================================================
  ; Internal Helper: Evaluates Sequence Cross-Entropy Loss (Forward Only)
  ; ============================================================================
  Procedure.d EvalSequenceLoss(*net.TIQCMLNet, *seqBytes, seqLen.i)
    Protected maxT.i = seqLen - 1, t.i, tok.i, targetTok.i
    Protected totalLoss.d = 0.0, prob.d

    ResetIQCMLState(*net)
    For t = 0 To maxT - 1
      tok       = PeekA(*seqBytes + t)
      targetTok = PeekA(*seqBytes + t + 1)
      StepIQCML(*net, tok, -1)
      prob = PeekF(*net\probs + targetTok * 4)
      If prob < 1e-12 : prob = 1e-12 : EndIf
      totalLoss - Log(prob)
    Next
    ProcedureReturn totalLoss / maxT
  EndProcedure

  ; ============================================================================
  ; Internal Helper: Central Finite-Difference Check for a Single Float Parameter
  ; ============================================================================
  Procedure.i CheckSingleParamGrad(*net.TIQCMLNet, *seqBytes, seqLen.i, *paramPtr, anaGrad.f, label$, eps.d)
    Protected origVal.f = PeekF(*paramPtr)
    Protected lossPlus.d, lossMinus.d, numGrad.d, denom.d, relErr.d

    PokeF(*paramPtr, origVal + eps)
    lossPlus = EvalSequenceLoss(*net, *seqBytes, seqLen)

    PokeF(*paramPtr, origVal - eps)
    lossMinus = EvalSequenceLoss(*net, *seqBytes, seqLen)

    PokeF(*paramPtr, origVal)

    numGrad = (lossPlus - lossMinus) / (2.0 * eps)
    denom   = Abs(anaGrad)
    If Abs(numGrad) > denom : denom = Abs(numGrad) : EndIf
    If denom < 1e-4 : denom = 1e-4 : EndIf
    relErr = Abs(anaGrad - numGrad) / denom

    PrintN("  " + LSet(label$, 16) + " | Ana: " + RSet(StrF(anaGrad, 6), 10) +
           " | Num: " + RSet(StrF(numGrad, 6), 10) + " | RelErr: " + StrF(relErr * 100.0, 2) + "%")

    If relErr > 0.025 : ProcedureReturn #False : EndIf
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; Internal Helper: Replaces any NaN or Infinity values in a Float32 buffer
  ; ============================================================================
  Procedure.i SanitizeFloatBuffer(*buf, count.i, resetVal.f = 0.0)
    Protected i.i, val.f, hadNaN.i = #False
    If *buf = 0 Or count <= 0 : ProcedureReturn #False : EndIf

    For i = 0 To count - 1
      val = PeekF(*buf + i * 4)
      If IsNaN(val) Or IsInfinity(val)
        PokeF(*buf + i * 4, resetVal)
        hadNaN = #True
      EndIf
    Next
    ProcedureReturn hadNaN
  EndProcedure

  ; ============================================================================
  ; NAME: FreeIQCMLNet
  ; DESC: Releases all aligned SoA buffers, layer histories, Adam moments, and
  ; DESC: network structures associated with an IQCML instance.
  ; ============================================================================
  Procedure FreeIQCMLNet(*net.TIQCMLNet)
    Protected l.i
    If *net = 0 : ProcedureReturn : EndIf

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        FreeAligned32(\f0) : FreeAligned32(\fd) : FreeAligned32(\thetaDecay)
        FreeAligned32(\gainRe) : FreeAligned32(\gainIm)
        FreeAligned32(\inChan) : FreeAligned32(\clusterId) : FreeAligned32(\activeMask)
        FreeAligned32(\zRe) : FreeAligned32(\zIm)
        FreeAligned32(\rotRe) : FreeAligned32(\rotIm)
        FreeAligned32(\cellInRe) : FreeAligned32(\cellInIm)
        FreeAligned32(\actRe) : FreeAligned32(\actIm)
        FreeAligned32(\projWRe) : FreeAligned32(\projWIm)
        FreeAligned32(\projBRe) : FreeAligned32(\projBIm)
        FreeAligned32(\gF0) : FreeAligned32(\gFd) : FreeAligned32(\gDecay)
        FreeAligned32(\gGainRe) : FreeAligned32(\gGainIm)
        FreeAligned32(\gProjWRe) : FreeAligned32(\gProjWIm)
        FreeAligned32(\gProjBRe) : FreeAligned32(\gProjBIm)
        FreeAligned32(\mF0) : FreeAligned32(\vF0)
        FreeAligned32(\mFd) : FreeAligned32(\vFd)
        FreeAligned32(\mDecay) : FreeAligned32(\vDecay)
        FreeAligned32(\mGainRe) : FreeAligned32(\vGainRe)
        FreeAligned32(\mGainIm) : FreeAligned32(\vGainIm)
        FreeAligned32(\mProjWRe) : FreeAligned32(\vProjWRe)
        FreeAligned32(\mProjWIm) : FreeAligned32(\vProjWIm)
        FreeAligned32(\mProjBRe) : FreeAligned32(\vProjBRe)
        FreeAligned32(\mProjBIm) : FreeAligned32(\vProjBIm)
        FreeAligned32(\histInRe) : FreeAligned32(\histInIm)
        FreeAligned32(\histRotRe) : FreeAligned32(\histRotIm)
        FreeAligned32(\histZRe) : FreeAligned32(\histZIm)
        FreeAligned32(\histActRe) : FreeAligned32(\histActIm)
        
        FreeAligned32(\interRe)     : FreeAligned32(\interIm)
        FreeAligned32(\interWRe)    : FreeAligned32(\interWIm)
        FreeAligned32(\gInterWRe)   : FreeAligned32(\gInterWIm)
        FreeAligned32(\mInterWRe)   : FreeAligned32(\vInterWRe)
        FreeAligned32(\mInterWIm)   : FreeAligned32(\vInterWIm)
        FreeAligned32(\histInterRe) : FreeAligned32(\histInterIm)
        
        FreeAligned32(\demodRe)  : FreeAligned32(\demodIm)
        FreeAligned32(\gDemodRe) : FreeAligned32(\gDemodIm)
        FreeAligned32(\mDemodRe) : FreeAligned32(\vDemodRe)
        FreeAligned32(\mDemodIm) : FreeAligned32(\vDemodIm)
        FreeAligned32(\mixVal)   : FreeAligned32(\histMixVal)
        FreeAligned32(\envVal)   : FreeAligned32(\histEnvVal)
        FreeAligned32(\envWRe)   : FreeAligned32(\gEnvWRe)
        FreeAligned32(\mEnvWRe)  : FreeAligned32(\vEnvWRe)
      EndWith
    Next

    FreeAligned32(*net\embedRe) : FreeAligned32(*net\embedIm)
    FreeAligned32(*net\gEmbedRe) : FreeAligned32(*net\gEmbedIm)
    FreeAligned32(*net\mEmbedRe) : FreeAligned32(*net\vEmbedRe)
    FreeAligned32(*net\mEmbedIm) : FreeAligned32(*net\vEmbedIm)
    FreeAligned32(*net\readoutWRe) : FreeAligned32(*net\readoutWIm) : FreeAligned32(*net\readoutB)
    FreeAligned32(*net\gReadoutWRe) : FreeAligned32(*net\gReadoutWIm) : FreeAligned32(*net\gReadoutB)
    FreeAligned32(*net\mReadoutWRe) : FreeAligned32(*net\vReadoutWRe)
    FreeAligned32(*net\mReadoutWIm) : FreeAligned32(*net\vReadoutWIm)
    FreeAligned32(*net\mReadoutB) : FreeAligned32(*net\vReadoutB)
    FreeAligned32(*net\histTopRe) : FreeAligned32(*net\histTopIm)
    FreeAligned32(*net\curVecRe) : FreeAligned32(*net\curVecIm)
    FreeAligned32(*net\logits) : FreeAligned32(*net\probs)
    FreeStructure(*net)
  EndProcedure
  
  ; ============================================================================
  ; NAME: CreateIQCMLNet
  ; DESC: Allocates and initializes a Phase-Coherent Multi-Layer IQCML network
  ; DESC: with optional Block-Diagonal Sub-Band Isolation (subBandMode).
  ; ============================================================================
  Procedure.i CreateIQCMLNet(dModel.i = 32, numLayers.i = 2, cellsPerLayer.i = 64, clustersPerLayer.i = 8, maxSeqLen.i = 64, learningRate.f = 0.002, streamMode.i = #IQCML_Mode_PhaseCoherent, subBandMode.i = #True)
    Protected *net.TIQCMLNet = AllocateStructure(TIQCMLNet)
    Protected l.i, c.i, d.i, i.i, cluSize.i, cIdx.i, dClu.i, activeFanIn.i
    Protected scaleEmbed.f, scaleProj.f, scaleRead.f, phase.f, amp.f, freqLog.f

    If *net = 0 : ProcedureReturn 0 : EndIf

    *net\vocabSize        = 256
    *net\dModel           = AlignUp8(dModel)
    *net\numLayers        = numLayers
    *net\cellsPerLayer    = AlignUp8(cellsPerLayer)
    *net\clustersPerLayer = clustersPerLayer
    *net\maxSeqLen        = maxSeqLen
    *net\adamStep         = 0
    *net\learningRate     = learningRate
    *net\streamMode       = streamMode
    *net\subBandMode      = subBandMode

    Protected embBytes.i  = 256 * *net\dModel * 4
    Protected vecBytes.i  = *net\dModel * 4
    Protected histTopB.i  = maxSeqLen * *net\dModel * 4

    *net\embedRe  = AllocAligned32(embBytes) : *net\embedIm  = AllocAligned32(embBytes)
    *net\gEmbedRe = AllocAligned32(embBytes) : *net\gEmbedIm = AllocAligned32(embBytes)
    *net\mEmbedRe = AllocAligned32(embBytes) : *net\vEmbedRe = AllocAligned32(embBytes)
    *net\mEmbedIm = AllocAligned32(embBytes) : *net\vEmbedIm = AllocAligned32(embBytes)

    *net\readoutWRe  = AllocAligned32(embBytes) : *net\readoutWIm  = AllocAligned32(embBytes)
    *net\readoutB    = AllocAligned32(256 * 4)
    *net\gReadoutWRe = AllocAligned32(embBytes) : *net\gReadoutWIm = AllocAligned32(embBytes)
    *net\gReadoutB   = AllocAligned32(256 * 4)
    *net\mReadoutWRe = AllocAligned32(embBytes) : *net\vReadoutWRe = AllocAligned32(embBytes)
    *net\mReadoutWIm = AllocAligned32(embBytes) : *net\vReadoutWIm = AllocAligned32(embBytes)
    *net\mReadoutB   = AllocAligned32(256 * 4)  : *net\vReadoutB   = AllocAligned32(256 * 4)

    *net\histTopRe = AllocAligned32(histTopB) : *net\histTopIm = AllocAligned32(histTopB)
    *net\curVecRe  = AllocAligned32(vecBytes) : *net\curVecIm  = AllocAligned32(vecBytes)
    *net\logits    = AllocAligned32(256 * 4)  : *net\probs     = AllocAligned32(256 * 4)

    scaleEmbed = 0.80 / Sqr(*net\dModel)
    For i = 0 To 256 * *net\dModel - 1
      amp   = RandUniform(0.5, 1.0) * scaleEmbed
      phase = RandUniform(-#PI, #PI)
      PokeF(*net\embedRe + i * 4, amp * Cos(phase))
      PokeF(*net\embedIm + i * 4, amp * Sin(phase))
    Next    
    
    scaleRead = 0.5 / Sqr(*net\dModel)
    For i = 0 To 256 * *net\dModel - 1
      PokeF(*net\readoutWRe + i * 4, RandUniform(-scaleRead, scaleRead))
      PokeF(*net\readoutWIm + i * 4, RandUniform(-scaleRead, scaleRead))
    Next

    Dim *net\layers(numLayers - 1)
    Protected cellBytes.i = *net\cellsPerLayer * 4
    Protected projBytes.i = *net\dModel * *net\cellsPerLayer * 4
    Protected hCellB.i    = maxSeqLen * *net\cellsPerLayer * 4
    Protected hInB.i      = maxSeqLen * *net\dModel * 4

    For l = 0 To numLayers - 1
      With *net\layers(l)
        \layerIdx    = l
        \dModel      = *net\dModel
        \numCells    = *net\cellsPerLayer
        \numClusters = clustersPerLayer
        \streamMode  = streamMode
        \subBandMode = subBandMode
        \stepIdx     = 0
        \f0         = AllocAligned32(cellBytes) : \fd         = AllocAligned32(cellBytes)
        \thetaDecay = AllocAligned32(cellBytes)
        \gainRe     = AllocAligned32(cellBytes) : \gainIm     = AllocAligned32(cellBytes)
        \inChan     = AllocAligned32(cellBytes) : \clusterId  = AllocAligned32(cellBytes)
        \activeMask = AllocAligned32(cellBytes)

        \zRe        = AllocAligned32(cellBytes) : \zIm        = AllocAligned32(cellBytes)
        \rotRe      = AllocAligned32(cellBytes) : \rotIm      = AllocAligned32(cellBytes)
        \cellInRe   = AllocAligned32(cellBytes) : \cellInIm   = AllocAligned32(cellBytes)
        \actRe      = AllocAligned32(cellBytes) : \actIm      = AllocAligned32(cellBytes)

        \projWRe    = AllocAligned32(projBytes) : \projWIm    = AllocAligned32(projBytes)
        \projBRe    = AllocAligned32(vecBytes)  : \projBIm    = AllocAligned32(vecBytes)

        \gF0 = AllocAligned32(cellBytes) : \gFd = AllocAligned32(cellBytes) : \gDecay = AllocAligned32(cellBytes)
        \gGainRe = AllocAligned32(cellBytes) : \gGainIm = AllocAligned32(cellBytes)
        \gProjWRe = AllocAligned32(projBytes) : \gProjWIm = AllocAligned32(projBytes)
        \gProjBRe = AllocAligned32(vecBytes)  : \gProjBIm = AllocAligned32(vecBytes)

        \mF0 = AllocAligned32(cellBytes) : \vF0 = AllocAligned32(cellBytes)
        \mFd = AllocAligned32(cellBytes) : \vFd = AllocAligned32(cellBytes)
        \mDecay = AllocAligned32(cellBytes) : \vDecay = AllocAligned32(cellBytes)
        \mGainRe = AllocAligned32(cellBytes) : \vGainRe = AllocAligned32(cellBytes)
        \mGainIm = AllocAligned32(cellBytes) : \vGainIm = AllocAligned32(cellBytes)
        \mProjWRe = AllocAligned32(projBytes) : \vProjWRe = AllocAligned32(projBytes)
        \mProjWIm = AllocAligned32(projBytes) : \vProjWIm = AllocAligned32(projBytes)
        \mProjBRe = AllocAligned32(vecBytes)  : \vProjBRe = AllocAligned32(vecBytes)
        \mProjBIm = AllocAligned32(vecBytes)  : \vProjBIm = AllocAligned32(vecBytes)

        \histInRe  = AllocAligned32(hInB)   : \histInIm  = AllocAligned32(hInB)
        \histRotRe = AllocAligned32(hCellB) : \histRotIm = AllocAligned32(hCellB)
        \histZRe   = AllocAligned32(hCellB) : \histZIm   = AllocAligned32(hCellB)
        \histActRe = AllocAligned32(hCellB) : \histActIm = AllocAligned32(hCellB)
        
        \interRe     = AllocAligned32(cellBytes) : \interIm     = AllocAligned32(cellBytes)
        \interWRe    = AllocAligned32(projBytes) : \interWIm    = AllocAligned32(projBytes)
        \gInterWRe   = AllocAligned32(projBytes) : \gInterWIm   = AllocAligned32(projBytes)
        \mInterWRe   = AllocAligned32(projBytes) : \vInterWRe   = AllocAligned32(projBytes)
        \mInterWIm   = AllocAligned32(projBytes) : \vInterWIm   = AllocAligned32(projBytes)
        \histInterRe = AllocAligned32(hCellB)    : \histInterIm = AllocAligned32(hCellB)
        
        \demodRe   = AllocAligned32(cellBytes) : \demodIm   = AllocAligned32(cellBytes)
        \gDemodRe  = AllocAligned32(cellBytes) : \gDemodIm  = AllocAligned32(cellBytes)
        \mDemodRe  = AllocAligned32(cellBytes) : \vDemodRe  = AllocAligned32(cellBytes)
        \mDemodIm  = AllocAligned32(cellBytes) : \vDemodIm  = AllocAligned32(cellBytes)
        \mixVal    = AllocAligned32(cellBytes) : \histMixVal = AllocAligned32(hCellB)

        \envVal    = AllocAligned32(cellBytes) : \histEnvVal = AllocAligned32(hCellB)
        \envWRe    = AllocAligned32(projBytes) : \gEnvWRe    = AllocAligned32(projBytes)
        \mEnvWRe   = AllocAligned32(projBytes) : \vEnvWRe    = AllocAligned32(projBytes)

        cluSize = \numCells / clustersPerLayer
        If cluSize < 1 : cluSize = 1 : EndIf
        Dim \clusters(clustersPerLayer - 1)

        For c = 0 To \numCells - 1
          phase = RandUniform(-#PI, #PI)
          If l = 0
            freqLog = 0.15 + 1.80 * Pow(c / \numCells, 1.3)
            PokeF(\f0 + c * 4, freqLog)
            PokeF(\fd + c * 4, RandUniform(-0.008, 0.008))
            PokeF(\thetaDecay + c * 4, RandUniform(0.65, 0.92))
            PokeF(\gainRe + c * 4, 0.45 * Cos(phase))
            PokeF(\gainIm + c * 4, 0.45 * Sin(phase))
          Else
            freqLog = 0.005 + 0.35 * Pow(c / \numCells, 1.8)
            PokeF(\f0 + c * 4, freqLog)
            PokeF(\fd + c * 4, RandUniform(-0.001, 0.001))
            PokeF(\thetaDecay + c * 4, RandUniform(0.92, 0.994))
            PokeF(\gainRe + c * 4, 0.35 * Cos(phase))
            PokeF(\gainIm + c * 4, 0.35 * Sin(phase))
          EndIf

          PokeL(\inChan + c * 4, (c + l * 7) % \dModel)
          cIdx = c / cluSize
          If cIdx >= clustersPerLayer : cIdx = clustersPerLayer - 1 : EndIf
          PokeL(\clusterId + c * 4, cIdx)
          PokeF(\activeMask + c * 4, 1.0)

          phase = RandUniform(-#PI, #PI)
          PokeF(\demodRe + c * 4, Cos(phase))
          PokeF(\demodIm + c * 4, Sin(phase))
        Next

        ; Block-diagonal vs. dense projection weight initialization
        activeFanIn = \numCells
        If \subBandMode And clustersPerLayer > 1
          activeFanIn = cluSize
        EndIf
        scaleProj = 0.25 / Sqr(activeFanIn)

        For d = 0 To \dModel - 1
          dClu = (d * clustersPerLayer) / \dModel
          If dClu >= clustersPerLayer : dClu = clustersPerLayer - 1 : EndIf
          For c = 0 To \numCells - 1
            cIdx = PeekL(\clusterId + c * 4)
            i = d * \numCells + c
            If \subBandMode = 0 Or cIdx = dClu
              PokeF(\projWRe + i * 4, RandUniform(-scaleProj, scaleProj))
              PokeF(\projWIm + i * 4, RandUniform(-scaleProj, scaleProj))
              PokeF(\interWRe + i * 4, RandUniform(-scaleProj, scaleProj))
              PokeF(\interWIm + i * 4, RandUniform(-scaleProj, scaleProj))
              PokeF(\envWRe + i * 4, RandUniform(-scaleProj, scaleProj))
            EndIf
          Next
        Next
      EndWith
    Next

    ProcedureReturn *net
  EndProcedure
  
  ; ============================================================================
  ; NAME: ResetIQCMLState
  ; DESC: Resets all recurrent complex oscillator states and step counters.
  ; ============================================================================
  Procedure ResetIQCMLState(*net.TIQCMLNet)
    Protected l.i, byteLen.i
    If *net = 0 : ProcedureReturn : EndIf
    byteLen = *net\cellsPerLayer * 4
    For l = 0 To *net\numLayers - 1
      FillMemory(*net\layers(l)\zRe, byteLen, 0)
      FillMemory(*net\layers(l)\zIm, byteLen, 0)
      *net\layers(l)\stepIdx = 0
    Next
  EndProcedure

  ; ============================================================================
  ; Internal Forward Step for a Single Phase-Coherent SoA Layer
  ; ============================================================================
  Procedure StepLayerSoA(*L.TIQCMLLayerSoA, *streamRe, *streamIm, histIdx.i = -1)
    Protected c.i, d.i, ch.i, nCells.i = *L\numCells, dMod.i = *L\dModel
    Protected nClu.i = *L\numClusters, cluSize.i = nCells / nClu
    Protected f0.f, fd.f, dec.f, omega.f, rr.f, ri.f
    Protected zr.f, zi.f, ur.f, ui.f, nzr.f, nzi.f, mask.f
    Protected mag.f, scale.f, dotRe.f, dotIm.f
    Protected rowOff.i, tStep.f = *L\stepIdx
    Protected iDotRe.f, iDotIm.f, eDot.f
    Protected cStart.i, cLen.i, cOffB.i, dClu.i, nxt.i, cluStart.i, cluEnd.i

    If cluSize < 1 : cluSize = 1 : EndIf

    If histIdx >= 0
      CopyMemory(*streamRe, *L\histInRe + histIdx * dMod * 4, dMod * 4)
      CopyMemory(*streamIm, *L\histInIm + histIdx * dMod * 4, dMod * 4)
    EndIf

    For c = 0 To nCells - 1
      ch = PeekL(*L\inChan + c * 4)
      PokeF(*L\cellInRe + c * 4, PeekF(*streamRe + ch * 4))
      PokeF(*L\cellInIm + c * 4, PeekF(*streamIm + ch * 4))

      f0  = PeekF(*L\f0 + c * 4)
      fd  = PeekF(*L\fd + c * 4)
      dec = PeekF(*L\thetaDecay + c * 4)
      omega = f0 + fd * tStep
      PokeF(*L\rotRe + c * 4, dec * Cos(omega))
      PokeF(*L\rotIm + c * 4, dec * Sin(omega))
    Next

    CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
      !avx_iqc_step_oscillators(
      !  (float*)p_l->f_zre, (float*)p_l->f_zim,
      !  (const float*)p_l->f_rotre, (const float*)p_l->f_rotim,
      !  (const float*)p_l->f_cellinre, (const float*)p_l->f_cellinim,
      !  (const float*)p_l->f_gainre, (const float*)p_l->f_gainim,
      !  (const float*)p_l->f_activemask, v_ncells);
      !avx_iqc_modtanh(
      !  (float*)p_l->f_actre, (float*)p_l->f_actim,
      !  (const float*)p_l->f_zre, (const float*)p_l->f_zim, v_ncells);
    CompilerElse
      For c = 0 To nCells - 1
        zr   = PeekF(*L\zRe + c * 4) : zi = PeekF(*L\zIm + c * 4)
        rr   = PeekF(*L\rotRe + c * 4) : ri = PeekF(*L\rotIm + c * 4)
        mask = PeekF(*L\activeMask + c * 4)
        ur   = PeekF(*L\cellInRe + c * 4) * PeekF(*L\gainRe + c * 4) - PeekF(*L\cellInIm + c * 4) * PeekF(*L\gainIm + c * 4)
        ui   = PeekF(*L\cellInRe + c * 4) * PeekF(*L\gainIm + c * 4) + PeekF(*L\cellInIm + c * 4) * PeekF(*L\gainRe + c * 4)
        nzr  = (zr * rr - zi * ri + ur) * mask
        nzi  = (zr * ri + zi * rr + ui) * mask
        PokeF(*L\zRe + c * 4, nzr) : PokeF(*L\zIm + c * 4, nzi)
        mag = Sqr(nzr * nzr + nzi * nzi)
        If mag > 1e-7 : scale = TanH(mag) / mag : Else : scale = 1.0 : EndIf
        PokeF(*L\actRe + c * 4, nzr * scale)
        PokeF(*L\actIm + c * 4, nzi * scale)
      Next
    CompilerEndIf
    ; 2b. Cross-Cell Phase Interference: Intra-Cluster circular in subBandMode vs. Global ring
    If *L\subBandMode And nClu > 1
      For c = 0 To nCells - 1
        dClu     = PeekL(*L\clusterId + c * 4)
        cluStart = dClu * cluSize
        cluEnd   = cluStart + cluSize - 1
        If cluEnd >= nCells : cluEnd = nCells - 1 : EndIf
        nxt = c + 1 : If nxt > cluEnd : nxt = cluStart : EndIf
        PokeF(*L\interRe + c * 4, PeekF(*L\actRe + c * 4) * PeekF(*L\actRe + nxt * 4) + PeekF(*L\actIm + c * 4) * PeekF(*L\actIm + nxt * 4))
        PokeF(*L\interIm + c * 4, PeekF(*L\actIm + c * 4) * PeekF(*L\actRe + nxt * 4) - PeekF(*L\actRe + c * 4) * PeekF(*L\actIm + nxt * 4))
      Next
    Else
      CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
        !avx_iqc_interference(
        !  (float*)p_l->f_interre, (float*)p_l->f_interim,
        !  (const float*)p_l->f_actre, (const float*)p_l->f_actim, v_ncells);
      CompilerElse
        For c = 0 To nCells - 1
          nxt = c + 1 : If nxt >= nCells : nxt = 0 : EndIf
          PokeF(*L\interRe + c * 4, PeekF(*L\actRe + c * 4) * PeekF(*L\actRe + nxt * 4) + PeekF(*L\actIm + c * 4) * PeekF(*L\actIm + nxt * 4))
          PokeF(*L\interIm + c * 4, PeekF(*L\actIm + c * 4) * PeekF(*L\actRe + nxt * 4) - PeekF(*L\actRe + c * 4) * PeekF(*L\actIm + nxt * 4))
        Next
      CompilerEndIf
    EndIf
    
    ; 2c. Envelope Mode Feature Extraction (Unit-Phasor Demodulation + Centered Amplitude)
    If *L\streamMode = #IQCML_Mode_Envelope
      For c = 0 To nCells - 1
        zr  = PeekF(*L\zRe + c * 4) : zi = PeekF(*L\zIm + c * 4)
        mag = Sqr(zr * zr + zi * zi)
        If mag > 1e-6
          ur = zr / mag : ui = zi / mag
        Else
          ur = 0.0 : ui = 0.0
        EndIf
        PokeF(*L\actRe + c * 4, ur) : PokeF(*L\actIm + c * 4, ui)
        PokeF(*L\mixVal + c * 4, ur * PeekF(*L\demodRe + c * 4) + ui * PeekF(*L\demodIm + c * 4))
        PokeF(*L\envVal + c * 4, TanH(mag) - 0.5)
      Next
      If *L\subBandMode And nClu > 1
        For c = 0 To nCells - 1
          dClu     = PeekL(*L\clusterId + c * 4)
          cluStart = dClu * cluSize
          cluEnd   = cluStart + cluSize - 1
          If cluEnd >= nCells : cluEnd = nCells - 1 : EndIf
          nxt = c + 1 : If nxt > cluEnd : nxt = cluStart : EndIf
          PokeF(*L\interRe + c * 4, PeekF(*L\actRe + c * 4) * PeekF(*L\actRe + nxt * 4) + PeekF(*L\actIm + c * 4) * PeekF(*L\actIm + nxt * 4))
        Next
      Else
        For c = 0 To nCells - 1
          nxt = c + 1 : If nxt >= nCells : nxt = 0 : EndIf
          PokeF(*L\interRe + c * 4, PeekF(*L\actRe + c * 4) * PeekF(*L\actRe + nxt * 4) + PeekF(*L\actIm + c * 4) * PeekF(*L\actIm + nxt * 4))
        Next
      EndIf
    EndIf

    ; 3. Store T-BPTT state history if training
    If histIdx >= 0
      CopyMemory(*L\rotRe, *L\histRotRe + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\rotIm, *L\histRotIm + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\zRe,   *L\histZRe   + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\zIm,   *L\histZIm   + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\actRe, *L\histActRe + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\actIm, *L\histActIm + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\interRe, *L\histInterRe + histIdx * nCells * 4, nCells * 4)
      CopyMemory(*L\interIm, *L\histInterIm + histIdx * nCells * 4, nCells * 4)
      
      If *L\streamMode = #IQCML_Mode_Envelope
        CopyMemory(*L\mixVal, *L\histMixVal + histIdx * nCells * 4, nCells * 4)
        CopyMemory(*L\envVal, *L\histEnvVal + histIdx * nCells * 4, nCells * 4)
      EndIf
    EndIf

    ; 4. Residual Projection (Block-Diagonal Sub-Band Slice vs. Dense Full Matrix)
    For d = 0 To dMod - 1
      If *L\subBandMode And nClu > 1
        dClu   = (d * nClu) / dMod
        If dClu >= nClu : dClu = nClu - 1 : EndIf
        cStart = dClu * cluSize
        cLen   = cluSize
        If cStart + cLen > nCells : cLen = nCells - cStart : EndIf
      Else
        cStart = 0
        cLen   = nCells
      EndIf
      cOffB  = cStart * 4
      rowOff = d * nCells * 4 + cOffB
      dotRe = 0.0 : dotIm = 0.0
      iDotRe = 0.0 : iDotIm = 0.0

      If *L\streamMode = #IQCML_Mode_Envelope
        eDot = 0.0
        CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
          !v_dotre  = avx_iqc_rdot((const float*)((char*)p_l->f_projwre + v_rowoff),  (const float*)((char*)p_l->f_mixval + v_coffb),   v_clen);
          !v_idotre = avx_iqc_rdot((const float*)((char*)p_l->f_interwre + v_rowoff), (const float*)((char*)p_l->f_interre + v_coffb),  v_clen);
          !v_edot   = avx_iqc_rdot((const float*)((char*)p_l->f_envwre + v_rowoff),   (const float*)((char*)p_l->f_envval + v_coffb),   v_clen);
        CompilerElse
          For c = 0 To cLen - 1
            dotRe  + PeekF(*L\projWRe + rowOff + c * 4)  * PeekF(*L\mixVal + cOffB + c * 4)
            iDotRe + PeekF(*L\interWRe + rowOff + c * 4) * PeekF(*L\interRe + cOffB + c * 4)
            eDot   + PeekF(*L\envWRe + rowOff + c * 4)   * PeekF(*L\envVal + cOffB + c * 4)
          Next
        CompilerEndIf
        PokeF(*streamRe + d * 4, PeekF(*streamRe + d * 4) + dotRe + iDotRe + eDot + PeekF(*L\projBRe + d * 4))
      Else
        CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
          !avx_iqc_cdot(
          !  (const float*)((char*)p_l->f_projwre + v_rowoff),
          !  (const float*)((char*)p_l->f_projwim + v_rowoff),
          !  (const float*)((char*)p_l->f_actre + v_coffb),
          !  (const float*)((char*)p_l->f_actim + v_coffb),
          !  v_clen, &v_dotre, &v_dotim);
          !avx_iqc_cdot(
          !  (const float*)((char*)p_l->f_interwre + v_rowoff),
          !  (const float*)((char*)p_l->f_interwim + v_rowoff),
          !  (const float*)((char*)p_l->f_interre + v_coffb),
          !  (const float*)((char*)p_l->f_interim + v_coffb),
          !  v_clen, &v_idotre, &v_idotim);
        CompilerElse
          For c = 0 To cLen - 1
            zr = PeekF(*L\projWRe + rowOff + c * 4) : zi = PeekF(*L\projWIm + rowOff + c * 4)
            ur = PeekF(*L\actRe + cOffB + c * 4) : ui = PeekF(*L\actIm + cOffB + c * 4)
            dotRe + (zr * ur - zi * ui)
            dotIm + (zr * ui + zi * ur)
            zr = PeekF(*L\interWRe + rowOff + c * 4) : zi = PeekF(*L\interWIm + rowOff + c * 4)
            ur = PeekF(*L\interRe + cOffB + c * 4) : ui = PeekF(*L\interIm + cOffB + c * 4)
            iDotRe + (zr * ur - zi * ui)
            iDotIm + (zr * ui + zi * ur)
          Next
        CompilerEndIf
        PokeF(*streamRe + d * 4, PeekF(*streamRe + d * 4) + dotRe + iDotRe + PeekF(*L\projBRe + d * 4))
        PokeF(*streamIm + d * 4, PeekF(*streamIm + d * 4) + dotIm + iDotIm + PeekF(*L\projBIm + d * 4))
      EndIf
    Next

    *L\stepIdx + 1
  EndProcedure

  ; ============================================================================
  ; NAME: StepIQCML
  ; DESC: Advances the Phase-Coherent IQCML network by one byte token.
  ; ============================================================================
  Procedure StepIQCML(*net.TIQCMLNet, token.i, histIdx.i = -1)
    Protected dMod.i = *net\dModel, l.i, v.i, rowOff.i
    Protected dotRe.f, dotIm.f, maxLogit.f = -1e30, sumExp.f = 0.0, logit.f, p.f

    token & $FF
    CopyMemory(*net\embedRe + token * dMod * 4, *net\curVecRe, dMod * 4)
    CopyMemory(*net\embedIm + token * dMod * 4, *net\curVecIm, dMod * 4)
    
    If *net\streamMode = #IQCML_Mode_Envelope
      FillMemory(*net\curVecIm, dMod * 4, 0)
    EndIf
    
    For l = 0 To *net\numLayers - 1
      StepLayerSoA(@*net\layers(l), *net\curVecRe, *net\curVecIm, histIdx)
    Next

    If histIdx >= 0
      CopyMemory(*net\curVecRe, *net\histTopRe + histIdx * dMod * 4, dMod * 4)
      CopyMemory(*net\curVecIm, *net\histTopIm + histIdx * dMod * 4, dMod * 4)
    EndIf

    For v = 0 To 255
      rowOff = v * dMod * 4
      CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
        !avx_iqc_cdot(
        !  (const float*)((char*)p_net->f_readoutwre + v_rowoff),
        !  (const float*)((char*)p_net->f_readoutwim + v_rowoff),
        !  (const float*)p_net->f_curvecre, (const float*)p_net->f_curvecim,
        !  v_dmod, &v_dotre, &v_dotim);
      CompilerElse
        dotRe = 0.0
        For l = 0 To dMod - 1
          dotRe + (PeekF(*net\readoutWRe + rowOff + l * 4) * PeekF(*net\curVecRe + l * 4) - PeekF(*net\readoutWIm + rowOff + l * 4) * PeekF(*net\curVecIm + l * 4))
        Next
      CompilerEndIf
      logit = dotRe + PeekF(*net\readoutB + v * 4)
      PokeF(*net\logits + v * 4, logit)
      If logit > maxLogit : maxLogit = logit : EndIf
    Next

    For v = 0 To 255
      p = Exp(PeekF(*net\logits + v * 4) - maxLogit)
      PokeF(*net\probs + v * 4, p)
      sumExp + p
    Next
    If sumExp > 0.0
      For v = 0 To 255
        PokeF(*net\probs + v * 4, PeekF(*net\probs + v * 4) / sumExp)
      Next
    EndIf
  EndProcedure
  ; ============================================================================
  ; Internal Backward Helper: Complex Readout Layer Gradients at Step t
  ; ============================================================================
  Procedure BackwardReadoutStep(*net.TIQCMLNet, targetToken.i, histIdx.i, *dStreamRe, *dStreamIm)
    Protected dMod.i = *net\dModel, v.i, d.i, rowOff.i
    Protected *topRe = *net\histTopRe + histIdx * dMod * 4
    Protected *topIm = *net\histTopIm + histIdx * dMod * 4
    Protected dLogit.f, wRe.f, wIm.f

    FillMemory(*dStreamRe, dMod * 4, 0)
    FillMemory(*dStreamIm, dMod * 4, 0)

    For v = 0 To 255
      dLogit = PeekF(*net\probs + v * 4)
      If v = targetToken : dLogit - 1.0 : EndIf
      If Abs(dLogit) < 1e-8 : Continue : EndIf

      PokeF(*net\gReadoutB + v * 4, PeekF(*net\gReadoutB + v * 4) + dLogit)
      rowOff = v * dMod * 4

      For d = 0 To dMod - 1
        wRe = PeekF(*net\readoutWRe + rowOff + d * 4)
        wIm = PeekF(*net\readoutWIm + rowOff + d * 4)
        PokeF(*net\gReadoutWRe + rowOff + d * 4, PeekF(*net\gReadoutWRe + rowOff + d * 4) + dLogit * PeekF(*topRe + d * 4))
        PokeF(*net\gReadoutWIm + rowOff + d * 4, PeekF(*net\gReadoutWIm + rowOff + d * 4) - dLogit * PeekF(*topIm + d * 4))
        PokeF(*dStreamRe + d * 4, PeekF(*dStreamRe + d * 4) + dLogit * wRe)
        PokeF(*dStreamIm + d * 4, PeekF(*dStreamIm + d * 4) - dLogit * wIm)
      Next
    Next
  EndProcedure

  ; ============================================================================
  ; Internal Backward Step for a Single Phase-Coherent SoA Layer at Step t
  ; ============================================================================
  Procedure BackwardLayerSoA(*L.TIQCMLLayerSoA, histIdx.i, *dStreamRe, *dStreamIm, *dzNextRe, *dzNextIm)
    Protected nCells.i = *L\numCells, dMod.i = *L\dModel
    Protected nClu.i = *L\numClusters, cluSize.i = nCells / nClu
    Protected c.i, d.i, ch.i, rowOff.i, tStep.i, nxt.i
    Protected cStart.i, cLen.i, cOffB.i, dClu.i, cluStart.i, cluEnd.i
    If cluSize < 1 : cluSize = 1 : EndIf

    Protected *hInRe    = *L\histInRe    + histIdx * dMod * 4
    Protected *hInIm    = *L\histInIm    + histIdx * dMod * 4
    Protected *hRotRe   = *L\histRotRe   + histIdx * nCells * 4
    Protected *hRotIm   = *L\histRotIm   + histIdx * nCells * 4
    Protected *hZRe     = *L\histZRe     + histIdx * nCells * 4
    Protected *hZIm     = *L\histZIm     + histIdx * nCells * 4
    Protected *hActRe   = *L\histActRe   + histIdx * nCells * 4
    Protected *hActIm   = *L\histActIm   + histIdx * nCells * 4
    Protected *hInterRe = *L\histInterRe + histIdx * nCells * 4
    Protected *hInterIm = *L\histInterIm + histIdx * nCells * 4

    Protected *dActBufRe = *L\actRe, *dActBufIm = *L\actIm
    Protected *dInterRe  = *L\rotRe, *dInterIm  = *L\rotIm
    FillMemory(*dActBufRe, nCells * 4, 0) : FillMemory(*dActBufIm, nCells * 4, 0)
    FillMemory(*dInterRe,  nCells * 4, 0) : FillMemory(*dInterIm,  nCells * 4, 0)

    Protected dSRe.f, dSIm.f, aRe.f, aIm.f, wRe.f, wIm.f
    Protected gM.f, gI.f, u0Re.f, u0Im.f, u1Re.f, u1Im.f
    Protected gIRe.f, gIIm.f, a0Re.f, a0Im.f, a1Re.f, a1Im.f
    Protected *dEnv = *L\cellInIm
        
    ; 1. Backprop through Residual Projection (Block-Diagonal Sub-Band vs. Dense)
    If *L\streamMode = #IQCML_Mode_Envelope
      Protected *hMix = *L\histMixVal + histIdx * nCells * 4
      Protected *hEnv = *L\histEnvVal + histIdx * nCells * 4
      Protected *dMix = *L\cellInRe
      FillMemory(*dMix, nCells * 4, 0) : FillMemory(*dEnv, nCells * 4, 0)

      For d = 0 To dMod - 1
        dSRe = PeekF(*dStreamRe + d * 4)
        PokeF(*L\gProjBRe + d * 4, PeekF(*L\gProjBRe + d * 4) + dSRe)
        If Abs(dSRe) < 1e-12 : Continue : EndIf
        If *L\subBandMode And nClu > 1
          dClu   = (d * nClu) / dMod
          If dClu >= nClu : dClu = nClu - 1 : EndIf
          cStart = dClu * cluSize
          cLen   = cluSize
          If cStart + cLen > nCells : cLen = nCells - cStart : EndIf
        Else
          cStart = 0 : cLen = nCells
        EndIf
        cOffB  = cStart * 4
        rowOff = d * nCells * 4 + cOffB
        CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
          !avx_iqc_rmac_vec((float*)((char*)p_l->f_gprojwre + v_rowoff),  (const float*)((char*)p_hmix + v_coffb),     v_dsre, v_clen);
          !avx_iqc_rmac_vec((float*)((char*)p_l->f_ginterwre + v_rowoff), (const float*)((char*)p_hinterre + v_coffb), v_dsre, v_clen);
          !avx_iqc_rmac_vec((float*)((char*)p_l->f_genvwre + v_rowoff),   (const float*)((char*)p_henv + v_coffb),     v_dsre, v_clen);
          !avx_iqc_rmac_vec((float*)((char*)p_dmix + v_coffb),     (const float*)((char*)p_l->f_projwre + v_rowoff),  v_dsre, v_clen);
          !avx_iqc_rmac_vec((float*)((char*)p_dinterre + v_coffb), (const float*)((char*)p_l->f_interwre + v_rowoff), v_dsre, v_clen);
          !avx_iqc_rmac_vec((float*)((char*)p_denv + v_coffb),     (const float*)((char*)p_l->f_envwre + v_rowoff),   v_dsre, v_clen);
        CompilerElse
          For c = 0 To cLen - 1
            PokeF(*L\gProjWRe + rowOff + c * 4,  PeekF(*L\gProjWRe + rowOff + c * 4)  + dSRe * PeekF(*hMix + cOffB + c * 4))
            PokeF(*L\gInterWRe + rowOff + c * 4, PeekF(*L\gInterWRe + rowOff + c * 4) + dSRe * PeekF(*hInterRe + cOffB + c * 4))
            PokeF(*L\gEnvWRe + rowOff + c * 4,   PeekF(*L\gEnvWRe + rowOff + c * 4)   + dSRe * PeekF(*hEnv + cOffB + c * 4))
            PokeF(*dMix + cOffB + c * 4,     PeekF(*dMix + cOffB + c * 4)     + dSRe * PeekF(*L\projWRe + rowOff + c * 4))
            PokeF(*dInterRe + cOffB + c * 4, PeekF(*dInterRe + cOffB + c * 4) + dSRe * PeekF(*L\interWRe + rowOff + c * 4))
            PokeF(*dEnv + cOffB + c * 4,     PeekF(*dEnv + cOffB + c * 4)     + dSRe * PeekF(*L\envWRe + rowOff + c * 4))
          Next
        CompilerEndIf
      Next

      For c = 0 To nCells - 1
        If *L\subBandMode And nClu > 1
          dClu     = PeekL(*L\clusterId + c * 4)
          cluStart = dClu * cluSize : cluEnd = cluStart + cluSize - 1
          If cluEnd >= nCells : cluEnd = nCells - 1 : EndIf
          nxt = c + 1 : If nxt > cluEnd : nxt = cluStart : EndIf
        Else
          nxt = c + 1 : If nxt >= nCells : nxt = 0 : EndIf
        EndIf
        gM   = PeekF(*dMix + c * 4) : gI = PeekF(*dInterRe + c * 4)
        u0Re = PeekF(*hActRe + c * 4)   : u0Im = PeekF(*hActIm + c * 4)
        u1Re = PeekF(*hActRe + nxt * 4) : u1Im = PeekF(*hActIm + nxt * 4)
        PokeF(*L\gDemodRe + c * 4, PeekF(*L\gDemodRe + c * 4) + gM * u0Re)
        PokeF(*L\gDemodIm + c * 4, PeekF(*L\gDemodIm + c * 4) + gM * u0Im)
        PokeF(*dActBufRe + c * 4,   PeekF(*dActBufRe + c * 4)   + gM * PeekF(*L\demodRe + c * 4) + gI * u1Re)
        PokeF(*dActBufIm + c * 4,   PeekF(*dActBufIm + c * 4)   + gM * PeekF(*L\demodIm + c * 4) + gI * u1Im)
        PokeF(*dActBufRe + nxt * 4, PeekF(*dActBufRe + nxt * 4) + gI * u0Re)
        PokeF(*dActBufIm + nxt * 4, PeekF(*dActBufIm + nxt * 4) + gI * u0Im)
      Next
    Else ; #IQCML_Mode_PhaseCoherent
      For d = 0 To dMod - 1
        dSRe = PeekF(*dStreamRe + d * 4) : dSIm = PeekF(*dStreamIm + d * 4)
        PokeF(*L\gProjBRe + d * 4, PeekF(*L\gProjBRe + d * 4) + dSRe)
        PokeF(*L\gProjBIm + d * 4, PeekF(*L\gProjBIm + d * 4) + dSIm)
        If Abs(dSRe) < 1e-12 And Abs(dSIm) < 1e-12 : Continue : EndIf
        If *L\subBandMode And nClu > 1
          dClu   = (d * nClu) / dMod
          If dClu >= nClu : dClu = nClu - 1 : EndIf
          cStart = dClu * cluSize
          cLen   = cluSize
          If cStart + cLen > nCells : cLen = nCells - cStart : EndIf
        Else
          cStart = 0 : cLen = nCells
        EndIf
        cOffB  = cStart * 4
        rowOff = d * nCells * 4 + cOffB
        CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
          !avx_iqc_cmac_conj_vec((float*)((char*)p_l->f_gprojwre + v_rowoff), (float*)((char*)p_l->f_gprojwim + v_rowoff), (const float*)((char*)p_hactre + v_coffb), (const float*)((char*)p_hactim + v_coffb), v_dsre, v_dsim, v_clen);
          !avx_iqc_cmac_conj_vec((float*)((char*)p_dactbufre + v_coffb), (float*)((char*)p_dactbufim + v_coffb), (const float*)((char*)p_l->f_projwre + v_rowoff), (const float*)((char*)p_l->f_projwim + v_rowoff), v_dsre, v_dsim, v_clen);
          !avx_iqc_cmac_conj_vec((float*)((char*)p_l->f_ginterwre + v_rowoff), (float*)((char*)p_l->f_ginterwim + v_rowoff), (const float*)((char*)p_hinterre + v_coffb), (const float*)((char*)p_hinterim + v_coffb), v_dsre, v_dsim, v_clen);
          !avx_iqc_cmac_conj_vec((float*)((char*)p_dinterre + v_coffb), (float*)((char*)p_dinterim + v_coffb), (const float*)((char*)p_l->f_interwre + v_rowoff), (const float*)((char*)p_l->f_interwim + v_rowoff), v_dsre, v_dsim, v_clen);
        CompilerElse
          For c = 0 To cLen - 1
            aRe = PeekF(*hActRe + cOffB + c * 4) : aIm = PeekF(*hActIm + cOffB + c * 4)
            wRe = PeekF(*L\projWRe + rowOff + c * 4) : wIm = PeekF(*L\projWIm + rowOff + c * 4)
            PokeF(*L\gProjWRe + rowOff + c * 4, PeekF(*L\gProjWRe + rowOff + c * 4) + (dSRe * aRe + dSIm * aIm))
            PokeF(*L\gProjWIm + rowOff + c * 4, PeekF(*L\gProjWIm + rowOff + c * 4) + (dSIm * aRe - dSRe * aIm))
            PokeF(*dActBufRe + cOffB + c * 4, PeekF(*dActBufRe + cOffB + c * 4) + (wRe * dSRe + wIm * dSIm))
            PokeF(*dActBufIm + cOffB + c * 4, PeekF(*dActBufIm + cOffB + c * 4) + (wRe * dSIm - wIm * dSRe))

            aRe = PeekF(*hInterRe + cOffB + c * 4) : aIm = PeekF(*hInterIm + cOffB + c * 4)
            wRe = PeekF(*L\interWRe + rowOff + c * 4) : wIm = PeekF(*L\interWIm + rowOff + c * 4)
            PokeF(*L\gInterWRe + rowOff + c * 4, PeekF(*L\gInterWRe + rowOff + c * 4) + (dSRe * aRe + dSIm * aIm))
            PokeF(*L\gInterWIm + rowOff + c * 4, PeekF(*L\gInterWIm + rowOff + c * 4) + (dSIm * aRe - dSRe * aIm))
            PokeF(*dInterRe + cOffB + c * 4, PeekF(*dInterRe + cOffB + c * 4) + (wRe * dSRe + wIm * dSIm))
            PokeF(*dInterIm + cOffB + c * 4, PeekF(*dInterIm + cOffB + c * 4) + (wRe * dSIm - wIm * dSRe))
          Next
        CompilerEndIf
      Next
      
      For c = 0 To nCells - 1
            If *L\subBandMode And nClu > 1
            dClu     = PeekL(*L\clusterId + c * 4)
            cluStart = dClu * cluSize : cluEnd = cluStart + cluSize - 1
            If cluEnd >= nCells : cluEnd = nCells - 1 : EndIf
            nxt = c + 1 : If nxt > cluEnd : nxt = cluStart : EndIf
            Else
            nxt = c + 1 : If nxt >= nCells : nxt = 0 : EndIf
            EndIf
            gIRe = PeekF(*dInterRe + c * 4) : gIIm = PeekF(*dInterIm + c * 4)
            a0Re = PeekF(*hActRe + c * 4)   : a0Im = PeekF(*hActIm + c * 4)
            a1Re = PeekF(*hActRe + nxt * 4) : a1Im = PeekF(*hActIm + nxt * 4)
            PokeF(*dActBufRe + c * 4,   PeekF(*dActBufRe + c * 4)   + (gIRe * a1Re - gIIm * a1Im))
            PokeF(*dActBufIm + c * 4,   PeekF(*dActBufIm + c * 4)   + (gIRe * a1Im + gIIm * a1Re))
            PokeF(*dActBufRe + nxt * 4, PeekF(*dActBufRe + nxt * 4) + (gIRe * a0Re + gIIm * a0Im))
            PokeF(*dActBufIm + nxt * 4, PeekF(*dActBufIm + nxt * 4) + (gIRe * a0Im - gIIm * a0Re))
       Next
     EndIf
         ; 2. Backprop through Nonlinearity & Complex Chirp Oscillator Step
    Protected *zPrevRe = 0, *zPrevIm = 0
    If histIdx > 0
      *zPrevRe = *L\histZRe + (histIdx - 1) * nCells * 4
      *zPrevIm = *L\histZIm + (histIdx - 1) * nCells * 4
    EndIf
    tStep = *L\stepIdx - 1

    Protected mask.f, dActRe.f, dActIm.f, zr.f, zi.f, mag2.f, mag.f
    Protected th.f, s.f, sech2.f, dotGAZ.f, kRad.f, dzRe.f, dzIm.f
    Protected uRe.f, uIm.f, invM.f, dotGU.f, gEnvRadial.f
    Protected zpRe.f, zpIm.f, rotR.f, rotI.f, inRe.f, inIm.f
    Protected gRe.f, gIm.f, dRotRe.f, dRotIm.f, dOmega.f

    For c = 0 To nCells - 1
      mask   = PeekF(*L\activeMask + c * 4)
      dActRe = PeekF(*dActBufRe + c * 4)
      dActIm = PeekF(*dActBufIm + c * 4)
      zr     = PeekF(*hZRe + c * 4)
      zi     = PeekF(*hZIm + c * 4)
      mag2   = zr * zr + zi * zi
      mag    = Sqr(mag2)

      If *L\streamMode = #IQCML_Mode_Envelope
        uRe = PeekF(*hActRe + c * 4) : uIm = PeekF(*hActIm + c * 4)
        invM = 1.0 / (mag + 1e-6)
        dotGU = dActRe * uRe + dActIm * uIm
        th = TanH(mag)
        gEnvRadial = PeekF(*dEnv + c * 4) * (1.0 - th * th)
        dzRe = (dActRe - dotGU * uRe) * invM + gEnvRadial * uRe
        dzIm = (dActIm - dotGU * uIm) * invM + gEnvRadial * uIm
      Else
        If mag > 1e-6
          th     = TanH(mag)
          s      = th / mag
          sech2  = 1.0 - th * th
          dotGAZ = dActRe * zr + dActIm * zi
          kRad   = ((sech2 - s) / mag2) * dotGAZ
          dzRe   = s * dActRe + kRad * zr
          dzIm   = s * dActIm + kRad * zi
        Else
          dzRe = dActRe
          dzIm = dActIm
        EndIf
      EndIf

      dzRe = (dzRe + PeekF(*dzNextRe + c * 4)) * mask
      dzIm = (dzIm + PeekF(*dzNextIm + c * 4)) * mask

      ch   = PeekL(*L\inChan + c * 4)
      inRe = PeekF(*hInRe + ch * 4) : inIm = PeekF(*hInIm + ch * 4)
      gRe  = PeekF(*L\gainRe + c * 4) : gIm = PeekF(*L\gainIm + c * 4)

      PokeF(*L\gGainRe + c * 4, PeekF(*L\gGainRe + c * 4) + (dzRe * inRe + dzIm * inIm))
      PokeF(*L\gGainIm + c * 4, PeekF(*L\gGainIm + c * 4) + (dzIm * inRe - dzRe * inIm))
      PokeF(*dStreamRe + ch * 4, PeekF(*dStreamRe + ch * 4) + (dzRe * gRe + dzIm * gIm))
      PokeF(*dStreamIm + ch * 4, PeekF(*dStreamIm + ch * 4) + (dzIm * gRe - dzRe * gIm))

      If histIdx > 0
        zpRe   = PeekF(*zPrevRe + c * 4) : zpIm = PeekF(*zPrevIm + c * 4)
        rotR   = PeekF(*hRotRe + c * 4)  : rotI = PeekF(*hRotIm + c * 4)
        dRotRe = dzRe * zpRe + dzIm * zpIm
        dRotIm = dzIm * zpRe - dzRe * zpIm
        PokeF(*L\gDecay + c * 4, PeekF(*L\gDecay + c * 4) + (dRotRe * rotR + dRotIm * rotI) / (PeekF(*L\thetaDecay + c * 4) + 1e-6))
        dOmega = dRotIm * rotR - dRotRe * rotI
        PokeF(*L\gF0 + c * 4, PeekF(*L\gF0 + c * 4) + dOmega)
        PokeF(*L\gFd + c * 4, PeekF(*L\gFd + c * 4) + dOmega * tStep)
        PokeF(*dzNextRe + c * 4, dzRe * rotR + dzIm * rotI)
        PokeF(*dzNextIm + c * 4, dzIm * rotR - dzRe * rotI)
      Else
        PokeF(*dzNextRe + c * 4, 0.0)
        PokeF(*dzNextIm + c * 4, 0.0)
      EndIf
    Next
  EndProcedure

  ; ============================================================================
  ; Internal Helper: Vectorized Adam Optimizer Step with Gradient Clipping
  ; ============================================================================
  Procedure AdamUpdateBuffer(*param, *grad, *m, *v, count.i, lr.f, invB1.f, invB2.f, clipVal.f = 1.0)
    Protected i.i, g.f, mi.f, vi.f, mHat.f, vHat.f
    If count <= 0 : ProcedureReturn : EndIf
    SanitizeFloatBuffer(*grad, count, 0.0)

    CompilerIf #PB_Compiler_Backend = #PB_Backend_C And #PB_Compiler_Processor = #PB_Processor_x64
      !avx_iqc_adam_step(
      !  (float*)p_param, (float*)p_grad, (float*)p_m, (float*)p_v,
      !  v_lr, 0.9f, 0.999f, v_invb1, v_invb2, 1e-8f, v_clipval, v_count);
    CompilerElse
      For i = 0 To count - 1
        g = PeekF(*grad + i * 4)
        If g >  clipVal : g =  clipVal : EndIf
        If g < -clipVal : g = -clipVal : EndIf
        mi = 0.9 * PeekF(*m + i * 4) + 0.1 * g
        vi = 0.999 * PeekF(*v + i * 4) + 0.001 * (g * g)
        PokeF(*m + i * 4, mi)
        PokeF(*v + i * 4, vi)
        mHat = mi * invB1
        vHat = vi * invB2
        PokeF(*param + i * 4, PeekF(*param + i * 4) - lr * mHat / (Sqr(vHat) + 1e-8))
        PokeF(*grad + i * 4, 0.0)
      Next
    CompilerEndIf
  EndProcedure

  ; ============================================================================
  ; NAME: TrainSequenceIQCML
  ; DESC: Trains the Phase-Coherent IQCML network on a byte sequence via T-BPTT.
  ; ============================================================================
  Procedure.f TrainSequenceIQCML_old(*net.TIQCMLNet, *seqBytes, seqLen.i)
    Protected maxT.i, t.i, l.i, c.i, d.i, tok.i, targetTok.i
    Protected dMod.i = *net\dModel, nCells.i = *net\cellsPerLayer, nLayers.i = *net\numLayers
    Protected totalLoss.f = 0.0, prob.f, invScale.f, lr.f, invB1.f, invB2.f, dec.f

    If *net = 0 Or *seqBytes = 0 Or seqLen < 2 : ProcedureReturn 0.0 : EndIf
    maxT = seqLen - 1
    If maxT > *net\maxSeqLen : maxT = *net\maxSeqLen : EndIf

    Protected *dStreamRe = AllocAligned32(dMod * 4)
    Protected *dStreamIm = AllocAligned32(dMod * 4)
    Protected *dzNextRe  = AllocAligned32(nLayers * nCells * 4)
    Protected *dzNextIm  = AllocAligned32(nLayers * nCells * 4)
    Protected Dim stepProbs.f(maxT - 1, 255)

    ResetIQCMLState(*net)
    For t = 0 To maxT - 1
      tok       = PeekA(*seqBytes + t)
      targetTok = PeekA(*seqBytes + t + 1)
      StepIQCML(*net, tok, t)
      CopyMemory(*net\probs, @stepProbs(t, 0), 256 * 4)
      prob = stepProbs(t, targetTok)
      If prob < 1e-12 : prob = 1e-12 : EndIf
      totalLoss - Log(prob)
    Next

    For t = maxT - 1 To 0 Step -1
      tok       = PeekA(*seqBytes + t)
      targetTok = PeekA(*seqBytes + t + 1)
      CopyMemory(@stepProbs(t, 0), *net\probs, 256 * 4)
      For l = 0 To nLayers - 1 : *net\layers(l)\stepIdx = t + 1 : Next
      BackwardReadoutStep(*net, targetTok, t, *dStreamRe, *dStreamIm)
      For l = nLayers - 1 To 0 Step -1
        BackwardLayerSoA(@*net\layers(l), t, *dStreamRe, *dStreamIm, *dzNextRe + l * nCells * 4, *dzNextIm + l * nCells * 4)
      Next
      For d = 0 To dMod - 1
        PokeF(*net\gEmbedRe + (tok * dMod + d) * 4, PeekF(*net\gEmbedRe + (tok * dMod + d) * 4) + PeekF(*dStreamRe + d * 4))
        PokeF(*net\gEmbedIm + (tok * dMod + d) * 4, PeekF(*net\gEmbedIm + (tok * dMod + d) * 4) + PeekF(*dStreamIm + d * 4))
      Next
    Next

    *net\adamStep + 1
    invScale = 1.0 / maxT
    lr       = *net\learningRate / (1.0 + 0.004 * *net\adamStep)
    invB1    = 1.0 / (1.0 - Pow(0.9, *net\adamStep))
    invB2    = 1.0 / (1.0 - Pow(0.999, *net\adamStep))

    AdamUpdateBuffer(*net\embedRe, *net\gEmbedRe, *net\mEmbedRe, *net\vEmbedRe, 256 * dMod, lr, invB1, invB2)
    AdamUpdateBuffer(*net\readoutWRe, *net\gReadoutWRe, *net\mReadoutWRe, *net\vReadoutWRe, 256 * dMod, lr, invB1, invB2)
    AdamUpdateBuffer(*net\readoutWIm, *net\gReadoutWIm, *net\mReadoutWIm, *net\vReadoutWIm, 256 * dMod, lr, invB1, invB2)
    AdamUpdateBuffer(*net\readoutB, *net\gReadoutB, *net\mReadoutB, *net\vReadoutB, 256, lr, invB1, invB2)

    For l = 0 To nLayers - 1
      With *net\layers(l)
        AdamUpdateBuffer(\f0, \gF0, \mF0, \vF0, nCells, lr * 0.5, invB1, invB2)
        AdamUpdateBuffer(\fd, \gFd, \mFd, \vFd, nCells, lr * 0.1, invB1, invB2)
        AdamUpdateBuffer(\thetaDecay, \gDecay, \mDecay, \vDecay, nCells, lr * 0.2, invB1, invB2)
        AdamUpdateBuffer(\gainRe, \gGainRe, \mGainRe, \vGainRe, nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\gainIm, \gGainIm, \mGainIm, \vGainIm, nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\projWRe, \gProjWRe, \mProjWRe, \vProjWRe, dMod * nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\projWIm, \gProjWIm, \mProjWIm, \vProjWIm, dMod * nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\projBRe, \gProjBRe, \mProjBRe, \vProjBRe, dMod, lr, invB1, invB2)
        AdamUpdateBuffer(\projBIm, \gProjBIm, \mProjBIm, \vProjBIm, dMod, lr, invB1, invB2)
        AdamUpdateBuffer(\interWRe, \gInterWRe, \mInterWRe, \vInterWRe, dMod * nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\interWIm, \gInterWIm, \mInterWIm, \vInterWIm, dMod * nCells, lr, invB1, invB2)
        If \streamMode = #IQCML_Mode_Envelope
          AdamUpdateBuffer(\demodRe, \gDemodRe, \mDemodRe, \vDemodRe, nCells, lr, invB1, invB2)
          AdamUpdateBuffer(\demodIm, \gDemodIm, \mDemodIm, \vDemodIm, nCells, lr, invB1, invB2)
          AdamUpdateBuffer(\envWRe, \gEnvWRe, \mEnvWRe, \vEnvWRe, dMod * nCells, lr, invB1, invB2)
        EndIf

        For c = 0 To nCells - 1
          dec = PeekF(\thetaDecay + c * 4)
          If dec < 0.50 : PokeF(\thetaDecay + c * 4, 0.50) : EndIf
          If dec > 0.998 : PokeF(\thetaDecay + c * 4, 0.998) : EndIf
        Next
      EndWith
    Next
    
    FreeAligned32(*dStreamRe) : FreeAligned32(*dStreamIm)
    FreeAligned32(*dzNextRe)  : FreeAligned32(*dzNextIm)
    ProcedureReturn totalLoss * invScale
  EndProcedure
  
  Procedure.f TrainSequenceIQCML(*net.TIQCMLNet, *seqBytes, seqLen.i)
    Protected maxT.i, t.i, l.i, c.i, d.i, tok.i, targetTok.i
    Protected dMod.i = *net\dModel, nCells.i = *net\cellsPerLayer, nLayers.i = *net\numLayers
    Protected totalLoss.f = 0.0, prob.f, invScale.f, lr.f, invB1.f, invB2.f, dec.f

    If *net = 0 Or *seqBytes = 0 Or seqLen < 2 : ProcedureReturn 0.0 : EndIf
    maxT = seqLen - 1
    If maxT > *net\maxSeqLen : maxT = *net\maxSeqLen : EndIf

    Protected *dStreamRe = AllocAligned32(dMod * 4)
    Protected *dStreamIm = AllocAligned32(dMod * 4)
    Protected *dzNextRe  = AllocAligned32(nLayers * nCells * 4)
    Protected *dzNextIm  = AllocAligned32(nLayers * nCells * 4)
    Protected Dim stepProbs.f(maxT - 1, 255)

    ResetIQCMLState(*net)
    For t = 0 To maxT - 1
      tok       = PeekA(*seqBytes + t)
      targetTok = PeekA(*seqBytes + t + 1)
      StepIQCML(*net, tok, t)
      CopyMemory(*net\probs, @stepProbs(t, 0), 256 * 4)
      prob = stepProbs(t, targetTok)
      If prob < 1e-12 : prob = 1e-12 : EndIf
      totalLoss - Log(prob)
    Next

    For t = maxT - 1 To 0 Step -1
      tok       = PeekA(*seqBytes + t)
      targetTok = PeekA(*seqBytes + t + 1)
      CopyMemory(@stepProbs(t, 0), *net\probs, 256 * 4)
      For l = 0 To nLayers - 1 : *net\layers(l)\stepIdx = t + 1 : Next
      BackwardReadoutStep(*net, targetTok, t, *dStreamRe, *dStreamIm)
      For l = nLayers - 1 To 0 Step -1
        BackwardLayerSoA(@*net\layers(l), t, *dStreamRe, *dStreamIm, *dzNextRe + l * nCells * 4, *dzNextIm + l * nCells * 4)
      Next
      For d = 0 To dMod - 1
        PokeF(*net\gEmbedRe + (tok * dMod + d) * 4, PeekF(*net\gEmbedRe + (tok * dMod + d) * 4) + PeekF(*dStreamRe + d * 4))
        PokeF(*net\gEmbedIm + (tok * dMod + d) * 4, PeekF(*net\gEmbedIm + (tok * dMod + d) * 4) + PeekF(*dStreamIm + d * 4))
      Next
    Next

    *net\adamStep + 1
    invScale = 1.0 / maxT
    lr       = *net\learningRate / (1.0 + 0.004 * *net\adamStep)
    invB1    = 1.0 / (1.0 - Pow(0.9, *net\adamStep))
    invB2    = 1.0 / (1.0 - Pow(0.999, *net\adamStep))

    AdamUpdateBuffer(*net\embedRe, *net\gEmbedRe, *net\mEmbedRe, *net\vEmbedRe, 256 * dMod, lr, invB1, invB2)
    AdamUpdateBuffer(*net\readoutWRe, *net\gReadoutWRe, *net\mReadoutWRe, *net\vReadoutWRe, 256 * dMod, lr, invB1, invB2)
    AdamUpdateBuffer(*net\readoutWIm, *net\gReadoutWIm, *net\mReadoutWIm, *net\vReadoutWIm, 256 * dMod, lr, invB1, invB2)
    AdamUpdateBuffer(*net\readoutB, *net\gReadoutB, *net\mReadoutB, *net\vReadoutB, 256, lr, invB1, invB2)

    Protected nClu.i, cluSize.i, dClu.i, cStart.i, cLen.i, rowOff.i

    For l = 0 To nLayers - 1
      With *net\layers(l)
        AdamUpdateBuffer(\f0, \gF0, \mF0, \vF0, nCells, lr * 0.5, invB1, invB2)
        AdamUpdateBuffer(\fd, \gFd, \mFd, \vFd, nCells, lr * 0.1, invB1, invB2)
        AdamUpdateBuffer(\thetaDecay, \gDecay, \mDecay, \vDecay, nCells, lr * 0.2, invB1, invB2)
        AdamUpdateBuffer(\gainRe, \gGainRe, \mGainRe, \vGainRe, nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\gainIm, \gGainIm, \mGainIm, \vGainIm, nCells, lr, invB1, invB2)
        AdamUpdateBuffer(\projBRe, \gProjBRe, \mProjBRe, \vProjBRe, dMod, lr, invB1, invB2)
        AdamUpdateBuffer(\projBIm, \gProjBIm, \mProjBIm, \vProjBIm, dMod, lr, invB1, invB2)

        If \subBandMode And \numClusters > 1
          nClu    = \numClusters
          cluSize = nCells / nClu
          If cluSize < 1 : cluSize = 1 : EndIf
          For d = 0 To dMod - 1
            dClu   = (d * nClu) / dMod
            If dClu >= nClu : dClu = nClu - 1 : EndIf
            cStart = dClu * cluSize
            cLen   = cluSize
            If cStart + cLen > nCells : cLen = nCells - cStart : EndIf
            rowOff = (d * nCells + cStart) * 4

            AdamUpdateBuffer(\projWRe + rowOff, \gProjWRe + rowOff, \mProjWRe + rowOff, \vProjWRe + rowOff, cLen, lr, invB1, invB2)
            AdamUpdateBuffer(\projWIm + rowOff, \gProjWIm + rowOff, \mProjWIm + rowOff, \vProjWIm + rowOff, cLen, lr, invB1, invB2)
            AdamUpdateBuffer(\interWRe + rowOff, \gInterWRe + rowOff, \mInterWRe + rowOff, \vInterWRe + rowOff, cLen, lr, invB1, invB2)
            AdamUpdateBuffer(\interWIm + rowOff, \gInterWIm + rowOff, \mInterWIm + rowOff, \vInterWIm + rowOff, cLen, lr, invB1, invB2)
            If \streamMode = #IQCML_Mode_Envelope
              AdamUpdateBuffer(\envWRe + rowOff, \gEnvWRe + rowOff, \mEnvWRe + rowOff, \vEnvWRe + rowOff, cLen, lr, invB1, invB2)
            EndIf
          Next
        Else
          AdamUpdateBuffer(\projWRe, \gProjWRe, \mProjWRe, \vProjWRe, dMod * nCells, lr, invB1, invB2)
          AdamUpdateBuffer(\projWIm, \gProjWIm, \mProjWIm, \vProjWIm, dMod * nCells, lr, invB1, invB2)
          AdamUpdateBuffer(\interWRe, \gInterWRe, \mInterWRe, \vInterWRe, dMod * nCells, lr, invB1, invB2)
          AdamUpdateBuffer(\interWIm, \gInterWIm, \mInterWIm, \vInterWIm, dMod * nCells, lr, invB1, invB2)
          If \streamMode = #IQCML_Mode_Envelope
            AdamUpdateBuffer(\envWRe, \gEnvWRe, \mEnvWRe, \vEnvWRe, dMod * nCells, lr, invB1, invB2)
          EndIf
        EndIf

        If \streamMode = #IQCML_Mode_Envelope
          AdamUpdateBuffer(\demodRe, \gDemodRe, \mDemodRe, \vDemodRe, nCells, lr, invB1, invB2)
          AdamUpdateBuffer(\demodIm, \gDemodIm, \mDemodIm, \vDemodIm, nCells, lr, invB1, invB2)
        EndIf

        For c = 0 To nCells - 1
          dec = PeekF(\thetaDecay + c * 4)
          If dec < 0.50 : PokeF(\thetaDecay + c * 4, 0.50) : EndIf
          If dec > 0.998 : PokeF(\thetaDecay + c * 4, 0.998) : EndIf
        Next
      EndWith
    Next
    
    FreeAligned32(*dStreamRe) : FreeAligned32(*dStreamIm)
    FreeAligned32(*dzNextRe)  : FreeAligned32(*dzNextIm)
    ProcedureReturn totalLoss * invScale
  EndProcedure

  ; ============================================================================
  ; NAME: VerifyGradientsIQCML
  ; DESC: Validates analytical complex T-BPTT gradients against central finite
  ; DESC: differences (supports both Dense and Block-Diagonal Sub-Band modes).
  ; ============================================================================
  Procedure.i VerifyGradientsIQCML(eps.d = 1e-4, subBandMode.i = #True)
    Protected seq$ = "IQCML"
    Protected seqLen.i = 5, maxT.i = 4, t.i, l.i, d.i, tok.i, targetTok.i
    Protected *buf = AllocateMemory(seqLen + 1)
    PokeS(*buf, seq$, seqLen, #PB_Ascii)

    Protected *net.TIQCMLNet = CreateIQCMLNet(8, 1, 8, 2, 8, 0.001, #IQCML_Mode_PhaseCoherent, subBandMode)
    Protected dMod.i = *net\dModel, nCells.i = *net\cellsPerLayer, nLayers.i = *net\numLayers
    Protected *dStreamRe = AllocAligned32(dMod * 4)
    Protected *dStreamIm = AllocAligned32(dMod * 4)
    Protected *dzNextRe  = AllocAligned32(nLayers * nCells * 4)
    Protected *dzNextIm  = AllocAligned32(nLayers * nCells * 4)
    Protected Dim stepProbs.f(maxT - 1, 255)
    Protected ok.i = #True, invScale.f = 1.0 / maxT

    For d = 0 To 256 * dMod - 1
      PokeF(*net\readoutWRe + d * 4, PeekF(*net\readoutWRe + d * 4) * 4.0)
      PokeF(*net\readoutWIm + d * 4, PeekF(*net\readoutWIm + d * 4) * 4.0)
    Next

    ResetIQCMLState(*net)
    For t = 0 To maxT - 1
      tok = PeekA(*buf + t)
      StepIQCML(*net, tok, t)
      CopyMemory(*net\probs, @stepProbs(t, 0), 256 * 4)
    Next

    For t = maxT - 1 To 0 Step -1
      tok       = PeekA(*buf + t)
      targetTok = PeekA(*buf + t + 1)
      CopyMemory(@stepProbs(t, 0), *net\probs, 256 * 4)
      For l = 0 To nLayers - 1 : *net\layers(l)\stepIdx = t + 1 : Next
      BackwardReadoutStep(*net, targetTok, t, *dStreamRe, *dStreamIm)
      For l = nLayers - 1 To 0 Step -1
        BackwardLayerSoA(@*net\layers(l), t, *dStreamRe, *dStreamIm, *dzNextRe + l * nCells * 4, *dzNextIm + l * nCells * 4)
      Next
      For d = 0 To dMod - 1
        PokeF(*net\gEmbedRe + (tok * dMod + d) * 4, PeekF(*net\gEmbedRe + (tok * dMod + d) * 4) + PeekF(*dStreamRe + d * 4))
        PokeF(*net\gEmbedIm + (tok * dMod + d) * 4, PeekF(*net\gEmbedIm + (tok * dMod + d) * 4) + PeekF(*dStreamIm + d * 4))
      Next
    Next

    PrintN("--- Wirtinger Complex Gradient Verification (SubBand=" + Str(subBandMode) + ") ---")
    tok = PeekA(*buf + 0)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\layers(0)\f0 + 4,         PeekF(*net\layers(0)\gF0 + 4) * invScale,         "L0.f0[1]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\layers(0)\fd + 4,         PeekF(*net\layers(0)\gFd + 4) * invScale,         "L0.fd[1]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\layers(0)\thetaDecay + 4, PeekF(*net\layers(0)\gDecay + 4) * invScale,      "L0.decay[1]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\layers(0)\gainRe + 4,     PeekF(*net\layers(0)\gGainRe + 4) * invScale,     "L0.gainRe[1]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\layers(0)\gainIm + 4,     PeekF(*net\layers(0)\gGainIm + 4) * invScale,     "L0.gainIm[1]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\layers(0)\projWIm + 12,   PeekF(*net\layers(0)\gProjWIm + 12) * invScale,   "L0.projWIm[3]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\embedIm + tok * dMod * 4, PeekF(*net\gEmbedIm + tok * dMod * 4) * invScale, "EmbedIm[tok,0]", eps)
    ok & CheckSingleParamGrad(*net, *buf, seqLen, *net\readoutWIm + 67 * dMod * 4, PeekF(*net\gReadoutWIm + 67 * dMod * 4) * invScale, "ReadoutWIm['C']", eps)

    FreeAligned32(*dStreamRe) : FreeAligned32(*dStreamIm)
    FreeAligned32(*dzNextRe)  : FreeAligned32(*dzNextIm)
    FreeIQCMLNet(*net)
    FreeMemory(*buf)
    ProcedureReturn ok
  EndProcedure

  ; ============================================================================
  ; NAME: UpdateIQCMLClusters
  ; ============================================================================
  Procedure UpdateIQCMLClusters(*net.TIQCMLNet, muteThreshold.f = 0.0)
    Protected l.i, clu.i, c.i, nCells.i, nClu.i
    Protected zr.f, zi.f, mag.f, sumE.f, sumUnitRe.f, sumUnitIm.f, cnt.i, maskVal.f

    If *net = 0 : ProcedureReturn : EndIf
    nCells = *net\cellsPerLayer

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        nClu = \numClusters
        For clu = 0 To nClu - 1
          sumE = 0.0 : sumUnitRe = 0.0 : sumUnitIm = 0.0 : cnt = 0
          For c = 0 To nCells - 1
            If PeekL(\clusterId + c * 4) = clu
              zr  = PeekF(\zRe + c * 4) : zi = PeekF(\zIm + c * 4)
              mag = Sqr(zr * zr + zi * zi)
              sumE + (zr * zr + zi * zi)
              If mag > 1e-6
                sumUnitRe + (zr / mag) : sumUnitIm + (zi / mag)
              EndIf
              cnt + 1
            EndIf
          Next

          If cnt > 0
            \clusters(clu)\avgEnergy   = sumE / cnt
            \clusters(clu)\avgPhaseCoh = Sqr(sumUnitRe * sumUnitRe + sumUnitIm * sumUnitIm) / cnt
          Else
            \clusters(clu)\avgEnergy   = 0.0
            \clusters(clu)\avgPhaseCoh = 0.0
          EndIf

          If muteThreshold > 0.0 And \clusters(clu)\avgEnergy < muteThreshold
            \clusters(clu)\muted = #True : maskVal = 0.0
          Else
            \clusters(clu)\muted = #False : maskVal = 1.0
          EndIf

          For c = 0 To nCells - 1
            If PeekL(\clusterId + c * 4) = clu
              PokeF(\activeMask + c * 4, maskVal)
            EndIf
          Next
        Next
      EndWith
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: SampleNextTokenIQCML
  ; ============================================================================
  Procedure.i SampleNextTokenIQCML(*net.TIQCMLNet, temperature.f = 0.8)
    Protected v.i, bestTok.i = 0, bestP.f = -1.0
    Protected p.f, r.f, cum.f = 0.0, sumW.f = 0.0
    Protected Dim w.f(255)

    If *net = 0 : ProcedureReturn 0 : EndIf
    If temperature <= 0.05
      For v = 0 To 255
        p = PeekF(*net\probs + v * 4)
        If p > bestP : bestP = p : bestTok = v : EndIf
      Next
      ProcedureReturn bestTok
    EndIf

    For v = 0 To 255
      p = PeekF(*net\probs + v * 4)
      If p > 1e-12
        w(v) = Pow(p, 1.0 / temperature)
        sumW + w(v)
      EndIf
    Next

    If sumW <= 0.0 : ProcedureReturn 0 : EndIf
    r = (Random(1000000) / 1000000.0) * sumW
    For v = 0 To 255
      cum + w(v)
      If r <= cum : ProcedureReturn v : EndIf
    Next
    ProcedureReturn 255
  EndProcedure
  
  ; ============================================================================
  ; NAME: TrainTextIQCML
  ; ============================================================================
  Procedure.f TrainTextIQCML(*net.TIQCMLNet, text$, lr.f = -1.0)
    Protected byteLen.i = StringByteLength(text$, #PB_Ascii)
    Protected *buf, loss.f, baseLr.f
    If *net = 0 Or byteLen < 2 : ProcedureReturn 0.0 : EndIf
    If lr > 0.0 : *net\learningRate = lr : EndIf
    baseLr = *net\learningRate

    *buf = AllocateMemory(byteLen + 1)
    If *buf = 0 : ProcedureReturn 0.0 : EndIf
    PokeS(*buf, text$, byteLen, #PB_Ascii)
    loss = TrainSequenceIQCML(*net, *buf, byteLen)
    FreeMemory(*buf)

    Protected sep$ = #LF$ + #LF$
    Protected count.i = CountString(text$, sep$) + 1
    If count > 1
      Protected k.i, part$, pLen.i, *pBuf
      *net\learningRate = baseLr * 0.5
      For k = 1 To count
        part$ = StringField(text$, k, sep$)
        pLen  = StringByteLength(part$, #PB_Ascii)
        If pLen >= 4
          *pBuf = AllocateMemory(pLen + 1)
          If *pBuf
            PokeS(*pBuf, part$, pLen, #PB_Ascii)
            TrainSequenceIQCML(*net, *pBuf, pLen)
            FreeMemory(*pBuf)
          EndIf
        EndIf
      Next
      *net\learningRate = baseLr
    EndIf
    ProcedureReturn loss
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateIQCML
  ; ============================================================================
  Procedure.s GenerateIQCML(*net.TIQCMLNet, prompt$, maxNewTokens.i = 120, temperature.f = 0.12, stopToken$ = "")
    Protected pLen.i = StringByteLength(prompt$, #PB_Ascii)
    Protected *pBuf, i.i, tok.i, out$ = prompt$, gen$ = ""
    If *net = 0 : ProcedureReturn prompt$ : EndIf

    ResetIQCMLState(*net)
    If pLen > 0
      *pBuf = AllocateMemory(pLen + 1)
      If *pBuf
        PokeS(*pBuf, prompt$, pLen, #PB_Ascii)
        For i = 0 To pLen - 1
          tok = PeekA(*pBuf + i)
          StepIQCML(*net, tok, -1)
        Next
        FreeMemory(*pBuf)
      EndIf
    EndIf

    For i = 1 To maxNewTokens
      tok = SampleNextTokenIQCML(*net, temperature)
      If tok = 0 : Break : EndIf
      gen$ + Chr(tok)
      out$ + Chr(tok)
      If stopToken$ <> "" And FindString(gen$, stopToken$, 1) > 0
        Break
      EndIf
      StepIQCML(*net, tok, -1)
    Next
    ProcedureReturn out$
  EndProcedure

  ; ============================================================================
  ; NAME: MuteClusterIQCML
  ; ============================================================================
  Procedure MuteClusterIQCML(*net.TIQCMLNet, layerIdx.i, clusterIdx.i, muteState.i)
    Protected c.i, maskVal.f
    If *net = 0 Or layerIdx < 0 Or layerIdx >= *net\numLayers : ProcedureReturn : EndIf
    If clusterIdx < 0 Or clusterIdx >= *net\layers(layerIdx)\numClusters : ProcedureReturn : EndIf

    With *net\layers(layerIdx)
      If muteState
        \clusters(clusterIdx)\muted = #True : maskVal = 0.0
      Else
        \clusters(clusterIdx)\muted = #False : maskVal = 1.0
      EndIf

      For c = 0 To \numCells - 1
        If PeekL(\clusterId + c * 4) = clusterIdx
          PokeF(\activeMask + c * 4, maskVal)
          If muteState
            PokeF(\zRe + c * 4, 0.0)
            PokeF(\zIm + c * 4, 0.0)
          EndIf
        EndIf
      Next
    EndWith
  EndProcedure
  
  ; ============================================================================
  ; NAME: StepIQCMLComplex & TrainComplexSequenceIQCML
  ; ============================================================================
  Procedure StepIQCMLComplex(*net.TIQCMLNet, *inRe, *inIm, histIdx.i = -1, *outRe = 0, *outIm = 0)
    Protected dMod.i = *net\dModel, l.i
    If *net = 0 Or *inRe = 0 : ProcedureReturn : EndIf

    CopyMemory(*inRe, *net\curVecRe, dMod * 4)
    If *inIm And *net\streamMode = #IQCML_Mode_PhaseCoherent
      CopyMemory(*inIm, *net\curVecIm, dMod * 4)
    Else
      FillMemory(*net\curVecIm, dMod * 4, 0)
    EndIf

    For l = 0 To *net\numLayers - 1
      StepLayerSoA(@*net\layers(l), *net\curVecRe, *net\curVecIm, histIdx)
    Next

    If histIdx >= 0
      CopyMemory(*net\curVecRe, *net\histTopRe + histIdx * dMod * 4, dMod * 4)
      CopyMemory(*net\curVecIm, *net\histTopIm + histIdx * dMod * 4, dMod * 4)
    EndIf
    If *outRe : CopyMemory(*net\curVecRe, *outRe, dMod * 4) : EndIf
    If *outIm : CopyMemory(*net\curVecIm, *outIm, dMod * 4) : EndIf
  EndProcedure
  
  ; Without Subband
  Procedure.f TrainComplexSequenceIQCML_old(*net.TIQCMLNet, *seqRe, *seqIm, seqLen.i, lr.f = -1.0)
    Protected dMod.i = *net\dModel, nCells.i = *net\cellsPerLayer
    Protected t.i, l.i, d.i, offset.i, nextOff.i
    Protected totalLoss.f = 0.0, predRe.f, predIm.f, targRe.f, targIm.f, diffRe.f, diffIm.f

    If *net = 0 Or *seqRe = 0 Or seqLen < 2 : ProcedureReturn 0.0 : EndIf
    If seqLen > *net\maxSeqLen : seqLen = *net\maxSeqLen : EndIf
    If lr > 0.0 : *net\learningRate = lr : EndIf

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        FillMemory(\gF0, nCells * 4, 0) : FillMemory(\gFd, nCells * 4, 0) : FillMemory(\gDecay, nCells * 4, 0)
        FillMemory(\gGainRe, nCells * 4, 0) : FillMemory(\gGainIm, nCells * 4, 0)
        FillMemory(\gProjWRe, dMod * nCells * 4, 0) : FillMemory(\gProjWIm, dMod * nCells * 4, 0)
        FillMemory(\gProjBRe, dMod * 4, 0) : FillMemory(\gProjBIm, dMod * 4, 0)
        FillMemory(\gInterWRe, dMod * nCells * 4, 0) : FillMemory(\gInterWIm, dMod * nCells * 4, 0)
        FillMemory(\gDemodRe, nCells * 4, 0) : FillMemory(\gDemodIm, nCells * 4, 0)
        FillMemory(\gEnvWRe, dMod * nCells * 4, 0)
      EndWith
    Next
    ResetIQCMLState(*net)

    For t = 0 To seqLen - 2
      offset = t * dMod * 4
      If *seqIm : StepIQCMLComplex(*net, *seqRe + offset, *seqIm + offset, t)
      Else      : StepIQCMLComplex(*net, *seqRe + offset, 0, t) : EndIf

      nextOff = (t + 1) * dMod * 4
      For d = 0 To dMod - 1
        predRe = PeekF(*net\curVecRe + d * 4) : predIm = PeekF(*net\curVecIm + d * 4)
        targRe = PeekF(*seqRe + nextOff + d * 4)
        targIm = 0.0 : If *seqIm : targIm = PeekF(*seqIm + nextOff + d * 4) : EndIf
        diffRe = predRe - targRe : diffIm = predIm - targIm
        totalLoss + (diffRe * diffRe + diffIm * diffIm)
      Next
    Next

    Protected *dStreamRe = AllocAligned32(dMod * 4), *dStreamIm = AllocAligned32(dMod * 4)
    Protected *dzNextRe  = AllocAligned32(*net\numLayers * nCells * 4)
    Protected *dzNextIm  = AllocAligned32(*net\numLayers * nCells * 4)
    Protected invScale.f = 1.0 / ((seqLen - 1) * dMod)

    For t = seqLen - 2 To 0 Step -1
      offset = t * dMod * 4 : nextOff = (t + 1) * dMod * 4
      For d = 0 To dMod - 1
        predRe = PeekF(*net\histTopRe + offset + d * 4) : predIm = PeekF(*net\histTopIm + offset + d * 4)
        targRe = PeekF(*seqRe + nextOff + d * 4)
        targIm = 0.0 : If *seqIm : targIm = PeekF(*seqIm + nextOff + d * 4) : EndIf
        PokeF(*dStreamRe + d * 4, 2.0 * (predRe - targRe) * invScale)
        PokeF(*dStreamIm + d * 4, 2.0 * (predIm - targIm) * invScale)
      Next
      For l = *net\numLayers - 1 To 0 Step -1
        BackwardLayerSoA(@*net\layers(l), t, *dStreamRe, *dStreamIm, *dzNextRe + l * nCells * 4, *dzNextIm + l * nCells * 4)
      Next
    Next

    *net\adamStep + 1
    Protected curLr.f = *net\learningRate
    Protected invB1.f = 1.0 / (1.0 - Pow(0.9, *net\adamStep))
    Protected invB2.f = 1.0 / (1.0 - Pow(0.999, *net\adamStep))

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        AdamUpdateBuffer(\f0, \gF0, \mF0, \vF0, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\fd, \gFd, \mFd, \vFd, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\thetaDecay, \gDecay, \mDecay, \vDecay, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\gainRe, \gGainRe, \mGainRe, \vGainRe, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\gainIm, \gGainIm, \mGainIm, \vGainIm, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\projWRe, \gProjWRe, \mProjWRe, \vProjWRe, dMod * nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\projWIm, \gProjWIm, \mProjWIm, \vProjWIm, dMod * nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\projBRe, \gProjBRe, \mProjBRe, \vProjBRe, dMod, curLr, invB1, invB2)
        AdamUpdateBuffer(\projBIm, \gProjBIm, \mProjBIm, \vProjBIm, dMod, curLr, invB1, invB2)
        AdamUpdateBuffer(\interWRe, \gInterWRe, \mInterWRe, \vInterWRe, dMod * nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\interWIm, \gInterWIm, \mInterWIm, \vInterWIm, dMod * nCells, curLr, invB1, invB2)
      EndWith
    Next

    FreeAligned32(*dStreamRe) : FreeAligned32(*dStreamIm)
    FreeAligned32(*dzNextRe)  : FreeAligned32(*dzNextIm)
    ProcedureReturn totalLoss * invScale
  EndProcedure
  
  ; with subband
  Procedure.f TrainComplexSequenceIQCML(*net.TIQCMLNet, *seqRe, *seqIm, seqLen.i, lr.f = -1.0)
    Protected dMod.i = *net\dModel, nCells.i = *net\cellsPerLayer
    Protected t.i, l.i, d.i, offset.i, nextOff.i
    Protected totalLoss.f = 0.0, predRe.f, predIm.f, targRe.f, targIm.f, diffRe.f, diffIm.f
    Protected nClu.i, cluSize.i, dClu.i, cStart.i, cLen.i, rowOff.i, c.i, dec.f

    If *net = 0 Or *seqRe = 0 Or seqLen < 2 : ProcedureReturn 0.0 : EndIf
    If seqLen > *net\maxSeqLen : seqLen = *net\maxSeqLen : EndIf
    If lr > 0.0 : *net\learningRate = lr : EndIf

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        FillMemory(\gF0, nCells * 4, 0) : FillMemory(\gFd, nCells * 4, 0) : FillMemory(\gDecay, nCells * 4, 0)
        FillMemory(\gGainRe, nCells * 4, 0) : FillMemory(\gGainIm, nCells * 4, 0)
        FillMemory(\gProjWRe, dMod * nCells * 4, 0) : FillMemory(\gProjWIm, dMod * nCells * 4, 0)
        FillMemory(\gProjBRe, dMod * 4, 0) : FillMemory(\gProjBIm, dMod * 4, 0)
        FillMemory(\gInterWRe, dMod * nCells * 4, 0) : FillMemory(\gInterWIm, dMod * nCells * 4, 0)
        FillMemory(\gDemodRe, nCells * 4, 0) : FillMemory(\gDemodIm, nCells * 4, 0)
        FillMemory(\gEnvWRe, dMod * nCells * 4, 0)
      EndWith
    Next
    ResetIQCMLState(*net)

    For t = 0 To seqLen - 2
      offset = t * dMod * 4
      If *seqIm : StepIQCMLComplex(*net, *seqRe + offset, *seqIm + offset, t)
      Else      : StepIQCMLComplex(*net, *seqRe + offset, 0, t) : EndIf

      nextOff = (t + 1) * dMod * 4
      For d = 0 To dMod - 1
        predRe = PeekF(*net\curVecRe + d * 4) : predIm = PeekF(*net\curVecIm + d * 4)
        targRe = PeekF(*seqRe + nextOff + d * 4)
        targIm = 0.0 : If *seqIm : targIm = PeekF(*seqIm + nextOff + d * 4) : EndIf
        diffRe = predRe - targRe : diffIm = predIm - targIm
        totalLoss + (diffRe * diffRe + diffIm * diffIm)
      Next
    Next

    Protected *dStreamRe = AllocAligned32(dMod * 4), *dStreamIm = AllocAligned32(dMod * 4)
    Protected *dzNextRe  = AllocAligned32(*net\numLayers * nCells * 4)
    Protected *dzNextIm  = AllocAligned32(*net\numLayers * nCells * 4)
    Protected invScale.f = 1.0 / ((seqLen - 1) * dMod)

    For t = seqLen - 2 To 0 Step -1
      offset = t * dMod * 4 : nextOff = (t + 1) * dMod * 4
      For d = 0 To dMod - 1
        predRe = PeekF(*net\histTopRe + offset + d * 4) : predIm = PeekF(*net\histTopIm + offset + d * 4)
        targRe = PeekF(*seqRe + nextOff + d * 4)
        targIm = 0.0 : If *seqIm : targIm = PeekF(*seqIm + nextOff + d * 4) : EndIf
        PokeF(*dStreamRe + d * 4, 2.0 * (predRe - targRe) * invScale)
        PokeF(*dStreamIm + d * 4, 2.0 * (predIm - targIm) * invScale)
      Next
      For l = *net\numLayers - 1 To 0 Step -1
        BackwardLayerSoA(@*net\layers(l), t, *dStreamRe, *dStreamIm, *dzNextRe + l * nCells * 4, *dzNextIm + l * nCells * 4)
      Next
    Next

    *net\adamStep + 1
    Protected curLr.f = *net\learningRate
    Protected invB1.f = 1.0 / (1.0 - Pow(0.9, *net\adamStep))
    Protected invB2.f = 1.0 / (1.0 - Pow(0.999, *net\adamStep))

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        AdamUpdateBuffer(\f0, \gF0, \mF0, \vF0, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\fd, \gFd, \mFd, \vFd, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\thetaDecay, \gDecay, \mDecay, \vDecay, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\gainRe, \gGainRe, \mGainRe, \vGainRe, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\gainIm, \gGainIm, \mGainIm, \vGainIm, nCells, curLr, invB1, invB2)
        AdamUpdateBuffer(\projBRe, \gProjBRe, \mProjBRe, \vProjBRe, dMod, curLr, invB1, invB2)
        AdamUpdateBuffer(\projBIm, \gProjBIm, \mProjBIm, \vProjBIm, dMod, curLr, invB1, invB2)

        If \subBandMode And \numClusters > 1
          nClu    = \numClusters
          cluSize = nCells / nClu
          If cluSize < 1 : cluSize = 1 : EndIf
          For d = 0 To dMod - 1
            dClu   = (d * nClu) / dMod
            If dClu >= nClu : dClu = nClu - 1 : EndIf
            cStart = dClu * cluSize
            cLen   = cluSize
            If cStart + cLen > nCells : cLen = nCells - cStart : EndIf
            rowOff = (d * nCells + cStart) * 4

            AdamUpdateBuffer(\projWRe + rowOff, \gProjWRe + rowOff, \mProjWRe + rowOff, \vProjWRe + rowOff, cLen, curLr, invB1, invB2)
            AdamUpdateBuffer(\projWIm + rowOff, \gProjWIm + rowOff, \mProjWIm + rowOff, \vProjWIm + rowOff, cLen, curLr, invB1, invB2)
            AdamUpdateBuffer(\interWRe + rowOff, \gInterWRe + rowOff, \mInterWRe + rowOff, \vInterWRe + rowOff, cLen, curLr, invB1, invB2)
            AdamUpdateBuffer(\interWIm + rowOff, \gInterWIm + rowOff, \mInterWIm + rowOff, \vInterWIm + rowOff, cLen, curLr, invB1, invB2)
            If \streamMode = #IQCML_Mode_Envelope
              AdamUpdateBuffer(\envWRe + rowOff, \gEnvWRe + rowOff, \mEnvWRe + rowOff, \vEnvWRe + rowOff, cLen, curLr, invB1, invB2)
            EndIf
          Next
        Else
          AdamUpdateBuffer(\projWRe, \gProjWRe, \mProjWRe, \vProjWRe, dMod * nCells, curLr, invB1, invB2)
          AdamUpdateBuffer(\projWIm, \gProjWIm, \mProjWIm, \vProjWIm, dMod * nCells, curLr, invB1, invB2)
          AdamUpdateBuffer(\interWRe, \gInterWRe, \mInterWRe, \vInterWRe, dMod * nCells, curLr, invB1, invB2)
          AdamUpdateBuffer(\interWIm, \gInterWIm, \mInterWIm, \vInterWIm, dMod * nCells, curLr, invB1, invB2)
          If \streamMode = #IQCML_Mode_Envelope
            AdamUpdateBuffer(\envWRe, \gEnvWRe, \mEnvWRe, \vEnvWRe, dMod * nCells, curLr, invB1, invB2)
          EndIf
        EndIf

        If \streamMode = #IQCML_Mode_Envelope
          AdamUpdateBuffer(\demodRe, \gDemodRe, \mDemodRe, \vDemodRe, nCells, curLr, invB1, invB2)
          AdamUpdateBuffer(\demodIm, \gDemodIm, \mDemodIm, \vDemodIm, nCells, curLr, invB1, invB2)
        EndIf

        For c = 0 To nCells - 1
          dec = PeekF(\thetaDecay + c * 4)
          If dec < 0.50 : PokeF(\thetaDecay + c * 4, 0.50) : EndIf
          If dec > 0.998 : PokeF(\thetaDecay + c * 4, 0.998) : EndIf
        Next
      EndWith
    Next

    FreeAligned32(*dStreamRe) : FreeAligned32(*dStreamIm)
    FreeAligned32(*dzNextRe)  : FreeAligned32(*dzNextIm)
    ProcedureReturn totalLoss * invScale
  EndProcedure

  ; ============================================================================
  ; NAME: SaveModel & LoadModel (Version 4: Includes subBandMode)
  ; ============================================================================
  Procedure.i SaveModel(*net.TIQCMLNet, filePath$)
    Protected fh.i, l.i, dMod.i, nCells.i, embB.i, cellB.i, projB.i, vecB.i
    If *net = 0 : ProcedureReturn #False : EndIf
    fh = CreateFile(#PB_Any, filePath$)
    If fh = 0 : ProcedureReturn #False : EndIf

    dMod = *net\dModel : nCells = *net\cellsPerLayer
    embB = 256 * dMod * 4 : cellB = nCells * 4 : projB = dMod * nCells * 4 : vecB = dMod * 4

    WriteLong(fh, $4C4D5149) ; Magic "IQML"
    WriteLong(fh, 4)         ; Version 4 (SoA + Complex Interference + StreamMode + SubBandMode)
    WriteLong(fh, dMod) : WriteLong(fh, *net\numLayers) : WriteLong(fh, nCells)
    WriteLong(fh, *net\clustersPerLayer) : WriteLong(fh, *net\maxSeqLen)
    WriteFloat(fh, *net\learningRate) : WriteLong(fh, *net\streamMode) : WriteLong(fh, *net\subBandMode)

    WriteData(fh, *net\embedRe, embB) : WriteData(fh, *net\embedIm, embB)
    WriteData(fh, *net\readoutWRe, embB) : WriteData(fh, *net\readoutWIm, embB) : WriteData(fh, *net\readoutB, 256 * 4)

    For l = 0 To *net\numLayers - 1
      With *net\layers(l)
        WriteData(fh, \f0, cellB) : WriteData(fh, \fd, cellB) : WriteData(fh, \thetaDecay, cellB)
        WriteData(fh, \gainRe, cellB) : WriteData(fh, \gainIm, cellB)
        WriteData(fh, \inChan, cellB) : WriteData(fh, \clusterId, cellB)
        WriteData(fh, \projWRe, projB) : WriteData(fh, \projWIm, projB)
        WriteData(fh, \projBRe, vecB)  : WriteData(fh, \projBIm, vecB)
        WriteData(fh, \interWRe, projB) : WriteData(fh, \interWIm, projB)
        WriteData(fh, \demodRe, cellB) : WriteData(fh, \demodIm, cellB) : WriteData(fh, \envWRe, projB)
      EndWith
    Next
    CloseFile(fh)
    ProcedureReturn #True
  EndProcedure

  Procedure.i LoadModel(filePath$)
    Protected fh.i, magic.l, ver.l, dMod.l, nLayers.l, nCells.l, nClu.l, maxSeq.l, lr.f, sMode.l, sbMode.l
    Protected *net.TIQCMLNet, l.i, embB.i, cellB.i, projB.i, vecB.i

    fh = ReadFile(#PB_Any, filePath$)
    If fh = 0 : ProcedureReturn 0 : EndIf
    magic = ReadLong(fh) : ver = ReadLong(fh)
    If magic <> $4C4D5149 Or (ver <> 3 And ver <> 4) : CloseFile(fh) : ProcedureReturn 0 : EndIf

    dMod = ReadLong(fh) : nLayers = ReadLong(fh) : nCells = ReadLong(fh)
    nClu = ReadLong(fh) : maxSeq = ReadLong(fh) : lr = ReadFloat(fh) : sMode = ReadLong(fh)
    
    If ver >= 4 : sbMode = ReadLong(fh) : Else : sbMode = #False : EndIf
    *net = CreateIQCMLNet(dMod, nLayers, nCells, nClu, maxSeq, lr, sMode, sbMode)
    
    If *net = 0 : CloseFile(fh) : ProcedureReturn 0 : EndIf
    embB = 256 * dMod * 4 : cellB = nCells * 4 : projB = dMod * nCells * 4 : vecB = dMod * 4
    ReadData(fh, *net\embedRe, embB) : ReadData(fh, *net\embedIm, embB)
    ReadData(fh, *net\readoutWRe, embB) : ReadData(fh, *net\readoutWIm, embB) : ReadData(fh, *net\readoutB, 256 * 4)
    
    For l = 0 To nLayers - 1
      With *net\layers(l)
        ReadData(fh, \f0, cellB) : ReadData(fh, \fd, cellB) : ReadData(fh, \thetaDecay, cellB)
        ReadData(fh, \gainRe, cellB) : ReadData(fh, \gainIm, cellB)
        ReadData(fh, \inChan, cellB) : ReadData(fh, \clusterId, cellB)
        ReadData(fh, \projWRe, projB) : ReadData(fh, \projWIm, projB)
        ReadData(fh, \projBRe, vecB)  : ReadData(fh, \projBIm, vecB)
        ReadData(fh, \interWRe, projB) : ReadData(fh, \interWIm, projB)
        ReadData(fh, \demodRe, cellB) : ReadData(fh, \demodIm, cellB) : ReadData(fh, \envWRe, projB)
      EndWith
    Next
    CloseFile(fh)
    ProcedureReturn *net
  EndProcedure
  
EndModule

; ============================================================================
;- Unit Test & Phase-Coherent Sub-Band Benchmark (Main File Execution)
; ============================================================================
CompilerIf #PB_Compiler_IsMainFile

  ; ==========================================================================
  ; Test 1: Multi-Layer Phase-Coherent Sequence Learning & Generation
  ; ==========================================================================
  Procedure RunTest1_SequenceConvergence()
    PrintN("--- Test 1: Phase-Coherent Sequence Learning (2 Layers x 96 Cells, SubBand=#True) ---")
    Protected prompt$ = "Phase-coherent complex oscillators preserve both amplitude and phase across layers! "
    Protected seqLen.i = StringByteLength(prompt$, #PB_Ascii)
    Protected *buf = AllocateMemory(seqLen + 1)
    PokeS(*buf, prompt$, seqLen, #PB_Ascii)

    Protected *net.IQCML::TIQCMLNet = IQCML::CreateIQCMLNet(32, 2, 96, 8, seqLen, 0.005, IQCML::#IQCML_Mode_PhaseCoherent, #True)
    Protected epoch.i, loss.f, i.i, tok.i, out$ = "", startMs.q = ElapsedMilliseconds()

    For epoch = 1 To 300
      loss = IQCML::TrainSequenceIQCML(*net, *buf, seqLen)
      If epoch % 50 = 0
        IQCML::UpdateIQCMLClusters(*net, 0.0)
        PrintN("  Epoch " + RSet(Str(epoch), 3) + " | Loss: " + StrF(loss, 4) +
               " | L1 PhaseCoh: " + StrF(*net\layers(1)\clusters(0)\avgPhaseCoh, 3))
      EndIf
    Next
    PrintN("  Training time: " + Str(ElapsedMilliseconds() - startMs) + " ms")

    IQCML::ResetIQCMLState(*net)
    For i = 0 To 15
      tok = PeekA(*buf + i)
      IQCML::StepIQCML(*net, tok, -1)
      out$ + Chr(tok)
    Next
    For i = 16 To seqLen - 1
      tok = IQCML::SampleNextTokenIQCML(*net, 0.0)
      out$ + Chr(tok)
      IQCML::StepIQCML(*net, tok, -1)
    Next

    PrintN("  Target   : " + prompt$)
    PrintN("  Generated: " + out$)
    IQCML::FreeIQCMLNet(*net)
    FreeMemory(*buf)
    PrintN("")
  EndProcedure

  ; ==========================================================================
  ; Test 2: Wirtinger Gradient Check (Dense vs. Sub-Band Isolation)
  ; ==========================================================================
  Procedure RunTest2_GradientVerification()
    PrintN("--- Test 2: Wirtinger Complex Gradient Check ---")
    If IQCML::VerifyGradientsIQCML(1e-3, #True)
      PrintN("  [PASS] Analytical Wirtinger gradients match finite differences (SubBand=#True)." + Chr(10))
    Else
      PrintN("  [WARN] Gradient check exceeded Float32 tolerance." + Chr(10))
    EndIf
  EndProcedure

  ; ==========================================================================
  ; Test 3: A/B Showcase Benchmark (Dense vs. Block-Diagonal Sub-Band Isolation)
  ; ==========================================================================
  Procedure RunTest3_SubBandShowcase()
    PrintN("==================================================================")
    PrintN("=== SHOWCASE: Dense (0) vs. Block-Diagonal Sub-Band Isolation (1) ===")
    PrintN("==================================================================")

    Define Corpus.s = "Chirp-Gabor resonators process language directly in the frequency domain." + #LF$ +
                      "Each neuron oscillates at a carrier frequency and retains temporal context." + #LF$ + #LF$ +
                      "Procedure.i AddInt(a.i, b.i)" + #LF$ +
                      "  Protected res.i = a + b" + #LF$ +
                      "  ProcedureReturn res" + #LF$ +
                      "EndProcedure" + #LF$ + #LF$ +
                      "Procedure.f MixVal(a.f, b.f)" + #LF$ +
                      "  Protected res.f = (a + b) * 0.5" + #LF$ +
                      "  ProcedureReturn res" + #LF$ +
                      "EndProcedure" + #LF$ + #LF$ +
                      "Procedure.f SumFloat(a.f, b.f)" + #LF$ +
                      "  Protected res.f = a + b" + #LF$ +
                      "  ProcedureReturn res" + #LF$ +
                      "EndProcedure" + #LF$

    Define mode.i, *net.IQCML::TIQCMLNet, tStart.q, ep.l, loss.f, lr.f
    Define modelFile.s = GetTemporaryDirectory() + "iqcml_v2_showcase.iqml"

    For mode = 0 To 1
      PrintN(Chr(10) + "--- Run with subBandMode = " + Str(mode) + " (0=Dense, 1=Sub-Band Isolated) ---")
      *net = IQCML::CreateIQCMLNet(48, 2, 128, 4, 512, 0.0045, IQCML::#IQCML_Mode_PhaseCoherent, mode)
      tStart = ElapsedMilliseconds() : lr = 0.008

      For ep = 1 To 120
        loss = IQCML::TrainTextIQCML(*net, Corpus, lr)
        lr * 0.998
        If ep % 40 = 0
          PrintN("  Epoch " + RSet(Str(ep), 3, "0") + " | Loss: " + StrF(loss, 4) + " | Time: " + Str(ElapsedMilliseconds() - tStart) + " ms")
        EndIf
      Next

      ; Verify SaveModel / LoadModel v4 serialization
      IQCML::SaveModel(*net, modelFile)
      IQCML::FreeIQCMLNet(*net)
      *net = IQCML::LoadModel(modelFile)

      PrintN(Chr(10) + "--- 1. Domain A (Natural Language) ---")
      PrintN(IQCML::GenerateIQCML(*net, "Chirp", 180, 0.0, #LF$ + #LF$))

      PrintN(Chr(10) + "--- 2. Domain B (Unseen Function Name: CalcAvg) ---")
      PrintN(IQCML::GenerateIQCML(*net, "Procedure.f CalcAvg(a.f, b.f)", 120, 0.0, "EndProcedure"))

      If mode = 1
        PrintN(Chr(10) + "--- 3. SURGERY: Layer 0 Cluster 0 (High-Frequency) MUTED ---")
        IQCML::MuteClusterIQCML(*net, 0, 0, #True)
        PrintN(IQCML::GenerateIQCML(*net, "Procedure.f MixVal(a.f, b.f)", 120, 0.12, "EndProcedure"))
        IQCML::MuteClusterIQCML(*net, 0, 0, #False)
      EndIf

      IQCML::FreeIQCMLNet(*net)
    Next
    DeleteFile(modelFile)
  EndProcedure

  OpenConsole()
  PrintN("======================================================================")
  PrintN("  PbfW_Module_IQCML v2 - Sub-Band & Phase-Coherent Verification Suite")
  PrintN("======================================================================")
  RunTest1_SequenceConvergence()
  RunTest2_GradientVerification()
  RunTest3_SubBandShowcase()
  PrintN(Chr(10) + "All tests completed. Press Enter to exit.")
  Input()
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 1768
; FirstLine = 1763
; Folding = --------
; Optimizer
; CPU = 5
; CompileSourceDirectory
; Compiler = PureBasic 6.50 - C Backend (Windows - x64)