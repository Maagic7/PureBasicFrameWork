; ===========================================================================
;  FILE : PbFw_Module_VDraw.pb
;  NAME : Module OpenGl Drawing [glDraw::]
;  DESC : Implements Drawing Commands with the Open GL Library.
;  DESC : Module glDraw is Call compatible with VDraw, so it is possible
;  DESC : To switch from Vector Drawing directly to OpenGL drawing
;  DESC : 
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/02/28
; VERSION  :  0.6 untested Developer Version
; COMPILER :  PureBasic 6.0 or higher
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
; ChangeLog: 
;{ vDraw:: vs. glDraw::
;  2026/12/21 S.Maag : changed Gradient Y coordinate direction to match vDraw Output
;                      changed all glVertex2f_ to glVertex2d_
;                      added #vDraw_FLAG_RotateTopLeft
;  2026/10/10 S.Maag : removed biggest bugs with AI help, so we get a output!
;}
;{ TODO:
;}
; ============================================================================

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "..\PbFw_Module_PX.pb"
XIncludeFile "..\PbFw_Module_Debug.pb"
XIncludeFile "PbFw_Module_OpenGL.pb"

DeclareModule glDraw
  EnableExplicit

  #vDraw_FLAG_Text_Default = 0

  EnumerationBinary EglDrawFlags
    #vDraw_FLAG_Text_Visible = 1
    #vDraw_FLAG_Text_Offset
    #vDraw_FLAG_Text_Baseline
    #vDraw_FLAG_Vertical
    #vDraw_FLAG_Horizontal
    #vDraw_FLAG_Diagonal
    #vDraw_FLAG_RotateTopLeft
  EndEnumeration

  #vDraw_RoundEnd = 0
  #vDraw_SquareEnd = 1
  #vDraw_RoundCorner = 2
  #vDraw_FLAG_DiagonalCorner = 3
  
  Declare.i SetInstance(*glDraw.TglDraw)
  Declare.i GetInstance()

  Declare.i vStartDraw(PBNo.i, Unit.i = #PB_Unit_Pixel, Zoom.d = 1.0, DPIscaling = #False)
  Declare.i vStopDraw()

  Declare.i vBox(X.d, Y.d, Width.d, Height.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Rotate.d = 0, Flags.i = #False)
  Declare.i vCircle(X.d, Y.d, Radius.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Flags.i = #False)
  Declare.i vCircleArc(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, Flags.i = #False)
  Declare.i vCircleSector(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Flags.i = #False)

  Declare.i vEllipse(X.d, Y.d, RadiusX.d, RadiusY.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Rotate.d = 0, Flags.i = #False)
  Declare.i vEllipseArc(X.d, Y.d, RadiusX.d, RadiusY.d, startAngle.d, endAngle.d, Color.l, Flags.i = #False)

  Declare.i vLine(X.d, Y.d, Width.d, Height.d, Color.l, Flags.i = #False)
  Declare.i vLinesArc(X1.d, Y1.d, X2.d, Y2.d, X3.d, Y3.d, Radius.d, Color.l, Flags.i = #False)
  Declare.i vLineH(X.d, Y.d, Width.d, Color.l, Flags.i = #False)
  Declare.i vLineV(X.d, Y.d, Height.d, Color.l, Flags.i = #False)
  Declare.i vLineXY(X1.d, Y1.d, X2.d, Y2.d, Color.l, Flags.i = #False)
  Declare.i vSetFont(FontID.i, Size.d = #PB_Default, Flags.i = #False)

  Declare.i vTangentsArc(X1.d, Y1.d, X2.d, Y2.d, X3.d, Y3.d, X4.d, Y4.d, Color.l, Flags.i = #False) 
  Declare.i vText(X.d, Y.d, Text$, Color.l, Angle.d = 0, Flags.i = #False)
  Declare.d vGetTextWidth(Text.s, Flags.i = #vDraw_FLAG_Text_Default)
  Declare.d vGetTextHeight(Text.s, Flags.i = #vDraw_FLAG_Text_Default)

  Declare.i vSetDotPattern(LineWidth.d, Array Pattern.d(1), Flags.i = #False, StartOffset.d = 0)
  Declare.i vDisableDotPattern(State.i = #True)
  Declare.i vSetStroke(LineWidth.d = 1)

EndDeclareModule

Module glDraw
  EnableExplicit
  ;PbFw::ListModule(#PB_Compiler_Module)

  Structure TglDraw
    GadgetID.i
    Width.i
    Height.i
    CurrentX.d
    CurrentY.d
    Stroke.d
    CurrentFontID.i
    CurrentFontSize.i
    msaa.GL::GL_MSAAFBO
  EndStructure

  Global m_glDraw.TglDraw
  Global *m_glDraw.TglDraw = @m_glDraw

  Procedure _gl_SetColor(PBColor.l)
    PX::SetAlphaIfNull(PBColor)
    GL::GL_SetColor(Red(PBColor) / 255.0, Green(PBColor) / 255.0, Blue(PBColor) / 255.0, Alpha(PBColor) / 255.0)
  EndProcedure
    
  Procedure.i SetInstance(*glDraw.TglDraw)
    Protected.i ret = *m_glDraw
    If *glDraw   
      *m_glDraw = *glDraw
    EndIf
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i GetInstance()
    ProcedureReturn *m_glDraw
  EndProcedure

  Procedure.i vStartDraw(glGadgetNo.i, Unit.i = #PB_Unit_Pixel, Zoom.d = 1.0, DPIscaling.i = #False)
  ; ======================================================================
  ; NAME: vStartDraw
  ; DESC: Initializes the OpenGL drawing context, binds an MSAA framebuffer for
  ;       hardware anti-aliasing, and configures the 2D orthographic projection.
  ; VAR(glGadgetNo.i): PureBasic OpenGLGadget ID
  ; VAR(Unit.i): Measurement unit (default = #PB_Unit_Pixel)
  ; VAR(Zoom.d): Zoom factor for the coordinate system (default = 1.0)
  ; VAR(DPIscaling.i): Enable High-DPI physical pixel scaling (#True / #False)
  ; RET : #TRUE on success, #FALSE on invalid gadget or context failure
  ; ======================================================================
    If *m_glDraw = 0 Or Not IsGadget(glGadgetNo) : ProcedureReturn #False : EndIf

    *m_glDraw\GadgetID = glGadgetNo
    *m_glDraw\Stroke   = 1.0

    ; Load default font only once to prevent GDI font handle leaks across frames
    If *m_glDraw\CurrentFontID = 0
      *m_glDraw\CurrentFontSize = 10
      *m_glDraw\CurrentFontID   = FontID(LoadFont(#PB_Any, "Arial", *m_glDraw\CurrentFontSize))
    EndIf

    Protected logW.l  = GadgetWidth(glGadgetNo)
    Protected logH.l  = GadgetHeight(glGadgetNo)
    Protected physW.l = logW
    Protected physH.l = logH

    If DPIscaling
      physW = DesktopScaledX(logW)
      physH = DesktopScaledY(logH)
    EndIf

    *m_glDraw\Width  = logW
    *m_glDraw\Height = logH

    SetGadgetAttribute(*m_glDraw\GadgetID, #PB_OpenGL_SetContext, #True)

    ; Redirect rendering into the 4x MSAA FBO (fallback to default backbuffer 0)
    If Not GL::GL_UpdateMSAAFBO(@*m_glDraw\msaa, physW, physH, 4)
      GL::glBindFramebuffer(GL::#GL_FRAMEBUFFER, 0)
    EndIf

    glViewport_(0, 0, physW, physH)
    glLineWidth_(1.0)

    If Zoom <= 0.0 : Zoom = 1.0 : EndIf
    GL::GL_SetOrthographic(0, *m_glDraw\Width / Zoom, *m_glDraw\Height / Zoom, 0, -1, 1)

    GL::GL_EnableBlend()
    GL::GL_Clear(1, 1, 1, 1) ; Default to white background

    ProcedureReturn #True
  EndProcedure
  
  ;   Procedure.i vStartDraw(glGadgetNo.i, Unit.i = #PB_Unit_Pixel, Zoom.d = 1.0, DPIscaling = #False)
; 
; 
;     *m_glDraw\GadgetID = glGadgetNo
;     *m_glDraw\Width = GadgetWidth(glGadgetNo)
;     *m_glDraw\Height = GadgetHeight(glGadgetNo)
;     *m_glDraw\Stroke = 1.0
;     *m_glDraw\CurrentFontID = FontID(LoadFont(#PB_Any, "Arial",10))
; 
;     *m_glDraw\CurrentFontSize = 10
; 
;     SetGadgetAttribute(*m_glDraw\GadgetID, #PB_OpenGL_SetContext, #True)
; 
;     glViewport_(0, 0, *m_glDraw\Width, *m_glDraw\Height)
;     GL::GL_SetOrthographic(0, *m_glDraw\Width, *m_glDraw\Height, 0, -1, 1)
; 
;     GL::GL_EnableBlend()
; 
;     GL::GL_Clear(1, 1, 1, 1) ; Default to white background
; 
;     ProcedureReturn #True
;   EndProcedure

  Procedure.i vStopDraw()
  ; ======================================================================
  ; NAME: vStopDraw
  ; DESC: Resolves the MSAA framebuffer to the visible backbuffer, swaps the
  ;       OpenGL buffers, and releases the active context.
  ; RET : #TRUE on success, #FALSE if no drawing context was active
  ; ======================================================================
    If *m_glDraw And *m_glDraw\GadgetID
      GL::GL_BlitMSAAFBO(@*m_glDraw\msaa)
      GL::GL_SwapBuffers(*m_glDraw\GadgetID)
      SetGadgetAttribute(*m_glDraw\GadgetID, #PB_OpenGL_SetContext, #False)
      *m_glDraw\GadgetID = 0
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure
  
  Procedure.i vSetStroke(LineWidth.d = 1)
  ; ======================================================================
  ; NAME: vSetStroke
  ; DESC: Set the global stroke thickness (line width) for shapes and vectors
  ; VAR(LineWidth.d): Line width in pixels (Single-Float)
  ; RET : #TRUE on success#, #FALSE=Invalid width (<= 0)
  ; ======================================================================   
    *m_glDraw\Stroke = LineWidth
    
    If LineWidth <= 0.0
      ProcedureReturn #False
    EndIf
  
    *m_glDraw\Stroke = LineWidth
    glLineWidth_(LineWidth)
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i vSetFont(FontID.i, Size.d = #PB_Default, Flags.i = #False)
  ; ======================================================================
  ; NAME: vSetFont
  ; DESC: Assign the active drawing font asset and vertical scale size within the module context
  ; VAR(FontID.i): The initialized PureBasic font object identifier number
  ; VAR(Size.d): Font character height scale size metric (#PB_Default = Retain current size state)
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : Always returns #TRUE once tracking parameters are assigned
  ; ======================================================================
   
   *m_glDraw\CurrentFontID = FontID
    If Size <> #PB_Default
      *m_glDraw\CurrentFontSize = Size
    EndIf
    ProcedureReturn #True
  EndProcedure    
  
  Procedure.i vText(X.d, Y.d, Text$, Color.l, Angle.d = 0, Flags.i = #False)
  ; ======================================================================
  ; NAME: vText
  ; DESC: Draw a hardware-accelerated text string by converting a vector font image into an OpenGL texture map
  ; VAR(X.d): X-Coordinate where the top-left corner of the text will be placed
  ; VAR(Y.d): Y-Coordinate where the top-left corner of the text will be placed
  ; VAR(Text$): String text sequence content to render
  ; VAR(Color.l): 32-Bit RGBA value for the character text font color
  ; VAR(Angle.d): Rotation angle in degrees applied around the text's top-left starting location
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Context active fault / Drawing failed; #TRUE=Success
  ; ======================================================================
    If *m_glDraw = 0 Or *m_glDraw\GadgetID = 0 Or *m_glDraw\CurrentFontID = 0
      ProcedureReturn #False
    EndIf
    If Text$ = "" : ProcedureReturn #True : EndIf

    Protected TxtImg.i, TxtW.i, TxtH.i
    Protected TextureID.i, *Buffer

    ; Step 1: Measure exact vector text bounds (matches vDraw metrics & baseline)
    TxtImg = CreateImage(#PB_Any, 1, 1, 32, #PB_Image_Transparent)
    If TxtImg
      If StartVectorDrawing(ImageVectorOutput(TxtImg))
        VectorFont(*m_glDraw\CurrentFontID)
        TxtW = Round(VectorTextWidth(Text$), #PB_Round_Up)
        TxtH = Round(VectorTextHeight(Text$), #PB_Round_Up)
        StopVectorDrawing()
      EndIf
      FreeImage(TxtImg)
    EndIf

    If TxtW > 0 And TxtH > 0
      TxtImg = CreateImage(#PB_Any, TxtW, TxtH, 32, #PB_Image_Transparent)
      If Not TxtImg : ProcedureReturn #False : EndIf

      ; Step 2: Render anti-aliased vector text onto image buffer
      If StartVectorDrawing(ImageVectorOutput(TxtImg))
        VectorFont(*m_glDraw\CurrentFontID)
        PX::SetAlphaIfNull(Color)
        VectorSourceColor(Color)
        MovePathCursor(0, 0)
        DrawVectorText(Text$)
        StopVectorDrawing()
      EndIf

      ; Copy raw BGRA pixel bytes out of image buffer
      If StartDrawing(ImageOutput(TxtImg))
        *Buffer = AllocateMemory(TxtW * TxtH * 4)
        If *Buffer
          CopyMemory(DrawingBuffer(), *Buffer, TxtW * TxtH * 4)
        EndIf
        StopDrawing()
      EndIf

      If Not *Buffer
        FreeImage(TxtImg)
        ProcedureReturn #False
      EndIf

      ; Step 3: Upload pixel buffer to OpenGL texture
      glGenTextures_(1, @TextureID)
      glBindTexture_(#GL_TEXTURE_2D, TextureID)

      glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_WRAP_S, #GL_CLAMP_TO_EDGE)
      glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_WRAP_T, #GL_CLAMP_TO_EDGE)
      glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MIN_FILTER, #GL_LINEAR)
      glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MAG_FILTER, #GL_LINEAR)

      glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, TxtW, TxtH, 0, #GL_BGRA_EXT, #GL_UNSIGNED_BYTE, *Buffer)
      FreeMemory(*Buffer)

      ; Step 4: Render textured quad
      glEnable_(#GL_TEXTURE_2D)
      glEnable_(#GL_BLEND)
      glBlendFunc_(#GL_SRC_ALPHA, #GL_ONE_MINUS_SRC_ALPHA)
      glColor4f_(1.0, 1.0, 1.0, 1.0)

      GL::GL_PushMatrix()
      GL::GL_Translate(X, Y, 0)
      If Angle <> 0
        GL::GL_Rotate(Angle, 0, 0, 1)
      EndIf

      glBegin_(#GL_QUADS)
        glTexCoord2f_(0.0, 1.0) : glVertex2d_(0.0, 0.0)
        glTexCoord2f_(1.0, 1.0) : glVertex2d_(TxtW, 0.0)
        glTexCoord2f_(1.0, 0.0) : glVertex2d_(TxtW, TxtH)
        glTexCoord2f_(0.0, 0.0) : glVertex2d_(0.0, TxtH)
      glEnd_()

      GL::GL_PopMatrix()

      ; Step 5: Cleanup
      glDisable_(#GL_TEXTURE_2D)
      glDeleteTextures_(1, @TextureID)
      FreeImage(TxtImg)

      ProcedureReturn #True
    EndIf

    ProcedureReturn #False
  EndProcedure

  Procedure.i vBox(X.d, Y.d, Width.d, Height.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Rotate.d = 0, Flags.i = #False)
  ; ======================================================================
  ; NAME: vBox
  ; DESC: Draw a hardware-accelerated rectangle with optional fill, gradients, and rotation
  ; VAR(X.d): X-Coordinate of the top-left starting position
  ; VAR(Y.d): Y-Coordinate of the top-left starting position
  ; VAR(Width.d): Width of the rectangle
  ; VAR(Height.d): Height of the rectangle
  ; VAR(Color.l): 32-Bit RGBA value for the border/outline color
  ; VAR(FillColor.l): 32-Bit RGBA value for the background fill (#PB_Default = No fill / Outline only)
  ; VAR(GradientColor.l): 32-Bit RGBA value to create a linear gradient effect (#PB_Default = Solid color)
  ; VAR(Rotate.d): Rotation angle in degrees around the shape's origin
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Drawing failed; #TRUE=Success
  ; ======================================================================    
    
    If *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf

   If Rotate <> 0
      GL::GL_PushMatrix()
      If Flags & #vDraw_FLAG_RotateTopLeft
        GL::GL_Translate(X, Y, 0)
        GL::GL_Rotate(Rotate, 0, 0, 1)
        GL::GL_Translate(-X, -Y, 0)
      Else
        GL::GL_Translate(X + Width * 0.5, Y + Height * 0.5, 0)
        GL::GL_Rotate(Rotate, 0, 0, 1)
        GL::GL_Translate(-(X + Width * 0.5), -(Y + Height * 0.5), 0)
      EndIf
    EndIf

    If FillColor <> #PB_Default
      glBegin_(#GL_QUADS)
      If GradientColor <> #PB_Default
        If Flags & #vDraw_FLAG_Horizontal
          ; Horizontal: Links = GradientColor (0.0) -> Rechts = FillColor (1.0)
          _gl_SetColor(GradientColor)
          glVertex2d_(X, Y)
          _gl_SetColor(FillColor)
          glVertex2d_(X + Width, Y)
          glVertex2d_(X + Width, Y + Height)
          _gl_SetColor(GradientColor)
          glVertex2d_(X, Y + Height)
          
        ElseIf Flags & #vDraw_FLAG_Diagonal
          ; Diagonal: Oben-Links = GradientColor (0.0) -> Unten-Rechts = FillColor (1.0)
          Protected MidColor.l = RGBA((Red(FillColor) + Red(GradientColor)) >> 1,
                                      (Green(FillColor) + Green(GradientColor)) >> 1,
                                      (Blue(FillColor) + Blue(GradientColor)) >> 1,
                                      (Alpha(FillColor) + Alpha(GradientColor)) >> 1)
          _gl_SetColor(GradientColor)
          glVertex2d_(X, Y)
          _gl_SetColor(MidColor)
          glVertex2d_(X + Width, Y)
          _gl_SetColor(FillColor)
          glVertex2d_(X + Width, Y + Height)
          _gl_SetColor(MidColor)
          glVertex2d_(X, Y + Height)
          
        Else
          ; Standard (Vertikal): Oben = GradientColor (0.0) -> Unten = FillColor (1.0)
          _gl_SetColor(GradientColor)
          glVertex2d_(X, Y)
          glVertex2d_(X + Width, Y)
          _gl_SetColor(FillColor)
          glVertex2d_(X + Width, Y + Height)
          glVertex2d_(X, Y + Height)
        EndIf
      Else
        _gl_SetColor(FillColor)
        glVertex2d_(X, Y)
        glVertex2d_(X + Width, Y)
        glVertex2d_(X + Width, Y + Height)
        glVertex2d_(X, Y + Height)
      EndIf
      glEnd_()
    EndIf

    If Color <> #PB_Default And *m_glDraw\Stroke > 0
      _gl_SetColor(Color)
      If *m_glDraw\Stroke <= 1.0
        glLineWidth_(*m_glDraw\Stroke)
        glBegin_(#GL_LINE_LOOP)
        glVertex2d_(X, Y)
        glVertex2d_(X + Width, Y)
        glVertex2d_(X + Width, Y + Height)
        glVertex2d_(X, Y + Height)
        glEnd_()
      Else
        Protected hs.d = *m_glDraw\Stroke * 0.5
        glBegin_(#GL_TRIANGLE_STRIP)
        ; Top-left corner (outer -> inner)
        glVertex2d_(X - hs, Y - hs)
        glVertex2d_(X + hs, Y + hs)
        ; Top-right corner
        glVertex2d_(X + Width + hs, Y - hs)
        glVertex2d_(X + Width - hs, Y + hs)
        ; Bottom-right corner
        glVertex2d_(X + Width + hs, Y + Height + hs)
        glVertex2d_(X + Width - hs, Y + Height - hs)
        ; Bottom-left corner
        glVertex2d_(X - hs, Y + Height + hs)
        glVertex2d_(X + hs, Y + Height - hs)
        ; Close back to top-left corner
        glVertex2d_(X - hs, Y - hs)
        glVertex2d_(X + hs, Y + hs)
        glEnd_()
      EndIf
    EndIf

    If Rotate <> 0
      GL::GL_PopMatrix()
    EndIf   
    ProcedureReturn #True
  EndProcedure

  Procedure.i vLineXY(X.d, Y.d, Width.d, Height.d, Color.l, Flags.i = #False)
  ; ======================================================================
  ; NAME: vLineXY
  ; DESC: Draws a straight line segment from (X, Y) to (Width, Height)
  ; VAR(X.d): Start X-coordinate (X1)
  ; VAR(Y.d): Start Y-coordinate (Y1)
  ; VAR(Width.d): End X-coordinate (X2)
  ; VAR(Height.d): End Y-coordinate (Y2)
  ; VAR(Color.l): 32-bit RGBA line color
  ; VAR(Flags.i): Optional rendering flags
  ; RET : #TRUE on success, #FALSE on context error
  ; ======================================================================
    If *m_glDraw = 0 Or *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf

    If Color <> #PB_Default And *m_glDraw\Stroke > 0
      _gl_SetColor(Color)
      glLineWidth_(*m_glDraw\Stroke)
      glBegin_(#GL_LINES)
      glVertex2d_(X, Y)
      glVertex2d_(Width, Height)
      glEnd_()
    EndIf

    *m_glDraw\CurrentX = Width
    *m_glDraw\CurrentY = Height
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i vCircle(X.d, Y.d, Radius.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Flags.i = #False)
  ; ======================================================================
  ; NAME: vCircle
  ; DESC: Draws a circle with optional fill, radial center gradient, and outline
  ; VAR(X.d): Center X-coordinate
  ; VAR(Y.d): Center Y-coordinate
  ; VAR(Radius.d): Circle radius in pixels
  ; VAR(Color.l): 32-bit RGBA outline color (#PB_Default = no outline)
  ; VAR(FillColor.l): 32-bit RGBA fill color (#PB_Default = no fill)
  ; VAR(GradientColor.l): 32-bit RGBA outer gradient color (#PB_Default = solid fill)
  ; VAR(Flags.i): Optional rendering flags
  ; RET : #TRUE on success, #FALSE on context error
  ; ======================================================================
    If *m_glDraw = 0 Or *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf
    If Radius <= 0 : ProcedureReturn #False : EndIf

    Protected i, segments = Int(2.0 * #PI * Radius / 3.0)
    If segments < 24 : segments = 24 : EndIf
    Protected angle.d

    If FillColor <> #PB_Default
      glBegin_(#GL_TRIANGLE_FAN)
      If GradientColor <> #PB_Default
        _gl_SetColor(FillColor)     ; Center color (0.0)
        glVertex2d_(X, Y)
        _gl_SetColor(GradientColor) ; Outer edge color (1.0)
      Else
        _gl_SetColor(FillColor)
        glVertex2d_(X, Y)
      EndIf

      For i = 0 To segments
        angle = i * (2.0 * #PI) / segments
        glVertex2d_(X + Cos(angle) * Radius, Y + Sin(angle) * Radius)
      Next
      glEnd_()
    EndIf

    If Color <> #PB_Default And *m_glDraw\Stroke > 0
      _gl_SetColor(Color)
      If *m_glDraw\Stroke <= 1.0
        glLineWidth_(*m_glDraw\Stroke)
        glBegin_(#GL_LINE_LOOP)
        For i = 0 To segments - 1
          angle = i * (2.0 * #PI) / segments
          glVertex2d_(X + Cos(angle) * Radius, Y + Sin(angle) * Radius)
        Next
        glEnd_()
      Else
        Protected halfStroke.d = *m_glDraw\Stroke * 0.5
        glBegin_(#GL_TRIANGLE_STRIP)
        For i = 0 To segments
          angle = i * (2.0 * #PI) / segments
          glVertex2d_(X + Cos(angle) * (Radius + halfStroke), Y + Sin(angle) * (Radius + halfStroke))
          glVertex2d_(X + Cos(angle) * (Radius - halfStroke), Y + Sin(angle) * (Radius - halfStroke))
        Next
        glEnd_()
      EndIf
    EndIf

    ProcedureReturn #True
  EndProcedure

  Procedure.i vCircleArc(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, Flags.i = #False)
  ; ======================================================================
  ; NAME: vCircleArc
  ; DESC: Draws an open circular arc clockwise from startAngle to endAngle
  ; VAR(X.d): Center X-coordinate
  ; VAR(Y.d): Center Y-coordinate
  ; VAR(Radius.d): Arc radius in pixels
  ; VAR(startAngle.d): Start angle in degrees (clockwise, 0 = right)
  ; VAR(endAngle.d): End angle in degrees (clockwise)
  ; VAR(Color.l): 32-bit RGBA line color
  ; VAR(Flags.i): Optional rendering flags
  ; RET : #TRUE on success, #FALSE on context error
  ; ======================================================================
    If *m_glDraw = 0 Or *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf
    If Radius <= 0 Or Color = #PB_Default Or *m_glDraw\Stroke <= 0 : ProcedureReturn #True : EndIf

    Protected diff.d = endAngle - startAngle
    If diff < 0 : diff + 360.0 : EndIf
    If Abs(endAngle - startAngle) >= 360.0 : diff = 360.0 : EndIf

    Protected i, segments = Int(diff / 2.0)
    If segments < 12 : segments = 12 : EndIf
    Protected stepAngle.d = diff / segments
    Protected angle.d, halfStroke.d = *m_glDraw\Stroke * 0.5

    _gl_SetColor(Color)
    If *m_glDraw\Stroke <= 1.0
      glLineWidth_(*m_glDraw\Stroke)
      glBegin_(#GL_LINE_STRIP)
      For i = 0 To segments
        angle = Radian(startAngle + i * stepAngle)
        glVertex2d_(X + Cos(angle) * Radius, Y + Sin(angle) * Radius)
      Next
      glEnd_()
    Else
      glBegin_(#GL_TRIANGLE_STRIP)
      For i = 0 To segments
        angle = Radian(startAngle + i * stepAngle)
        glVertex2d_(X + Cos(angle) * (Radius + halfStroke), Y + Sin(angle) * (Radius + halfStroke))
        glVertex2d_(X + Cos(angle) * (Radius - halfStroke), Y + Sin(angle) * (Radius - halfStroke))
      Next
      glEnd_()
    EndIf

    ProcedureReturn #True
  EndProcedure
  
  Procedure.i vCircleSector(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Flags.i = #False)
  ; ======================================================================
  ; NAME: vCircleSector
  ; DESC: Draw a hardware-accelerated pie slice (Circle Sector) with optional fill, gradient, and outline
  ; VAR(X.d): X-Coordinate of the sector's center point
  ; VAR(Y.d): Y-Coordinate of the sector's center point
  ; VAR(Radius.d): Radius of the sector
  ; VAR(startAngle.d): Starting angle in degrees
  ; VAR(endAngle.d): Ending angle in degrees
  ; VAR(Color.l): 32-Bit RGBA value for the border/outline color (#PB_Default = No outline)
  ; VAR(FillColor.l): 32-Bit RGBA value for the background fill (#PB_Default = No fill)
  ; VAR(GradientColor.l): 32-Bit RGBA value for a radial center gradient (#PB_Default = Solid fill)
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Context active fault / Drawing failed; #TRUE=Success
  ; ======================================================================
    If *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf

    Protected i, segments
    Protected angle.d, dx.d, dy.d, stepAngle.d, currentAngle.d

    Protected diff.d = endAngle - startAngle
    If diff < 0 : diff + 360.0 : EndIf
    
    segments = Abs(diff) / 5
    If segments < 8 : segments = 8 : EndIf
    stepAngle = diff / segments

    ; Draw the filled pie surface
    If FillColor <> #PB_Default
      glBegin_(#GL_TRIANGLE_FAN)
      If GradientColor <> #PB_Default
        _gl_SetColor(FillColor)     ; Zentrum (0.0) = FillColor
        glVertex2d_(X, Y)           
        _gl_SetColor(GradientColor) ; Außenrand (1.0) = GradientColor
      Else
        _gl_SetColor(FillColor)
        glVertex2d_(X, Y)         
      EndIf

      For i = 0 To segments
        currentAngle = startAngle + (i * stepAngle)
        angle = Radian(currentAngle)
        dx = X + Cos(angle) * Radius
        dy = Y + Sin(angle) * Radius
        glVertex2d_(dx, dy)         
      Next
      glEnd_()
    EndIf

    ; Draw the solid perimeter outline
    If Color <> #PB_Default And *m_glDraw\Stroke > 0
      _gl_SetColor(Color)
      If *m_glDraw\Stroke <= 1.0
        glLineWidth_(*m_glDraw\Stroke)
        glBegin_(#GL_LINE_LOOP)
        If Abs(diff) < 360.0 : glVertex2d_(X, Y) : EndIf
        For i = 0 To segments
          currentAngle = startAngle + (i * stepAngle)
          angle = Radian(currentAngle)
          glVertex2d_(X + Cos(angle) * Radius, Y + Sin(angle) * Radius)
        Next
        glEnd_()
      Else
        Protected halfStroke.d = *m_glDraw\Stroke * 0.5
        ; 1. Outer curved border as thick band
        glBegin_(#GL_TRIANGLE_STRIP)
        For i = 0 To segments
          currentAngle = startAngle + (i * stepAngle)
          angle = Radian(currentAngle)
          glVertex2d_(X + Cos(angle) * (Radius + halfStroke), Y + Sin(angle) * (Radius + halfStroke))
          glVertex2d_(X + Cos(angle) * (Radius - halfStroke), Y + Sin(angle) * (Radius - halfStroke))
        Next
        glEnd_()

        ; 2. Two radial edge lines (if not a full 360° circle)
        If Abs(diff) < 360.0
          Protected a1.d = Radian(startAngle), a2.d = Radian(startAngle + diff)
          Protected nx1.d = -Sin(a1) * halfStroke, ny1.d = Cos(a1) * halfStroke
          Protected nx2.d = -Sin(a2) * halfStroke, ny2.d = Cos(a2) * halfStroke

          glBegin_(#GL_QUADS)
          ; First radial line
          glVertex2d_(X + nx1, Y + ny1)
          glVertex2d_(X - nx1, Y - ny1)
          glVertex2d_(X + Cos(a1) * Radius - nx1, Y + Sin(a1) * Radius - ny1)
          glVertex2d_(X + Cos(a1) * Radius + nx1, Y + Sin(a1) * Radius + ny1)
          ; Second radial line
          glVertex2d_(X + nx2, Y + ny2)
          glVertex2d_(X - nx2, Y - ny2)
          glVertex2d_(X + Cos(a2) * Radius - nx2, Y + Sin(a2) * Radius - ny2)
          glVertex2d_(X + Cos(a2) * Radius + nx2, Y + Sin(a2) * Radius + ny2)
          glEnd_()
        EndIf
      EndIf
    EndIf

    ProcedureReturn #True
  EndProcedure
  
  Procedure.i vEllipse(X.d, Y.d, RadiusX.d, RadiusY.d, Color.l, FillColor.l = #PB_Default, GradientColor.l = #PB_Default, Rotate.d = 0, Flags.i = #False)
  ; ======================================================================
  ; NAME: vEllipse
  ; DESC: Draw a hardware-accelerated ellipse with optional fill, center gradient, and custom rotation axis
  ; VAR(X.d): X-Coordinate of the ellipse's center point
  ; VAR(Y.d): Y-Coordinate of the ellipse's center point
  ; VAR(RadiusX.d): Horizontal radius (semi-major axis)
  ; VAR(RadiusY.d): Vertical radius (semi-minor axis)
  ; VAR(Color.l): 32-Bit RGBA value for the border/outline color (#PB_Default = No outline)
  ; VAR(FillColor.l): 32-Bit RGBA value for the background fill (#PB_Default = No fill)
  ; VAR(GradientColor.l): 32-Bit RGBA value for a radial center gradient (#PB_Default = Solid fill)
  ; VAR(Rotate.d): Rotation angle in degrees around the center point
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Context active fault / Drawing failed; #TRUE=Success
  ; ======================================================================
    If *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf

    Protected i, segments = 72
    Protected angle.d, dx.d, dy.d

    ; Apply matrix transformation around the shape's center origin
    If Rotate <> 0
      GL::GL_PushMatrix()
      GL::GL_Translate(X, Y, 0)
      GL::GL_Rotate(Rotate, 0, 0, 1)
      GL::GL_Translate(-X, -Y, 0)
    EndIf

    ; Pass 1: Draw the filled ellipse surface
    If FillColor <> #PB_Default
      glBegin_(#GL_TRIANGLE_FAN)
      If GradientColor <> #PB_Default
        _gl_SetColor(FillColor)     ; Zentrum (0.0) = FillColor
        glVertex2d_(X, Y)
        _gl_SetColor(GradientColor) ; Außenrand (1.0) = GradientColor
      Else
        _gl_SetColor(FillColor)
        glVertex2d_(X, Y)
      EndIf

      For i = 0 To segments
        angle = i * (2.0 * #PI) / segments
        dx = X + Cos(angle) * RadiusX
        dy = Y + Sin(angle) * RadiusY
        glVertex2d_(dx, dy)
      Next
      glEnd_()
    EndIf

    ; Pass 2: Draw the perimeter outline
    If Color <> #PB_Default And *m_glDraw\Stroke > 0
      _gl_SetColor(Color)
      glBegin_(#GL_LINE_LOOP)
      For i = 0 To segments - 1 ; segments - 1 reicht bei GL_LINE_LOOP, da der letzte Punkt automatisch mit dem ersten verbunden wird
        angle = i * (2.0 * #PI) / segments
        dx = X + Cos(angle) * RadiusX
        dy = Y + Sin(angle) * RadiusY
        glVertex2d_(dx, dy)
      Next
      glEnd_()
    EndIf

    If Rotate <> 0
      GL::GL_PopMatrix()
    EndIf
    ProcedureReturn #True
  EndProcedure

  Procedure.i vEllipseArc(X.d, Y.d, RadiusX.d, RadiusY.d, startAngle.d, endAngle.d, Color.l, Flags.i = #False)
  ; ======================================================================
  ; NAME: vEllipseArc
  ; DESC: Draw a hardware-accelerated open curved ellipse line segment (Ellipse Arc)
  ; VAR(X.d): X-Coordinate of the ellipse's center point
  ; VAR(Y.d): Y-Coordinate of the ellipse's center point
  ; VAR(RadiusX.d): Horizontal radius (semi-major axis)
  ; VAR(RadiusY.d): Vertical radius (semi-minor axis)
  ; VAR(startAngle.d): Starting angle in degrees
  ; VAR(endAngle.d): Ending angle in degrees
  ; VAR(Color.l): 32-Bit RGBA value for the line color
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Context active fault / Drawing failed; #TRUE=Success
  ; ======================================================================
    If *m_glDraw\GadgetID = 0 : ProcedureReturn #False : EndIf
    If RadiusX <= 0 Or RadiusY <= 0 : ProcedureReturn #False : EndIf
    If Color = #PB_Default Or *m_glDraw\Stroke <= 0 : ProcedureReturn #True : EndIf

    Protected i, segments
    Protected t.d, dx.d, dy.d, stepT.d
    Protected nx.d, ny.d, len.d
    Protected halfStroke.d = *m_glDraw\Stroke * 0.5

    Protected radStart.d = Radian(startAngle)
    Protected radEnd.d   = Radian(endAngle)

    Protected tStart.d = ATan2(Cos(radStart) / RadiusX, Sin(radStart) / RadiusY)
    Protected tEnd.d   = ATan2(Cos(radEnd)   / RadiusX, Sin(radEnd)   / RadiusY)

    Protected diff.d = tEnd - tStart
    If diff < 0 : diff + (2.0 * #PI) : EndIf
    If Abs(endAngle - startAngle) >= 360.0 : diff = 2.0 * #PI : EndIf

    ; Höhere Segmentdichte für glatte Innen- und Außenkanten
    segments = Int(Degree(diff) / 2.0)
    If segments < 12 : segments = 12 : EndIf
    stepT = diff / segments

    _gl_SetColor(Color)

    ; Bei sehr dünnen Linien (<= 1.0) reicht GL_LINE_STRIP, darüber GL_TRIANGLE_STRIP
    If *m_glDraw\Stroke <= 1.0
      glLineWidth_(*m_glDraw\Stroke)
      glBegin_(#GL_LINE_STRIP)
      For i = 0 To segments
        t = tStart + (i * stepT)
        glVertex2d_(X + Cos(t) * RadiusX, Y + Sin(t) * RadiusY)
      Next
      glEnd_()
    Else
      glBegin_(#GL_TRIANGLE_STRIP)
      For i = 0 To segments
        t = tStart + (i * stepT)
        dx = X + Cos(t) * RadiusX
        dy = Y + Sin(t) * RadiusY

        ; Exakte Ellipsen-Normale berechnen (Gradient von x²/rx² + y²/ry² = 1)
        nx = Cos(t) / RadiusX
        ny = Sin(t) / RadiusY
        len = Sqr(nx * nx + ny * ny)
        If len > 0
          nx / len
          ny / len
        EndIf

        ; Äußerer und innerer Punkt des Bogens
        glVertex2d_(dx + nx * halfStroke, dy + ny * halfStroke)
        glVertex2d_(dx - nx * halfStroke, dy - ny * halfStroke)
      Next
      glEnd_()
    EndIf

    ProcedureReturn #True
  EndProcedure

  Procedure.i vLine(X.d, Y.d, Width.d, Height.d, Color.l, Flags.i = #False) 
  ; ======================================================================
  ; NAME: vLine
  ; DESC: Draw a single hardware-accelerated straight line defined by start point, width, and height offsets
  ; VAR(X.d): X-Coordinate of the starting point
  ; VAR(Y.d): Y-Coordinate of the starting point
  ; VAR(Width.d): Horizontal distance offset to the line's end point
  ; VAR(Height.d): Vertical distance offset to the line's end point
  ; VAR(Color.l): 32-Bit RGBA value for the line color
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Drawing failed; #TRUE=Success
  ; ======================================================================
    ProcedureReturn vLineXY(X, Y, X + Width, Y + Height, Color, Flags) 
  EndProcedure
  
  Procedure.i vLinesArc(X1.d, Y1.d, X2.d, Y2.d, X3.d, Y3.d, Radius.d, Color.l, Flags.i = #False)
  ; ======================================================================
  ; NAME: vLinesArc
  ; DESC: Draw a hardware-accelerated arc defined by two connecting lines and a radius
  ; VAR(X1.d): X-Coordinate of the first line's starting point
  ; VAR(Y1.d): Y-Coordinate of the first line's starting point
  ; VAR(X2.d): X-Coordinate of the vertex intersection point (corner)
  ; VAR(Y2.d): Y-Coordinate of the vertex intersection point (corner)
  ; VAR(X3.d): X-Coordinate of the second line's destination point
  ; VAR(Y3.d): Y-Coordinate of the second line's destination point
  ; VAR(Radius.d): Radius of the rounding arc fillet
  ; VAR(Color.l): 32-Bit RGBA value for the arc color
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Not implemented / Drawing failed; #TRUE=Success
  ; ======================================================================
    ProcedureReturn #False 
  EndProcedure
  
  Procedure.i vLineH(X.d, Y.d, Width.d, Color.l, Flags.i = #False) 
  ; ======================================================================
  ; NAME: vLineH
  ; DESC: Draw a horizontal hardware-accelerated straight line from a start point
  ; VAR(X.d): X-Coordinate of the starting point
  ; VAR(Y.d): Y-Coordinate of the starting point
  ; VAR(Width.d): Horizontal width offset (length of the line)
  ; VAR(Color.l): 32-Bit RGBA value for the line color
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Drawing failed; #TRUE=Success
  ; ======================================================================
    ProcedureReturn vLineXY(X, Y, X + Width, Y, Color, Flags)
  EndProcedure
  
  Procedure.i vLineV(X.d, Y.d, Height.d, Color.l, Flags.i = #False) 
  ; ======================================================================
  ; NAME: vLineV
  ; DESC: Draw a vertical hardware-accelerated straight line from a start point
  ; VAR(X.d): X-Coordinate of the starting point
  ; VAR(Y.d): Y-Coordinate of the starting point
  ; VAR(Height.d): Vertical height offset (length of the line)
  ; VAR(Color.l): 32-Bit RGBA value for the line color
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Drawing failed; #TRUE=Success
  ; ======================================================================
    ProcedureReturn vLineXY(X, Y, X, Y + Height, Color, Flags) 
  EndProcedure
  
  Procedure.i vTangentsArc(X1.d, Y1.d, X2.d, Y2.d, X3.d, Y3.d, X4.d, Y4.d, Color.l, Flags.i = #False) 
  ; ======================================================================
  ; NAME: vTangentsArc
  ; DESC: Draw a hardware-accelerated arc defined by two tangent lines
  ; VAR(X1.d): X-Coordinate of the first tangent line's start point
  ; VAR(Y1.d): Y-Coordinate of the first tangent line's start point
  ; VAR(X2.d): X-Coordinate of the first tangent line's end point
  ; VAR(Y2.d): Y-Coordinate of the first tangent line's end point
  ; VAR(X3.d): X-Coordinate of the second tangent line's start point (FIXED: changed from .i to .d)
  ; VAR(Y3.d): Y-Coordinate of the second tangent line's start point
  ; VAR(X4.d): X-Coordinate of the second tangent line's end point
  ; VAR(Y4.d): Y-Coordinate of the second tangent line's end point
  ; VAR(Color.l): 32-Bit RGBA value for the arc color
  ; VAR(Flags.i): Custom bitwise operational flags for layout or rendering control
  ; RET : #FALSE=Not implemented / Drawing failed; #TRUE=Success
  ; ======================================================================
    ProcedureReturn #False 
  EndProcedure

  Procedure.d vGetTextWidth(Text.s, Flags.i = #PB_VectorText_Default)
  ; ======================================================================
  ; NAME: vGetTextWidth
  ; DESC: Calculates the vector text width in pixels using the active font
  ; VAR(Text.s): The text string to measure
  ; VAR(Flags.i): Text measurement flags (default = #PB_VectorText_Default)
  ; RET : Text width in pixels (.d)
  ; ======================================================================
    If *m_glDraw = 0 Or Text = "" : ProcedureReturn 0.0 : EndIf
    Protected w.d, tmpImg.i = CreateImage(#PB_Any, 1, 1, 32, #PB_Image_Transparent)
    If tmpImg
      If StartVectorDrawing(ImageVectorOutput(tmpImg))
        If *m_glDraw\CurrentFontID : VectorFont(*m_glDraw\CurrentFontID) : EndIf
        w = VectorTextWidth(Text, Flags)
        StopVectorDrawing()
      EndIf
      FreeImage(tmpImg)
    EndIf
    ProcedureReturn w
  EndProcedure

  Procedure.d vGetTextHeight(Text.s, Flags.i = #PB_VectorText_Default)
  ; ======================================================================
  ; NAME: vGetTextHeight
  ; DESC: Calculates the vector text height in pixels using the active font
  ; VAR(Text.s): The text string to measure
  ; VAR(Flags.i): Text measurement flags (default = #PB_VectorText_Default)
  ; RET : Text height in pixels (.d)
  ; ======================================================================
    If *m_glDraw = 0 : ProcedureReturn 0.0 : EndIf
    If Text = "" : Text = "Hg" : EndIf
    Protected h.d, tmpImg.i = CreateImage(#PB_Any, 1, 1, 32, #PB_Image_Transparent)
    If tmpImg
      If StartVectorDrawing(ImageVectorOutput(tmpImg))
        If *m_glDraw\CurrentFontID : VectorFont(*m_glDraw\CurrentFontID) : EndIf
        h = VectorTextHeight(Text, Flags)
        StopVectorDrawing()
      EndIf
      FreeImage(tmpImg)
    EndIf
    ProcedureReturn h
  EndProcedure

  Procedure.i vSetDotPattern(LineWidth.d, Array Pattern.d(1), Flags.i = #False, StartOffset.d = 0)
    ProcedureReturn #False
  EndProcedure
  
  Procedure.i vDisableDotPattern(State.i = #True) 
    ProcedureReturn #False 
  EndProcedure

EndModule

CompilerIf #PB_Compiler_IsMainFile
  ;- ----------------------------------------------------------------------
  ;-  M O D U L E   T E S T   C O D E
  ;-  ----------------------------------------------------------------------

  XIncludeFile "PbFw_Module_VDraw.pb"

  EnableExplicit

  #vDraw_FLAG_Window = 0
  #Gadget_OpenGL = 1
  #Gadget_Canvas = 2

  #Font = 2

  LoadFont(#Font, "Arial", 16, #PB_Font_Bold)

  Dim Pattern.d(3)

  Pattern(0) = 0
  Pattern(1) = 5
  Pattern(2) = 6
  Pattern(3) = 5

  If OpenWindow(#vDraw_FLAG_Window, 0, 0, 400, 400, "OpenGL Drawing Example", #PB_Window_SystemMenu | #PB_Window_Tool | #PB_Window_ScreenCentered)

    CanvasGadget(#Gadget_Canvas, 210, 10, 180, 180)
    
    OpenGLGadget(#Gadget_OpenGL, 10, 10, 180, 180)
    gl::GL_EnableAntiAliasing()
    
    ; Optional für gefüllte Polygone (auf manchen GPUs hilfreich, auf manchen erzeugt es feine Nähte):
    glEnable_(#GL_POLYGON_SMOOTH)
    glHint_(#GL_POLYGON_SMOOTH_HINT, #GL_NICEST)


    If glDraw::vStartDraw(#Gadget_OpenGL)

      glDraw::vSetFont(FontID(#Font))

      glDraw::vBox(2, 2, 176, 176, $CD0000, $FACE87, $FFF8F0, 0) ; glDraw::#FLAG_Horizontal / glDraw::#FLAG_Diagonal
      
      Define result
      result = glDraw::vText(65, 65, "Text", $701919, 0, #False)
      Debug "vText = " + result
      
      ;glDraw::vSetDotPattern(2, Pattern())

      glDraw::vCircleSector(90, 90, 70, 40, 90, $800000, $00D7FF, $008CFF)
      glDraw::vSetStroke(2)
      glDraw::vLineXY(90, 90, 90 + 80 * Cos(Radian(150)), 90 + 80 * Sin(Radian(150)), $228B22)
      glDraw::vCircle(90, 90, 80, $800000, #PB_Default, #PB_Default)
      ;glDraw::vEllipse(90, 90, 80, 60, $800000, $FACE87, $FFF8F0, 30)
      glDraw::vSetStroke(4)
      glDraw::vEllipseArc(90, 90, 70, 45, 160, 240, $CC3299)
      glDraw::vSetStroke(1)
      glDraw::vCircleArc(90, 90, 70, 250, 340, $008CFF)

      ;glDraw::vDisableDotPattern(#True)

      glDraw::vLine(10, 90, 160, 1, $8515C7)

      glDraw::vStopdraw()
    EndIf


    If vDraw::vStartDraw(#Gadget_Canvas, vDraw::#VDraw_FLAG_Canvas)

      vDraw::vSetFont(FontID(#Font))

      vDraw::vBox(2, 2, 176, 176, $CD0000, $FACE87, $FFF8F0, 0) ; vDraw::#FLAG_Horizontal / vDraw::#FLAG_Diagonal
      vDraw::vText(65, 65, "Text", $701919, #False)

      ;vDraw::SetDotPattern(2, Pattern())

      vDraw::vCircleSector(90, 90, 70, 40, 90, $800000, $00D7FF, $008CFF)
      vDraw::vSetStroke(2)
      vDraw::vLineXY(90, 90, 90 + 80 * Cos(Radian(150)), 90 + 80 * Sin(Radian(150)), $228B22)
      vDraw::vCircle(90, 90, 80, $800000, #PB_Default, #PB_Default)
      ;vDraw::vEllipse(90, 90, 80, 60, $800000, $FACE87, $FFF8F0, 30)
      vDraw::vSetStroke(4)
      vDraw::vEllipseArc(90, 90, 70, 45, 160, 240, $CC3299)
      vDraw::vSetStroke(1)
      vDraw::vCircleArc(90, 90, 70, 250, 340, $008CFF)

      ;vDraw::vDisableDotPattern(#True)

      vDraw::vLine(10, 90, 160, 1, $8515C7)

      vDraw::vStopdraw()
    EndIf

    Repeat
      Define Event = WaitWindowEvent()
    Until Event = #PB_Event_CloseWindow

  EndIf

  DisableExplicit
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 163
; FirstLine = 995
; Folding = -----
; CPU = 5
; CompileSourceDirectory