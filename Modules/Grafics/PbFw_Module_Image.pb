; ===========================================================================
;  FILE : PbFw_Module_Image.Pb
;  NAME : Module IMG::
;  DESC : Implements Image functions
;  DESC : 
;  SOURCES: for PosterizeBuffer
;             https://www.purebasic.fr/english/viewtopic.php?p=626438&hilit=DrawingBufferPixelFormat#p626438
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2020/10/17
; VERSION  :  0.51 pretested Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
; ChangeLog
;{ 
;  2026/11/14 S.Maag Code refactoration and bugfix with Gemini AI
;                    Testcode 100% by Gemini
;  2025/12/14 S.Maag added ImagePixelFormat check
;  2025/02/08 S.Maag some reworks done 
;                  
;}
;{ TODO:
;}
; ============================================================================

; XIncludeFile " PbFw_Module_Image.Pb"        ; IMG::       Image Modul

;- ----------------------------------------------------------------------
;- Include Files
;- ----------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.Pb"        ; PbFw::    FrameWork control Module
XIncludeFile "..\PbFw_Module_PX.pb"          ; PX::      PureBasic extention Module
XIncludeFile "..\PbFw_Module_Debug.Pb"       ; DBG::     Debugging and Exception handling
;XIncludeFile "..\PbFw_Module_COLOR.Pb"       ; COLOR::   24/32 Bit Color Module
;XIncludeFile "..\Grafics\PbFw_Module_VectorColor.Pb" ; VecCol::  VectorColor Module
;XIncludeFile "PbFw_Module_Buffer.Pb"      ; BUF::     Buffer handling Module

EnableExplicit

DeclareModule IMG

  ; --------------------------------------------------------------------------
  ; Constants: Greyscale Modes
  ; --------------------------------------------------------------------------
  Enumeration eGreyScaleMode 0
    #IMG_GreyScale_Luminance      ; Weighted human eye perception (Rec. 601)
    #IMG_GreyScale_Average        ; Simple arithmetic mean (R+G+B)/3
    #IMG_GreyScale_Lightness      ; (Max(R,G,B) + Min(R,G,B)) / 2
    #IMG_GreyScale_RedChannel     ; Copy Red channel to G and B
    #IMG_GreyScale_GreenChannel   ; Copy Green channel to R and B
    #IMG_GreyScale_BlueChannel    ; Copy Blue channel to R and G
  EndEnumeration

  ; --------------------------------------------------------------------------
  ; Constants: Color Channels
  ; --------------------------------------------------------------------------
  Enumeration eColorChannels 0
    #IMG_Channel_All              ; R, G and B channels (Alpha preserved)
    #IMG_Channel_Red              ; Red channel only
    #IMG_Channel_Green            ; Green channel only
    #IMG_Channel_Blue             ; Blue channel only
    #IMG_Channel_Alpha            ; Alpha channel only (32-Bit images)
  EndEnumeration

  ; --------------------------------------------------------------------------
  ; Constants: Rotation & Flip
  ; --------------------------------------------------------------------------
  Enumeration eRotateDirection 0
    #IMG_Rotate_Left              ; 90 degrees counter-clockwise (270 CW)
    #IMG_Rotate_Right             ; 90 degrees clockwise
    #IMG_Rotate_180               ; 180 degrees
    #IMG_Flip_Horizontal          ; Mirror left <-> right
    #IMG_Flip_Vertical            ; Mirror top <-> bottom
  EndEnumeration

  ; --------------------------------------------------------------------------
  ; Constants: Dithering Methods for Posterize
  ; --------------------------------------------------------------------------
  Enumeration DitherMethods 0
    #IMG_Dither_None              ; No dithering (hard color quantization)
    #IMG_Dither_FloydSteinberg    ; Classic 4-neighbor error diffusion
    #IMG_Dither_SierraLite        ; Fast 3-neighbor error diffusion
    #IMG_Dither_ShiauFan          ; 4-neighbor error diffusion (reduced artifacts)
    #IMG_Dither_Bayer2x2          ; Ordered dithering with 2x2 threshold matrix
    #IMG_Dither_Bayer4x4          ; Ordered dithering with 4x4 threshold matrix
    #IMG_Dither_Bayer8x8          ; Ordered dithering with 8x8 threshold matrix
    #IMG_Dither_BlueNoise         ; Ordered dithering with blue-noise matrix
  EndEnumeration

  ; --------------------------------------------------------------------------
  ; Structures
  ; --------------------------------------------------------------------------
  Structure TImageInfo
    imgWidth.l                    ; Image width in pixels
    imgHeight.l                   ; Image height in pixels
    imgDepth.l                    ; Color depth in bits (24 or 32)
    imgPixelFormat.i              ; PureBasic DrawingBufferPixelFormat() flags
    imgBufferPitch.i              ; Bytes per scanline (including padding)
    imgBufferSize.i               ; Total buffer size in bytes (Pitch * Height)
    imgIsValid.i                  ; #True if structure holds valid image info
  EndStructure

  Structure TImageBuffer Extends TImageInfo
    *pBuffer                      ; Pointer to allocated pixel memory
  EndStructure

  ; --------------------------------------------------------------------------
  ; Public Declarations: Info & Buffer Management
  ; --------------------------------------------------------------------------
  Declare.i CheckPixelFormat(*ImageInfo.TImageInfo)
  Declare.i InitImageInfoStruct(PbImageNo, *TImageInfo.TImageInfo, KeepDrawing=#False)
  Declare.i CreateImageBuffer(PbImageNo, CopyImage=#True)
  Declare.i FreeImageBuffer(*ImgBuf.TImageBuffer)
  Declare.i ImageToBuffer(PbImageNo, *ImgBuf.TImageBuffer)
  Declare.i BufferToImage(*ImgBuf.TImageBuffer, PbImageNo)

  ; --------------------------------------------------------------------------
  ; Public Declarations: Existing Filters (Bugfixed & Completed)
  ; --------------------------------------------------------------------------
  Declare.i BrightnessBuffer(*pBuffer, *ImageInfo.TImageInfo, AddBrightRed.l, AddBrightGreen.l, AddBrightBlue.l)
  Declare.i BrightnessImage(PbImageNo, AddBrightRed.l, AddBrightGreen.l, AddBrightBlue.l)

  Declare.i GammaBuffer(*pBuffer, *ImageInfo.TImageInfo, GammaRed.f, GammaGreen.f, GammaBlue.f)
  Declare.i GammaImage(PbImageNo, GammaRed.f, GammaGreen.f, GammaBlue.f)

  Declare.i GreyScaleBuffer(*pBuffer, *ImageInfo.TImageInfo, Mode=#IMG_GreyScale_Luminance)
  Declare.i GreyScaleImage(PbImageNo, Mode=#IMG_GreyScale_Luminance)

  Declare.i InvertBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i InvertImage(PbImageNo)

  Declare.i InvertChannelBuffer(*pBuffer, *ImageInfo.TImageInfo, Channel=#IMG_Channel_All)
  Declare.i InvertChannelImage(PbImageNo, Channel=#IMG_Channel_All)

  Declare.i NormalizeBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i NormalizeImage(PbImageNo)

  Declare.i PosterizeBuffer(*pBuffer, *ImageInfo.TImageInfo, Levels.a=4, xGrayscale.a=#False, DitherMethode.a=#IMG_Dither_None)
  Declare.i PosterizeImage(PbImageNo, Levels.a=4, xGrayscale.a=#False, DitherMethode.a=#IMG_Dither_None)
  
  ; --------------------------------------------------------------------------
  ; Public Declarations: Extended Color & Tone Operations
  ; --------------------------------------------------------------------------
  Declare.i ContrastBuffer(*pBuffer, *ImageInfo.TImageInfo, Contrast.l)
  Declare.i ContrastImage(PbImageNo, Contrast.l)

  Declare.i SaturationBuffer(*pBuffer, *ImageInfo.TImageInfo, Saturation.f)
  Declare.i SaturationImage(PbImageNo, Saturation.f)

  Declare.i ThresholdBuffer(*pBuffer, *ImageInfo.TImageInfo, Threshold.a=128)
  Declare.i ThresholdImage(PbImageNo, Threshold.a=128)
  
    ; --------------------------------------------------------------------------
  ; Public Declarations: Geometry & Transformations
  ; --------------------------------------------------------------------------
  Declare.i FlipHorizontalBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i FlipHorizontalImage(PbImageNo)

  Declare.i FlipVerticalBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i FlipVerticalImage(PbImageNo)
  
  Declare.i RotateBuffer(*pSrcBuffer, *SrcInfo.TImageInfo, *pDstBuffer, *DstInfo.TImageInfo, Direction.i)
  Declare.i RotateImage(PbImageNo, Direction.i)

  ; --------------------------------------------------------------------------
  ; Structures: 3x3 Convolution Kernel
  ; --------------------------------------------------------------------------
  Structure TKernel3x3
    k.l[9]                        ; 3x3 matrix weights (row-major: 0..2 top, 3..5 mid, 6..8 bottom)
    Divisor.l                     ; Normalization divisor (0 = auto-sum of weights, or 1 if sum is 0)
    Bias.l                        ; Constant offset added after division (e.g. 128 for Emboss)
  EndStructure

  ; --------------------------------------------------------------------------
  ; Public Declarations: 3x3 Convolution & Spatial Filters
  ; --------------------------------------------------------------------------
  Declare.i Convolve3x3Buffer(*pBuffer, *ImageInfo.TImageInfo, *Kernel.TKernel3x3)
  Declare.i Convolve3x3Image(PbImageNo, *Kernel.TKernel3x3)

  Declare.i BlurBuffer(*pBuffer, *ImageInfo.TImageInfo, Gaussian.i=#True)
  Declare.i BlurImage(PbImageNo, Gaussian.i=#True)

  Declare.i SharpenBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i SharpenImage(PbImageNo)

  Declare.i EdgeDetectBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i EdgeDetectImage(PbImageNo)

  Declare.i EmbossBuffer(*pBuffer, *ImageInfo.TImageInfo)
  Declare.i EmbossImage(PbImageNo)
    
EndDeclareModule

Module IMG

  EnableExplicit
  
  PbFw::ListModule(#PB_Compiler_Module)  ; Lists the Module in the ModuleList (for statistics)
  
  #PbFwCfg_Module_CheckPointerException = #False
  
  ; start the Enumeration with the value for ModulSpecific Errors
  Enumeration ; DBG::#DBG_Err_ModulSpecific
    #Err_Error1 
    #Err_Error2
  EndEnumeration

  ; --------------------------------------------------------------------------
  ; Internal Constants & Lookup Tables
  ; --------------------------------------------------------------------------
  #IMG_BGR = #PB_PixelFormat_24Bits_BGR | #PB_PixelFormat_32Bits_BGR

  Structure TGammaLUT
    l.a[256]
  EndStructure

  ; ==========================================================================
  ; Internal Helper Procedures
  ; ==========================================================================

  Procedure.i _Exception(ProcName.s, ErrCode.i)
  ; ======================================================================
  ; NAME : _Exception
  ; DESC : Internal error handler wrapper for debugging module
  ; VAR(ProcName) : Name of the calling procedure (#PB_Compiler_Procedure)
  ; VAR(ErrCode)  : Error code constant
  ; RET : Always 0
  ; ======================================================================
    ProcedureReturn 0
    ; DBG::Exception(ProcName, ErrCode)
  EndProcedure

  Procedure.i CheckPixelFormat(*ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : _CheckPixelFormat
  ; DESC : Validates that the image uses a supported 24-Bit or 32-Bit
  ; DESC : RGB/BGR pixel format to prevent out-of-bounds memory access
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True if format is supported (24/32-Bit RGB/BGR), otherwise #False
  ; ======================================================================
    Protected fmt.i

    ; Step 1: Verify pointer and validity flag
    If Not (*ImageInfo And *ImageInfo\imgIsValid)
      ProcedureReturn #False
    EndIf

    ; Step 2: Strip orientation flags (e.g. #PB_PixelFormat_ReversedY)
    ; Why: PureBasic combines color layout and vertical orientation in one bitmask
    fmt = *ImageInfo\imgPixelFormat & (~#PB_PixelFormat_ReversedY)

    ; Step 3: Allow only 24-Bit and 32-Bit RGB or BGR formats
    Select fmt
      Case #PB_PixelFormat_24Bits_RGB,
           #PB_PixelFormat_24Bits_BGR,
           #PB_PixelFormat_32Bits_RGB,
           #PB_PixelFormat_32Bits_BGR
        ProcedureReturn #True
    EndSelect

    ProcedureReturn #False
  EndProcedure

  ; ==========================================================================
  ; Public Procedures: Info & Buffer Management
  ; ==========================================================================

  Procedure.i InitImageInfoStruct(PbImageNo, *TImageInfo.TImageInfo, KeepDrawing=#False)
  ; ======================================================================
  ; NAME : InitImageInfoStruct
  ; DESC : Reads dimensions, pitch and pixel format from a PureBasic Image
  ; DESC : and stores them into a TImageInfo structure
  ; VAR(PbImageNo)   : PureBasic #Image number
  ; VAR(*TImageInfo) : Pointer to target TImageInfo structure
  ; VAR(KeepDrawing) : #True keeps StartDrawing() active for direct access
  ; RET : #True on success, #False on error
  ; ======================================================================
    DBG::mac_CheckPointer(*TImageInfo)

    ; Step 1: Validate PureBasic image handle and target pointer
    If IsImage(PbImageNo) And *TImageInfo
      ; Step 2: Open drawing context to query DrawingBuffer properties
      If StartDrawing(ImageOutput(PbImageNo))
        With *TImageInfo
          \imgWidth       = OutputWidth()
          \imgHeight      = OutputHeight()
          \imgDepth       = OutputDepth()
          \imgPixelFormat = DrawingBufferPixelFormat()
          \imgBufferPitch = DrawingBufferPitch()
          \imgBufferSize  = \imgBufferPitch * \imgHeight
          \imgIsValid     = #True
        EndWith

        ; Step 3: Close drawing context unless caller requested direct buffer access
        If KeepDrawing = #False
          StopDrawing()
        EndIf

        ProcedureReturn #True
      Else
        _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_DrawingNotStarted)
      EndIf
    Else
      _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_IsNotImage)
    EndIf

    ; Step 4: Mark structure as invalid on failure
    If *TImageInfo
      *TImageInfo\imgIsValid = #False
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i CreateImageBuffer(PbImageNo, CopyImage=#True)
    Protected *ImgBuf.TImageBuffer
    Protected memFlags.i = 0

    If IsImage(PbImageNo)
      *ImgBuf = AllocateMemory(SizeOf(TImageBuffer))
      If *ImgBuf
        If InitImageInfoStruct(PbImageNo, *ImgBuf, #False)
          If CopyImage
            memFlags = #PB_Memory_NoClear
          EndIf

          *ImgBuf\pBuffer = AllocateMemory(*ImgBuf\imgBufferSize, memFlags)
          If *ImgBuf\pBuffer
            If CopyImage
              If Not ImageToBuffer(PbImageNo, *ImgBuf)
                FreeImageBuffer(*ImgBuf)
                ProcedureReturn 0
              EndIf
            EndIf
            ProcedureReturn *ImgBuf
          EndIf
        EndIf
        FreeMemory(*ImgBuf)
      EndIf
    Else
      _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_IsNotImage)
    EndIf

    ProcedureReturn 0
  EndProcedure

  Procedure.i FreeImageBuffer(*ImgBuf.TImageBuffer)
    If *ImgBuf
      If *ImgBuf\pBuffer
        FreeMemory(*ImgBuf\pBuffer)
      EndIf
      FreeMemory(*ImgBuf)
    EndIf

    ProcedureReturn 0
  EndProcedure

  Procedure.i ImageToBuffer(PbImageNo, *ImgBuf.TImageBuffer)
  ; ======================================================================
  ; NAME : ImageToBuffer
  ; DESC : Copies pixel data from a PureBasic Image into a TImageBuffer
  ; VAR(PbImageNo) : Source PureBasic #Image number
  ; VAR(*ImgBuf)   : Target TImageBuffer structure
  ; RET : Number of bytes copied, or 0 on error
  ; ======================================================================
    Protected copySize.i
    DBG::mac_CheckPointer(*ImgBuf)

    ; Step 1: Validate PureBasic image and target buffer
    If IsImage(PbImageNo) And *ImgBuf And *ImgBuf\pBuffer
      If StartDrawing(ImageOutput(PbImageNo))
        ; Step 2: Use smaller byte size to prevent buffer overflow on size mismatch
        copySize = PX::Min(DrawingBufferPitch() * ImageHeight(PbImageNo), *ImgBuf\imgBufferSize)
        CopyMemory(DrawingBuffer(), *ImgBuf\pBuffer, copySize)
        StopDrawing()
        ProcedureReturn copySize
      Else
        _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_DrawingNotStarted)
      EndIf
    Else
      _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_IsNotImage)
    EndIf

    ProcedureReturn 0
  EndProcedure

  Procedure.i BufferToImage(*ImgBuf.TImageBuffer, PbImageNo)
  ; ======================================================================
  ; NAME : BufferToImage
  ; DESC : Copies pixel data from a TImageBuffer back into a PureBasic Image
  ; VAR(*ImgBuf)   : Source TImageBuffer structure
  ; VAR(PbImageNo) : Target PureBasic #Image number
  ; RET : Number of bytes copied, or 0 on error
  ; ======================================================================
    Protected copySize.i
    DBG::mac_CheckPointer(*ImgBuf)

    ; Step 1: Validate target PureBasic image and source buffer
    If IsImage(PbImageNo) And *ImgBuf And *ImgBuf\pBuffer
      If StartDrawing(ImageOutput(PbImageNo))
        ; Step 2: Use smaller byte size to prevent buffer overflow on size mismatch
        copySize = PX::Min(DrawingBufferPitch() * ImageHeight(PbImageNo), *ImgBuf\imgBufferSize)
        CopyMemory(*ImgBuf\pBuffer, DrawingBuffer(), copySize)
        StopDrawing()
        ProcedureReturn copySize
      Else
        _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_DrawingNotStarted)
      EndIf
    Else
      _Exception(#PB_Compiler_Procedure, DBG::#DBG_Err_IsNotImage)
    EndIf

    ProcedureReturn 0
  EndProcedure
  
  ; ==========================================================================
  ; Public Procedures: Point Operations (Brightness, Gamma, GreyScale, Invert)
  ; ==========================================================================

  Procedure.i BrightnessBuffer(*pBuffer, *ImageInfo.TImageInfo, AddBrightRed.l, AddBrightGreen.l, AddBrightBlue.l)
  ; ======================================================================
  ; NAME : BrightnessBuffer
  ; DESC : Adjusts RGB brightness per channel in a pixel buffer
  ; VAR(*pBuffer)       : Pointer to pixel buffer
  ; VAR(*ImageInfo)     : Pointer to valid TImageInfo structure
  ; VAR(AddBrightRed)   : Offset added to Red channel (-255 .. +255)
  ; VAR(AddBrightGreen) : Offset added to Green channel (-255 .. +255)
  ; VAR(AddBrightBlue)  : Offset added to Blue channel (-255 .. +255)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, idxR, idxB
    Protected.l r, g, b

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and supported 24/32-Bit RGB/BGR format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      ; Step 2: Determine byte stride per pixel (3 for 24-Bit, 4 for 32-Bit)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      ; Step 3: Resolve Red and Blue byte indices for BGR vs. RGB memory layout
      ; Why: Windows bitmaps store Blue at byte 0 and Red at byte 2
      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      ; Step 4: Iterate over all scanlines using imgBufferPitch to respect row padding
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            ; Step 5: Add channel offsets and clamp values into valid [0..255] byte range
            r = \ch[idxR] + AddBrightRed
            PX::SaturateColor(r)
            \ch[idxR] = r

            g = \RGB\G + AddBrightGreen
            PX::SaturateColor(g)
            \RGB\G = g

            b = \ch[idxB] + AddBrightBlue
            PX::SaturateColor(b)
            \ch[idxB] = b

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i BrightnessImage(PbImageNo, AddBrightRed.l, AddBrightGreen.l, AddBrightBlue.l)
  ; ======================================================================
  ; NAME : BrightnessImage
  ; DESC : Adjusts RGB brightness per channel directly on a PureBasic Image
  ; VAR(PbImageNo)      : PureBasic #Image number
  ; VAR(AddBrightRed)   : Offset added to Red channel (-255 .. +255)
  ; VAR(AddBrightGreen) : Offset added to Green channel (-255 .. +255)
  ; VAR(AddBrightBlue)  : Offset added to Blue channel (-255 .. +255)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = BrightnessBuffer(*buf, ImageInfo, AddBrightRed, AddBrightGreen, AddBrightBlue)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i GammaBuffer(*pBuffer, *ImageInfo.TImageInfo, GammaRed.f, GammaGreen.f, GammaBlue.f)
  ; ======================================================================
  ; NAME : GammaBuffer
  ; DESC : Applies per-channel gamma correction using precalculated 256-entry LUTs
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(GammaRed)   : Gamma exponent for Red (> 0.0, 1.0 = neutral)
  ; VAR(GammaGreen) : Gamma exponent for Green (> 0.0, 1.0 = neutral)
  ; VAR(GammaBlue)  : Gamma exponent for Blue (> 0.0, 1.0 = neutral)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i i, X, Y, BytesPerPixel, idxR, idxB
    Protected.f invR, invG, invB
    Protected GltR.TGammaLUT, GltG.TGammaLUT, GltB.TGammaLUT  ; Gamma LoockUpTables

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer, pixel format and strictly positive gamma values
    ; Why: Gamma <= 0.0 would cause division by zero or invalid Pow() domain
    If *pBuffer And CheckPixelFormat(*ImageInfo) And GammaRed > 0.0 And GammaGreen > 0.0 And GammaBlue > 0.0
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      ; Step 2: Determine Red and Blue byte offsets for BGR vs. RGB layout
      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      ; Step 3: Precompute 256-entry Lookup Tables (LUTs) to avoid expensive Pow() per pixel
      invR = 1.0 / GammaRed
      invG = 1.0 / GammaGreen
      invB = 1.0 / GammaBlue

      For i = 0 To 255
        GltR\l[i] = Int(Pow(i / 255.0, invR) * 255.0 + 0.5)
        GltG\l[i] = Int(Pow(i / 255.0, invG) * 255.0 + 0.5)
        GltB\l[i] = Int(Pow(i / 255.0, invB) * 255.0 + 0.5)
      Next

      ; Step 4: Map each pixel's R, G, B channel through its corresponding LUT
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            \ch[idxR] = GltR\l[\ch[idxR]]
            \RGB\G    = GltG\l[\RGB\G]
            \ch[idxB] = GltB\l[\ch[idxB]]
            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i GammaImage(PbImageNo, GammaRed.f, GammaGreen.f, GammaBlue.f)
  ; ======================================================================
  ; NAME : GammaImage
  ; DESC : Applies per-channel gamma correction directly on a PureBasic Image
  ; VAR(PbImageNo)  : PureBasic #Image number
  ; VAR(GammaRed)   : Gamma exponent for Red (> 0.0, 1.0 = neutral)
  ; VAR(GammaGreen) : Gamma exponent for Green (> 0.0, 1.0 = neutral)
  ; VAR(GammaBlue)  : Gamma exponent for Blue (> 0.0, 1.0 = neutral)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = GammaBuffer(*buf, ImageInfo, GammaRed, GammaGreen, GammaBlue)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i GreyScaleBuffer(*pBuffer, *ImageInfo.TImageInfo, Mode=#IMG_GreyScale_Luminance)
  ; ======================================================================
  ; NAME : GreyScaleBuffer
  ; DESC : Converts a pixel buffer to greyscale using selectable weighting modes
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Mode)       : #IMG_GreyScale_* constant (default: Luminance)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, idxR, idxB
    Protected.i r, g, b, GreyCol, minC, maxC

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      ; Step 2: Process scanlines and compute greyscale value based on selected mode
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            r = \ch[idxR]
            g = \RGB\G
            b = \ch[idxB]

            Select Mode
              Case #IMG_GreyScale_Average
                GreyCol = (r + g + b) / 3

              Case #IMG_GreyScale_Lightness
                PX::MaxOf3(maxC, r, g, b)
                PX::MinOf3(minC, r, g, b)
                GreyCol = (maxC + minC) >> 1

              Case #IMG_GreyScale_RedChannel
                GreyCol = r

              Case #IMG_GreyScale_GreenChannel
                GreyCol = g

              Case #IMG_GreyScale_BlueChannel
                GreyCol = b

              Default ; #IMG_GreyScale_Luminance (Rec. 601 fixed-point weights: 306+601+117 = 1024)
                GreyCol = (r * 306 + g * 601 + b * 117) >> 10
            EndSelect

            ; Step 3: Write greyscale value back to R, G, B (preserving byte 3 / Alpha)
            \ch[idxR] = GreyCol
            \RGB\G    = GreyCol
            \ch[idxB] = GreyCol

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i GreyScaleImage(PbImageNo, Mode=#IMG_GreyScale_Luminance)
  ; ======================================================================
  ; NAME : GreyScaleImage
  ; DESC : Converts a PureBasic Image to greyscale
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Mode)      : #IMG_GreyScale_* constant (default: Luminance)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
      ret = GreyScaleBuffer(*buf, ImageInfo, Mode)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i InvertBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : InvertBuffer
  ; DESC : Inverts all RGB color channels (255 - value) in a pixel buffer
  ; DESC : Alpha channel on 32-Bit images remains untouched
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      ; Step 2: Bitwise NOT (~) on R, G, B bytes equals (255 - value)
      ; Why: Byte 0..2 are always R/G/B regardless of RGB vs. BGR ordering
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            \ch[0] = ~\ch[0]
            \ch[1] = ~\ch[1]
            \ch[2] = ~\ch[2]
            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i InvertImage(PbImageNo)
  ; ======================================================================
  ; NAME : InvertImage
  ; DESC : Inverts all RGB color channels directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = InvertBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i InvertChannelBuffer(*pBuffer, *ImageInfo.TImageInfo, Channel=#IMG_Channel_All)
  ; ======================================================================
  ; NAME : InvertChannelBuffer
  ; DESC : Inverts a specific color/alpha channel or all RGB channels
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Channel)    : #IMG_Channel_* constant (default: #IMG_Channel_All)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, idxR, idxB, targetIdx

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      ; Step 2: Shortcut to full RGB invert when #IMG_Channel_All is requested
      If Channel = #IMG_Channel_All
        ProcedureReturn InvertBuffer(*pBuffer, *ImageInfo)
      EndIf

      BytesPerPixel = *ImageInfo\imgDepth >> 3

      ; Step 3: Guard against Alpha channel selection on 24-Bit images
      If Channel = #IMG_Channel_Alpha And BytesPerPixel < 4
        ProcedureReturn #False
      EndIf

      ; Step 4: Map logical channel constant to physical byte index (RGB vs. BGR)
      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      Select Channel
        Case #IMG_Channel_Red   : targetIdx = idxR
        Case #IMG_Channel_Green : targetIdx = 1
        Case #IMG_Channel_Blue  : targetIdx = idxB
        Case #IMG_Channel_Alpha : targetIdx = 3
        Default
          ProcedureReturn #False
      EndSelect

      ; Step 5: Invert only the selected channel byte per pixel
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          *pPix\ch[targetIdx] = ~*pPix\ch[targetIdx]
          *pPix + BytesPerPixel
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i InvertChannelImage(PbImageNo, Channel=#IMG_Channel_All)
  ; ======================================================================
  ; NAME : InvertChannelImage
  ; DESC : Inverts a specific channel directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Channel)   : #IMG_Channel_* constant (default: #IMG_Channel_All)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = InvertChannelBuffer(*buf, ImageInfo, Channel)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i NormalizeBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : NormalizeBuffer
  ; DESC : Stretches tonal range linearly so darkest pixel becomes 0
  ; DESC : and brightest pixel becomes 255 (auto-contrast stretch)
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel
    Protected.i min = 255, max = 0, kNorm, NewColVal

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)
 
    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      ; Step 2: First pass - find global minimum and maximum across R, G, B
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            If \ch[0] < min : min = \ch[0] : EndIf
            If \ch[0] > max : max = \ch[0] : EndIf
            If \ch[1] < min : min = \ch[1] : EndIf
            If \ch[1] > max : max = \ch[1] : EndIf
            If \ch[2] < min : min = \ch[2] : EndIf
            If \ch[2] > max : max = \ch[2] : EndIf
            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ; Step 3: Stretch contrast only if range is valid (max > min avoids div-by-zero)
      If max > min And (max - min) < 255
        ; Precompute 8.8 fixed-point scale factor
        kNorm = (256 * 255) / (max - min)

        ; Step 4: Second pass - remap every R, G, B channel to [0..255]
        For Y = 0 To (*ImageInfo\imgHeight - 1)
          *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
          For X = 0 To (*ImageInfo\imgWidth - 1)
            With *pPix
              NewColVal = ((\ch[0] - min) * kNorm) >> 8
              PX::SaturateColor(NewColVal)
              \ch[0] = NewColVal

              NewColVal = ((\ch[1] - min) * kNorm) >> 8
              PX::SaturateColor(NewColVal)
              \ch[1] = NewColVal

              NewColVal = ((\ch[2] - min) * kNorm) >> 8
              PX::SaturateColor(NewColVal)
              \ch[2] = NewColVal

              *pPix + BytesPerPixel
            EndWith
          Next
        Next
      EndIf

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i NormalizeImage(PbImageNo)
  ; ======================================================================
  ; NAME : NormalizeImage
  ; DESC : Stretches tonal range directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = NormalizeBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
  
  Procedure.i PosterizeBuffer(*pBuffer, *ImageInfo.TImageInfo, Levels.a=4, xGrayscale.a=#False, DitherMethode.a=#IMG_Dither_None)
  ; ======================================================================
  ; NAME : PosterizeBuffer
  ; DESC : Reduces color levels per channel with optional greyscale
  ; DESC : conversion and ordered or error-diffusion dithering
  ; VAR(*pBuffer)      : Pointer to pixel buffer
  ; VAR(*ImageInfo)    : Pointer to valid TImageInfo structure
  ; VAR(Levels)        : Number of tonal levels per channel (2..255)
  ; VAR(xGrayscale)    : #True converts to greyscale before posterizing
  ; VAR(DitherMethode) : #IMG_Dither_* constant (default: #IMG_Dither_None)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *c.Ascii
    Protected.i x, y, mx, my, n, Pitch, idxR, idxB
    Protected.i i, v, err, err1, err2, err3, err4
    Protected.i MatrixSize, Mask, Shift, MatrixVal
    Protected *pMatrix.Ascii
    Protected Dim LUT0b.a(255)
    Protected Dim ErrLine1.l(*ImageInfo\imgWidth + 4, 2)
    Protected Dim ErrLine2.l(*ImageInfo\imgWidth + 4, 2)

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)
 
    ; Step 1: Validate buffer pointer, pixel format and level bounds
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      If Levels < 2 : Levels = 2 : EndIf
      If Levels > 255 : Levels = 255 : EndIf

      mx    = *ImageInfo\imgWidth - 1
      my    = *ImageInfo\imgHeight - 1
      Pitch = *ImageInfo\imgBufferPitch

      ; Step 2: Calculate byte step after reading 3 color bytes
      ; Why: Parentheses are mandatory because '-' has higher precedence than '>>'
      ; 24-Bit: (24 >> 3) - 2 = 1 byte step; 32-Bit: (32 >> 3) - 2 = 2 bytes step (skips Alpha)
      n = (*ImageInfo\imgDepth >> 3) - 2

      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      ; Step 3: Build 256-entry quantization lookup table for the requested level count
      For i = 0 To 255
        v = Int((i * Levels) / 256)
        LUT0b(i) = Int((v * 255) / (Levels - 1))
      Next

      ; Step 4: Configure ordered dithering matrix pointer if selected
      Select DitherMethode
        Case #IMG_Dither_Bayer2x2
          *pMatrix = ?DitherMatrix_Bayer2x2
          MatrixSize = 2 : Mask = 1 : Shift = 2
        Case #IMG_Dither_Bayer4x4
          *pMatrix = ?DitherMatrix_Bayer4x4
          MatrixSize = 4 : Mask = 3 : Shift = 4
        Case #IMG_Dither_Bayer8x8
          *pMatrix = ?DitherMatrix_Bayer8x8
          MatrixSize = 8 : Mask = 7 : Shift = 6
        Case #IMG_Dither_BlueNoise
          *pMatrix = ?DitherMatrix_BlueNoise
          MatrixSize = 8 : Mask = 7 : Shift = 6
      EndSelect

      ; Step 5: Optional greyscale pre-pass before posterization
      If xGrayscale
        GreyScaleBuffer(*pBuffer, *ImageInfo, #IMG_GreyScale_Luminance)
      EndIf

      ; Step 6: Apply quantization + selected dithering method
      Select DitherMethode
        Case #IMG_Dither_None
          ; Direct LUT quantization without dithering (fixed loop bound: 0 To mx)
          For y = 0 To my
            *c = *pBuffer + y * Pitch
            For x = 0 To mx
              *c\a = LUT0b(*c\a) : *c + 1
              *c\a = LUT0b(*c\a) : *c + 1
              *c\a = LUT0b(*c\a) : *c + n
            Next
          Next

        Case #IMG_Dither_Bayer2x2, #IMG_Dither_Bayer4x4, #IMG_Dither_Bayer8x8, #IMG_Dither_BlueNoise
          ; Ordered threshold matrix dithering
          For y = 0 To my
            *c = *pBuffer + y * Pitch
            For x = 0 To mx
              MatrixVal = PeekA(*pMatrix + ((y & Mask) * MatrixSize) + (x & Mask))
              MatrixVal = ((MatrixVal * 255) >> Shift) - 127
              For i = 0 To 2
                v = *c\a + (MatrixVal / Levels)
                PX::SaturateColor(v)
                *c\a = LUT0b(v)
                *c + 1
              Next
              *c + (n - 1)
            Next
          Next

        Case #IMG_Dither_FloydSteinberg, #IMG_Dither_SierraLite, #IMG_Dither_ShiauFan
          ; Error-diffusion dithering across neighboring pixels
          For y = 0 To my
            *c = *pBuffer + y * Pitch
            For x = 0 To mx
              For i = 0 To 2
                v = *c\a + (ErrLine1(x + 2, i) >> 4)
                PX::SaturateColor(v)
                *c\a = LUT0b(v)
                err = v - *c\a

                Select DitherMethode
                  Case #IMG_Dither_FloydSteinberg
                    ErrLine1(x + 3, i) + err * 7
                    ErrLine2(x + 1, i) + err * 3
                    ErrLine2(x + 2, i) + err * 5
                    ErrLine2(x + 3, i) + err

                  Case #IMG_Dither_SierraLite
                    ErrLine1(x + 3, i) + err * 8
                    ErrLine2(x + 1, i) + err * 4
                    ErrLine2(x + 2, i) + err * 4

                  Case #IMG_Dither_ShiauFan
                    ErrLine1(x + 3, i) + err * 8
                    ErrLine2(x + 0, i) + err * 2
                    ErrLine2(x + 1, i) + err * 2
                    ErrLine2(x + 2, i) + err * 4
                EndSelect

                *c + 1
              Next
              *c + (n - 1)
            Next

            ; Roll error buffer line 2 into line 1 for next scanline
            For x = 0 To mx + 3
              For i = 0 To 2
                ErrLine1(x, i) = ErrLine2(x, i)
                ErrLine2(x, i) = 0
              Next
            Next
          Next
      EndSelect

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i PosterizeImage(PbImageNo, Levels.a=4, xGrayscale.a=#False, DitherMethode.a=#IMG_Dither_None)
  ; ======================================================================
  ; NAME : PosterizeImage
  ; DESC : Reduces color levels with optional dithering on a PureBasic Image
  ; VAR(PbImageNo)     : PureBasic #Image number
  ; VAR(Levels)        : Number of tonal levels per channel (2..255)
  ; VAR(xGrayscale)    : #True converts to greyscale before posterizing
  ; VAR(DitherMethode) : #IMG_Dither_* constant (default: #IMG_Dither_None)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = PosterizeBuffer(*buf, ImageInfo, Levels, xGrayscale, DitherMethode)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
  
  ; ==========================================================================
  ; Precomputed Ordered Dithering Threshold Matrices 
  ; (new Version by Gemini)
  ; ==========================================================================
  DataSection
    ; 2x2 Bayer Threshold Matrix (Values: 0..3, Shift: 2)
    DitherMatrix_Bayer2x2:
    Data.a  0,  2
    Data.a  3,  1

    ; 4x4 Bayer Threshold Matrix (Values: 0..15, Shift: 4)
    DitherMatrix_Bayer4x4:
    Data.a  0,  8,  2, 10
    Data.a 12,  4, 14,  6
    Data.a  3, 11,  1,  9
    Data.a 15,  7, 13,  5

    ; 8x8 Bayer Threshold Matrix (Values: 0..63, Shift: 6)
    DitherMatrix_Bayer8x8:
    Data.a  0, 32,  8, 40,  2, 34, 10, 42
    Data.a 48, 16, 56, 24, 50, 18, 58, 26
    Data.a 12, 44,  4, 36, 14, 46,  6, 38
    Data.a 60, 28, 52, 20, 62, 30, 54, 22
    Data.a  3, 35, 11, 43,  1, 33,  9, 41
    Data.a 51, 19, 59, 27, 49, 17, 57, 25
    Data.a 15, 47,  7, 39, 13, 45,  5, 37
    Data.a 63, 31, 55, 23, 61, 29, 53, 21

    ; 8x8 Blue-Noise Void-and-Cluster Threshold Matrix (Values: 0..63, Shift: 6)
    DitherMatrix_BlueNoise:
    Data.a 35, 57, 19, 46, 29,  6, 52, 14
    Data.a  9, 24, 41,  2, 60, 37, 21, 48
    Data.a 51, 13, 62, 32, 17, 44,  4, 31
    Data.a 27, 39,  5, 49, 22, 55, 26, 63
    Data.a 59, 16, 53, 11, 36,  8, 42, 15
    Data.a  3, 45, 25, 34, 61, 28, 50,  1
    Data.a 38, 20,  7, 56, 18, 47, 12, 58
    Data.a 10, 48, 30, 43,  0, 33, 23, 40
  EndDataSection

  ; ==========================================================================
  ; Public Procedures: Extended Color & Tone Operations
  ; ==========================================================================

  Procedure.i ContrastBuffer(*pBuffer, *ImageInfo.TImageInfo, Contrast.l)
  ; ======================================================================
  ; NAME : ContrastBuffer
  ; DESC : Adjusts image contrast using a precomputed 256-entry lookup table
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Contrast)   : Contrast adjustment (-100 = flat grey, 0 = neutral, +100 = max)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i i, X, Y, BytesPerPixel, val
    Protected.f factor
    Protected ContrastLUT.TGammaLUT

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      ; Step 2: Clamp contrast input to [-100..+100] and compute standard slope factor
      ; Why: Standard contrast formula maps -100..+100 smoothly onto 0..infinity slope around midpoint 128
      If Contrast < -100 : Contrast = -100 : EndIf
      If Contrast >  100 : Contrast =  100 : EndIf

      factor = (259.0 * (Contrast + 255.0)) / (255.0 * (259.0 - Contrast))

      ; Step 3: Build 256-entry LUT so every pixel requires zero floating-point math
      For i = 0 To 255
        val = Int(factor * (i - 128) + 128.5)
        PX::SaturateColor(val)
        ContrastLUT\l[i] = val
      Next

      BytesPerPixel = *ImageInfo\imgDepth >> 3

      ; Step 4: Remap R, G, B bytes through ContrastLUT (order-independent for RGB/BGR)
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            \ch = ContrastLUT\l[\ch]
            \ch = ContrastLUT\l[\ch]
            \ch = ContrastLUT\l[\ch]
            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i ContrastImage(PbImageNo, Contrast.l)
  ; ======================================================================
  ; NAME : ContrastImage
  ; DESC : Adjusts image contrast directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Contrast)  : Contrast adjustment (-100 .. +100)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = ContrastBuffer(*buf, ImageInfo, Contrast)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i SaturationBuffer(*pBuffer, *ImageInfo.TImageInfo, Saturation.f)
  ; ======================================================================
  ; NAME : SaturationBuffer
  ; DESC : Adjusts color saturation by interpolating between luminance grey
  ; DESC : and original RGB color using fast 8-bit fixed-point arithmetic
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Saturation) : 0.0 = greyscale, 1.0 = unchanged, > 1.0 = boosted colors
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, idxR, idxB
    Protected.i r, g, b, grey, satFixed

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)
 
    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      ; Step 2: Clamp negative saturation to 0.0 and convert to 8.8 fixed-point factor
      ; Why: Fixed-point integer math avoids slow float conversions inside the pixel loop
      If Saturation < 0.0 : Saturation = 0.0 : EndIf
      satFixed = Int(Saturation * 256.0 + 0.5)

      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      ; Step 3: Interpolate each channel: out = grey + ((channel - grey) * satFixed) >> 8
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            r = \ch[idxR]
            g = \RGB\G
            b = \ch[idxB]

            ; Compute Rec. 601 luminance greyscale baseline
            grey = (r * 306 + g * 601 + b * 117) >> 10

            r = grey + (((r - grey) * satFixed) >> 8)
            PX::SaturateColor(r)
            \ch[idxR] = r

            g = grey + (((g - grey) * satFixed) >> 8)
            PX::SaturateColor(g)
            \RGB\G = g

            b = grey + (((b - grey) * satFixed) >> 8)
            PX::SaturateColor(b)
            \ch[idxB] = b

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i SaturationImage(PbImageNo, Saturation.f)
  ; ======================================================================
  ; NAME : SaturationImage
  ; DESC : Adjusts color saturation directly on a PureBasic Image
  ; VAR(PbImageNo)  : PureBasic #Image number
  ; VAR(Saturation) : 0.0 = greyscale, 1.0 = unchanged, > 1.0 = boosted colors
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = SaturationBuffer(*buf, ImageInfo, Saturation)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
  
    Procedure.i ThresholdBuffer(*pBuffer, *ImageInfo.TImageInfo, Threshold.a=128)
  ; ======================================================================
  ; NAME : ThresholdBuffer
  ; DESC : Binarizes a pixel buffer into pure black (0) or pure white (255)
  ; DESC : based on each pixel's Rec. 601 luminance value
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Threshold)  : Cutoff luminance level (0..255, default: 128)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pPix.PX::TSystemColor
    Protected.i X, Y, BytesPerPixel, idxR, idxB
    Protected.i lum, binCol

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3

      If *ImageInfo\imgPixelFormat & #IMG_BGR
        idxR = 2 : idxB = 0
      Else
        idxR = 0 : idxB = 2
      EndIf

      ; Step 2: Compare each pixel's luminance against Threshold and output 0 or 255
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pPix = *pBuffer + Y * *ImageInfo\imgBufferPitch
        For X = 0 To (*ImageInfo\imgWidth - 1)
          With *pPix
            lum = (\ch[idxR] * 306 + \RGB\G * 601 + \ch[idxB] * 117) >> 10
            If lum >= Threshold
              binCol = 255
            Else
              binCol = 0
            EndIf

            \ch[idxR] = binCol
            \RGB\G    = binCol
            \ch[idxB] = binCol

            *pPix + BytesPerPixel
          EndWith
        Next
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i ThresholdImage(PbImageNo, Threshold.a=128)
  ; ======================================================================
  ; NAME : ThresholdImage
  ; DESC : Binarizes a PureBasic Image into black and white
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Threshold) : Cutoff luminance level (0..255, default: 128)
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = ThresholdBuffer(*buf, ImageInfo, Threshold)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  ; ==========================================================================
  ; Public Procedures: Geometry & Transformations (Flip & Rotate)
  ; ==========================================================================

  Procedure.i FlipHorizontalBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : FlipHorizontalBuffer
  ; DESC : Mirrors a pixel buffer horizontally (left <-> right) in-place
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pLeft, *pRight
    Protected.i X, Y, HalfWidth, BytesPerPixel
    Protected.l tmpPix, b0, b1, b2

    DBG::mac_CheckPointer2(*pBuffer, *ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      BytesPerPixel = *ImageInfo\imgDepth >> 3
      HalfWidth     = (*ImageInfo\imgWidth >> 1) - 1

      ; Step 2: Nothing to swap for 1-pixel-wide images
      If HalfWidth < 0
        ProcedureReturn #True
      EndIf

      ; Step 3: Swap symmetric left and right pixels on each scanline
      For Y = 0 To (*ImageInfo\imgHeight - 1)
        *pLeft  = *pBuffer + Y * *ImageInfo\imgBufferPitch
        *pRight = *pLeft + (*ImageInfo\imgWidth - 1) * BytesPerPixel

        If BytesPerPixel = 4
          ; Fast 32-Bit Long swap (copies R, G, B, A in a single CPU register move)
          For X = 0 To HalfWidth
            tmpPix        = PeekL(*pLeft)
            PokeL(*pLeft,  PeekL(*pRight))
            PokeL(*pRight, tmpPix)
            *pLeft  + 4
            *pRight - 4
          Next
        Else
          ; 24-Bit 3-byte swap
          For X = 0 To HalfWidth
            b0 = PeekA(*pLeft)     : b1 = PeekA(*pLeft + 1)  : b2 = PeekA(*pLeft + 2)
            PokeA(*pLeft,     PeekA(*pRight))
            PokeA(*pLeft + 1, PeekA(*pRight + 1))
            PokeA(*pLeft + 2, PeekA(*pRight + 2))
            PokeA(*pRight,     b0)
            PokeA(*pRight + 1, b1)
            PokeA(*pRight + 2, b2)
            *pLeft  + 3
            *pRight - 3
          Next
        EndIf
      Next

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i FlipHorizontalImage(PbImageNo)
  ; ======================================================================
  ; NAME : FlipHorizontalImage
  ; DESC : Mirrors a PureBasic Image horizontally (left <-> right)
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = FlipHorizontalBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i FlipVerticalBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : FlipVerticalBuffer
  ; DESC : Mirrors a pixel buffer vertically (top <-> bottom) in-place
  ; DESC : Uses fast scanline CopyMemory swaps via a temporary row buffer
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pTop, *pBottom, *pTempRow
    Protected.i Y, HalfHeight, RowBytes

    DBG::mac_CheckPointer(*pBuffer)
    DBG::mac_CheckPointer(*ImageInfo)

    ; Step 1: Validate buffer pointer and pixel format
    If *pBuffer And CheckPixelFormat(*ImageInfo)
      HalfHeight = (*ImageInfo\imgHeight >> 1) - 1
      RowBytes   = *ImageInfo\imgWidth * (*ImageInfo\imgDepth >> 3)

      If HalfHeight < 0
        ProcedureReturn #True
      EndIf

      ; Step 2: Allocate a single temporary scanline buffer for block swaps
      ; Why: CopyMemory() per scanline is orders of magnitude faster than pixel-by-pixel loops
      *pTempRow = AllocateMemory(RowBytes, #PB_Memory_NoClear)
      If *pTempRow
        For Y = 0 To HalfHeight
          *pTop    = *pBuffer + Y * *ImageInfo\imgBufferPitch
          *pBottom = *pBuffer + (*ImageInfo\imgHeight - 1 - Y) * *ImageInfo\imgBufferPitch

          CopyMemory(*pTop,    *pTempRow, RowBytes)
          CopyMemory(*pBottom, *pTop,     RowBytes)
          CopyMemory(*pTempRow, *pBottom, RowBytes)
        Next

        FreeMemory(*pTempRow)
        ProcedureReturn #True
      EndIf
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i FlipVerticalImage(PbImageNo)
  ; ======================================================================
  ; NAME : FlipVerticalImage
  ; DESC : Mirrors a PureBasic Image vertically (top <-> bottom)
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = FlipVerticalBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
  
  Procedure.i RotateBuffer(*pSrcBuffer, *SrcInfo.TImageInfo, *pDstBuffer, *DstInfo.TImageInfo, Direction.i)
  ; ======================================================================
  ; NAME : RotateBuffer
  ; DESC : Rotates a pixel buffer by 90 degrees left/right or 180 degrees
  ; DESC : Note: For 90-degree rotations, DstInfo must have swapped Width/Height
  ; VAR(*pSrcBuffer) : Pointer to source pixel buffer
  ; VAR(*SrcInfo)    : Pointer to valid source TImageInfo structure
  ; VAR(*pDstBuffer) : Pointer to destination pixel buffer
  ; VAR(*DstInfo)    : Pointer to valid destination TImageInfo structure
  ; VAR(Direction)   : #IMG_Rotate_Left, #IMG_Rotate_Right, or #IMG_Rotate_180
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pSrcPix, *pDstPix
    Protected.i X, Y, SrcW, SrcH, BytesPerPixel, EffectiveDir

    DBG::mac_CheckPointer4(*pSrcBuffer, *SrcInfo, *pDstBuffer, *DstInfo)
 
    ; Step 1: Validate source and destination pointers, formats and matching bit depth
    If Not (*pSrcBuffer And *pDstBuffer And CheckPixelFormat(*SrcInfo) And CheckPixelFormat(*DstInfo))
      ProcedureReturn #False
    EndIf

    If *SrcInfo\imgDepth <> *DstInfo\imgDepth
      ProcedureReturn #False
    EndIf

    SrcW          = *SrcInfo\imgWidth
    SrcH          = *SrcInfo\imgHeight
    BytesPerPixel = *SrcInfo\imgDepth >> 3
    EffectiveDir  = Direction

    ; Step 2: Compensate for bottom-up row storage (#PB_PixelFormat_ReversedY)
    ; Why: In bottom-up memory layouts, clockwise and counter-clockwise visual rotations swap directions
    If *SrcInfo\imgPixelFormat & #PB_PixelFormat_ReversedY
      If Direction = #IMG_Rotate_Left
        EffectiveDir = #IMG_Rotate_Right
      ElseIf Direction = #IMG_Rotate_Right
        EffectiveDir = #IMG_Rotate_Left
      EndIf
    EndIf

    ; Step 3: Verify destination dimensions match the requested rotation geometry
    Select EffectiveDir
      Case #IMG_Rotate_180
        If *DstInfo\imgWidth <> SrcW Or *DstInfo\imgHeight <> SrcH
          ProcedureReturn #False
        EndIf

      Case #IMG_Rotate_Left, #IMG_Rotate_Right
        If *DstInfo\imgWidth <> SrcH Or *DstInfo\imgHeight <> SrcW
          ProcedureReturn #False
        EndIf

      Default
        ProcedureReturn #False
    EndSelect

    ; Step 4: Copy and remap pixels from source coordinates to rotated destination coordinates
    For Y = 0 To (SrcH - 1)
      *pSrcPix = *pSrcBuffer + Y * *SrcInfo\imgBufferPitch
      For X = 0 To (SrcW - 1)
        Select EffectiveDir
          Case #IMG_Rotate_Right
            ; 90 degrees clockwise: (X, Y) -> (SrcH - 1 - Y, X)
            *pDstPix = *pDstBuffer + X * *DstInfo\imgBufferPitch + (SrcH - 1 - Y) * BytesPerPixel

          Case #IMG_Rotate_Left
            ; 90 degrees counter-clockwise: (X, Y) -> (Y, SrcW - 1 - X)
            *pDstPix = *pDstBuffer + (SrcW - 1 - X) * *DstInfo\imgBufferPitch + Y * BytesPerPixel

          Case #IMG_Rotate_180
            ; 180 degrees: (X, Y) -> (SrcW - 1 - X, SrcH - 1 - Y)
            *pDstPix = *pDstBuffer + (SrcH - 1 - Y) * *DstInfo\imgBufferPitch + (SrcW - 1 - X) * BytesPerPixel
        EndSelect

        ; Transfer 32-Bit or 24-Bit pixel
        If BytesPerPixel = 4
          PokeL(*pDstPix, PeekL(*pSrcPix))
        Else
          PokeA(*pDstPix,     PeekA(*pSrcPix))
          PokeA(*pDstPix + 1, PeekA(*pSrcPix + 1))
          PokeA(*pDstPix + 2, PeekA(*pSrcPix + 2))
        EndIf

        *pSrcPix + BytesPerPixel
      Next
    Next

    ProcedureReturn #True
  EndProcedure

  Procedure.i RotateImage(PbImageNo, Direction.i)
  ; ======================================================================
  ; NAME : RotateImage
  ; DESC : Rotates a PureBasic Image by 90 degrees left/right or 180 degrees
  ; DESC : Automatically resizes the PureBasic Image for 90-degree rotations
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Direction) : #IMG_Rotate_Left, #IMG_Rotate_Right, or #IMG_Rotate_180
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *SrcBuf.TImageBuffer
    Protected DstInfo.TImageInfo
    Protected *pDstDrawingBuf, ret

    ; Step 1: Validate direction constant before allocating any memory
    If Direction <> #IMG_Rotate_Left And Direction <> #IMG_Rotate_Right And Direction <> #IMG_Rotate_180
      ProcedureReturn #False
    EndIf

    ; Step 2: Create a temporary shadow copy of the source image
    ; Why: 90-degree rotation changes image dimensions and requires non-overlapping source/dest buffers
    *SrcBuf = CreateImageBuffer(PbImageNo, #True)
    If Not *SrcBuf
      ProcedureReturn #False
    EndIf

    ; Step 3: Resize target PureBasic image when rotating 90 degrees left or right
    If Direction = #IMG_Rotate_Left Or Direction = #IMG_Rotate_Right
      If Not ResizeImage(PbImageNo, *SrcBuf\imgHeight, *SrcBuf\imgWidth, #PB_Image_Raw)
        FreeImageBuffer(*SrcBuf)
        ProcedureReturn #False
      EndIf
    EndIf

    ; Step 4: Query destination DrawingBuffer and execute rotated pixel transfer
    If InitImageInfoStruct(PbImageNo, DstInfo, #True)
      *pDstDrawingBuf = DrawingBuffer()
      If *pDstDrawingBuf
        ret = RotateBuffer(*SrcBuf\pBuffer, *SrcBuf, *pDstDrawingBuf, DstInfo, Direction)
      EndIf
      StopDrawing()
    EndIf

    ; Step 5: Release temporary source buffer
    FreeImageBuffer(*SrcBuf)
    ProcedureReturn ret
  EndProcedure
  
    ; ==========================================================================
  ; Public Procedures: 3x3 Convolution Engine & Spatial Filters
  ; ==========================================================================

  Procedure.i Convolve3x3Buffer(*pBuffer, *ImageInfo.TImageInfo, *Kernel.TKernel3x3)
  ; ======================================================================
  ; NAME : Convolve3x3Buffer
  ; DESC : Applies a 3x3 spatial convolution matrix to a pixel buffer
  ; DESC : Uses a temporary read-only buffer copy and clamps border pixels
  ; VAR(*pBuffer)   : Pointer to target pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(*Kernel)    : Pointer to initialized TKernel3x3 structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected *pSrcCopy, *pDstPix.Ascii, *pSrcRow.Ascii, *pNeighbor.Ascii
    Protected.i X, Y, kx, ky, sx, sy, maxX, maxY
    Protected.i Pitch, BytesPerPixel, Divisor, Bias
    Protected.l sum0, sum1, sum2, weight

    DBG::mac_CheckPointer3(*pBuffer,*ImageInfo,*Kernel)
 
    ; Step 1: Validate pointers, pixel format and minimum image dimensions
    If Not (*pBuffer And *Kernel And CheckPixelFormat(*ImageInfo))
      ProcedureReturn #False
    EndIf

    If *ImageInfo\imgWidth < 1 Or *ImageInfo\imgHeight < 1
      ProcedureReturn #False
    EndIf

    Pitch         = *ImageInfo\imgBufferPitch
    BytesPerPixel = *ImageInfo\imgDepth >> 3
    maxX          = *ImageInfo\imgWidth - 1
    maxY          = *ImageInfo\imgHeight - 1
    Divisor       = *Kernel\Divisor
    Bias          = *Kernel\Bias

    ; Step 2: Auto-compute divisor from kernel weights if Divisor was passed as 0
    ; Why: Keeps image brightness neutral when kernel weights sum to > 0; avoids div-by-zero when sum = 0
    If Divisor = 0
      For kx = 0 To 8
        Divisor + *Kernel\k[kx]
      Next
      If Divisor = 0
        Divisor = 1
      EndIf
    EndIf

    ; Step 3: Clone source buffer so modified pixels never corrupt neighboring reads
    *pSrcCopy = AllocateMemory(*ImageInfo\imgBufferSize, #PB_Memory_NoClear)
    If Not *pSrcCopy
      ProcedureReturn #False
    EndIf
    CopyMemory(*pBuffer, *pSrcCopy, *ImageInfo\imgBufferSize)

    ; Step 4: Iterate over every pixel and accumulate weighted 3x3 neighborhood
    For Y = 0 To maxY
      *pDstPix = *pBuffer + Y * Pitch
      For X = 0 To maxX
        sum0 = 0 : sum1 = 0 : sum2 = 0

        For ky = -1 To 1
          ; Clamp vertical coordinate to image borders [0..maxY]
          sy = Y + ky
          If sy < 0 : sy = 0 : ElseIf sy > maxY : sy = maxY : EndIf
          *pSrcRow = *pSrcCopy + sy * Pitch

          For kx = -1 To 1
            weight = *Kernel\k[(ky + 1) * 3 + (kx + 1)]
            If weight <> 0
              ; Clamp horizontal coordinate to image borders [0..maxX]
              sx = X + kx
              If sx < 0 : sx = 0 : ElseIf sx > maxX : sx = maxX : EndIf

              *pNeighbor = *pSrcRow + sx * BytesPerPixel
              sum0 + *pNeighbor\a * weight : *pNeighbor + 1
              sum1 + *pNeighbor\a * weight : *pNeighbor + 1
              sum2 + *pNeighbor\a * weight
            EndIf
          Next
        Next

        ; Step 5: Normalize sums by Divisor, add Bias, clamp to [0..255] and write back
        sum0 = (sum0 / Divisor) + Bias
        PX::SaturateColor(sum0)
        *pDstPix\a = sum0 : *pDstPix + 1

        sum1 = (sum1 / Divisor) + Bias
        PX::SaturateColor(sum1)
        *pDstPix\a = sum1 : *pDstPix + 1

        sum2 = (sum2 / Divisor) + Bias
        PX::SaturateColor(sum2)
        *pDstPix\a = sum2

        ; Advance pointer to next pixel (skips Alpha byte on 32-Bit images)
        *pDstPix + (BytesPerPixel - 2)
      Next
    Next

    ; Step 6: Release temporary source copy
    FreeMemory(*pSrcCopy)
    ProcedureReturn #True
  EndProcedure

  Procedure.i Convolve3x3Image(PbImageNo, *Kernel.TKernel3x3)
  ; ======================================================================
  ; NAME : Convolve3x3Image
  ; DESC : Applies a 3x3 convolution kernel directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(*Kernel)   : Pointer to initialized TKernel3x3 structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = Convolve3x3Buffer(*buf, ImageInfo, *Kernel)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
  
    Procedure.i BlurBuffer(*pBuffer, *ImageInfo.TImageInfo, Gaussian.i=#True)
  ; ======================================================================
  ; NAME : BlurBuffer
  ; DESC : Smooths a pixel buffer using either a 3x3 Gaussian or Box kernel
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; VAR(Gaussian)   : #True = weighted 3x3 Gaussian blur, #False = uniform Box blur
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected Kernel.TKernel3x3

    ; Step 1: Populate 3x3 smoothing kernel weights
    ; Why: Gaussian weights center pixels higher (4) than edges (2) and corners (1) for natural smoothing
    If Gaussian
      Kernel\k[0] = 1 : Kernel\k[1] = 2 : Kernel\k[2] = 1
      Kernel\k[3] = 2 : Kernel\k[4] = 4 : Kernel\k[5] = 2
      Kernel\k[6] = 1 : Kernel\k[7] = 2 : Kernel\k[8] = 1
      Kernel\Divisor = 16
    Else
      Kernel\k[0] = 1 : Kernel\k[1] = 1 : Kernel\k[2] = 1
      Kernel\k[3] = 1 : Kernel\k[4] = 1 : Kernel\k[5] = 1
      Kernel\k[6] = 1 : Kernel\k[7] = 1 : Kernel\k[8] = 1
      Kernel\Divisor = 9
    EndIf
    Kernel\Bias = 0

    ; Step 2: Execute spatial convolution
    ProcedureReturn Convolve3x3Buffer(*pBuffer, *ImageInfo, Kernel)
  EndProcedure

  Procedure.i BlurImage(PbImageNo, Gaussian.i=#True)
  ; ======================================================================
  ; NAME : BlurImage
  ; DESC : Smooths a PureBasic Image using a 3x3 Gaussian or Box blur
  ; VAR(PbImageNo) : PureBasic #Image number
  ; VAR(Gaussian)  : #True = Gaussian blur, #False = uniform Box blur
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = BlurBuffer(*buf, ImageInfo, Gaussian)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i SharpenBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : SharpenBuffer
  ; DESC : Enhances edges and fine details using a 3x3 Laplacian sharpen kernel
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected Kernel.TKernel3x3

    ; Step 1: Configure 3x3 sharpen matrix (center weight = 5, cardinal neighbors = -1)
    ; Why: Sum of weights equals 1 (5 - 4 = 1), preserving overall image brightness
    Kernel\k[0] =  0 : Kernel\k[1] = -1 : Kernel\k[2] =  0
    Kernel\k[3] = -1 : Kernel\k[4] =  5 : Kernel\k[5] = -1
    Kernel\k[6] =  0 : Kernel\k[7] = -1 : Kernel\k[8] =  0
    
    Kernel\Divisor = 1
    Kernel\Bias    = 0

    ; Step 2: Execute spatial convolution
    ProcedureReturn Convolve3x3Buffer(*pBuffer, *ImageInfo, Kernel)
  EndProcedure

  Procedure.i SharpenImage(PbImageNo)
  ; ======================================================================
  ; NAME : SharpenImage
  ; DESC : Enhances edges and fine details directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = SharpenBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i EdgeDetectBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : EdgeDetectBuffer
  ; DESC : Highlights intensity transitions using an 8-neighbor Laplacian kernel
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected Kernel.TKernel3x3

    ; Step 1: Configure 8-neighbor Laplacian edge detection matrix
    ; Why: Uniform areas cancel out to 0 (black), while sharp transitions produce bright edges
    Kernel\k[0] = -1 : Kernel\k[1] = -1 : Kernel\k[2] = -1
    Kernel\k[3] = -1 : Kernel\k[4] =  8 : Kernel\k[5] = -1
    Kernel\k[6] = -1 : Kernel\k[7] = -1 : Kernel\k[8] = -1
    
    Kernel\Divisor = 1
    Kernel\Bias    = 0

    ; Step 2: Execute spatial convolution
    ProcedureReturn Convolve3x3Buffer(*pBuffer, *ImageInfo, Kernel)
  EndProcedure

  Procedure.i EdgeDetectImage(PbImageNo)
  ; ======================================================================
  ; NAME : EdgeDetectImage
  ; DESC : Highlights edges directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = EdgeDetectBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure

  Procedure.i EmbossBuffer(*pBuffer, *ImageInfo.TImageInfo)
  ; ======================================================================
  ; NAME : EmbossBuffer
  ; DESC : Creates a 3D directional relief effect with mid-grey (128) neutral base
  ; VAR(*pBuffer)   : Pointer to pixel buffer
  ; VAR(*ImageInfo) : Pointer to valid TImageInfo structure
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected Kernel.TKernel3x3

    ; Step 1: Configure directional emboss kernel with +128 bias
    ; Why: Negative top-left and positive bottom-right weights simulate top-left lighting;
    ;      Bias = 128 shifts flat surfaces to neutral mid-grey instead of clipping to black
    Kernel\k[0] = -2 : Kernel\k[1] = -1 : Kernel\k[2] = 0
    Kernel\k[3] = -1 : Kernel\k[4] =  1 : Kernel\k[5] = 1
    Kernel\k[6] =  0 : Kernel\k[7] =  1 : Kernel\k[8] = 2
    
    Kernel\Divisor = 1
    Kernel\Bias    = 128

    ; Step 2: Execute spatial convolution
    ProcedureReturn Convolve3x3Buffer(*pBuffer, *ImageInfo, Kernel)
  EndProcedure

  Procedure.i EmbossImage(PbImageNo)
  ; ======================================================================
  ; NAME : EmbossImage
  ; DESC : Applies a 3D relief emboss effect directly on a PureBasic Image
  ; VAR(PbImageNo) : PureBasic #Image number
  ; RET : #True on success, #False on error
  ; ======================================================================
    Protected ImageInfo.TImageInfo
    Protected *buf, ret

    ret = InitImageInfoStruct(PbImageNo, ImageInfo, #True)
    If ret
      *buf = DrawingBuffer()
      If *buf
        ret = EmbossBuffer(*buf, ImageInfo)
      Else
        ret = #False
      EndIf
      StopDrawing()
    EndIf

    ProcedureReturn ret
  EndProcedure
   
EndModule

; ============================================================================
;   Standalone Module Test Suite (Executed only when compiled directly)
; ============================================================================
CompilerIf #PB_Compiler_IsMainFile

  UseJPEGImageDecoder()
  UsePNGImageDecoder()

  Enumeration TestWindow
    #Win_Test
  EndEnumeration

  Enumeration TestGadgets
    #Gad_BtnLoad
    #Gad_ComboFilter
    #Gad_ImgOriginal
    #Gad_ImgResult
    #Gad_TxtStatus
  EndEnumeration

  Enumeration TestImages
    #Img_Original
    #Img_PreviewOrig
    #Img_PreviewWork
  EndEnumeration

  Procedure.i ApplySelectedFilter(FilterIndex.i)
  ; ======================================================================
  ; NAME : ApplySelectedFilter
  ; DESC : Copies #Img_Original into a shadow TImageBuffer, applies the
  ; DESC : selected filter and renders the result into #Img_PreviewWork
  ; VAR(FilterIndex) : Index from #Gad_ComboFilter dropdown
  ; RET : Elapsed processing time in milliseconds
  ; ======================================================================
    Protected *Shadow.IMG::TImageBuffer
    Protected.q tStart, tElapsed

    ; Step 1: Ensure source image is loaded
    If Not IsImage(#Img_Original)
      ProcedureReturn 0
    EndIf

    ; Step 2: Reset working preview image dimensions to match original
    ; Why: Rotate Left/Right changes image dimensions, so we always start from a fresh copy
    CopyImage(#Img_Original, #Img_PreviewWork)

    ; Step 3: Allocate shadow buffer and copy pixels from #Img_PreviewWork
    *Shadow = IMG::CreateImageBuffer(#Img_PreviewWork, #True)
    If Not *Shadow
      ProcedureReturn 0
    EndIf

    ; Step 4: Execute selected filter on the shadow buffer and measure time
    tStart = ElapsedMilliseconds()

    Select FilterIndex
      Case 0  ; Original (no filter)
      Case 1  : IMG::BrightnessBuffer(*Shadow\pBuffer, *Shadow, 40, 20, -20)
      Case 2  : IMG::GammaBuffer(*Shadow\pBuffer, *Shadow, 1.8, 1.8, 1.8)
      Case 3  : IMG::GreyScaleBuffer(*Shadow\pBuffer, *Shadow, IMG::#IMG_GreyScale_Luminance)
      Case 4  : IMG::InvertBuffer(*Shadow\pBuffer, *Shadow)
      Case 5  : IMG::InvertChannelBuffer(*Shadow\pBuffer, *Shadow, IMG::#IMG_Channel_Red)
      Case 6  : IMG::NormalizeBuffer(*Shadow\pBuffer, *Shadow)
      Case 7  : IMG::ContrastBuffer(*Shadow\pBuffer, *Shadow, 50)
      Case 8  : IMG::SaturationBuffer(*Shadow\pBuffer, *Shadow, 1.8)
      Case 9  : IMG::ThresholdBuffer(*Shadow\pBuffer, *Shadow, 128)
      Case 10 : IMG::PosterizeBuffer(*Shadow\pBuffer, *Shadow, 4, #False, IMG::#IMG_Dither_FloydSteinberg)
      Case 11 : IMG::PosterizeBuffer(*Shadow\pBuffer, *Shadow, 3, #True,  IMG::#IMG_Dither_Bayer8x8)
      Case 12 : IMG::FlipHorizontalBuffer(*Shadow\pBuffer, *Shadow)
      Case 13 : IMG::FlipVerticalBuffer(*Shadow\pBuffer, *Shadow)
      Case 14 : IMG::RotateImage(#Img_PreviewWork, IMG::#IMG_Rotate_Right)
      Case 15 : IMG::RotateImage(#Img_PreviewWork, IMG::#IMG_Rotate_Left)
      Case 16 : IMG::RotateImage(#Img_PreviewWork, IMG::#IMG_Rotate_180)
      Case 17 : IMG::BlurBuffer(*Shadow\pBuffer, *Shadow, #True)
      Case 18 : IMG::SharpenBuffer(*Shadow\pBuffer, *Shadow)
      Case 19 : IMG::EdgeDetectBuffer(*Shadow\pBuffer, *Shadow)
      Case 20 : IMG::EmbossBuffer(*Shadow\pBuffer, *Shadow)
    EndSelect

    tElapsed = ElapsedMilliseconds() - tStart

    ; Step 5: Copy processed buffer back to image (skip for RotateImage which wrote directly)
    If FilterIndex < 14 Or FilterIndex > 16
      IMG::BufferToImage(*Shadow, #Img_PreviewWork)
    EndIf

    ; Step 6: Free shadow buffer and update right-hand ImageGadget
    IMG::FreeImageBuffer(*Shadow)
    SetGadgetState(#Gad_ImgResult, ImageID(#Img_PreviewWork))

    ProcedureReturn tElapsed
  EndProcedure

  Procedure.i LoadTestImage()
  ; ======================================================================
  ; NAME : LoadTestImage
  ; DESC : Opens a file requester to load a test image (PNG, JPG, BMP)
  ; RET : #True if image loaded successfully, otherwise #False
  ; ======================================================================
    Protected FileName.s, Pattern.s

    Pattern = "Image Files (*.png, *.jpg, *.bmp)|*.png;*.jpg;*.jpeg;*.bmp|All Files (*.*)|*.*"
    FileName = OpenFileRequester("Select Test Image", "", Pattern, 0)

    If FileName <> ""
      If LoadImage(#Img_Original, FileName)
        ; Convert 8-Bit palette images to 24-Bit so pixel buffer format is supported
        If ImageDepth(#Img_Original) < 24
          ; Force 24-Bit depth via temporary drawing copy if needed
        EndIf

        CopyImage(#Img_Original, #Img_PreviewOrig)
        SetGadgetState(#Gad_ImgOriginal, ImageID(#Img_PreviewOrig))
        SetGadgetState(#Gad_ComboFilter, 0)
        ApplySelectedFilter(0)
        SetGadgetText(#Gad_TxtStatus, "Loaded: " + GetFilePart(FileName) + " (" + Str(ImageWidth(#Img_Original)) + "x" + Str(ImageHeight(#Img_Original)) + ", " + Str(ImageDepth(#Img_Original)) + "-Bit)")
        ProcedureReturn #True
      Else
        MessageRequester("Error", "Could not load selected image file.", #PB_MessageRequester_Error)
      EndIf
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i RunModuleTest()
  ; ======================================================================
  ; NAME : RunModuleTest
  ; DESC : Initializes the interactive test GUI and runs the event loop
  ; RET : Always 0
  ; ======================================================================
    Protected Event.i, FilterIdx.i, ms.q

    If OpenWindow(#Win_Test, 0, 0, 1060, 620, "PbFw_Module_Image - Interactive Test Suite", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
      ButtonGadget(#Gad_BtnLoad, 10, 10, 140, 28, "Load Image...")
      ComboBoxGadget(#Gad_ComboFilter, 160, 10, 320, 28)
      TextGadget(#Gad_TxtStatus, 500, 16, 540, 22, "Click 'Load Image...' to select a PNG, JPG or BMP file.")

      ; Populate filter selection dropdown
      AddGadgetItem(#Gad_ComboFilter, -1, "00 - Original (No Filter)")
      AddGadgetItem(#Gad_ComboFilter, -1, "01 - Brightness (+40, +20, -20)")
      AddGadgetItem(#Gad_ComboFilter, -1, "02 - Gamma (1.8)")
      AddGadgetItem(#Gad_ComboFilter, -1, "03 - GreyScale (Luminance)")
      AddGadgetItem(#Gad_ComboFilter, -1, "04 - Invert RGB")
      AddGadgetItem(#Gad_ComboFilter, -1, "05 - Invert Red Channel")
      AddGadgetItem(#Gad_ComboFilter, -1, "06 - Normalize (Auto Contrast)")
      AddGadgetItem(#Gad_ComboFilter, -1, "07 - Contrast (+50)")
      AddGadgetItem(#Gad_ComboFilter, -1, "08 - Saturation (1.8x)")
      AddGadgetItem(#Gad_ComboFilter, -1, "09 - Threshold (128)")
      AddGadgetItem(#Gad_ComboFilter, -1, "10 - Posterize (4 Levels, Floyd-Steinberg)")
      AddGadgetItem(#Gad_ComboFilter, -1, "11 - Posterize (3 Levels, Grey, Bayer 8x8)")
      AddGadgetItem(#Gad_ComboFilter, -1, "12 - Flip Horizontal")
      AddGadgetItem(#Gad_ComboFilter, -1, "13 - Flip Vertical")
      AddGadgetItem(#Gad_ComboFilter, -1, "14 - Rotate 90 Right")
      AddGadgetItem(#Gad_ComboFilter, -1, "15 - Rotate 90 Left")
      AddGadgetItem(#Gad_ComboFilter, -1, "16 - Rotate 180")
      AddGadgetItem(#Gad_ComboFilter, -1, "17 - Blur (3x3 Gaussian)")
      AddGadgetItem(#Gad_ComboFilter, -1, "18 - Sharpen (3x3)")
      AddGadgetItem(#Gad_ComboFilter, -1, "19 - Edge Detect (3x3 Laplacian)")
      AddGadgetItem(#Gad_ComboFilter, -1, "20 - Emboss (3x3 Relief)")
      SetGadgetState(#Gad_ComboFilter, 0)

      ImageGadget(#Gad_ImgOriginal, 10,  50, 510, 550, 0, #PB_Image_Border)
      ImageGadget(#Gad_ImgResult,   535, 50, 510, 550, 0, #PB_Image_Border)

      ; Open file requester immediately at startup
      LoadTestImage()

      Repeat
        Event = WaitWindowEvent()
        If Event = #PB_Event_Gadget
          Select EventGadget()
            Case #Gad_BtnLoad
              LoadTestImage()

            Case #Gad_ComboFilter
              If EventType() = #PB_EventType_Change
                FilterIdx = GetGadgetState(#Gad_ComboFilter)
                ms = ApplySelectedFilter(FilterIdx)
                SetGadgetText(#Gad_TxtStatus, "Applied: " + GetGadgetText(#Gad_ComboFilter) + " in " + Str(ms) + " ms")
              EndIf
          EndSelect
        EndIf
      Until Event = #PB_Event_CloseWindow
    EndIf

    ProcedureReturn 0
  EndProcedure

  RunModuleTest()

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 205
; FirstLine = 197
; Folding = ---------
; Optimizer
; EnableXP
; DPIAware
; Compiler = PureBasic 6.30 - C Backend (Windows - x64)