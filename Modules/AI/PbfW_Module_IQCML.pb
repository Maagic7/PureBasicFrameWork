; ===========================================================================
;  FILE : PbfW_Module_IQCML.pb
;  NAME : In-Phase/Quadrature/Chirp/Gabor - Mulitlayer AI [IQCML::]
;  DESC : CPU Prototype for stacked residual Chirp-Gabor layers with
;         functional frequency clusters, live cluster muting (ablation),
;         and T-BPTT Adam training.
; ===========================================================================

; ============================================================================
; ARCHITECTURAL NOTES & EMPIRICAL BENCHMARK LOG (FOR FUTURE AI SESSIONS)
; ============================================================================
; 1. ARCHITECTURE OVERVIEW (IQCML::):
;    - Stacked causal In-Phase/Quadrature Chirp-Gabor resonator layers coupled
;      via a unified residual stream: x_{l+1} = x_l + ProjW_l * Feat_l + ProjB_l.
;    - Compact residual bottleneck (dModel = 32..48) reduces final Softmax
;      readout cost by ~15-18x vs. flat single-layer projection, making the
;      PureBasic C-backend fast enough on CPU without OpenCL overhead.
;    - Each layer partitions its cells into frequency-specialized clusters
;      (Cluster 0 = high-freq / fast decay -> local syntax; higher clusters =
;      low-freq / slow decay -> long-range block & semantic context).
;
; 2. EMPIRICAL TEST RESULTS & CLUSTER ABLATION FINDINGS:
;    - Test 1 (Nested PureBasic Control Flow, dModel=32, 2 Layers x 48 Cells,
;      4 Clusters/Layer): Converges to Loss 0.0018 in 250 epochs.
;      * Muting Layer 0 / Cluster 0 destroys fine syntax, operators, and
;        parentheses alignment while preserving coarse block rhythm.
;      * Muting Layer 0 / Cluster 2 breaks block termination (EndProcedure).
;      * Muting Layer 1 / Cluster 1 shifts indentation by 1 space (residual
;        fine-tuning behavior).
;    - Test 2 (Multi-Function Context: .i SumTo, .f MixFloat, .s TagName,
;      dModel=48, 2 Layers x 64 Cells): Converges to Loss 0.0101 in 350 epochs;
;      generates all 3 distinct return-type functions with 100% byte accuracy.
;      * CRITICAL TRAINING RULE: Because Chirp oscillators track stepIdx from
;        t=0, multi-section corpora MUST also train individual sections from
;        stepIdx=0 (ResetState) so prompts starting mid-corpus lock cleanly.
;      * Muting Layer 1 / Cluster 0 causes cross-function attractor drift at
;        the signature-to-body newline boundary (e.g., jumping from MixFloat
;        into SumTo or mixing return variables 'out' vs 'res'), proving Layer 1
;        stores high-level function/type identity across lines.
;
; 3. NEXT EVOLUTIONARY MILESTONES (DO NOT RE-INVENT):
;    - Binary model persistence (SaveNet / LoadNet).
;    - Layer-wise Knowledge Distillation from offline .safetensors models:
;      Reuse teacher tokenizer + frozen embed_tokens.weight + lm_head.weight,
;      and train stacked IQCML layers via MSE/Cosine loss to match teacher
;      hidden residual states layer-by-layer.
; ============================================================================

EnableExplicit

DeclareModule IQCML       ; IQC Multi-Layer
  
  #VOCAB_SIZE   = 256
  
  EnumerationBinary
    #FLAG_LOCKED ; 1
    #FLAG_MUTED  ; 2
  EndEnumeration
  
  Structure TIQCCluster
    clusterId.l     ; Cluster index within layer (0 .. numClusters - 1)
    startCell.l     ; First cell index in layer
    cellCount.l     ; Number of cells in this cluster (even)
    freqMin.f       ; Initial min base frequency f0
    freqMax.f       ; Initial max base frequency f0
    decayInit.f     ; Initial thetaDecay logit
    muted.b         ; #True = zero out cluster contribution during inference
    locked.b        ; #True = freeze cluster weights during training
  EndStructure

  Structure TIQCCell ;Align 16
    f0.f            ; [LEARNABLE] Base carrier frequency
    fd.f            ; [LEARNABLE] Chirp frequency drift rate
    thetaDecay.f    ; [LEARNABLE] Unconstrained decay logit -> alpha = Sigmoid(thetaDecay)
    gain.f          ; [LEARNABLE] Input coupling gain
    wRe.f           ; [LEARNABLE] Output mixing weight (In-Phase)
    wIm.f           ; [LEARNABLE] Output mixing weight (Quadrature)
    inChan.l        ; [NON-LEARNABLE] Assigned residual stream channel (0 .. dModel - 1)
    clusterId.l     ; [NON-LEARNABLE] Owning cluster index
    ; Adam 1st moments
    mF0.f : mFd.f : mDecay.f : mGain.f : mWRe.f : mWIm.f
    ; Adam 2nd moments
    vF0.f : vFd.f : vDecay.f : vGain.f : vWRe.f : vWIm.f
    ; Dynamic runtime state
    zRe.f : zIm.f
    stepIdx.l
    pad.l
  EndStructure

  Structure TIQCMLLayer
    layerIdx.l
    dModel.l        ; Residual stream dimension (input & output)
    numCells.l      ; Total cells in this layer
    numClusters.l   ; Number of functional frequency clusters
    featDim.l       ; = numCells * 3
    *clusters.TIQCCluster
    *cells.TIQCCell
    ; [LEARNABLE] Linear projection back into residual stream: out = in + W * feat + b
    *projW          ; Float[dModel * featDim]
    *mProjW
    *vProjW
    *projB          ; Float[dModel]
    *mProjB
    *vProjB
    ; T-BPTT sequence history buffers [maxSeqLen * ...]
    *histIn         ; Float[maxSeqLen * dModel]
    *histZRe        ; Float[maxSeqLen * numCells]
    *histZIm        ; Float[maxSeqLen * numCells]
    *histFeat       ; Float[maxSeqLen * featDim]
    ; Single-step scratch buffers
    *curFeat        ; Float[featDim]
    *curOut         ; Float[dModel]
  EndStructure

  Structure TIQCMLNet
    dModel.l        ; Global residual stream dimension
    numLayers.l     ; Number of stacked Chirp-Gabor layers
    maxSeqLen.l     ; Maximum T-BPTT chunk length
    adamStep.l      ; Global Adam step counter
    ; [LEARNABLE] Byte token embeddings [256 * dModel]
    *embed
    *mEmbed
    *vEmbed
    ; Array of layers
    *layers.TIQCMLLayer
    ; [LEARNABLE] Final readout head [256 * dModel] + [256]
    *readoutW
    *mReadoutW
    *vReadoutW
    *readoutB
    *mReadoutB
    *vReadoutB
    ; Sequence scratch buffers
    *histStreamTop  ; Float[maxSeqLen * dModel] (output of last layer)
    *histProbs      ; Float[maxSeqLen * 256]
    *gradStream     ; Float[maxSeqLen * dModel]
    *gradStreamNext ; Float[maxSeqLen * dModel]
    *gradFeat       ; Float[maxSeqLen * maxFeatDim]
  EndStructure

  Declare.i CreateNet(dModel.l, numLayers.l, cellsPerLayer.l, numClusters.l, maxSeqLen.l = 256)
  Declare   FreeNet(*net.TIQCMLNet)
  Declare   ResetState(*net.TIQCMLNet)
  Declare   MuteCluster(*net.TIQCMLNet, layerIdx.l, clusterIdx.l, mute.b)
  Declare   LockCluster(*net.TIQCMLNet, layerIdx.l, clusterIdx.l, lock.b)
  Declare.f TrainChunk(*net.TIQCMLNet, *tokens.Ascii, *targets.Ascii, seqLen.l, lr.f = 0.004)
  Declare.f TrainText(*net.TIQCMLNet, text.s, lr.f = 0.004)
  Declare.s Generate(*net.TIQCMLNet, prompt.s, genLen.l, temperature.f = 0.25, stopStr.s = "")
  
  Declare.i SaveModel(*net.TIQCMLNet, fileName.s)
  Declare.i LoadModel(fileName.s)

EndDeclareModule

Module IQCML
  EnableExplicit

  Procedure.f Sigmoid(x.f)
    If x > 20.0 : ProcedureReturn 1.0 : EndIf
    If x < -20.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn 1.0 / (1.0 + Exp(-x))
  EndProcedure

  Procedure.f RandSym(scale.f)
    ProcedureReturn ((Random(20000) - 10000) / 10000.0) * scale
  EndProcedure

  Procedure.i CreateNet(dModel.l, numLayers.l, cellsPerLayer.l, numClusters.l, maxSeqLen.l = 256)
    If numClusters < 1 : numClusters = 1 : EndIf
    ; Ensure cellsPerCluster is even for pairwise phase interference
    Protected cellsPerCluster.l = (cellsPerLayer / numClusters) & ~1
    If cellsPerCluster < 2 : cellsPerCluster = 2 : EndIf
    cellsPerLayer = cellsPerCluster * numClusters

    Protected *net.TIQCMLNet = AllocateStructure(TIQCMLNet)
    *net\dModel    = dModel
    *net\numLayers = numLayers
    *net\maxSeqLen = maxSeqLen
    *net\adamStep  = 0

    Protected embSize.i = #VOCAB_SIZE * dModel * 4
    *net\embed  = AllocateMemory(embSize)
    *net\mEmbed = AllocateMemory(embSize)
    *net\vEmbed = AllocateMemory(embSize)
    Protected i.l
    For i = 0 To #VOCAB_SIZE * dModel - 1
      PokeF(*net\embed + i * 4, RandSym(0.15))
    Next

    Protected roWSize.i = #VOCAB_SIZE * dModel * 4
    Protected roBSize.i = #VOCAB_SIZE * 4
    *net\readoutW  = AllocateMemory(roWSize)
    *net\mReadoutW = AllocateMemory(roWSize)
    *net\vReadoutW = AllocateMemory(roWSize)
    *net\readoutB  = AllocateMemory(roBSize)
    *net\mReadoutB = AllocateMemory(roBSize)
    *net\vReadoutB = AllocateMemory(roBSize)
    For i = 0 To #VOCAB_SIZE * dModel - 1
      PokeF(*net\readoutW + i * 4, RandSym(0.08))
    Next

    *net\layers = AllocateMemory(numLayers * SizeOf(TIQCMLLayer))
    Protected l.l, c.l, cl.l
    Protected featDim.l = cellsPerLayer * 3

    For l = 0 To numLayers - 1
      Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
      *lay\layerIdx    = l
      *lay\dModel      = dModel
      *lay\numCells    = cellsPerLayer
      *lay\numClusters = numClusters
      *lay\featDim     = featDim
      *lay\clusters    = AllocateMemory(numClusters * SizeOf(TIQCCluster))
      *lay\cells       = AllocateMemory(cellsPerLayer * SizeOf(TIQCCell))

      ; Initialize clusters across logarithmic frequency bands (fast -> slow)
      For cl = 0 To numClusters - 1
        Protected *clu.TIQCCluster = *lay\clusters + cl * SizeOf(TIQCCluster)
        Protected bandFrac.f = cl / numClusters
        *clu\clusterId = cl
        *clu\startCell = cl * cellsPerCluster
        *clu\cellCount = cellsPerCluster
        ; Cluster 0 = fast high-freq (short memory), higher clusters = slow low-freq (long memory)
        *clu\freqMin   = 0.05 + (1.0 - bandFrac) * 0.85
        *clu\freqMax   = *clu\freqMin + 0.35
        *clu\decayInit = 0.5 + bandFrac * 2.5 ; Sigmoid(0.5)=0.62 -> Sigmoid(3.0)=0.95
        *clu\muted     = #False
        *clu\locked    = #False

        For c = *clu\startCell To *clu\startCell + cellsPerCluster - 1
          Protected *cell.TIQCCell = *lay\cells + c * SizeOf(TIQCCell)
          Protected localFrac.f = (c - *clu\startCell) / cellsPerCluster
          *cell\f0         = *clu\freqMin + localFrac * (*clu\freqMax - *clu\freqMin)
          *cell\fd         = RandSym(0.002)
          *cell\thetaDecay = *clu\decayInit + RandSym(0.2)
          *cell\gain       = 0.25 + RandSym(0.05)
          *cell\wRe        = Cos(localFrac * #PI) * 0.5
          *cell\wIm        = Sin(localFrac * #PI) * 0.5
          *cell\inChan     = (c + l * 7) % dModel
          *cell\clusterId  = cl
        Next
      Next

      Protected projWBytes.i = dModel * featDim * 4
      Protected projBBytes.i = dModel * 4
      *lay\projW  = AllocateMemory(projWBytes)
      *lay\mProjW = AllocateMemory(projWBytes)
      *lay\vProjW = AllocateMemory(projWBytes)
      *lay\projB  = AllocateMemory(projBBytes)
      *lay\mProjB = AllocateMemory(projBBytes)
      *lay\vProjB = AllocateMemory(projBBytes)
      ; Small initial residual projection so layers start near identity
      Protected projScale.f = 0.05 / Sqr(featDim)
      For i = 0 To dModel * featDim - 1
        PokeF(*lay\projW + i * 4, RandSym(projScale))
      Next

      *lay\histIn   = AllocateMemory(maxSeqLen * dModel * 4)
      *lay\histZRe  = AllocateMemory(maxSeqLen * cellsPerLayer * 4)
      *lay\histZIm  = AllocateMemory(maxSeqLen * cellsPerLayer * 4)
      *lay\histFeat = AllocateMemory(maxSeqLen * featDim * 4)
      *lay\curFeat  = AllocateMemory(featDim * 4)
      *lay\curOut   = AllocateMemory(dModel * 4)
    Next

    *net\histStreamTop  = AllocateMemory(maxSeqLen * dModel * 4)
    *net\histProbs      = AllocateMemory(maxSeqLen * #VOCAB_SIZE * 4)
    *net\gradStream     = AllocateMemory(maxSeqLen * dModel * 4)
    *net\gradStreamNext = AllocateMemory(maxSeqLen * dModel * 4)
    *net\gradFeat       = AllocateMemory(maxSeqLen * featDim * 4)

    ProcedureReturn *net
  EndProcedure

  Procedure FreeNet(*net.TIQCMLNet)
    If *net = 0 : ProcedureReturn : EndIf
    Protected l.l
    For l = 0 To *net\numLayers - 1
      Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
      FreeMemory(*lay\clusters) : FreeMemory(*lay\cells)
      FreeMemory(*lay\projW)    : FreeMemory(*lay\mProjW) : FreeMemory(*lay\vProjW)
      FreeMemory(*lay\projB)    : FreeMemory(*lay\mProjB) : FreeMemory(*lay\vProjB)
      FreeMemory(*lay\histIn)   : FreeMemory(*lay\histZRe) : FreeMemory(*lay\histZIm)
      FreeMemory(*lay\histFeat) : FreeMemory(*lay\curFeat) : FreeMemory(*lay\curOut)
    Next
    FreeMemory(*net\layers)
    FreeMemory(*net\embed)    : FreeMemory(*net\mEmbed)    : FreeMemory(*net\vEmbed)
    FreeMemory(*net\readoutW) : FreeMemory(*net\mReadoutW) : FreeMemory(*net\vReadoutW)
    FreeMemory(*net\readoutB) : FreeMemory(*net\mReadoutB) : FreeMemory(*net\vReadoutB)
    FreeMemory(*net\histStreamTop) : FreeMemory(*net\histProbs)
    FreeMemory(*net\gradStream)    : FreeMemory(*net\gradStreamNext) : FreeMemory(*net\gradFeat)
    FreeStructure(*net)
  EndProcedure

  Procedure ResetState(*net.TIQCMLNet)
    Protected l.l, c.l
    For l = 0 To *net\numLayers - 1
      Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
      For c = 0 To *lay\numCells - 1
        Protected *cell.TIQCCell = *lay\cells + c * SizeOf(TIQCCell)
        *cell\zRe = 0.0 : *cell\zIm = 0.0 : *cell\stepIdx = 0
      Next
    Next
  EndProcedure

  Procedure MuteCluster(*net.TIQCMLNet, layerIdx.l, clusterIdx.l, mute.b)
    If layerIdx < 0 Or layerIdx >= *net\numLayers : ProcedureReturn : EndIf
    Protected *lay.TIQCMLLayer = *net\layers + layerIdx * SizeOf(TIQCMLLayer)
    If clusterIdx < 0 Or clusterIdx >= *lay\numClusters : ProcedureReturn : EndIf
    Protected *clu.TIQCCluster = *lay\clusters + clusterIdx * SizeOf(TIQCCluster)
    *clu\muted = mute
  EndProcedure

  Procedure LockCluster(*net.TIQCMLNet, layerIdx.l, clusterIdx.l, lock.b)
    If layerIdx < 0 Or layerIdx >= *net\numLayers : ProcedureReturn : EndIf
    Protected *lay.TIQCMLLayer = *net\layers + layerIdx * SizeOf(TIQCMLLayer)
    If clusterIdx < 0 Or clusterIdx >= *lay\numClusters : ProcedureReturn : EndIf
    Protected *clu.TIQCCluster = *lay\clusters + clusterIdx * SizeOf(TIQCCluster)
    *clu\locked = lock
  EndProcedure

  Procedure StepLayer(*lay.TIQCMLLayer, *inVec, *outVec, recordT.l = -1)
    Protected nC.l = *lay\numCells, dM.l = *lay\dModel, c.l, d.l
    If recordT >= 0
      CopyMemory(*inVec, *lay\histIn + recordT * dM * 4, dM * 4)
    EndIf

    ; 1. Advance Chirp-Gabor oscillators
    For c = 0 To nC - 1
      Protected *cell.TIQCCell = *lay\cells + c * SizeOf(TIQCCell)
      Protected u.f = PeekF(*inVec + *cell\inChan * 4) * *cell\gain
      Protected omega.f = *cell\f0 + *cell\fd * *cell\stepIdx
      Protected alpha.f = Sigmoid(*cell\thetaDecay) * 0.985
      Protected cs.f = Cos(omega) * alpha
      Protected sn.f = Sin(omega) * alpha
      Protected nRe.f = *cell\zRe * cs - *cell\zIm * sn + u
      Protected nIm.f = *cell\zRe * sn + *cell\zIm * cs
      *cell\zRe = nRe
      *cell\zIm = nIm
      *cell\stepIdx + 1

      If recordT >= 0
        PokeF(*lay\histZRe + (recordT * nC + c) * 4, nRe)
        PokeF(*lay\histZIm + (recordT * nC + c) * 4, nIm)
      EndIf
    Next

    ; 2. Extract normalized I/Q + pairwise interference features (respecting muted clusters)
    For c = 0 To nC - 1
      *cell = *lay\cells + c * SizeOf(TIQCCell)
      Protected *clu.TIQCCluster = *lay\clusters + *cell\clusterId * SizeOf(TIQCCluster)
      Protected fBase.i = c * 3
      If *clu\muted
        PokeF(*lay\curFeat + fBase * 4,       0.0)
        PokeF(*lay\curFeat + (fBase + 1) * 4, 0.0)
        PokeF(*lay\curFeat + (fBase + 2) * 4, 0.0)
      Else
        Protected mag.f = Sqr(*cell\zRe * *cell\zRe + *cell\zIm * *cell\zIm + 1e-6)
        Protected invMag.f = 1.0 / mag
        Protected nI.f = *cell\zRe * invMag
        Protected nQ.f = *cell\zIm * invMag
        Protected mix.f = nI * *cell\wRe + nQ * *cell\wIm
        ; Pairwise phase coupling with neighbor cell in same cluster
        Protected partner.l = c ! 1
        Protected *pCell.TIQCCell = *lay\cells + partner * SizeOf(TIQCCell)
        Protected pMag.f = Sqr(*pCell\zRe * *pCell\zRe + *pCell\zIm * *pCell\zIm + 1e-6)
        Protected cross.f = (nI * *pCell\zRe + nQ * *pCell\zIm) / pMag

        PokeF(*lay\curFeat + fBase * 4,       mix)
        PokeF(*lay\curFeat + (fBase + 1) * 4, cross)
        PokeF(*lay\curFeat + (fBase + 2) * 4, TanH(mag * 0.5))
      EndIf
    Next

    If recordT >= 0
      CopyMemory(*lay\curFeat, *lay\histFeat + recordT * *lay\featDim * 4, *lay\featDim * 4)
    EndIf

    ; 3. Residual projection: outVec = inVec + projW * curFeat + projB
    For d = 0 To dM - 1
      Protected sum.f = PeekF(*inVec + d * 4) + PeekF(*lay\projB + d * 4)
      Protected *wRow = *lay\projW + d * *lay\featDim * 4
      Protected f.l
      For f = 0 To *lay\featDim - 1
        sum + PeekF(*wRow + f * 4) * PeekF(*lay\curFeat + f * 4)
      Next
      PokeF(*outVec + d * 4, sum)
    Next
  EndProcedure

  Procedure.f ClampF(x.f, minVal.f, maxVal.f)
    If IsNaN(x) Or IsInfinity(x) : ProcedureReturn 0.0 : EndIf
    If x < minVal : ProcedureReturn minVal : EndIf
    If x > maxVal : ProcedureReturn maxVal : EndIf
    ProcedureReturn x
  EndProcedure

  Procedure AdamUpdate(*w, *m, *v, grad.f, lr.f, invB1.f, invB2.f)
    If IsNaN(grad) Or IsInfinity(grad) : ProcedureReturn : EndIf
    If grad > 1.0 : grad = 1.0 : ElseIf grad < -1.0 : grad = -1.0 : EndIf
    Protected mVal.f = 0.9 * PeekF(*m) + 0.1 * grad
    Protected vVal.f = 0.999 * PeekF(*v) + 0.001 * grad * grad
    PokeF(*m, mVal)
    PokeF(*v, vVal)
    Protected mHat.f = mVal * invB1
    Protected vHat.f = vVal * invB2
    Protected newW.f = PeekF(*w) - lr * mHat / (Sqr(vHat) + 1e-8)
    If Not (IsNaN(newW) Or IsInfinity(newW))
      PokeF(*w, newW)
    EndIf
  EndProcedure

  Procedure.f TrainChunk(*net.TIQCMLNet, *tokens.Ascii, *targets.Ascii, seqLen.l, lr.f = 0.004)
    If seqLen < 2 : ProcedureReturn 0.0 : EndIf
    If seqLen > *net\maxSeqLen : seqLen = *net\maxSeqLen : EndIf

    Protected dM.l = *net\dModel, nL.l = *net\numLayers
    Protected t.l, l.l, d.l, v.l, c.l, f.l
    Protected totalLoss.d = 0.0

    *net\adamStep + 1
    Protected invB1.f = 1.0 / (1.0 - Pow(0.9, *net\adamStep))
    Protected invB2.f = 1.0 / (1.0 - Pow(0.999, *net\adamStep))
    Protected invSeq.f = 1.0 / seqLen

    ResetState(*net)
    Protected *curVec = AllocateMemory(dM * 4)

    ; ---------------- FORWARD PASS ----------------
    For t = 0 To seqLen - 1
      Protected tok.l = PeekA(*tokens + t)
      CopyMemory(*net\embed + tok * dM * 4, *curVec, dM * 4)

      For l = 0 To nL - 1
        Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
        StepLayer(*lay, *curVec, *lay\curOut, t)
        CopyMemory(*lay\curOut, *curVec, dM * 4)
      Next

      CopyMemory(*curVec, *net\histStreamTop + t * dM * 4, dM * 4)

      ; Readout logits & Softmax
      Protected *probT = *net\histProbs + t * #VOCAB_SIZE * 4
      Protected maxLogit.f = -1e20
      For v = 0 To #VOCAB_SIZE - 1
        Protected s.f = PeekF(*net\readoutB + v * 4)
        Protected *rw = *net\readoutW + v * dM * 4
        For d = 0 To dM - 1
          s + PeekF(*curVec + d * 4) * PeekF(*rw + d * 4)
        Next
        PokeF(*probT + v * 4, s)
        If s > maxLogit : maxLogit = s : EndIf
      Next
      Protected sumExp.f = 0.0
      For v = 0 To #VOCAB_SIZE - 1
        Protected e.f = Exp(PeekF(*probT + v * 4) - maxLogit)
        PokeF(*probT + v * 4, e)
        sumExp + e
      Next
      For v = 0 To #VOCAB_SIZE - 1
        PokeF(*probT + v * 4, PeekF(*probT + v * 4) / sumExp)
      Next

      Protected tgt.l = PeekA(*targets + t)
      Protected pTgt.f = PeekF(*probT + tgt * 4)
      If pTgt < 1e-7 : pTgt = 1e-7 : EndIf
      totalLoss - Log(pTgt)
    Next

    ; ---------------- BACKWARD PASS ----------------
    FillMemory(*net\gradStream, seqLen * dM * 4, 0)

    ; Readout gradients & update
    For v = 0 To #VOCAB_SIZE - 1
      Protected gB.f = 0.0
      For t = 0 To seqLen - 1
        tgt = PeekA(*targets + t)
        Protected dLogit.f = PeekF(*net\histProbs + (t * #VOCAB_SIZE + v) * 4)
        If v = tgt : dLogit - 1.0 : EndIf
        gB + dLogit
        *rw = *net\readoutW + v * dM * 4
        Protected *gStrT = *net\gradStream + t * dM * 4
        For d = 0 To dM - 1
          PokeF(*gStrT + d * 4, PeekF(*gStrT + d * 4) + dLogit * PeekF(*rw + d * 4))
        Next
      Next
      AdamUpdate(*net\readoutB + v * 4, *net\mReadoutB + v * 4, *net\vReadoutB + v * 4, gB * invSeq, lr, invB1, invB2)

      For d = 0 To dM - 1
        Protected gW.f = 0.0
        For t = 0 To seqLen - 1
          tgt = PeekA(*targets + t)
          dLogit = PeekF(*net\histProbs + (t * #VOCAB_SIZE + v) * 4)
          If v = tgt : dLogit - 1.0 : EndIf
          gW + dLogit * PeekF(*net\histStreamTop + (t * dM + d) * 4)
        Next
        Protected offW.i = (v * dM + d) * 4
        AdamUpdate(*net\readoutW + offW, *net\mReadoutW + offW, *net\vReadoutW + offW, gW * invSeq, lr, invB1, invB2)
      Next
    Next

    ; Backpropagate through stacked layers (top -> bottom)
    For l = nL - 1 To 0 Step -1
      *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
      Protected fDim.l = *lay\featDim, nC.l = *lay\numCells

      ; Residual identity gradient: gradStreamNext = gradStream
      CopyMemory(*net\gradStream, *net\gradStreamNext, seqLen * dM * 4)
      FillMemory(*net\gradFeat, seqLen * fDim * 4, 0)

      ; Projection backward & update
      For d = 0 To dM - 1
        Protected gPB.f = 0.0
        For t = 0 To seqLen - 1
          Protected gOut.f = PeekF(*net\gradStream + (t * dM + d) * 4)
          gPB + gOut
          Protected *wRow = *lay\projW + d * fDim * 4
          Protected *gFtT = *net\gradFeat + t * fDim * 4
          For f = 0 To fDim - 1
            PokeF(*gFtT + f * 4, PeekF(*gFtT + f * 4) + gOut * PeekF(*wRow + f * 4))
          Next
        Next
        AdamUpdate(*lay\projB + d * 4, *lay\mProjB + d * 4, *lay\vProjB + d * 4, gPB * invSeq, lr, invB1, invB2)

        For f = 0 To fDim - 1
          Protected gPW.f = 0.0
          For t = 0 To seqLen - 1
            gPW + PeekF(*net\gradStream + (t * dM + d) * 4) * PeekF(*lay\histFeat + (t * fDim + f) * 4)
          Next
          Protected offPW.i = (d * fDim + f) * 4
          AdamUpdate(*lay\projW + offPW, *lay\mProjW + offPW, *lay\vProjW + offPW, gPW * invSeq, lr, invB1, invB2)
        Next
      Next

      ; T-BPTT through Chirp-Gabor cells in layer l
      For c = 0 To nC - 1
        Protected *cell.TIQCCell = *lay\cells + c * SizeOf(TIQCCell)
        Protected *clu.TIQCCluster = *lay\clusters + *cell\clusterId * SizeOf(TIQCCluster)
        Protected dZRe.f = 0.0, dZIm.f = 0.0
        Protected gF0.f = 0.0, gFd.f = 0.0, gDec.f = 0.0, gGain.f = 0.0, gWRe.f = 0.0, gWIm.f = 0.0
        Protected alpha.f = Sigmoid(*cell\thetaDecay)

        For t = seqLen - 1 To 0 Step -1
          Protected zRe.f = PeekF(*lay\histZRe + (t * nC + c) * 4)
          Protected zIm.f = PeekF(*lay\histZIm + (t * nC + c) * 4)
          Protected prevRe.f = 0.0, prevIm.f = 0.0
          If t > 0
            prevRe = PeekF(*lay\histZRe + ((t - 1) * nC + c) * 4)
            prevIm = PeekF(*lay\histZIm + ((t - 1) * nC + c) * 4)
          EndIf

          Protected mag.f = Sqr(zRe * zRe + zIm * zIm + 1e-6)
          Protected invMag.f = 1.0 / mag
          Protected nI.f = zRe * invMag, nQ.f = zIm * invMag

          Protected fBase.i = t * fDim + c * 3
          Protected gMix.f   = PeekF(*net\gradFeat + fBase * 4)
          Protected gAmp.f   = PeekF(*net\gradFeat + (fBase + 2) * 4)

          gWRe + gMix * nI
          gWIm + gMix * nQ

          Protected th.f = TanH(mag * 0.5)
          Protected dMag.f = gAmp * 0.5 * (1.0 - th * th)
          dZRe + (gMix * *cell\wRe * invMag) + dMag * nI
          dZIm + (gMix * *cell\wIm * invMag) + dMag * nQ

          Protected omega.f = *cell\f0 + *cell\fd * t
          Protected cs.f = Cos(omega), sn.f = Sin(omega)
          Protected rotRe.f = prevRe * cs - prevIm * sn
          Protected rotIm.f = prevRe * sn + prevIm * cs

          Protected inVal.f = PeekF(*lay\histIn + (t * dM + *cell\inChan) * 4)
          gGain + dZRe * inVal
          PokeF(*net\gradStreamNext + (t * dM + *cell\inChan) * 4, PeekF(*net\gradStreamNext + (t * dM + *cell\inChan) * 4) + dZRe * *cell\gain)

          Protected dAlpha.f = dZRe * rotRe + dZIm * rotIm
          gDec + dAlpha * alpha * (1.0 - alpha)

          Protected dOmega.f = alpha * (-dZRe * rotIm + dZIm * rotRe)
          gF0 + dOmega
          gFd + dOmega * t

          ; Propagate adjoint state backward to t - 1
          Protected nextDZRe.f = alpha * (dZRe * cs + dZIm * sn)
          Protected nextDZIm.f = alpha * (-dZRe * sn + dZIm * cs)
          dZRe = nextDZRe : dZIm = nextDZIm
        Next

        If Not *clu\locked
          AdamUpdate(@*cell\f0,         @*cell\mF0,    @*cell\vF0,    gF0 * invSeq,   lr, invB1, invB2)
          AdamUpdate(@*cell\fd,         @*cell\mFd,    @*cell\vFd,    gFd * invSeq,   lr * 0.1, invB1, invB2)
          AdamUpdate(@*cell\thetaDecay, @*cell\mDecay, @*cell\vDecay, gDec * invSeq,  lr, invB1, invB2)
          AdamUpdate(@*cell\gain,       @*cell\mGain,  @*cell\vGain,  gGain * invSeq, lr, invB1, invB2)
          AdamUpdate(@*cell\wRe,        @*cell\mWRe,   @*cell\vWRe,   gWRe * invSeq,  lr, invB1, invB2)
          AdamUpdate(@*cell\wIm,        @*cell\mWIm,   @*cell\vWIm,   gWIm * invSeq,  lr, invB1, invB2)
        EndIf
      Next

      CopyMemory(*net\gradStreamNext, *net\gradStream, seqLen * dM * 4)
    Next

    ; Update byte embeddings from bottom residual stream gradient
    For t = 0 To seqLen - 1
      tok.l = PeekA(*tokens + t)
      For d = 0 To dM - 1
        Protected offE.i = (tok * dM + d) * 4
        AdamUpdate(*net\embed + offE, *net\mEmbed + offE, *net\vEmbed + offE, PeekF(*net\gradStream + (t * dM + d) * 4) * invSeq, lr, invB1, invB2)
      Next
    Next

    FreeMemory(*curVec)
    ProcedureReturn totalLoss / seqLen
  EndProcedure
  
  Procedure.f TrainText(*net.TIQCMLNet, text.s, lr.f = 0.004)
    Protected byteLen.i = StringByteLength(text, #PB_UTF8)
    If byteLen < 4 : ProcedureReturn 0.0 : EndIf
    Protected *buf = AllocateMemory(byteLen + 4)
    PokeS(*buf, text, -1, #PB_UTF8)
    Protected loss.f = TrainChunk(*net, *buf, *buf + 1, byteLen - 1, lr)
    FreeMemory(*buf)

    ; Zusaetzlich jede Teil-Sektion (getrennt durch Doppel-Zeilenumbruch) ab stepIdx = 0 trainieren
    Protected sep.s = #LF$ + #LF$
    Protected count.l = CountString(text, sep) + 1
    If count > 1
      Protected k.l, part.s, pLen.i
      For k = 1 To count
        part = StringField(text, k, sep)
        pLen = StringByteLength(part, #PB_UTF8)
        If pLen >= 4
          Protected *pBuf = AllocateMemory(pLen + 4)
          PokeS(*pBuf, part, -1, #PB_UTF8)
          TrainChunk(*net, *pBuf, *pBuf + 1, pLen - 1, lr)
          FreeMemory(*pBuf)
        EndIf
      Next
    EndIf
    ProcedureReturn loss
  EndProcedure

  Procedure.s Generate(*net.TIQCMLNet, prompt.s, genLen.l, temperature.f = 0.25, stopStr.s = "")
    Protected dM.l = *net\dModel, nL.l = *net\numLayers
    Protected pBytes.l = StringByteLength(prompt, #PB_UTF8)
    Protected *pBuf = AllocateMemory(pBytes + 4)
    PokeS(*pBuf, prompt, -1, #PB_UTF8)
    Protected *outBuf = AllocateMemory(pBytes + genLen + 4)
    Protected *curVec = AllocateMemory(dM * 4)
    Protected Dim probs.f(#VOCAB_SIZE - 1)

    Protected stopBytes.l = 0, *stopBuf = #Null
    If stopStr <> ""
      stopBytes = StringByteLength(stopStr, #PB_UTF8)
      *stopBuf  = AllocateMemory(stopBytes + 4)
      PokeS(*stopBuf, stopStr, -1, #PB_UTF8)
    EndIf

    ResetState(*net)
    Protected i.l, l.l, v.l, d.l, tok.l, outPos.l = 0

    For i = 0 To pBytes + genLen - 1
      If i < pBytes
        tok = PeekA(*pBuf + i)
      Else
        Protected r.f = Random(1000000) / 1000000.0, cdf.f = 0.0
        tok = 0
        For v = 0 To #VOCAB_SIZE - 1
          cdf + probs(v)
          If r <= cdf : tok = v : Break : EndIf
        Next
      EndIf

      PokeA(*outBuf + outPos, tok) : outPos + 1
      If stopBytes > 0 And outPos >= pBytes + stopBytes
        If CompareMemory(*outBuf + outPos - stopBytes, *stopBuf, stopBytes)
          Break
        EndIf
      EndIf

      CopyMemory(*net\embed + tok * dM * 4, *curVec, dM * 4)
      For l = 0 To nL - 1
        Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
        StepLayer(*lay, *curVec, *lay\curOut, -1)
        CopyMemory(*lay\curOut, *curVec, dM * 4)
      Next

      If i >= pBytes - 1
        Protected maxL.f = -1e20
        Protected invT.f = 1.0 / temperature
        For v = 0 To #VOCAB_SIZE - 1
          Protected s.f = PeekF(*net\readoutB + v * 4)
          Protected *rw = *net\readoutW + v * dM * 4
          For d = 0 To dM - 1
            s + PeekF(*curVec + d * 4) * PeekF(*rw + d * 4)
          Next
          probs(v) = s * invT
          If probs(v) > maxL : maxL = probs(v) : EndIf
        Next
        Protected sumE.f = 0.0
        For v = 0 To #VOCAB_SIZE - 1
          probs(v) = Exp(probs(v) - maxL)
          sumE + probs(v)
        Next
        For v = 0 To #VOCAB_SIZE - 1
          probs(v) / sumE
        Next
      EndIf
    Next

    PokeA(*outBuf + outPos, 0)
    Protected res.s = PeekS(*outBuf, outPos, #PB_UTF8)
    If *stopBuf : FreeMemory(*stopBuf) : EndIf
    FreeMemory(*pBuf) : FreeMemory(*outBuf) : FreeMemory(*curVec)
    ProcedureReturn res
  EndProcedure
  
  Procedure.i SaveModel(*net.TIQCMLNet, fileName.s)
    If *net = 0 : ProcedureReturn #False : EndIf
    Protected file.i = CreateFile(#PB_Any, fileName)
    If file = 0 : ProcedureReturn #False : EndIf

    WriteLong(file, $4C4D5149) ; Magic: "IQML" (Multi-Layer)
    WriteLong(file, *net\dModel)
    WriteLong(file, *net\numLayers)
    WriteLong(file, *net\maxSeqLen)
    WriteLong(file, *net\adamStep)

    ; Embeddings & Readout Head
    WriteData(file, *net\embed,    #VOCAB_SIZE * *net\dModel * 4)
    WriteData(file, *net\readoutW, #VOCAB_SIZE * *net\dModel * 4)
    WriteData(file, *net\readoutB, #VOCAB_SIZE * 4)

    ; Stacked Layers, Clusters, Cells & Residual Projections
    Protected l.l
    For l = 0 To *net\numLayers - 1
      Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
      WriteLong(file, *lay\numCells)
      WriteLong(file, *lay\numClusters)
      WriteData(file, *lay\clusters, *lay\numClusters * SizeOf(TIQCCluster))
      WriteData(file, *lay\cells,    *lay\numCells * SizeOf(TIQCCell))
      WriteData(file, *lay\projW,    *lay\dModel * *lay\featDim * 4)
      WriteData(file, *lay\projB,    *lay\dModel * 4)
    Next

    CloseFile(file)
    ProcedureReturn #True
  EndProcedure

  Procedure.i LoadModel(fileName.s)
    Protected file.i = ReadFile(#PB_Any, fileName)
    If file = 0 : ProcedureReturn 0 : EndIf
    If ReadLong(file) <> $4C4D5149 : CloseFile(file) : ProcedureReturn 0 : EndIf

    Protected dModel.l    = ReadLong(file)
    Protected numLayers.l = ReadLong(file)
    Protected maxSeqLen.l = ReadLong(file)
    Protected adamStep.l  = ReadLong(file)

    If dModel <= 0 Or numLayers <= 0 Or dModel > 4096 Or numLayers > 64
      CloseFile(file) : ProcedureReturn 0
    EndIf

    ; Peek first layer dimensions to initialize base structure
    Protected filePos.q = Loc(file)
    FileSeek(file, filePos + (#VOCAB_SIZE * dModel * 4) * 2 + (#VOCAB_SIZE * 4))
    Protected cellsPerLayer.l = ReadLong(file)
    Protected numClusters.l   = ReadLong(file)
    FileSeek(file, filePos)

    Protected *net.TIQCMLNet = CreateNet(dModel, numLayers, cellsPerLayer, numClusters, maxSeqLen)
    If *net
      *net\adamStep = adamStep
      ReadData(file, *net\embed,    #VOCAB_SIZE * *net\dModel * 4)
      ReadData(file, *net\readoutW, #VOCAB_SIZE * *net\dModel * 4)
      ReadData(file, *net\readoutB, #VOCAB_SIZE * 4)

      Protected l.l
      For l = 0 To *net\numLayers - 1
        Protected *lay.TIQCMLLayer = *net\layers + l * SizeOf(TIQCMLLayer)
        ReadLong(file) ; numCells
        ReadLong(file) ; numClusters
        ReadData(file, *lay\clusters, *lay\numClusters * SizeOf(TIQCCluster))
        ReadData(file, *lay\cells,    *lay\numCells * SizeOf(TIQCCell))
        ReadData(file, *lay\projW,    *lay\dModel * *lay\featDim * 4)
        ReadData(file, *lay\projB,    *lay\dModel * 4)
      Next

      ResetState(*net)
    EndIf

    CloseFile(file)
    ProcedureReturn *net
  EndProcedure

EndModule

; ============================================================================
; TEST SUITE: Multi-Layer Clustered IQC-LLM
; ============================================================================
CompilerIf #PB_Compiler_IsMainFile
  UseModule IQCML
  
  Procedure RunTest_ClusterAblation(dModel.l = 32, numLayers.l = 2, cellsPerLayer.l = 48, numClusters.l = 4, epochs.l = 250)
    PrintN("=== TEST 1: 2-Layer Clustered Code & Full Cluster Ablation ===")
    PrintN("Config: dModel=" + Str(dModel) + " | Layers=" + Str(numLayers) + " | Cells/Layer=" + Str(cellsPerLayer) + " | Clusters=" + Str(numClusters))
    
    Define *net.TIQCMLNet = CreateNet(dModel, numLayers, cellsPerLayer, numClusters, 256)
    
    Define TrainText.s = "Procedure.i Calc(n.i)" + #LF$ +
                         "  Protected i.i, s.i = 0" + #LF$ +
                         "  For i = 1 To n" + #LF$ +
                         "    If ((i % 2) = 0)" + #LF$ +
                         "      s + (i * 2)" + #LF$ +
                         "    Else" + #LF$ +
                         "      s + 1" + #LF$ +
                         "    EndIf" + #LF$ +
                         "  Next i" + #LF$ +
                         "  ProcedureReturn s" + #LF$ +
                         "EndProcedure" + #LF$
    
    Define ep.l, loss.f
    For ep = 1 To epochs
      loss = TrainText(*net, TrainText, 0.005)
      If ep % 50 = 0 Or ep = epochs
        PrintN("Epoch " + RSet(Str(ep), 3, "0") + " | Loss: " + StrF(loss, 4))
      EndIf
    Next
    
    PrintN(Chr(10) + "--- BASELINE: Alle Cluster aktiv ---")
    PrintN(Generate(*net, "Procedure.i Calc", 240, 0.15, "EndProcedure"))
    
    ; Systematischer Scan ueber alle Layer und alle Cluster
    Define l.l, cl.l
    For l = 0 To numLayers - 1
      For cl = 0 To numClusters - 1
        PrintN(Chr(10) + "--- ABLATION: Layer " + Str(l) + " | Cluster " + Str(cl) + " STUMMGESCHALTET ---")
        MuteCluster(*net, l, cl, #True)
        PrintN(Generate(*net, "Procedure.i Calc", 240, 0.15, "EndProcedure"))
        MuteCluster(*net, l, cl, #False)
      Next
    Next
    
    FreeNet(*net)
  EndProcedure
  
  Procedure RunTest_MultiFunctionAblation(dModel.l = 48, numLayers.l = 2, cellsPerLayer.l = 64, numClusters.l = 4, epochs.l = 350)
    PrintN(Chr(10) + "============================================================")
    PrintN("=== TEST 2: Multi-Function Long-Context & Layer-1 Ablation ===")
    PrintN("Config: dModel=" + Str(dModel) + " | Layers=" + Str(numLayers) + " | Cells/Layer=" + Str(cellsPerLayer) + " | Clusters=" + Str(numClusters))
    
    ; MaxSeqLen = 512, damit alle 3 Funktionen in einem durchgehenden T-BPTT-Horizont liegen
    Define *net.TIQCMLNet = CreateNet(dModel, numLayers, cellsPerLayer, numClusters, 512)
    
    Define TrainText.s = "Procedure.i SumTo(n.i)" + #LF$ +
                         "  Protected i.i, res.i = 0" + #LF$ +
                         "  For i = 1 To n" + #LF$ +
                         "    res + i" + #LF$ +
                         "  Next i" + #LF$ +
                         "  ProcedureReturn res" + #LF$ +
                         "EndProcedure" + #LF$ + #LF$ +
                         "Procedure.f MixFloat(a.f, b.f)" + #LF$ +
                         "  Protected res.f = (a + b) * 0.5" + #LF$ +
                         "  ProcedureReturn res" + #LF$ +
                         "EndProcedure" + #LF$ + #LF$ +
                         "Procedure.s TagName(txt.s)" + #LF$ +
                         "  Protected out.s = Chr(91) + txt + Chr(93)" + #LF$ +
                         "  ProcedureReturn out" + #LF$ +
                         "EndProcedure" + #LF$
    
    Define ep.l, loss.f
    For ep = 1 To epochs
      loss = TrainText(*net, TrainText, 0.005)
      If ep % 70 = 0 Or ep = epochs
        PrintN("Epoch " + RSet(Str(ep), 3, "0") + " | Loss: " + StrF(loss, 4))
      EndIf
    Next
    
    PrintN(Chr(10) + "--- BASELINE: Alle Cluster aktiv (3 Funktionen gezielt abrufen) ---")
    PrintN("[1] " + Generate(*net, "Procedure.i SumTo", 180, 0.12, "EndProcedure"))
    PrintN("[2] " + Generate(*net, "Procedure.f MixFloat", 180, 0.12, "EndProcedure"))
    PrintN("[3] " + Generate(*net, "Procedure.s TagName", 180, 0.12, "EndProcedure"))
    
    ; Ablation speziell auf Layer 1 (Langzeit-Kontext & Typ-Trennung)
    Define cl.l
    For cl = 0 To numClusters - 1
      PrintN(Chr(10) + "--- ABLATION: Layer 1 | Cluster " + Str(cl) + " STUMMGESCHALTET ---")
      MuteCluster(*net, 1, cl, #True)
      PrintN("[2-Float] " + Generate(*net, "Procedure.f MixFloat", 180, 0.12, "EndProcedure"))
      PrintN("[3-Str]   " + Generate(*net, "Procedure.s TagName", 180, 0.12, "EndProcedure"))
      MuteCluster(*net, 1, cl, #False)
    Next
    
    FreeNet(*net)
  EndProcedure
  
  Procedure RunTest_ForumShowcase()
    PrintN(Chr(10) + "==================================================================")
    PrintN("=== PB-FORUM SHOWCASE: 2-Layer Chirp-Gabor AI & Cluster Surgery ===")
    PrintN("==================================================================")

    ; 2 Layers x 64 Cells (4 frequency-specialized clusters/layer), dModel = 48
    Define *net.TIQCMLNet = CreateNet(48, 2, 64, 4, 512)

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

    Define tStart.q = ElapsedMilliseconds()
    Define ep.l, loss.f, lr.f = 0.0045
    For ep = 1 To 300
      If ep = 220 : lr = 0.002 : EndIf ; Smooth cooldown prevents late oscillation
      loss = TrainText(*net, Corpus, lr)
      If ep % 60 = 0
        PrintN("Epoch " + RSet(Str(ep), 3, "0") + " | Loss: " + StrF(loss, 4) + " | Time: " + Str(ElapsedMilliseconds() - tStart) + " ms")
      EndIf
    Next

    ; 1. Save to binary file & reload (proves compact zero-dependency persistence)
    Define modelFile.s = GetTemporaryDirectory() + "iqcml_showcase.iqml"
    SaveModel(*net, modelFile)
    FreeNet(*net)
    PrintN(Chr(10) + "[Disk] Model saved (" + Str(FileSize(modelFile) / 1024) + " KB) and reloaded from disk...")
    *net = LoadModel(modelFile)

    ; 2. Retrieve both domains + generalize to an unseen procedure name
    PrintN(Chr(10) + "--- 1. Domain A (Natural Language) ---")
    PrintN(Generate(*net, "Chirp-Gabor resonators", 150, 0.12, "."))

    PrintN(Chr(10) + "--- 2. Domain B (Unseen Function Name: CalcAvg) ---")
    PrintN(Generate(*net, "Procedure.f CalcAvg(a.f, b.f)", 120, 0.12, "EndProcedure"))

    ; 3. Live Cluster Surgery (X-Ray view into frequency specialization)
    PrintN(Chr(10) + "--- 3. SURGERY: Layer 0 Cluster 0 (High-Frequency) MUTED ---")
    MuteCluster(*net, 0, 0, #True)
    PrintN(Generate(*net, "Procedure.f MixVal(a.f, b.f)", 120, 0.12, "EndProcedure"))
    MuteCluster(*net, 0, 0, #False)

    PrintN(Chr(10) + "--- 4. SURGERY: Layer 1 Cluster 0 (Context/Type Bridge) MUTED ---")
    MuteCluster(*net, 1, 0, #True)
    PrintN(Generate(*net, "Procedure.f MixVal(a.f, b.f)", 120, 0.12, "EndProcedure"))
    MuteCluster(*net, 1, 0, #False)

    FreeNet(*net)
    DeleteFile(modelFile)
  EndProcedure

  ; --- Hauptprogramm ---
  OpenConsole()
  
  ;RunTest_ClusterAblation(32, 2, 48, 4, 250)
  ;RunTest_MultiFunctionAblation(48, 2, 64, 4, 350)
  
  RunTest_ForumShowcase()
  
  PrintN(Chr(10) + "Alle Tests abgeschlossen. Enter zum Beenden...")
  Input()
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 76
; FirstLine = 50
; Folding = ----
; Optimizer
; CPU = 5
; Compiler = PureBasic 6.50 - C Backend (Windows - x64)