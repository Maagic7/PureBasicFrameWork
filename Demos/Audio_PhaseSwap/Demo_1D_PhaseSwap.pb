
; ============================================================================
; Demo_1D_PhaseSwap.pb
; Purpose:   Interactive 1D Audio Phase-Magnitude Swap (Oppenheim & Lim Proof)
;            Demonstrates "Phase Dominance" in audio signal processing.
;
; Why Full-Block FFT Length (#MAX_FFT_N = 262,144 samples / ~5.94 s) Matters:
;   - Short STFT windows (e.g., 20-185 ms) already capture rhythm, syllables,
;     and coarse envelope dynamics inside Signal A's magnitude envelope—which
;     reduces the audible impact of Signal B's phase (vocoder-like behavior).
;   - Only a long, single-block FFT (~6 seconds) forces ALL temporal structure,
;     rhythm, transients, and melody into the phase spectrum phi_B(w).
;
; Known Acoustic & Technical Caveats (What to Expect):
;   1. Spectral Overlap Required: If Signal A has zero energy in frequency
;      bands where Signal B carries its melody (e.g., pure low sine wave vs.
;      high bells), |A(w)| * e^(j*phi_B(w)) multiplies those bands by ~0,
;      making the output quieter at 100% phase blend. Broadband music tracks
;      or harmonic-rich signals work best.
;   2. Length Limit (6 Seconds): Loaded WAV files are clipped to #MAX_FFT_N
;      samples so the background worker thread can recompute the full IFFT
;      in ~15 ms without stalling the real-time AudioIO playback callback.
;   3. Compiler Requirement: Enable "Create threadsafe executable" in PureBasic
;      compiler options because SwapWorkerThread() runs asynchronously.
; ============================================================================

EnableExplicit

XIncludeFile "..\..\Modules\AVCodecs\PbFw_Module_WAV.pb"
XIncludeFile "..\..\Modules\DSP\PbFw_Module_DSP.pb"
XIncludeFile "..\..\Modules\DSP\PbFw_Module_DSPlot.pb"
XIncludeFile "..\..\Modules\DSP\PbFw_Module_AudioIO.pb" 

; has to be 2^n
#MAX_FFT_N = 1<<20 ; 2^18 Samples = ~5.94 Sekunden bei 44.1 kHz (rechnet in ~15 ms!)

Enumeration
  #WinMain : #BtnLoadA : #BtnLoadB : #TrackBlend : #TxtBlend : #BtnPlay : #CanvasWave
EndEnumeration

Global Dim gBufA.d(#MAX_FFT_N - 1), Dim gBufB.d(#MAX_FFT_N - 1)
Global Dim gBufOut0.d(#MAX_FFT_N - 1), Dim gBufOut1.d(#MAX_FFT_N - 1)
Global Dim gReA.d(#MAX_FFT_N - 1), Dim gImA.d(#MAX_FFT_N - 1)
Global Dim gReB.d(#MAX_FFT_N - 1), Dim gImB.d(#MAX_FFT_N - 1)
Global gLen.i = #MAX_FFT_N, gSR.i = 44100, gPlayPos.i = 0, gIsPlaying.i = #False
Global *gActiveOutPtr = 0, gActiveBank.i = 0
Global gNeedsUpdate.i = #False, gForceBlend.i = 100, gWorkerQuit.i = #False, gWorkerThread.i = 0
Global gTheme.DSPlot::TDSPlotTheme, gCtx.DSPlot::TDSPlot

ProcedureC SwapPlayCallback(*Buffer, Length)
  Protected *ptr.Word = *Buffer, count.i = Length / 2, i.i, val.i, *src = *gActiveOutPtr
  If gLen <= 0 Or *src = 0 : FillMemory(*Buffer, Length, 0) : ProcedureReturn : EndIf
  For i = 0 To count - 1
    val = Int(PeekD(*src + gPlayPos * SizeOf(Double)) * 32767.0)
    If val > 32767 : val = 32767 : ElseIf val < -32768 : val = -32768 : EndIf
    *ptr\w = val : *ptr + 2
    gPlayPos + 1 : If gPlayPos >= gLen : gPlayPos = 0 : EndIf
  Next
EndProcedure

Procedure RedrawPlot()
  If gActiveBank = 0
    DSPlot::DrawWaveform(@gCtx, gBufOut0(), gSR, @gTheme, "Full-Block 6s Waveform (Mag A + Phase B)")
  Else
    DSPlot::DrawWaveform(@gCtx, gBufOut1(), gSR, @gTheme, "Full-Block 6s Waveform (Mag A + Phase B)")
  EndIf
EndProcedure

Procedure ComputeSwapImmediate(BlendPct.i)
  Protected targetBank.i, *dst
  Protected Dim outRe.d(#MAX_FFT_N - 1), Dim outIm.d(#MAX_FFT_N - 1)
  DSP::CombineMagPhase1D_Split(gReA(), gImA(), gReB(), gImB(), outRe(), outIm(), #MAX_FFT_N, BlendPct / 100.0)
  DSP::IFFT_Radix2_Split(outRe(), outIm(), #MAX_FFT_N)
  DSP::Normalize(outRe(), gLen, 0.90)

  targetBank = 1 - gActiveBank
  If targetBank = 0 : *dst = @gBufOut0(0) : Else : *dst = @gBufOut1(0) : EndIf
  CopyMemory(@outRe(0), *dst, gLen * SizeOf(Double))
  gActiveBank    = targetBank
  *gActiveOutPtr = *dst
EndProcedure

Procedure SwapWorkerThread(*Dummy)
  Protected lastBlend.i = -1, curBlend.i
  While gWorkerQuit = #False
    If gNeedsUpdate
      gNeedsUpdate = #False : curBlend = gForceBlend
      If curBlend <> lastBlend : lastBlend = curBlend : ComputeSwapImmediate(curBlend) : EndIf
    Else
      Delay(5)
    EndIf
  Wend
EndProcedure

Procedure PrepareSignals()
  FillMemory(@gReA(0), #MAX_FFT_N * SizeOf(Double), 0) : FillMemory(@gImA(0), #MAX_FFT_N * SizeOf(Double), 0)
  FillMemory(@gReB(0), #MAX_FFT_N * SizeOf(Double), 0) : FillMemory(@gImB(0), #MAX_FFT_N * SizeOf(Double), 0)
  CopyMemory(@gBufA(0), @gReA(0), gLen * SizeOf(Double))
  CopyMemory(@gBufB(0), @gReB(0), gLen * SizeOf(Double))
  DSP::FFT_Radix2_Split(gReA(), gImA(), #MAX_FFT_N)
  DSP::FFT_Radix2_Split(gReB(), gImB(), #MAX_FFT_N)
  ComputeSwapImmediate(gForceBlend) : RedrawPlot()
EndProcedure

Procedure InitDefaultTestSignals()
  Protected i.i, k.i, t.d, sA.d, stepIdx.i
  gSR = 44100 : gLen = #MAX_FFT_N
  For i = 0 To gLen - 1
    t = i / gSR : sA = 0.0
    For k = 1 To 16 : sA + Sin(2.0 * #PI * 110.0 * k * t) / k : Next
    gBufA(i) = sA * 0.45
    stepIdx  = Int(t * 4.0) % 4
    gBufB(i) = Exp(-16.0 * Mod(t, 0.25)) * Sin(2.0 * #PI * (220.0 + 110.0 * stepIdx) * t)
  Next
  PrepareSignals()
EndProcedure

Procedure LoadWavSlot(IsSlotA.i)
  Protected file.s = OpenFileRequester("WAV laden (max. 6 Sek.)", "", "WAV Audio (*.wav)|*.wav", 0)
  Protected info.WAV::TWavInfo, Dim tmp.d(0), n.i
  If file = "" : ProcedureReturn : EndIf
  If gIsPlaying : AudioIO::StopPlay() : gIsPlaying = #False : SetGadgetText(#BtnPlay, "Play") : EndIf
  *gActiveOutPtr = 0 : gPlayPos = 0
  n = WAV::LoadMono(file, tmp(), @info)
  If n <= 0 : ProcedureReturn : EndIf
  If n > #MAX_FFT_N : n = #MAX_FFT_N : EndIf
  If IsSlotA
    gSR = info\SampleRate : gLen = n
    FillMemory(@gBufA(0), #MAX_FFT_N * SizeOf(Double), 0)
    CopyMemory(@tmp(0), @gBufA(0), gLen * SizeOf(Double))
  Else
    If n < gLen : gLen = n : EndIf
    FillMemory(@gBufB(0), #MAX_FFT_N * SizeOf(Double), 0)
    CopyMemory(@tmp(0), @gBufB(0), gLen * SizeOf(Double))
  EndIf
  PrepareSignals()
EndProcedure

If OpenWindow(#WinMain, 0, 0, 820, 420, "1D Phase-Magnitude Swap (6s Full-FFT Proof)", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  ButtonGadget(#BtnLoadA, 15, 15, 160, 30, "Load Mag A (.wav)")
  ButtonGadget(#BtnLoadB, 185, 15, 160, 30, "Load Phase B (.wav)")
  TrackBarGadget(#TrackBlend, 360, 18, 220, 25, 0, 100) : SetGadgetState(#TrackBlend, 100)
  TextGadget(#TxtBlend, 590, 20, 130, 22, "Phase-Blend (B): 100 %")
  ButtonGadget(#BtnPlay, 725, 15, 80, 30, "Play")
  CanvasGadget(#CanvasWave, 15, 60, 790, 345, #PB_Canvas_Keyboard)

  DSPlot::InitTheme(@gTheme, DSPlot::#THEME_STUDIO_DARK)
  DSPlot::InitContext(@gCtx, #CanvasWave, #True, #True)
  InitDefaultTestSignals()
  gWorkerThread = CreateThread(@SwapWorkerThread(), 0)

  Repeat
    Select WaitWindowEvent()
      Case #PB_Event_CloseWindow : Break
      Case #PB_Event_Gadget
        Select EventGadget()
          Case #BtnLoadA   : LoadWavSlot(#True)
          Case #BtnLoadB   : LoadWavSlot(#False)
          Case #TrackBlend
            gForceBlend = GetGadgetState(#TrackBlend) : gNeedsUpdate = #True
            SetGadgetText(#TxtBlend, "Phase-Blend (B): " + Str(gForceBlend) + " %")
            If EventType() = #PB_EventType_LeftButtonUp : RedrawPlot() : EndIf
          Case #BtnPlay
            If gIsPlaying = #False
              If AudioIO::Init(gSR, 1, 16) And AudioIO::StartPlay(@SwapPlayCallback()) : gIsPlaying = #True : SetGadgetText(#BtnPlay, "Stop") : EndIf
            Else
              AudioIO::StopPlay() : gIsPlaying = #False : SetGadgetText(#BtnPlay, "Play")
            EndIf
          Case #CanvasWave
            If DSPlot::HandleEvent(@gCtx, EventType(), @gTheme) : RedrawPlot() : EndIf
        EndSelect
    EndSelect
  ForEver

  gWorkerQuit = #True : If gWorkerThread : WaitThread(gWorkerThread) : EndIf
  AudioIO::Release() : DSPlot::FreeContext(@gCtx)
EndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 47
; FirstLine = 43
; Folding = --
; Optimizer
; EnableThread
; EnableXP
; DPIAware
; CPU = 5
; Compiler = PureBasic 6.30 (Windows - x64)