; ===========================================================================
;  FILE : PbFw_Module_DOSC.pb
;  NAME : Module DOSC [DOSC::]
;  DESC : Digital Oscillator, Frequency Sweep & Noise Generator Engine.
;         Provides phase-locked Sine, Triangle, Sawtooth, PWM Rectangle,
;         band-limited PolyBLEP waveforms, linear/logarithmic sweeps, and
;         White / Voss-McCartney Pink Noise generators in Double-precision.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  1.0 Release Version
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All (Windows, Linux, macOS)
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

XIncludeFile "..\PbFw_Module_PbFw.pb"

DeclareModule DOSC
  EnableExplicit

  Enumeration eOscillatorType
    #DOSC_Wave_Sine = 0
    #DOSC_Wave_Triangle
    #DOSC_Wave_SawTooth       ; Naive 8-bit style sawtooth (for retro SFX)
    #DOSC_Wave_Rectangle      ; Naive 8-bit style PWM square (for retro SFX)
    #DOSC_Wave_SawBLEP        ; Anti-aliased PolyBLEP studio sawtooth
    #DOSC_Wave_SquareBLEP     ; Anti-aliased PolyBLEP studio PWM square
  EndEnumeration

  Enumeration eNoiseType
    #DOSC_Noise_White = 0
    #DOSC_Noise_Pink
  EndEnumeration

  Structure TOscillatorState
    Phase.d ; Persistent phase accumulator [0.0 .. 1.0)
  EndStructure

  Structure TOscillatorSweepState
    Phase.d           ; Persistent phase accumulator [0.0 .. 1.0)
    CurrentSample.d   ; Current sweep position in samples
    DurationSamples.d ; Total sweep duration in samples
    StartFreq.d       ; Start frequency in Hz
    EndFreq.d         ; End frequency in Hz
    CurrentFreq.d     ; Instantaneous frequency in Hz
    FreqStep.d        ; Per-sample additive step (linear) or multiplier (log)
    IsLogarithmic.i   ; #True = logarithmic sweep, #False = linear sweep
  EndStructure

  Structure TNoiseState
    Rows.d[16]    ; Persistent rows for Voss-McCartney Pink Noise generator
    RunningSum.d  ; Running sum of rows for Pink Noise
    Index.i       ; Sequence index to determine which row to update
  EndStructure

  ; Generates a block of mono audio samples using a phase-locked oscillator
  Declare   Osc_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, Type.i, Frequency.d, PulseWidth.d, *State.TOscillatorState)

  ; Initializes a linear or logarithmic frequency sweep state
  Declare.i Osc_InitSweep(*State.TOscillatorSweepState, startFreq.d, endFreq.d, durationSecs.d, SampleRate.d, IsLogarithmic.i)

  ; Generates a block of mono audio samples with a continuous frequency sweep
  Declare   OscSweep_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, Type.i, PulseWidth.d, *State.TOscillatorSweepState)

  ; Initializes the Voss-McCartney Pink Noise generator state
  Declare   Noise_InitState(*State.TNoiseState)

  ; Generates a block of mono White or Pink Noise samples
  Declare   Noise_ProcessBlock(Array Signal.d(1), Length.i, Type.i, *State.TNoiseState)
EndDeclareModule

Module DOSC
  EnableExplicit
  ; PbFw::ListModule(#PB_Compiler_Module)

  ; ============================================================================
  ; NAME: _PolyBLEP
  ; DESC: Computes a 2-point Polynomial Bandlimited Step residual to suppress
  ; DESC: aliasing around discontinuities in Sawtooth and Square waveforms.
  ; VAR(t.d) : Normalized oscillator phase [0.0 .. 1.0)
  ; VAR(dt.d) : Normalized phase increment per sample (FreqHz / SampleRate)
  ; RET.d : Bandlimiting correction value
  ; ============================================================================
  Procedure.d _PolyBLEP(t.d, dt.d)
    If dt <= 0.0 : ProcedureReturn 0.0 : EndIf
    If t < dt
      t / dt
      ProcedureReturn t + t - t * t - 1.0
    ElseIf t > 1.0 - dt
      t = (t - 1.0) / dt
      ProcedureReturn t * t + t + t + 1.0
    EndIf
    ProcedureReturn 0.0
  EndProcedure

  ; ============================================================================
  ; NAME: Osc_ProcessBlock
  ; DESC: Generates a block of mono audio samples using a phase-locked oscillator.
  ; VAR(Signal.d(1)) : Output array resized to Length
  ; VAR(Length.i) : Number of audio samples to generate
  ; VAR(SampleRate.d) : Target sampling frequency in Hz (e.g., 44100.0)
  ; VAR(Type.i) : Waveform constant (#DOSC_Wave_Sine .. #DOSC_Wave_SquareBLEP)
  ; VAR(Frequency.d) : Oscillator frequency in Hz
  ; VAR(PulseWidth.d) : Duty cycle for Rectangle/SquareBLEP [0.01 .. 0.99]
  ; VAR(*State.TOscillatorState) : Pointer to persistent phase accumulator
  ; RET : None
  ; ============================================================================
  Procedure Osc_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, Type.i, Frequency.d, PulseWidth.d, *State.TOscillatorState)
    Protected.i I
    Protected.d p, outVal, t2, twoPi = 2.0 * #PI
    If Length <= 0 Or SampleRate <= 0.0 Or *State = 0 : ProcedureReturn : EndIf

    Dim Signal(Length - 1)
    Protected.d phaseInc     = Frequency / SampleRate
    Protected.d currentPhase = *State\Phase

    If PulseWidth <= 0.01 : PulseWidth = 0.01 : ElseIf PulseWidth >= 0.99 : PulseWidth = 0.99 : EndIf

    Select Type
      Case #DOSC_Wave_Sine
        For I = 0 To Length - 1
          Signal(I) = Sin(currentPhase * twoPi)
          currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
        Next

      Case #DOSC_Wave_Triangle
        For I = 0 To Length - 1
          p = currentPhase
          If p < 0.5 : Signal(I) = 4.0 * p - 1.0 : Else : Signal(I) = 3.0 - 4.0 * p : EndIf
          currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
        Next

      Case #DOSC_Wave_SawTooth
        For I = 0 To Length - 1
          Signal(I) = 2.0 * currentPhase - 1.0
          currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
        Next

      Case #DOSC_Wave_Rectangle
        For I = 0 To Length - 1
          If currentPhase < PulseWidth : Signal(I) = 1.0 : Else : Signal(I) = -1.0 : EndIf
          currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
        Next

      Case #DOSC_Wave_SawBLEP
        For I = 0 To Length - 1
          outVal = 2.0 * currentPhase - 1.0
          Signal(I) = outVal - _PolyBLEP(currentPhase, phaseInc)
          currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
        Next

      Case #DOSC_Wave_SquareBLEP
        For I = 0 To Length - 1
          If currentPhase < PulseWidth : outVal = 1.0 : Else : outVal = -1.0 : EndIf
          outVal + _PolyBLEP(currentPhase, phaseInc)
          t2 = currentPhase - PulseWidth : If t2 < 0.0 : t2 + 1.0 : EndIf
          Signal(I) = outVal - _PolyBLEP(t2, phaseInc)
          currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
        Next
    EndSelect

    *State\Phase = currentPhase
  EndProcedure

  ; ============================================================================
  ; NAME: Osc_InitSweep
  ; DESC: Initializes a linear or logarithmic frequency sweep state with
  ; DESC: precomputed per-sample frequency increment/multiplier for speed.
  ; VAR(*State.TOscillatorSweepState) : Pointer to sweep state structure
  ; VAR(startFreq.d) : Initial frequency in Hz
  ; VAR(endFreq.d) : Target end frequency in Hz
  ; VAR(durationSecs.d) : Total sweep duration in seconds
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz
  ; VAR(IsLogarithmic.i) : #True for exponential sweep, #False for linear sweep
  ; RET.i : #True if initialized successfully, #False otherwise
  ; ============================================================================
  Procedure.i Osc_InitSweep(*State.TOscillatorSweepState, startFreq.d, endFreq.d, durationSecs.d, SampleRate.d, IsLogarithmic.i)
    If *State = 0 Or durationSecs <= 0.0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf
    With *State
      \StartFreq       = startFreq
      \EndFreq         = endFreq
      \DurationSamples = durationSecs * SampleRate
      \IsLogarithmic   = IsLogarithmic
      \CurrentSample   = 0.0
      \CurrentFreq     = startFreq
      \Phase           = 0.0
      If IsLogarithmic And startFreq > 0.0 And endFreq > 0.0
        \FreqStep = Pow(endFreq / startFreq, 1.0 / \DurationSamples)
      Else
        \IsLogarithmic = #False
        \FreqStep = (endFreq - startFreq) / \DurationSamples
      EndIf
    EndWith
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: OscSweep_ProcessBlock
  ; DESC: Generates a block of mono audio samples with a continuous frequency sweep.
  ; VAR(Signal.d(1)) : Output array resized to Length
  ; VAR(Length.i) : Number of audio samples to generate
  ; VAR(SampleRate.d) : Target sampling frequency in Hz
  ; VAR(Type.i) : Waveform constant (#DOSC_Wave_Sine .. #DOSC_Wave_SquareBLEP)
  ; VAR(PulseWidth.d) : Duty cycle for Rectangle/SquareBLEP [0.01 .. 0.99]
  ; VAR(*State.TOscillatorSweepState) : Pointer to initialized sweep state
  ; RET : None
  ; ============================================================================
  Procedure OscSweep_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, Type.i, PulseWidth.d, *State.TOscillatorSweepState)
    Protected.i I
    Protected.d p, outVal, t2, phaseInc, twoPi = 2.0 * #PI
    If Length <= 0 Or SampleRate <= 0.0 Or *State = 0 : ProcedureReturn : EndIf

    Dim Signal(Length - 1)
    Protected.d currentPhase  = *State\Phase
    Protected.d currentSample = *State\CurrentSample
    Protected.d duration      = *State\DurationSamples
    Protected.d curFreq       = *State\CurrentFreq
    Protected.d fEnd          = *State\EndFreq
    Protected.d fStep         = *State\FreqStep
    Protected.i isLog         = *State\IsLogarithmic

    If PulseWidth <= 0.01 : PulseWidth = 0.01 : ElseIf PulseWidth >= 0.99 : PulseWidth = 0.99 : EndIf

    For I = 0 To Length - 1
      phaseInc = curFreq / SampleRate
      Select Type
        Case #DOSC_Wave_Sine       : Signal(I) = Sin(currentPhase * twoPi)
        Case #DOSC_Wave_Triangle   : p = currentPhase : If p < 0.5 : Signal(I) = 4.0 * p - 1.0 : Else : Signal(I) = 3.0 - 4.0 * p : EndIf
        Case #DOSC_Wave_SawTooth   : Signal(I) = 2.0 * currentPhase - 1.0
        Case #DOSC_Wave_Rectangle  : If currentPhase < PulseWidth : Signal(I) = 1.0 : Else : Signal(I) = -1.0 : EndIf
        Case #DOSC_Wave_SawBLEP    : outVal = 2.0 * currentPhase - 1.0 : Signal(I) = outVal - _PolyBLEP(currentPhase, phaseInc)
        Case #DOSC_Wave_SquareBLEP : If currentPhase < PulseWidth : outVal = 1.0 : Else : outVal = -1.0 : EndIf : outVal + _PolyBLEP(currentPhase, phaseInc) : t2 = currentPhase - PulseWidth : If t2 < 0.0 : t2 + 1.0 : EndIf : Signal(I) = outVal - _PolyBLEP(t2, phaseInc)
      EndSelect

      currentPhase + phaseInc : If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
      If currentSample < duration
        If isLog : curFreq * fStep : Else : curFreq + fStep : EndIf
        currentSample + 1.0
      Else
        curFreq = fEnd
      EndIf
    Next

    *State\Phase         = currentPhase
    *State\CurrentSample = currentSample
    *State\CurrentFreq   = curFreq
  EndProcedure

  ; ============================================================================
  ; NAME: Noise_InitState
  ; DESC: Initializes the Voss-McCartney Pink Noise generator state with random seeds.
  ; VAR(*State.TNoiseState) : Pointer to noise state structure
  ; RET : None
  ; ============================================================================
  Procedure Noise_InitState(*State.TNoiseState)
    Protected.i I
    Protected.d invRandom = 1.0 / 100000.0
    If *State = 0 : ProcedureReturn : EndIf
    *State\RunningSum = 0.0 : *State\Index = 0
    For I = 0 To 15
      *State\Rows[I] = (Random(100000) * invRandom) - 0.5
      *State\RunningSum + *State\Rows[I]
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: Noise_ProcessBlock
  ; DESC: Generates a block of mono White or Voss-McCartney Pink Noise samples.
  ; VAR(Signal.d(1)) : Output array resized to Length
  ; VAR(Length.i) : Number of noise samples to generate
  ; VAR(Type.i) : #DOSC_Noise_White or #DOSC_Noise_Pink
  ; VAR(*State.TNoiseState) : Pointer to persistent noise state (for Pink Noise)
  ; RET : None
  ; ============================================================================
  Procedure Noise_ProcessBlock(Array Signal.d(1), Length.i, Type.i, *State.TNoiseState)
    Protected.i I, r, blank
    Protected.d invRandom = 1.0 / 100000.0, extraWhite
    If Length <= 0 : ProcedureReturn : EndIf
    Dim Signal(Length - 1)

    Select Type
      Case #DOSC_Noise_White
        For I = 0 To Length - 1 : Signal(I) = (Random(200000) * invRandom) - 1.0 : Next

      Case #DOSC_Noise_Pink
        If *State = 0 : ProcedureReturn : EndIf
        If *State\RunningSum = 0.0 And *State\Index = 0 : Noise_InitState(*State) : EndIf
        Protected.d runningSum = *State\RunningSum
        Protected.i index      = *State\Index
        For I = 0 To Length - 1
          index + 1 : blank = index : r = 0
          While (blank & 1) = 0 : blank >> 1 : r + 1 : Wend
          r = r & 15
          runningSum - *State\Rows[r]
          *State\Rows[r] = (Random(100000) * invRandom) - 0.5
          runningSum + *State\Rows[r]
          extraWhite = (Random(100000) * invRandom) - 0.5
          Signal(I)  = (runningSum + extraWhite) * 0.115
        Next
        *State\RunningSum = runningSum : *State\Index = index
    EndSelect
  EndProcedure

EndModule

; ===========================================================================
;  SELF-TEST / DEMO FOR : PbFw_Module_DOSC.pb
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  XIncludeFile "PbFw_Module_DSP.pb"
  XIncludeFile "..\AVCodecs\PbFw_Module_WAV.pb"
  XIncludeFile "PbFw_Module_DSPlot.pb"

  EnableExplicit

  #DOSC_SR = 44100.0
  #DOSC_N  = 22050 ; 0.5 sec

  Global gDoscTheme.DSPlot::TDSPlotTheme
  Global gDoscCtxWave.DSPlot::TDSPlot
  Global gDoscCtxSpec.DSPlot::TDSPlot

  Procedure _DemoDOSC(Mode.i)
    Protected Dim sig.d(0)
    Protected oscState.DOSC::TOscillatorState
    Protected swpState.DOSC::TOscillatorSweepState
    Protected nseState.DOSC::TNoiseState
    Protected title.s

    Select Mode
      Case 0 : DOSC::Osc_ProcessBlock(sig(), #DOSC_N, #DOSC_SR, DOSC::#DOSC_Wave_SawTooth, 1760.0, 0.5, @oscState) : title = "Naive Sawtooth 1760 Hz (Notice aliasing foldback in FFT)"
      Case 1 : DOSC::Osc_ProcessBlock(sig(), #DOSC_N, #DOSC_SR, DOSC::#DOSC_Wave_SawBLEP,  1760.0, 0.5, @oscState) : title = "PolyBLEP Sawtooth 1760 Hz (Clean alias-free harmonics)"
      Case 2 : DOSC::Noise_ProcessBlock(sig(), #DOSC_N, DOSC::#DOSC_Noise_White, @nseState) : title = "White Noise (Flat FFT Spectrum)"
      Case 3 : DOSC::Noise_ProcessBlock(sig(), #DOSC_N, DOSC::#DOSC_Noise_Pink,  @nseState) : title = "Voss-McCartney Pink Noise (-3 dB/Octave slope)"
      Case 4 : DOSC::Osc_InitSweep(@swpState, 110.0, 3520.0, 0.5, #DOSC_SR, #True) : DOSC::OscSweep_ProcessBlock(sig(), #DOSC_N, #DOSC_SR, DOSC::#DOSC_Wave_Sine, 0.5, @swpState) : title = "Logarithmic Sine Sweep (110 Hz -> 3520 Hz)"
    EndSelect

    DSPlot::DrawWaveform(@gDoscCtxWave, sig(), #DOSC_SR, @gDoscTheme, title)

    Protected Dim fftBuf.Complex::TComplex(2047), Dim noM.d(0), i.i
    For i = 0 To 2047 : fftBuf(i)\re = sig(i + 1024) : fftBuf(i)\im = 0.0 : Next
    DSP::ApplyFilterWindow(fftBuf(), 2048, DSP::#FiltWinType_Hanning)
    DSP::FFT_Radix2_cmplx(fftBuf(), 2048)
    DSPlot::DrawSpectrum(@gDoscCtxSpec, fftBuf(), 2048, #DOSC_SR, @gDoscTheme, noM(), "FFT Magnitude Spectrum (dBFS)", DSPlot::#SCALE_LOGARITHMIC, -85.0, 0.0)

    WAV::PlayBuffer16(sig(), #DOSC_N, Int(#DOSC_SR))
  EndProcedure

  If InitSound() And OpenWindow(0, 100, 100, 900, 520, "PbFw::DOSC - Digital Oscillator & Noise Test", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ButtonGadget(10, 15,  12, 165, 28, "1. Naive Saw (1760 Hz)")
    ButtonGadget(11, 190, 12, 175, 28, "2. PolyBLEP Saw (1760 Hz)")
    ButtonGadget(12, 375, 12, 155, 28, "3. White Noise")
    ButtonGadget(13, 540, 12, 165, 28, "4. Pink Noise (1/f)")
    ButtonGadget(14, 715, 12, 170, 28, "5. Log Sine Sweep")

    CanvasGadget(20, 15,  52, 870, 220)
    CanvasGadget(21, 15, 285, 870, 220)

    DSPlot::InitTheme(@gDoscTheme, DSPlot::#THEME_STUDIO_DARK)
    DSPlot::InitContext(@gDoscCtxWave, 20, #True, #True)
    DSPlot::InitContext(@gDoscCtxSpec, 21, #True, #True)
    _DemoDOSC(1)

    Define ev.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        Select EventGadget()
          Case 10 To 14 : _DemoDOSC(EventGadget() - 10)
          Case 20       : DSPlot::HandleEvent(@gDoscCtxWave, EventType(), @gDoscTheme)
          Case 21       : DSPlot::HandleEvent(@gDoscCtxSpec, EventType(), @gDoscTheme)
        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow
    
    DSPlot::FreeContext(@gDoscCtxWave)
    DSPlot::FreeContext(@gDoscCtxSpec)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 329
; FirstLine = 321
; Folding = --
; DPIAware
; CPU = 5