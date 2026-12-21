; ===========================================================================
;  FILE : PbFw_Module_vDraw.pb
;  NAME : Module Vectror Drawing [vDraw::]
;  DESC : Implements Drawing Commands with the VectorDrawing Library
;  DESC : 
;  DESC : Based on Thorsten Hoeppner's DrawVectorExModule
;  DESC : https://github.com/Hoeppner1867/PureBasic/blob/master/DrawVectorEx/DrawVectorExModule.pbi
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2022/10/27
; VERSION  :  0.11 untested Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
; ChangeLog: 
;{ vDraw:: vs. DrawVectorEx Draw::
;   - I added some more detailed Procedure descriptions
;     and some comments
;   - DrawVectorEx used INTEGER for cooridates, but this is not suitable for mm.
;     For mm output scaling we need floating point values
;
;   - PureBasic Vector drawing use .d (double) as standard, so I changed
;     all variables with .i and .f to .d
;   - I changed all COLOR variables from .q (64Bit) to .l (32Bit)
;     Yes I know that PureBasic recommend to use a Quad COLOR because
;     of negative COLOR values when using a signed Long. 
;     But I use always 32Bit for COLOR. I never do direct compare like Col1>Col2
;
;   - I Included my Standard COLOR:: Module and removed double Functions
;      AlphaColor_(); MixColor_();  BlendColor()!     
;      Changed the AlphaChannel=0 Check to my Version - see MACRO mac_AddAlphaIfNull()
;
;   - I replaced the dpiX(), dpiY() Scaling Procedures with MACROs
;   - Changed Define statment in Procedures to Protected
;
;   - Added Exeption Handling because I want to have it for my Project
;
; 2025/02/02 S.Maag; use Module PX:: now; removed Module COL:: 
; 2024/07/17 S.Maag; added functions for regular Star shape and Triangle from Radius
;
; 2023/08/22 S.Maag; moved all local data to _TThis Structure to prepare for OOP 
;}
;{ TODO:
;}
; ============================================================================

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PbFw.pb"        ; PbFw::     FrameWork control Module
XIncludeFile "..\PbFw_Module_PX.pb"          ; PX::       Purebasic Extention Module
XIncludeFile "..\PbFw_Module_Debug.pb"       ; DBG::      Debug Module

;{ *** All PB Vectro drawing commands ****
   ; AddPathArc                                      
  ; AddPathBox                                      
  ; AddPathCircle                                   
  ; AddPathCurve                                    
  ; AddPathEllipse                                  
  ; AddPathLine
  ; AddPathSegments
  ; AddPathText
  ; BeginVectorLayer
  ; ClipPath
  ; ClosePath
  ; ConvertCoordinateX
  ; ConvertCoordinateY
  ; CustomDashPath
  ; DashPath
  ; DotPath
  ; DrawVectorImage
  ; DrawVectorParagraph
  ; DrawVectorText
  ; EndVectorLayer
  ; FillPath
  ; FillVectorOutput
  ; FlipCoordinatesX
  ; FlipCoordinatesY
  ; IsInsidePath
  ; IsInsideStroke
  ; IsPathEmpty
  ; MovePathCursor
  ; NewVectorPage
  ; PathBoundsHeight
  ; PathBoundsWidth
  ; PathBoundsX
  ; PathBoundsY
  ; PathCursorX
  ; PathCursorY
  ; PathLength
  ; PathPointAngle
  ; PathPointX
  ; PathPointY
  ; PathSegments
  ; PdfVectorOutput
  ; ResetCoordinates
  ; ResetPath
  ; RestoreVectorState
  ; RotateCoordinates
  ; SaveVectorState
  ; ScaleCoordinates
  ; SkewCoordinates
  ; StartVectorDrawing
  ; StopVectorDrawing
  ; StrokePath
  ; SvgVectorOutput
  ; TranslateCoordinates
  ; VectorFont
  ; VectorOutputHeight
  ; VectorOutputWidth
  ; VectorParagraphHeight
  ; VectorResolutionX
  ; VectorResolutionY
  ; VectorSourceCircularGradient
  ; VectorSourceColor
  ; VectorSourceGradientColor
  ; VectorSourceImage
  ; VectorSourceLinearGradient
  ; VectorTextHeight
  ; VectorTextWidth
  ; VectorUnit
;}

;{ _____ DrawEx - Commands _____

; vDraw::Box_()           - similar to Box()
; vDraw::Circle_()        - similar to Circle()
; vDraw::CircleArc_()     - draws a arc of a circle
; vDraw::CircleSector_()  - draws a circle sector
; vDraw::Ellipse_()       - similar to Ellipse()
; vDraw::EllipseArc_()    - draws an arc of a ellipse

; vDraw::Line_()          - similar to Line()
; vDraw::VLine_()         - draws a vertical line
; vDraw::HLine_()         - draws a horizontal line
; vDraw::LineXY_()        - similar to LineXY()
; vDraw::LinesArc()       -
; vDraw::TangentsArc()    -

; vDraw::Font_()          - similar to DrawingFont()
; vDraw::Text_()          - similar to DrawText()
; vDraw::TextWidth_()     - similar to TextWidth()
; vDraw::TextHeight_()    - similar to TextHeight()

; vDraw::SetDotPattern()
; vDraw::DisableDotPattern()

; vDraw::SetStroke_()     - changes the stroke width
; vDraw::StartVector_()   - similar to StartVectorDrawing()
; vDraw::StopVector_()    - similar to StopVectorDrawing()

;}

DeclareModule vDraw
    
  EnumerationBinary EvDrawFlags
    #vDraw_FLAG_Text_Default  = #PB_VectorText_Default 
    #vDraw_FLAG_Text_Visible  = #PB_VectorText_Visible
    #vDraw_FLAG_Text_Offset   = #PB_VectorText_Offset
    #vDraw_FLAG_Text_Baseline = #PB_VectorText_Baseline
    #vDraw_FLAG_Vertical
    #vDraw_FLAG_Horizontal
    #vDraw_FLAG_Diagonal
    #vDraw_FLAG_Window
    #vDraw_FLAG_Image
    #vDraw_FLAG_Printer
    #vDraw_FLAG_Canvas
    #vDraw_FLAG_RotateTopLeft
  EndEnumeration
  
  #vDraw_RoundEnd       = #PB_Path_RoundEnd
  #vDraw_SquareEnd      = #PB_Path_SquareEnd
  #vDraw_RoundCorner    = #PB_Path_RoundCorner
  #vDraw_FLAG_DiagonalCorner = #PB_Path_DiagonalCorner
  
  ;- ----------------------------------------------------------------------
  ;-   Declare Module
  ;  ----------------------------------------------------------------------  
  
  ; To avoid confilcts with PureBasic 2D Drawing commands, we use "v" as Prefix
  
  Declare.i SetInstance(*vDraw.TvDraw)
  Declare.i GetInstance()
  
  Declare.i  vStartDraw(PBNo.i, OutPutType.i=#vDraw_FLAG_Canvas, Unit.i=#PB_Unit_Pixel, Zoom.d=1.0, DPIscaling=#False)
  Declare.i  vStopDraw() 

  Declare.i  vBox(X.d, Y.d, Width.d, Height.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Rotate.d=0, Flags.i=#False)
  Declare.i  vCircle(X.d, Y.d, Radius.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Flags.i=#False)
  Declare.i  vCircleArc(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, Flags.i=#False)
  Declare.i  vCircleSector(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Flags.i=#False)
  
  Declare.i  vEllipse(X.d, Y.d, RadiusX.d, RadiusY.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Rotate.d=0, Flags.i=#False)
  Declare.i  vEllipseArc(X.d, Y.d, RadiusX.d, RadiusY.d, startAngle.d, endAngle.d, Color.l, Flags.i=#False)
  
  Declare.i  vLine(X.d, Y.d, Width.d, Height.d, Color.l, Flags.i=#False)
  Declare.i  vLinesArc(X1.d, Y1.d, X2.d, Y2.d, X3.d, Y3.d, Radius.d, Color.l, Flags.i=#False)
  Declare.i  vLineH(X.d, Y.d, Width.d, Color.l, Flags.i=#False)
  Declare.i  vLineV(X.d, Y.d, Height.d, Color.l, Flags.i=#False)
  Declare.i  vLineXY(X1.d, Y1.d, X2.d, Y2.d, Color.l, Flags.i=#False)
  Declare.i  vSetFont(FontID.i, Size.d=#PB_Default, Flags.i=#False)
  
  Declare.i  vTangentsArc(X1.d, Y1.d, X2.d, Y2.d, X3.i, Y3.d, X4.d, Y4.d, Color.l, Flags.i=#False)
  Declare.i  vText(X.d, Y.d, Text$, Color.l, Angle.d=0, Flags.i=#False)
  Declare.d  vGetTextWidth(Text.s,  Flags.i=#PB_VectorText_Default) ; [ #FLAG_Text_Default / #FLAG_Text_Visible / #FLAG_Text_Offset ]
  Declare.d  vGetTextHeight(Text.s, Flags.i=#PB_VectorText_Default) ; [ #FLAG_Text_Default / #FLAG_Text_Visible / #FLAG_Text_Offset / #FLAG_Text_Baseline ]
  
  Declare.i  vSetDotPattern(LineWidth.d, Array Pattern.d(1), Flags.i=#False, StartOffset.d=0)
  Declare.i  vDisableDotPattern(State.i=#True)
  Declare.i  vSetStroke(LineWidth.d=1)
  
  Declare.d  vParagraph(X.d, Y.d, Width.d, Height.d, Text$, Color.l, Align.i = #PB_VectorParagraph_Left)
  Declare.i  vNewPage()

EndDeclareModule


Module vDraw
  
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)  ; Lists the Module in the ModuleList (for statistics)
    
  ;- ----------------------------------------------------------------------
  ;- Module Private Functions
  ;- ----------------------------------------------------------------------
  
  #VectorDrawingNotStarted = DBG::#DBG_Err_VectorDrawingNotStarted
  Global memScaleX.d = 1.0  ; total Zoom factor X [DPIscalingX * Zoom]
  Global memScaleY.d = 1.0  ; total Zoom factor Y [DPIscalingY * Zoom]
  Global memDPIscaling = #False
  
  Procedure _Exception(FName.s, ExceptionType)
    ; ======================================================================
    ; NAME: Vraw::_Exception
    ; DESC: Modul Exeption Handler
    ; VAR(FName): Function Name which caused the Exeption
    ; RET : -
    ; ======================================================================
    
    ; Call the Exception Handler Function in the Module Exception
    DBG::Exception(#PB_Compiler_Module, FName, ExceptionType)
    ProcedureReturn ExceptionType
  EndProcedure
  
  Structure _TPoint
    X.d     ; X As Double (64Bit Float)
    Y.d     ; Y As Double (64Bit Float)
  EndStructure

  Structure _TLineInfo
    Width.d
    State.i
    Flags.i
    Offset.i
    Array Pattern.d(1)
  EndStructure  
      
  ; new hVdraw with full drawing and Output Info!
  ; use for *This
  Structure TvDraw
    Line._TLineInfo
    Stroke.d
    VStart.i
    PBNo.i
    OutPutType.i  ; = #vDraw_FLAG_Canvas
    Unit.i        ; = #PB_Unit_Pixel
    Zoom.d        ; =1.0
    DPIscaling.i    ; =#False
  EndStructure
  
  Global m_vDraw.TvDraw
  Global *m_vDraw.TvDraw = @m_vDraw
  
  ; ======================================================================
  ; NAME: mac_AddAlphaIfNull
  ; DESC: Macro to set the Alpha Channel to 255 if it is 0 (=transparent)
  ; DESC: It's why drawing with Alpha=0 shows nothing because color is
  ; DESC: invisibel
  ; VAR(COLOR): The Color Value 32Bit 
  ; RET : -
  ; ======================================================================
   
  Macro mac_dpiX (Value)
    DesktopScaledX(Value)
  EndMacro
  
  Macro mac_dpiY (Value)
    DesktopScaledY(Value)
  EndMacro
  
  Macro mac_ScaleX(Value)
    Value * memScaleX  
  EndMacro
  
  Macro mac_ScaleY(Value)
    Value * memScaleY  
  EndMacro

  ; REPLACED with Macros mac_dpiX mac_dpiY
  
  ;   Procedure.d dpiX(Value.d)
  ;     ProcedureReturn DesktopScaledX(Value)
  ;   EndProcedure
  ;   
  ;   Procedure.d dpiY(Value.d)
  ;     ProcedureReturn DesktopScaledY(Value)
  ;   EndProcedure
  
  ; Private
  Procedure _LineXY(X1.d, Y1.d, X2.d, Y2.d, Color.l)
    
    PX::SetAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0

    MovePathCursor(X1, Y1)
    AddPathLine(X2, Y2)
    VectorSourceColor(Color)
    
    With *m_vDraw
      If \Line\State And \Line\Width > 0
        CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
      Else
        StrokePath(\Stroke)
      EndIf  
    EndWith
  EndProcedure
  
  ; Private
  Procedure.i _FindLinesIntersection(L1_X1.d, L1_Y1.d, L1_X2.d, L1_Y2.d, L2_X1.d, L2_Y1.d, L2_X2.d, L2_Y2.d, *isP._TPoint)
    Protected.d L1_W, L1_H, L2_W, L2_H, Denominator, T1, T2
    
    L1_W = L1_X2 - L1_X1
    L1_H = L1_Y2 - L1_Y1
    L2_W = L2_X2 - L2_X1
    L2_H = L2_Y2 - L2_Y1
  
    Denominator = (L1_H * L2_W - L1_W * L2_H)
    T1 = ((L1_X1 - L2_X1) * L2_H + (L2_Y1 - L1_Y1) * L2_W) / Denominator
  
    If IsInfinity(T1)   ; if T1 is not a valid number
      ProcedureReturn #False 
    EndIf
  
    T2 = ((L2_X1 - L1_X1) * L1_H + (L1_Y1 - L2_Y1) * L1_W) / Denominator
    
    ; Intersection Point
    *isP\X = L1_X1 + L1_W * T1
    *isP\Y = L1_Y1 + L1_H * T2
  
    ProcedureReturn #True
  EndProcedure
  
  ; Private  
  Procedure.d _FindArcFromTangents(X1.d, Y1.d, X2.d, Y2.d, X3.i, Y3.d, X4.d, Y4.d, *isPoint._TPoint)
    Protected.d dX, dY, dX1, dY1, dX2, dY2, Radius
    Protected._TPoint sPoint, pPoint1, pPoint2, isCircle
   
    If _FindLinesIntersection(X1, Y1, X2, Y2, X3, Y3, X4, Y4, *isPoint)
    
      dX1 = X2 - X1
      dY1 = Y2 - Y1
  
      pPoint1\X = X2 - dY1
      pPoint1\Y = X2 + dX1
      
      dX2 = X3 - X4
      dY2 = Y3 - Y4
      
      pPoint2\X = X3 - dY2
      pPoint2\Y = Y3 + dX2
      
      If _FindLinesIntersection(X2, Y2, pPoint1\X, pPoint1\Y, X3, Y3, pPoint2\X, pPoint2\Y, @isCircle)
    
        dX = X2 - isCircle\X
        dY = Y2 - isCircle\Y
      
        Radius = Sqr(dX * dX + dY * dY)
        
        ProcedureReturn Radius
      EndIf   
    EndIf  
  EndProcedure  
  
  Procedure _CalculateStarPoints(Array StarPoints._TPoint(1), outerRadius.d, innerRadius.d, numPoints, StartAngle=0)
  ; ======================================================================
  ; NAME: CalculateStarPoints
  ; DESC: Calculates the Points of a regular Star
  ; VAR(Array StarPoints.Point(1)): Arry to return the Pionts
  ; VAR(outerRadius.f): Radius of the outer circle
  ; VAR(outerRadius.f): Radius of the inner circle
  ; VAR(numPoints): Number of Points/Spikes
  ; VAR(StartAngle) : Angle of the first Spike [0..360°]
  ; RET :
  ; ======================================================================
    Protected.d Phi, dPhi
    Protected.i I
    
    Dim StarPoints(2* numPoints - 1)
    
    Phi = Radian(StartAngle)
    dPhi = #PI /numPoints
    
    For I = 0 To numPoints - 1
      ; Calculate outer point
      StarPoints(I * 2)\x = Sin(Phi) * outerRadius
      StarPoints(I * 2)\y = Cos(Phi) * outerRadius
      Phi = Phi + dPhi
      
      ; Calculate inner point
      StarPoints(I * 2 + 1)\x = Sin(Phi) * innerRadius
      StarPoints(I * 2 + 1)\y = Cos(Phi) * innerRadius
      Phi = Phi + dPhi
    Next 
  EndProcedure
  
  Procedure _CalculateTrianglePoints(Array TrianglePoints._TPoint(1), radius.d, StartAngle=0)
    ; ======================================================================
    ; NAME: CalculateTrianglePoints
    ; DESC: Calculates the Points of an equilateral triangle
    ; VAR(Array TrianglePoints._TPoint(1)): Array to return the Points
    ; VAR(radius.d) : Radius of the circle circumscribed around the triangle
    ; VAR(StartAngle) : Angle of the first vertex [0..360°]
    ; RET :
    ; ======================================================================
    Protected.f Phi, dPhi
    Protected.i I
    
    Dim TrianglePoints(2)
    
    Phi = Radian(StartAngle)
    dPhi = 2 * #PI / 3 ; 120 degrees for equilateral triangle
    
    For I = 0 To 2
      TrianglePoints(I)\x = Sin(Phi) * radius
      TrianglePoints(I)\y = Cos(Phi) * radius
      Phi + dPhi
    Next I
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Module Public Functions
  ;- ----------------------------------------------------------------------
  
  Procedure.i SetInstance(*vDraw.TvDraw)
    Protected.i ret = *m_vDraw
    If *vDraw   
      *m_vDraw = *vDraw
    EndIf
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i GetInstance()
    ProcedureReturn *m_vDraw
  EndProcedure
  
  Procedure.i vStartDraw(PBNo.i, OutPutType.i=#vDraw_FLAG_Canvas, Unit.i=#PB_Unit_Pixel, Zoom.d=1.0, DPIscaling=#False) 
  ; ======================================================================
  ; NAME: vStartDraw
  ; DESC: Start Vector Drawing
  ; VAR(PB_No): PureBasic Number; #Gadget, #Image. #Window
  ; VAR(OutPutType): #FLAG_Canvas, #FLAG_Image, #FLAG_Window, #FLAG_Printer
  ; VAR(Unit): #PB_Unit_Pixel, #PB_Unit_Millimeter, #PB_Unit_Inch, #PB_Unit_Point
  ; VAR(Zoom.d): Zoom factor
  ; VAR(DPIscaling) : Desktop/OS DPI-Scaling #FALE=OFF, #TRUE=ON
  ; RET : 0=FAULT;  <>0 Drawing started
  ; ======================================================================
    
    *m_vDraw\Stroke = 1
    
    memDpiScaling = DPIscaling 

    If memDPIscaling
      memScaleX = Zoom * mac_ScaleX(1)
      memScaleY = Zoom * mac_ScaleY(1)
    Else
      memScaleX = Zoom
      memScaleY = Zoom
    EndIf
  
    Select OutPutType
        
      Case #vDraw_FLAG_Canvas
        If IsGadget(PbNo)
          If GadgetType(PbNo) = #PB_GadgetType_Canvas
            If StartVectorDrawing(CanvasVectorOutput(PBNo, Unit))
              *m_vDraw\VStart = #True
            EndIf
          EndIf
        EndIf  
        
      Case #vDraw_FLAG_Image
        If IsImage(PbNo)
          If StartVectorDrawing(ImageVectorOutput(PBNo, Unit))
            *m_vDraw\VStart = #True
          EndIf
        EndIf
        
      Case #vDraw_FLAG_Window
        If IsWindow(PbNo)
          If StartVectorDrawing(WindowVectorOutput(PBNo, Unit))
            *m_vDraw\VStart = #True   
          EndIf
        EndIf
        
      Case #vDraw_FLAG_Printer    
        If StartVectorDrawing(PrinterVectorOutput(Unit))
          *m_vDraw\VStart = #True
        EndIf
        
    EndSelect
        
    If *m_vDraw\VStart = #False
      _Exception(#PB_Compiler_Procedure, #VectorDrawingNotStarted)
    EndIf
    
    ProcedureReturn *m_vDraw\VStart
  EndProcedure
  
  Procedure.i vStopDraw() 
  ; ======================================================================
  ; NAME: StopVector_
  ; DESC: Stops the Vector Drawing 
  ; RET : #True
  ; ======================================================================
    
    *m_vDraw\Stroke = 0
    *m_vDraw\Vstart = #False     ; clear the Start indication of VectorDrawing
    StopVectorDrawing()
    ProcedureReturn #True
  EndProcedure

  Procedure.i vBox(X.d, Y.d, Width.d, Height.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Rotate.d=0, Flags.i=#False)
  ; ======================================================================
  ; NAME: vBox
  ; DESC: Draws a Box 
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Width): The Box width
  ; VAR(Height): The Box height
  ; VAR(Color): Drawing Color
  ; VAR(FillColor): FillColor
  ; VAR(GradientColor): GradientColor
  ; VAR(Rotate): Rotation Angle in degree [+/-360] (default: around center)
  ; VAR(Flags): FLAGs (#vDraw_FLAG_RotateTopLeft for top-left pivot)
  ; RET : #True on success, #VectorDrawingNotStarted on error
  ; ======================================================================
    Protected ret.i = #True
    
    If *m_vDraw And *m_vDraw\VStart  ; if Vector drawing is started
  
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Width  = mac_ScaleX(Width)
      Height = mac_ScaleY(Height)
       
      PX::SetAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
      
      If Rotate <> 0
        SaveVectorState()
        If Flags & #vDraw_FLAG_RotateTopLeft
          RotateCoordinates(X, Y, Rotate)
        Else
          RotateCoordinates(X + Width * 0.5, Y + Height * 0.5, Rotate)
        EndIf
      EndIf
      
      AddPathBox(X, Y, Width, Height)
      VectorSourceColor(Color)
      
      If FillColor <> #PB_Default
        PX::SetAlphaIfNull(FillColor) ; set Alpha Channel to 255 if it is 0
  
        If GradientColor <> #PB_Default
          PX::SetAlphaIfNull(GradientColor) ; set Alpha Channel to 255 if it is 0

          If Flags & #vDraw_FLAG_Horizontal
            VectorSourceLinearGradient(X, Y, X + Width, Y)
          ElseIf Flags & #vDraw_FLAG_Diagonal
            VectorSourceLinearGradient(X, Y, X + Width, Y + Height)
          Else
            VectorSourceLinearGradient(X, Y, X, Y + Height)
          EndIf
          VectorSourceGradientColor(FillColor, 1.0)
          VectorSourceGradientColor(GradientColor, 0.0)
          FillPath(#PB_Path_Preserve)
        Else
          VectorSourceColor(FillColor)
          FillPath(#PB_Path_Preserve)
        EndIf
      EndIf
      
      VectorSourceColor(Color)
      
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith

      If Rotate <> 0
        RestoreVectorState()
      EndIf
    
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret                     
  EndProcedure
  
  Procedure.i vCircle(X.d, Y.d, Radius.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Flags.i=#False)
  ; ======================================================================
  ; NAME: vCircle
  ; DESC: Draws a Circle 
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Radius): Radius
  ; VAR(Color): Drawing Color
  ; VAR(FillColor): FillColor
  ; VAR(GradientColor): GradientColor
  ; VAR(Flags): FLAGs
  ; RET : -
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
   
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Radius = mac_ScaleX(Radius)
       
      PX::SetAlphaIfNull(Color)             ; set Alpha Channel to 255 if it is 0
      
      AddPathCircle(X, Y, Radius)
      
      If FillColor <> #PB_Default
        
        PX::SetAlphaIfNull(FillColor)       ; set Alpha Channel to 255 if it is 0
        
        If GradientColor <> #PB_Default
          PX::SetAlphaIfNull(GradientColor) ; set Alpha Channel to 255 if it is 0
          
          VectorSourceCircularGradient(X, Y, Radius)
          VectorSourceGradientColor(FillColor, 1.0)
          VectorSourceGradientColor(GradientColor, 0.0)
          FillPath(#PB_Path_Preserve)
        Else
          VectorSourceColor(FillColor)
          FillPath(#PB_Path_Preserve)
        EndIf
        
      EndIf
      
      VectorSourceColor(Color)
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
    
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret                  
  EndProcedure
  
  Procedure.i vCircleArc(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vCircleArc
  ; DESC: Draws a Circle Arc
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Radius): Radius
  ; VAR(startAngle): Start Angle
  ; VAR(endAngle): End Angle
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs
  ; RET : -
  ; ======================================================================
  
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
      
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Radius = mac_ScaleX(Radius)
       
      PX::SetAlphaIfNull(Color)           ; set Alpha Channel to 255 if it is 0
      
      AddPathCircle(X, Y, Radius, startAngle, endAngle)
      
      VectorSourceColor(Color)
      
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
      
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret                  
  EndProcedure
  
  Procedure.i vCircleSector(X.d, Y.d, Radius.d, startAngle.d, endAngle.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Flags.i=#False)
  ; ======================================================================
  ; NAME: vCircleSector
  ; DESC: Draws a Circle Sector 
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Radius): Radius
  ; VAR(startAngle): Start Angle
  ; VAR(endAngle): End Angle
  ; VAR(Color): Drawing Color
  ; VAR(FillColor): FillColor
  ; VAR(GradientColor): GradientColor
  ; VAR(Flags): FLAGs
  ; RET : -
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
    
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Radius = mac_ScaleX(Radius)
       
      PX::SetAlphaIfNull(Color)             ; set Alpha Channel to 255 if it is 0
  
      MovePathCursor(X, Y)
      AddPathCircle(X, Y, Radius, startAngle, endAngle, #PB_Path_Connected)
      ClosePath()
      
      If FillColor <> #PB_Default
        
        PX::SetAlphaIfNull(FillColor)       ; set Alpha Channel to 255 if it is 0
        
        If GradientColor <> #PB_Default
          PX::SetAlphaIfNull(GradientColor) ; set Alpha Channel to 255 if it is 0
          
          VectorSourceCircularGradient(X, Y, Radius)
          VectorSourceGradientColor(FillColor, 0.0)
          VectorSourceGradientColor(GradientColor, 1.0)
          FillPath(#PB_Path_Preserve)
        Else
          VectorSourceColor(FillColor)
          FillPath(#PB_Path_Preserve)
        EndIf
        
      EndIf
      
      VectorSourceColor(Color)
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret               
  EndProcedure
    
  Procedure.i vEllipse(X.d, Y.d, RadiusX.d, RadiusY.d, Color.l, FillColor.l=#PB_Default, GradientColor.l=#PB_Default, Rotate.d=0, Flags.i=#False)
  ; ======================================================================
  ; NAME: vEllipse
  ; DESC: Draws a Ellipse
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(RadiusX): X-Radius
  ; VAR(RadiusY): Y-Radius
  ; VAR(Color): Drawing Color
  ; VAR(FillColor): FillColor
  ; VAR(GradientColor): GradientColor
  ; VAR(Rotate): Rotation Angle in degree [+/-360]
  ; VAR(Flags): FLAGs
  ; RET : -
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started

      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      RadiusX = mac_ScaleX(RadiusX)
      RadiusY = mac_ScaleY(RadiusY)
        
      PX::SetAlphaIfNull(Color)             ; set Alpha Channel to 255 if it is 0
      
      If Rotate <>0 : RotateCoordinates(X, Y, Rotate) : EndIf
      
      AddPathEllipse(X, Y, RadiusX, RadiusY)
      
      If FillColor <> #PB_Default
        
        PX::SetAlphaIfNull(FillColor)       ; set Alpha Channel to 255 if it is 0
        
        If GradientColor <> #PB_Default
          PX::SetAlphaIfNull(GradientColor) ; set Alpha Channel to 255 if it is 0
          
          If RadiusX > RadiusY
            VectorSourceCircularGradient(X, Y, RadiusX)
          Else
            VectorSourceCircularGradient(X, Y, RadiusY)
          EndIf 
          
          VectorSourceGradientColor(FillColor, 1.0)
          VectorSourceGradientColor(GradientColor, 0.0)
          FillPath(#PB_Path_Preserve)
          
        Else
          VectorSourceColor(FillColor)
          FillPath(#PB_Path_Preserve)
        EndIf
        
      EndIf
      
      VectorSourceColor(Color)
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
      If Rotate <>0 : RotateCoordinates(X, Y, -Rotate) : EndIf
      
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret             
  EndProcedure
  
  Procedure.i vEllipseArc(X.d, Y.d, RadiusX.d, RadiusY.d, startAngle.d, endAngle.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vEllipseArc
  ; DESC: Draws a Ellipse Arc {Ellipsenbogen}
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(RadiusX): X-Radius
  ; VAR(RadiusY): Y-Radius
  ; VAR(startAngle): Start Angle
  ; VAR(endAngle): End Angle
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs
  ; RET : -
  ; ======================================================================
   
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
      
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      RadiusX = mac_ScaleX(RadiusX)
      RadiusY = mac_ScaleY(RadiusY)
        
      PX::SetAlphaIfNull(Color)         ; set Alpha Channel to 255 if it is 0
     
      AddPathEllipse(X, Y, RadiusX, RadiusY, startAngle, endAngle)
      VectorSourceColor(Color)
      
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret          
  EndProcedure

  Procedure.i vLine(X.d, Y.d, Width.d, Height.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vLine
  ; DESC: Draws a Line
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Width):  The Line width  :  X2 = X + Width
  ; VAR(Height): The Line height :  Y2 = Y + Height
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started

      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Width  = mac_ScaleX(Width)
      Height = mac_ScaleY(Height)
      
      ; AlphaCheck will be done in _LineXY()
      ; PX::SetAlphaIfNull(Color)     ; set Alpha Channel to 255 if it is 0
      
      If Width And Height
        
        If Width > 1
           _LineXY(X, Y, X + Width, Y, Color)
         Else
           _LineXY(X, Y, X, Y + Height, Color)
        EndIf
        
      EndIf
    
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret        
  EndProcedure
  
  Procedure.i vLineV(X.d, Y.d, Height.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vLineV
  ; DESC: Draws a vertical Line
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Height): The Line height :  Y2 = Y + Height
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started

      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Height = mac_ScaleY(Height)
      
      ; AlphaCheck will be done in _LineXY()
      ; mac_AddAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
      
      If Height
        _LineXY(X, Y, X, Y + Height, Color)
      EndIf
      
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret        
  EndProcedure
  
  Procedure.i vLineH(X.d, Y.d, Width.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vLineH
  ; DESC: Draws a horizontal Line
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Width):  The Line width  :  X2 = X + Width
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs
  ; ======================================================================
   
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
      
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Width  = mac_ScaleX(Width)
      
      ; AlphaCheck will be done in _LineXY()
      ; mac_AddAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
      
      If Width > 1 
        _LineXY(X, Y, X + Width, Y, Color)
      EndIf    
      
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret  
  EndProcedure
  
  Procedure.i vLineXY(X1.d, Y1.d, X2.d, Y2.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vLineXY
  ; DESC: Draws a Line between 2 Points
  ; VAR(X1): X-Coordinate Point 1
  ; VAR(Y1): Y-Coordinate Point 1
  ; VAR(X2): X-Coordinate Point 2
  ; VAR(Y2): Y-Coordinate Point 2
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs
  ; RET.i: 0 or ExeptionType
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
   
      X1 = mac_ScaleX(X1)
      Y1 = mac_ScaleY(Y1)
      X2 = mac_ScaleX(X2)
      Y2 = mac_ScaleY(Y2)
      
      ; AlphaCheck will be done in _LineXY()
      ; mac_AddAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
  
      _LineXY(X1, Y1, X2, Y2, Color)
      
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret  
  EndProcedure
    
  Procedure.i vLinesArc(X1.d, Y1.d, X2.d, Y2.d, X3.d, Y3.d, Radius.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vLinesArc
  ; DESC: Draws a Arc between 3 Points 
  ; VAR(X1): X-Coordinate Point 1
  ; VAR(Y1): Y-Coordinate Point 1
  ; VAR(X2): X-Coordinate Point 2
  ; VAR(Y2): Y-Coordinate Point 2
  ; VAR(X3): X-Coordinate Point 3
  ; VAR(Y3): Y-Coordinate Point 3
  ; VAR(Radius): Radius Curve Radius
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs   
  ; RET.i: 0 or ExeptionType
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started

      X1 = mac_ScaleX(X1)
      Y1 = mac_ScaleY(Y1)
      X2 = mac_ScaleX(X2)
      Y2 = mac_ScaleY(Y2)
      X3 = mac_ScaleX(X3)
      Y3 = mac_ScaleY(Y3)
      Radius = mac_ScaleX(Radius)
      
      PX::SetAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
      
      MovePathCursor(X1, Y1)
      AddPathArc(X2, Y2, X3, Y3, Radius)
      AddPathLine(X3, Y3)
      
      VectorSourceColor(Color)
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i vTangentsArc(X1.d, Y1.d, X2.d, Y2.d, X3.i, Y3.d, X4.d, Y4.d, Color.l, Flags.i=#False)
  ; ======================================================================
  ; NAME: vTangentsArc
  ; DESC: Draws a tangetial ARC 
  ; VAR(X1): X-Coordinate Point 1
  ; VAR(Y1): Y-Coordinate Point 1
  ; VAR(X2): X-Coordinate Point 2
  ; VAR(Y2): Y-Coordinate Point 2
  ; VAR(X3): X-Coordinate Point 3
  ; VAR(Y3): Y-Coordinate Point 3
  ; VAR(X4): X-Coordinate Point 4
  ; VAR(Y4): Y-Coordinate Point 4
  ; VAR(Color): Drawing Color
  ; VAR(Flags): FLAGs   
  ; RET.i: 0 or ExeptionType
  ; ======================================================================
    Protected Angle.d
    Protected isP._TPoint ; Intersection Point
    Protected ret
    
    If *m_vDraw\VStart  ; if Vector drawing is started
      
      X1 = mac_ScaleX(X1)
      Y1 = mac_ScaleY(Y1)
      X2 = mac_ScaleX(X2)
      Y2 = mac_ScaleY(Y2)
      X3 = mac_ScaleX(X3)
      Y3 = mac_ScaleY(Y3)
      X4 = mac_ScaleX(X4)
      Y4 = mac_ScaleY(Y4)
       
      PX::SetAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
      
      Angle = _FindArcFromTangents(X1, Y1, X2, Y2, X3, Y3, X4, Y4, @isP)
      
      MovePathCursor(X1, Y1)
      AddPathLine(X2, Y2)
      AddPathArc(isP\X, isP\Y, X3, Y3, Angle)
      AddPathLine(X4, Y4)
  
      VectorSourceColor(Color)
      With *m_vDraw
        If \Line\State And \Line\Width > 0
          CustomDashPath(\Line\Width, \Line\Pattern(), \Line\Flags, \Line\Offset)
        Else
          StrokePath(\Stroke)
        EndIf  
      EndWith
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)
    EndIf 
    
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i vSetFont(FontID.i, Size.d=#PB_Default, Flags.i=#False)
  ; ======================================================================
  ; NAME: vSetFont
  ; DESC: Set the Font and Size
  ; VAR(X): 
  ; VAR(FontID): Font ID
  ; VAR(Size): Font Size
  ; VAR(Flags): FLAGs
  ; RET : -
  ; ======================================================================
   
    Size = mac_ScaleY(Size)
    
    If Size <= 0
      VectorFont(FontID)
    Else
      VectorFont(FontID, Size)
    EndIf

  EndProcedure

  Procedure.i vText(X.d, Y.d, Text$, Color.l, Rotate.d=0, Flags.i=#False)
  ; ======================================================================
  ; NAME: vText
  ; DESC: Draws a Text at X, Y
  ; VAR(X): X-Coordinate
  ; VAR(Y): Y-Coordinate
  ; VAR(Text$): The Text String
  ; VAR(Flags): FLAGs   
  ; RET.i: 0 or ExeptionType
  ; ======================================================================
    
    Protected ret
    
    If *m_vDraw\VStart

      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
       
      PX::SetAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0
      
      If Rotate <> 0 : RotateCoordinates(X, Y, Rotate) : EndIf
      
      MovePathCursor(X, Y)
      VectorSourceColor(Color)
      DrawVectorText(Text$)
  
      If Rotate <> 0 : RotateCoordinates(X, Y, -Rotate) : EndIf
    Else
      ret = #VectorDrawingNotStarted
      _Exception(#PB_Compiler_Procedure, ret)     
    EndIf
    
    ProcedureReturn ret
  EndProcedure
  
  Procedure.d vGetTextWidth(Text.s, Flags.i=#PB_VectorText_Default)
    ; ======================================================================
    ; NAME: vGetTextWidth
    ; DESC: Calculates the Text Width
    ; VAR(X): 
   ; RET : Text width in units according to the setting Pixel, mm ...
    ; ======================================================================
   
    Protected ret.d
    
    If *m_vDraw\VStart
      ret= VectorTextWidth(Text, Flags)
    Else
      ret= 0
      _Exception(#PB_Compiler_Procedure, #VectorDrawingNotStarted)
    EndIf
    
    ProcedureReturn ret
 EndProcedure
  
  Procedure.d vGetTextHeight(Text.s, Flags.i=#PB_VectorText_Default)
  ; ======================================================================
  ; NAME: vGetTextHeight
  ; DESC: Calculates the Text Height
  ; VAR(Text$): The Text String
  ; VAR(Flags): FLAGs   
  ; RET : Text width in units according to the setting Pixel, mm ...
  ; ======================================================================
    Protected ret.d
    
    If *m_vDraw\VStart
      ret= VectorTextHeight(Text, Flags)  
    Else
      ret= 0
      _Exception(#PB_Compiler_Procedure, #VectorDrawingNotStarted)
    EndIf
    
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i vSetDotPattern(LineWidth.d, Array Pattern.d(1), Flags.i=#False, StartOffset.d=0)
  ; ======================================================================
  ; NAME: vSetDotPattern
  ; DESC: Sets the DotPattern
  ; VAR(LineWidth): LineWidth (thickness)
  ; VAR(Array Patternd(1): The pattern definition (dash and dot length)    
  ; VAR(Flags): FLAGs   
  ; VAR(StartOffset): Sart Offset        
  ; RET : .
  ; ======================================================================
    
    With *m_vDraw
      \Line\Width = mac_ScaleX(LineWidth)
       
      CopyArray(Pattern(), \Line\Pattern())
      
      \Line\Flags     = Flags
      \Line\Offset    = StartOffset
      
      If LineWidth
        \Line\State = #True
      Else
        \Line\State = #False
      EndIf
    EndWith
  EndProcedure
  
  Procedure.i vDisableDotPattern(NewState.i=#True)
  ; ======================================================================
  ; NAME: vDisableDotPattern
  ; DESC: Disable/Enable DotPattern
  ; VAR(NewState): #FALSE=Disabled, #TRUE=Enabled
  ; RET : -
  ; ======================================================================
    
    With *m_vDraw
      If NewState
        \Line\State = #False
      Else  
        \Line\State = #True
      EndIf
    EndWith
  EndProcedure  

  Procedure.i vSetStroke(LineWidth.d=1)
  ; ======================================================================
  ; NAME: vSetStroke
  ; DESC: Sets the Stroke, LineWidth (thikness)
  ; VAR(LineWidth): Line width (thickness)
  ; RET : .
  ; ======================================================================
    
    *m_vDraw\Stroke = LineWidth
  EndProcedure
  
  Procedure.d vParagraph(X.d, Y.d, Width.d, Height.d, Text$, Color.l, Align.i = #PB_VectorParagraph_Left)
  ; ======================================================================
  ; NAME: vParagraph
  ; DESC: Draws word-wrapped multi-line text inside a bounding box and
  ;       returns the actual rendered height in current units (e.g. mm).
  ; VAR(X):      Left coordinate
  ; VAR(Y):      Top coordinate
  ; VAR(Width):  Maximum paragraph width
  ; VAR(Height): Maximum bounding box height
  ; VAR(Text$):  Multi-line text string
  ; VAR(Color):  32-bit text color
  ; VAR(Align):  #PB_VectorParagraph_Left, _Center, _Right, or _Block
  ; RET.d: Rendered paragraph height in current units (unscaled)
  ; ======================================================================
    Protected usedH.d = 0.0
    If *m_vDraw\VStart
      X = mac_ScaleX(X)
      Y = mac_ScaleY(Y)
      Width = mac_ScaleX(Width)
      Height = mac_ScaleY(Height)

      PX::SetAlphaIfNull(Color) ; set Alpha Channel to 255 if it is 0

      MovePathCursor(X, Y)
      VectorSourceColor(Color)
      DrawVectorParagraph(Text$, Width, Height, Align)
      usedH = VectorParagraphHeight(Text$, Width, Height) / memScaleY
    Else
      _Exception(#PB_Compiler_Procedure, #VectorDrawingNotStarted)
    EndIf
    ProcedureReturn usedH
  EndProcedure

  Procedure.i vNewPage()
  ; ======================================================================
  ; NAME: vNewPage
  ; DESC: Advances a multi-page printer or vector output job to the next page.
  ; RET.i: #True on success, #False if vector drawing was not started
  ; ======================================================================
    If *m_vDraw\VStart
      NewVectorPage()
      ProcedureReturn #True
    EndIf
    _Exception(#PB_Compiler_Procedure, #VectorDrawingNotStarted)
    ProcedureReturn #False
  EndProcedure

EndModule

CompilerIf #PB_Compiler_IsMainFile
 ;- ----------------------------------------------------------------------
 ;-  M O D U L E   T E S T   C O D E
 ;-  ---------------------------------------------------------------------- 
  
  EnableExplicit
 
  #vDraw_FLAG_Window = 0
  #Gadget = 1
  #Font   = 2
  
  LoadFont(#Font, "Arial", 16, #PB_Font_Bold)
  
  Dim Pattern.d(3)
  
  Pattern(0) = 0
  Pattern(1) = 5
  Pattern(2) = 6
  Pattern(3) = 5
  
  If OpenWindow(#vDraw_FLAG_Window, 0, 0, 200, 200, "VectorDrawing Example", #PB_Window_SystemMenu|#PB_Window_Tool|#PB_Window_ScreenCentered)
    
    CanvasGadget(#Gadget, 10, 10, 180, 180)

    If vDraw::vStartDraw(#Gadget, vDraw::#vDraw_FLAG_Canvas)
      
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
      
      ;vDraw::DisableDotPattern(#True)
      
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
; CursorPosition = 171
; FirstLine = 114
; Folding = --------
; Optimizer
; CPU = 5
; CompileSourceDirectory