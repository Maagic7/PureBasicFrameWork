
; ============================================================================
; MODULE      : ImgFFT
; DESCRIPTION : Frequency-Domain Image Processing & Demo Effects (2D-FFT)
; REQUIRES    : Module IMG, Module DSP
; ============================================================================

; ==========================================================================
; FREQUENCY-DOMAIN DEMO TOOLKIT OVERVIEW
; ==========================================================================
; * GaussianFreqFilterImage():
;   Acts as a Photoshop-style High-Pass filter (HighPass = #True) for crisp
;   detail extraction, or a silky-smooth Gaussian Low-Pass blur for arbitrarily
;   large radii without kernel-size performance penalties or pixel artifacts.
;
; * BandPassRingImage():
;   Great for real-time audio-reactive demo effects. Animating InnerRadius and
;   OuterRadius outward to the beat of music turns any static image into
;   pulsating, glowing contour waves.
;
; * SynthesizeTextureImage():
;   A secret weapon for 3D demos. Feed any natural photo (e.g., smoke, rock,
;   clouds, water) into this function to generate a completely new, 100%
;   seamless, tileable texture without visible wrap-around edges.
;
; * RenderSpectrumImage():
;   Visualizes the centered logarithmic magnitude spectrum. Ideal for
;   debugging periodic image noise (scanlines/moiré) or as a sci-fi frequency
;   analyzer overlay on screen.
;
; * LensBlurImage() & CorrelatePatternImage():
;   Uses complex multiplication and conjugation to simulate true optical
;   camera bokeh with custom aperture shapes, or to locate matching phase
;   structures (template matching) inside a scene.

; * PhaseShiftImage():
;   Performs a mathematically exact, lossless subpixel cyclic shift via linear
;   phase rotation. Allows fractional pixel scrolling (e.g., 0.15 px/frame)
;   without any interpolation blur or degradation over time.
;
; * PhaseWaveWarpImage():
;   Modulates phase angles directly with a sine wave, creating an organic
;   liquid or hologram-like ripple where frequency bands oscillate independently.
;   Applying slightly different PhaseOffsets per RGB channel produces vivid
;   chromatic hologram dispersion effects.

; ==========================================================================

; XIncludeFile " PbFw_Module_ImageFFT.Pb"    ; ImgFFT::    Image FFT Modul (Fast Fourier Transformation Image processing)

;- ----------------------------------------------------------------------
;- Include Files
;- ----------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"             ; PbFw::      FrameWork control Module
XIncludeFile "..\PbFw_Module_PX.pb"               ; PX::        Purebasic Extention Module
XIncludeFile "..\PbFw_Module_Debug.pb"            ; DBG::       Debug Module
XIncludeFile "..\Grafics\PbFw_Module_Image.Pb"    ; IMG::       Image Modul
XIncludeFile "..\DSP\PbFw_Module_DSP.pb"          ; DSP::       Digital Signal Processing
XIncludeFile "..\Math\PbFw_Module_Complex.pb"     ; Complex::   Complex Math Module

DeclareModule ImgFFT

  ; --------------------------------------------------------------------------
  ; 1. Conversions (Image <-> 2D Split Signal Arrays)
  ; --------------------------------------------------------------------------
  Declare.i BufferToSignal2D(*pBuffer, *ImageInfo.IMG::TImageInfo, Array Real.d(2), Array Imag.d(2), Channel.i=IMG::#IMG_Channel_All)
  Declare.i ImageToSignal2D(PbImageNo, Array Real.d(2), Array Imag.d(2), Channel.i=IMG::#IMG_Channel_All)

  Declare.i Signal2DToBuffer(Array Real.d(2), *pBuffer, *ImageInfo.IMG::TImageInfo, Channel.i=IMG::#IMG_Channel_All)
  Declare.i Signal2DToImage(Array Real.d(2), PbImageNo, Channel.i=IMG::#IMG_Channel_All)
  
  ; --------------------------------------------------------------------------
  ; Public Declarations: Frequency Domain / Complex Conversions
  ; --------------------------------------------------------------------------
  Declare.i BufferToComplex2D(*pBuffer, *ImageInfo.TImageInfo, Array Dest.Complex::TComplex(2), Channel.i=IMG::#IMG_Channel_All)
  Declare.i ImageToComplex2D(PbImageNo, Array Dest.Complex::TComplex(2), Channel.i=IMG::#IMG_Channel_All)

  Declare.i Complex2DToBuffer(Array Source.Complex::TComplex(2), *pBuffer, *ImageInfo.TImageInfo, Channel.i=IMG::#IMG_Channel_All)
  Declare.i Complex2DToImage(Array Source.Complex::TComplex(2), PbImageNo, Channel.i=IMG::#IMG_Channel_All)

  ; --------------------------------------------------------------------------
  ; 2. High-Level Frequency Filters & Demo Effects
  ; --------------------------------------------------------------------------
  ;Declare.i PhaseSwapImage(PbImageMag, PbImagePhase, PbImageDest, Blend.d=1.0, Channel.i=IMG::#IMG_Channel_All)
  
  ; Applies a custom optical aperture kernel (Bokeh / Lens Blur) via frequency-domain convolution.
  ; PbImageSrc and PbImageKernel must have identical dimensions (powers of 2).
  Declare.i LensBlurImage(PbImageSrc, PbImageKernel, PbImageDest, Channel.i=IMG::#IMG_Channel_All)

  ; Performs 2D phase-sensitive cross-correlation to locate PbImagePattern inside PbImageSrc.
  ; Writes a correlation heatmap into PbImageDest (brightest pixel = best match position).
  Declare.i CorrelatePatternImage(PbImageSrc, PbImagePattern, PbImageDest, Channel.i=IMG::#IMG_Channel_All)
  
  ; --------------------------------------------------------------------------
  ; 3. Spectral Filters & Procedural Generators (Frequency Domain)
  ; --------------------------------------------------------------------------
  
  ; Shifts zero-frequency component to the center of the spectrum (and back).
  Declare.i FFTShift2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i)

  ; Smooth Gaussian Low-Pass (Blur) or High-Pass (Edge/Detail) filter in frequency domain.
  ; CutoffRadius: Frequency radius in pixels (e.g., 10.0 to 100.0).
  ; HighPass: #False = Smooth Blur (Low-Pass), #True = Detail/Edge Extraction (High-Pass).
  Declare.i GaussianFreqFilterImage(PbImageSrc, PbImageDest, CutoffRadius.d, HighPass.i=#False, Channel.i=IMG::#IMG_Channel_All)

  ; Band-Pass Ring Filter: Isolates a specific spatial frequency band (creates glowing contour/water effects).
  Declare.i BandPassRingImage(PbImageSrc, PbImageDest, InnerRadius.d, OuterRadius.d, Channel.i=IMG::#IMG_Channel_All)

  ; Procedural Texture Synthesizer: Keeps magnitudes, randomizes phases -> 100% seamless tileable textures!
  Declare.i SynthesizeTextureImage(PbImageSrc, PbImageDest, Seed.i=0, Channel.i=IMG::#IMG_Channel_All)

  ; Visualizes the logarithmic Magnitude Spectrum (the classic star-shaped FFT plot).
  Declare.i RenderSpectrumImage(PbImageSrc, PbImageDest, Channel.i=IMG::#IMG_Channel_All)
  
  ; Performs an exact, lossless subpixel cyclic shift in the frequency domain.
  ; ShiftX and ShiftY can be fractional values (e.g. 12.35 pixels) without any blur.
  Declare.i PhaseShiftImage(PbImageSrc, PbImageDest, ShiftX.d, ShiftY.d, Channel.i=IMG::#IMG_Channel_All)

  ; Modulates the phase spectrum with a sine wave, creating an organic liquid/hologram warp.
  Declare.i PhaseWaveWarpImage(PbImageSrc, PbImageDest, Amplitude.d=1.5, Frequency.d=0.1, PhaseOffset.d=0.0, Channel.i=IMG::#IMG_Channel_All)
  
  ; Modulates a pre-transformed 2D image spectrum with a 1D complex audio FFT array.
  ; MagBlend:   0.0 = original image contrast, >0.0 = radial audio magnitude boost (e.g. 0.5)
  ; PhaseBlend: 0.0 = original image shape, 0.05..0.3 = audio-reactive holographic wave warp
  Declare.i ModulateSpectrumWithAudio(Array SrcImgZ.Complex::TComplex(2), Array DstImgZ.Complex::TComplex(2), Array AudioZ.Complex::TComplex(1), Width.i, Height.i, AudioBins.i, MagBlend.d=0.5, PhaseBlend.d=0.15)
  
EndDeclareModule

Module ImgFFT
  EnableExplicit
  
  #PbFwCfg_Module_CheckPointerException = #True
  
  ; Here go your BufferToSignal2D, ImageToSignal2D, Signal2DToBuffer, Signal2DToImage
  ; and PhaseSwapImage implementations using IMG:: and DSP:: calls.
  
  ; --------------------------------------------------------------------------
  ; Frequency Domain / 2D Signal Conversions
  ; --------------------------------------------------------------------------

  Procedure.i BufferToSignal2D(*pBuffer, *ImageInfo.IMG::TImageInfo, Array Real.d(2), Array Imag.d(2), Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : BufferToSignal2D
  ; DESC : Extracts a color channel or Rec. 601 luminance into split 2D Double arrays
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Real())     : Target 2D array for real part (resized automatically)
  ; VAR(Imag())     : Target 2D array for imaginary part (resized & zeroed automatically)
  ; VAR(Channel)    : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Luma)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, IsBGR
    Protected.d r, g, b, a

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And IMG::CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & (#PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR)
        IsBGR = #True
      EndIf
      
      ; Step 2: Allocate and zero-initialize both 2D arrays
      Dim Real.d(*ImageInfo\imgWidth - 1, *ImageInfo\imgHeight - 1)
      Dim Imag.d(*ImageInfo\imgWidth - 1, *ImageInfo\imgHeight - 1)

      ; Step 3: Read channel values into Real() array
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            If IsBGR
              b = \ch[0]
              g = \ch[1]
              r = \ch[2]
            Else
              r = \ch[0]
              g = \ch[1]
              b = \ch[2]
            EndIf

            If BytesPerPixel = 4
              a = \ch[3]
            Else
              a = 255.0
            EndIf

            Select Channel
              Case IMG::#IMG_Channel_Red   : Real(X, Y) = r
              Case IMG::#IMG_Channel_Green : Real(X, Y) = g
              Case IMG::#IMG_Channel_Blue  : Real(X, Y) = b
              Case IMG::#IMG_Channel_Alpha : Real(X, Y) = a
              Default                      : Real(X, Y) = 0.299 * r + 0.587 * g + 0.114 * b
            EndSelect

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i ImageToSignal2D(PbImageNo, Array Real.d(2), Array Imag.d(2), Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : ImageToSignal2D
  ; DESC : Extracts a color channel or luminance from a PureBasic Image into split 2D arrays
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Real())    : Target 2D array for real part (resized automatically)
  ; VAR(Imag())    : Target 2D array for imaginary part (resized & zeroed automatically)
  ; VAR(Channel)   : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Luma)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.IMG::TImageInfo
    Protected *buf, ret

    ret = IMG::InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = BufferToSignal2D(*buf, ImageInfo, Real(), Imag(), Channel)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i Signal2DToBuffer(Array Real.d(2), *pBuffer, *ImageInfo.IMG::TImageInfo, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : Signal2DToBuffer
  ; DESC : Writes a 2D Double array into a pixel buffer (clamped 0..255)
  ; VAR(Real())     : Source 2D array matching image dimensions
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Channel)    : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Grayscale)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, IsBGR, Val

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer, pixel format and array bounds
    If *pBuffer And IMG::CheckPixelFormat(*ImageInfo)
      If ArraySize(Real(), 1) < (*ImageInfo\imgWidth - 1) Or ArraySize(Real(), 2) < (*ImageInfo\imgHeight - 1)
        ProcedureReturn #False
      EndIf

      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & (#PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR)
        IsBGR = #True
      EndIf

      ; Step 2: Clamp values to 0..255 and write to target channel(s)
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          Val = Int(Round(Real(X, Y), #PB_Round_Nearest))
          If Val < 0   : Val = 0   : EndIf
          If Val > 255 : Val = 255 : EndIf

          With *pPix
            Select Channel
              Case IMG::#IMG_Channel_Red
                If IsBGR : \ch[2] = Val : Else : \ch[0] = Val : EndIf
              Case IMG::#IMG_Channel_Green
                \ch[1] = Val
              Case IMG::#IMG_Channel_Blue
                If IsBGR : \ch[0] = Val : Else : \ch[2] = Val : EndIf
              Case IMG::#IMG_Channel_Alpha
                If BytesPerPixel = 4 : \ch[3] = Val : EndIf
              Default ; #IMG_Channel_All -> Write grayscale across R, G, B
                \ch[0] = Val
                \ch[1] = Val
                \ch[2] = Val
            EndSelect

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i Signal2DToImage(Array Real.d(2), PbImageNo, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : Signal2DToImage
  ; DESC : Writes a 2D Double array directly into a PureBasic Image
  ; VAR(Real())    : Source 2D array matching image dimensions
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Channel)   : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Grayscale)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.IMG::TImageInfo
    Protected *buf, ret

    ret = IMG::InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = Signal2DToBuffer(Real(), *buf, ImageInfo, Channel)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
  
  ; --------------------------------------------------------------------------
  ; Frequency Domain / Complex Conversions
  ; --------------------------------------------------------------------------

  Procedure.i BufferToComplex2D(*pBuffer, *ImageInfo.IMG::TImageInfo, Array Dest.Complex::TComplex(2), Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : BufferToComplex2D
  ; DESC : Extracts a color channel or Rec. 601 luminance into a 2D Complex array
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Dest())     : Target 2D Complex array (will be resized automatically)
  ; VAR(Channel)    : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Luma)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, IsBGR
    Protected.d r, g, b, a

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And IMG::CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & (#PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR)
        IsBGR = #True
      EndIf

      Dim Dest.Complex::TComplex(*ImageInfo\imgWidth - 1, *ImageInfo\imgHeight - 1)

      ; Step 2: Read channel values into real part, set imaginary part to 0.0
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            If IsBGR
              b = \ch[0]
              g = \ch[1]
              r = \ch[2]
            Else
              r = \ch[0]
              g = \ch[1]
              b = \ch[2]
            EndIf

            If BytesPerPixel = 4
              a = \ch[3]
            Else
              a = 255.0
            EndIf

            Select Channel
              Case IMG::#IMG_Channel_Red   : Dest(X, Y)\re = r
              Case IMG::#IMG_Channel_Green : Dest(X, Y)\re = g
              Case IMG::#IMG_Channel_Blue  : Dest(X, Y)\re = b
              Case IMG::#IMG_Channel_Alpha : Dest(X, Y)\re = a
              Default                 : Dest(X, Y)\re = 0.299 * r + 0.587 * g + 0.114 * b
            EndSelect
            Dest(X, Y)\im = 0.0

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i ImageToComplex2D(PbImageNo, Array Dest.Complex::TComplex(2), Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : ImageToComplex2D
  ; DESC : Extracts a color channel or luminance from a PureBasic Image into a 2D Complex array
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Dest())    : Target 2D Complex array (will be resized automatically)
  ; VAR(Channel)   : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Luma)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.IMG::TImageInfo
    Protected *buf, ret

    ret = IMG::InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = BufferToComplex2D(*buf, ImageInfo, Dest(), Channel)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i Complex2DToBuffer(Array Source.Complex::TComplex(2), *pBuffer, *ImageInfo.IMG::TImageInfo, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : Complex2DToBuffer
  ; DESC : Writes the real part of a 2D Complex array into a pixel buffer (clamped 0..255)
  ; VAR(Source())   : Source 2D Complex array matching image dimensions
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Channel)    : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Grayscale)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, IsBGR, Val

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer, pixel format and array bounds
    If *pBuffer And IMG::CheckPixelFormat(*ImageInfo)
      If ArraySize(Source(), 1) < (*ImageInfo\imgWidth - 1) Or ArraySize(Source(), 2) < (*ImageInfo\imgHeight - 1)
        ProcedureReturn #False
      EndIf

      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & (#PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR)
        IsBGR = #True
      EndIf

      ; Step 2: Clamp real part to 0..255 and write to target channel(s)
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          Val = Int(Round(Source(X, Y)\re, #PB_Round_Nearest))
          If Val < 0   : Val = 0   : EndIf
          If Val > 255 : Val = 255 : EndIf

          With *pPix
            Select Channel
              Case IMG::#IMG_Channel_Red
                If IsBGR : \ch[2] = Val : Else : \ch[0] = Val : EndIf
              Case IMG::#IMG_Channel_Green
                \ch[1] = Val
              Case IMG::#IMG_Channel_Blue
                If IsBGR : \ch[0] = Val : Else : \ch[2] = Val : EndIf
              Case IMG::#IMG_Channel_Alpha
                If BytesPerPixel = 4 : \ch[3] = Val : EndIf
              Default ; #IMG_Channel_All -> Write grayscale across R, G, B
                \ch[0] = Val
                \ch[1] = Val
                \ch[2] = Val
            EndSelect

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i Complex2DToImage(Array Source.Complex::TComplex(2), PbImageNo, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : Complex2DToImage
  ; DESC : Writes the real part of a 2D Complex array directly into a PureBasic Image
  ; VAR(Source())  : Source 2D Complex array matching image dimensions
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Channel)   : #IMG_Channel_Red/Green/Blue/Alpha or #IMG_Channel_All (Grayscale)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.IMG::TImageInfo
    Protected *buf, ret

    ret = IMG::InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = Complex2DToBuffer(Source(), *buf, ImageInfo, Channel)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  ; --------------------------------------------------------------------------
  ; Advanced Complex Frequency Operations (using Complex:: and DSP::)
  ; --------------------------------------------------------------------------

  Procedure.i LensBlurImage(PbImageSrc, PbImageKernel, PbImageDest, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : LensBlurImage
  ; DESC : Convolves an image with an arbitrary aperture kernel (Bokeh effect)
  ; VAR(PbImageSrc)    : Source PureBasic #Image (Width/Height = 2^n)
  ; VAR(PbImageKernel) : Aperture shape #Image (same size, white shape on black)
  ; VAR(PbImageDest)   : Target PureBasic #Image for the blurred result
  ; VAR(Channel)       : Target color channel or #IMG_Channel_All (Luma)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d KernelSum
    Protected Dim SrcZ.Complex::TComplex(0, 0)
    Protected Dim KerZ.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageKernel) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)

    If ImageWidth(PbImageKernel) <> W Or ImageHeight(PbImageKernel) <> H
      ProcedureReturn #False
    EndIf

    ; 1. Convert both images into 2D Complex arrays
    ImageToComplex2D(PbImageSrc, SrcZ(), Channel)
    ImageToComplex2D(PbImageKernel, KerZ(), IMG::#IMG_Channel_All)

    ; 2. Normalize the aperture kernel so overall image brightness stays constant
    For y = 0 To H - 1
      For x = 0 To W - 1
        KernelSum + KerZ(x, y)\re
      Next
    Next

    If KernelSum > 0.0
      For y = 0 To H - 1
        For x = 0 To W - 1
          KerZ(x, y)\re / KernelSum
        Next
      Next
    EndIf

    ; 3. Transform both into the frequency domain
    DSP::FFT2D_cmplx(SrcZ(), W, H)
    DSP::FFT2D_cmplx(KerZ(), W, H)

    ; 4. Convolution Theorem: Point-wise complex multiplication in frequency domain!
    For y = 0 To H - 1
      For x = 0 To W - 1
        Complex::CMul(SrcZ(x, y), SrcZ(x, y), KerZ(x, y))
      Next
    Next

    ; 5. Inverse FFT back to spatial domain and write to destination image
    DSP::IFFT2D_cmplx(SrcZ(), W, H)
    ProcedureReturn Complex2DToImage(SrcZ(), PbImageDest, Channel)
  EndProcedure

  Procedure.i CorrelatePatternImage(PbImageSrc, PbImagePattern, PbImageDest, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : CorrelatePatternImage
  ; DESC : Finds matching phase structures between two images via Cross-Correlation
  ; VAR(PbImageSrc)     : Main scene #Image (Width/Height = 2^n)
  ; VAR(PbImagePattern) : Pattern #Image to search for (same size, padded with black)
  ; VAR(PbImageDest)    : Output heatmap #Image (brightest peak = match coordinate)
  ; VAR(Channel)        : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d MaxVal, Scale
    Protected Dim SrcZ.Complex::TComplex(0, 0)
    Protected Dim PatZ.Complex::TComplex(0, 0)
    Protected TempConj.Complex::TComplex

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImagePattern) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)

    ; 1. Load scene and search pattern into 2D Complex arrays
    ImageToComplex2D(PbImageSrc, SrcZ(), Channel)
    ImageToComplex2D(PbImagePattern, PatZ(), Channel)

    ; 2. Transform both into frequency domain
    DSP::FFT2D_cmplx(SrcZ(), W, H)
    DSP::FFT2D_cmplx(PatZ(), W, H)

    ; 3. Cross-Correlation: Multiply SrcZ with Complex Conjugate of PatZ
    ;    Why: Conjugating subtracts the phases; where phases align, waves sum up!
    For y = 0 To H - 1
      For x = 0 To W - 1
        TempConj\re =  PatZ(x, y)\re
        TempConj\im = -PatZ(x, y)\im   ; Conjungate    
        ;Complex::CConj(TempConj)
        
        Complex::CMul(SrcZ(x, y), SrcZ(x, y), TempConj)
      Next
    Next

    ; 4. Transform back to spatial domain
    DSP::IFFT2D_cmplx(SrcZ(), W, H)

    ; 5. Auto-normalize correlation peaks to 0..255 so the match spot becomes visible
    MaxVal = 0.00001
    For y = 0 To H - 1
      For x = 0 To W - 1
        If SrcZ(x, y)\re > MaxVal : MaxVal = SrcZ(x, y)\re : EndIf
      Next
    Next

    Scale = 255.0 / MaxVal
    For y = 0 To H - 1
      For x = 0 To W - 1
        SrcZ(x, y)\re * Scale
      Next
    Next

    ProcedureReturn Complex2DToImage(SrcZ(), PbImageDest, IMG::#IMG_Channel_All)
  EndProcedure
  
  ; --------------------------------------------------------------------------
  ; Spectral Filters & Procedural Generators
  ; --------------------------------------------------------------------------

  Procedure.i FFTShift2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i)
  ; ======================================================================
  ; NAME : FFTShift2D_cmplx
  ; DESC : Swaps quadrants (1<->3, 2<->4) so DC (0 Hz) sits at center (W/2, H/2)
  ; VAR(Z())    : 2D Complex spectrum array
  ; VAR(Width)  : Array width (power of 2)
  ; VAR(Height) : Array height (power of 2)
  ; RET : #True on success
  ; ======================================================================
    Protected.i HalfW, HalfH, x, y
    Protected Temp.Complex::TComplex

    HalfW = Width >> 1
    HalfH = Height >> 1

    For y = 0 To HalfH - 1
      For x = 0 To HalfW - 1
        ; Swap Top-Left (x, y) with Bottom-Right (x + HalfW, y + HalfH)
        Temp = Z(x, y)
        Z(x, y) = Z(x + HalfW, y + HalfH)
        Z(x + HalfW, y + HalfH) = Temp

        ; Swap Top-Right (x + HalfW, y) with Bottom-Left (x, y + HalfH)
        Temp = Z(x + HalfW, y)
        Z(x + HalfW, y) = Z(x, y + HalfH)
        Z(x, y + HalfH) = Temp
      Next
    Next

    ProcedureReturn #True
  EndProcedure

  Procedure.i GaussianFreqFilterImage(PbImageSrc, PbImageDest, CutoffRadius.d, HighPass.i=#False, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : GaussianFreqFilterImage
  ; DESC : Applies a ringing-free Gaussian Low-Pass (Blur) or High-Pass (Edge) filter
  ; VAR(PbImageSrc)   : Source PureBasic #Image (Width/Height = 2^n)
  ; VAR(PbImageDest)  : Target PureBasic #Image
  ; VAR(CutoffRadius) : Filter radius in frequency bins (e.g. 15.0 = strong blur, 80.0 = mild)
  ; VAR(HighPass)     : #False = Low-Pass Blur, #True = High-Pass Edge/Detail extraction
  ; VAR(Channel)      : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d cx, cy, dx, dy, DistSq, TwoSigmaSq, Weight
    Protected Dim Z.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageDest) Or CutoffRadius <= 0.0
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)
    cx = W * 0.5
    cy = H * 0.5
    TwoSigmaSq = 2.0 * CutoffRadius * CutoffRadius

    ; 1. Transform to frequency domain & center 0 Hz
    ImageToComplex2D(PbImageSrc, Z(), Channel)
    DSP::FFT2D_cmplx(Z(), W, H)
    FFTShift2D_cmplx(Z(), W, H)

    ; 2. Apply Gaussian radial attenuation (preserves Phase completely!)
    For y = 0 To H - 1
      dy = y - cy
      For x = 0 To W - 1
        dx = x - cx
        DistSq = dx * dx + dy * dy
        Weight = Exp(-DistSq / TwoSigmaSq)

        If HighPass
          Weight = 1.0 - Weight
        EndIf

        Z(x, y)\re * Weight
        Z(x, y)\im * Weight
      Next
    Next

    ; 3. Unshift quadrants & transform back to spatial domain
    FFTShift2D_cmplx(Z(), W, H)
    DSP::IFFT2D_cmplx(Z(), W, H)

    ; Shift mid-gray (+128) for High-Pass visualization (like Photoshop's High Pass filter)
    If HighPass
      For y = 0 To H - 1
        For x = 0 To W - 1
          Z(x, y)\re + 128.0
        Next
      Next
    EndIf

    ProcedureReturn Complex2DToImage(Z(), PbImageDest, Channel)
  EndProcedure

  Procedure.i BandPassRingImage(PbImageSrc, PbImageDest, InnerRadius.d, OuterRadius.d, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : BandPassRingImage
  ; DESC : Isolates a specific ring of spatial frequencies (cool neon/contour demo effect)
  ; VAR(PbImageSrc)  : Source PureBasic #Image (Width/Height = 2^n)
  ; VAR(PbImageDest) : Target PureBasic #Image
  ; VAR(InnerRadius) : Inner cutoff frequency radius in pixels
  ; VAR(OuterRadius) : Outer cutoff frequency radius in pixels
  ; VAR(Channel)     : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d cx, cy, dx, dy, Dist
    Protected Dim Z.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)
    cx = W * 0.5
    cy = H * 0.5

    ImageToComplex2D(PbImageSrc, Z(), Channel)
    DSP::FFT2D_cmplx(Z(), W, H)
    FFTShift2D_cmplx(Z(), W, H)

    For y = 0 To H - 1
      dy = y - cy
      For x = 0 To W - 1
        dx = x - cx
        Dist = Sqr(dx * dx + dy * dy)
        If Dist < InnerRadius Or Dist > OuterRadius
          Z(x, y)\re = 0.0
          Z(x, y)\im = 0.0
        EndIf
      Next
    Next

    FFTShift2D_cmplx(Z(), W, H)
    DSP::IFFT2D_cmplx(Z(), W, H)

    ; Add +128 offset so negative wave troughs remain visible
    For y = 0 To H - 1
      For x = 0 To W - 1
        Z(x, y)\re + 128.0
      Next
    Next

    ProcedureReturn Complex2DToImage(Z(), PbImageDest, Channel)
  EndProcedure

  Procedure.i SynthesizeTextureImage(PbImageSrc, PbImageDest, Seed.i=0, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : SynthesizeTextureImage
  ; DESC : Keeps original magnitude spectrum but randomizes phases to create
  ; DESC : 100% seamless, tileable organic textures (clouds, noise, marble)
  ; VAR(PbImageSrc)  : Reference texture #Image (Width/Height = 2^n)
  ; VAR(PbImageDest) : Target PureBasic #Image
  ; VAR(Seed)        : Random seed (0 = keep current seed)
  ; VAR(Channel)     : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d Mag, RandPhase
    Protected Dim Z.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    If Seed <> 0 : RandomSeed(Seed) : EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)

    ImageToComplex2D(PbImageSrc, Z(), Channel)
    DSP::FFT2D_cmplx(Z(), W, H)

    ; Keep DC component (0,0) untouched so overall image brightness remains identical!
    For y = 0 To H - 1
      For x = 0 To W - 1
        If x <> 0 Or y <> 0
          Mag = Sqr(Z(x, y)\re * Z(x, y)\re + Z(x, y)\im * Z(x, y)\im)
          ; Generate random angle between -PI and +PI
          RandPhase = (Random(1000000) / 500000.0 - 1.0) * #PI
          Z(x, y)\re = Mag * Cos(RandPhase)
          Z(x, y)\im = Mag * Sin(RandPhase)
        EndIf
      Next
    Next

    DSP::IFFT2D_cmplx(Z(), W, H)
    ProcedureReturn Complex2DToImage(Z(), PbImageDest, Channel)
  EndProcedure

  Procedure.i RenderSpectrumImage(PbImageSrc, PbImageDest, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : RenderSpectrumImage
  ; DESC : Renders the centered logarithmic Magnitude Spectrum of an image
  ; VAR(PbImageSrc)  : Source PureBasic #Image (Width/Height = 2^n)
  ; VAR(PbImageDest) : Output PureBasic #Image showing the frequency plot
  ; VAR(Channel)     : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d Mag, MaxLog, Scale
    Protected Dim Z.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)

    ImageToComplex2D(PbImageSrc, Z(), Channel)
    DSP::FFT2D_cmplx(Z(), W, H)
    FFTShift2D_cmplx(Z(), W, H)

    ; Compute log(1 + Magnitude) because the DC peak is millions of times brighter than high frequencies
    MaxLog = 0.00001
    For y = 0 To H - 1
      For x = 0 To W - 1
        Mag = Log(1.0 + Sqr(Z(x, y)\re * Z(x, y)\re + Z(x, y)\im * Z(x, y)\im))
        Z(x, y)\re = Mag
        If Mag > MaxLog : MaxLog = Mag : EndIf
      Next
    Next

    Scale = 255.0 / MaxLog
    For y = 0 To H - 1
      For x = 0 To W - 1
        Z(x, y)\re * Scale
      Next
    Next

    ProcedureReturn Complex2DToImage(Z(), PbImageDest, IMG::#IMG_Channel_All)
  EndProcedure

  Procedure.i PhaseShiftImage(PbImageSrc, PbImageDest, ShiftX.d, ShiftY.d, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : PhaseShiftImage
  ; DESC : Shifts an image by arbitrary fractional subpixels without blurring
  ; VAR(PbImageSrc)  : Source PureBasic #Image (Width/Height = 2^n)
  ; VAR(PbImageDest) : Target PureBasic #Image
  ; VAR(ShiftX)      : Horizontal shift in pixels (supports decimals, e.g. 4.25)
  ; VAR(ShiftY)      : Vertical shift in pixels (supports decimals, e.g. -1.75)
  ; VAR(Channel)     : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d u, v, Angle, CosA, SinA, Re, Im
    Protected Dim Z.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)

    ImageToComplex2D(PbImageSrc, Z(), Channel)
    DSP::FFT2D_cmplx(Z(), W, H)

    ; Apply linear phase ramp: exp(-i * 2 * PI * (u*ShiftX/W + v*ShiftY/H))
    For y = 0 To H - 1
      If y < H >> 1 : v = y : Else : v = y - H : EndIf
      For x = 0 To W - 1
        If x < W >> 1 : u = x : Else : u = x - W : EndIf

        Angle = -2.0 * #PI * ((u * ShiftX) / W + (v * ShiftY) / H)
        CosA = Cos(Angle)
        SinA = Sin(Angle)

        Re = Z(x, y)\re
        Im = Z(x, y)\im

        ; Complex rotation preserves magnitude 100% while shifting phase
        Z(x, y)\re = Re * CosA - Im * SinA
        Z(x, y)\im = Re * SinA + Im * CosA
      Next
    Next

    DSP::IFFT2D_cmplx(Z(), W, H)
    ProcedureReturn Complex2DToImage(Z(), PbImageDest, Channel)
  EndProcedure

  Procedure.i PhaseWaveWarpImage(PbImageSrc, PbImageDest, Amplitude.d=1.5, Frequency.d=0.1, PhaseOffset.d=0.0, Channel.i=IMG::#IMG_Channel_All)
  ; ======================================================================
  ; NAME : PhaseWaveWarpImage
  ; DESC : Warps spatial structure by modulating phase angles with a sine wave
  ; VAR(PbImageSrc)  : Source PureBasic #Image (Width/Height = 2^n)
  ; VAR(PbImageDest) : Target PureBasic #Image
  ; VAR(Amplitude)   : Phase distortion strength in radians (e.g. 0.5 to 3.0)
  ; VAR(Frequency)   : Spatial wave frequency across spectrum bins
  ; VAR(PhaseOffset) : Animation phase offset (increment per frame for motion!)
  ; VAR(Channel)     : Target color channel or #IMG_Channel_All
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected.i W, H, x, y
    Protected.d Angle, CosA, SinA, Re, Im
    Protected Dim Z.Complex::TComplex(0, 0)

    If Not IsImage(PbImageSrc) Or Not IsImage(PbImageDest)
      ProcedureReturn #False
    EndIf

    W = ImageWidth(PbImageSrc)
    H = ImageHeight(PbImageSrc)

    ImageToComplex2D(PbImageSrc, Z(), Channel)
    DSP::FFT2D_cmplx(Z(), W, H)

    ; Keep DC component (0,0) untouched so overall brightness never flickers
    For y = 0 To H - 1
      For x = 0 To W - 1
        If x <> 0 Or y <> 0
          Angle = Amplitude * Sin((x + y) * Frequency + PhaseOffset)
          CosA = Cos(Angle)
          SinA = Sin(Angle)

          Re = Z(x, y)\re
          Im = Z(x, y)\im

          Z(x, y)\re = Re * CosA - Im * SinA
          Z(x, y)\im = Re * SinA + Im * CosA
        EndIf
      Next
    Next

    DSP::IFFT2D_cmplx(Z(), W, H)
    ProcedureReturn Complex2DToImage(Z(), PbImageDest, Channel)
  EndProcedure
  
  ; ==========================================================================
  ; REAL-TIME AUDIO-TO-IMAGE MODULATION WORKFLOW (60 FPS DEMO LOOP)
  ; ==========================================================================
  ; PERFORMANCE NOTE:
  ; Do NOT run the forward 2D-FFT on your static base image every frame!
  ; Pre-transform the image once during initialization, then only apply the
  ; fast spectral modulation and inverse 2D-FFT inside your main render loop.
  ;
  ; STEP 1: INITIALIZATION (Run once before the main loop)
  ;   fftIMG::ImageToComplex2D(#BaseImg, BaseSpecZ())
  ;   DSP::FFT2D_cmplx(BaseSpecZ(), Width, Height)
  ;
  ; STEP 2: MAIN RENDER LOOP (Run every frame)
  ;   1. Transform current 1D audio buffer via DSP::FFT_Radix2_cmplx(AudioZ(), N)
  ;   2. Blend audio magnitude & phase onto the pre-computed image spectrum:
  ;      fftIMG::ModulateSpectrumWithAudio(BaseSpecZ(), FrameSpecZ(), AudioZ(), Width, Height, N/2, 0.5, 0.15)
  ;   3. Transform modulated spectrum back to spatial pixels:
  ;      DSP::IFFT2D_cmplx(FrameSpecZ(), Width, Height)
  ;   4. Write result directly to display image:
  ;      fftIMG::Complex2DToImage(FrameSpecZ(), #ScreenImg)
  ;
  ; PARAMETER TUNING TIPS:
  ;   * MagBlend (e.g., 0.2 to 1.0): Pulses contrast and edges to the beat
  ;     (bass frequencies affect the center/broad shapes, highs affect fine details).
  ;   * PhaseBlend (e.g., 0.05 to 0.30): Warps image contours organically with the
  ;     sound wave. Keep below 0.35 so the original image stays recognizable!
  ; ==========================================================================

  Procedure.i ModulateSpectrumWithAudio(Array SrcImgZ.Complex::TComplex(2), Array DstImgZ.Complex::TComplex(2), Array AudioZ.Complex::TComplex(1), Width.i, Height.i, AudioBins.i, MagBlend.d=0.5, PhaseBlend.d=0.15)
  ; ======================================================================
  ; NAME : ModulateSpectrumWithAudio
  ; DESC : Blends 1D audio FFT magnitude & phase onto a 2D image spectrum in real-time
  ; VAR(SrcImgZ())  : Pre-computed 2D FFT of the base image (shifted or unshifted)
  ; VAR(DstImgZ())  : Output 2D spectrum ready for DSP::IFFT2D_cmplx()
  ; VAR(AudioZ())   : 1D complex FFT array from live audio
  ; VAR(Width)      : Image width (power of 2)
  ; VAR(Height)     : Image height (power of 2)
  ; VAR(AudioBins)  : Number of usable frequency bins in AudioZ() (usually N/2)
  ; VAR(MagBlend)   : Strength of radial audio amplitude modulation (0.0 = off)
  ; VAR(PhaseBlend) : Strength of audio phase warping in radians (0.0 = off, 0.1..0.3 = subtle)
  ; RET : #True on success
  ; ======================================================================
    Protected.i x, y, u, v, BinIdx
    Protected.d MaxDist, Dist, ImgMag, ImgPhase, AudMag, AudPhase, FinalMag, FinalPhase

    MaxDist = Sqr((Width * 0.5) * (Width * 0.5) + (Height * 0.5) * (Height * 0.5))

    For y = 0 To Height - 1
      ; Compute wrapped frequency distance from DC (0,0) without needing FFTShift
      If y < Height >> 1 : v = y : Else : v = y - Height : EndIf
      For x = 0 To Width - 1
        If x < Width >> 1 : u = x : Else : u = x - Width : EndIf

        ; Keep DC component (0,0) untouched so average brightness stays rock-solid
        If u = 0 And v = 0
          DstImgZ(x, y) = SrcImgZ(x, y)
        Else
          ; Map 2D radial frequency distance to 1D audio frequency bin (bass = center, treble = outer)
          Dist = Sqr(u * u + v * v)
          BinIdx = Int((Dist / MaxDist) * (AudioBins - 1))
          If BinIdx < 1 : BinIdx = 1 : EndIf
          If BinIdx >= AudioBins : BinIdx = AudioBins - 1 : EndIf

          ; Extract image magnitude & phase
          ImgMag   = Sqr(SrcImgZ(x, y)\re * SrcImgZ(x, y)\re + SrcImgZ(x, y)\im * SrcImgZ(x, y)\im)
          ImgPhase = ATan2(SrcImgZ(x, y)\re, SrcImgZ(x, y)\im)

          ; Extract audio magnitude & phase for this frequency band
          AudMag   = Sqr(AudioZ(BinIdx)\re * AudioZ(BinIdx)\re + AudioZ(BinIdx)\im * AudioZ(BinIdx)\im)
          AudPhase = ATan2(AudioZ(BinIdx)\re, AudioZ(BinIdx)\im)

          ; Blend both components smoothly
          FinalMag   = ImgMag * (1.0 + AudMag * MagBlend)
          FinalPhase = ImgPhase + AudPhase * PhaseBlend

          DstImgZ(x, y)\re = FinalMag * Cos(FinalPhase)
          DstImgZ(x, y)\im = FinalMag * Sin(FinalPhase)
        EndIf
      Next
    Next

    ProcedureReturn #True
  EndProcedure

EndModule

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 64
; FirstLine = 50
; Folding = ----
; EnableXP
; DPIAware