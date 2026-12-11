; ===========================================================================
;  FILE : Demo_Singing_Chiptune.pb
;  NAME : 4D-IQC Singing Chiptune & Neural Choir Demo
;  DESC : Combines PbFw::Voice (4D-IQC Formant Network), PbFw::Chiptune,
;         PbFw::Synth, PbFw::SFX, PbFw::AudioFX, and PbFw::DSPlot.
;         A 4D-IQC neural choir sings the lead melody with morphing vowels
;         synchronized to a 4-track retro chiptune accompaniment!
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  1.0 Release Demo
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All (Windows, Linux, macOS)
; LICENCE  :  MIT License see https://opensource.org
; ===========================================================================

; ===========================================================================
;  HOW THIS DEMO WORKS — 4D-IQC NEURAL SINGING CHOIR + CHIPTUNE ENGINE
; ===========================================================================
;
;  WHAT IS HAPPENING HERE?
;  This demo combines six framework modules into a hybrid AI + Retro Music
;  engine: a 4D-IQC Gabor Wavelet Neural Network literally "sings" a melody
;  with morphing human vowels while a 4-track retro chiptune band plays live
;  accompaniment underneath.
;
;  STEP-BY-STEP SIGNAL & AI PIPELINE:
;
;  1. 4-Track Chiptune Backing (Chiptune:: + Synth:: + SFX::):
;     - Track 0 (Lead) is muted so the neural voice can take the spotlight.
;     - Track 1 plays PolyBLEP sawtooth arpeggios, Track 2 plays a deep
;       triangle sub-bass, and Track 3 triggers 8-bit SFX:: percussion
;       (Kick, RetroSnare, Hi-Hat, and Coin accents) at 128 BPM.
;
;  2. 4D-IQC Neural Choir Singing the Melody (Voice:: + IQC::):
;     - Each note token in the melody bar (e.g. "C5", "E5", "G5") is parsed
;       into an exact fundamental pitch f0 (Hz) via Synth::NoteToHz().
;     - As the song progresses through its 16 steps, the demo orbits smoothly
;       through the 2D articulatory vowel space (Jaw Openness vs. Tongue
;       Frontness: "ma -> me -> mi -> mo -> mu").
;     - For every note, Voice::SynthesizeVowel2D() queries the trained 64-neuron
;       4D-IQC wavelet network to predict smooth F1/F2/F3 vocal tract formants
;       and synthesizes a singing syllable tuned to that exact musical note.
;
;  3. Studio Master Polish & Visualization (AudioFX:: + DSP:: + DSPlot::):
;     - The singing choir and chiptune backing are summed and routed through
;       a Schroeder Studio Reverb (AudioFX::Reverb_ProcessBlock) for concert
;       hall depth, dithered to 16-bit PCM (DSP::Dither_To16Bit), and rendered
;       into an interactive STFT spectrogram and zoomable waveform (DSPlot::).
;
;  HOW TO EXPERIMENT:
;    - Switch between Tenor (1.00x), Soprano (1.18x), and Child (1.35x) vocal
;      tract scaling in the top-left dropdown.
;    - Edit the melody string ("C5 . E5 G5 | ...") using standard note names
;      (C4..C6), "." (sustain), or "-" (rest) and click "Sing & Play Chiptune".
; ===========================================================================

EnableExplicit

XIncludeFile "PbFw_Module_Voice.pb"
XIncludeFile "PbFw_Module_Chiptune.pb"
XIncludeFile "PbFw_Module_DSPlot.pb"

Enumeration ESingChipGadgets
  #GAD_SC_CANVAS_WAVE = 1
  #GAD_SC_CANVAS_SPECTRO
  #GAD_SC_BTN_SING
  #GAD_SC_COMBO_VOICE
  #GAD_SC_STR_MELODY
  #GAD_SC_STATUS
EndEnumeration

#SC_SR  = 16000.0
#SC_BPM = 128.0

Global gScVoice.Voice::TVoiceState
Global gScVoiceCfg.Voice::TVoiceConfig

Global gScSong.Chiptune::TChiptuneSong

Global gScTheme.DSPlot::TDSPlotTheme
Global gScCtxWave.DSPlot::TDSPlot
Global gScCtxSpectro.DSPlot::TDSPlot

Global gScSoundId.i = -1

Procedure _RenderAndSingChiptune()
  Protected melodyStr.s = GetGadgetText(#GAD_SC_STR_MELODY)
  Protected numSteps.i  = 16
  Protected stepSamples.i = Int((#SC_SR * 60.0) / (#SC_BPM * 4))
  Protected totalSamples.i = stepSamples * numSteps * 2 ; 2 full loops

  ; 1. Render 4-Track Chiptune Backing (Tracks 1..3: Arp, Bass, Drums; Track 0 muted for Voice)
  Chiptune::Init(@gScSong, #SC_SR, #SC_BPM, numSteps)
  gScSong\Tracks\Mute = #True
  Chiptune::SetTrackPattern(@gScSong, 1, "C4 E4 G4 E4 | A3 C4 E4 C4 | F3 A3 C4 A3 | G3 B3 D4 B3")
  Chiptune::SetTrackPattern(@gScSong, 2, "C3 . C3 . | A2 . A2 . | F2 . F2 . | G2 . G2 .")
  Chiptune::SetTrackPattern(@gScSong, 3, "K . H . | S . H . | K . K H | S K S C")

  Protected Dim mixBuf.d(0)
  Chiptune::RenderSong(@gScSong, mixBuf(), 2)

  ; 2. Synthesize 4D-IQC Singing Voice on every melody note in Track 0
  Protected clean.s = ReplaceString(melodyStr, "|", " ")
  While FindString(clean, "  ") : clean = ReplaceString(clean, "  ", " ") : Wend
  clean = Trim(clean)

  Protected lp.i, st.i, tok.s, midi.i, writePos.i, k.i, sylCount.i
  Protected vOpen.d, vFront.d, angle.d
  Protected Dim sylBuf.d(0)

  For lp = 0 To 1
    For st = 0 To numSteps - 1
      tok  = StringField(clean, (st % (CountString(clean, " ") + 1)) + 1, " ")
      midi = Chiptune::ParseNoteToken(tok)
      If midi >= 0
        ; Orbit smoothly through the 2D Vowel Space (ma -> me -> mi -> mo -> mu)
        angle  = (st / numSteps) * 2.0 * #PI
        vFront = 0.85 * Cos(angle)
        vOpen  = 0.85 * Sin(angle)

        gScVoiceCfg\BasePitchHz = Synth::NoteToHz(midi)
        sylCount = Voice::SynthesizeVowel2D(@gScVoice, @gScVoiceCfg, vOpen, vFront, sylBuf())
        writePos = (lp * numSteps + st) * stepSamples
        For k = 0 To sylCount - 1
          If writePos + k < totalSamples
            mixBuf(writePos + k) + sylBuf(k) * 0.72
          EndIf
        Next
      EndIf
    Next
  Next

  ; Master Reverb & Limiter polish
  Protected rev.AudioFX::TReverbState
  AudioFX::Reverb_Init(@rev, #SC_SR, 0.80, 0.40, 0.25)
  AudioFX::Reverb_ProcessBlock(@rev, mixBuf(), totalSamples)
  For k = 0 To totalSamples - 1
    If mixBuf(k) > 0.98 : mixBuf(k) = 0.98 : ElseIf mixBuf(k) < -0.98 : mixBuf(k) = -0.98 : EndIf
  Next

  ; 3. Visualize Waveform & STFT Spectrogram in DSPlot
  DSPlot::DrawWaveform(@gScCtxWave, mixBuf(), #SC_SR, @gScTheme, "4D-IQC Singing Choir + Chiptune Mix (Wheel=Zoom, DblClick=Reset)")

  Protected fftSize.i = 256, hopSize.i = 128, halfBins.i = fftSize / 2
  Protected numFrames.i = (totalSamples - fftSize) / hopSize
  If numFrames > 2
    Protected Dim flatSTFT.d(numFrames * halfBins - 1)
    Protected Dim stftMag.d(numFrames - 1, halfBins - 1)
    DSP::STFT(mixBuf(), totalSamples, fftSize, hopSize, DSP::#FiltWinType_Hanning, 0.0, flatSTFT())
    For k = 0 To numFrames - 1 : CopyMemory(@flatSTFT(k * halfBins), @stftMag(k, 0), halfBins * SizeOf(Double)) : Next
    DSPlot::DrawSpectrogram(@gScCtxSpectro, stftMag(), #SC_SR, @gScTheme, "Harmonic Formants + 8-Bit Percussion Spectrogram", DSPlot::#COLORMAP_INFERNO, -80.0, 0.0)
  EndIf

  ; 4. Play 16-Bit TPDF Dithered Audio
  Protected dataBytes.i = totalSamples * 2, *mem = AllocateMemory(44 + dataBytes)
  If *mem
    If gScSoundId <> -1 And IsSound(gScSoundId) : StopSound(gScSoundId) : FreeSound(gScSoundId) : EndIf
    Protected Dim pcm16.w(totalSamples - 1)
    DSP::Dither_To16Bit(mixBuf(), totalSamples, pcm16())
    PokeS(*mem, "RIFF", 4, #PB_Ascii) : PokeL(*mem + 4, 36 + dataBytes) : PokeS(*mem + 8, "WAVE", 4, #PB_Ascii)
    PokeS(*mem + 12, "fmt ", 4, #PB_Ascii) : PokeL(*mem + 16, 16) : PokeW(*mem + 20, 1) : PokeW(*mem + 22, 1)
    PokeL(*mem + 24, Int(#SC_SR)) : PokeL(*mem + 28, Int(#SC_SR) * 2) : PokeW(*mem + 32, 2) : PokeW(*mem + 34, 16)
    PokeS(*mem + 36, "data", 4, #PB_Ascii) : PokeL(*mem + 40, dataBytes)
    CopyMemory(@pcm16(0), *mem + 44, dataBytes)
    gScSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
    FreeMemory(*mem)
    If gScSoundId <> -1 : PlaySound(gScSoundId) : EndIf
  EndIf
EndProcedure

If InitSound() And OpenWindow(0, 100, 100, 940, 580, "PbFw::Voice + Chiptune - 4D-IQC Singing Chiptune Demo", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  ComboBoxGadget(#GAD_SC_COMBO_VOICE, 15, 12, 185, 26)
  AddGadgetItem(#GAD_SC_COMBO_VOICE, 0, "Choir: Tenor (1.00x)")
  AddGadgetItem(#GAD_SC_COMBO_VOICE, 1, "Choir: Soprano (1.18x)")
  AddGadgetItem(#GAD_SC_COMBO_VOICE, 2, "Choir: Child (1.35x)")
  SetGadgetState(#GAD_SC_COMBO_VOICE, 1)

  StringGadget(#GAD_SC_STR_MELODY, 215, 13, 520, 24, "C5 . E5 G5 | A5 . G5 E5 | F5 . A5 C6 | G5 . E5 .")
  ButtonGadget(#GAD_SC_BTN_SING,   750, 12, 175, 26, "Sing & Play Chiptune")

  CanvasGadget(#GAD_SC_CANVAS_SPECTRO, 15,  50, 910, 235)
  CanvasGadget(#GAD_SC_CANVAS_WAVE,    15, 298, 910, 245)
  TextGadget(#GAD_SC_STATUS,           15, 554, 910, 20, "Training 4D-IQC Neural Vocal Tract...")

  DSPlot::InitTheme(@gScTheme, DSPlot::#THEME_STUDIO_DARK)
  DSPlot::InitContext(@gScCtxSpectro, #GAD_SC_CANVAS_SPECTRO, #True, #False)
  DSPlot::InitContext(@gScCtxWave,    #GAD_SC_CANVAS_WAVE,    #True, #True)

  Voice::InitConfig(@gScVoiceCfg)
  gScVoiceCfg\FormantShift = 1.18
  Voice::Init(@gScVoice, 64)
  Define mse.d = Voice::Train(@gScVoice, 80)
  SetGadgetText(#GAD_SC_STATUS, "Ready (4D-IQC MSE: " + StrD(mse, 5) + ") | Edit melody notes and click 'Sing & Play Chiptune'!")

  _RenderAndSingChiptune()

  Define ev.i
  Repeat
    ev = WaitWindowEvent()
    If ev = #PB_Event_Gadget
      Select EventGadget()
        Case #GAD_SC_COMBO_VOICE
          Select GetGadgetState(#GAD_SC_COMBO_VOICE)
            Case 0 : gScVoiceCfg\FormantShift = 1.00
            Case 1 : gScVoiceCfg\FormantShift = 1.18
            Case 2 : gScVoiceCfg\FormantShift = 1.35
          EndSelect
          _RenderAndSingChiptune()
        Case #GAD_SC_BTN_SING       : _RenderAndSingChiptune()
        Case #GAD_SC_CANVAS_SPECTRO : DSPlot::HandleEvent(@gScCtxSpectro, EventType(), @gScTheme)
        Case #GAD_SC_CANVAS_WAVE    : DSPlot::HandleEvent(@gScCtxWave,    EventType(), @gScTheme)
      EndSelect
    EndIf
  Until ev = #PB_Event_CloseWindow

  DSPlot::FreeContext(@gScCtxSpectro) : DSPlot::FreeContext(@gScCtxWave)
  Voice::Release(@gScVoice)
EndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 84
; FirstLine = 79
; Folding = -
; Optimizer
; EnableXP
; DPIAware
; CPU = 5