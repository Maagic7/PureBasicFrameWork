; ===========================================================================
;  FILE : PbFw_Module_Vocoder.pb
;  NAME : Module Vocoder [Vocoder::]
;  DESC : Real-Time 16-Band Channel Vocoder Engine.
;         Extracts spectral formant envelopes from a Modulator signal (live
;         microphone via AudioIO:: or audio buffer) and imposes them onto a
;         polyphonic Carrier synthesizer (Synth::) with sibilance pass-through.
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

;- --------------------------------------------------------------------------
;- Include Files
;  --------------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "PbFw_Module_DSP.pb"
XIncludeFile "PbFw_Module_Synth.pb"
XIncludeFile "PbFw_Module_AudioFX.pb"

DeclareModule Vocoder
  EnableExplicit

  ;- ------------------------------------------------------------------------
  ;- CONSTANTS & STRUCTURES
  ;- ------------------------------------------------------------------------

  #NUM_VOCODER_BANDS = 16

  Structure TVocoderBand
    CenterFreqHz.d
    ModCoeffs.DSP::TBiquadCoeffs
    ModState.DSP::TBiquadState
    CarCoeffs.DSP::TBiquadCoeffs
    CarState.DSP::TBiquadState
    Envelope.d       ; Tracked modulator band amplitude [0.0 .. 1.0+]
  EndStructure

  Structure TVocoderConfig
    BandQ.d          ; Bandpass filter sharpness Q (default 5.5)
    EnvAttackMs.d    ; Envelope follower attack time in ms (default 6.0 ms)
    EnvReleaseMs.d   ; Envelope follower release time in ms (default 28.0 ms)
    SibilanceMix.d   ; High-frequency consonant pass-through [0.0 .. 1.0] (default 0.25)
    OutputGain.d     ; Master vocoder makeup gain (default 3.5)
    EnableChorus.i   ; #True to widen vocoder output with AudioFX::Chorus
  EndStructure

  Structure TVocoderEngine
    SampleRate.d
    Cfg.TVocoderConfig
    Bands.TVocoderBand[#NUM_VOCODER_BANDS]
    SibCoeffs.DSP::TBiquadCoeffs ; Highpass filter for consonant clarity (>4.5 kHz)
    SibState.DSP::TBiquadState
    CarrierSynth.Synth::TSynthEngine
    ChorusFX.AudioFX::TChorusState
    IsInitialized.i
  EndStructure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC FUNCTIONS
  ;- ------------------------------------------------------------------------

  ; Populates TVocoderConfig with balanced, intelligible speech-vocoder defaults
  Declare   InitConfig(*Cfg.TVocoderConfig)

  ; Initializes the 16-band analysis/synthesis filterbanks and internal Carrier Synth
  Declare.i Init(*Engine.TVocoderEngine, SampleRate.d = 44100.0)

  ; Sets a polyphonic chord on the internal Carrier Synthesizer (up to 4 MIDI notes)
  Declare   SetCarrierChord(*Engine.TVocoderEngine, Note1.i, Note2.i, Note3.i, Note4.i = 0)

  ; Processes one audio block: extracts formants from Modulator() and shapes Carrier
  ; Writes the resulting vocoded audio into OutBuffer()
  Declare.i ProcessBlock(*Engine.TVocoderEngine, Array Modulator.d(1), Array OutBuffer.d(1), NumSamples.i)

  ; Reads the current 16 band envelope levels into OutLevels(0..15) for UI meters
  Declare.i GetBandEnvelopes(*Engine.TVocoderEngine, Array OutLevels.d(1))
EndDeclareModule

Module Vocoder
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)

  ;- ------------------------------------------------------------------------
  ;- PUBLIC MODULE IMPLEMENTATION
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: InitConfig
  ; DESC: Populates a TVocoderConfig structure with intelligible speech-vocoder
  ; DESC: filter sharpness, envelope ballistics, and sibilance bypass defaults.
  ; VAR(*Cfg.TVocoderConfig) : Pointer to configuration structure
  ; RET : None
  ; ============================================================================
  Procedure InitConfig(*Cfg.TVocoderConfig)
    If *Cfg = 0 : ProcedureReturn : EndIf
    *Cfg\BandQ        = 5.5
    *Cfg\EnvAttackMs  = 6.0
    *Cfg\EnvReleaseMs = 28.0
    *Cfg\SibilanceMix = 0.25
    *Cfg\OutputGain   = 4.2
    *Cfg\EnableChorus = #True
  EndProcedure

  ; ============================================================================
  ; NAME: Init
  ; DESC: Initializes the 16 logarithmically spaced BandPass filter pairs
  ; DESC: (130 Hz .. 6400 Hz), sibilance HighPass, Carrier Synth, and Chorus.
  ; VAR(*Engine.TVocoderEngine) : Pointer to vocoder engine state
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz (default 44100.0)
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Init(*Engine.TVocoderEngine, SampleRate.d = 44100.0)
    Protected b.i, minFreq.d = 130.0, maxFreq.d = 6400.0, freq.d
    If *Engine = 0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf

    *Engine\SampleRate = SampleRate
    InitConfig(@*Engine\Cfg)

    ; Logarithmically spaced center frequencies across the human speech spectrum
    For b = 0 To #NUM_VOCODER_BANDS - 1
      freq = minFreq * Pow(maxFreq / minFreq, b / (#NUM_VOCODER_BANDS - 1.0))
      If freq > SampleRate * 0.44 : freq = SampleRate * 0.44 : EndIf
      *Engine\Bands[b]\CenterFreqHz = freq
      *Engine\Bands[b]\Envelope     = 0.0

      DSP::IIR_SetupBandPass(@*Engine\Bands[b]\ModCoeffs, SampleRate, freq, *Engine\Cfg\BandQ)
      ClearStructure(@*Engine\Bands[b]\ModState, DSP::TBiquadState)

      DSP::IIR_SetupBandPass(@*Engine\Bands[b]\CarCoeffs, SampleRate, freq, *Engine\Cfg\BandQ)
      ClearStructure(@*Engine\Bands[b]\CarState, DSP::TBiquadState)
    Next

    ; High-pass filter (> 4.5 kHz) to pass unvoiced consonants ('s', 't', 'f')
    DSP::IIR_SetupHighPass(@*Engine\SibCoeffs, SampleRate, 4500.0, 0.707)
    ClearStructure(@*Engine\SibState, DSP::TBiquadState)

    ; Initialize internal Carrier Synthesizer with a rich, bright Sawtooth patch
    Synth::Init(@*Engine\CarrierSynth, SampleRate)
    *Engine\CarrierSynth\Patch\Waveform            = Synth::#WAVE_SAW
    *Engine\CarrierSynth\Patch\SubOctaveMix        = 0.45
    *Engine\CarrierSynth\Patch\DetuneCents         = 14.0
    *Engine\CarrierSynth\Patch\CutoffHz            = 7500.0
    *Engine\CarrierSynth\Patch\AmpEnv\AttackSec    = 0.01
    *Engine\CarrierSynth\Patch\AmpEnv\SustainLevel = 1.0

    AudioFX::Chorus_Init(@*Engine\ChorusFX, SampleRate, 1.1, 3.2, 0.45)

    SetCarrierChord(*Engine, 48, 55, 60, 63) ; Default C-Minor chord (C3-G3-C4-Eb4)
    *Engine\IsInitialized = #True
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: SetCarrierChord
  ; DESC: Triggers a new polyphonic chord (up to 4 MIDI notes) on the internal
  ; DESC: Carrier Synthesizer. Pass Note4 = 0 for a 3-note triad.
  ; VAR(*Engine.TVocoderEngine) : Pointer to initialized vocoder engine
  ; VAR(Note1.i) : First MIDI note [0..127]
  ; VAR(Note2.i) : Second MIDI note [0..127]
  ; VAR(Note3.i) : Third MIDI note [0..127]
  ; VAR(Note4.i) : Optional fourth MIDI note (0 = unused)
  ; RET : None
  ; ============================================================================
  Procedure SetCarrierChord(*Engine.TVocoderEngine, Note1.i, Note2.i, Note3.i, Note4.i = 0)
    If *Engine = 0 : ProcedureReturn : EndIf
    Synth::AllNotesOff(@*Engine\CarrierSynth)
    If Note1 > 0 : Synth::NoteOn(@*Engine\CarrierSynth, Note1, 0.85) : EndIf
    If Note2 > 0 : Synth::NoteOn(@*Engine\CarrierSynth, Note2, 0.80) : EndIf
    If Note3 > 0 : Synth::NoteOn(@*Engine\CarrierSynth, Note3, 0.80) : EndIf
    If Note4 > 0 : Synth::NoteOn(@*Engine\CarrierSynth, Note4, 0.75) : EndIf
  EndProcedure

  ; ============================================================================
  ; NAME: ProcessBlock
  ; DESC: Processes NumSamples of Modulator() speech against the internal Carrier
  ; DESC: Synthesizer across all 16 frequency bands and writes to OutBuffer().
  ; VAR(*Engine.TVocoderEngine) : Pointer to initialized vocoder engine
  ; VAR(Modulator.d(1)) : 1D input speech/microphone buffer (>= NumSamples)
  ; VAR(OutBuffer.d(1)) : 1D output vocoded audio buffer (>= NumSamples)
  ; VAR(NumSamples.i) : Number of samples to process
  ; RET.i : #True if processed, #False otherwise
  ; ============================================================================
  Procedure.i ProcessBlock(*Engine.TVocoderEngine, Array Modulator.d(1), Array OutBuffer.d(1), NumSamples.i)
    Protected b.i, i.i, env.d, rectVal.d, attCoeff.d, relCoeff.d, gain.d, sibMix.d
    Protected Dim carrierBuf.d(NumSamples - 1)
    Protected Dim modBand.d(NumSamples - 1)
    Protected Dim carBand.d(NumSamples - 1)
    Protected Dim sibBuf.d(NumSamples - 1)

    If *Engine = 0 Or *Engine\IsInitialized = #False Or NumSamples <= 0 : ProcedureReturn #False : EndIf

    ; Compute exponential envelope follower coefficients
    attCoeff = Exp(-1.0 / ((*Engine\Cfg\EnvAttackMs  * 0.001) * *Engine\SampleRate))
    relCoeff = Exp(-1.0 / ((*Engine\Cfg\EnvReleaseMs * 0.001) * *Engine\SampleRate))
    gain     = *Engine\Cfg\OutputGain
    sibMix   = *Engine\Cfg\SibilanceMix

    ; 1. Render raw polyphonic Carrier Synthesizer block
    Synth::ProcessBlock(@*Engine\CarrierSynth, carrierBuf(), NumSamples)
    For i = 0 To NumSamples - 1 : OutBuffer(i) = 0.0 : Next

    ; 2. Analyze Modulator & modulate Carrier across all 16 frequency bands
    For b = 0 To #NUM_VOCODER_BANDS - 1
      CopyMemory(@Modulator(0), @modBand(0), NumSamples * SizeOf(Double))
      CopyMemory(@carrierBuf(0), @carBand(0), NumSamples * SizeOf(Double))

      DSP::IIR_ProcessBlock(modBand(), NumSamples, @*Engine\Bands[b]\ModCoeffs, @*Engine\Bands[b]\ModState)
      DSP::IIR_ProcessBlock(carBand(), NumSamples, @*Engine\Bands[b]\CarCoeffs, @*Engine\Bands[b]\CarState)

      env = *Engine\Bands[b]\Envelope
      For i = 0 To NumSamples - 1
        rectVal = Abs(modBand(i))
        If rectVal > env
          env = attCoeff * env + (1.0 - attCoeff) * rectVal
        Else
          env = relCoeff * env + (1.0 - relCoeff) * rectVal
        EndIf
        OutBuffer(i) + carBand(i) * env * gain
      Next
      *Engine\Bands[b]\Envelope = env
    Next

    ; 3. Add high-frequency consonant sibilance pass-through for speech clarity
    If sibMix > 0.001
      CopyMemory(@Modulator(0), @sibBuf(0), NumSamples * SizeOf(Double))
      DSP::IIR_ProcessBlock(sibBuf(), NumSamples, @*Engine\SibCoeffs, @*Engine\SibState)
      For i = 0 To NumSamples - 1
        OutBuffer(i) + sibBuf(i) * sibMix
      Next
    EndIf

    ; 4. Optional AudioFX Chorus & soft-clip protection
    If *Engine\Cfg\EnableChorus
      AudioFX::Chorus_ProcessBlock(@*Engine\ChorusFX, OutBuffer(), NumSamples)
    EndIf

    For i = 0 To NumSamples - 1
      If OutBuffer(i) > 0.98 : OutBuffer(i) = 0.98 : ElseIf OutBuffer(i) < -0.98 : OutBuffer(i) = -0.98 : EndIf
    Next

    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: GetBandEnvelopes
  ; DESC: Copies the current 16 band envelope levels into OutLevels(0..15).
  ; VAR(*Engine.TVocoderEngine) : Pointer to initialized vocoder engine
  ; VAR(OutLevels.d(1)) : 1D output array resized to #NUM_VOCODER_BANDS
  ; RET.i : #True on success, #False otherwise
  ; ============================================================================
  Procedure.i GetBandEnvelopes(*Engine.TVocoderEngine, Array OutLevels.d(1))
    Protected b.i
    If *Engine = 0 Or *Engine\IsInitialized = #False : ProcedureReturn #False : EndIf
    Dim OutLevels(#NUM_VOCODER_BANDS - 1)
    For b = 0 To #NUM_VOCODER_BANDS - 1
      OutLevels(b) = *Engine\Bands[b]\Envelope
    Next
    ProcedureReturn #True
  EndProcedure

EndModule

; ===========================================================================
;  LIVE VOCODER MODULE & DEMO GUIDE — HOW IT WORKS
; ===========================================================================
;
;  WHAT IS THIS MODULE FOR?
;  PbFw_Module_LiveVocoder.pb is a real-time 16-band Channel Vocoder engine.
;  It analyzes the spectral formant resonances of a human voice (Modulator)
;  and imposes them onto a polyphonic synthesizer chord (Carrier), turning
;  any speech or microphone signal into a classic robotic choir or sci-fi voice.
;
;  SIGNAL FLOW & MODULE ARCHITECTURE:
;
;  1. 16-Band Analysis & Synthesis Filterbank (DSP::):
;     - Splits the speech spectrum (130 Hz .. 6.4 kHz) into 16 logarithmically
;       spaced Band-Pass filters (DSP::IIR_SetupBandPass / IIR_ProcessBlock).
;     - Fast Envelope Followers (6 ms Attack / 28 ms Release) track the energy
;       of each vocal band in real time as your mouth and tongue shape vowels.
;
;  2. Polyphonic Carrier Synthesizer (Synth::):
;     - Generates a rich, detuned sawtooth + sub-octave chord (e.g. C-Minor 7)
;       filtered through 16 matching Band-Pass filters and multiplied by the
;       tracked voice envelopes.
;
;  3. Sibilance Pass-Through & Studio Polish (DSP:: + AudioFX::):
;     - A 4.5 kHz High-Pass filter lets crisp unvoiced consonants ('s', 't', 'f')
;       pass directly into the mix so every word stays intelligible.
;     - AudioFX::Chorus widens the vocoded output into a lush stereo-like choir.
;
;  HOW TO USE THE BUILT-IN DEMO (PRESS F5):
;    - "Vocode 4D-IQC Neural Voice (No Mic)" : Uses the 4D-IQC neural voice
;      engine (Voice::) as a synthetic speaker—no microphone required!
;    - "Record Mic & Vocode (2.0 sec)"       : Captures 2 seconds of live audio
;      via AudioIO::RecordBlocking() and turns your own voice into a robot choir.
;    - "Carrier Chord" Dropdown              : Switch chords in real time to
;      re-harmonize the vocoder output.
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  XIncludeFile "PbFw_Module_Voice.pb"
  XIncludeFile "PbFw_Module_AudioIO.pb"
  XIncludeFile "PbFw_Module_DSPlot.pb"

  EnableExplicit

  Enumeration EVocoderDemoGadgets
    #GAD_VOC_CANVAS_BANDS = 1
    #GAD_VOC_CANVAS_WAVE
    #GAD_VOC_COMBO_CHORD
    #GAD_VOC_BTN_TEST_IQC
    #GAD_VOC_BTN_RECORD_MIC
    #GAD_VOC_STATUS
  EndEnumeration

  #VOC_SR = 16000.0

  Global gVocEngine.Vocoder::TVocoderEngine
  Global gVocVoice.Voice::TVoiceState
  Global gVocVoiceCfg.Voice::TVoiceConfig
  Global gVocTheme.DSPlot::TDSPlotTheme
  Global gVocCtxBands.DSPlot::TDSPlot
  Global gVocCtxWave.DSPlot::TDSPlot
  Global gVocSoundId.i = -1

  Procedure _ApplySelectedChord()
    Select GetGadgetState(#GAD_VOC_COMBO_CHORD)
      Case 0 : Vocoder::SetCarrierChord(@gVocEngine, 48, 55, 60, 63) ; C-Minor 7
      Case 1 : Vocoder::SetCarrierChord(@gVocEngine, 45, 52, 57, 60) ; A-Minor 7
      Case 2 : Vocoder::SetCarrierChord(@gVocEngine, 41, 48, 53, 57) ; F-Major 7
      Case 3 : Vocoder::SetCarrierChord(@gVocEngine, 43, 50, 55, 59) ; G-Major 7
    EndSelect
  EndProcedure

  Procedure _RunVocoderOnBuffer(Array Modulator.d(1), NumSamples.i, Label.s)
    If NumSamples <= 256 : ProcedureReturn : EndIf
    _ApplySelectedChord()

    Protected Dim outBuf.d(NumSamples - 1)
    Protected Dim modBlk.d(255), Dim outBlk.d(255)
    Protected Dim envCurve.d(0, Vocoder::#NUM_VOCODER_BANDS - 1)
    Protected Dim refDummy.d(0, Vocoder::#NUM_VOCODER_BANDS - 1)
    Protected pos.i = 0, stepLen.i, k.i

    While pos < NumSamples
      stepLen = 256 : If pos + stepLen > NumSamples : stepLen = NumSamples - pos : EndIf
      For k = 0 To stepLen - 1 : modBlk(k) = Modulator(pos + k) : Next
      Vocoder::ProcessBlock(@gVocEngine, modBlk(), outBlk(), stepLen)
      For k = 0 To stepLen - 1 : outBuf(pos + k) = outBlk(k) : Next
      pos + stepLen
    Wend

    ; Plot the 16 Vocoder Band Envelopes & Output Waveform
    For k = 0 To Vocoder::#NUM_VOCODER_BANDS - 1
      envCurve(0, k) = gVocEngine\Bands[k]\Envelope * 5.0
    Next
    DSPlot::DrawCurves(@gVocCtxBands, envCurve(), refDummy(), @gVocTheme, "16-Band Vocoder Spectral Envelopes (130 Hz .. 6.4 kHz)", 0.0, 1.0, #False)
    DSPlot::DrawWaveform(@gVocCtxWave, outBuf(), #VOC_SR, @gVocTheme, Label + " (Wheel=Zoom, DblClick=Reset)")

    ; Dither to 16-bit PCM & play
    Protected dataBytes.i = NumSamples * 2, *mem = AllocateMemory(44 + dataBytes)
    If *mem
      If gVocSoundId <> -1 And IsSound(gVocSoundId) : StopSound(gVocSoundId) : FreeSound(gVocSoundId) : EndIf
      Protected Dim pcm16.w(NumSamples - 1)
      DSP::Dither_To16Bit(outBuf(), NumSamples, pcm16())
      PokeS(*mem, "RIFF", 4, #PB_Ascii) : PokeL(*mem + 4, 36 + dataBytes) : PokeS(*mem + 8, "WAVE", 4, #PB_Ascii)
      PokeS(*mem + 12, "fmt ", 4, #PB_Ascii) : PokeL(*mem + 16, 16) : PokeW(*mem + 20, 1) : PokeW(*mem + 22, 1)
      PokeL(*mem + 24, Int(#VOC_SR)) : PokeL(*mem + 28, Int(#VOC_SR) * 2) : PokeW(*mem + 32, 2) : PokeW(*mem + 34, 16)
      PokeS(*mem + 36, "data", 4, #PB_Ascii) : PokeL(*mem + 40, dataBytes)
      CopyMemory(@pcm16(0), *mem + 44, dataBytes)
      gVocSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
      FreeMemory(*mem)
      If gVocSoundId <> -1 : PlaySound(gVocSoundId) : EndIf
    EndIf
  EndProcedure

  Procedure _TestWith4DIQCVoice()
    Protected Dim speechBuf.d(0)
    Protected count.i = Voice::SynthesizePhrase(@gVocVoice, @gVocVoiceCfg, "ma-ma, me-mi, mo-mu!", speechBuf())
    If count > 0
      _RunVocoderOnBuffer(speechBuf(), count, "16-Band Robot Vocoder (Modulator: 4D-IQC Neural Voice)")
      SetGadgetText(#GAD_VOC_STATUS, "Vocoded 4D-IQC Neural Voice (" + Str(count) + " samples) | Try changing Carrier Chord!")
    EndIf
  EndProcedure

  Procedure _TestWithLiveMicrophone()
    Protected recSamples.i = Int(#VOC_SR * 2.0) ; 2.0 seconds live capture
    Protected Dim micBuf.d(recSamples - 1)
    SetGadgetText(#GAD_VOC_STATUS, "Recording Microphone for 2.0 seconds... Speak clearly now!")
    While WindowEvent() : Wend

    If AudioIO::RecordBlocking(micBuf(), recSamples, Int(#VOC_SR))
      _RunVocoderOnBuffer(micBuf(), recSamples, "16-Band Robot Vocoder (Modulator: Live Microphone)")
      SetGadgetText(#GAD_VOC_STATUS, "Finished vocoding live microphone input!")
    Else
      SetGadgetText(#GAD_VOC_STATUS, "Microphone capture unavailable on this device — using 4D-IQC voice instead.")
      _TestWith4DIQCVoice()
    EndIf
  EndProcedure

  If InitSound() And OpenWindow(0, 100, 100, 900, 560, "PbFw::Vocoder - 16-Band Real-Time Channel Vocoder Studio", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ComboBoxGadget(#GAD_VOC_COMBO_CHORD, 15, 12, 220, 26)
    AddGadgetItem(#GAD_VOC_COMBO_CHORD, 0, "Carrier Chord: C-Minor 7 (Sci-Fi)")
    AddGadgetItem(#GAD_VOC_COMBO_CHORD, 1, "Carrier Chord: A-Minor 7 (Warm)")
    AddGadgetItem(#GAD_VOC_COMBO_CHORD, 2, "Carrier Chord: F-Major 7 (Heroic)")
    AddGadgetItem(#GAD_VOC_COMBO_CHORD, 3, "Carrier Chord: G-Major 7 (Bright)")
    SetGadgetState(#GAD_VOC_COMBO_CHORD, 0)

    ButtonGadget(#GAD_VOC_BTN_TEST_IQC,   250, 12, 260, 26, "Vocode 4D-IQC Neural Voice (No Mic)")
    ButtonGadget(#GAD_VOC_BTN_RECORD_MIC, 525, 12, 260, 26, "Record Mic & Vocode (2.0 sec)")

    CanvasGadget(#GAD_VOC_CANVAS_BANDS, 15,  50, 870, 210)
    CanvasGadget(#GAD_VOC_CANVAS_WAVE,  15, 275, 870, 245)
    TextGadget(#GAD_VOC_STATUS,         15, 532, 870, 20, "Initializing 16-Band Vocoder & 4D-IQC Voice...")

    DSPlot::InitTheme(@gVocTheme, DSPlot::#THEME_STUDIO_DARK)
    DSPlot::InitContext(@gVocCtxBands, #GAD_VOC_CANVAS_BANDS, #True, #False)
    DSPlot::InitContext(@gVocCtxWave,  #GAD_VOC_CANVAS_WAVE,  #True, #True)

    Vocoder::Init(@gVocEngine, #VOC_SR)
    Voice::InitConfig(@gVocVoiceCfg)
    Voice::Init(@gVocVoice, 48)
    Voice::Train(@gVocVoice, 60)

    _TestWith4DIQCVoice()

    Define ev.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        Select EventGadget()
          Case #GAD_VOC_COMBO_CHORD    : _TestWith4DIQCVoice()
          Case #GAD_VOC_BTN_TEST_IQC   : _TestWith4DIQCVoice()
          Case #GAD_VOC_BTN_RECORD_MIC : _TestWithLiveMicrophone()
          Case #GAD_VOC_CANVAS_BANDS   : DSPlot::HandleEvent(@gVocCtxBands, EventType(), @gVocTheme)
          Case #GAD_VOC_CANVAS_WAVE    : DSPlot::HandleEvent(@gVocCtxWave,  EventType(), @gVocTheme)
        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow

    DSPlot::FreeContext(@gVocCtxBands) : DSPlot::FreeContext(@gVocCtxWave)
    Voice::Release(@gVocVoice)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 1
; Folding = ---
; Optimizer
; EnableXP
; DPIAware
; CPU = 5