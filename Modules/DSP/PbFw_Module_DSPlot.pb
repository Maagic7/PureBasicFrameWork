; ===========================================================================
;  FILE : PbFw_Module_DSPlot.pb (PART 1 / 3)
;  NAME : Module DSPlot [DSPlot::]
;  DESC : Interactive Digital Signal Processing Visualization Module.
;         Renders time-domain waveforms, FFT spectra (dBFS), STFT
;         spectrograms, multi-channel curves, XY scopes, and level meters
;         onto PureBasic CanvasGadgets with built-in Offscreen-Buffering,
;         Crosshair Readout, MouseWheel Zoom, and Drag-Panning.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  0.3 developer Version
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All (Windows, Linux, macOS)
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog:
;  2026/11/28 S.Maag : added some more Plots
;}
;{ TODO:
;}
; ===========================================================================

;- --------------------------------------------------------------------------
;- Include Files
;  --------------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "..\Math\PbFw_Module_Complex.pb"
XIncludeFile "PbFw_Module_DSP.pb"

DeclareModule DSPlot
  EnableExplicit

  ;- ------------------------------------------------------------------------
  ;- CONSTANTS & STRUCTURES
  ;- ------------------------------------------------------------------------

  #MAX_TRACES = 8

  Enumeration EThemePreset
    #THEME_STUDIO_DARK = 0
    #THEME_SCOPE_GREEN
    #THEME_PRINT_LIGHT
  EndEnumeration

  Enumeration EFreqScale
    #SCALE_LINEAR = 0
    #SCALE_LOGARITHMIC
  EndEnumeration

  Enumeration EColorMap
    #COLORMAP_INFERNO = 0
    #COLORMAP_VIRIDIS
    #COLORMAP_THERMAL
  EndEnumeration

  Enumeration EPlotMode
    #MODE_NONE = 0
    #MODE_WAVEFORM
    #MODE_SPECTRUM
    #MODE_SPECTROGRAM
    #MODE_CURVES
    #MODE_XY
    #MODE_METER
    #MODE_PHASE
    #MODE_GROUPDELAY

  EndEnumeration

  Structure TDSPlotTheme
    BgColor.i                  ; Plot background RGB color
    GridMajorColor.i           ; Major grid lines RGB color
    GridMinorColor.i           ; Minor grid lines RGB color
    AxisColor.i                ; Zero-line and border RGB color
    TextColor.i                ; Labels and axis units RGB color
    RefColor.i                 ; Reference / target curve RGB color
    TraceColor.i[#MAX_TRACES]  ; Palette for up to 8 signal traces
    PadLeft.i                  ; Left margin in pixels (for Y-axis labels)
    PadRight.i                 ; Right margin in pixels
    PadTop.i                   ; Top margin in pixels (for title)
    PadBottom.i                ; Bottom margin in pixels (for X-axis labels)
    ShowGrid.i                 ; #True / #False
    ShowLabels.i               ; #True / #False
  EndStructure

  Structure TDSPlot
    CanvasId.i          ; Bound PureBasic CanvasGadget ID
    BackImage.i         ; Internal offscreen buffer for flicker-free crosshair/overlays
    PlotMode.i          ; Active plot type (#MODE_WAVEFORM, #MODE_SPECTRUM, etc.)
    FreqScale.i         ; #SCALE_LINEAR or #SCALE_LOGARITHMIC
    XMin.d              ; Logical X-axis start (e.g., 0.0 ms or 0.0 Hz)
    XMax.d              ; Logical X-axis end (e.g., duration ms or Nyquist Hz)
    YMin.d              ; Logical Y-axis bottom (e.g., -1.0 or -90.0 dBFS)
    YMax.d              ; Logical Y-axis top (e.g., +1.0 or 0.0 dBFS)
    XUnit.s             ; Unit label for crosshair readout (e.g., "ms", "Hz", "")
    YUnit.s             ; Unit label for crosshair readout (e.g., "", "dBFS")
    ZoomX.d             ; Horizontal zoom factor (1.0 = 100%, >1.0 = zoomed in)
    PanX.d              ; Normalized horizontal pan offset [0.0 .. 1.0 - 1/ZoomX]
    ZoomY.d             ; Vertical zoom factor (1.0 = 100%, >1.0 = zoomed in)
    PanY.d              ; Normalized vertical pan offset [0.0 .. 1.0 - 1/ZoomY]
    IsDragging.i        ; #True while left mouse button is held for panning
    DragStartX.i        ; Mouse X coordinate when drag started
    DragStartY.i        ; Mouse Y coordinate when drag started
    DragStartPan.d      ; PanX value when drag started
    DragStartPanY.d     ; PanY value when drag started
    EnableCrosshair.i   ; #True to show live measurement crosshair on MouseMove
    EnableZoomPan.i     ; #True to allow MouseWheel zoom and Left-Drag panning
    CachedColorMap.i        ; Last cached ColorMap ID (-1 = uninitialized)
    ColorLUT.l[256]         ; Precomputed 24/32-bit colors in native buffer byte order
    EnablePeakHold.i        ; #True to track and render peak-hold envelope
    PeakDecayDB.d           ; Decay per frame in dB (0.0 = infinite hold, e.g. 0.25 = slow fall)
    Array PeakHoldDB.d(0)   ; Internal per-bin peak-hold dBFS buffer

  EndStructure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC FUNCTIONS
  ;- ------------------------------------------------------------------------

  ; Initializes a TDSPlotTheme structure with a built-in studio color preset
  Declare   InitTheme(*Theme.TDSPlotTheme, Preset.i = #THEME_STUDIO_DARK)

  ; Binds a TDSPlotContext to a CanvasGadget and resets zoom/pan state
  Declare.i InitContext(*Ctx.TDSPlot, CanvasId.i, EnableCrosshair.i = #True, EnableZoomPan.i = #True)

  ; Frees internal offscreen image resources of a TDSPlotContext
  Declare   FreeContext(*Ctx.TDSPlot)

  ; Processes CanvasGadget events (MouseMove, MouseLeave, MouseWheel, Drag, DoubleClick)
  ; Returns #True if the view changed (zoom/pan) and the caller should redraw the data
  Declare.i HandleEvent(*Ctx.TDSPlot, EventType.i, *Theme.TDSPlotTheme)

  ; Renders a time-domain waveform using DAW-style per-pixel Min/Max peak decimation
  Declare.i DrawWaveform(*Ctx.TDSPlot, Array Buffer.d(1), SampleRate.d, *Theme.TDSPlotTheme, Title.s = "")

  ; Renders a complex FFT spectrum in dBFS with optional vertical frequency markers
  Declare.i DrawSpectrum(*Ctx.TDSPlot, Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Array MarkerHz.d(1), Title.s = "", FreqScale.i = #SCALE_LINEAR, MinDB.d = -90.0, MaxDB.d = 0.0)
  
  ; Renders a split-array FFT spectrum in dBFS with optional vertical frequency markers
  Declare.i DrawSpectrumSplit(*Ctx.TDSPlot, Array Real.d(1), Array Imag.d(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Array MarkerHz.d(1), Title.s = "", FreqScale.i = #SCALE_LINEAR, MinDB.d = -90.0, MaxDB.d = 0.0)

  ; Renders a 2D STFT magnitude matrix [Frame, Bin] as a color-mapped spectrogram
  Declare.i DrawSpectrogram(*Ctx.TDSPlot, Array STFTMag.d(2), SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", ColorMap.i = #COLORMAP_INFERNO, MinDB.d = -85.0, MaxDB.d = 0.0)
  
  Declare.i DrawSpectrogramFlat(*Ctx.TDSPlot, Array STFTMagFlat.d(1), NumBins.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", ColorMap.i = #COLORMAP_INFERNO, MinDB.d = -85.0, MaxDB.d = 0.0)
  ; Renders a DSP::TSTFTData structure as a time-frequency spectrogram heatmap
  Declare.i DrawSpectrogramData(*Ctx.TDSPlot, *STFT.DSP::TSTFTData, *Theme.TDSPlotTheme, Title.s = "", ColorMap.i = #COLORMAP_INFERNO, FreqScale.i = #SCALE_LINEAR, MinDB.d = -85.0, MaxDB.d = 0.0, ShowColorBar.i = #True)

  ; Renders multi-channel 2D curves [Channel, Frame] with optional reference curves
  Declare.i DrawCurves(*Ctx.TDSPlot, Array Curves.d(2), Array RefCurves.d(2), *Theme.TDSPlotTheme, Title.s = "", MinY.d = -1.2, MaxY.d = 1.2, HasRef.i = #False)

  ; Renders a 2D XY scatter/trajectory plot (e.g., stereo phase Lissajous or vowel space)
  Declare.i DrawXY(*Ctx.TDSPlot, Array X.d(1), Array Y.d(1), PointCount.i, *Theme.TDSPlotTheme, Title.s = "", RangeMin.d = -1.0, RangeMax.d = 1.0, ConnectLines.i = #True)
  
  ; Renders wrapped or unwrapped FFT phase response in degrees (-180..+180 or continuous)
  Declare.i DrawPhase(*Ctx.TDSPlot, Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, Unwrap.i = #False, MinDeg.d = -180.0, MaxDeg.d = 180.0)
  ; Renders wrapped or unwrapped split-array FFT phase response in degrees
  Declare.i DrawPhaseSplit(*Ctx.TDSPlot, Array Real.d(1), Array Imag.d(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, Unwrap.i = #False, MinDeg.d = -180.0, MaxDeg.d = 180.0)

  ; Renders group delay in milliseconds (-dPhi/dOmega) derived from unwrapped FFT phase
  Declare.i DrawGroupDelay(*Ctx.TDSPlot, Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, MinMs.d = 0.0, MaxMs.d = 20.0)
  ; Renders group delay in milliseconds (-dPhi/dOmega) from split-array FFT phase
  Declare.i DrawGroupDelaySplit(*Ctx.TDSPlot, Array Real.d(1), Array Imag.d(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, MinMs.d = 0.0, MaxMs.d = 20.0)

  ; Renders a vertical or horizontal studio dBFS Peak/RMS meter with Clipping LED
  Declare.i DrawLevelMeter(*Ctx.TDSPlot, RmsLinear.d, PeakLinear.d, PeakHoldLinear.d, *Theme.TDSPlotTheme, Vertical.i = #True)
  
  Declare ResetPeakHold(*Ctx.TDSPlot)

EndDeclareModule

; ===========================================================================
;  FILE : PbFw_Module_DSPlot.pb (PART 2 / 3)
;  DESC : Offscreen Buffering, Interactive Event Loop (Zoom/Pan/Crosshair)
;         & Theme Presets
; ===========================================================================

Module DSPlot
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)

  ;- ------------------------------------------------------------------------
  ;- PRIVATE HELPERS
  ;- ------------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: _EvalColorMap
  ; DESC: Maps a normalized intensity value [0.0 .. 1.0] to an RGB studio color.
  ; VAR(NormVal.d) : Normalized magnitude [0.0 .. 1.0]
  ; VAR(ColorMap.i) : Color palette selector (#COLORMAP_INFERNO, etc.)
  ; RET.i : PureBasic 24-bit RGB color value
  ; ============================================================================
  Procedure.i _EvalColorMap(NormVal.d, ColorMap.i)
    Protected r.i, g.i, b.i, t.d
    If NormVal <= 0.0 : ProcedureReturn RGB(5, 5, 10) : EndIf
    If NormVal > 1.0 : NormVal = 1.0 : EndIf

    Select ColorMap
      Case #COLORMAP_VIRIDIS
        r = Int(255.0 * Pow(NormVal, 1.8))
        g = Int(255.0 * Sin(NormVal * #PI * 0.65))
        b = Int(255.0 * (0.55 + 0.45 * Cos(NormVal * #PI)))
      Case #COLORMAP_THERMAL
        If NormVal < 0.33
          t = NormVal / 0.33 : r = 0 : g = Int(80.0 * t) : b = Int(220.0 * t)
        ElseIf NormVal < 0.66
          t = (NormVal - 0.33) / 0.33 : r = 0 : g = Int(80.0 + 175.0 * t) : b = Int(220.0 - 40.0 * t)
        Else
          t = (NormVal - 0.66) / 0.34 : r = Int(255.0 * t) : g = 255 : b = Int(180.0 + 75.0 * t)
        EndIf
      Default ; #COLORMAP_INFERNO
        If NormVal < 0.35
          t = NormVal / 0.35 : r = Int(120.0 * t) : g = Int(15.0 * t) : b = Int(145.0 * t)
        ElseIf NormVal < 0.75
          t = (NormVal - 0.35) / 0.40 : r = Int(120.0 + 135.0 * t) : g = Int(15.0 + 115.0 * t) : b = Int(145.0 * (1.0 - t))
        Else
          t = (NormVal - 0.75) / 0.25 : r = 255 : g = Int(130.0 + 125.0 * t) : b = Int(210.0 * t)
        EndIf
    EndSelect
    If r < 0 : r = 0 : ElseIf r > 255 : r = 255 : EndIf
    If g < 0 : g = 0 : ElseIf g > 255 : g = 255 : EndIf
    If b < 0 : b = 0 : ElseIf b > 255 : b = 255 : EndIf
    ProcedureReturn RGB(r, g, b)
  EndProcedure
  
  ; ============================================================================
  ; NAME: _UpdateColorLUT
  ; DESC: Precomputes a 256-entry color lookup table in the native pixel byte
  ; DESC: order of the active DrawingBuffer() whenever the colormap changes.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(ColorMap.i) : Active colormap constant (#COLORMAP_INFERNO, etc.)
  ; VAR(PixelFormat.i) : Result of DrawingBufferPixelFormat()
  ; RET : None
  ; ============================================================================
  Procedure _UpdateColorLUT(*Ctx.TDSPlot, ColorMap.i, PixelFormat.i)
    If *Ctx\CachedColorMap = ColorMap : ProcedureReturn : EndIf
    Protected i.i, c.i, isBGR.i = Bool(PixelFormat & (#PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR))
    For i = 0 To 255
      c = _EvalColorMap(i / 255.0, ColorMap)
      If isBGR
        *Ctx\ColorLUT[i] = ((c & $FF) << 16) | (c & $FF00) | ((c >> 16) & $FF)
      Else
        *Ctx\ColorLUT[i] = c
      EndIf
    Next
    *Ctx\CachedColorMap = ColorMap
  EndProcedure

  ; ============================================================================
  ; NAME: _BeginOffscreen
  ; DESC: Ensures the context's internal BackImage matches the CanvasGadget size
  ; DESC: and starts 2D drawing onto the offscreen buffer.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(*OutW.Integer) : Pointer receiving canvas width in pixels
  ; VAR(*OutH.Integer) : Pointer receiving canvas height in pixels
  ; RET.i : #True if offscreen drawing started, #False otherwise
  ; ============================================================================
  Procedure.i _BeginOffscreen(*Ctx.TDSPlot, *OutW.Integer, *OutH.Integer)
    If *Ctx = 0 Or IsGadget(*Ctx\CanvasId) = 0 : ProcedureReturn #False : EndIf
    *OutW\i = GadgetWidth(*Ctx\CanvasId)
    *OutH\i = GadgetHeight(*Ctx\CanvasId)
    If *OutW\i < 30 Or *OutH\i < 24 : ProcedureReturn #False : EndIf

    If IsImage(*Ctx\BackImage)
      If ImageWidth(*Ctx\BackImage) <> *OutW\i Or ImageHeight(*Ctx\BackImage) <> *OutH\i
        FreeImage(*Ctx\BackImage)
        *Ctx\BackImage = 0
      EndIf
    EndIf

    If *Ctx\BackImage = 0
      *Ctx\BackImage = CreateImage(#PB_Any, *OutW\i, *OutH\i, 24)
    EndIf

    If IsImage(*Ctx\BackImage) = 0 : ProcedureReturn #False : EndIf
    ProcedureReturn Bool(StartDrawing(ImageOutput(*Ctx\BackImage)) <> 0)
  EndProcedure

  ; ============================================================================
  ; NAME: _PresentToCanvas
  ; DESC: Blits the finished offscreen BackImage onto the bound CanvasGadget
  ; DESC: and optionally overlays the interactive 2D measurement crosshair.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active color and margin theme
  ; VAR(MouseX.i) : Current cursor X position (-1 if hidden)
  ; VAR(MouseY.i) : Current cursor Y position (-1 if hidden)
  ; RET : None
  ; ============================================================================
  Procedure _PresentToCanvas(*Ctx.TDSPlot, *Theme.TDSPlotTheme, MouseX.i = -1, MouseY.i = -1)
    If *Ctx = 0 Or IsGadget(*Ctx\CanvasId) = 0 Or IsImage(*Ctx\BackImage) = 0 : ProcedureReturn : EndIf
    If StartDrawing(CanvasOutput(*Ctx\CanvasId)) = 0 : ProcedureReturn : EndIf

    DrawImage(ImageID(*Ctx\BackImage), 0, 0)

    If *Theme And *Ctx\EnableCrosshair And MouseX >= 0 And MouseY >= 0
      Protected W.i = GadgetWidth(*Ctx\CanvasId), H.i = GadgetHeight(*Ctx\CanvasId)
      Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
      Protected pR.i = W - *Theme\PadRight, pB.i = H - *Theme\PadBottom
      Protected pW.i = pR - pL, pH.i = pB - pT

      If MouseX >= pL And MouseX <= pR And MouseY >= pT And MouseY <= pB And pW > 0 And pH > 0
        Line(MouseX, pT, 1, pH, *Theme\TextColor)
        Line(pL, MouseY, pW, 1, *Theme\TextColor)

        ; Map pixel position to logical X/Y coordinates (respecting 2D zoom & pan)
        Protected normX.d = (MouseX - pL) / pW
        Protected normY.d = 1.0 - ((MouseY - pT) / pH)
        Protected visSpanX.d  = (*Ctx\XMax - *Ctx\XMin) / *Ctx\ZoomX
        Protected visStartX.d = *Ctx\XMin + *Ctx\PanX * (*Ctx\XMax - *Ctx\XMin)
        Protected visSpanY.d  = (*Ctx\YMax - *Ctx\YMin) / *Ctx\ZoomY
        Protected visStartY.d = *Ctx\YMin + *Ctx\PanY * (*Ctx\YMax - *Ctx\YMin)
        Protected valX.d, valY.d, readout.s

        Protected logMin.d, logMax.d, logSpan.d, visLogStart.d, visLogSpan.d

        If *Ctx\PlotMode = #MODE_SPECTRUM And *Ctx\FreqScale = #SCALE_LOGARITHMIC And *Ctx\XMax > 20.0
          logMin      = Log10(20.0) : logMax = Log10(*Ctx\XMax) : logSpan = logMax - logMin
          visLogStart = logMin + *Ctx\PanX * logSpan
          visLogSpan  = logSpan / *Ctx\ZoomX
          valX        = Pow(10.0, visLogStart + normX * visLogSpan)
        Else
          valX = visStartX + normX * visSpanX
        EndIf

        If *Ctx\PlotMode = #MODE_SPECTROGRAM And *Ctx\FreqScale = #SCALE_LOGARITHMIC And *Ctx\YMax > 20.0
          logMin      = Log10(20.0) : logMax = Log10(*Ctx\YMax) : logSpan = logMax - logMin
          visLogStart = logMin + *Ctx\PanY * logSpan
          visLogSpan  = logSpan / *Ctx\ZoomY
          valY        = Pow(10.0, visLogStart + normY * visLogSpan)
        Else
          valY = visStartY + normY * visSpanY
        EndIf
        readout = StrD(valX, 1) + *Ctx\XUnit + " | " + StrD(valY, 1) + *Ctx\YUnit

        Protected tw.i = TextWidth(readout) + 10, th.i = TextHeight(readout) + 6
        Protected bx.i = MouseX + 8, by.i = MouseY - th - 6
        If bx + tw > pR : bx = MouseX - tw - 8 : EndIf
        If by < pT : by = MouseY + 8 : EndIf

        Box(bx, by, tw, th, *Theme\BgColor)
        DrawingMode(#PB_2DDrawing_Outlined)
        Box(bx, by, tw, th, *Theme\AxisColor)
        DrawingMode(#PB_2DDrawing_Transparent)
        DrawText(bx + 5, by + 3, readout, *Theme\TextColor)
      EndIf
    EndIf

    StopDrawing()
  EndProcedure

  ; ============================================================================
  ; NAME: _DrawGridAndFrame
  ; DESC: Clears offscreen background, draws grid lines, frame, and title.
  ; VAR(W.i) : Canvas width in pixels
  ; VAR(H.i) : Canvas height in pixels
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active color and margin theme
  ; VAR(Title.s) : Optional header text rendered above the plot area
  ; RET : None
  ; ============================================================================
  Procedure _DrawGridAndFrame(W.i, H.i, *Theme.TDSPlotTheme, Title.s)
    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected i.i, gx.i, gy.i

    Box(0, 0, W, H, *Theme\BgColor)
    If pW <= 10 Or pH <= 10 : ProcedureReturn : EndIf

    If *Theme\ShowGrid
      For i = 1 To 7
        gx = pL + (i * pW) / 8
        Line(gx, pT, 1, pH, *Theme\GridMinorColor)
      Next
      For i = 1 To 3
        gy = pT + (i * pH) / 4
        Line(pL, gy, pW, 1, *Theme\GridMajorColor)
      Next
    EndIf

    DrawingMode(#PB_2DDrawing_Outlined)
    Box(pL, pT, pW, pH, *Theme\AxisColor)
    DrawingMode(#PB_2DDrawing_Transparent)

    If Title <> "" And *Theme\ShowLabels
      DrawText(pL + 4, 3, Title, *Theme\TextColor)
    EndIf
  EndProcedure
  
  ; ============================================================================
  ; NAME: _DrawColorBar
  ; DESC: Draws a vertical dBFS color scale legend to the right of a spectrogram.
  ; VAR(X.i) : Left X coordinate of the colorbar
  ; VAR(Y.i) : Top Y coordinate of the colorbar
  ; VAR(W.i) : Width of the color gradient strip in pixels
  ; VAR(H.i) : Height of the color gradient strip in pixels
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(ColorMap.i) : Active colormap constant
  ; VAR(MinDB.d) : Bottom dBFS floor value
  ; VAR(MaxDB.d) : Top dBFS ceiling value
  ; RET : None
  ; ============================================================================
  Procedure _DrawColorBar(X.i, Y.i, W.i, H.i, *Theme.TDSPlotTheme, ColorMap.i, MinDB.d, MaxDB.d)
    If W < 4 Or H < 20 : ProcedureReturn : EndIf
    Protected py.i, normVal.d
    For py = 0 To H - 1
      normVal = 1.0 - (py / (H - 1.0))
      Line(X, Y + py, W, 1, _EvalColorMap(normVal, ColorMap))
    Next
    DrawingMode(#PB_2DDrawing_Outlined)
    Box(X, Y, W, H, *Theme\AxisColor)
    DrawingMode(#PB_2DDrawing_Transparent)
    If *Theme\ShowLabels
      DrawText(X + W + 4, Y, StrD(MaxDB, 0) + "dB", *Theme\TextColor)
      DrawText(X + W + 4, Y + H - 14, StrD(MinDB, 0) + "dB", *Theme\TextColor)
    EndIf
  EndProcedure
  
  ; ============================================================================
  ; NAME: _DrawSpectrumMarkers
  ; DESC: Renders vertical frequency markers respecting linear or logarithmic
  ; DESC: X-axis zoom and pan windows.
  ; ============================================================================
  Procedure _DrawSpectrumMarkers(*Ctx.TDSPlot, *Theme.TDSPlotTheme, Array MarkerHz.d(1), pL.i, pT.i, pW.i, pH.i, nyquist.d)
    Protected mCount.i = ArraySize(MarkerHz()), m.i, mx.i, normPos.d
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX
    Protected visStart.d = *Ctx\PanX * nyquist, visSpan.d = nyquist / *Ctx\ZoomX

    For m = 0 To mCount
      If MarkerHz(m) > 20.0 And MarkerHz(m) < nyquist
        If *Ctx\FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0
          normPos = (Log10(MarkerHz(m)) - visLogStart) / visLogSpan
        Else
          normPos = (MarkerHz(m) - visStart) / visSpan
        EndIf
        If normPos >= 0.0 And normPos <= 1.0
          mx = pL + Int(normPos * pW)
          Line(mx, pT, 1, pH, *Theme\TraceColor[(m + 1) % #MAX_TRACES])
        EndIf
      EndIf
    Next
  EndProcedure
 
  ; ============================================================================
  ; NAME: _RenderPeakHoldTrace
  ; DESC: Updates the per-bin peak-hold dBFS buffer with optional decay and
  ; DESC: renders the peak-hold envelope curve onto the active offscreen buffer.
  ; ============================================================================
  Procedure _RenderPeakHoldTrace(*Ctx.TDSPlot, Array CurDB.d(1), halfBins.i, nyquist.d, *Theme.TDSPlotTheme, pL.i, pT.i, pW.i, pH.i, visMinDB.d, visSpanY.d)
    If *Ctx\EnablePeakHold = 0 : ProcedureReturn : EndIf
    Protected i.i
    If ArraySize(*Ctx\PeakHoldDB()) <> halfBins - 1
      Dim *Ctx\PeakHoldDB(halfBins - 1)
      For i = 0 To halfBins - 1 : *Ctx\PeakHoldDB(i) = -200.0 : Next
    EndIf

    For i = 1 To halfBins - 1
      If *Ctx\PeakDecayDB > 0.0 : *Ctx\PeakHoldDB(i) - *Ctx\PeakDecayDB : EndIf
      If CurDB(i) > *Ctx\PeakHoldDB(i) : *Ctx\PeakHoldDB(i) = CurDB(i) : EndIf
    Next

    Protected visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX
    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, normY.d

    For x = 0 To pW - 1
      If *Ctx\FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0
        freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else
        freq = visStart + (x / (pW - 1.0)) * visSpan
      EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins : bin = halfBins - 1 : EndIf

      normY = (*Ctx\PeakHoldDB(bin) - visMinDB) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 : LineXY(pL + prevX, prevY, pL + x, py, *Theme\RefColor) : EndIf
      prevX = x : prevY = py
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: _ComputePhaseRad
  ; DESC: Extracts wrapped or unwrapped phase in radians from a complex FFT array.
  ; ============================================================================
  Procedure _ComputePhaseRad(Array Z.Complex::TComplex(1), halfBins.i, Unwrap.i, Array OutRad.d(1))
    Dim OutRad(halfBins - 1)
    Protected i.i, p.d, prevP.d = 0.0, offset.d = 0.0, diff.d
    For i = 0 To halfBins - 1
      p = ATan2(Z(i)\im, Z(i)\re)
      If Unwrap And i > 0
        diff = p - prevP
        While diff > #PI  : offset - (2.0 * #PI) : diff - (2.0 * #PI) : Wend
        While diff < -#PI : offset + (2.0 * #PI) : diff + (2.0 * #PI) : Wend
      EndIf
      prevP = p
      OutRad(i) = p + offset
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: _ComputePhaseRadSplit
  ; DESC: Extracts wrapped or unwrapped phase in radians from split Real/Imag arrays.
  ; ============================================================================
  Procedure _ComputePhaseRadSplit(Array Real.d(1), Array Imag.d(1), halfBins.i, Unwrap.i, Array OutRad.d(1))
    Dim OutRad(halfBins - 1)
    Protected i.i, p.d, prevP.d = 0.0, offset.d = 0.0, diff.d
    For i = 0 To halfBins - 1
      p = ATan2(Imag(i), Real(i))
      If Unwrap And i > 0
        diff = p - prevP
        While diff > #PI  : offset - (2.0 * #PI) : diff - (2.0 * #PI) : Wend
        While diff < -#PI : offset + (2.0 * #PI) : diff + (2.0 * #PI) : Wend
      EndIf
      prevP = p
      OutRad(i) = p + offset
    Next
  EndProcedure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC CONTEXT & EVENT MANAGEMENT
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: InitTheme
  ; DESC: Initializes a TDSPlotTheme structure with a built-in studio color preset.
  ; VAR(*Theme.TDSPlotTheme) : Pointer to theme structure to initialize
  ; VAR(Preset.i) : Theme constant (#THEME_STUDIO_DARK, #THEME_SCOPE_GREEN, #THEME_PRINT_LIGHT)
  ; RET : None
  ; ============================================================================
  Procedure InitTheme(*Theme.TDSPlotTheme, Preset.i = #THEME_STUDIO_DARK)
    If *Theme = 0 : ProcedureReturn : EndIf
    *Theme\PadLeft = 44 : *Theme\PadRight = 12 : *Theme\PadTop = 22 : *Theme\PadBottom = 22
    *Theme\ShowGrid = #True : *Theme\ShowLabels = #True

    Select Preset
      Case #THEME_SCOPE_GREEN
        *Theme\BgColor = RGB(8, 18, 12) : *Theme\GridMajorColor = RGB(22, 54, 34)
        *Theme\GridMinorColor = RGB(14, 36, 22) : *Theme\AxisColor = RGB(45, 110, 68)
        *Theme\TextColor = RGB(120, 235, 155) : *Theme\RefColor = RGB(65, 130, 85)
        *Theme\TraceColor[0] = RGB(60, 255, 130) : *Theme\TraceColor[1] = RGB(180, 255, 90)
        *Theme\TraceColor[2] = RGB(80, 220, 210) : *Theme\TraceColor[3] = RGB(240, 240, 120)
      Case #THEME_PRINT_LIGHT
        *Theme\BgColor = RGB(250, 251, 253) : *Theme\GridMajorColor = RGB(210, 216, 224)
        *Theme\GridMinorColor = RGB(232, 236, 242) : *Theme\AxisColor = RGB(120, 130, 145)
        *Theme\TextColor = RGB(35, 42, 52) : *Theme\RefColor = RGB(165, 175, 190)
        *Theme\TraceColor[0] = RGB(0, 102, 204) : *Theme\TraceColor[1] = RGB(215, 65, 45)
        *Theme\TraceColor[2] = RGB(25, 145, 75) : *Theme\TraceColor[3] = RGB(145, 60, 185)
      Default
        *Theme\BgColor = RGB(16, 19, 25) : *Theme\GridMajorColor = RGB(42, 48, 60)
        *Theme\GridMinorColor = RGB(28, 33, 42) : *Theme\AxisColor = RGB(75, 85, 105)
        *Theme\TextColor = RGB(195, 205, 220) : *Theme\RefColor = RGB(95, 105, 125)
        *Theme\TraceColor[0] = RGB(65, 185, 255) : *Theme\TraceColor[1] = RGB(255, 115, 85)
        *Theme\TraceColor[2] = RGB(85, 230, 145) : *Theme\TraceColor[3] = RGB(245, 200, 75)
    EndSelect
    *Theme\TraceColor[4] = RGB(220, 110, 245) : *Theme\TraceColor[5] = RGB(90, 235, 225)
    *Theme\TraceColor[6] = RGB(255, 160, 65)  : *Theme\TraceColor[7] = RGB(170, 185, 255)
  EndProcedure

  ; ============================================================================
  ; NAME: InitContext
  ; DESC: Binds a TDSPlotContext to a CanvasGadget and initializes 2D zoom/pan state.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to plot context structure
  ; VAR(CanvasId.i) : PureBasic CanvasGadget ID
  ; VAR(EnableCrosshair.i) : #True to enable interactive mouse crosshair readout
  ; VAR(EnableZoomPan.i) : #True to enable MouseWheel zoom and Left-Drag panning
  ; RET.i : #True if CanvasId is valid, #False otherwise
  ; ============================================================================
  Procedure.i InitContext(*Ctx.TDSPlot, CanvasId.i, EnableCrosshair.i = #True, EnableZoomPan.i = #True)
    If *Ctx = 0 Or IsGadget(CanvasId) = 0 : ProcedureReturn #False : EndIf
    *Ctx\CanvasId        = CanvasId
    *Ctx\BackImage       = 0
    *Ctx\PlotMode        = #MODE_NONE
    *Ctx\ZoomX           = 1.0
    *Ctx\PanX            = 0.0
    *Ctx\ZoomY           = 1.0
    *Ctx\PanY            = 0.0
    *Ctx\IsDragging      = #False
    *Ctx\EnableCrosshair = EnableCrosshair
    *Ctx\EnableZoomPan   = EnableZoomPan
    *Ctx\CachedColorMap = -1
    *Ctx\EnablePeakHold = #False
    *Ctx\PeakDecayDB    = 0.0    
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: FreeContext
  ; DESC: Releases internal offscreen image buffer and dynamic peak-hold array
  ; DESC: resources associated with a TDSPlotContext structure.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to plot context structure
  ; RET : None
  ; ============================================================================
  Procedure FreeContext(*Ctx.TDSPlot)
    If *Ctx = 0 : ProcedureReturn : EndIf
    If IsImage(*Ctx\BackImage)
      FreeImage(*Ctx\BackImage)
      *Ctx\BackImage = 0
    EndIf
    FreeArray(*Ctx\PeakHoldDB())
    *Ctx\CachedColorMap = -1
    *Ctx\PlotMode       = #MODE_NONE
  EndProcedure

  ; ============================================================================
  ; NAME: HandleEvent
  ; DESC: Handles CanvasGadget mouse events (MouseMove, MouseLeave, MouseWheel,
  ; DESC: Shift+MouseWheel for vertical zoom, LeftButtonDown/Up, DoubleClick).
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(EventType.i) : PureBasic EventType() value from the event loop
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; RET.i : #True if Zoom/Pan changed and caller should re-render the plot data
  ; ============================================================================
  Procedure.i HandleEvent(*Ctx.TDSPlot, EventType.i, *Theme.TDSPlotTheme)
    If *Ctx = 0 Or *Theme = 0 Or IsGadget(*Ctx\CanvasId) = 0 : ProcedureReturn #False : EndIf
    Protected mx.i = GetGadgetAttribute(*Ctx\CanvasId, #PB_Canvas_MouseX)
    Protected my.i = GetGadgetAttribute(*Ctx\CanvasId, #PB_Canvas_MouseY)
    Protected pW.i = GadgetWidth(*Ctx\CanvasId) - *Theme\PadLeft - *Theme\PadRight
    Protected pH.i = GadgetHeight(*Ctx\CanvasId) - *Theme\PadTop - *Theme\PadBottom
    Protected wheel.i, modifiers.i, maxPan.d, normMouse.d, oldSpan.d, newSpan.d

    Select EventType
       Case #PB_EventType_MouseEnter
        SetActiveGadget(*Ctx\CanvasId)

      Case #PB_EventType_MouseLeave
        *Ctx\IsDragging = #False
        _PresentToCanvas(*Ctx, *Theme, -1, -1)

      Case #PB_EventType_LeftButtonDown
        If *Ctx\EnableZoomPan And (*Ctx\ZoomX > 1.0 Or *Ctx\ZoomY > 1.0)
          *Ctx\IsDragging    = #True
          *Ctx\DragStartX    = mx
          *Ctx\DragStartY    = my
          *Ctx\DragStartPan  = *Ctx\PanX
          *Ctx\DragStartPanY = *Ctx\PanY
        EndIf

      Case #PB_EventType_LeftButtonUp
        *Ctx\IsDragging = #False

      Case #PB_EventType_LeftDoubleClick
        If *Ctx\EnableZoomPan And (*Ctx\ZoomX <> 1.0 Or *Ctx\PanX <> 0.0 Or *Ctx\ZoomY <> 1.0 Or *Ctx\PanY <> 0.0)
          *Ctx\ZoomX = 1.0 : *Ctx\PanX = 0.0
          *Ctx\ZoomY = 1.0 : *Ctx\PanY = 0.0
          *Ctx\IsDragging = #False
          ProcedureReturn #True
        EndIf

      Case #PB_EventType_MouseWheel
        If *Ctx\EnableZoomPan
          wheel     = GetGadgetAttribute(*Ctx\CanvasId, #PB_Canvas_WheelDelta)
          modifiers = GetGadgetAttribute(*Ctx\CanvasId, #PB_Canvas_Modifiers)

          If (modifiers & #PB_Canvas_Shift) And pH > 0
            ; Vertical Zoom (Shift + MouseWheel)
            normMouse = 1.0 - ((my - *Theme\PadTop) / pH)
            If normMouse < 0.0 : normMouse = 0.0 : ElseIf normMouse > 1.0 : normMouse = 1.0 : EndIf
            oldSpan = 1.0 / *Ctx\ZoomY
            If wheel > 0 : *Ctx\ZoomY * 1.35 : Else : *Ctx\ZoomY / 1.35 : EndIf
            If *Ctx\ZoomY < 1.0 : *Ctx\ZoomY = 1.0 : ElseIf *Ctx\ZoomY > 64.0 : *Ctx\ZoomY = 64.0 : EndIf
            newSpan = 1.0 / *Ctx\ZoomY
            *Ctx\PanY + normMouse * (oldSpan - newSpan)
            maxPan = 1.0 - newSpan
            If *Ctx\PanY < 0.0 : *Ctx\PanY = 0.0 : ElseIf *Ctx\PanY > maxPan : *Ctx\PanY = maxPan : EndIf
            ProcedureReturn #True
          ElseIf pW > 0
            ; Horizontal Zoom (MouseWheel)
            normMouse = (mx - *Theme\PadLeft) / pW
            If normMouse < 0.0 : normMouse = 0.0 : ElseIf normMouse > 1.0 : normMouse = 1.0 : EndIf
            oldSpan = 1.0 / *Ctx\ZoomX
            If wheel > 0 : *Ctx\ZoomX * 1.35 : Else : *Ctx\ZoomX / 1.35 : EndIf
            If *Ctx\ZoomX < 1.0 : *Ctx\ZoomX = 1.0 : ElseIf *Ctx\ZoomX > 64.0 : *Ctx\ZoomX = 64.0 : EndIf
            newSpan = 1.0 / *Ctx\ZoomX
            *Ctx\PanX + normMouse * (oldSpan - newSpan)
            maxPan = 1.0 - newSpan
            If *Ctx\PanX < 0.0 : *Ctx\PanX = 0.0 : ElseIf *Ctx\PanX > maxPan : *Ctx\PanX = maxPan : EndIf
            ProcedureReturn #True
          EndIf
        EndIf

      Case #PB_EventType_MouseMove
        If *Ctx\IsDragging
          If pW > 0 And *Ctx\ZoomX > 1.0
            maxPan = 1.0 - (1.0 / *Ctx\ZoomX)
            *Ctx\PanX = *Ctx\DragStartPan - ((mx - *Ctx\DragStartX) / pW) * (1.0 / *Ctx\ZoomX)
            If *Ctx\PanX < 0.0 : *Ctx\PanX = 0.0 : ElseIf *Ctx\PanX > maxPan : *Ctx\PanX = maxPan : EndIf
          EndIf
          If pH > 0 And *Ctx\ZoomY > 1.0
            maxPan = 1.0 - (1.0 / *Ctx\ZoomY)
            *Ctx\PanY = *Ctx\DragStartPanY + ((my - *Ctx\DragStartY) / pH) * (1.0 / *Ctx\ZoomY)
            If *Ctx\PanY < 0.0 : *Ctx\PanY = 0.0 : ElseIf *Ctx\PanY > maxPan : *Ctx\PanY = maxPan : EndIf
          EndIf
          ProcedureReturn #True
        Else
          _PresentToCanvas(*Ctx, *Theme, mx, my)
        EndIf
        
      Case #PB_EventType_RightClick
          If *Ctx\PlotMode = #MODE_SPECTRUM And *Ctx\EnablePeakHold
            ResetPeakHold(*Ctx)
            ProcedureReturn #True           
          EndIf   
      EndSelect

    ProcedureReturn #False
  EndProcedure
  
  ; ============================================================================
  ; NAME: DrawWaveform
  ; DESC: High-speed DAW-style waveform renderer using DrawingBuffer(), adaptive
  ; DESC: peak decimation, and 2D Zoom/Pan (Time X & Amplitude Y).
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(Buffer.d(1)) : 1D mono audio buffer normalized to [-1.0 .. +1.0]
  ; VAR(SampleRate.d) : Sampling rate in Hz (used for millisecond axis labels)
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(Title.s) : Optional plot title
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawWaveform(*Ctx.TDSPlot, Array Buffer.d(1), SampleRate.d, *Theme.TDSPlotTheme, Title.s = "")
    Protected W.i, H.i, totalSamples.i = ArraySize(Buffer()) + 1
    If *Ctx = 0 Or *Theme = 0 Or totalSamples <= 1 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected startSample.i = Int(*Ctx\PanX * totalSamples)
    Protected visSamples.i  = Int(totalSamples / *Ctx\ZoomX)
    If visSamples < 2 : visSamples = 2 : EndIf
    If startSample + visSamples > totalSamples : startSample = totalSamples - visSamples : EndIf
    If startSample < 0 : startSample = 0 : EndIf

    *Ctx\PlotMode = #MODE_WAVEFORM : *Ctx\FreqScale = #SCALE_LINEAR
    *Ctx\XMin = 0.0 : *Ctx\XMax = (totalSamples / SampleRate) * 1000.0
    *Ctx\YMin = -1.0 : *Ctx\YMax = 1.0
    *Ctx\XUnit = " ms" : *Ctx\YUnit = ""
 
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom

    ; Compute visible vertical amplitude window [-1.0 .. +1.0] from ZoomY & PanY
    Protected visSpanY.d = 2.0 / *Ctx\ZoomY
    Protected visMinY.d  = -1.0 + *Ctx\PanY * 2.0
    Protected visMaxY.d  = visMinY + visSpanY
    Protected invSpanY.d = pH / visSpanY

    ; Draw zero line if 0.0 falls inside the visible Y window
    If visMinY <= 0.0 And visMaxY >= 0.0
      Protected zeroY.i = pT + pH - Int((0.0 - visMinY) * invSpanY)
      Line(pL, zeroY, pW, 1, *Theme\AxisColor)
    EndIf

    ; Direct DrawingBuffer() vertical peak bar rendering
    Protected *buf = DrawingBuffer(), pitch.i = DrawingBufferPitch(), fmt.i = DrawingBufferPixelFormat()
    Protected is32.i = Bool(fmt & (#PB_PixelFormat_32Bits_RGB | #PB_PixelFormat_32Bits_BGR))
    Protected flipY.i = Bool(fmt & #PB_PixelFormat_ReversedY)
    Protected bpp.i = 3 + is32, col.l = *Theme\TraceColor
    If fmt & (#PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR)
      col = ((col & $FF) << 16) | (col & $FF00) | ((col >> 16) & $FF)
    EndIf

    Protected x.i, y.i, s0.i, s1.i, s.i, stepS.i, yMin.i, yMax.i
    Protected minVal.d, maxVal.d, v.d, samplesPerPx.d = visSamples / pW
    Protected *dst.Ascii

    If *buf And pW > 0 And pH > 0
      For x = 0 To pW - 1
        s0 = startSample + Int(x * samplesPerPx)
        s1 = startSample + Int((x + 1) * samplesPerPx)
        If s1 <= s0 : s1 = s0 + 1 : EndIf
        If s1 > startSample + visSamples : s1 = startSample + visSamples : EndIf

        stepS = (s1 - s0) >> 8
        If stepS < 1 : stepS = 1 : EndIf

        minVal = 1.0 : maxVal = -1.0
        s = s0
        While s < s1
          v = Buffer(s)
          If v < minVal : minVal = v : EndIf
          If v > maxVal : maxVal = v : EndIf
          s + stepS
        Wend

        If maxVal >= visMinY And minVal <= visMaxY
          yMax = pT + pH - Int((maxVal - visMinY) * invSpanY)
          yMin = pT + pH - Int((minVal - visMinY) * invSpanY)
          If yMax < pT : yMax = pT : EndIf
          If yMin >= pT + pH : yMin = pT + pH - 1 : EndIf
          If yMin <= yMax : yMin = yMax + 1 : EndIf

          For y = yMax To yMin - 1
            If flipY : *dst = *buf + (H - 1 - y) * pitch + (pL + x) * bpp
            Else     : *dst = *buf + y * pitch + (pL + x) * bpp : EndIf
            PokeL(*dst, col)
          Next
        EndIf
      Next
    EndIf

    If *Theme\ShowLabels
      Protected dec.i = 1 : If *Ctx\ZoomY > 4.0 : dec = 2 : EndIf
      DrawText(4, pT, StrD(visMaxY, dec), *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinY, dec), *Theme\TextColor)
      If SampleRate > 0.0
        DrawText(pL + pW - 65, pT + pH + 4, StrD(((startSample + visSamples) / SampleRate) * 1000.0, 0) + " ms", *Theme\TextColor)
      EndIf
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: DrawSpectrum
  ; DESC: Renders a complex FFT magnitude spectrum in dBFS with linear or
  ; DESC: logarithmic frequency axis, 2D Zoom/Pan (Freq X & dBFS Y), and markers.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(Z.Complex::TComplex(1)) : Complex FFT spectrum array (size = FFTSize)
  ; VAR(FFTSize.i) : Total FFT size (power of 2)
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(MarkerHz.d(1)) : 1D array of frequencies in Hz to highlight
  ; VAR(Title.s) : Optional plot title
  ; VAR(FreqScale.i) : #SCALE_LINEAR or #SCALE_LOGARITHMIC
  ; VAR(MinDB.d) : Bottom dBFS floor (default -90.0 dB)
  ; VAR(MaxDB.d) : Top dBFS ceiling (default 0.0 dB)
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawSpectrum(*Ctx.TDSPlot, Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Array MarkerHz.d(1), Title.s = "", FreqScale.i = #SCALE_LINEAR, MinDB.d = -90.0, MaxDB.d = 0.0)
    Protected W.i, H.i, halfBins.i = FFTSize / 2
    If *Ctx = 0 Or *Theme = 0 Or halfBins < 4 Or SampleRate <= 0.0 Or MaxDB <= MinDB : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected nyquist.d = SampleRate * 0.5
    *Ctx\PlotMode = #MODE_SPECTRUM : *Ctx\FreqScale = FreqScale
    *Ctx\XMin = 0.0 : *Ctx\XMax = nyquist : *Ctx\YMin = MinDB : *Ctx\YMax = MaxDB
    *Ctx\XUnit = " Hz" : *Ctx\YUnit = " dBFS"
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight, pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected dbRange.d = MaxDB - MinDB, visSpanY.d = dbRange / *Ctx\ZoomY, visMinDB.d = MinDB + *Ctx\PanY * dbRange
    Protected invNorm.d = 2.0 / FFTSize, visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX

    Dim curDB.d(halfBins - 1)
    Protected i.i, mag.d
    For i = 1 To halfBins - 1
      mag = Sqr(Z(i)\re * Z(i)\re + Z(i)\im * Z(i)\im) * invNorm
      If mag < 1e-10 : mag = 1e-10 : EndIf
      curDB(i) = 20.0 * Log10(mag)
    Next

    _RenderPeakHoldTrace(*Ctx, curDB(), halfBins, nyquist, *Theme, pL, pT, pW, pH, visMinDB, visSpanY)

    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, normY.d, endFreq.d
    For x = 0 To pW - 1
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else : freq = visStart + (x / (pW - 1.0)) * visSpan : EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins : bin = halfBins - 1 : EndIf

      normY = (curDB(bin) - visMinDB) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 : LineXY(pL + prevX, prevY, pL + x, py, *Theme\TraceColor) : EndIf
      prevX = x : prevY = py
    Next

    _DrawSpectrumMarkers(*Ctx, *Theme, MarkerHz(), pL, pT, pW, pH, nyquist)
    If *Theme\ShowLabels
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : endFreq = Pow(10.0, visLogStart + visLogSpan)
      Else : endFreq = visStart + visSpan : EndIf
      DrawText(4, pT, StrD(visMinDB + visSpanY, 0) + "dB", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinDB, 0) + "dB", *Theme\TextColor)
      DrawText(pL + pW - 65, pT + pH + 4, StrD(endFreq / 1000.0, 1) + " kHz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: DrawSpectrumSplit
  ; DESC: Renders a split-array FFT magnitude spectrum in dBFS with linear or
  ; DESC: logarithmic frequency axis, 2D Zoom/Pan (Freq X & dBFS Y), and markers.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(Real.d(1)) : Real part array of the FFT spectrum (size = FFTSize)
  ; VAR(Imag.d(1)) : Imaginary part array of the FFT spectrum (size = FFTSize)
  ; VAR(FFTSize.i) : Total FFT size (power of 2)
  ; VAR(SampleRate.d) : Audio sampling frequency in Hz
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(MarkerHz.d(1)) : 1D array of frequencies in Hz to highlight
  ; VAR(Title.s) : Optional plot title
  ; VAR(FreqScale.i) : #SCALE_LINEAR or #SCALE_LOGARITHMIC
  ; VAR(MinDB.d) : Bottom dBFS floor (default -90.0 dB)
  ; VAR(MaxDB.d) : Top dBFS ceiling (default 0.0 dB)
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawSpectrumSplit(*Ctx.TDSPlot, Array Real.d(1), Array Imag.d(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Array MarkerHz.d(1), Title.s = "", FreqScale.i = #SCALE_LINEAR, MinDB.d = -90.0, MaxDB.d = 0.0)
    Protected W.i, H.i, halfBins.i = FFTSize / 2
    If *Ctx = 0 Or *Theme = 0 Or halfBins < 4 Or SampleRate <= 0.0 Or MaxDB <= MinDB : ProcedureReturn #False : EndIf
    If ArraySize(Real()) < halfBins - 1 Or ArraySize(Imag()) < halfBins - 1 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected nyquist.d = SampleRate * 0.5
    *Ctx\PlotMode = #MODE_SPECTRUM : *Ctx\FreqScale = FreqScale
    *Ctx\XMin = 0.0 : *Ctx\XMax = nyquist : *Ctx\YMin = MinDB : *Ctx\YMax = MaxDB
    *Ctx\XUnit = " Hz" : *Ctx\YUnit = " dBFS"
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight, pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected dbRange.d = MaxDB - MinDB, visSpanY.d = dbRange / *Ctx\ZoomY, visMinDB.d = MinDB + *Ctx\PanY * dbRange
    Protected invNorm.d = 2.0 / FFTSize, visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX

    Dim curDB.d(halfBins - 1)
    Protected i.i, mag.d
    For i = 1 To halfBins - 1
      mag = Sqr(Real(i) * Real(i) + Imag(i) * Imag(i)) * invNorm
      If mag < 1e-10 : mag = 1e-10 : EndIf
      curDB(i) = 20.0 * Log10(mag)
    Next

    _RenderPeakHoldTrace(*Ctx, curDB(), halfBins, nyquist, *Theme, pL, pT, pW, pH, visMinDB, visSpanY)

    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, normY.d, endFreq.d
    For x = 0 To pW - 1
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else : freq = visStart + (x / (pW - 1.0)) * visSpan : EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins : bin = halfBins - 1 : EndIf

      normY = (curDB(bin) - visMinDB) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 : LineXY(pL + prevX, prevY, pL + x, py, *Theme\TraceColor) : EndIf
      prevX = x : prevY = py
    Next

    _DrawSpectrumMarkers(*Ctx, *Theme, MarkerHz(), pL, pT, pW, pH, nyquist)
    If *Theme\ShowLabels
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : endFreq = Pow(10.0, visLogStart + visLogSpan)
      Else : endFreq = visStart + visSpan : EndIf
      DrawText(4, pT, StrD(visMinDB + visSpanY, 0) + "dB", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinDB, 0) + "dB", *Theme\TextColor)
      DrawText(pL + pW - 65, pT + pH + 4, StrD(endFreq / 1000.0, 1) + " kHz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: DrawSpectrogram
  ; DESC: Renders a 2D STFT linear magnitude matrix STFTMag(Frame, Bin) as a
  ; DESC: time-frequency dBFS heatmap with automatic pixel scaling.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(STFTMag.d(2)) : 2D linear magnitude matrix [0..NumFrames-1, 0..HalfBins-1]
  ; VAR(SampleRate.d) : Sampling frequency in Hz (for Nyquist frequency label)
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(Title.s) : Optional plot title
  ; VAR(ColorMap.i) : Palette constant (#COLORMAP_INFERNO, #COLORMAP_VIRIDIS, #COLORMAP_THERMAL)
  ; VAR(MinDB.d) : Noise floor cutoff in dBFS (default -85.0 dB)
  ; VAR(MaxDB.d) : Peak ceiling in dBFS (default 0.0 dB)
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawSpectrogram(*Ctx.TDSPlot, Array STFTMag.d(2), SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", ColorMap.i = #COLORMAP_INFERNO, MinDB.d = -85.0, MaxDB.d = 0.0)
    Protected W.i, H.i, numFrames.i = ArraySize(STFTMag(), 1) + 1, numBins.i = ArraySize(STFTMag(), 2) + 1
    If *Ctx = 0 Or *Theme = 0 Or numFrames <= 0 Or numBins <= 1 Or MaxDB <= MinDB : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    *Ctx\PlotMode = #MODE_SPECTROGRAM : *Ctx\FreqScale = #SCALE_LINEAR
    *Ctx\XMin = 0.0 : *Ctx\XMax = numFrames
    *Ctx\YMin = 0.0 : *Ctx\YMax = SampleRate * 0.5
    *Ctx\XUnit = " fr" : *Ctx\YUnit = " Hz"

    Protected origGrid.i = *Theme\ShowGrid
    *Theme\ShowGrid = #False
    _DrawGridAndFrame(W, H, *Theme, Title)
    *Theme\ShowGrid = origGrid

    Protected pL.i = *Theme\PadLeft + 1, pT.i = *Theme\PadTop + 1
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight - 2
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom - 2
    If pW <= 4 Or pH <= 4 : StopDrawing() : ProcedureReturn #False : EndIf

    Protected px.i, py.i, fIdx.i, bIdx.i, mag.d, dbVal.d, invDBRange.d = 1.0 / (MaxDB - MinDB)
    For px = 0 To pW - 1
      fIdx = Int((px / pW) * numFrames)
      If fIdx >= numFrames : fIdx = numFrames - 1 : EndIf
      For py = 0 To pH - 1
        bIdx = Int(((pH - 1 - py) / pH) * numBins)
        If bIdx >= numBins : bIdx = numBins - 1 : EndIf
        mag = STFTMag(fIdx, bIdx)
        If mag < 1e-10 : mag = 1e-10 : EndIf
        dbVal = 20.0 * Log10(mag)
        Plot(pL + px, pT + py, _EvalColorMap((dbVal - MinDB) * invDBRange, ColorMap))
      Next
    Next

    If *Theme\ShowLabels And SampleRate > 0.0
      DrawText(4, pT, StrD((SampleRate * 0.5) / 1000.0, 1) + "k", *Theme\TextColor)
      DrawText(4, pT + pH - 14, "0 Hz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i DrawSpectrogramFlat(*Ctx.TDSPlot, Array STFTMagFlat.d(1), NumBins.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", ColorMap.i = #COLORMAP_INFERNO, MinDB.d = -85.0, MaxDB.d = 0.0)
    Protected W.i, H.i, totalElems.i = ArraySize(STFTMagFlat()) + 1
    If *Ctx = 0 Or *Theme = 0 Or NumBins <= 1 Or totalElems < NumBins Or MaxDB <= MinDB : ProcedureReturn #False : EndIf
    
    Protected numFrames.i = totalElems / NumBins
    If numFrames <= 0 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf
  
    *Ctx\PlotMode = #MODE_SPECTROGRAM : *Ctx\FreqScale = #SCALE_LINEAR
    *Ctx\XMin = 0.0 : *Ctx\XMax = numFrames
    *Ctx\YMin = 0.0 : *Ctx\YMax = SampleRate * 0.5
    *Ctx\XUnit = " fr" : *Ctx\YUnit = " Hz"
  
    Protected origGrid.i = *Theme\ShowGrid
    *Theme\ShowGrid = #False
    _DrawGridAndFrame(W, H, *Theme, Title)
    *Theme\ShowGrid = origGrid
  
    Protected pL.i = *Theme\PadLeft + 1, pT.i = *Theme\PadTop + 1
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight - 2
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom - 2
    If pW <= 4 Or pH <= 4 : StopDrawing() : ProcedureReturn #False : EndIf
  
    Protected px.i, py.i, fIdx.i, bIdx.i, mag.d, dbVal.d, invDBRange.d = 1.0 / (MaxDB - MinDB)
    For px = 0 To pW - 1
      fIdx = Int((px / pW) * numFrames)
      If fIdx >= numFrames : fIdx = numFrames - 1 : EndIf
      For py = 0 To pH - 1
        bIdx = Int(((pH - 1 - py) / pH) * NumBins)
        If bIdx >= NumBins : bIdx = NumBins - 1 : EndIf
        
        mag = STFTMagFlat(fIdx * NumBins + bIdx)
        If mag < 1e-10 : mag = 1e-10 : EndIf
        dbVal = 20.0 * Log10(mag)
        Plot(pL + px, pT + py, _EvalColorMap((dbVal - MinDB) * invDBRange, ColorMap))
      Next
    Next
  
    If *Theme\ShowLabels And SampleRate > 0.0
      DrawText(4, pT, StrD((SampleRate * 0.5) / 1000.0, 1) + "k", *Theme\TextColor)
      DrawText(4, pT + pH - 14, "0 Hz", *Theme\TextColor)
    EndIf
  
    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: DrawSpectrogramData
  ; DESC: High-speed DrawingBuffer() spectrogram renderer with 256-entry color
  ; DESC: LUT, precomputed Y-bin mapping, 2D Zoom/Pan, and optional ColorBar.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(*STFT.DSP::TSTFTData) : Pointer to populated STFT data structure
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(Title.s) : Optional plot title
  ; VAR(ColorMap.i) : Palette constant (#COLORMAP_INFERNO, #COLORMAP_VIRIDIS, #COLORMAP_THERMAL)
  ; VAR(FreqScale.i) : #SCALE_LINEAR or #SCALE_LOGARITHMIC
  ; VAR(MinDB.d) : Noise floor cutoff in dBFS (default -85.0 dB)
  ; VAR(MaxDB.d) : Peak ceiling in dBFS (default 0.0 dB)
  ; VAR(ShowColorBar.i) : #True to render dBFS colorbar legend on the right
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawSpectrogramData(*Ctx.TDSPlot, *STFT.DSP::TSTFTData, *Theme.TDSPlotTheme, Title.s = "", ColorMap.i = #COLORMAP_INFERNO, FreqScale.i = #SCALE_LINEAR, MinDB.d = -85.0, MaxDB.d = 0.0, ShowColorBar.i = #True)
    Protected W.i, H.i
    If *Ctx = 0 Or *STFT = 0 Or *Theme = 0 : ProcedureReturn #False : EndIf
    If *STFT\Frames <= 0 Or *STFT\Bins <= 1 Or MaxDB <= MinDB Or *STFT\SampleRate <= 0.0 : ProcedureReturn #False : EndIf
    If ArraySize(*STFT\Mag()) < (*STFT\Frames * *STFT\Bins) - 1 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected totalFrames.i = *STFT\Frames, numBins.i = *STFT\Bins, nyquist.d = *STFT\SampleRate * 0.5
    Protected startFrame.d = *Ctx\PanX * totalFrames, visFrames.d = totalFrames / *Ctx\ZoomX
    If visFrames < 1.0 : visFrames = 1.0 : EndIf
    If startFrame + visFrames > totalFrames : startFrame = totalFrames - visFrames : EndIf
    If startFrame < 0.0 : startFrame = 0.0 : EndIf

    Protected hasTimeAxis.i = Bool(*STFT\HopSize > 0), totalDurMs.d = 0.0
    If hasTimeAxis : totalDurMs = ((totalFrames * *STFT\HopSize) / *STFT\SampleRate) * 1000.0 : EndIf

    *Ctx\PlotMode = #MODE_SPECTROGRAM : *Ctx\FreqScale = FreqScale
    If hasTimeAxis : *Ctx\XMin = 0.0 : *Ctx\XMax = totalDurMs : *Ctx\XUnit = " ms"
    Else           : *Ctx\XMin = 0.0 : *Ctx\XMax = totalFrames : *Ctx\XUnit = " fr" : EndIf
    *Ctx\YMin = 0.0 : *Ctx\YMax = nyquist : *Ctx\YUnit = " Hz"

    Protected origGrid.i = *Theme\ShowGrid, origPadR.i = *Theme\PadRight
    *Theme\ShowGrid = #False
    If ShowColorBar : *Theme\PadRight + 52 : EndIf
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft + 1, pT.i = *Theme\PadTop + 1
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight - 2
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom - 2
    *Theme\ShowGrid = origGrid : *Theme\PadRight = origPadR
    If pW <= 4 Or pH <= 4 : StopDrawing() : ProcedureReturn #False : EndIf

    ; Precompute Y-bin lookup table outside the pixel loop (eliminates Pow/Log10 per pixel)
    Dim binLUT.i(pH - 1)
    Protected py.i, bIdx.i, normY.d, logMin.d = Log10(20.0), logMax.d = Log10(nyquist)
    Protected normY0.d = *Ctx\PanY, normYSpan.d = 1.0 / *Ctx\ZoomY
    For py = 0 To pH - 1
      normY = normY0 + ((pH - 1 - py) / pH) * normYSpan
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0
        bIdx = Int((Pow(10.0, logMin + normY * (logMax - logMin)) / nyquist) * (numBins - 1))
      Else
        bIdx = Int(normY * numBins)
      EndIf
      If bIdx < 0 : bIdx = 0 : ElseIf bIdx >= numBins : bIdx = numBins - 1 : EndIf
      binLUT(py) = bIdx
    Next

    ; Direct DrawingBuffer() memory write
    Protected *buf = DrawingBuffer(), pitch.i = DrawingBufferPitch(), fmt.i = DrawingBufferPixelFormat()
    _UpdateColorLUT(*Ctx, ColorMap, fmt)
    Protected is32.i = Bool(fmt & (#PB_PixelFormat_32Bits_RGB | #PB_PixelFormat_32Bits_BGR))
    Protected flipY.i = Bool(fmt & #PB_PixelFormat_ReversedY)
    Protected px.i, fIdx.i, rowOffset.i, lutIdx.i, col.l, *dst.Ascii
    Protected val.d, dbVal.d, scale255.d = 255.0 / (MaxDB - MinDB), isDB.i = *STFT\IsDB

    If *buf
      For px = 0 To pW - 1
        fIdx = Int(startFrame + (px / pW) * visFrames)
        If fIdx >= totalFrames : fIdx = totalFrames - 1 : EndIf
        rowOffset = fIdx * numBins

        For py = 0 To pH - 1
          val = *STFT\Mag(rowOffset + binLUT(py))
          If isDB : dbVal = val
          Else : If val < 1e-10 : val = 1e-10 : EndIf : dbVal = 20.0 * Log10(val) : EndIf

          lutIdx = Int((dbVal - MinDB) * scale255)
          If lutIdx < 0 : lutIdx = 0 : ElseIf lutIdx > 255 : lutIdx = 255 : EndIf
          col = *Ctx\ColorLUT[lutIdx]

          If flipY : *dst = *buf + (H - 1 - (pT + py)) * pitch + (pL + px) * (3 + is32)
          Else     : *dst = *buf + (pT + py) * pitch + (pL + px) * (3 + is32) : EndIf
          PokeL(*dst, col)
        Next
      Next
    EndIf

    If ShowColorBar : _DrawColorBar(pL + pW + 7, pT - 1, 10, pH + 2, *Theme, ColorMap, MinDB, MaxDB) : EndIf
    If *Theme\ShowLabels
      Protected topF.d = (normY0 + normYSpan) * nyquist, botF.d = normY0 * nyquist
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0
        topF = Pow(10.0, logMin + (normY0 + normYSpan) * (logMax - logMin))
        botF = Pow(10.0, logMin + normY0 * (logMax - logMin))
      EndIf
      DrawText(4, pT, StrD(topF / 1000.0, 1) + "k", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(botF / 1000.0, 1) + "k", *Theme\TextColor)
      If hasTimeAxis : DrawText(pL + pW - 65, pT + pH + 4, StrD((((startFrame + visFrames) * *STFT\HopSize) / *STFT\SampleRate) * 1000.0, 0) + " ms", *Theme\TextColor) : EndIf
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: DrawCurves
  ; DESC: Plots multi-channel 2D data series Curves(Channel, Frame) with optional
  ; DESC: dimmed reference curves RefCurves(Channel, Frame).
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(Curves.d(2)) : 2D array [0..NumChannels-1, 0..NumFrames-1]
  ; VAR(RefCurves.d(2)) : Reference 2D array matching Curves() dimensions
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(Title.s) : Optional plot title
  ; VAR(MinY.d) : Lower Y-axis bound
  ; VAR(MaxY.d) : Upper Y-axis bound
  ; VAR(HasRef.i) : #True to draw RefCurves() underneath active traces
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawCurves(*Ctx.TDSPlot, Array Curves.d(2), Array RefCurves.d(2), *Theme.TDSPlotTheme, Title.s = "", MinY.d = -1.2, MaxY.d = 1.2, HasRef.i = #False)
    Protected W.i, H.i, numCh.i = ArraySize(Curves(), 1) + 1, numFr.i = ArraySize(Curves(), 2) + 1
    If *Ctx = 0 Or *Theme = 0 Or numCh <= 0 Or numFr <= 1 Or MaxY <= MinY : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    *Ctx\PlotMode = #MODE_CURVES : *Ctx\FreqScale = #SCALE_LINEAR
    *Ctx\XMin = 0.0 : *Ctx\XMax = numFr - 1
    *Ctx\YMin = MinY : *Ctx\YMax = MaxY
    *Ctx\XUnit = " fr" : *Ctx\YUnit = ""

    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected ch.i, f.i, x0.i, y0.i, x1.i, y1.i, col.i, invRange.d = 1.0 / (MaxY - MinY)

    For ch = 0 To numCh - 1
      If HasRef
        For f = 0 To numFr - 2
          x0 = pL + Int((f / (numFr - 1.0)) * pW) : x1 = pL + Int(((f + 1) / (numFr - 1.0)) * pW)
          y0 = pT + pH - Int(((RefCurves(ch, f) - MinY) * invRange) * pH)
          y1 = pT + pH - Int(((RefCurves(ch, f + 1) - MinY) * invRange) * pH)
          LineXY(x0, y0, x1, y1, *Theme\RefColor)
        Next
      EndIf
      col = *Theme\TraceColor[ch % #MAX_TRACES]
      For f = 0 To numFr - 2
        x0 = pL + Int((f / (numFr - 1.0)) * pW) : x1 = pL + Int(((f + 1) / (numFr - 1.0)) * pW)
        y0 = pT + pH - Int(((Curves(ch, f) - MinY) * invRange) * pH)
        y1 = pT + pH - Int(((Curves(ch, f + 1) - MinY) * invRange) * pH)
        LineXY(x0, y0, x1, y1, col)
      Next
    Next

    If *Theme\ShowLabels
      DrawText(4, pT, StrD(MaxY, 1), *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(MinY, 1), *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure

   ; ============================================================================
  ; NAME: DrawXY
  ; DESC: Renders a 2D XY scatter or connected trajectory plot (e.g., stereo
  ; DESC: phase Lissajous scope or 2D vocal tract vowel space).
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(X.d(1)) : 1D array of X coordinates
  ; VAR(Y.d(1)) : 1D array of Y coordinates
  ; VAR(PointCount.i) : Number of valid coordinate pairs to render
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(Title.s) : Optional plot title
  ; VAR(RangeMin.d) : Symmetric lower axis bound (default -1.0)
  ; VAR(RangeMax.d) : Symmetric upper axis bound (default +1.0)
  ; VAR(ConnectLines.i) : #True to connect consecutive points with lines
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawXY(*Ctx.TDSPlot, Array X.d(1), Array Y.d(1), PointCount.i, *Theme.TDSPlotTheme, Title.s = "", RangeMin.d = -1.0, RangeMax.d = 1.0, ConnectLines.i = #True)
    Protected W.i, H.i
    If *Ctx = 0 Or *Theme = 0 Or PointCount <= 0 Or RangeMax <= RangeMin : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    *Ctx\PlotMode = #MODE_XY : *Ctx\FreqScale = #SCALE_LINEAR
    *Ctx\XMin = RangeMin : *Ctx\XMax = RangeMax : *Ctx\YMin = RangeMin : *Ctx\YMax = RangeMax
    *Ctx\XUnit = "" : *Ctx\YUnit = ""

    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight
    Protected pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected i.i, px.i, py.i, prevX.i, prevY.i, invRange.d = 1.0 / (RangeMax - RangeMin)

    Line(pL, pT + pH / 2, pW, 1, *Theme\AxisColor)
    Line(pL + pW / 2, pT, 1, pH, *Theme\AxisColor)

    For i = 0 To PointCount - 1
      px = pL + Int(((X(i) - RangeMin) * invRange) * pW)
      py = pT + pH - Int(((Y(i) - RangeMin) * invRange) * pH)
      If ConnectLines And i > 0 : LineXY(prevX, prevY, px, py, *Theme\TraceColor) : Else : Circle(px, py, 2, *Theme\TraceColor) : EndIf
      prevX = px : prevY = py
    Next

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: DrawPhase
  ; DESC: Renders wrapped or unwrapped FFT phase response in degrees with
  ; DESC: linear/logarithmic frequency axis and 2D Zoom/Pan support.
  ; ============================================================================
  Procedure.i DrawPhase(*Ctx.TDSPlot, Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, Unwrap.i = #False, MinDeg.d = -180.0, MaxDeg.d = 180.0)
    Protected W.i, H.i, halfBins.i = FFTSize / 2
    If *Ctx = 0 Or *Theme = 0 Or halfBins < 4 Or SampleRate <= 0.0 Or MaxDeg <= MinDeg : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected nyquist.d = SampleRate * 0.5
    *Ctx\PlotMode = #MODE_PHASE : *Ctx\FreqScale = FreqScale
    *Ctx\XMin = 0.0 : *Ctx\XMax = nyquist : *Ctx\YMin = MinDeg : *Ctx\YMax = MaxDeg
    *Ctx\XUnit = " Hz" : *Ctx\YUnit = " deg"
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight, pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected degRange.d = MaxDeg - MinDeg, visSpanY.d = degRange / *Ctx\ZoomY, visMinY.d = MinDeg + *Ctx\PanY * degRange
    Protected visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX
    Protected radToDeg.d = 180.0 / #PI

    Dim phaseRad.d(0)
    _ComputePhaseRad(Z(), halfBins, Unwrap, phaseRad())

    If visMinY <= 0.0 And visMinY + visSpanY >= 0.0
      Line(pL, pT + pH - Int(((0.0 - visMinY) / visSpanY) * pH), pW, 1, *Theme\AxisColor)
    EndIf

    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, degVal.d, normY.d, endFreq.d
    For x = 0 To pW - 1
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else : freq = visStart + (x / (pW - 1.0)) * visSpan : EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins : bin = halfBins - 1 : EndIf

      degVal = phaseRad(bin) * radToDeg
      normY  = (degVal - visMinY) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 And (Unwrap Or Abs(py - prevY) < pH / 2)
        LineXY(pL + prevX, prevY, pL + x, py, *Theme\TraceColor[2])
      EndIf
      prevX = x : prevY = py
    Next

    If *Theme\ShowLabels
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : endFreq = Pow(10.0, visLogStart + visLogSpan)
      Else : endFreq = visStart + visSpan : EndIf
      DrawText(4, pT, StrD(visMinY + visSpanY, 0) + "°", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinY, 0) + "°", *Theme\TextColor)
      DrawText(pL + pW - 65, pT + pH + 4, StrD(endFreq / 1000.0, 1) + " kHz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: DrawPhaseSplit
  ; DESC: Renders wrapped or unwrapped split-array FFT phase response in degrees
  ; DESC: with linear/logarithmic frequency axis and 2D Zoom/Pan support.
  ; ============================================================================
  Procedure.i DrawPhaseSplit(*Ctx.TDSPlot, Array Real.d(1), Array Imag.d(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, Unwrap.i = #False, MinDeg.d = -180.0, MaxDeg.d = 180.0)
    Protected W.i, H.i, halfBins.i = FFTSize / 2
    If *Ctx = 0 Or *Theme = 0 Or halfBins < 4 Or SampleRate <= 0.0 Or MaxDeg <= MinDeg : ProcedureReturn #False : EndIf
    If ArraySize(Real()) < halfBins - 1 Or ArraySize(Imag()) < halfBins - 1 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected nyquist.d = SampleRate * 0.5
    *Ctx\PlotMode = #MODE_PHASE : *Ctx\FreqScale = FreqScale
    *Ctx\XMin = 0.0 : *Ctx\XMax = nyquist : *Ctx\YMin = MinDeg : *Ctx\YMax = MaxDeg
    *Ctx\XUnit = " Hz" : *Ctx\YUnit = " deg"
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight, pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected degRange.d = MaxDeg - MinDeg, visSpanY.d = degRange / *Ctx\ZoomY, visMinY.d = MinDeg + *Ctx\PanY * degRange
    Protected visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX
    Protected radToDeg.d = 180.0 / #PI

    Dim phaseRad.d(0)
    _ComputePhaseRadSplit(Real(), Imag(), halfBins, Unwrap, phaseRad())

    If visMinY <= 0.0 And visMinY + visSpanY >= 0.0
      Line(pL, pT + pH - Int(((0.0 - visMinY) / visSpanY) * pH), pW, 1, *Theme\AxisColor)
    EndIf

    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, degVal.d, normY.d, endFreq.d
    For x = 0 To pW - 1
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else : freq = visStart + (x / (pW - 1.0)) * visSpan : EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins : bin = halfBins - 1 : EndIf

      degVal = phaseRad(bin) * radToDeg
      normY  = (degVal - visMinY) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 And (Unwrap Or Abs(py - prevY) < pH / 2)
        LineXY(pL + prevX, prevY, pL + x, py, *Theme\TraceColor)
      EndIf
      prevX = x : prevY = py
    Next

    If *Theme\ShowLabels
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : endFreq = Pow(10.0, visLogStart + visLogSpan)
      Else : endFreq = visStart + visSpan : EndIf
      DrawText(4, pT, StrD(visMinY + visSpanY, 0) + "°", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinY, 0) + "°", *Theme\TextColor)
      DrawText(pL + pW - 65, pT + pH + 4, StrD(endFreq / 1000.0, 1) + " kHz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: DrawGroupDelay
  ; DESC: Renders group delay in milliseconds (-dPhi/dOmega) computed from
  ; DESC: unwrapped FFT phase with linear/logarithmic frequency axis & Zoom/Pan.
  ; ============================================================================
  Procedure.i DrawGroupDelay(*Ctx.TDSPlot, Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, MinMs.d = 0.0, MaxMs.d = 20.0)
    Protected W.i, H.i, halfBins.i = FFTSize / 2
    If *Ctx = 0 Or *Theme = 0 Or halfBins < 4 Or SampleRate <= 0.0 Or MaxMs <= MinMs : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected nyquist.d = SampleRate * 0.5
    *Ctx\PlotMode = #MODE_GROUPDELAY : *Ctx\FreqScale = FreqScale
    *Ctx\XMin = 0.0 : *Ctx\XMax = nyquist : *Ctx\YMin = MinMs : *Ctx\YMax = MaxMs
    *Ctx\XUnit = " Hz" : *Ctx\YUnit = " ms"
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight, pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected msRange.d = MaxMs - MinMs, visSpanY.d = msRange / *Ctx\ZoomY, visMinY.d = MinMs + *Ctx\PanY * msRange
    Protected visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX
    Protected dOmega.d = (2.0 * #PI * SampleRate) / FFTSize

    Dim phaseRad.d(0)
    _ComputePhaseRad(Z(), halfBins, #True, phaseRad())

    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, gdMs.d, normY.d, endFreq.d
    For x = 0 To pW - 1
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else : freq = visStart + (x / (pW - 1.0)) * visSpan : EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins - 1 : bin = halfBins - 2 : EndIf

      gdMs  = -((phaseRad(bin + 1) - phaseRad(bin - 1)) / (2.0 * dOmega)) * 1000.0
      normY = (gdMs - visMinY) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 : LineXY(pL + prevX, prevY, pL + x, py, *Theme\TraceColor[3]) : EndIf
      prevX = x : prevY = py
    Next

    If *Theme\ShowLabels
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : endFreq = Pow(10.0, visLogStart + visLogSpan)
      Else : endFreq = visStart + visSpan : EndIf
      DrawText(4, pT, StrD(visMinY + visSpanY, 1) + "ms", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinY, 1) + "ms", *Theme\TextColor)
      DrawText(pL + pW - 65, pT + pH + 4, StrD(endFreq / 1000.0, 1) + " kHz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: DrawGroupDelaySplit
  ; DESC: Renders group delay in milliseconds (-dPhi/dOmega) computed from
  ; DESC: unwrapped split-array FFT phase with linear/log X-axis & Zoom/Pan.
  ; ============================================================================
  Procedure.i DrawGroupDelaySplit(*Ctx.TDSPlot, Array Real.d(1), Array Imag.d(1), FFTSize.i, SampleRate.d, *Theme.TDSPlotTheme, Title.s = "", FreqScale.i = #SCALE_LINEAR, MinMs.d = 0.0, MaxMs.d = 20.0)
    Protected W.i, H.i, halfBins.i = FFTSize / 2
    If *Ctx = 0 Or *Theme = 0 Or halfBins < 4 Or SampleRate <= 0.0 Or MaxMs <= MinMs : ProcedureReturn #False : EndIf
    If ArraySize(Real()) < halfBins - 1 Or ArraySize(Imag()) < halfBins - 1 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    Protected nyquist.d = SampleRate * 0.5
    *Ctx\PlotMode = #MODE_GROUPDELAY : *Ctx\FreqScale = FreqScale
    *Ctx\XMin = 0.0 : *Ctx\XMax = nyquist : *Ctx\YMin = MinMs : *Ctx\YMax = MaxMs
    *Ctx\XUnit = " Hz" : *Ctx\YUnit = " ms"
    _DrawGridAndFrame(W, H, *Theme, Title)

    Protected pL.i = *Theme\PadLeft, pT.i = *Theme\PadTop
    Protected pW.i = W - *Theme\PadLeft - *Theme\PadRight, pH.i = H - *Theme\PadTop - *Theme\PadBottom
    Protected msRange.d = MaxMs - MinMs, visSpanY.d = msRange / *Ctx\ZoomY, visMinY.d = MinMs + *Ctx\PanY * msRange
    Protected visSpan.d = nyquist / *Ctx\ZoomX, visStart.d = *Ctx\PanX * nyquist
    Protected logMin.d = Log10(20.0), logMax.d = Log10(nyquist), logSpan.d = logMax - logMin
    Protected visLogStart.d = logMin + *Ctx\PanX * logSpan, visLogSpan.d = logSpan / *Ctx\ZoomX
    Protected dOmega.d = (2.0 * #PI * SampleRate) / FFTSize

    Dim phaseRad.d(0)
    _ComputePhaseRadSplit(Real(), Imag(), halfBins, #True, phaseRad())

    Protected x.i, bin.i, prevX.i = -1, prevY.i = -1, py.i, freq.d, gdMs.d, normY.d, endFreq.d
    For x = 0 To pW - 1
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : freq = Pow(10.0, visLogStart + (x / (pW - 1.0)) * visLogSpan)
      Else : freq = visStart + (x / (pW - 1.0)) * visSpan : EndIf
      bin = Int((freq / nyquist) * (halfBins - 1))
      If bin < 1 : bin = 1 : ElseIf bin >= halfBins - 1 : bin = halfBins - 2 : EndIf

      gdMs  = -((phaseRad(bin + 1) - phaseRad(bin - 1)) / (2.0 * dOmega)) * 1000.0
      normY = (gdMs - visMinY) / visSpanY
      If normY < 0.0 : normY = 0.0 : ElseIf normY > 1.0 : normY = 1.0 : EndIf
      py = pT + pH - Int(normY * pH)
      If prevX >= 0 : LineXY(pL + prevX, prevY, pL + x, py, *Theme\TraceColor) : EndIf
      prevX = x : prevY = py
    Next

    If *Theme\ShowLabels
      If FreqScale = #SCALE_LOGARITHMIC And nyquist > 20.0 : endFreq = Pow(10.0, visLogStart + visLogSpan)
      Else : endFreq = visStart + visSpan : EndIf
      DrawText(4, pT, StrD(visMinY + visSpanY, 1) + "ms", *Theme\TextColor)
      DrawText(4, pT + pH - 14, StrD(visMinY, 1) + "ms", *Theme\TextColor)
      DrawText(pL + pW - 65, pT + pH + 4, StrD(endFreq / 1000.0, 1) + " kHz", *Theme\TextColor)
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: DrawLevelMeter
  ; DESC: Renders a vertical or horizontal studio dBFS meter (-60 to 0 dBFS)
  ; DESC: with green/yellow/red ballistics, Peak-Hold bar, and Clipping LED.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; VAR(RmsLinear.d) : Current linear RMS amplitude [0.0 .. 1.0+]
  ; VAR(PeakLinear.d) : Current linear peak amplitude [0.0 .. 1.0+]
  ; VAR(PeakHoldLinear.d) : Decaying linear peak-hold amplitude [0.0 .. 1.0+]
  ; VAR(*Theme.TDSPlotTheme) : Pointer to active theme configuration
  ; VAR(Vertical.i) : #True for vertical bar meter, #False for horizontal
  ; RET.i : #True if drawing succeeded, #False otherwise
  ; ============================================================================
  Procedure.i DrawLevelMeter(*Ctx.TDSPlot, RmsLinear.d, PeakLinear.d, PeakHoldLinear.d, *Theme.TDSPlotTheme, Vertical.i = #True)
    Protected W.i, H.i
    If *Ctx = 0 Or *Theme = 0 : ProcedureReturn #False : EndIf
    If _BeginOffscreen(*Ctx, @W, @H) = #False : ProcedureReturn #False : EndIf

    *Ctx\PlotMode = #MODE_METER
    Box(0, 0, W, H, *Theme\BgColor)
    DrawingMode(#PB_2DDrawing_Outlined) : Box(0, 0, W, H, *Theme\AxisColor) : DrawingMode(#PB_2DDrawing_Default)

    Protected peakDB.d = 20.0 * Log10(PeakLinear + 1e-10), holdDB.d = 20.0 * Log10(PeakHoldLinear + 1e-10)
    Protected normPeak.d = (peakDB + 60.0) / 60.0, normHold.d = (holdDB + 60.0) / 60.0
    If normPeak < 0.0 : normPeak = 0.0 : ElseIf normPeak > 1.0 : normPeak = 1.0 : EndIf
    If normHold < 0.0 : normHold = 0.0 : ElseIf normHold > 1.0 : normHold = 1.0 : EndIf

    Protected isClip.i = Bool(PeakLinear >= 0.999), mX.i = 3, mY.i = 3, mW.i = W - 6, mH.i = H - 6
    Protected fillLen.i, holdPos.i, yGreen.i, yYellow.i

    If Vertical And mH > 16
      Box(mX, mY, mW, 6, Bool(isClip) * RGB(255, 45, 45) + Bool(isClip = 0) * RGB(45, 20, 20))
      mY + 9 : mH - 9 : fillLen = Int(normPeak * mH) : yYellow = Int(0.75 * mH) : yGreen = Int(0.90 * mH)
      If fillLen > 0
        Protected hG.i = fillLen : If hG > yYellow : hG = yYellow : EndIf
        Box(mX, mY + mH - hG, mW, hG, RGB(50, 210, 95))
        If fillLen > yYellow
          Protected hY.i = fillLen - yYellow : If hY > (yGreen - yYellow) : hY = yGreen - yYellow : EndIf
          Box(mX, mY + mH - yYellow - hY, mW, hY, RGB(240, 200, 45))
        EndIf
        If fillLen > yGreen : Box(mX, mY + mH - fillLen, mW, fillLen - yGreen, RGB(245, 65, 55)) : EndIf
      EndIf
      Line(mX, mY + mH - Int(normHold * mH), mW, 2, RGB(255, 255, 255))
    ElseIf mW > 16
      Box(W - 9, mY, 6, mH, Bool(isClip) * RGB(255, 45, 45) + Bool(isClip = 0) * RGB(45, 20, 20))
      mW - 9 : fillLen = Int(normPeak * mW)
      If fillLen > 0 : Box(mX, mY, fillLen, mH, RGB(50, 210, 95)) : EndIf
      Line(mX + Int(normHold * mW), mY, 2, mH, RGB(255, 255, 255))
    EndIf

    StopDrawing()
    _PresentToCanvas(*Ctx, *Theme, -1, -1)
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: ResetPeakHold
  ; DESC: Clears the stored spectrum peak-hold buffer back to -200.0 dBFS.
  ; VAR(*Ctx.TDSPlotContext) : Pointer to active plot context
  ; RET : None
  ; ============================================================================
  Procedure ResetPeakHold(*Ctx.TDSPlot)
    If *Ctx = 0 : ProcedureReturn : EndIf
    Protected i.i, sz.i = ArraySize(*Ctx\PeakHoldDB())
    For i = 0 To sz : *Ctx\PeakHoldDB(i) = -200.0 : Next
  EndProcedure

EndModule

;- TestCode

; ===========================================================================
;  SELF-TEST / DEMO FOR : PbFw_Module_DSPlot.pb (Interactive Canvas Version)
;  DESC : Demonstrates TDSPlotContext with MouseWheel Zoom, Left-Drag Pan,
;         DoubleClick Reset, and Live Crosshair Readout across all 6 plots.
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  EnableExplicit

  Enumeration ETestGadgets
    #GAD_CANVAS_WAVE = 1
    #GAD_CANVAS_SPEC
    #GAD_CANVAS_SPECTRO
    #GAD_CANVAS_CURVES
    #GAD_CANVAS_XY
    #GAD_CANVAS_METER
    #GAD_COMBO_THEME
    #GAD_CHECK_LOG
    #GAD_CHECK_LIVE
    #GAD_CANVAS_PHASE
    #GAD_COMBO_PHASEMODE

  EndEnumeration
  
  #TIMER_LIVE = 1

  #TEST_SR       = 16000.0
  #TEST_SAMPLES  = 8192
  #TEST_FFT_SIZE = 1024

  Global gTheme.DSPlot::TDSPlotTheme
  Global gCtxWave.DSPlot::TDSPlot, gCtxSpec.DSPlot::TDSPlot
  Global gCtxSpectro.DSPlot::TDSPlot, gCtxCurves.DSPlot::TDSPlot
  Global gCtxXY.DSPlot::TDSPlot, gCtxMeter.DSPlot::TDSPlot
  Global gCtxPhase.DSPlot::TDSPlot
  Global.d gLivePhase, gMeterHold
  
  Global Dim gWave.d(#TEST_SAMPLES - 1)
  Global Dim gFFT.Complex::TComplex(#TEST_FFT_SIZE - 1)
  Global Dim gMarkers.d(2)
  Global gSTFTData.DSP::TSTFTData

  Global Dim gCurves.d(2, 49)
  Global Dim gRefCurves.d(2, 49)
  Global Dim gLissajousX.d(255)
  Global Dim gLissajousY.d(255)

  Procedure _GenerateTestSignals()
    Protected i.i, f.i, b.i, t.d, freq.d, env.d
    For i = 0 To #TEST_SAMPLES - 1
      t    = i / #TEST_SR
      freq = 180.0 + 1800.0 * (i / #TEST_SAMPLES)
      env  = Sin(#PI * (i / #TEST_SAMPLES))
      gWave(i) = env * (0.65 * Sin(2.0 * #PI * freq * t) + 0.25 * Sin(2.0 * #PI * 3200.0 * t))
    Next

    For i = 0 To #TEST_FFT_SIZE - 1
      gFFT(i)\re = gWave(2048 + i) : gFFT(i)\im = 0.0
    Next
    DSP::ApplyFilterWindow(gFFT(), #TEST_FFT_SIZE, DSP::#FiltWinType_Hanning)
    DSP::FFT_Radix2_cmplx(gFFT(), #TEST_FFT_SIZE)
    gMarkers(0) = 650.0 : gMarkers(1) = 1450.0 : gMarkers(2) = 3200.0

    Protected centerBin.d, dist.d
    For f = 0 To 63
      centerBin = 12.0 + 75.0 * (f / 63.0)
      DSP::STFT_Data(gWave(), #TEST_SAMPLES, 512, 128, #TEST_SR, DSP::#FiltWinType_Hanning, 0.0, @gSTFTData, #True)
    Next

    For i = 0 To 49
      t = i / 49.0
      gRefCurves(0, i) = Sin(2.0 * #PI * t) * 0.8
      gRefCurves(1, i) = Cos(2.0 * #PI * t) * 0.7
      gRefCurves(2, i) = (t * 1.6) - 0.8
      gCurves(0, i)    = gRefCurves(0, i) * 0.92 + 0.06 * Sin(10.0 * #PI * t)
      gCurves(1, i)    = gRefCurves(1, i) * 0.95 - 0.05
      gCurves(2, i)    = gRefCurves(2, i) + 0.08 * Cos(6.0 * #PI * t)
    Next

    For i = 0 To 255
      t = (i / 255.0) * 2.0 * #PI
      gLissajousX(i) = 0.85 * Sin(3.0 * t + #PI * 0.25)
      gLissajousY(i) = 0.85 * Sin(4.0 * t)
    Next
  EndProcedure
  
  Procedure _RenderPlot(GadgetId.i)
    Protected scaleMode.i = DSPlot::#SCALE_LINEAR
    If GetGadgetState(#GAD_CHECK_LOG) : scaleMode = DSPlot::#SCALE_LOGARITHMIC : EndIf
  
    Select GadgetId
      Case #GAD_CANVAS_WAVE    : DSPlot::DrawWaveform(@gCtxWave, gWave(), #TEST_SR, @gTheme, "1. Waveform (Wheel=Zoom, Drag=Pan, DblClick=Reset)")
      Case #GAD_CANVAS_SPEC    : DSPlot::DrawSpectrum(@gCtxSpec, gFFT(), #TEST_FFT_SIZE, #TEST_SR, @gTheme, gMarkers(), "2. FFT Magnitude Spectrum (dBFS + Markers)", scaleMode)
      Case #GAD_CANVAS_SPECTRO : DSPlot::DrawSpectrogramData(@gCtxSpectro, @gSTFTData, @gTheme, "3. STFT Spectrogram (Wheel=ZoomX, Shift+Wheel=ZoomY)")
      Case #GAD_CANVAS_CURVES  : DSPlot::DrawCurves(@gCtxCurves, gCurves(), gRefCurves(), @gTheme, "4. Multi-Channel Curves vs Reference", -1.1, 1.1, #True)
      Case #GAD_CANVAS_XY      : DSPlot::DrawXY(@gCtxXY, gLissajousX(), gLissajousY(), 256, @gTheme, "5. XY Phase Scope (3:4)", -1.0, 1.0, #True)
      Case #GAD_CANVAS_METER   : DSPlot::DrawLevelMeter(@gCtxMeter, 0.42, 0.78, 0.92, @gTheme, #True)
      Case #GAD_CANVAS_PHASE
        Select GetGadgetState(#GAD_COMBO_PHASEMODE)
          Case 1  : DSPlot::DrawPhase(@gCtxPhase, gFFT(), #TEST_FFT_SIZE, #TEST_SR, @gTheme, "6. Unwrapped Phase Response (deg)", scaleMode, #True, -1080.0, 1080.0)
          Case 2  : DSPlot::DrawGroupDelay(@gCtxPhase, gFFT(), #TEST_FFT_SIZE, #TEST_SR, @gTheme, "6. Group Delay (ms)", scaleMode, 0.0, 40.0)
          Default : DSPlot::DrawPhase(@gCtxPhase, gFFT(), #TEST_FFT_SIZE, #TEST_SR, @gTheme, "6. Wrapped Phase Response (-180..+180 deg)", scaleMode, #False)
        EndSelect
    EndSelect
  EndProcedure
  
  ; ============================================================================
  ; NAME: _UpdateLiveFrame
  ; DESC: Advances the synthetic real-time audio generator by one frame,
  ; DESC: updates the FFT buffer and level meter ballistics, and redraws.
  ; ============================================================================
  Procedure _UpdateLiveFrame()
    Protected i.i, t.d, freq.d, env.d, rmsSum.d = 0.0, peak.d = 0.0, v.d
    gLivePhase + 0.08
    freq = 600.0 + 450.0 * Sin(gLivePhase * 0.7)
    env  = 0.55 + 0.40 * Sin(gLivePhase * 1.9)

    For i = 0 To #TEST_SAMPLES - 1
      t = i / #TEST_SR
      v = env * (0.65 * Sin(2.0 * #PI * freq * t + gLivePhase * 3.0) + 0.25 * Sin(2.0 * #PI * 2800.0 * t))
      v + 0.04 * (Random(2000) - 1000) / 1000.0
      gWave(i) = v
      rmsSum + v * v
      If Abs(v) > peak : peak = Abs(v) : EndIf
    Next

    For i = 0 To #TEST_FFT_SIZE - 1
      gFFT(i)\re = gWave(i) : gFFT(i)\im = 0.0
    Next
    DSP::ApplyFilterWindow(gFFT(), #TEST_FFT_SIZE, DSP::#FiltWinType_Hanning)
    DSP::FFT_Radix2_cmplx(gFFT(), #TEST_FFT_SIZE)

    For i = 0 To 255
      t = (i / 255.0) * 2.0 * #PI
      gLissajousX(i) = env * 0.9 * Sin(3.0 * t + gLivePhase)
      gLissajousY(i) = env * 0.9 * Sin(4.0 * t)
    Next

    gMeterHold * 0.96
    If peak > gMeterHold : gMeterHold = peak : EndIf

    _RenderPlot(#GAD_CANVAS_WAVE)
    _RenderPlot(#GAD_CANVAS_SPEC)
    _RenderPlot(#GAD_CANVAS_XY)
    _RenderPlot(#GAD_CANVAS_PHASE)

    DSPlot::DrawLevelMeter(@gCtxMeter, Sqr(rmsSum / #TEST_SAMPLES), peak, gMeterHold, @gTheme, #True)
  EndProcedure

  Procedure _RenderAllPlots()
    Protected g.i
    For g = #GAD_CANVAS_WAVE To #GAD_CANVAS_PHASE : _RenderPlot(g) : Next
  EndProcedure
  
  If OpenWindow(0, 100, 100, 1045, 660, "PbFw::DSPlot - Interactive Studio Visualization Demo", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ComboBoxGadget(#GAD_COMBO_THEME, 15, 10, 180, 24)
    AddGadgetItem(#GAD_COMBO_THEME, 0, "Theme: Studio Dark")
    AddGadgetItem(#GAD_COMBO_THEME, 1, "Theme: Scope Green")
    AddGadgetItem(#GAD_COMBO_THEME, 2, "Theme: Print Light")
    SetGadgetState(#GAD_COMBO_THEME, 0)

    CheckBoxGadget(#GAD_CHECK_LOG, 215, 13, 210, 20, "Logarithmic Frequency Axis (FFT)")

    CanvasGadget(#GAD_CANVAS_WAVE,    15,  45, 475, 185)
    CanvasGadget(#GAD_CANVAS_SPEC,   505,  45, 475, 185)
    CanvasGadget(#GAD_CANVAS_SPECTRO, 15, 245, 475, 190)
    CanvasGadget(#GAD_CANVAS_CURVES, 505, 245, 475, 190)
    CanvasGadget(#GAD_CANVAS_XY,      15, 450, 230, 195)
    CanvasGadget(#GAD_CANVAS_METER,  988,  45,  20, 600)
    CanvasGadget(#GAD_CANVAS_METER, 992, 45, 36, 600)
    CheckBoxGadget(#GAD_CHECK_LIVE, 440, 13, 185, 20, "Live Animation (Peak-Hold)")
    
    CanvasGadget(#GAD_CANVAS_PHASE, 260, 450, 720, 195)
    ComboBoxGadget(#GAD_COMBO_PHASEMODE, 640, 10, 195, 24)
    AddGadgetItem(#GAD_COMBO_PHASEMODE, 0, "Plot 6: Phase (Wrapped)")
    AddGadgetItem(#GAD_COMBO_PHASEMODE, 1, "Plot 6: Phase (Unwrapped)")
    AddGadgetItem(#GAD_COMBO_PHASEMODE, 2, "Plot 6: Group Delay (ms)")
    SetGadgetState(#GAD_COMBO_PHASEMODE, 0)

    DSPlot::InitTheme(@gTheme, DSPlot::#THEME_STUDIO_DARK)
    DSPlot::InitContext(@gCtxWave,    #GAD_CANVAS_WAVE,    #True, #True)
    DSPlot::InitContext(@gCtxSpec,    #GAD_CANVAS_SPEC,    #True, #True)
    DSPlot::InitContext(@gCtxSpectro, #GAD_CANVAS_SPECTRO, #True, #True)
    DSPlot::InitContext(@gCtxCurves,  #GAD_CANVAS_CURVES,  #True, #True)
    DSPlot::InitContext(@gCtxXY,      #GAD_CANVAS_XY,      #True, #True)
    DSPlot::InitContext(@gCtxMeter,   #GAD_CANVAS_METER,   #True, #True)
    DSPlot::InitContext(@gCtxSpectro, #GAD_CANVAS_SPECTRO, #True, #True)
    DSPlot::InitContext(@gCtxPhase, #GAD_CANVAS_PHASE, #True, #True)
   
    gCtxSpec\EnablePeakHold = #True
    gCtxSpec\PeakDecayDB    = 0.25

    _GenerateTestSignals()
    _RenderAllPlots()
    SetGadgetState(#GAD_CHECK_LIVE, #True)
    DSPlot::ResetPeakHold(@gCtxSpec)
    AddWindowTimer(0, #TIMER_LIVE, 25)

    Define ev.i, gad.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        gad = EventGadget()
        Select gad
          Case #GAD_COMBO_THEME : DSPlot::InitTheme(@gTheme, GetGadgetState(#GAD_COMBO_THEME)) : _RenderAllPlots()
          Case #GAD_CHECK_LOG   : _RenderPlot(#GAD_CANVAS_SPEC)
          Case #GAD_CANVAS_WAVE    : If DSPlot::HandleEvent(@gCtxWave,    EventType(), @gTheme) : _RenderPlot(gad) : EndIf
          Case #GAD_CANVAS_SPEC    : If DSPlot::HandleEvent(@gCtxSpec,    EventType(), @gTheme) : _RenderPlot(gad) : EndIf
          Case #GAD_CANVAS_SPECTRO
            If DSPlot::HandleEvent(@gCtxSpectro, EventType(), @gTheme)
              _RenderPlot(gad)
            EndIf
          Case #GAD_CANVAS_CURVES  : If DSPlot::HandleEvent(@gCtxCurves,  EventType(), @gTheme) : _RenderPlot(gad) : EndIf
          Case #GAD_CANVAS_XY      : If DSPlot::HandleEvent(@gCtxXY,      EventType(), @gTheme) : _RenderPlot(gad) : EndIf
          Case #GAD_COMBO_PHASEMODE : _RenderPlot(#GAD_CANVAS_PHASE)
          Case #GAD_CHECK_LOG       : _RenderPlot(#GAD_CANVAS_SPEC) : _RenderPlot(#GAD_CANVAS_SPECTRO) : _RenderPlot(#GAD_CANVAS_PHASE)
          Case #GAD_CANVAS_PHASE    : If DSPlot::HandleEvent(@gCtxPhase, EventType(), @gTheme) : _RenderPlot(gad) : EndIf
       EndSelect
      EndIf
      
      If ev = #PB_Event_Timer And EventTimer() = #TIMER_LIVE
        _UpdateLiveFrame()
      ElseIf ev = #PB_Event_Gadget
        gad = EventGadget()
        Select gad
          Case #GAD_CHECK_LIVE
            If GetGadgetState(#GAD_CHECK_LIVE)
              DSPlot::ResetPeakHold(@gCtxSpec)
              AddWindowTimer(0, #TIMER_LIVE, 25)
            Else
              RemoveWindowTimer(0, #TIMER_LIVE)
            EndIf
          ; ... keep existing Case handlers (#GAD_COMBO_THEME, #GAD_CHECK_LOG, canvases) ...
        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow

    DSPlot::FreeContext(@gCtxWave) : DSPlot::FreeContext(@gCtxSpec)
    DSPlot::FreeContext(@gCtxSpectro) : DSPlot::FreeContext(@gCtxCurves)
    DSPlot::FreeContext(@gCtxXY) : DSPlot::FreeContext(@gCtxMeter)
    DSPlot::FreeContext(@gCtxPhase)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 1626
; FirstLine = 1586
; Folding = -------
; EnableXP
; DPIAware