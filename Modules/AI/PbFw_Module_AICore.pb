; File: PbFw_Module_AICore.pb

DeclareModule AICore
  
  EnableExplicit
    ; --- Constants ---
  #TASK_CHIRP   = 0 ; Test 1: Frequency Drift Signal (Chirp + Phase Shift)
  #TASK_COMPLEX = 1 ; Test 2: Carrier Wave + High-Frequency Modulation
  #TASK_STEP    = 2 ; Test 3: Non-Periodic Impulse + Step Function
  
  #TASK2D_SMILEY  = 0 ; Test 1: Pixel Smiley
  #TASK2D_CHECKER = 1 ; Test 2: Checkerboard + Diagonal Ring
  #TASK2D_CROSS   = 2 ; Test 3: Precision Crosshair + Gradient

  Structure TData1D
    samples.i
    Array X.f(0)
    Array Y.f(0)
  EndStructure

  Structure TData2D
    width.i
    height.i
    samples.i
    Array X.f(0)
    Array Y.f(0)
    Array Target.f(0)
  EndStructure

  Declare GenerateDataset(*ds.AICore::TData1D, taskType.i, samples.i = 160)
  Declare GenerateDataset2D(*ds.AICore::TData2D, taskType.i, size.i = 32)
  
  Structure TDataND
    dims.i
    samples.i
    Array X.f(0)      ; Flaches Array: [sample * dims + d]
    Array Target.f(0) ; Zielwert:      [sample]
  EndStructure
  
  Declare GenerateDatasetND(*ds.AICore::TDataND, dims.i, samples.i)

EndDeclareModule

Module AICore
  
  EnableExplicit
  
  Procedure GenerateDataset(*ds.AICore::TData1D, taskType.i, samples.i = 160)
    Protected i.i, x.f, stepVal.f
    *ds\samples = samples
    Dim *ds\X(samples - 1)
    Dim *ds\Y(samples - 1)

    For i = 0 To samples - 1
      x = i / (samples - 1.0)
      *ds\X(i) = x

      Select taskType
        Case #TASK_CHIRP
          *ds\Y(i) = 0.75 * Sin(2.0 * #PI * (2.5 + 4.5 * x) * x + 0.7)

        Case #TASK_COMPLEX
          *ds\Y(i) = 0.6 * Sin(2.0 * #PI * 2.0 * x) + 0.35 * Cos(2.0 * #PI * 9.0 * x + 0.9)

        Case #TASK_STEP
          If x > 0.55
            stepVal = 0.35
          Else
            stepVal = -0.2
          EndIf
          *ds\Y(i) = Exp(-12.0 * Pow(x - 0.35, 2.0)) * Cos(18.0 * x) + stepVal
      EndSelect
    Next
  EndProcedure
  
  Procedure GenerateDataset2D(*ds.AICore::TData2D, taskType.i, size.i = 32)
    Protected px.i, py.i, idx.i
    Protected x.f, y.f, r.f, face.f, eyeL.i, eyeR.i, mouth.i
    Protected chk.f, ring.f, cross.f, box.f, maxXY.f, val.f
  
    *ds\width   = size
    *ds\height  = size
    *ds\samples = size * size
    Dim *ds\X(*ds\samples - 1)
    Dim *ds\Y(*ds\samples - 1)
    Dim *ds\Target(*ds\samples - 1)
  
    For py = 0 To size - 1
      For px = 0 To size - 1
        idx = py * size + px
        *ds\X(idx) = px / (size - 1.0)
        *ds\Y(idx) = py / (size - 1.0)
  
        x = *ds\X(idx) - 0.5
        y = *ds\Y(idx) - 0.5
        r = Sqr(x * x + y * y)
  
        Select taskType
          Case #TASK2D_SMILEY
            If r < 0.42 : face = 0.5 : Else : face = -0.7 : EndIf
            eyeL  = Bool(Sqr((x + 0.15)*(x + 0.15) + (y + 0.12)*(y + 0.12)) < 0.065)
            eyeR  = Bool(Sqr((x - 0.15)*(x - 0.15) + (y + 0.12)*(y + 0.12)) < 0.065)
            mouth = Bool(y > 0.05 And Abs(r - 0.24) < 0.045 And Abs(x) < 0.22)
            If eyeL Or eyeR Or mouth
              *ds\Target(idx) = -0.95
            Else
              *ds\Target(idx) = face
            EndIf
  
          Case #TASK2D_CHECKER
            If (Int(*ds\X(idx) * 8.0) + Int(*ds\Y(idx) * 8.0)) % 2 = 0
              chk = 0.45
            Else
              chk = -0.45
            EndIf
            If Abs(r - 0.3) < 0.05 : ring = 0.5 : Else : ring = 0.0 : EndIf
            val = chk + ring
            If val > 1.0 : val = 1.0 : ElseIf val < -1.0 : val = -1.0 : EndIf
            *ds\Target(idx) = val
  
          Case #TASK2D_CROSS
            If Abs(x) < 0.04 Or Abs(y) < 0.04 : cross = 0.85 : Else : cross = -0.6 : EndIf
            maxXY = Abs(x) : If Abs(y) > maxXY : maxXY = Abs(y) : EndIf
            If Abs(maxXY - 0.32) < 0.03 : box = 0.7 : Else : box = 0.0 : EndIf
            val = cross + box + x * 0.4
            If val > 1.0 : val = 1.0 : ElseIf val < -1.0 : val = -1.0 : EndIf
            *ds\Target(idx) = val
        EndSelect
      Next
    Next
  EndProcedure

  Procedure GenerateDatasetND(*ds.AICore::TDataND, dims.i, samples.i)
    *ds\dims    = dims
    *ds\samples = samples
    If samples > 0 And dims > 0
      Dim *ds\X(samples * dims - 1)
      Dim *ds\Target(samples - 1)
    EndIf
  EndProcedure

EndModule

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 132
; FirstLine = 96
; Folding = -
; EnableXP
; DPIAware