; ===========================================================================
;  FILE : Demo_IQC_Vocoder.pb
;  NAME : Neural 4D-IQC Formant Vocoder & Interactive 2D Vowel Studio
;  DESC : Demo combining Modules Voice, DSP, AudioIO,
;         and DSPlot. Features an interactive 2D Vocal Tract XY Pad,
;         live microphone voice cloning, STFT spectrogram, zoomable waveform,
;         and 16-bit TPDF-dithered WAV export.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  1.0 Release Demo
; COMPILER :  PureBasic 6.0 and higher
; OS       :  Windows (Live Mic) / Cross-Platform (Synthesis, Plotting, WAV)
; LICENCE  :  MIT License see https://opensource.org
; ===========================================================================

EnableExplicit

XIncludeFile "..\..\..\Modules\DSP\PbFw_Module_DSPlot.pb"
XIncludeFile "..\..\..\Modules\DSP\PbFw_Module_Voice.pb"
XIncludeFile "..\..\..\Modules\DSP\PbFw_Module_Vocoder.pb"
XIncludeFile "..\..\..\Modules\AVCodecs\PbFw_Module_WAV.pb"

Enumeration eGadgets
  #GAD_CANVAS_VOWEL_XY = 1
  #GAD_CANVAS_FORMANTS
  #GAD_CANVAS_SPECTRO
  #GAD_CANVAS_WAVE
  #GAD_CANVAS_METER
  #GAD_COMBO_PRESET
  #GAD_TRACK_PITCH
  #GAD_TEXT_PITCH
  #GAD_TRACK_COART
  #GAD_COMBO_WAVELETS
  #GAD_COMBO_CYCLES
  #GAD_COMBO_LR
  #GAD_BTN_RETRAIN
  #GAD_STRING_PHRASE
  #GAD_BTN_SPEAK
  #GAD_BTN_RECORD_ALL
  #GAD_BTN_EXPORT_WAV
  #GAD_STATUS_TEXT
  #GAD_BTN_RESET_IQC 
;  #GAD_COMBO_CHORD
  #GAD_BTN_SING

EndEnumeration

Global gVoice.Voice::TVoiceState
Global gCfg.Voice::TVoiceConfig
Global gTheme.DSPlot::TDSPlotTheme

Global gCtxVowel.DSPlot::TDSPlot
Global gCtxFormants.DSPlot::TDSPlot
Global gCtxSpectro.DSPlot::TDSPlot
Global gCtxWave.DSPlot::TDSPlot
Global gCtxMeter.DSPlot::TDSPlot

Global Dim gLastAudio.d(0)
Global gLastWaveLabel.s = "Synthesized Audio"
Global gCurFront.d = 0.0, gCurOpen.d = 0.95 ; Default 'ma' coordinates

Global gVocoder.Vocoder::TVocoderEngine

; ============================================================================
; NAME: _TrainProgressCB
; DESC: Updates status bar during 4D-IQC neural network training cycles.
; VAR(CurrentCycle.i) : Current training epoch
; VAR(TotalCycles.i) : Target total epochs
; VAR(CurrentMSE.f) : Current Mean Squared Error
; RET : None
; ============================================================================
Procedure _TrainProgressCB(CurrentCycle.i, TotalCycles.i, CurrentMSE.f)
  If IsGadget(#GAD_STATUS_TEXT)
    SetGadgetText(#GAD_STATUS_TEXT, "Training 4D-IQC Network: Cycle " + Str(CurrentCycle) + "/" + Str(TotalCycles) + " | MSE: " + StrF(CurrentMSE, 5))
    While WindowEvent() : Wend
  EndIf
EndProcedure

; ============================================================================
; NAME: _ExportWavFile
; DESC: Exports gLastAudio() as a standard 16-bit Mono PCM WAV file using
; DESC: DSP::Dither_To16Bit() for clean quantization noise shaping.
; RET : None
; ============================================================================
Procedure _ExportWavFile()
  Protected numSamples.i = ArraySize(gLastAudio()) + 1
  If numSamples <= 1
    MessageRequester("Export WAV", "No audio synthesized yet. Click 'Speak Phrase' or click the 2D Vowel Pad first.", #PB_MessageRequester_Info)
    ProcedureReturn
  EndIf

  Protected file.s = SaveFileRequester("Export Synthesized Voice (16-bit WAV)", "IQC_Voice_Output.wav", "WAVE Audio (*.wav)|*.wav", 0)
  If file = "" : ProcedureReturn : EndIf
  If LCase(GetExtensionPart(file)) <> "wav" : file + ".wav" : EndIf

  Protected Dim pcm16.w(numSamples - 1)
  DSP::Dither_To16Bit(gLastAudio(), numSamples, pcm16())

  Protected fId.i = CreateFile(#PB_Any, file)
  If fId
    Protected dataBytes.i = numSamples * 2
    WriteString(fId, "RIFF", #PB_Ascii) : WriteLong(fId, 36 + dataBytes)
    WriteString(fId, "WAVE", #PB_Ascii) : WriteString(fId, "fmt ", #PB_Ascii)
    WriteLong(fId, 16) : WriteWord(fId, 1) : WriteWord(fId, 1)
    WriteLong(fId, Voice::#SAMPLE_RATE) : WriteLong(fId, Voice::#SAMPLE_RATE * 2)
    WriteWord(fId, 2) : WriteWord(fId, 16)
    WriteString(fId, "data", #PB_Ascii) : WriteLong(fId, dataBytes)
    WriteData(fId, @pcm16(0), dataBytes)
    CloseFile(fId)
    SetGadgetText(#GAD_STATUS_TEXT, "Exported 16-bit WAV (" + Str(numSamples) + " samples) -> " + GetFilePart(file))
  EndIf
EndProcedure

; ============================================================================
; NAME: _RenderVowelPad
; DESC: Plots the 5 anchor vowels (ma..mu) + current cursor in the 2D XY Pad.
; RET : None
; ============================================================================
Procedure _RenderVowelPad()
  Protected Dim vx.d(5), Dim vy.d(5)
  ; Anchor coordinates: 0=ma, 1=me, 2=mi, 3=mo, 4=mu, 5=active cursor
  vx(0) =  0.00 : vy(0) =  0.95 ; ma (open center)
  vx(1) =  0.85 : vy(1) =  0.10 ; me (mid front)
  vx(2) =  0.95 : vy(2) = -0.85 ; mi (closed front)
  vx(3) = -0.85 : vy(3) =  0.05 ; mo (mid back)
  vx(4) = -0.95 : vy(4) = -0.85 ; mu (closed back)
  vx(5) = gCurFront : vy(5) = gCurOpen

  DSPlot::DrawXY(@gCtxVowel, vx(), vy(), 6, @gTheme, "2D Vowel Space (Click/Drag: Front vs Open)", -1.1, 1.1, #False)

  ; Overlay crisp syllable labels directly on the CanvasGadget
  If StartDrawing(CanvasOutput(#GAD_CANVAS_VOWEL_XY))
    DrawingMode(#PB_2DDrawing_Transparent)
    Protected pL.i = gTheme\PadLeft, pT.i = gTheme\PadTop
    Protected pW.i = GadgetWidth(#GAD_CANVAS_VOWEL_XY) - gTheme\PadLeft - gTheme\PadRight
    Protected pH.i = GadgetHeight(#GAD_CANVAS_VOWEL_XY) - gTheme\PadTop - gTheme\PadBottom
    Protected i.i, px.i, py.i, labels.s = "ma,me,mi,mo,mu,*"
    For i = 0 To 5
      px = pL + Int(((vx(i) + 1.1) / 2.2) * pW) + 5
      py = pT + pH - Int(((vy(i) + 1.1) / 2.2) * pH) - 7
      DrawText(px, py, StringField(labels, i + 1, ","), gTheme\TraceColor[Bool(i = 5) * 1])
    Next
    StopDrawing()
  EndIf
EndProcedure

; ============================================================================
; NAME: _UpdateAudioVisuals
; DESC: Updates Waveform, STFT Spectrogram, and dBFS Level Meter from gLastAudio().
; RET : None
; ============================================================================
Procedure _UpdateAudioVisuals()
  Protected count.i = ArraySize(gLastAudio()) + 1
  If count < 512 : ProcedureReturn : EndIf

  DSPlot::DrawWaveform(@gCtxWave, gLastAudio(), Voice::#SAMPLE_RATE, @gTheme, gLastWaveLabel)

  ; Compute and render STFT Spectrogram using DSP::STFT_Data & DSPlot::DrawSpectrogramData
  Static stftData.DSP::TSTFTData
  If DSP::STFT_Data(gLastAudio(), count, 512, 128, Voice::#SAMPLE_RATE, DSP::#FiltWinType_Hanning, 0.0, @stftData, #True)
    Protected maxVal.d = -200.0, totalBins.i = stftData\Frames * stftData\Bins, k.i
    For k = 0 To totalBins - 1
      If stftData\Mag(k) > maxVal : maxVal = stftData\Mag(k) : EndIf
    Next
    If stftData\IsDB = 0
      If maxVal < 1e-10 : maxVal = 1e-10 : EndIf
      maxVal = 20.0 * Log10(maxVal)
    EndIf
    DSPlot::DrawSpectrogramData(@gCtxSpectro, @stftData, @gTheme, "Vocal Tract STFT Spectrogram", DSPlot::#COLORMAP_INFERNO, DSPlot::#SCALE_LINEAR, maxVal - 65.0, maxVal, #True)
  EndIf

  Protected i.i, sumSq.d = 0.0, peak.d = 0.0, v.d
  For i = 0 To count - 1
    v = Abs(gLastAudio(i)) : sumSq + v * v : If v > peak : peak = v : EndIf
  Next
  DSPlot::DrawLevelMeter(@gCtxMeter, Sqr(sumSq / count), peak, peak, @gTheme, #True)
EndProcedure

; ============================================================================
; NAME: _Evaluate2DVowel
; DESC: Evaluates 4D-IQC trajectories at (gCurOpen, gCurFront), updates the
; DESC: 2D Vowel Pad & Formant plots, and optionally synthesizes & plays audio.
; VAR(PlayAudio.i) : #True to synthesize and play the morphed vowel sound
; RET : None
; ============================================================================
Procedure _Evaluate2DVowel(PlayAudio.i = #False)
  Protected Dim curves.d(Voice::#NUM_PARAMS - 1, Voice::#NUM_FRAMES - 1)
  Protected Dim refCurves.d(Voice::#NUM_PARAMS - 1, Voice::#NUM_FRAMES - 1)

  _RenderVowelPad()

  If Voice::PredictTrajectories2D(@gVoice, gCurOpen, gCurFront, curves(), refCurves())
    DSPlot::DrawCurves(@gCtxFormants, curves(), refCurves(), @gTheme, "4D-IQC Formants [Open=" + StrD(gCurOpen, 2) + ", Front=" + StrD(gCurFront, 2) + "]", -1.2, 1.2, #True)
  EndIf

  If PlayAudio
    Protected count.i = Voice::SynthesizeVowel2D(@gVoice, @gCfg, gCurOpen, gCurFront, gLastAudio())
    If count > 0
      gLastWaveLabel = "2D Morphed Vowel [Open=" + StrD(gCurOpen, 2) + ", Front=" + StrD(gCurFront, 2) + "] (Wheel=Zoom)"
      _UpdateAudioVisuals()
      WAV::PlayBuffer16(gLastAudio(), ArraySize(gLastAudio()) + 1, Voice::#SAMPLE_RATE)

    EndIf
  EndIf
EndProcedure

Procedure _RunIQCTraining(ReinitWavelets.i = #False)
  Protected numW.i   = Val(GetGadgetText(#GAD_COMBO_WAVELETS))
  Protected cycles.i = Val(GetGadgetText(#GAD_COMBO_CYCLES))
  Protected lr.d     = ValD(GetGadgetText(#GAD_COMBO_LR))
  If numW <= 0 : numW = 64 : EndIf
  If cycles <= 0 : cycles = 80 : EndIf
  If lr <= 0.0 : lr = 0.025 : EndIf

  If ReinitWavelets
    Protected wasRecorded.i = gVoice\UseRecordedVoice
    Voice::Init(@gVoice, numW)
    gVoice\UseRecordedVoice = wasRecorded
  EndIf

  Protected mse.d = Voice::Train(@gVoice, cycles, lr, @_TrainProgressCB())
  SetGadgetText(#GAD_STATUS_TEXT, "4D-IQC Ready | Wavelets: " + Str(numW) + " | Cycles: " + Str(cycles) + " | LR: " + StrD(lr, 3) + " | MSE: " + StrD(mse, 5))
EndProcedure

; ============================================================================
; NAME: _RecordUserVoiceSet
; DESC: Guides the user through recording all 5 syllables (ma..mu) via AudioIO,
; DESC: extracts personal pitch & formants, and retrains the 4D-IQC network.
; RET : None
; ============================================================================
Procedure _RecordUserVoiceSet()
  Protected s.i, syl.s, okCount.i = 0, names.s = "ma,me,mi,mo,mu"

  For s = 0 To Voice::#NUM_SYLLABLES - 1
    syl = StringField(names, s + 1, ",")
    If MessageRequester("Voice Cloning (" + Str(s + 1) + "/5)", "Click OK and clearly speak:  '" + syl + "'" + #CRLF$ + "(Recording lasts 0.5 seconds)", #PB_MessageRequester_YesNo) = #PB_MessageRequester_No
      Break
    EndIf
    SetGadgetText(#GAD_STATUS_TEXT, "Recording '" + syl + "' ... Speak now!")
    While WindowEvent() : Wend
    If Voice::CaptureAndAnalyzeSyllable(@gVoice, s, 500) : okCount + 1 : EndIf
  Next

  If okCount > 0
    gCfg\BasePitchHz = gVoice\UserPitch(0) : gCfg\FormantShift = 1.0
    SetGadgetState(#GAD_COMBO_PRESET, 3)
    SetGadgetState(#GAD_TRACK_PITCH, Int(gCfg\BasePitchHz))
    SetGadgetText(#GAD_TEXT_PITCH, "Pitch: " + StrD(gCfg\BasePitchHz, 0) + " Hz")
    _RunIQCTraining(#False)
    _Evaluate2DVowel(#True)
  EndIf
EndProcedure

; ============================================================================
; NAME: _ApplyVocoderChoir
; DESC: Routes the synthesized mono speech buffer through the 16-band Channel
; DESC: Vocoder using the selected polyphonic Carrier Synthesizer chord.
; ============================================================================
Procedure _ApplyVocoderChoir(Array Audio.d(1))
  Protected numSamples.i = ArraySize(Audio()) + 1
  If numSamples <= 256 : ProcedureReturn : EndIf

  ; Derive root MIDI note directly from the active BasePitchHz slider/preset
  Protected rootNote.i = Round(69.0 + 12.0 * (Log(gCfg\BasePitchHz / 440.0) / Log(2.0)), #PB_Round_Nearest)
  If rootNote < 36 : rootNote = 36 : ElseIf rootNote > 84 : rootNote = 84 : EndIf
  Vocoder::SetCarrierChord(@gVocoder, rootNote, rootNote + 7, rootNote + 12, rootNote + 15)

  Protected Dim modBlk.d(255), Dim outBlk.d(255)
  Protected pos.i = 0, stepLen.i, k.i, maxAmp.d = 0.0001

  While pos < numSamples
    stepLen = 256 : If pos + stepLen > numSamples : stepLen = numSamples - pos : EndIf
    For k = 0 To stepLen - 1 : modBlk(k) = Audio(pos + k) : Next
    Vocoder::ProcessBlock(@gVocoder, modBlk(), outBlk(), stepLen)
    For k = 0 To stepLen - 1
      Audio(pos + k) = outBlk(k)
      If Abs(outBlk(k)) > maxAmp : maxAmp = Abs(outBlk(k)) : EndIf
    Next
    pos + stepLen
  Wend

  For pos = 0 To numSamples - 1 : Audio(pos) * (0.90 / maxAmp) : Next
EndProcedure

;- --------------------------------------------------------------------------
;- MAIN APPLICATION ENTRY POINT
;- --------------------------------------------------------------------------

If InitSound() = 0
  MessageRequester("Audio Error", "Failed to initialize PureBasic sound system.", #PB_MessageRequester_Error)
  End
EndIf

If OpenWindow(0, 100, 100, 1040, 700, "PbFw::Voice & DSPlot - 4D-IQC Neural Formant Vocoder Studio", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  ; Row 1: Voice Preset, Pitch, Coarticulation, Mic Clone & WAV Export
  ComboBoxGadget(#GAD_COMBO_PRESET, 15, 12, 185, 24)
  AddGadgetItem(#GAD_COMBO_PRESET, 0, "Tract: Male (1.00x)")
  AddGadgetItem(#GAD_COMBO_PRESET, 1, "Tract: Wife / Female (1.16x)")
  AddGadgetItem(#GAD_COMBO_PRESET, 2, "Tract: Child (1.35x)")
  AddGadgetItem(#GAD_COMBO_PRESET, 3, "Tract: Giant / Deep (0.85x)")
  AddGadgetItem(#GAD_COMBO_PRESET, 4, "Tract: My Recorded Mic")
  SetGadgetState(#GAD_COMBO_PRESET, 0)

  TextGadget(#GAD_TEXT_PITCH, 205, 16, 105, 20, "Pitch: 125 Hz")
  TrackBarGadget(#GAD_TRACK_PITCH, 310, 13, 140, 24, 75, 320)
  SetGadgetState(#GAD_TRACK_PITCH, 125)

  TextGadget(#PB_Any, 465, 16, 85, 20, "Coarticulation:")
  TrackBarGadget(#GAD_TRACK_COART, 550, 13, 110, 24, 0, 100)
  SetGadgetState(#GAD_TRACK_COART, 50)

  ButtonGadget(#GAD_BTN_RECORD_ALL, 675, 11, 170, 26, "Clone My Voice (Mic)")
  ButtonGadget(#GAD_BTN_EXPORT_WAV, 855, 11, 170, 26, "Export 16-bit WAV")

  ; Row 2: 4D-IQC Network Hyperparameters (Wavelets, Cycles, LearnRate, Retrain)
  TextGadget(#PB_Any, 15, 48, 60, 20, "Wavelets:")
  ComboBoxGadget(#GAD_COMBO_WAVELETS, 75, 44, 65, 24)
  AddGadgetItem(#GAD_COMBO_WAVELETS, 0, "16") : AddGadgetItem(#GAD_COMBO_WAVELETS, 1, "32")
  AddGadgetItem(#GAD_COMBO_WAVELETS, 2, "64") : AddGadgetItem(#GAD_COMBO_WAVELETS, 3, "128")
  SetGadgetState(#GAD_COMBO_WAVELETS, 2)

  TextGadget(#PB_Any, 150, 48, 45, 20, "Cycles:")
  ComboBoxGadget(#GAD_COMBO_CYCLES, 195, 44, 65, 24)
  AddGadgetItem(#GAD_COMBO_CYCLES, 0, "40") : AddGadgetItem(#GAD_COMBO_CYCLES, 1, "80") : AddGadgetItem(#GAD_COMBO_CYCLES, 2, "160")
  SetGadgetState(#GAD_COMBO_CYCLES, 1)

  TextGadget(#PB_Any, 270, 48, 65, 20, "LearnRate:")
  ComboBoxGadget(#GAD_COMBO_LR, 335, 44, 65, 24)
  AddGadgetItem(#GAD_COMBO_LR, 0, "0.010") : AddGadgetItem(#GAD_COMBO_LR, 1, "0.025") : AddGadgetItem(#GAD_COMBO_LR, 2, "0.050")
  SetGadgetState(#GAD_COMBO_LR, 1)

  ButtonGadget(#GAD_BTN_RETRAIN, 410, 43, 110, 26, "Retrain IQC")
  ButtonGadget(#GAD_BTN_RESET_IQC, 410, 43, 80, 26, "Reset IQC")
  ButtonGadget(#GAD_BTN_RETRAIN,   495, 43, 95, 26, "Train IQC")
  
  ; Row 2 Right: Phrase Input & Speak Button
  StringGadget(#GAD_STRING_PHRASE, 600, 44, 240, 24, "ma-ma, me-mi, mo-mu?")
  ButtonGadget(#GAD_BTN_SPEAK,     848, 43,  80, 26, "Speak")
  ButtonGadget(#GAD_BTN_SING,      933, 43,  92, 26, "Sing (Choir)")
  
  ; Visualization Dashboard (DSPlot Canvases)
  CanvasGadget(#GAD_CANVAS_VOWEL_XY, 15,  82, 270, 265)
  CanvasGadget(#GAD_CANVAS_FORMANTS, 298, 82, 355, 265)
  CanvasGadget(#GAD_CANVAS_SPECTRO,  666, 82, 332, 265)
  CanvasGadget(#GAD_CANVAS_WAVE,     15, 360, 983, 295)
  CanvasGadget(#GAD_CANVAS_METER,   1006, 82,  19, 573)

  TextGadget(#GAD_STATUS_TEXT, 15, 668, 1010, 20, "Initializing 4D-IQC Neural Vocoder...")

  DSPlot::InitTheme(@gTheme, DSPlot::#THEME_STUDIO_DARK)
  DSPlot::InitContext(@gCtxVowel,    #GAD_CANVAS_VOWEL_XY, #False, #False)
  DSPlot::InitContext(@gCtxFormants, #GAD_CANVAS_FORMANTS, #True,  #False)
  DSPlot::InitContext(@gCtxSpectro,  #GAD_CANVAS_SPECTRO,  #True,  #False)
  DSPlot::InitContext(@gCtxWave,     #GAD_CANVAS_WAVE,     #True,  #True)
  DSPlot::InitContext(@gCtxMeter,    #GAD_CANVAS_METER,    #False, #False)

  Voice::InitConfig(@gCfg)
  gCfg\SyllableStepSec = 0.32 ; Längere Silbendauer für "maa, mee, mii, moo, muu" (Standard: 0.22)
  Voice::Init(@gVoice, 64)
  
  Vocoder::Init(@gVocoder, Voice::#SAMPLE_RATE)
  
  _RunIQCTraining(#False)
  _Evaluate2DVowel(#False)

  Define ev.i, gad.i, evType.i, mx.i, my.i, pW.i, pH.i, padDrag.i = #False, count.i, phrase.s
  Repeat
    ev = WaitWindowEvent()
    If ev = #PB_Event_Gadget
      gad = EventGadget() : evType = EventType()
      Select gad
        Case #GAD_CANVAS_VOWEL_XY
          If evType = #PB_EventType_LeftButtonDown : padDrag = #True : EndIf
          If evType = #PB_EventType_LeftButtonUp And padDrag : padDrag = #False : _Evaluate2DVowel(#True) : EndIf
          If padDrag And (evType = #PB_EventType_MouseMove Or evType = #PB_EventType_LeftButtonDown)
            mx = GetGadgetAttribute(#GAD_CANVAS_VOWEL_XY, #PB_Canvas_MouseX)
            my = GetGadgetAttribute(#GAD_CANVAS_VOWEL_XY, #PB_Canvas_MouseY)
            pW = GadgetWidth(#GAD_CANVAS_VOWEL_XY) - gTheme\PadLeft - gTheme\PadRight
            pH = GadgetHeight(#GAD_CANVAS_VOWEL_XY) - gTheme\PadTop - gTheme\PadBottom
            If pW > 0 And pH > 0
              gCurFront = (((mx - gTheme\PadLeft) / pW) * 2.2) - 1.1
              gCurOpen  = ((1.0 - ((my - gTheme\PadTop) / pH)) * 2.2) - 1.1
              If gCurFront < -1.0 : gCurFront = -1.0 : ElseIf gCurFront > 1.0 : gCurFront = 1.0 : EndIf
              If gCurOpen  < -1.0 : gCurOpen  = -1.0 : ElseIf gCurOpen  > 1.0 : gCurOpen  = 1.0 : EndIf
              _Evaluate2DVowel(#False)
            EndIf
          EndIf

        Case #GAD_CANVAS_WAVE     : If DSPlot::HandleEvent(@gCtxWave,     evType, @gTheme) : _UpdateAudioVisuals() : EndIf
        Case #GAD_CANVAS_FORMANTS : DSPlot::HandleEvent(@gCtxFormants, evType, @gTheme)
        Case #GAD_CANVAS_SPECTRO  : DSPlot::HandleEvent(@gCtxSpectro,  evType, @gTheme)

        Case #GAD_COMBO_PRESET
          Select GetGadgetState(#GAD_COMBO_PRESET)
            Case 0 : gCfg\BasePitchHz = 125.0 : gCfg\FormantShift = 1.00
            Case 1 : gCfg\BasePitchHz = 210.0 : gCfg\FormantShift = 1.16
            Case 2 : gCfg\BasePitchHz = 275.0 : gCfg\FormantShift = 1.32
            Case 3 : If gVoice\UseRecordedVoice : gCfg\BasePitchHz = gVoice\UserPitch(0) : gCfg\FormantShift = 1.00 : EndIf
          EndSelect
          SetGadgetState(#GAD_TRACK_PITCH, Int(gCfg\BasePitchHz))
          SetGadgetText(#GAD_TEXT_PITCH, "Pitch: " + StrD(gCfg\BasePitchHz, 0) + " Hz")
          _Evaluate2DVowel(#True)

        Case #GAD_TRACK_PITCH
          gCfg\BasePitchHz = GetGadgetState(#GAD_TRACK_PITCH)
          SetGadgetText(#GAD_TEXT_PITCH, "Pitch: " + StrD(gCfg\BasePitchHz, 0) + " Hz")
          If evType = #PB_EventType_LeftButtonUp : _Evaluate2DVowel(#True) : EndIf

        Case #GAD_TRACK_COART  : gCfg\Coarticulation = GetGadgetState(#GAD_TRACK_COART) / 100.0
        Case #GAD_BTN_RETRAIN  : _RunIQCTraining(#True) : _Evaluate2DVowel(#True)
        Case #GAD_BTN_RECORD_ALL : _RecordUserVoiceSet()
        Case #GAD_BTN_EXPORT_WAV : _ExportWavFile()

        Case #GAD_BTN_SPEAK
          phrase = GetGadgetText(#GAD_STRING_PHRASE)
          count  = Voice::SynthesizePhrase(@gVoice, @gCfg, phrase, gLastAudio())
          If count > 0
            gLastWaveLabel = "Phrase: " + Chr(34) + phrase + Chr(34) + " (MouseWheel=Zoom, Drag=Pan, DblClick=Reset)"
            _UpdateAudioVisuals()
            ; Voice::PlayBuffer(gLastAudio())
            WAV::PlayBuffer16(gLastAudio(), ArraySize(gLastAudio()) + 1, Voice::#SAMPLE_RATE)
            SetGadgetText(#GAD_STATUS_TEXT, "Spoke phrase (" + Str(count) + " samples @ " + Str(Voice::#SAMPLE_RATE) + " Hz)")
          EndIf
          
          Case #GAD_COMBO_PRESET
            Select GetGadgetState(#GAD_COMBO_PRESET)
              Case 0 : gCfg\FormantShift = 1.00 : gCfg\BasePitchHz = 125.0 ; Male
              Case 1 : gCfg\FormantShift = 1.16 : gCfg\BasePitchHz = 210.0 ; Wife / Female
              Case 2 : gCfg\FormantShift = 1.35 : gCfg\BasePitchHz = 285.0 ; Child
              Case 3 : gCfg\FormantShift = 0.85 : gCfg\BasePitchHz =  90.0 ; Giant / Deep
              Case 4
                If gVoice\UseRecordedVoice
                  gCfg\FormantShift = 1.00
                  gCfg\BasePitchHz  = gVoice\UserPitch(0)
                EndIf
            EndSelect
            SetGadgetState(#GAD_TRACK_PITCH, Int(gCfg\BasePitchHz))
            SetGadgetText(#GAD_TEXT_PITCH, "Pitch: " + StrD(gCfg\BasePitchHz, 0) + " Hz")
            _Evaluate2DVowel(#True)
            
          Case #GAD_BTN_RESET_IQC
            Define numW.i = Val(GetGadgetText(#GAD_COMBO_WAVELETS))
            If numW <= 0 : numW = 64 : EndIf
            Voice::Init(@gVoice, numW) ; Setzt alle 4D-Gabor-Wavelets auf Untrainiert zurück
            SetGadgetText(#GAD_STATUS_TEXT, "4D-IQC Network RESET (untrained) | Click 'Speak Phrase' to hear untrained output, then 'Train IQC'!")
            _Evaluate2DVowel(#True)
            
          Case #GAD_BTN_SING
            phrase = GetGadgetText(#GAD_STRING_PHRASE)
            count  = Voice::SynthesizePhrase(@gVoice, @gCfg, phrase, gLastAudio())
            If count > 0
              _ApplyVocoderChoir(gLastAudio())
              gLastWaveLabel = "Vocoder Choir (" + StrD(gCfg\BasePitchHz, 0) + " Hz): " + Chr(34) + phrase + Chr(34)
              _UpdateAudioVisuals()
              ;Voice::PlayBuffer(gLastAudio())
              WAV::PlayBuffer16(gLastAudio(), ArraySize(gLastAudio()) + 1, Voice::#SAMPLE_RATE)
              SetGadgetText(#GAD_STATUS_TEXT, "Sang phrase via 16-Band Vocoder Choir @ " + StrD(gCfg\BasePitchHz, 0) + " Hz")
            EndIf

        EndSelect
    EndIf
  Until ev = #PB_Event_CloseWindow

  DSPlot::FreeContext(@gCtxVowel) : DSPlot::FreeContext(@gCtxFormants)
  DSPlot::FreeContext(@gCtxSpectro) : DSPlot::FreeContext(@gCtxWave) : DSPlot::FreeContext(@gCtxMeter)
  ;Voice::Release(@gVoice)
EndIf
; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 23
; Folding = --
; Optimizer
; EnableXP
; DPIAware
; Executable = Demo_LiveVocoder.exe
; CPU = 5