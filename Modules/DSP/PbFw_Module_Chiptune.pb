; ===========================================================================
;  FILE : PbFw_Module_Chiptune.pb
;  NAME : Module Chiptune [Chiptune::]
;  DESC : 4-Track Retro Step-Sequencer & Chiptune Tracker Engine.
;         Combines Synth:: (PolyBLEP & 4D-IQC waveforms), SFX:: percussion,
;         and AudioFX:: (Delay/Reverb) to synthesize classic 8-bit/16-bit
;         game music from human-readable note pattern strings.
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
;  CHIPTUNE MODULE & TRACKER DEMO GUIDE — HOW IT WORKS
; ===========================================================================
;
;  WHAT IS THIS MODULE FOR?
;  PbFw_Module_Chiptune.pb is a lightweight 4-track retro step-sequencer
;  (inspired by classic Amiga ProTracker / SID / GameBoy sound engines).
;  It lets you compose royalty-free 8-bit/16-bit game music using simple,
;  human-readable text strings — zero external MP3, OGG, or WAV files needed.
;
;  HOW THE 4 TRACKS WORK TOGETHER:
;    - Track 0 (Lead Melody) : Crisp 25% pulse wave (or 4D-IQC Neural Morph)
;    - Track 1 (Harmony/Arp) : Band-limited PolyBLEP sawtooth accompaniment
;    - Track 2 (Sub-Bass)    : Deep triangle wave + sub-octave generator
;    - Track 3 (Percussion)  : Retro drum kit powered by PbFw::SFX
;    - Master Effects Bus    : Routed through AudioFX::Delay & AudioFX::Reverb
;
;  TRACKER PATTERN NOTATION SYNTAX (SetTrackPattern):
;    Tokens are separated by spaces; bar lines "|" are ignored for readability:
;      - Musical Notes : "C4", "D#4", "F5", "Bb3" (Note + optional #/b + Octave)
;      - Sustain (".") : Keeps the previous note ringing across the step
;      - Note-Off ("-"): Releases the current note into its ADSR decay tail
;      - Drum Tokens   : "K" = 8-Bit Kick, "S" = SFX::RetroSnare,
;                        "H" = Crisp Hi-Hat, "C" = SFX::Coin Accent
;
;  HOW TO USE THE BUILT-IN DEMO (PRESS F5):
;    1. "Play Classic 8-Bit Pulse Track" : Plays a 32-step arcade loop at
;       138 BPM using classic square/saw/triangle oscillators + SFX drums.
;    2. "Play with 4D-IQC Neural Lead"  : Trains a 32-neuron 4D-IQC Gabor
;       wavelet network to synthesize a morphing neural lead waveform on Track 0.
;    3. "Master Tape Delay (AudioFX)"    : Toggles the RBUF-backed stereo-style
;       tape echo on the master output bus.
;    4. Interactive Waveform Scope       : Use MouseWheel to zoom into individual
;       cycles, Left-Drag to pan, and Double-Click to reset the view.
; ===========================================================================

; ===========================================================================
;  SCIENTIFIC PITCH NOTATION & MIDI REFERENCE (Used by ParseNoteToken)
; ===========================================================================
;
;  FORMAT:  <Note>[# or b]<Octave>    (Examples: "C4", "F#5", "Bb3")
;
;  1. NOTE NAMES (12 Semitones per Octave):
;     C  ->  C# / Db  ->  D  ->  D# / Eb  ->  E  ->  F  ->
;     F# / Gb  ->  G  ->  G# / Ab  ->  A  ->  A# / Bb  ->  B (German: H)
;     * "#" = Sharp (+1 semitone)
;     * "b" = Flat  (-1 semitone)
;
;  2. OCTAVE NUMBERS (Pitch Register & Typical Chiptune Role):
;     - Octave 1..2 (e.g. C2 =  65.4 Hz) : Deep Sub-Bass (Track 2)
;     - Octave 3    (e.g. C3 = 130.8 Hz) : Bassline & Low Chords (Track 1/2)
;     - Octave 4    (e.g. C4 = 261.6 Hz) : Middle C / Harmony (A4 = 440.0 Hz)
;     - Octave 5    (e.g. E5 = 659.3 Hz) : Main Lead Melody (Track 0)
;     - Octave 6..7 (e.g. C6 = 1046.5 Hz): High Arpeggios & Bell Accents
;
;  3. MIDI NOTE FORMULA:
;     MIDI_Note = (Octave + 1) * 12 + SemitoneIndex   (C4 = 60, A4 = 69)
;     Freq_Hz   = 440.0 * 2 ^ ((MIDI_Note - 69) / 12)
; ===========================================================================

;- --------------------------------------------------------------------------
;- Include Files
;  --------------------------------------------------------------------------

;XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "PbFw_Module_DSP.pb"
XIncludeFile "PbFw_Module_Synth.pb"
XIncludeFile "PbFw_Module_SFX.pb"
XIncludeFile "PbFw_Module_AudioFX.pb"

DeclareModule Chiptune
  EnableExplicit

  ;- ------------------------------------------------------------------------
  ;- CONSTANTS & ENUMERATIONS
  ;- ------------------------------------------------------------------------

  #MAX_TRACKS     = 4
  #MAX_STEPS      = 64

  Enumeration ETrackRole
    #ROLE_SYNTH = 0   ; Melodic track driven by Synth::TSynthEngine (notes like "C4", "F#5", ".", "-")
    #ROLE_DRUMS       ; Percussion track driven by SFX:: triggers ("K"=Kick, "S"=Snare, "H"=Hat, "C"=Coin)
  EndEnumeration

  ;- ------------------------------------------------------------------------
  ;- STRUCTURES
  ;- ------------------------------------------------------------------------

  Structure TChiptuneTrack
    Role.i                        ; #ROLE_SYNTH or #ROLE_DRUMS
    Synth.Synth::TSynthEngine     ; Dedicated synthesizer voice/patch for melodic tracks
    Volume.d                      ; Track mix gain [0.0 .. 1.0]
    Mute.i                        ; #True to mute track
    Steps.i[#MAX_STEPS]           ; Parsed step tokens: >=0 MIDI note/drum ID, -1=Sustain("."), -2=Off("-")
    ActiveNote.i                  ; Currently sounding MIDI note (-1 if none)
  EndStructure

  Structure TChiptuneSong
    SampleRate.d
    BPM.d                         ; Tempo in Beats Per Minute (e.g., 135.0)
    StepsPerBeat.i                ; Step resolution (default 4 = 16th notes)
    NumSteps.i                    ; Active pattern length [1 .. #MAX_STEPS]
    LoopSong.i                    ; #True to wrap back to step 0 at end
    Tracks.TChiptuneTrack[#MAX_TRACKS]
    DelayFX.AudioFX::TDelayState  ; Master echo/delay unit
    ReverbFX.AudioFX::TReverbState; Master studio reverb unit
    EnableDelay.i                 ; #True to route master mix through DelayFX
    EnableReverb.i                ; #True to route master mix through ReverbFX
    CurrentStep.i                 ; Current playback step index
    SamplesUntilNextStep.i        ; Sample countdown to next sequencer tick
    DrumBuffer.d[22050]           ; Pre-rendered one-shot drum sample buffer (up to 0.5s)
    DrumLength.i                  ; Valid samples in DrumBuffer
    DrumCursor.i                  ; Playback cursor inside DrumBuffer
    IsInitialized.i
  EndStructure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC FUNCTIONS
  ;- ------------------------------------------------------------------------

  ; Parses a musical note string (e.g., "C4", "F#5", "Bb3") into a MIDI note number [0..127]
  ; Returns -1 for sustain ("."), -2 for note-off ("-")
  Declare.i ParseNoteToken(Token.s)

  ; Initializes a 4-track Chiptune song with classic Lead, Arp, Bass, and Drum patches
  Declare.i Init(*Song.TChiptuneSong, SampleRate.d = 44100.0, BPM.d = 135.0, NumSteps.i = 16)

  ; Loads a space-separated pattern string into a track (e.g., "C5 . E5 G5 | A5 . G5 -")
  ; Bar lines "|" are automatically ignored for readability
  Declare.i SetTrackPattern(*Song.TChiptuneSong, TrackIdx.i, Pattern.s)

  ; Resets playback cursor to step 0 and silences all tracks
  Declare   ResetPlayback(*Song.TChiptuneSong)

  ; Renders a block of mono audio samples into OutBuffer() (for real-time AudioIO or loops)
  Declare.i ProcessBlock(*Song.TChiptuneSong, Array OutBuffer.d(1), NumSamples.i)

  ; Convenience helper: Renders RepeatLoops of the entire pattern into OutBuffer()
  ; Returns total number of rendered samples
  Declare.i RenderSong(*Song.TChiptuneSong, Array OutBuffer.d(1), RepeatLoops.i = 2)
EndDeclareModule

; ===========================================================================
;  FILE : PbFw_Module_Chiptune.pb (PART 2 / 3)
;  DESC : Note Parser, 4-Track Chiptune Initialization & SFX Drum Triggers
; ===========================================================================

Module Chiptune
  EnableExplicit
  ;PbFw::ListModule(#PB_Compiler_Module)

  ;- ------------------------------------------------------------------------
  ;- PRIVATE HELPERS
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: _TriggerDrumToken
  ; DESC: Synthesizes a retro percussion one-shot into *Song\DrumBuffer based on
  ; DESC: drum token ID (1=Kick, 2=Snare via SFX::, 3=HiHat, 4=Coin accent).
  ; VAR(*Song.TChiptuneSong) : Pointer to active chiptune song state
  ; VAR(DrumId.i) : Drum code (1=K, 2=S, 3=H, 4=C)
  ; RET : None
  ; ============================================================================
  Procedure _TriggerDrumToken(*Song.TChiptuneSong, DrumId.i)
    Protected Dim tmpBuf.d(0)
    Protected fCoeffs.DSP::TBiquadCoeffs, fState.DSP::TBiquadState
    Protected i.i, len.i = 0, phase.d = 0.0, freq.d = 155.0

    Select DrumId
      Case 1 ; Punchy 8-bit Kick (rapid sine pitch drop 155 Hz -> 42 Hz)
        len = Int(*Song\SampleRate * 0.11)
        If len > 22050 : len = 22050 : EndIf
        For i = 0 To len - 1
          *Song\DrumBuffer[i] = Sin(2.0 * #PI * phase) * Pow(1.0 - (i / len), 2.2) * 0.95
          phase + (freq / *Song\SampleRate) : If phase >= 1.0 : phase - 1.0 : EndIf
          freq * 0.9988 : If freq < 42.0 : freq = 42.0 : EndIf
        Next

      Case 2 ; Arcade Snare via PbFw::SFX
        len = SFX::GenerateRetroSnare(tmpBuf(), *Song\SampleRate, @fCoeffs, @fState)
        If len > 22050 : len = 22050 : EndIf
        For i = 0 To len - 1 : *Song\DrumBuffer[i] = tmpBuf(i) * 0.85 : Next

      Case 3 ; Crisp 8-bit Noise Hi-Hat (45 ms decay)
        len = Int(*Song\SampleRate * 0.045)
        If len > 22050 : len = 22050 : EndIf
        For i = 0 To len - 1
          *Song\DrumBuffer[i] = ((Random(20000) / 10000.0) - 1.0) * Pow(1.0 - (i / len), 3.5) * 0.45
        Next

      Case 4 ; Classic Coin Accent via PbFw::SFX
        len = SFX::GenerateCoin(tmpBuf(), *Song\SampleRate)
        If len > 22050 : len = 22050 : EndIf
        For i = 0 To len - 1 : *Song\DrumBuffer[i] = tmpBuf(i) * 0.65 : Next
    EndSelect

    *Song\DrumLength = len
    *Song\DrumCursor = 0
  EndProcedure

  ; ============================================================================
  ; NAME: _AdvanceSequencerStep
  ; DESC: Triggers NoteOn / NoteOff / Drum hits across all 4 tracks for the
  ; DESC: current step and advances CurrentStep forward.
  ; VAR(*Song.TChiptuneSong) : Pointer to active chiptune song state
  ; RET : None
  ; ============================================================================
  Procedure _AdvanceSequencerStep(*Song.TChiptuneSong)
    Protected t.i, tok.i
    If *Song\CurrentStep >= *Song\NumSteps
      If *Song\LoopSong : *Song\CurrentStep = 0 : Else : ProcedureReturn : EndIf
    EndIf

    For t = 0 To #MAX_TRACKS - 1
      If *Song\Tracks[t]\Mute = #False
        tok = *Song\Tracks[t]\Steps[*Song\CurrentStep]
        If *Song\Tracks[t]\Role = #ROLE_SYNTH
          If tok >= 0
            If *Song\Tracks[t]\ActiveNote >= 0
              Synth::NoteOff(@*Song\Tracks[t]\Synth, *Song\Tracks[t]\ActiveNote)
            EndIf
            Synth::NoteOn(@*Song\Tracks[t]\Synth, tok, 0.85)
            *Song\Tracks[t]\ActiveNote = tok
          ElseIf tok = -2 And *Song\Tracks[t]\ActiveNote >= 0
            Synth::NoteOff(@*Song\Tracks[t]\Synth, *Song\Tracks[t]\ActiveNote)
            *Song\Tracks[t]\ActiveNote = -1
          EndIf
        ElseIf *Song\Tracks[t]\Role = #ROLE_DRUMS And tok > 0
          _TriggerDrumToken(*Song, tok)
        EndIf
      EndIf
    Next

    *Song\CurrentStep + 1
    If *Song\CurrentStep >= *Song\NumSteps And *Song\LoopSong
      *Song\CurrentStep = 0
    EndIf
  EndProcedure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC MODULE IMPLEMENTATION
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: ParseNoteToken
  ; DESC: Converts a tracker token ("C4", "F#5", "Bb3", "K", "S", ".", "-")
  ; DESC: into a numeric MIDI note or control code (-1=Sustain, -2=NoteOff).
  ; VAR(Token.s) : Single note or drum token string
  ; RET.i : MIDI note [0..127], drum code [1..4], -1 (sustain), or -2 (note-off)
  ; ============================================================================
  Procedure.i ParseNoteToken(Token.s)
    Protected t.s = UCase(Trim(Token))
    If t = "" Or t = "." Or t = "~" : ProcedureReturn -1 : EndIf
    If t = "-" Or t = "OFF" Or t = "===" : ProcedureReturn -2 : EndIf

    ; Drum tokens
    If t = "K" Or t = "BD" : ProcedureReturn 1 : EndIf
    If t = "S" Or t = "SD" : ProcedureReturn 2 : EndIf
    If t = "H" Or t = "HH" : ProcedureReturn 3 : EndIf
    If t = "C" Or t = "CN" : ProcedureReturn 4 : EndIf

    Protected baseSemi.i = -1, pos.i = 2, octStr.s, octave.i, midi.i
    Select Left(t, 1)
      Case "C" : baseSemi = 0
      Case "D" : baseSemi = 2
      Case "E" : baseSemi = 4
      Case "F" : baseSemi = 5
      Case "G" : baseSemi = 7
      Case "A" : baseSemi = 9
      Case "B", "H" : baseSemi = 11
      Default  : ProcedureReturn -1
    EndSelect

    If Mid(t, 2, 1) = "#" : baseSemi + 1 : pos = 3
    ElseIf Mid(t, 2, 1) = "B" : baseSemi - 1 : pos = 3 : EndIf

    octStr = Mid(t, pos)
    If octStr = "" : octave = 4 : Else : octave = Val(octStr) : EndIf
    midi = (octave + 1) * 12 + baseSemi
    If midi < 0 : midi = 0 : ElseIf midi > 127 : midi = 127 : EndIf
    ProcedureReturn midi
  EndProcedure

  ; ============================================================================
  ; NAME: Init
  ; DESC: Initializes a 4-track Chiptune song with classic Lead, Arpeggio,
  ; DESC: Sub-Bass, and Retro Drum tracks plus Delay/Reverb master effects.
  ; VAR(*Song.TChiptuneSong) : Pointer to chiptune song structure
  ; VAR(SampleRate.d) : Output sampling frequency in Hz (default 44100.0)
  ; VAR(BPM.d) : Song tempo in Beats Per Minute (default 135.0)
  ; VAR(NumSteps.i) : Pattern length in steps [1..#MAX_STEPS] (default 16)
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Init(*Song.TChiptuneSong, SampleRate.d = 44100.0, BPM.d = 135.0, NumSteps.i = 16)
    Protected t.i, s.i
    If *Song = 0 Or SampleRate <= 0.0 : ProcedureReturn #False : EndIf
    If NumSteps < 1 : NumSteps = 1 : ElseIf NumSteps > #MAX_STEPS : NumSteps = #MAX_STEPS : EndIf

    *Song\SampleRate   = SampleRate
    *Song\BPM          = BPM
    *Song\StepsPerBeat = 4
    *Song\NumSteps     = NumSteps
    *Song\LoopSong     = #True
    *Song\EnableDelay  = #True
    *Song\EnableReverb = #False

    For t = 0 To #MAX_TRACKS - 1
      Synth::Init(@*Song\Tracks[t]\Synth, SampleRate)
      *Song\Tracks[t]\Mute       = #False
      *Song\Tracks[t]\ActiveNote = -1
      For s = 0 To #MAX_STEPS - 1 : *Song\Tracks[t]\Steps[s] = -1 : Next
    Next

    ; Track 0: Crisp 25% Pulse Lead
    *Song\Tracks[0]\Role = #ROLE_SYNTH : *Song\Tracks[0]\Volume = 0.42
    *Song\Tracks[0]\Synth\Patch\Waveform = Synth::#WAVE_SQUARE : *Song\Tracks[0]\Synth\Patch\PulseWidth = 0.25
    *Song\Tracks[0]\Synth\Patch\CutoffHz = 5200.0 : *Song\Tracks[0]\Synth\Patch\DetuneCents = 8.0

    ; Track 1: Bright Sawtooth Arpeggio / Harmony
    *Song\Tracks[1]\Role = #ROLE_SYNTH : *Song\Tracks[1]\Volume = 0.30
    *Song\Tracks[1]\Synth\Patch\Waveform = Synth::#WAVE_SAW : *Song\Tracks[1]\Synth\Patch\CutoffHz = 3400.0

    ; Track 2: Deep Triangle Sub-Bass
    *Song\Tracks[2]\Role = #ROLE_SYNTH : *Song\Tracks[2]\Volume = 0.55
    *Song\Tracks[2]\Synth\Patch\Waveform = Synth::#WAVE_TRIANGLE : *Song\Tracks[2]\Synth\Patch\SubOctaveMix = 0.35
    *Song\Tracks[2]\Synth\Patch\CutoffHz = 1400.0

    ; Track 3: 8-Bit SFX Percussion
    *Song\Tracks[3]\Role = #ROLE_DRUMS : *Song\Tracks[3]\Volume = 0.65

    AudioFX::Delay_Init(@*Song\DelayFX, SampleRate, (60.0 / BPM) * 750.0, 0.38, 0.40, 0.25)
    AudioFX::Reverb_Init(@*Song\ReverbFX, SampleRate, 0.78, 0.45, 0.22)

    *Song\IsInitialized = #True
    ResetPlayback(*Song)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: SetTrackPattern
  ; DESC: Parses a readable tracker string (e.g., "C5 . E5 G5 | A5 . G5 -")
  ; DESC: into numeric step tokens for TrackIdx [0..#MAX_TRACKS-1].
  ; VAR(*Song.TChiptuneSong) : Pointer to initialized chiptune song
  ; VAR(TrackIdx.i) : Target track index [0..3]
  ; VAR(Pattern.s) : Space-separated note/drum tokens ("|" bars are ignored)
  ; RET.i : Number of parsed steps written into the track
  ; ============================================================================
  Procedure.i SetTrackPattern(*Song.TChiptuneSong, TrackIdx.i, Pattern.s)
    Protected clean.s, count.i, i.i, tok.s, stepIdx.i = 0
    If *Song = 0 Or *Song\IsInitialized = #False Or TrackIdx < 0 Or TrackIdx >= #MAX_TRACKS : ProcedureReturn 0 : EndIf

    clean = ReplaceString(Pattern, "|", " ")
    While FindString(clean, "  ") : clean = ReplaceString(clean, "  ", " ") : Wend
    clean = Trim(clean)
    If clean = "" : ProcedureReturn 0 : EndIf

    count = CountString(clean, " ") + 1
    For i = 1 To count
      If stepIdx >= #MAX_STEPS : Break : EndIf
      tok = StringField(clean, i, " ")
      If tok <> ""
        *Song\Tracks[TrackIdx]\Steps[stepIdx] = ParseNoteToken(tok)
        stepIdx + 1
      EndIf
    Next
    ProcedureReturn stepIdx
  EndProcedure

  ; ============================================================================
  ; NAME: ResetPlayback
  ; DESC: Resets the sequencer cursor to step 0 and silences all active tracks.
  ; VAR(*Song.TChiptuneSong) : Pointer to chiptune song state
  ; RET : None
  ; ============================================================================
  Procedure ResetPlayback(*Song.TChiptuneSong)
    Protected t.i
    If *Song = 0 : ProcedureReturn : EndIf
    *Song\CurrentStep          = 0
    *Song\SamplesUntilNextStep = 0
    *Song\DrumLength           = 0
    *Song\DrumCursor           = 0
    For t = 0 To #MAX_TRACKS - 1
      Synth::AllNotesOff(@*Song\Tracks[t]\Synth)
      *Song\Tracks[t]\ActiveNote = -1
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: ProcessBlock
  ; DESC: Advances the 4-track sequencer and mixes Synth::, SFX:: drums, and
  ; DESC: AudioFX:: Delay/Reverb into OutBuffer() for NumSamples.
  ; VAR(*Song.TChiptuneSong) : Pointer to initialized chiptune song
  ; VAR(OutBuffer.d(1)) : 1D mono output audio buffer (size >= NumSamples)
  ; VAR(NumSamples.i) : Number of audio samples to render
  ; RET.i : #True if processed, #False otherwise
  ; ============================================================================
  Procedure.i ProcessBlock(*Song.TChiptuneSong, Array OutBuffer.d(1), NumSamples.i)
    Protected pos.i = 0, stepSamples.i, chunk.i, t.i, i.i
    Protected Dim trkBuf.d(NumSamples - 1)
    Protected Dim subBuf.d(NumSamples - 1)
    If *Song = 0 Or *Song\IsInitialized = #False Or NumSamples <= 0 : ProcedureReturn #False : EndIf

    stepSamples = Int((*Song\SampleRate * 60.0) / (*Song\BPM * *Song\StepsPerBeat))
    If stepSamples < 64 : stepSamples = 64 : EndIf

    For i = 0 To NumSamples - 1 : OutBuffer(i) = 0.0 : Next

    While pos < NumSamples
      If *Song\SamplesUntilNextStep <= 0
        _AdvanceSequencerStep(*Song)
        *Song\SamplesUntilNextStep = stepSamples
      EndIf

      chunk = NumSamples - pos
      If chunk > *Song\SamplesUntilNextStep : chunk = *Song\SamplesUntilNextStep : EndIf

      For t = 0 To #MAX_TRACKS - 1
        If *Song\Tracks[t]\Mute = #False
          If *Song\Tracks[t]\Role = #ROLE_SYNTH
            Synth::ProcessBlock(@*Song\Tracks[t]\Synth, subBuf(), chunk)
            For i = 0 To chunk - 1 : OutBuffer(pos + i) + subBuf(i) * *Song\Tracks[t]\Volume : Next
          ElseIf *Song\Tracks[t]\Role = #ROLE_DRUMS
            For i = 0 To chunk - 1
              If *Song\DrumCursor < *Song\DrumLength
                OutBuffer(pos + i) + *Song\DrumBuffer[*Song\DrumCursor] * *Song\Tracks[t]\Volume
                *Song\DrumCursor + 1
              EndIf
            Next
          EndIf
        EndIf
      Next

      pos + chunk
      *Song\SamplesUntilNextStep - chunk
    Wend

    If *Song\EnableDelay  : AudioFX::Delay_ProcessBlock(@*Song\DelayFX, OutBuffer(), NumSamples)   : EndIf
    If *Song\EnableReverb : AudioFX::Reverb_ProcessBlock(@*Song\ReverbFX, OutBuffer(), NumSamples) : EndIf

    ; Soft-clip master bus protection
    For i = 0 To NumSamples - 1
      If OutBuffer(i) > 0.98 : OutBuffer(i) = 0.98 : ElseIf OutBuffer(i) < -0.98 : OutBuffer(i) = -0.98 : EndIf
    Next
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: RenderSong
  ; DESC: Renders RepeatLoops complete cycles of the pattern into OutBuffer().
  ; VAR(*Song.TChiptuneSong) : Pointer to initialized chiptune song
  ; VAR(OutBuffer.d(1)) : 1D output audio array resized to total song samples
  ; VAR(RepeatLoops.i) : Number of pattern repetitions to render (default 2)
  ; RET.i : Total number of rendered audio samples
  ; ============================================================================
  Procedure.i RenderSong(*Song.TChiptuneSong, Array OutBuffer.d(1), RepeatLoops.i = 2)
    Protected stepSamples.i, totalSamples.i, pos.i = 0, chunk.i, k.i
    Protected Dim blk.d(511)
    If *Song = 0 Or *Song\IsInitialized = #False Or RepeatLoops < 1 : ProcedureReturn 0 : EndIf

    stepSamples  = Int((*Song\SampleRate * 60.0) / (*Song\BPM * *Song\StepsPerBeat))
    totalSamples = stepSamples * *Song\NumSteps * RepeatLoops
    Dim OutBuffer(totalSamples - 1)

    ResetPlayback(*Song)
    While pos < totalSamples
      chunk = 512 : If pos + chunk > totalSamples : chunk = totalSamples - pos : EndIf
      ProcessBlock(*Song, blk(), chunk)
      For k = 0 To chunk - 1 : OutBuffer(pos + k) = blk(k) : Next
      pos + chunk
    Wend
    ProcedureReturn totalSamples
  EndProcedure

EndModule

; ===========================================================================
;  SELF-TEST / DEMO FOR : PbFw_Module_Chiptune.pb (Live Pattern Editor)
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  XIncludeFile "PbFw_Module_DSPlot.pb"

  EnableExplicit

  Enumeration EChipDemoGadgets
    #GAD_CHIP_CANVAS = 1
    #GAD_CHIP_BTN_PLAY
    #GAD_CHIP_BTN_IQC_LEAD
    #GAD_CHIP_CHECK_DELAY
    #GAD_CHIP_STR_TRK0
    #GAD_CHIP_STR_TRK1
    #GAD_CHIP_STR_TRK2
    #GAD_CHIP_STR_TRK3
  EndEnumeration

  #CHIP_SR = 44100.0

  Global gChipSong.Chiptune::TChiptuneSong
  Global gChipTheme.DSPlot::TDSPlotTheme
  Global gChipCtx.DSPlot::TDSPlot
  Global gChipSoundId.i = -1

  Procedure _RenderAndPlayChiptune(UseIQCLead.i)
    ; Reload user-edited pattern strings from the 4 StringGadgets
    Chiptune::SetTrackPattern(@gChipSong, 0, GetGadgetText(#GAD_CHIP_STR_TRK0))
    Chiptune::SetTrackPattern(@gChipSong, 1, GetGadgetText(#GAD_CHIP_STR_TRK1))
    Chiptune::SetTrackPattern(@gChipSong, 2, GetGadgetText(#GAD_CHIP_STR_TRK2))
    Chiptune::SetTrackPattern(@gChipSong, 3, GetGadgetText(#GAD_CHIP_STR_TRK3))

    gChipSong\EnableDelay = GetGadgetState(#GAD_CHIP_CHECK_DELAY)
    If UseIQCLead
      gChipSong\Tracks\Synth\Patch\Waveform = Synth::#WAVE_IQC_MORPH
      gChipSong\Tracks\Synth\Patch\MorphX   = 0.65
      gChipSong\Tracks\Synth\Patch\MorphY   = 0.45
      Synth::TrainIQCWavetable(@gChipSong\Tracks\Synth, 32, 40)
    Else
      gChipSong\Tracks\Synth\Patch\Waveform = Synth::#WAVE_SQUARE
    EndIf

    Protected Dim songBuf.d(0)
    Protected total.i = Chiptune::RenderSong(@gChipSong, songBuf(), 2)
    If total > 0
      DSPlot::DrawWaveform(@gChipCtx, songBuf(), #CHIP_SR, @gChipTheme, "4-Track Chiptune Loop (138 BPM | Wheel=Zoom, DblClick=Reset)")

      Protected dataBytes.i = total * 2, *mem = AllocateMemory(44 + dataBytes)
      If *mem
        If gChipSoundId <> -1 And IsSound(gChipSoundId) : StopSound(gChipSoundId) : FreeSound(gChipSoundId) : EndIf
        Protected Dim pcm16.w(total - 1)
        DSP::Dither_To16Bit(songBuf(), total, pcm16())
        PokeS(*mem, "RIFF", 4, #PB_Ascii) : PokeL(*mem + 4, 36 + dataBytes) : PokeS(*mem + 8, "WAVE", 4, #PB_Ascii)
        PokeS(*mem + 12, "fmt ", 4, #PB_Ascii) : PokeL(*mem + 16, 16) : PokeW(*mem + 20, 1) : PokeW(*mem + 22, 1)
        PokeL(*mem + 24, Int(#CHIP_SR)) : PokeL(*mem + 28, Int(#CHIP_SR) * 2) : PokeW(*mem + 32, 2) : PokeW(*mem + 34, 16)
        PokeS(*mem + 36, "data", 4, #PB_Ascii) : PokeL(*mem + 40, dataBytes)
        CopyMemory(@pcm16(0), *mem + 44, dataBytes)
        gChipSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
        FreeMemory(*mem)
        If gChipSoundId <> -1 : PlaySound(gChipSoundId) : EndIf
      EndIf
    EndIf
  EndProcedure

  If InitSound() And OpenWindow(0, 100, 100, 900, 480, "PbFw::Chiptune - 4-Track Live Pattern Tracker", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ButtonGadget(#GAD_CHIP_BTN_PLAY,     15, 12, 210, 28, "Play Classic 8-Bit Pulse Track")
    ButtonGadget(#GAD_CHIP_BTN_IQC_LEAD, 235, 12, 225, 28, "Play with 4D-IQC Neural Lead")
    CheckBoxGadget(#GAD_CHIP_CHECK_DELAY, 480, 16, 200, 20, "Master Tape Delay (AudioFX)")
    SetGadgetState(#GAD_CHIP_CHECK_DELAY, 1)

    TextGadget(#PB_Any, 15,  52, 105, 20, "Track 0 (Lead):")
    StringGadget(#GAD_CHIP_STR_TRK0, 125,  49, 760, 22, "E5 . G5 . | A5 . G5 E5 | D5 . F5 A5 | G5 . E5 - | C5 . E5 G5 | A5 . B5 C6 | B5 . G5 E5 | A5 . . -")

    TextGadget(#PB_Any, 15,  80, 105, 20, "Track 1 (Arp):")
    StringGadget(#GAD_CHIP_STR_TRK1, 125,  77, 760, 22, "C4 E4 G4 E4 | A3 C4 E4 C4 | D4 F4 A4 F4 | G3 B3 D4 B3 | C4 E4 G4 E4 | F3 A3 C4 A3 | G3 B3 D4 B3 | A3 C4 E4 -")

    TextGadget(#PB_Any, 15, 108, 105, 20, "Track 2 (Bass):")
    StringGadget(#GAD_CHIP_STR_TRK2, 125, 105, 760, 22, "C3 . C3 . | A2 . A2 . | D3 . D3 . | G2 . G2 . | C3 . C3 . | F2 . F2 . | G2 . G2 . | A2 . E2 C")

    TextGadget(#PB_Any, 15, 136, 105, 20, "Track 3 (Drums):")
    StringGadget(#GAD_CHIP_STR_TRK3, 125, 133, 760, 22, "K . H . | S . H . | K . K H | S . H . | K . H . | S . H . | K . S H | S K S C")

    CanvasGadget(#GAD_CHIP_CANVAS, 15, 168, 870, 295)

    DSPlot::InitTheme(@gChipTheme, DSPlot::#THEME_SCOPE_GREEN)
    DSPlot::InitContext(@gChipCtx, #GAD_CHIP_CANVAS, #True, #True)

    Chiptune::Init(@gChipSong, #CHIP_SR, 138.0, 32)
    _RenderAndPlayChiptune(#False)

    Define ev.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        Select EventGadget()
          Case #GAD_CHIP_BTN_PLAY     : _RenderAndPlayChiptune(#False)
          Case #GAD_CHIP_BTN_IQC_LEAD : _RenderAndPlayChiptune(#True)
          Case #GAD_CHIP_CANVAS       : DSPlot::HandleEvent(@gChipCtx, EventType(), @gChipTheme)
        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow
    DSPlot::FreeContext(@gChipCtx)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 83
; FirstLine = 80
; Folding = ---
; Optimizer
; EnableXP
; DPIAware
; CPU = 5