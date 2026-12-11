; ===========================================================================
;  FILE : PbFw_Module_MLP.pb
;  NAME : Scalar AI with standard MultilayerPerceptron [MLP::]
;  DESC : 
;  DESC : 
;  DESC : 
;  SOURCES:
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  AI Assistant: Gemini
; DATE     :  2026/11/21
; VERSION  :  0.1  Developer Version
; COMPILER :  PureBasic 6.0+
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
; ChangeLog:
;{
;  2026/11/21 - v0.1: Initial port 
;}
; ============================================================================

XIncludeFile "PbFw_Module_AICore.pb"

DeclareModule MLP
  EnableExplicit 
  
  Structure TMLP
    w1.f : mw1.f : vw1.f
    b1.f : mb1.f : vb1.f
    w2.f : mw2.f : vw2.f
  EndStructure
  
  Structure TMLPNet1D
    numNeurons.i
    b2.f : mb2.f : vb2.f
    t.i
    epochsTrained.i
    TrainTimeMs.f
    Array Neuron.TMLP(0)
  EndStructure
  
  Declare   Init_1D(*mlp.TMLPNet1D, numNeurons.i = 64)
  Declare.f Forward_1D(*mlp.TMLPNet1D, x.f)
  Declare   Train_1D(*mlp.TMLPNet1D, *ds.AICore::TData1D, epochs.i = 5000, lr.f = 0.01)
  Declare.f EvaluateMSE_1D(*mlp.TMLPNet1D, *ds.AICore::TData1D)
  
  ;- 2 Dimensions
  Structure TMLP2D
    wx.f : mwx.f : vwx.f
    wy.f : mwy.f : vwy.f
    b1.f : mb1.f : vb1.f
    w2.f : mw2.f : vw2.f
  EndStructure
  
  Structure TMLPNet2D
    numNeurons.i
    b2.f : mb2.f : vb2.f
    t.i
    epochsTrained.i
    TrainTimeMs.f
    Array Neuron.TMLP2D(0)
  EndStructure
  
  Declare   Init_2D(*mlp.TMLPNet2D, numNeurons.i = 256)
  Declare.f Forward_2D(*mlp.TMLPNet2D, x.f, y.f)
  Declare   Train_2D(*mlp.TMLPNet2D, *ds.AICore::TData2D, epochs.i = 500, lr.f = 0.015)
  Declare.f EvaluateMSE_2D(*mlp.TMLPNet2D, *ds.AICore::TData2D)
 
  ;- N Dimensions
  Structure TMLP_ND
    b1.f : mb1.f : vb1.f
    w2.f : mw2.f : vw2.f
    Array w1.f(0)   ; Eingangsgewichte [0..dims-1]
    Array mw1.f(0)  ; Adam 1. Moment [0..dims-1]
    Array vw1.f(0)  ; Adam 2. Moment [0..dims-1]
  EndStructure
  
  Structure TMLPNetND
    dims.i
    numNeurons.i
    b2.f : mb2.f : vb2.f
    t.i
    epochsTrained.i
    TrainTimeMs.f
    Array Neuron.TMLP_ND(0)
  EndStructure
  
  Declare   Init_nD(*mlp.TMLPNetND, dims.i, numNeurons.i = 64)
  Declare.f Forward_nD(*mlp.TMLPNetND, Array x.f(1))
  Declare   Train_nD(*mlp.TMLPNetND, *ds.AICore::TDataND, epochs.i = 5000, lr.f = 0.01)
  Declare.f EvaluateMSE_nD(*mlp.TMLPNetND, *ds.AICore::TDataND)
  
  Declare.i SaveNet_1D(*mlp.TMLPNet1D, filename.s)
  Declare.i LoadNet_1D(*mlp.TMLPNet1D, filename.s)
  
  Declare.i SaveNet_2D(*mlp.TMLPNet2D, filename.s)
  Declare.i LoadNet_2D(*mlp.TMLPNet2D, filename.s)
  
  Declare.i SaveNet_nD(*mlp.TMLPNetND, filename.s)
  Declare.i LoadNet_nD(*mlp.TMLPNetND, filename.s)

EndDeclareModule

Module MLP
  
  EnableExplicit
  
  Procedure.f _RandUniform(minVal.f, maxVal.f)
    ProcedureReturn minVal + (Random(10000000) / 10000000.0) * (maxVal - minVal)
  EndProcedure

  Procedure Init_1D(*mlp.TMLPNet1D, numNeurons.i = 64)
    Protected j.i
    *mlp\numNeurons    = numNeurons
    *mlp\b2            = 0.0
    *mlp\t             = 0
    *mlp\mb2           = 0.0
    *mlp\vb2           = 0.0
    *mlp\epochsTrained = 0
    *mlp\TrainTimeMs   = 0.0

    Dim *mlp\Neuron(numNeurons - 1)

    For j = 0 To numNeurons - 1
      *mlp\Neuron(j)\w1 = _RandUniform(-8.0, 8.0)
      *mlp\Neuron(j)\b1 = _RandUniform(-8.0, 8.0)
      *mlp\Neuron(j)\w2 = _RandUniform(-0.1, 0.1)
    Next
  EndProcedure

  Procedure.f Forward_1D(*mlp.TMLPNet1D, x.f)
    Protected j.i, sum.f = *mlp\b2
    For j = 0 To *mlp\numNeurons - 1
      sum + *mlp\Neuron(j)\w2 * TanH(*mlp\Neuron(j)\w1 * x + *mlp\Neuron(j)\b1)
    Next
    ProcedureReturn sum
  EndProcedure

  Procedure Train_1D(*mlp.TMLPNet1D, *ds.AICore::TData1D, epochs.i = 5000, lr.f = 0.01)
    Protected ep.i, i.i, j.i
    Protected b1.f = 0.9, b2.f = 0.999, eps.f = 1e-7
    Protected x.f, pred.f, err.f, h.f, dOut.f, gb2.f, c1.f, c2.f
    Protected n.i = *mlp\numNeurons
    Protected tStart.q = ElapsedMilliseconds()

    Dim hCache.f(n - 1)
    Dim gw1.f(n - 1)
    Dim gb1.f(n - 1)
    Dim gw2.f(n - 1)

    For ep = 1 To epochs
      FillMemory(@gw1(0), n * SizeOf(Float), 0)
      FillMemory(@gb1(0), n * SizeOf(Float), 0)
      FillMemory(@gw2(0), n * SizeOf(Float), 0)
      gb2 = 0.0

      For i = 0 To *ds\samples - 1
        x = *ds\X(i)
        
        ; Forward pass mit Caching von h
        pred = *mlp\b2
        For j = 0 To n - 1
          h = TanH(*mlp\Neuron(j)\w1 * x + *mlp\Neuron(j)\b1)
          hCache(j) = h
          pred + *mlp\Neuron(j)\w2 * h
        Next

        err = (pred - *ds\Y(i)) / *ds\samples
        gb2 + err

        ; Backward pass
        For j = 0 To n - 1
          h    = hCache(j)
          dOut = err * *mlp\Neuron(j)\w2 * (1.0 - h * h)
          gw2(j) + err * h
          gw1(j) + dOut * x
          gb1(j) + dOut
        Next
      Next

      *mlp\t + 1
      c1 = 1.0 - Pow(b1, *mlp\t)
      c2 = 1.0 - Pow(b2, *mlp\t)

      *mlp\mb2 = b1 * *mlp\mb2 + (1.0 - b1) * gb2
      *mlp\vb2 = b2 * *mlp\vb2 + (1.0 - b2) * gb2 * gb2
      *mlp\b2 - lr * (*mlp\mb2 / c1) / (Sqr(*mlp\vb2 / c2) + eps)

      For j = 0 To n - 1
        With *mlp\Neuron(j)
          \mw1 = b1 * \mw1 + (1.0 - b1) * gw1(j)
          \vw1 = b2 * \vw1 + (1.0 - b2) * gw1(j) * gw1(j)
          \w1 - lr * (\mw1 / c1) / (Sqr(\vw1 / c2) + eps)

          \mb1 = b1 * \mb1 + (1.0 - b1) * gb1(j)
          \vb1 = b2 * \vb1 + (1.0 - b2) * gb1(j) * gb1(j)
          \b1 - lr * (\mb1 / c1) / (Sqr(\vb1 / c2) + eps)

          \mw2 = b1 * \mw2 + (1.0 - b1) * gw2(j)
          \vw2 = b2 * \vw2 + (1.0 - b2) * gw2(j) * gw2(j)
          \w2 - lr * (\mw2 / c1) / (Sqr(\vw2 / c2) + eps)
        EndWith
      Next
    Next

    *mlp\TrainTimeMs   + (ElapsedMilliseconds() - tStart)
    *mlp\epochsTrained + epochs
  EndProcedure

  Procedure.f EvaluateMSE_1D(*mlp.TMLPNet1D, *ds.AICore::TData1D)
    Protected i.i, diff.f, mse.f = 0.0
    For i = 0 To *ds\samples - 1
      diff = Forward_1D(*mlp, *ds\X(i)) - *ds\Y(i)
      mse + diff * diff
    Next
    ProcedureReturn mse / *ds\samples
  EndProcedure
  
  ;- 2 Dimensions

  Procedure Init_2D(*mlp.TMLPNet2D, numNeurons.i = 256)
    Protected j.i
    *mlp\numNeurons    = numNeurons
    *mlp\b2            = 0.0
    *mlp\t             = 0
    *mlp\mb2           = 0.0
    *mlp\vb2           = 0.0
    *mlp\epochsTrained = 0
    *mlp\TrainTimeMs   = 0.0
  
    Dim *mlp\Neuron(numNeurons - 1)
  
    For j = 0 To numNeurons - 1
      With *mlp\Neuron(j)
        \wx = _RandUniform(-7.0, 7.0)
        \wy = _RandUniform(-7.0, 7.0)
        \b1 = _RandUniform(-7.0, 7.0)
        \w2 = _RandUniform(-0.075, 0.075)
      EndWith
    Next
  EndProcedure
  
  Procedure.f Forward_2D(*mlp.TMLPNet2D, x.f, y.f)
    Protected j.i, sum.f = *mlp\b2
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        sum + \w2 * TanH(\wx * x + \wy * y + \b1)
      EndWith
    Next
    ProcedureReturn sum
  EndProcedure
  
  Procedure Train_2D(*mlp.TMLPNet2D, *ds.AICore::TData2D, epochs.i = 500, lr.f = 0.015)
    Protected ep.i, i.i, j.i
    Protected b1.f = 0.9, b2.f = 0.999, eps.f = 1e-8
    Protected x.f, y.f, pred.f, err.f, h.f, dOut.f, gb2.f, c1.f, c2.f
    Protected n.i = *mlp\numNeurons
    Protected tStart.q = ElapsedMilliseconds()
  
    Dim hCache.f(n - 1)
    Dim gwx.f(n - 1)
    Dim gwy.f(n - 1)
    Dim gb1.f(n - 1)
    Dim gw2.f(n - 1)
  
    For ep = 1 To epochs
      FillMemory(@gwx(0), n * SizeOf(Float), 0)
      FillMemory(@gwy(0), n * SizeOf(Float), 0)
      FillMemory(@gb1(0), n * SizeOf(Float), 0)
      FillMemory(@gw2(0), n * SizeOf(Float), 0)
      gb2 = 0.0
  
      For i = 0 To *ds\samples - 1
        x = *ds\X(i)
        y = *ds\Y(i)
  
        ; Forward pass mit Caching von h
        pred = *mlp\b2
        For j = 0 To n - 1
          With *mlp\Neuron(j)
            h         = TanH(\wx * x + \wy * y + \b1)
            hCache(j) = h
            pred + \w2 * h
          EndWith
        Next
  
        err = (pred - *ds\Target(i)) / *ds\samples
        gb2 + err
  
        ; Backward pass
        For j = 0 To n - 1
          h    = hCache(j)
          dOut = err * *mlp\Neuron(j)\w2 * (1.0 - h * h)
          gw2(j) + err * h
          gwx(j) + dOut * x
          gwy(j) + dOut * y
          gb1(j) + dOut
        Next
      Next
  
      ; Adam Update
      *mlp\t + 1
      c1 = 1.0 - Pow(b1, *mlp\t)
      c2 = 1.0 - Pow(b2, *mlp\t)
  
      *mlp\mb2 = b1 * *mlp\mb2 + (1.0 - b1) * gb2
      *mlp\vb2 = b2 * *mlp\vb2 + (1.0 - b2) * gb2 * gb2
      *mlp\b2 - lr * (*mlp\mb2 / c1) / (Sqr(*mlp\vb2 / c2) + eps)
  
      For j = 0 To n - 1
        With *mlp\Neuron(j)
          \mwx = b1 * \mwx + (1.0 - b1) * gwx(j)
          \vwx = b2 * \vwx + (1.0 - b2) * gwx(j) * gwx(j)
          \wx - lr * (\mwx / c1) / (Sqr(\vwx / c2) + eps)
  
          \mwy = b1 * \mwy + (1.0 - b1) * gwy(j)
          \vwy = b2 * \vwy + (1.0 - b2) * gwy(j) * gwy(j)
          \wy - lr * (\mwy / c1) / (Sqr(\vwy / c2) + eps)
  
          \mb1 = b1 * \mb1 + (1.0 - b1) * gb1(j)
          \vb1 = b2 * \vb1 + (1.0 - b2) * gb1(j) * gb1(j)
          \b1 - lr * (\mb1 / c1) / (Sqr(\vb1 / c2) + eps)
  
          \mw2 = b1 * \mw2 + (1.0 - b1) * gw2(j)
          \vw2 = b2 * \vw2 + (1.0 - b2) * gw2(j) * gw2(j)
          \w2 - lr * (\mw2 / c1) / (Sqr(\vw2 / c2) + eps)
        EndWith
      Next
    Next
  
    *mlp\TrainTimeMs   + (ElapsedMilliseconds() - tStart)
    *mlp\epochsTrained + epochs
  EndProcedure
  
  Procedure.f EvaluateMSE_2D(*mlp.TMLPNet2D, *ds.AICore::TData2D)
    Protected i.i, diff.f, mse.f = 0.0
    For i = 0 To *ds\samples - 1
      diff = Forward_2D(*mlp, *ds\X(i), *ds\Y(i)) - *ds\Target(i)
      mse + diff * diff
    Next
    ProcedureReturn mse / *ds\samples
  EndProcedure
  
  ;- N Dimensions
  
  Procedure Init_nD(*mlp.TMLPNetND, dims.i, numNeurons.i = 64)
    Protected j.i, d.i
    Protected scale.f = 8.0 / Sqr(dims)
  
    *mlp\dims          = dims
    *mlp\numNeurons    = numNeurons
    *mlp\b2            = 0.0
    *mlp\t             = 0
    *mlp\mb2           = 0.0
    *mlp\vb2           = 0.0
    *mlp\epochsTrained = 0
    *mlp\TrainTimeMs   = 0.0
  
    Dim *mlp\Neuron(numNeurons - 1)
  
    For j = 0 To numNeurons - 1
      With *mlp\Neuron(j)
        Dim \w1(dims - 1)
        Dim \mw1(dims - 1)
        Dim \vw1(dims - 1)
  
        For d = 0 To dims - 1
          \w1(d) = _RandUniform(-scale, scale)
        Next
  
        \b1 = _RandUniform(-8.0, 8.0)
        \w2 = _RandUniform(-0.1, 0.1)
      EndWith
    Next
  EndProcedure
  
  Procedure.f Forward_nD(*mlp.TMLPNetND, Array x.f(1))
    Protected j.i, d.i, dims.i = *mlp\dims
    Protected z.f, sum.f = *mlp\b2
  
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        z = \b1
        For d = 0 To dims - 1
          z + \w1(d) * x(d)
        Next
        sum + \w2 * TanH(z)
      EndWith
    Next
  
    ProcedureReturn sum
  EndProcedure
  
  Procedure Train_nD(*mlp.TMLPNetND, *ds.AICore::TDataND, epochs.i = 5000, lr.f = 0.01)
    Protected ep.i, i.i, j.i, d.i, baseIdx.i, wIdx.i
    Protected b1.f = 0.9, b2.f = 0.999, eps.f = 1e-7
    Protected z.f, pred.f, err.f, h.f, dOut.f, gb2.f, c1.f, c2.f
    Protected n.i = *mlp\numNeurons
    Protected dims.i = *mlp\dims
    Protected tStart.q = ElapsedMilliseconds()
  
    Dim hCache.f(n - 1)
    Dim gw1.f(n * dims - 1)
    Dim gb1.f(n - 1)
    Dim gw2.f(n - 1)
  
    For ep = 1 To epochs
      FillMemory(@gw1(0), n * dims * SizeOf(Float), 0)
      FillMemory(@gb1(0), n * SizeOf(Float), 0)
      FillMemory(@gw2(0), n * SizeOf(Float), 0)
      gb2 = 0.0
  
      For i = 0 To *ds\samples - 1
        baseIdx = i * dims
  
        ; Forward pass mit Caching von h
        pred = *mlp\b2
        For j = 0 To n - 1
          With *mlp\Neuron(j)
            z = \b1
            For d = 0 To dims - 1
              z + \w1(d) * *ds\X(baseIdx + d)
            Next
            h         = TanH(z)
            hCache(j) = h
            pred + \w2 * h
          EndWith
        Next
  
        err = (pred - *ds\Target(i)) / *ds\samples
        gb2 + err
  
        ; Backward pass
        For j = 0 To n - 1
          h    = hCache(j)
          dOut = err * *mlp\Neuron(j)\w2 * (1.0 - h * h)
          gw2(j) + err * h
          gb1(j) + dOut
  
          wIdx = j * dims
          For d = 0 To dims - 1
            gw1(wIdx + d) + dOut * *ds\X(baseIdx + d)
          Next
        Next
      Next
  
      ; Adam Update
      *mlp\t + 1
      c1 = 1.0 - Pow(b1, *mlp\t)
      c2 = 1.0 - Pow(b2, *mlp\t)
  
      *mlp\mb2 = b1 * *mlp\mb2 + (1.0 - b1) * gb2
      *mlp\vb2 = b2 * *mlp\vb2 + (1.0 - b2) * gb2 * gb2
      *mlp\b2 - lr * (*mlp\mb2 / c1) / (Sqr(*mlp\vb2 / c2) + eps)
  
      For j = 0 To n - 1
        wIdx = j * dims
        With *mlp\Neuron(j)
          For d = 0 To dims - 1
            \mw1(d) = b1 * \mw1(d) + (1.0 - b1) * gw1(wIdx + d)
            \vw1(d) = b2 * \vw1(d) + (1.0 - b2) * gw1(wIdx + d) * gw1(wIdx + d)
            \w1(d) - lr * (\mw1(d) / c1) / (Sqr(\vw1(d) / c2) + eps)
          Next
  
          \mb1 = b1 * \mb1 + (1.0 - b1) * gb1(j)
          \vb1 = b2 * \vb1 + (1.0 - b2) * gb1(j) * gb1(j)
          \b1 - lr * (\mb1 / c1) / (Sqr(\vb1 / c2) + eps)
  
          \mw2 = b1 * \mw2 + (1.0 - b1) * gw2(j)
          \vw2 = b2 * \vw2 + (1.0 - b2) * gw2(j) * gw2(j)
          \w2 - lr * (\mw2 / c1) / (Sqr(\vw2 / c2) + eps)
        EndWith
      Next
    Next
  
    *mlp\TrainTimeMs   + (ElapsedMilliseconds() - tStart)
    *mlp\epochsTrained + epochs
  EndProcedure
  
  Procedure.f EvaluateMSE_nD(*mlp.TMLPNetND, *ds.AICore::TDataND)
    Protected i.i, d.i, baseIdx.i, dims.i = *mlp\dims
    Protected diff.f, mse.f = 0.0
    Dim xSample.f(dims - 1)
  
    For i = 0 To *ds\samples - 1
      baseIdx = i * dims
      For d = 0 To dims - 1
        xSample(d) = *ds\X(baseIdx + d)
      Next
      diff = Forward_nD(*mlp, xSample()) - *ds\Target(i)
      mse + diff * diff
    Next
  
    ProcedureReturn mse / *ds\samples
  EndProcedure
  
  #MLP_MAGIC   = $4E504C4D ; "MLPN"
  #MLP_VERSION = 1
  
  ; ===========================================================================
  ;  1D SAVE / LOAD
  ; ===========================================================================
  Procedure.i SaveNet_1D(*mlp.TMLPNet1D, filename.s)
    Protected file.i = CreateFile(#PB_Any, filename)
    Protected j.i
    If Not file : ProcedureReturn #False : EndIf
  
    WriteLong(file, #MLP_MAGIC)
    WriteLong(file, #MLP_VERSION)
    WriteLong(file, 1) ; Typ 1 = 1D
  
    WriteLong(file, *mlp\numNeurons)
    WriteFloat(file, *mlp\b2)
    WriteFloat(file, *mlp\mb2)
    WriteFloat(file, *mlp\vb2)
    WriteLong(file, *mlp\t)
    WriteLong(file, *mlp\epochsTrained)
    WriteFloat(file, *mlp\TrainTimeMs)
  
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        WriteFloat(file, \w1) : WriteFloat(file, \mw1) : WriteFloat(file, \vw1)
        WriteFloat(file, \b1) : WriteFloat(file, \mb1) : WriteFloat(file, \vb1)
        WriteFloat(file, \w2) : WriteFloat(file, \mw2) : WriteFloat(file, \vw2)
      EndWith
    Next
  
    CloseFile(file)
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i LoadNet_1D(*mlp.TMLPNet1D, filename.s)
    Protected file.i = ReadFile(#PB_Any, filename)
    Protected j.i, magic.l, ver.l, netType.l
    If Not file : ProcedureReturn #False : EndIf
  
    magic   = ReadLong(file)
    ver     = ReadLong(file)
    netType = ReadLong(file)
    If magic <> #MLP_MAGIC Or ver <> #MLP_VERSION Or netType <> 1
      CloseFile(file)
      ProcedureReturn #False
    EndIf
  
    *mlp\numNeurons    = ReadLong(file)
    *mlp\b2            = ReadFloat(file)
    *mlp\mb2           = ReadFloat(file)
    *mlp\vb2           = ReadFloat(file)
    *mlp\t             = ReadLong(file)
    *mlp\epochsTrained = ReadLong(file)
    *mlp\TrainTimeMs   = ReadFloat(file)
  
    Dim *mlp\Neuron(*mlp\numNeurons - 1)
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        \w1 = ReadFloat(file) : \mw1 = ReadFloat(file) : \vw1 = ReadFloat(file)
        \b1 = ReadFloat(file) : \mb1 = ReadFloat(file) : \vb1 = ReadFloat(file)
        \w2 = ReadFloat(file) : \mw2 = ReadFloat(file) : \vw2 = ReadFloat(file)
      EndWith
    Next
  
    CloseFile(file)
    ProcedureReturn #True
  EndProcedure
  
  ; ===========================================================================
  ;  2D SAVE / LOAD
  ; ===========================================================================
  Procedure.i SaveNet_2D(*mlp.TMLPNet2D, filename.s)
    Protected file.i = CreateFile(#PB_Any, filename)
    Protected j.i
    If Not file : ProcedureReturn #False : EndIf
  
    WriteLong(file, #MLP_MAGIC)
    WriteLong(file, #MLP_VERSION)
    WriteLong(file, 2) ; Typ 2 = 2D
  
    WriteLong(file, *mlp\numNeurons)
    WriteFloat(file, *mlp\b2)
    WriteFloat(file, *mlp\mb2)
    WriteFloat(file, *mlp\vb2)
    WriteLong(file, *mlp\t)
    WriteLong(file, *mlp\epochsTrained)
    WriteFloat(file, *mlp\TrainTimeMs)
  
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        WriteFloat(file, \wx) : WriteFloat(file, \mwx) : WriteFloat(file, \vwx)
        WriteFloat(file, \wy) : WriteFloat(file, \mwy) : WriteFloat(file, \vwy)
        WriteFloat(file, \b1) : WriteFloat(file, \mb1) : WriteFloat(file, \vb1)
        WriteFloat(file, \w2) : WriteFloat(file, \mw2) : WriteFloat(file, \vw2)
      EndWith
    Next
  
    CloseFile(file)
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i LoadNet_2D(*mlp.TMLPNet2D, filename.s)
    Protected file.i = ReadFile(#PB_Any, filename)
    Protected j.i, magic.l, ver.l, netType.l
    If Not file : ProcedureReturn #False : EndIf
  
    magic   = ReadLong(file)
    ver     = ReadLong(file)
    netType = ReadLong(file)
    If magic <> #MLP_MAGIC Or ver <> #MLP_VERSION Or netType <> 2
      CloseFile(file)
      ProcedureReturn #False
    EndIf
  
    *mlp\numNeurons    = ReadLong(file)
    *mlp\b2            = ReadFloat(file)
    *mlp\mb2           = ReadFloat(file)
    *mlp\vb2           = ReadFloat(file)
    *mlp\t             = ReadLong(file)
    *mlp\epochsTrained = ReadLong(file)
    *mlp\TrainTimeMs   = ReadFloat(file)
  
    Dim *mlp\Neuron(*mlp\numNeurons - 1)
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        \wx = ReadFloat(file) : \mwx = ReadFloat(file) : \vwx = ReadFloat(file)
        \wy = ReadFloat(file) : \mwy = ReadFloat(file) : \vwy = ReadFloat(file)
        \b1 = ReadFloat(file) : \mb1 = ReadFloat(file) : \vb1 = ReadFloat(file)
        \w2 = ReadFloat(file) : \mw2 = ReadFloat(file) : \vw2 = ReadFloat(file)
      EndWith
    Next
  
    CloseFile(file)
    ProcedureReturn #True
  EndProcedure
  
  ; ===========================================================================
  ;  nD SAVE / LOAD
  ; ===========================================================================
  Procedure.i SaveNet_nD(*mlp.TMLPNetND, filename.s)
    Protected file.i = CreateFile(#PB_Any, filename)
    Protected j.i, d.i
    If Not file : ProcedureReturn #False : EndIf
  
    WriteLong(file, #MLP_MAGIC)
    WriteLong(file, #MLP_VERSION)
    WriteLong(file, 3) ; Typ 3 = nD
  
    WriteLong(file, *mlp\dims)
    WriteLong(file, *mlp\numNeurons)
    WriteFloat(file, *mlp\b2)
    WriteFloat(file, *mlp\mb2)
    WriteFloat(file, *mlp\vb2)
    WriteLong(file, *mlp\t)
    WriteLong(file, *mlp\epochsTrained)
    WriteFloat(file, *mlp\TrainTimeMs)
  
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        WriteFloat(file, \b1) : WriteFloat(file, \mb1) : WriteFloat(file, \vb1)
        WriteFloat(file, \w2) : WriteFloat(file, \mw2) : WriteFloat(file, \vw2)
        For d = 0 To *mlp\dims - 1
          WriteFloat(file, \w1(d))
          WriteFloat(file, \mw1(d))
          WriteFloat(file, \vw1(d))
        Next
      EndWith
    Next
  
    CloseFile(file)
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i LoadNet_nD(*mlp.TMLPNetND, filename.s)
    Protected file.i = ReadFile(#PB_Any, filename)
    Protected j.i, d.i, magic.l, ver.l, netType.l
    If Not file : ProcedureReturn #False : EndIf
  
    magic   = ReadLong(file)
    ver     = ReadLong(file)
    netType = ReadLong(file)
    If magic <> #MLP_MAGIC Or ver <> #MLP_VERSION Or netType <> 3
      CloseFile(file)
      ProcedureReturn #False
    EndIf
  
    *mlp\dims          = ReadLong(file)
    *mlp\numNeurons    = ReadLong(file)
    *mlp\b2            = ReadFloat(file)
    *mlp\mb2           = ReadFloat(file)
    *mlp\vb2           = ReadFloat(file)
    *mlp\t             = ReadLong(file)
    *mlp\epochsTrained = ReadLong(file)
    *mlp\TrainTimeMs   = ReadFloat(file)
  
    Dim *mlp\Neuron(*mlp\numNeurons - 1)
    For j = 0 To *mlp\numNeurons - 1
      With *mlp\Neuron(j)
        \b1 = ReadFloat(file) : \mb1 = ReadFloat(file) : \vb1 = ReadFloat(file)
        \w2 = ReadFloat(file) : \mw2 = ReadFloat(file) : \vw2 = ReadFloat(file)
        Dim \w1(*mlp\dims - 1)
        Dim \mw1(*mlp\dims - 1)
        Dim \vw1(*mlp\dims - 1)
        For d = 0 To *mlp\dims - 1
          \w1(d)  = ReadFloat(file)
          \mw1(d) = ReadFloat(file)
          \vw1(d) = ReadFloat(file)
        Next
      EndWith
    Next
  
    CloseFile(file)
    ProcedureReturn #True
  EndProcedure

EndModule

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 1
; Folding = ----
; EnableXP
; DPIAware