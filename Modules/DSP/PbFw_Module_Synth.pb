; ===========================================================================
;  FILE : PbFw_Module_Synth.pb 
;  NAME : Module Synth [Synth::]
;  DESC : Polyphonic Anti-Aliased Synthesizer & 4D-IQC Wavetable Engine.
;         Provides PolyBLEP oscillators, ADSR envelopes, resonant DSP filters,
;         polyphonic voice allocation, and 4D-IQC neural wavetable morphing.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  0.1 Developer Version
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All (Windows, Linux, macOS)
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

; ===========================================================================
;  HOW THE 4D-IQC NEURAL WAVETABLE SYNTHESIZER WORKS (QUICK GUIDE)
; ===========================================================================
;
;  1. WHAT IS A WAVETABLE?
;     Every musical tone consists of a repeating single-cycle wave shape
;     (256 samples). A pure Sine wave sounds soft and flute-like, while a
;     Sawtooth or Bell wave contains rich overtones and sounds bright.
;
;  2. WHAT DO THE 4D-IQC NEURONS DO?
;     Instead of storing hundreds of static audio tables in memory, a 4D-IQC
;     Gabor Wavelet Network (48 complex neurons) learns a continuous 4D
;     sound landscape:
;       - Input X : Phase angle within one wave cycle [-1.0 .. +1.0]
;       - Input Y : Morph X (blends Warm/Round <-> Bright/Rich harmonics)
;       - Input Z : Morph Y (blends Pure Tones <-> Complex Bell/Formants)
;       - Input W : Reserved harmonic modulation axis
;
;     Because 4D Gabor wavelets are infinitely smooth (C-infinity), moving
;     Morph X or Morph Y queries brand-new intermediate wave shapes directly
;     from the neural network without clicks or stepping artifacts.
;
;  3. SIGNAL FLOW PER VOICE (16-VOICE POLYPHONY):
;     [Oscillator 1 + Detuned Osc 2 + Sub-Osc (-1 Oct)]
;            -> [ADSR Amplitude & Filter Envelope]
;            -> [Resonant DSP Low-Pass Filter (IIR_ProcessBlock)]
;            -> [Master Mix -> TPDF 16-Bit Output / AudioIO]
;
;  4. HOW TO USE THE SELF-TEST DEMO (PRESS F5):
;     - Select "Osc: 4D-IQC Neural Morph" in the top-left dropdown.
;     - Drag "Morph X" and "Morph Y" to sculpt the wave shape in real time
;       (watch the top-left single-cycle scope and top-right FFT spectrum).
;     - Adjust "Cutoff" to sweep the resonant low-pass filter.
;     - Click the chord buttons to hear 4-voice polyphony with ADSR release.
; ===========================================================================

;- --------------------------------------------------------------------------
;- Include Files
;  --------------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "PbFw_Module_DSP.pb"
XIncludeFile "..\AI\PbFw_Module_AICore.pb"
XIncludeFile "..\AI\PbFw_Module_IQC.pb"

DeclareModule Synth
  EnableExplicit

  ;- ------------------------------------------------------------------------
  ;- CONSTANTS & ENUMERATIONS
  ;- ------------------------------------------------------------------------

  #MAX_VOICES     = 16
  #WAVETABLE_SIZE = 256

  Enumeration EWaveform
    #WAVE_SINE = 0
    #WAVE_TRIANGLE
    #WAVE_SAW
    #WAVE_SQUARE
    #WAVE_NOISE
    #WAVE_IQC_MORPH
  EndEnumeration

  Enumeration EEnvStage
    #ENV_IDLE = 0
    #ENV_ATTACK
    #ENV_DECAY
    #ENV_SUSTAIN
    #ENV_RELEASE
  EndEnumeration

  ;- ------------------------------------------------------------------------
  ;- STRUCTURES
  ;- ------------------------------------------------------------------------

  Structure TADSRParams
    AttackSec.d     ; Attack time in seconds (e.g., 0.01)
    DecaySec.d      ; Decay time in seconds (e.g., 0.15)
    SustainLevel.d  ; Sustain amplitude [0.0 .. 1.0] (e.g., 0.70)
    ReleaseSec.d    ; Release time in seconds (e.g., 0.25)
  EndStructure

  Structure TADSRState
    Stage.i         ; Current stage (#ENV_IDLE .. #ENV_RELEASE)
    Level.d         ; Current envelope output [0.0 .. 1.0]
    ReleaseStart.d  ; Amplitude captured when NoteOff occurred
  EndStructure

  Structure TSynthPatch
    Waveform.i      ; Primary oscillator waveform (#WAVE_SINE .. #WAVE_IQC_MORPH)
    SubOctaveMix.d  ; Sub-oscillator (-1 octave sine/square) mix [0.0 .. 1.0]
    DetuneCents.d   ; Second unison oscillator detune in cents (e.g., 12.0)
    PulseWidth.d    ; Square wave duty cycle [0.05 .. 0.95] (default 0.5)
    CutoffHz.d      ; Resonant LowPass filter cutoff in Hz (e.g., 2400.0)
    ResonanceQ.d    ; Filter resonance Q factor (e.g., 1.2)
    EnvFilterAmt.d  ; Envelope modulation depth on filter cutoff in Hz
    MasterGain.d    ; Output gain [0.0 .. 1.0]
    MorphX.d        ; 4D-IQC Wavetable morph coordinate X [-1.0 .. +1.0]
    MorphY.d        ; 4D-IQC Wavetable morph coordinate Y [-1.0 .. +1.0]
    MorphZ.d        ; 4D-IQC Wavetable morph coordinate Z [-1.0 .. +1.0]
    AmpEnv.TADSRParams
  EndStructure

  Structure TVoiceSlot
    Active.i        ; #True while voice is sounding
    MidiNote.i      ; Assigned MIDI note number [0..127]
    Velocity.d      ; Note-on velocity [0.0 .. 1.0]
    FreqHz.d        ; Base frequency in Hz
    Phase1.d        ; Primary oscillator phase [0.0 .. 1.0)
    Phase2.d        ; Detuned unison oscillator phase [0.0 .. 1.0)
    PhaseSub.d      ; Sub-oscillator phase [0.0 .. 1.0)
    Env.TADSRState  ; Per-voice amplitude/filter envelope state
    Filter.DSP::TBiquadState ; Per-voice resonant filter state
    FilterCoeffs.DSP::TBiquadCoeffs 
    FilterState.DSP::TBiquadState 
  EndStructure

  Structure TSynthEngine
    SampleRate.d
    Patch.TSynthPatch
    Voices.TVoiceSlot[#MAX_VOICES]
    IQCNet.IQC::TIQCNet4D
    IQCData.AICore::TDataND
    Wavetable.d[#WAVETABLE_SIZE]
    HasIQCWavetable.i
    IsInitialized.i
  EndStructure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC FUNCTIONS
  ;- ------------------------------------------------------------------------

  ; Converts a MIDI note number (e.g., 69 = A4) to frequency in Hz
  Declare.d NoteToHz(MidiNote.i, TuningA4.d = 440.0)

  ; Initializes a TSynthPatch with a warm polyphonic lead/pad default preset
  Declare   InitPatch(*Patch.TSynthPatch)

  ; Initializes the polyphonic synthesizer engine at the given sample rate
  Declare.i Init(*Engine.TSynthEngine, SampleRate.d = 44100.0)

  ; Trains the internal 4D-IQC network on classic waveforms for neural morphing
  ; and updates the active lookup wavetable
  Declare.d TrainIQCWavetable(*Engine.TSynthEngine, NumWavelets.i = 48, Cycles.i = 60)

  ; Evaluates the trained 4D-IQC network at (MorphX, MorphY, MorphZ) into Wavetable()
  Declare.i UpdateIQCWavetable(*Engine.TSynthEngine)

  ; Triggers a polyphonic note-on event (allocates free voice or steals oldest)
  Declare.i NoteOn(*Engine.TSynthEngine, MidiNote.i, Velocity.d = 0.85)

  ; Releases all voices matching MidiNote into their ADSR release stage
  Declare   NoteOff(*Engine.TSynthEngine, MidiNote.i)

  ; Immediately silences all active voices
  Declare   AllNotesOff(*Engine.TSynthEngine)

  ; Renders a block of mono audio samples into OutBuffer() (ready for AudioIO!)
  Declare.i ProcessBlock(*Engine.TSynthEngine, Array OutBuffer.d(1), NumSamples.i)
EndDeclareModule

; ===========================================================================
;  FILE : PbFw_Module_Synth.pb (PART 2 / 3)
;  DESC : PolyBLEP Oscillators, ADSR State Machine & 4D-IQC Wavetable Builder
; ===========================================================================

Module Synth
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)

  ;- ------------------------------------------------------------------------
  ;- PRIVATE DSP HELPERS (PolyBLEP & Envelopes)
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: _PolyBLEP
  ; DESC: Computes a 2-point Polynomial Bandlimited Step correction term to
  ; DESC: suppress aliasing around discontinuities in Saw and Square waveforms.
  ; VAR(t.d) : Normalized oscillator phase [0.0 .. 1.0)
  ; VAR(dt.d) : Normalized phase increment per sample (FreqHz / SampleRate)
  ; RET.d : Bandlimiting residual correction value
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
  ; NAME: _RenderOscSample
  ; DESC: Generates one anti-aliased oscillator sample for the selected waveform.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine (for IQC wavetable)
  ; VAR(Phase.d) : Normalized oscillator phase [0.0 .. 1.0)
  ; VAR(PhaseInc.d) : Phase step per sample (FreqHz / SampleRate)
  ; VAR(Waveform.i) : Waveform constant (#WAVE_SINE .. #WAVE_IQC_MORPH)
  ; VAR(PulseWidth.d) : Duty cycle for square wave [0.05 .. 0.95]
  ; RET.d : Oscillator sample in [-1.0 .. +1.0]
  ; ============================================================================
  Procedure.d _RenderOscSample(*Engine.TSynthEngine, Phase.d, PhaseInc.d, Waveform.i, PulseWidth.d)
    Protected out.d, t2.d, idx0.i, idx1.i, frac.d, pos.d
    Select Waveform
      Case #WAVE_SINE
        ProcedureReturn Sin(2.0 * #PI * Phase)

      Case #WAVE_TRIANGLE
        out = 4.0 * Phase - 1.0
        If Phase >= 0.5 : out = 3.0 - 4.0 * Phase : EndIf
        ProcedureReturn out

      Case #WAVE_SAW
        out = (2.0 * Phase) - 1.0
        out - _PolyBLEP(Phase, PhaseInc)
        ProcedureReturn out

      Case #WAVE_SQUARE
        If Phase < PulseWidth : out = 1.0 : Else : out = -1.0 : EndIf
        out + _PolyBLEP(Phase, PhaseInc)
        t2 = Phase - PulseWidth
        If t2 < 0.0 : t2 + 1.0 : EndIf
        out - _PolyBLEP(t2, PhaseInc)
        ProcedureReturn out

      Case #WAVE_NOISE
        ProcedureReturn (Random(20000) - 10000) * 0.0001

      Case #WAVE_IQC_MORPH
        If *Engine And *Engine\HasIQCWavetable
          pos  = Phase * #WAVETABLE_SIZE
          idx0 = Int(pos) & (#WAVETABLE_SIZE - 1)
          idx1 = (idx0 + 1) & (#WAVETABLE_SIZE - 1)
          frac = pos - Int(pos)
          ProcedureReturn *Engine\Wavetable[idx0] * (1.0 - frac) + *Engine\Wavetable[idx1] * frac
        Else
          ProcedureReturn Sin(2.0 * #PI * Phase)
        EndIf
    EndSelect
    ProcedureReturn 0.0
  EndProcedure

  ; ============================================================================
  ; NAME: _StepADSR
  ; DESC: Advances a voice's ADSR amplitude envelope by one sample.
  ; VAR(*Env.TADSRState) : Pointer to per-voice envelope state
  ; VAR(*Params.TADSRParams) : Pointer to patch ADSR time/level parameters
  ; VAR(SampleRate.d) : Audio sampling rate in Hz
  ; RET.d : Current envelope gain [0.0 .. 1.0]
  ; ============================================================================
  Procedure.d _StepADSR(*Env.TADSRState, *Params.TADSRParams, SampleRate.d)
    Protected stepVal.d
    Select *Env\Stage
      Case #ENV_ATTACK
        If *Params\AttackSec <= 0.0005
          *Env\Level = 1.0 : *Env\Stage = #ENV_DECAY
        Else
          *Env\Level + 1.0 / (*Params\AttackSec * SampleRate)
          If *Env\Level >= 1.0 : *Env\Level = 1.0 : *Env\Stage = #ENV_DECAY : EndIf
        EndIf

      Case #ENV_DECAY
        If *Params\DecaySec <= 0.0005
          *Env\Level = *Params\SustainLevel : *Env\Stage = #ENV_SUSTAIN
        Else
          stepVal = (1.0 - *Params\SustainLevel) / (*Params\DecaySec * SampleRate)
          *Env\Level - stepVal
          If *Env\Level <= *Params\SustainLevel
            *Env\Level = *Params\SustainLevel : *Env\Stage = #ENV_SUSTAIN
          EndIf
        EndIf

      Case #ENV_SUSTAIN
        *Env\Level = *Params\SustainLevel

      Case #ENV_RELEASE
        If *Params\ReleaseSec <= 0.0005
          *Env\Level = 0.0 : *Env\Stage = #ENV_IDLE
        Else
          *Env\Level - (*Env\ReleaseStart / (*Params\ReleaseSec * SampleRate))
          If *Env\Level <= 0.0001 : *Env\Level = 0.0 : *Env\Stage = #ENV_IDLE : EndIf
        EndIf
    EndSelect
    ProcedureReturn *Env\Level
  EndProcedure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC MODULE IMPLEMENTATION
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: NoteToHz
  ; DESC: Converts a standard MIDI note number (0..127) to frequency in Hz.
  ; VAR(MidiNote.i) : MIDI note index (60 = C4, 69 = A4)
  ; VAR(TuningA4.d) : Reference pitch for A4 in Hz (default 440.0)
  ; RET.d : Frequency in Hz
  ; ============================================================================
  Procedure.d NoteToHz(MidiNote.i, TuningA4.d = 440.0)
    ProcedureReturn TuningA4 * Pow(2.0, (MidiNote - 69.0) / 12.0)
  EndProcedure

  ; ============================================================================
  ; NAME: InitPatch
  ; DESC: Initializes a TSynthPatch structure with a warm polyphonic synth lead.
  ; VAR(*Patch.TSynthPatch) : Pointer to patch structure to initialize
  ; RET : None
  ; ============================================================================
  Procedure InitPatch(*Patch.TSynthPatch)
    If *Patch = 0 : ProcedureReturn : EndIf
    *Patch\Waveform            = #WAVE_SAW
    *Patch\SubOctaveMix        = 0.25
    *Patch\DetuneCents         = 10.0
    *Patch\PulseWidth          = 0.50
    *Patch\CutoffHz            = 2600.0
    *Patch\ResonanceQ          = 1.40
    *Patch\EnvFilterAmt        = 1800.0
    *Patch\MasterGain          = 0.35
    *Patch\MorphX              = 0.0
    *Patch\MorphY              = 0.0
    *Patch\MorphZ              = 0.0
    *Patch\AmpEnv\AttackSec    = 0.015
    *Patch\AmpEnv\DecaySec     = 0.180
    *Patch\AmpEnv\SustainLevel = 0.65
    *Patch\AmpEnv\ReleaseSec   = 0.280
  EndProcedure

  ; ============================================================================
  ; NAME: Init
  ; DESC: Initializes the polyphonic synthesizer engine and resets all voices.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; VAR(SampleRate.d) : Audio output sampling rate in Hz (default 44100.0)
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Init(*Engine.TSynthEngine, SampleRate.d = 44100.0)
    Protected v.i
    If *Engine = 0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf
    *Engine\SampleRate      = SampleRate
    *Engine\HasIQCWavetable = #False
    InitPatch(@*Engine\Patch)
    For v = 0 To #MAX_VOICES - 1
      *Engine\Voices[v]\Active    = #False
      *Engine\Voices[v]\Env\Stage = #ENV_IDLE
      *Engine\Voices[v]\Env\Level = 0.0
    Next
    *Engine\IsInitialized = #True
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: UpdateIQCWavetable
  ; DESC: Evaluates the trained 4D-IQC network across one full phase cycle
  ; DESC: [-1..+1] at the patch's (MorphX, MorphY, MorphZ) coordinates.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; RET.i : #True if wavetable was updated, #False if not initialized
  ; ============================================================================
  Procedure.i UpdateIQCWavetable(*Engine.TSynthEngine)
    Protected i.i, maxAmp.d = 0.0001
    Protected xIn.IQC::TVecIQC, zOut.IQC::TComplex
    If *Engine = 0 Or *Engine\IsInitialized = #False : ProcedureReturn #False : EndIf

    xIn\y = *Engine\Patch\MorphX
    xIn\z = *Engine\Patch\MorphY
    xIn\w = *Engine\Patch\MorphZ

    For i = 0 To #WAVETABLE_SIZE - 1
      xIn\x = (i / (#WAVETABLE_SIZE - 1.0)) * 2.0 - 1.0
      IQC::ForwardComplex_4D(@*Engine\IQCNet, @xIn, @zOut)
      *Engine\Wavetable[i] = zOut\re
      If Abs(zOut\re) > maxAmp : maxAmp = Abs(zOut\re) : EndIf
    Next

    For i = 0 To #WAVETABLE_SIZE - 1
      *Engine\Wavetable[i] / maxAmp
    Next
    *Engine\HasIQCWavetable = #True
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: TrainIQCWavetable
  ; DESC: Trains the internal 4D-IQC wavelet network on a 3D morph grid of
  ; DESC: Sine, Triangle, Sawtooth, and Formant-Bell waveforms.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; VAR(NumWavelets.i) : Number of 4D Gabor wavelets (default 48)
  ; VAR(Cycles.i) : Training epochs (default 60)
  ; RET.d : Final Mean Squared Error (MSE) after training
  ; ============================================================================
  Procedure.d TrainIQCWavetable(*Engine.TSynthEngine, NumWavelets.i = 48, Cycles.i = 60)
    Protected pIdx.i, mX.i, mY.i, row.i = 0, j.i
    Protected phase.d, nx.d, ny.d, wSine.d, wTri.d, wSaw.d, wBell.d, target.d
    Protected samplesPerCycle.i = 64, gridSteps.i = 3
    Protected totalRows.i = samplesPerCycle * gridSteps * gridSteps

    If *Engine = 0 Or *Engine\IsInitialized = #False : ProcedureReturn -1.0 : EndIf

    AICore::GenerateDatasetND(@*Engine\IQCData, 4, totalRows)

    For mX = 0 To gridSteps - 1
      nx = (mX / (gridSteps - 1.0)) * 2.0 - 1.0
      For mY = 0 To gridSteps - 1
        ny = (mY / (gridSteps - 1.0)) * 2.0 - 1.0
        For pIdx = 0 To samplesPerCycle - 1
          phase = pIdx / samplesPerCycle
          wSine = Sin(2.0 * #PI * phase)
          wTri  = 4.0 * phase - 1.0 : If phase >= 0.5 : wTri = 3.0 - 4.0 * phase : EndIf
          wSaw  = 2.0 * phase - 1.0
          wBell = 0.6 * Sin(2.0 * #PI * phase) + 0.3 * Sin(6.0 * #PI * phase) + 0.15 * Cos(10.0 * #PI * phase)

          target = ((1.0 - nx) * 0.5) * (((1.0 - ny) * 0.5) * wSine + ((1.0 + ny) * 0.5) * wTri) +
                   ((1.0 + nx) * 0.5) * (((1.0 - ny) * 0.5) * wSaw  + ((1.0 + ny) * 0.5) * wBell)

          *Engine\IQCData\X(row * 4 + 0) = (pIdx / (samplesPerCycle - 1.0)) * 2.0 - 1.0
          *Engine\IQCData\X(row * 4 + 1) = nx
          *Engine\IQCData\X(row * 4 + 2) = ny
          *Engine\IQCData\X(row * 4 + 3) = 0.0
          *Engine\IQCData\Target(row)    = target
          row + 1
        Next
      Next
    Next

    IQC::Init_4D(@*Engine\IQCNet, NumWavelets, IQC::#MODE_GABOR, 1.0, 14.0, 4)
    For j = 0 To *Engine\IQCNet\numNeurons - 1
      *Engine\IQCNet\neurons(j)\center\x = (Random(1900) - 950) / 1000.0
      *Engine\IQCNet\neurons(j)\center\y = (Random(1900) - 950) / 1000.0
      *Engine\IQCNet\neurons(j)\center\z = (Random(1900) - 950) / 1000.0
      *Engine\IQCNet\neurons(j)\center\w = (Random(1900) - 950) / 1000.0
      *Engine\IQCNet\neurons(j)\invS2    = 1.5 + Mod(j, 4) * 0.9
    Next

    IQC::Train_4D(@*Engine\IQCNet, @*Engine\IQCData, Cycles, 0.03, #True, 0.002)
    UpdateIQCWavetable(*Engine)
    ProcedureReturn IQC::EvaluateMSE_4D(@*Engine\IQCNet, @*Engine\IQCData)
  EndProcedure

  ; ============================================================================
  ; NAME: NoteOn
  ; DESC: Allocates a free voice slot (or steals voice 0) and triggers NoteOn.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; VAR(MidiNote.i) : MIDI note number [0..127]
  ; VAR(Velocity.d) : Key velocity [0.0 .. 1.0]
  ; RET.i : Allocated voice index [0..#MAX_VOICES-1], or -1 on error
  ; ============================================================================
  Procedure.i NoteOn(*Engine.TSynthEngine, MidiNote.i, Velocity.d = 0.85)
    Protected v.i, slot.i = -1
    If *Engine = 0 Or *Engine\IsInitialized = #False : ProcedureReturn -1 : EndIf

    For v = 0 To #MAX_VOICES - 1
      If *Engine\Voices[v]\Active = #False Or *Engine\Voices[v]\Env\Stage = #ENV_IDLE
        slot = v : Break
      EndIf
    Next
    If slot = -1 : slot = 0 : EndIf

    *Engine\Voices[slot]\Active     = #True
    *Engine\Voices[slot]\MidiNote   = MidiNote
    *Engine\Voices[slot]\Velocity   = Velocity
    *Engine\Voices[slot]\FreqHz     = NoteToHz(MidiNote)
    *Engine\Voices[slot]\Phase1     = 0.0
    *Engine\Voices[slot]\Phase2     = 0.25
    *Engine\Voices[slot]\PhaseSub   = 0.0
    *Engine\Voices[slot]\Env\Stage  = #ENV_ATTACK
    *Engine\Voices[slot]\Env\Level  = 0.0
    ClearStructure(@*Engine\Voices[slot]\FilterState, DSP::TBiquadState)
    ProcedureReturn slot
  EndProcedure

  ; ============================================================================
  ; NAME: NoteOff
  ; DESC: Transitions all active voices playing MidiNote into their Release stage.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; VAR(MidiNote.i) : MIDI note number to release
  ; RET : None
  ; ============================================================================
  Procedure NoteOff(*Engine.TSynthEngine, MidiNote.i)
    Protected v.i
    If *Engine = 0 : ProcedureReturn : EndIf
    For v = 0 To #MAX_VOICES - 1
      If *Engine\Voices[v]\Active And *Engine\Voices[v]\MidiNote = MidiNote And *Engine\Voices[v]\Env\Stage <> #ENV_RELEASE
        *Engine\Voices[v]\Env\ReleaseStart = *Engine\Voices[v]\Env\Level
        *Engine\Voices[v]\Env\Stage        = #ENV_RELEASE
      EndIf
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: AllNotesOff
  ; DESC: Immediately silences and resets all polyphonic voice slots.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; RET : None
  ; ============================================================================
  Procedure AllNotesOff(*Engine.TSynthEngine)
    Protected v.i
    If *Engine = 0 : ProcedureReturn : EndIf
    For v = 0 To #MAX_VOICES - 1
      *Engine\Voices[v]\Active = #False : *Engine\Voices[v]\Env\Stage = #ENV_IDLE : *Engine\Voices[v]\Env\Level = 0.0
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: ProcessBlock
  ; DESC: Renders NumSamples of polyphonic audio into OutBuffer() with dual
  ; DESC: detuned oscillators, sub-oscillator, ADSR, and per-voice DSP filter.
  ; VAR(*Engine.TSynthEngine) : Pointer to synthesizer engine state
  ; VAR(OutBuffer.d(1)) : 1D mono output buffer (size >= NumSamples)
  ; VAR(NumSamples.i) : Number of audio samples to render
  ; RET.i : Number of active voices rendered during this block
  ; ============================================================================
  Procedure.i ProcessBlock(*Engine.TSynthEngine, Array OutBuffer.d(1), NumSamples.i)
    Protected i.i, v.i, activeCount.i = 0
    Protected sr.d, detuneRatio.d, inc1.d, inc2.d, incSub.d
    Protected osc1.d, osc2.d, oscSub.d, envVal.d, voiceSig.d, mixSig.d, cutHz.d
    Protected wf.i, pw.d, subMix.d, baseCut.d, envAmt.d, resQ.d, gain.d

    If *Engine = 0 Or *Engine\IsInitialized = #False Or NumSamples <= 0 : ProcedureReturn 0 : EndIf

    sr          = *Engine\SampleRate
    wf          = *Engine\Patch\Waveform
    pw          = *Engine\Patch\PulseWidth
    subMix      = *Engine\Patch\SubOctaveMix
    baseCut     = *Engine\Patch\CutoffHz
    envAmt      = *Engine\Patch\EnvFilterAmt
    resQ        = *Engine\Patch\ResonanceQ
    gain        = *Engine\Patch\MasterGain
    detuneRatio = Pow(2.0, *Engine\Patch\DetuneCents / 1200.0)

    For i = 0 To NumSamples - 1 
      OutBuffer(i) = 0.0 
    Next

    Protected Dim voiceBuf.d(NumSamples - 1)

    For v = 0 To #MAX_VOICES - 1
      If *Engine\Voices[v]\Active
        activeCount + 1
        inc1   = *Engine\Voices[v]\FreqHz / sr
        inc2   = (*Engine\Voices[v]\FreqHz * detuneRatio) / sr
        incSub = (*Engine\Voices[v]\FreqHz * 0.5) / sr

        For i = 0 To NumSamples - 1
          envVal = _StepADSR(@*Engine\Voices[v]\Env, @*Engine\Patch\AmpEnv, sr)
          If *Engine\Voices[v]\Env\Stage = #ENV_IDLE
            *Engine\Voices[v]\Active = #False 
            Break
          EndIf

          osc1   = _RenderOscSample(*Engine, *Engine\Voices[v]\Phase1, inc1, wf, pw)
          osc2   = _RenderOscSample(*Engine, *Engine\Voices[v]\Phase2, inc2, wf, pw)
          oscSub = Sin(2.0 * #PI * *Engine\Voices[v]\PhaseSub)

          *Engine\Voices[v]\Phase1 + inc1     : If *Engine\Voices[v]\Phase1 >= 1.0   : *Engine\Voices[v]\Phase1 - 1.0   : EndIf
          *Engine\Voices[v]\Phase2 + inc2     : If *Engine\Voices[v]\Phase2 >= 1.0   : *Engine\Voices[v]\Phase2 - 1.0   : EndIf
          *Engine\Voices[v]\PhaseSub + incSub : If *Engine\Voices[v]\PhaseSub >= 1.0 : *Engine\Voices[v]\PhaseSub - 1.0 : EndIf

          voiceBuf(i) = ((osc1 + osc2) * 0.5 + oscSub * subMix) * envVal * *Engine\Voices[v]\Velocity
        Next

        cutHz = baseCut + envAmt * *Engine\Voices[v]\Env\Level
        If cutHz > sr * 0.45 : cutHz = sr * 0.45 : ElseIf cutHz < 40.0 : cutHz = 40.0 : EndIf

        DSP::IIR_SetupLowPass(@*Engine\Voices[v]\FilterCoeffs, sr, cutHz, resQ)
        DSP::IIR_ProcessBlock(voiceBuf(), NumSamples, @*Engine\Voices[v]\FilterCoeffs, @*Engine\Voices[v]\FilterState)

        For i = 0 To NumSamples - 1
          OutBuffer(i) + voiceBuf(i) * gain
        Next
      EndIf
    Next
    ProcedureReturn activeCount
  EndProcedure
  
EndModule

; ===========================================================================
;  SELF-TEST / DEMO FOR : PbFw_Module_Synth.pb
;  DESC : Interactive Polyphonic Synthesizer & 4D-IQC Wavetable Morphing Demo
;         utilizing Synth::, DSP::, and DSPlot::.
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  XIncludeFile "PbFw_Module_DSPlot.pb"

  EnableExplicit

  Enumeration ESynthTestGadgets
    #GAD_SYN_CANVAS_WAVE = 1
    #GAD_SYN_CANVAS_SPEC
    #GAD_SYN_CANVAS_TABLE
    #GAD_SYN_COMBO_WAVE
    #GAD_SYN_TRACK_CUTOFF
    #GAD_SYN_TEXT_CUTOFF
    #GAD_SYN_TRACK_MORPH_X
    #GAD_SYN_TRACK_MORPH_Y
    #GAD_SYN_BTN_CHORD_C
    #GAD_SYN_BTN_CHORD_AM
    #GAD_SYN_BTN_CHORD_F
    #GAD_SYN_BTN_CHORD_G
  EndEnumeration

  #SYN_SR       = 44100.0
  #SYN_FFT_SIZE = 2048

  Global gSynEngine.Synth::TSynthEngine
  Global gSynTheme.DSPlot::TDSPlotTheme
  Global gSynCtxWave.DSPlot::TDSPlot
  Global gSynCtxSpec.DSPlot::TDSPlot
  Global gSynCtxTable.DSPlot::TDSPlot
  Global gSynSoundId.i = -1

  Procedure _RenderSynthVisuals(Array Audio.d(1), NumSamples.i)
    ; 1. Time-Domain Waveform
    DSPlot::DrawWaveform(@gSynCtxWave, Audio(), #SYN_SR, @gSynTheme, "Polyphonic Output Waveform (Wheel=Zoom, DblClick=Reset)")

    ; 2. FFT Magnitude Spectrum
    If NumSamples >= #SYN_FFT_SIZE
      Protected Dim fftBuf.Complex::TComplex(#SYN_FFT_SIZE - 1)
      Protected Dim noMarkers.d(0)
      Protected i.i, offset.i = (NumSamples - #SYN_FFT_SIZE) / 4
      For i = 0 To #SYN_FFT_SIZE - 1
        fftBuf(i)\re = Audio(offset + i) : fftBuf(i)\im = 0.0
      Next
      DSP::ApplyFilterWindow(fftBuf(), #SYN_FFT_SIZE, DSP::#FiltWinType_Hanning)
      DSP::FFT_Radix2_cmplx(fftBuf(), #SYN_FFT_SIZE)
      DSPlot::DrawSpectrum(@gSynCtxSpec, fftBuf(), #SYN_FFT_SIZE, #SYN_SR, @gSynTheme, noMarkers(), "Output FFT Spectrum (dBFS)", DSPlot::#SCALE_LOGARITHMIC, -85.0, 0.0)
    EndIf

    ; 3. Active 4D-IQC Single-Cycle Wavetable Shape
    Protected Dim tbl.d(Synth::#WAVETABLE_SIZE - 1)
    Protected k.i
    For k = 0 To Synth::#WAVETABLE_SIZE - 1 : tbl(k) = gSynEngine\Wavetable[k] : Next
    DSPlot::DrawWaveform(@gSynCtxTable, tbl(), Synth::#WAVETABLE_SIZE, @gSynTheme, "4D-IQC Single-Cycle Wavetable")
  EndProcedure

  Procedure _TriggerAndPlayChord(Note1.i, Note2.i, Note3.i, Note4.i)
    Protected totalSamples.i = Int(#SYN_SR * 1.1) ; 1.1 seconds chord + release
    Protected noteOffSample.i = Int(#SYN_SR * 0.65)
    Protected blockSize.i = 256, pos.i = 0, stepLen.i, k.i
    Protected Dim mixBuf.d(totalSamples - 1)
    Protected Dim blkBuf.d(blockSize - 1)

    Synth::AllNotesOff(@gSynEngine)
    Synth::NoteOn(@gSynEngine, Note1, 0.85)
    Synth::NoteOn(@gSynEngine, Note2, 0.80)
    Synth::NoteOn(@gSynEngine, Note3, 0.80)
    If Note4 > 0 : Synth::NoteOn(@gSynEngine, Note4, 0.75) : EndIf

    Protected released.i = #False
    While pos < totalSamples
      stepLen = blockSize
      If pos + stepLen > totalSamples : stepLen = totalSamples - pos : EndIf
      If released = #False And pos >= noteOffSample
        Synth::NoteOff(@gSynEngine, Note1) : Synth::NoteOff(@gSynEngine, Note2)
        Synth::NoteOff(@gSynEngine, Note3) : If Note4 > 0 : Synth::NoteOff(@gSynEngine, Note4) : EndIf
        released = #True
      EndIf
      Synth::ProcessBlock(@gSynEngine, blkBuf(), stepLen)
      For k = 0 To stepLen - 1 : mixBuf(pos + k) = blkBuf(k) : Next
      pos + stepLen
    Wend

    _RenderSynthVisuals(mixBuf(), totalSamples)

    ; Play via 16-bit TPDF Dithered CatchSound
    Protected dataBytes.i = totalSamples * 2
    Protected *mem = AllocateMemory(44 + dataBytes)
    If *mem
      If gSynSoundId <> -1 And IsSound(gSynSoundId) : StopSound(gSynSoundId) : FreeSound(gSynSoundId) : EndIf
      Protected Dim pcm16.w(totalSamples - 1)
      DSP::Dither_To16Bit(mixBuf(), totalSamples, pcm16())
      PokeS(*mem, "RIFF", 4, #PB_Ascii) : PokeL(*mem + 4, 36 + dataBytes) : PokeS(*mem + 8, "WAVE", 4, #PB_Ascii)
      PokeS(*mem + 12, "fmt ", 4, #PB_Ascii) : PokeL(*mem + 16, 16) : PokeW(*mem + 20, 1) : PokeW(*mem + 22, 1)
      PokeL(*mem + 24, Int(#SYN_SR)) : PokeL(*mem + 28, Int(#SYN_SR) * 2) : PokeW(*mem + 32, 2) : PokeW(*mem + 34, 16)
      PokeS(*mem + 36, "data", 4, #PB_Ascii) : PokeL(*mem + 40, dataBytes)
      CopyMemory(@pcm16(0), *mem + 44, dataBytes)
      gSynSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
      FreeMemory(*mem)
      If gSynSoundId <> -1 : PlaySound(gSynSoundId) : EndIf
    EndIf
  EndProcedure

  If InitSound() And OpenWindow(0, 100, 100, 960, 560, "PbFw::Synth - Polyphonic & 4D-IQC Wavetable Synthesizer", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ComboBoxGadget(#GAD_SYN_COMBO_WAVE, 15, 12, 175, 24)
    AddGadgetItem(#GAD_SYN_COMBO_WAVE, 0, "Osc: Sine")
    AddGadgetItem(#GAD_SYN_COMBO_WAVE, 1, "Osc: Triangle")
    AddGadgetItem(#GAD_SYN_COMBO_WAVE, 2, "Osc: PolyBLEP Saw")
    AddGadgetItem(#GAD_SYN_COMBO_WAVE, 3, "Osc: PolyBLEP Square")
    AddGadgetItem(#GAD_SYN_COMBO_WAVE, 4, "Osc: White Noise")
    AddGadgetItem(#GAD_SYN_COMBO_WAVE, 5, "Osc: 4D-IQC Neural Morph")
    SetGadgetState(#GAD_SYN_COMBO_WAVE, 5)

    TextGadget(#GAD_SYN_TEXT_CUTOFF, 205, 16, 115, 20, "Cutoff: 2600 Hz")
    TrackBarGadget(#GAD_SYN_TRACK_CUTOFF, 320, 13, 150, 24, 150, 8000)
    SetGadgetState(#GAD_SYN_TRACK_CUTOFF, 2600)

    TextGadget(#PB_Any, 485, 16, 55, 20, "Morph X:")
    TrackBarGadget(#GAD_SYN_TRACK_MORPH_X, 540, 13, 110, 24, 0, 200)
    SetGadgetState(#GAD_SYN_TRACK_MORPH_X, 100)

    TextGadget(#PB_Any, 660, 16, 55, 20, "Morph Y:")
    TrackBarGadget(#GAD_SYN_TRACK_MORPH_Y, 715, 13, 110, 24, 0, 200)
    SetGadgetState(#GAD_SYN_TRACK_MORPH_Y, 100)

    ButtonGadget(#GAD_SYN_BTN_CHORD_C,  15, 48, 220, 28, "Play C-Major 7 (C4-E4-G4-B4)")
    ButtonGadget(#GAD_SYN_BTN_CHORD_AM, 250, 48, 220, 28, "Play A-Minor 7 (A3-C4-E4-G4)")
    ButtonGadget(#GAD_SYN_BTN_CHORD_F,  485, 48, 220, 28, "Play F-Major 9 (F3-A3-C4-G4)")
    ButtonGadget(#GAD_SYN_BTN_CHORD_G,  725, 48, 220, 28, "Play G-Sus4 (G3-C4-D4-G4)")

    CanvasGadget(#GAD_SYN_CANVAS_TABLE, 15,  90, 290, 210)
    CanvasGadget(#GAD_SYN_CANVAS_SPEC,  320, 90, 625, 210)
    CanvasGadget(#GAD_SYN_CANVAS_WAVE,  15, 315, 930, 230)

    DSPlot::InitTheme(@gSynTheme, DSPlot::#THEME_STUDIO_DARK)
    DSPlot::InitContext(@gSynCtxTable, #GAD_SYN_CANVAS_TABLE, #True, #False)
    DSPlot::InitContext(@gSynCtxSpec,  #GAD_SYN_CANVAS_SPEC,  #True, #True)
    DSPlot::InitContext(@gSynCtxWave,  #GAD_SYN_CANVAS_WAVE,  #True, #True)

    Synth::Init(@gSynEngine, #SYN_SR)
    gSynEngine\Patch\Waveform = Synth::#WAVE_IQC_MORPH
    Synth::TrainIQCWavetable(@gSynEngine, 48, 60)
    _TriggerAndPlayChord(60, 64, 67, 71)

    Define ev.i, gad.i, evType.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        gad = EventGadget() : evType = EventType()
        Select gad
          Case #GAD_SYN_COMBO_WAVE
            gSynEngine\Patch\Waveform = GetGadgetState(#GAD_SYN_COMBO_WAVE)
            _TriggerAndPlayChord(60, 64, 67, 71)
          Case #GAD_SYN_TRACK_CUTOFF
            gSynEngine\Patch\CutoffHz = GetGadgetState(#GAD_SYN_TRACK_CUTOFF)
            SetGadgetText(#GAD_SYN_TEXT_CUTOFF, "Cutoff: " + StrD(gSynEngine\Patch\CutoffHz, 0) + " Hz")
            If evType = #PB_EventType_LeftButtonUp : _TriggerAndPlayChord(60, 64, 67, 71) : EndIf
          Case #GAD_SYN_TRACK_MORPH_X, #GAD_SYN_TRACK_MORPH_Y
            gSynEngine\Patch\MorphX = (GetGadgetState(#GAD_SYN_TRACK_MORPH_X) - 100) / 100.0
            gSynEngine\Patch\MorphY = (GetGadgetState(#GAD_SYN_TRACK_MORPH_Y) - 100) / 100.0
            Synth::UpdateIQCWavetable(@gSynEngine)
            If evType = #PB_EventType_LeftButtonUp : _TriggerAndPlayChord(60, 64, 67, 71) : EndIf
          Case #GAD_SYN_BTN_CHORD_C  : _TriggerAndPlayChord(60, 64, 67, 71)
          Case #GAD_SYN_BTN_CHORD_AM : _TriggerAndPlayChord(57, 60, 64, 67)
          Case #GAD_SYN_BTN_CHORD_F  : _TriggerAndPlayChord(53, 57, 60, 67)
          Case #GAD_SYN_BTN_CHORD_G  : _TriggerAndPlayChord(55, 60, 62, 67)
          Case #GAD_SYN_CANVAS_TABLE : DSPlot::HandleEvent(@gSynCtxTable, evType, @gSynTheme)
          Case #GAD_SYN_CANVAS_SPEC  : DSPlot::HandleEvent(@gSynCtxSpec,  evType, @gSynTheme)
          Case #GAD_SYN_CANVAS_WAVE  : DSPlot::HandleEvent(@gSynCtxWave,  evType, @gSynTheme)
        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow

    DSPlot::FreeContext(@gSynCtxTable) : DSPlot::FreeContext(@gSynCtxSpec) : DSPlot::FreeContext(@gSynCtxWave)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 773
; FirstLine = 737
; Folding = ---
; EnableXP
; DPIAware