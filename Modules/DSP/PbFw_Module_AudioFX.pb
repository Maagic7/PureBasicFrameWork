; ===========================================================================
;  FILE : PbFw_Module_AudioFX.pb (PART 1 / 3)
;  NAME : Module AudioFX [AudioFX::]
;  DESC : Studio Audio Effects Processor (Delay/Echo, Schroeder Reverb,
;         LFO Chorus, and Retro Bitcrusher) in Double-precision.
;         Built directly on PbFw::RBUF (RingBuffer) and PbFw::DSP.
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
;  AUDIOFX MODULE GUIDE — CAPABILITIES & TYPICAL USE CASES
; ===========================================================================
;
;  WHAT IS THIS MODULE FOR?
;  PbFw_Module_AudioFX.pb is an in-place studio effects processor that adds
;  spatial depth, analog warmth, stereo-like width, and retro lo-fi character
;  to any mono Double-precision audio stream (Synth::, Voice::, SFX::, AudioIO::).
;  All delay lines are powered directly by PbFw::RBUF (RingBuffer).
;
;  AVAILABLE EFFECTS & USE CASES:
;
;  1. Tape / Digital Delay (Delay_Init / Delay_ProcessBlock)
;     - Creates rhythmic echoes with warm 1-pole low-pass damping in the
;       feedback path (simulating vintage analog tape machines).
;     - Use Cases:
;       * Adding rhythmic depth to Synth:: leads and arpeggios
;       * Sci-fi / robot voice echoes on Voice:: speech output
;       * Cavern / canyon soundscapes in games (e.g. SFX:: explosions)
;
;  2. Schroeder Studio Reverb (Reverb_Init / Reverb_ProcessBlock)
;     - Classic 4-parallel damped Comb + 2-series Allpass acoustic room
;       simulator that turns dry signals into natural hall or room reflections.
;     - Use Cases:
;       * Placing dry synthesizers or vocals into a realistic concert hall
;       * Indoor / dungeon / cathedral acoustics for retro and 3D games
;       * Smoothing harsh transients on percussive SFX:: blasts
;
;  3. LFO Modulated Chorus (Chorus_Init / Chorus_ProcessBlock)
;     - Uses a sine-LFO modulated fractional delay line to create subtle
;       pitch/time micro-variations, making a single voice sound like an
;       ensemble of multiple instruments.
;     - Use Cases:
;       * Thickening Synth:: pads, strings, and brass chords
;       * Creating lush, dreamy vocal textures on Voice:: synthesis
;
;  4. Retro Lo-Fi Bitcrusher (Bitcrush_ProcessBlock)
;     - Reduces effective bit resolution and applies sample-and-hold
;       downsampling for authentic vintage digital grit.
;     - Use Cases:
;       * Turning clean Voice:: speech into 8-bit radio / walkie-talkie comms
;       * Adding crunchy arcade edge to modern Synth:: waveforms
;
;  TIP FOR TAIL EFFECTS (DELAY & REVERB):
;  When rendering offline buffers (as shown in the self-test below), append
;  0.5 to 1.5 seconds of silence after the dry note ends so the echo and
;  reverb tails can decay naturally without being cut off.
; ===========================================================================

;- --------------------------------------------------------------------------
;- Include Files
;  --------------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "..\PbFw_Module_RingBuffer.pb"

DeclareModule AudioFX
  EnableExplicit

  ;- ------------------------------------------------------------------------
  ;- CONSTANTS & STRUCTURES
  ;- ------------------------------------------------------------------------

  #MAX_DELAY_SAMPLES  = 96000 ; Up to 2.0 seconds @ 48 kHz
  #MAX_CHORUS_SAMPLES = 4096  ; Up to ~85 ms @ 48 kHz
  #NUM_COMB_FILTERS   = 4
  #NUM_ALLPASS        = 2

  ; 1. Tape / Digital Delay with Damping Filter
  Structure TDelayState
    Mem.d[#MAX_DELAY_SAMPLES]
    RBuf.RBUF::TRingBuffer
    DelaySamples.i
    Feedback.d      ; Echo repeats [0.0 .. 0.90]
    Damping.d       ; High-frequency roll-off per echo [0.0 .. 0.95]
    MixWet.d        ; Wet/Dry blend [0.0 = dry .. 1.0 = wet]
    LpState.d       ; Internal 1-pole lowpass state for warm tape damping
    IsInitialized.i
  EndStructure

  ; 2. Schroeder Studio Reverb (4 Parallel Comb + 2 Series Allpass Filters)
  Structure TReverbState
    CombMem.d[#NUM_COMB_FILTERS * 4096]
    CombRBuf.RBUF::TRingBuffer[#NUM_COMB_FILTERS]
    CombLen.i[#NUM_COMB_FILTERS]
    CombLp.d[#NUM_COMB_FILTERS]
    ApMem.d[#NUM_ALLPASS * 1024]
    ApRBuf.RBUF::TRingBuffer[#NUM_ALLPASS]
    ApLen.i[#NUM_ALLPASS]
    RoomSize.d      ; Feedback decay [0.50 .. 0.94]
    Damping.d       ; High-frequency room absorption [0.10 .. 0.85]
    MixWet.d        ; Reverb wet mix [0.0 .. 1.0]
    IsInitialized.i
  EndStructure

  ; 3. LFO Modulated Chorus / Ensemble
  Structure TChorusState
    Mem.d[#MAX_CHORUS_SAMPLES]
    RBuf.RBUF::TRingBuffer
    SampleRate.d
    RateHz.d        ; LFO modulation speed in Hz (e.g., 0.8 .. 2.5 Hz)
    DepthMs.d       ; Modulation sweep depth in milliseconds (e.g., 3.5 ms)
    BaseDelayMs.d   ; Center delay in milliseconds (e.g., 16.0 ms)
    MixWet.d        ; Wet mix [0.0 .. 1.0]
    LfoPhase.d      ; Normalized LFO phase [0.0 .. 1.0)
    IsInitialized.i
  EndStructure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC FUNCTIONS
  ;- ------------------------------------------------------------------------

  ; Initializes or configures a Tape/Digital Delay effect using RBUF
  Declare.i Delay_Init(*State.TDelayState, SampleRate.d, DelayMs.d = 320.0, Feedback.d = 0.45, Damping.d = 0.35, MixWet.d = 0.35)

  ; Processes a mono audio buffer in-place through the Delay effect
  Declare.i Delay_ProcessBlock(*State.TDelayState, Array Buffer.d(1), NumSamples.i)

  ; Initializes a 4-Comb / 2-Allpass Schroeder Reverb tailored to SampleRate
  Declare.i Reverb_Init(*State.TReverbState, SampleRate.d, RoomSize.d = 0.82, Damping.d = 0.40, MixWet.d = 0.30)

  ; Processes a mono audio buffer in-place through the Schroeder Reverb
  Declare.i Reverb_ProcessBlock(*State.TReverbState, Array Buffer.d(1), NumSamples.i)

  ; Initializes an LFO-modulated Chorus effect
  Declare.i Chorus_Init(*State.TChorusState, SampleRate.d, RateHz.d = 1.2, DepthMs.d = 3.5, MixWet.d = 0.45)

  ; Processes a mono audio buffer in-place through the Chorus effect
  Declare.i Chorus_ProcessBlock(*State.TChorusState, Array Buffer.d(1), NumSamples.i)

  ; Applies retro bit-depth quantization and sample-rate hold reduction in-place
  Declare.i Bitcrush_ProcessBlock(Array Buffer.d(1), NumSamples.i, BitDepth.d = 6.0, DownsampleFactor.i = 4, MixWet.d = 1.0)
EndDeclareModule

; ===========================================================================
;  FILE : PbFw_Module_AudioFX.pb (PART 2 / 3)
;  DESC : Tape/Digital Delay & Schroeder Reverb using PbFw::RBUF
; ===========================================================================

Module AudioFX
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)

  ; ============================================================================
  ; NAME: Delay_Init
  ; DESC: Initializes a Tape/Digital Delay instance on top of an RBUF ringbuffer.
  ; VAR(*State.TDelayState) : Pointer to delay effect state structure
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz
  ; VAR(DelayMs.d) : Echo delay time in milliseconds (default 320.0 ms)
  ; VAR(Feedback.d) : Echo feedback amount [0.0 .. 0.90]
  ; VAR(Damping.d) : High-frequency damping per repeat [0.0 .. 0.95]
  ; VAR(MixWet.d) : Wet/Dry mix [0.0 .. 1.0]
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Delay_Init(*State.TDelayState, SampleRate.d, DelayMs.d = 320.0, Feedback.d = 0.45, Damping.d = 0.35, MixWet.d = 0.35)
    Protected dSamples.i
    If *State = 0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf

    dSamples = Int((DelayMs / 1000.0) * SampleRate)
    If dSamples < 1 : dSamples = 1 : EndIf
    If dSamples >= #MAX_DELAY_SAMPLES : dSamples = #MAX_DELAY_SAMPLES - 1 : EndIf

    If *State\IsInitialized = #False
      FillMemory(@*State\Mem[0], #MAX_DELAY_SAMPLES * SizeOf(Double), 0)
      RBUF::Init(@*State\RBuf, @*State\Mem[0], #MAX_DELAY_SAMPLES, #PB_Double)
      *State\LpState = 0.0
    EndIf

    *State\DelaySamples  = dSamples
    *State\Feedback      = Feedback
    *State\Damping       = Damping
    *State\MixWet        = MixWet
    *State\IsInitialized = #True
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: Delay_ProcessBlock
  ; DESC: Processes a mono audio buffer in-place through the Tape/Digital Delay.
  ; VAR(*State.TDelayState) : Pointer to initialized delay state
  ; VAR(Buffer.d(1)) : 1D mono audio buffer modified in-place
  ; VAR(NumSamples.i) : Number of samples to process
  ; RET.i : #True if processed, #False otherwise
  ; ============================================================================
  Procedure.i Delay_ProcessBlock(*State.TDelayState, Array Buffer.d(1), NumSamples.i)
    Protected i.i, rdIdx.i, dry.d, delayed.d, fb.d, damp.d, wet.d
    If *State = 0 Or *State\IsInitialized = #False Or NumSamples <= 0 : ProcedureReturn #False : EndIf

    fb   = *State\Feedback : If fb < 0.0 : fb = 0.0 : ElseIf fb > 0.92 : fb = 0.92 : EndIf
    damp = *State\Damping  : If damp < 0.0 : damp = 0.0 : ElseIf damp > 0.95 : damp = 0.95 : EndIf
    wet  = *State\MixWet

    For i = 0 To NumSamples - 1
      dry     = Buffer(i)
      rdIdx   = RBUF::GetPrevIndex(@*State\RBuf, *State\DelaySamples)
      delayed = *State\RBuf\pBuf\d[rdIdx]

      ; Warm 1-pole lowpass damping inside feedback loop (Tape Echo character)
      *State\LpState = delayed * (1.0 - damp) + *State\LpState * damp

      RBUF::AddDouble(@*State\RBuf, dry + *State\LpState * fb)
      Buffer(i) = dry * (1.0 - wet * 0.5) + delayed * wet
    Next

    ProcedureReturn #True
  EndProcedure

  ;- ------------------------------------------------------------------------
  ;- SCHROEDER REVERB IMPLEMENTATION
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: Reverb_Init
  ; DESC: Initializes a 4-Comb / 2-Allpass Schroeder Studio Reverb using RBUF.
  ; VAR(*State.TReverbState) : Pointer to reverb effect state structure
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz
  ; VAR(RoomSize.d) : Reverb tail feedback [0.50 .. 0.94]
  ; VAR(Damping.d) : High-frequency room wall absorption [0.10 .. 0.85]
  ; VAR(MixWet.d) : Wet reverb blend [0.0 .. 1.0]
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Reverb_Init(*State.TReverbState, SampleRate.d, RoomSize.d = 0.82, Damping.d = 0.40, MixWet.d = 0.30)
    Protected c.i, a.i, scale.d = SampleRate / 44100.0
    If *State = 0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf

    ; Classic Schroeder mutually prime delay lengths (scaled to SampleRate)
    *State\CombLen[0] = Int(1557 * scale) : *State\CombLen[1] = Int(1617 * scale)
    *State\CombLen[2] = Int(1491 * scale) : *State\CombLen[3] = Int(1422 * scale)
    *State\ApLen[0]   = Int(225 * scale)  : *State\ApLen[1]   = Int(556 * scale)

    If *State\IsInitialized = #False
      FillMemory(@*State\CombMem[0], #NUM_COMB_FILTERS * 4096 * SizeOf(Double), 0)
      FillMemory(@*State\ApMem[0], #NUM_ALLPASS * 1024 * SizeOf(Double), 0)
      For c = 0 To #NUM_COMB_FILTERS - 1
        If *State\CombLen[c] >= 4095 : *State\CombLen[c] = 4095 : EndIf
        RBUF::Init(@*State\CombRBuf[c], @*State\CombMem[c * 4096], *State\CombLen[c], #PB_Double)
        *State\CombLp[c] = 0.0
      Next
      For a = 0 To #NUM_ALLPASS - 1
        If *State\ApLen[a] >= 1023 : *State\ApLen[a] = 1023 : EndIf
        RBUF::Init(@*State\ApRBuf[a], @*State\ApMem[a * 1024], *State\ApLen[a], #PB_Double)
      Next
    EndIf

    *State\RoomSize      = RoomSize
    *State\Damping       = Damping
    *State\MixWet        = MixWet
    *State\IsInitialized = #True
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: Reverb_ProcessBlock
  ; DESC: Processes a mono audio buffer in-place through the Schroeder Reverb.
  ; VAR(*State.TReverbState) : Pointer to initialized reverb state
  ; VAR(Buffer.d(1)) : 1D mono audio buffer modified in-place
  ; VAR(NumSamples.i) : Number of samples to process
  ; RET.i : #True if processed, #False otherwise
  ; ============================================================================
  Procedure.i Reverb_ProcessBlock(*State.TReverbState, Array Buffer.d(1), NumSamples.i)
    Protected i.i, c.i, a.i, idx.i
    Protected dry.d, combSum.d, combOut.d, apIn.d, apBufOut.d, room.d, damp.d, wet.d
    If *State = 0 Or *State\IsInitialized = #False Or NumSamples <= 0 : ProcedureReturn #False : EndIf

    room = *State\RoomSize : If room < 0.1 : room = 0.1 : ElseIf room > 0.94 : room = 0.94 : EndIf
    damp = *State\Damping  : If damp < 0.0 : damp = 0.0 : ElseIf damp > 0.90 : damp = 0.90 : EndIf
    wet  = *State\MixWet

    For i = 0 To NumSamples - 1
      dry     = Buffer(i)
      combSum = 0.0

      ; 1. Four parallel damped Comb Filters
      For c = 0 To #NUM_COMB_FILTERS - 1
        idx     = RBUF::GetIndex(@*State\CombRBuf[c])
        combOut = *State\CombRBuf[c]\pBuf\d[idx]
        *State\CombLp[c] = combOut * (1.0 - damp) + *State\CombLp[c] * damp
        RBUF::AddDouble(@*State\CombRBuf[c], dry * 0.25 + *State\CombLp[c] * room)
        combSum + combOut
      Next

      ; 2. Two series Allpass Filters for smooth diffusion
      apIn = combSum
      For a = 0 To #NUM_ALLPASS - 1
        idx      = RBUF::GetIndex(@*State\ApRBuf[a])
        apBufOut = *State\ApRBuf[a]\pBuf\d[idx]
        RBUF::AddDouble(@*State\ApRBuf[a], apIn + apBufOut * 0.5)
        apIn = apBufOut - apIn * 0.5
      Next

      Buffer(i) = dry * (1.0 - wet * 0.5) + apIn * wet
    Next

    ProcedureReturn #True
  EndProcedure
  
  ;- ------------------------------------------------------------------------
  ;- LFO MODULATED CHORUS & RETRO BITCRUSHER
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: Chorus_Init
  ; DESC: Initializes an LFO-modulated Chorus effect backed by an RBUF ringbuffer.
  ; VAR(*State.TChorusState) : Pointer to chorus state structure
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz
  ; VAR(RateHz.d) : LFO sweep rate in Hz (default 1.2 Hz)
  ; VAR(DepthMs.d) : Modulation depth in milliseconds (default 3.5 ms)
  ; VAR(MixWet.d) : Wet chorus blend [0.0 .. 1.0]
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Chorus_Init(*State.TChorusState, SampleRate.d, RateHz.d = 1.2, DepthMs.d = 3.5, MixWet.d = 0.45)
    If *State = 0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf

    If *State\IsInitialized = #False
      FillMemory(@*State\Mem, #MAX_CHORUS_SAMPLES * SizeOf(Double), 0)
      RBUF::Init(@*State\RBuf, @*State\Mem, #MAX_CHORUS_SAMPLES, #PB_Double)
      *State\LfoPhase = 0.0
    EndIf

    *State\SampleRate    = SampleRate
    *State\RateHz        = RateHz
    *State\DepthMs       = DepthMs
    *State\BaseDelayMs   = 16.0
    *State\MixWet        = MixWet
    *State\IsInitialized = #True
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: Chorus_ProcessBlock
  ; DESC: Processes a mono audio buffer in-place using linear fractional delay
  ; DESC: interpolation modulated by a sine LFO.
  ; VAR(*State.TChorusState) : Pointer to initialized chorus state
  ; VAR(Buffer.d(1)) : 1D mono audio buffer modified in-place
  ; VAR(NumSamples.i) : Number of samples to process
  ; RET.i : #True if processed, #False otherwise
  ; ============================================================================
  Procedure.i Chorus_ProcessBlock(*State.TChorusState, Array Buffer.d(1), NumSamples.i)
    Protected i.i, idx0.i, idx1.i, dInt.i
    Protected dry.d, modDelayMs.d, dSamples.d, frac.d, delayed.d, lfoInc.d, wet.d
    If *State = 0 Or *State\IsInitialized = #False Or NumSamples <= 0 : ProcedureReturn #False : EndIf

    lfoInc = *State\RateHz / *State\SampleRate
    wet    = *State\MixWet

    For i = 0 To NumSamples - 1
      dry        = Buffer(i)
      modDelayMs = *State\BaseDelayMs + *State\DepthMs * Sin(2.0 * #PI * *State\LfoPhase)
      dSamples   = (modDelayMs / 1000.0) * *State\SampleRate
      If dSamples < 1.0 : dSamples = 1.0 : EndIf
      If dSamples >= #MAX_CHORUS_SAMPLES - 2 : dSamples = #MAX_CHORUS_SAMPLES - 2 : EndIf

      dInt    = Int(dSamples)
      frac    = dSamples - dInt
      idx0    = RBUF::GetPrevIndex(@*State\RBuf, dInt)
      idx1    = RBUF::GetPrevIndex(@*State\RBuf, dInt + 1)
      delayed = *State\RBuf\pBuf\d[idx0] * (1.0 - frac) + *State\RBuf\pBuf\d[idx1] * frac

      RBUF::AddDouble(@*State\RBuf, dry)
      Buffer(i) = dry * (1.0 - wet * 0.5) + delayed * wet

      *State\LfoPhase + lfoInc
      If *State\LfoPhase >= 1.0 : *State\LfoPhase - 1.0 : EndIf
    Next

    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: Bitcrush_ProcessBlock
  ; DESC: Applies retro 8-bit amplitude quantization and sample-and-hold
  ; DESC: downsampling in-place to any audio buffer.
  ; VAR(Buffer.d(1)) : 1D mono audio buffer modified in-place
  ; VAR(NumSamples.i) : Number of samples to process
  ; VAR(BitDepth.d) : Effective bit resolution (e.g., 4.0 to 12.0 bits)
  ; VAR(DownsampleFactor.i) : Sample-and-hold factor (1 = off, 4..12 = crunchy)
  ; VAR(MixWet.d) : Wet/Dry blend [0.0 .. 1.0]
  ; RET.i : #True if processed, #False otherwise
  ; ============================================================================
  Procedure.i Bitcrush_ProcessBlock(Array Buffer.d(1), NumSamples.i, BitDepth.d = 6.0, DownsampleFactor.i = 4, MixWet.d = 1.0)
    Protected i.i, holdCount.i = 0
    Protected dry.d, heldSample.d = 0.0, steps.d
    If NumSamples <= 0 : ProcedureReturn #False : EndIf
    If DownsampleFactor < 1 : DownsampleFactor = 1 : EndIf
    If BitDepth < 1.0 : BitDepth = 1.0 : ElseIf BitDepth > 24.0 : BitDepth = 24.0 : EndIf

    steps = Pow(2.0, BitDepth - 1.0)
    For i = 0 To NumSamples - 1
      dry = Buffer(i)
      If holdCount <= 0
        heldSample = Round(dry * steps, #PB_Round_Nearest) / steps
        holdCount  = DownsampleFactor
      EndIf
      holdCount - 1
      Buffer(i) = dry * (1.0 - MixWet) + heldSample * MixWet
    Next

    ProcedureReturn #True
  EndProcedure

EndModule

; ===========================================================================
;  SELF-TEST / DEMO FOR : PbFw_Module_AudioFX.pb
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  XIncludeFile "PbFw_Module_Synth.pb"
  XIncludeFile "PbFw_Module_DSPlot.pb"

  EnableExplicit

  Enumeration EFXDemoGadgets
    #GAD_FX_CANVAS = 1
    #GAD_FX_BTN_DRY
    #GAD_FX_BTN_CHORUS
    #GAD_FX_BTN_DELAY
    #GAD_FX_BTN_REVERB
    #GAD_FX_BTN_CRUSH
  EndEnumeration

  #FX_SR = 44100.0

  Global gFxTheme.DSPlot::TDSPlotTheme
  Global gFxCtx.DSPlot::TDSPlot
  Global gFxSoundId.i = -1

  Procedure _DemoPlayFX(Mode.i, Title.s)
    Protected totalSamples.i = Int(#FX_SR * 1.8) ; Extra tail for Delay & Reverb!
    Protected Dim audio.d(totalSamples - 1)
    Protected Dim blk.d(255)
    Protected syn.Synth::TSynthEngine
    Protected dly.AudioFX::TDelayState
    Protected rev.AudioFX::TReverbState
    Protected cho.AudioFX::TChorusState

    Synth::Init(@syn, #FX_SR)
    syn\Patch\Waveform = Synth::#WAVE_SAW : syn\Patch\CutoffHz = 2200.0 : syn\Patch\AmpEnv\ReleaseSec = 0.12
    Synth::NoteOn(@syn, 60, 0.8) : Synth::NoteOn(@syn, 64, 0.75) : Synth::NoteOn(@syn, 67, 0.75)

    Protected pos.i = 0, stepLen.i, k.i
    While pos < totalSamples
      stepLen = 256 : If pos + stepLen > totalSamples : stepLen = totalSamples - pos : EndIf
      If pos >= Int(#FX_SR * 0.25) : Synth::AllNotesOff(@syn) : EndIf
      Synth::ProcessBlock(@syn, blk(), stepLen)
      For k = 0 To stepLen - 1 : audio(pos + k) = blk(k) : Next
      pos + stepLen
    Wend

    Select Mode
      Case 1 : AudioFX::Chorus_Init(@cho, #FX_SR, 1.5, 4.0, 0.65) : AudioFX::Chorus_ProcessBlock(@cho, audio(), totalSamples)
      Case 2 : AudioFX::Delay_Init(@dly, #FX_SR, 280.0, 0.55, 0.35, 0.55) : AudioFX::Delay_ProcessBlock(@dly, audio(), totalSamples)
      Case 3 : AudioFX::Reverb_Init(@rev, #FX_SR, 0.86, 0.35, 0.55) : AudioFX::Reverb_ProcessBlock(@rev, audio(), totalSamples)
      Case 4 : AudioFX::Bitcrush_ProcessBlock(audio(), totalSamples, 4.5, 8, 1.0)
    EndSelect

    DSPlot::DrawWaveform(@gFxCtx, audio(), #FX_SR, @gFxTheme, Title + " (MouseWheel=Zoom, DblClick=Reset)")

    Protected dataBytes.i = totalSamples * 2, *mem = AllocateMemory(44 + dataBytes)
    If *mem
      If gFxSoundId <> -1 And IsSound(gFxSoundId) : StopSound(gFxSoundId) : FreeSound(gFxSoundId) : EndIf
      Protected Dim pcm16.w(totalSamples - 1)
      DSP::Dither_To16Bit(audio(), totalSamples, pcm16())
      PokeS(*mem, "RIFF", 4, #PB_Ascii) : PokeL(*mem + 4, 36 + dataBytes) : PokeS(*mem + 8, "WAVE", 4, #PB_Ascii)
      PokeS(*mem + 12, "fmt ", 4, #PB_Ascii) : PokeL(*mem + 16, 16) : PokeW(*mem + 20, 1) : PokeW(*mem + 22, 1)
      PokeL(*mem + 24, Int(#FX_SR)) : PokeL(*mem + 28, Int(#FX_SR) * 2) : PokeW(*mem + 32, 2) : PokeW(*mem + 34, 16)
      PokeS(*mem + 36, "data", 4, #PB_Ascii) : PokeL(*mem + 40, dataBytes)
      CopyMemory(@pcm16(0), *mem + 44, dataBytes)
      gFxSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
      FreeMemory(*mem)
      If gFxSoundId <> -1 : PlaySound(gFxSoundId) : EndIf
    EndIf
  EndProcedure

  If InitSound() And OpenWindow(0, 100, 100, 880, 360, "PbFw::AudioFX - Studio Effects Processor Demo", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ButtonGadget(#GAD_FX_BTN_DRY,    15, 12, 160, 28, "1. Dry Synth Chord")
    ButtonGadget(#GAD_FX_BTN_CHORUS, 185, 12, 165, 28, "2. + LFO Chorus")
    ButtonGadget(#GAD_FX_BTN_DELAY,  360, 12, 165, 28, "3. + Tape Echo Delay")
    ButtonGadget(#GAD_FX_BTN_REVERB, 535, 12, 165, 28, "4. + Schroeder Reverb")
    ButtonGadget(#GAD_FX_BTN_CRUSH,  710, 12, 155, 28, "5. + 8-Bit Bitcrusher")
    CanvasGadget(#GAD_FX_CANVAS,     15, 52, 850, 290)

    DSPlot::InitTheme(@gFxTheme, DSPlot::#THEME_STUDIO_DARK)
    DSPlot::InitContext(@gFxCtx, #GAD_FX_CANVAS, #True, #True)
    _DemoPlayFX(3, "Schroeder Studio Reverb Tail")

    Define ev.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        Select EventGadget()
          Case #GAD_FX_BTN_DRY    : _DemoPlayFX(0, "Dry C-Major Synth Chord (250 ms)")
          Case #GAD_FX_BTN_CHORUS : _DemoPlayFX(1, "LFO Modulated Ensemble Chorus")
          Case #GAD_FX_BTN_DELAY  : _DemoPlayFX(2, "Warm Tape Echo Delay (280 ms repeats)")
          Case #GAD_FX_BTN_REVERB : _DemoPlayFX(3, "Schroeder Studio Reverb (4 Comb + 2 Allpass)")
          Case #GAD_FX_BTN_CRUSH  : _DemoPlayFX(4, "Retro 4.5-Bit Lo-Fi Bitcrusher")
          Case #GAD_FX_CANVAS     : DSPlot::HandleEvent(@gFxCtx, EventType(), @gFxTheme)
        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow
    DSPlot::FreeContext(@gFxCtx)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 443
; FirstLine = 439
; Folding = --
; Optimizer
; EnableXP
; DPIAware
; CPU = 5