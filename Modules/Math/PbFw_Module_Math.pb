; ===========================================================================
;  FILE : Module_Math.pb
;  NAME : Module Math
;  DESC : Mathematic Functions Library
;  DESC : 
; ===========================================================================
;
; AUTHOR   : Stefan Maag
; DATE     : 2022/10/30
; VERSION  : 0.1 Brainstorming version
; COMPILER : PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog: 
;
;}
;{ TODO:
;}
; ===========================================================================

;- ----------------------------------------------------------------------
;- Include Files
;- ----------------------------------------------------------------------

XIncludeFile "PbFw_Module_PbFw.pb"         ; PbFw::     FrameWork control Module

; XIncludeFile ""

DeclareModule Math
  EnableExplicit
  
  ; in x64: hand made Modulo is ~13% in fastern than PB's (Number % div) tested on Ryzen 5800
  ; in x32: for Quads PureBasic Modulo is faster
;   CompilerIf #PB_Compiler_64Bit
;     Macro _mac_Modulo(Number, div)
;       (Number-(Number/div)*div)
;     EndMacro
;   CompilerElse
;     Macro _mac_Modulo(Number, div)
;       Number % div
;     EndMacro
;   CompilerEndIf
    
  Declare.d BinomialCoefficient(N.i, K.i)
  Declare.i GreatestCommonDivisor(A.i, B.i)
  
  Declare Conrec(Array z.d(2), Array x.d(1), Array y.d(1), nc, Array contour.d(1), ilb, iub, jlb, jub, Array color.l(1))

EndDeclareModule


Module Math
  
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)  ; Lists the Module in the ModuleList (for statistics)
    
  ;- ----------------------------------------------------------------------
  ;- Module Public Functions
  ;- ----------------------------------------------------------------------  
     
  Procedure.d Remap(val.d, inMin.d, inMax.d, outMin.d, outMax.d) ; Scale Range(inMin..inMay) -> (outMin..outMax)
  ; ============================================================================
  ; NAME: Remap
  ; DESC: Scales a value what is in the 
  ; DESC: Range {inMin..inMax} ro a new Range {outMin..outMax}
  ; DESC: 
  ; DESC:                       (outMax - outMinOut)
  ; DESC: ret = (val - inMin) ------------------------  + outMin
  ; DESC:                         (inMax - inMin) 
  ; DESC: 
  ; VAR(val) : Pointer to Return-Vector VECf::TVector
  ; VAR(inMin) : Input Range Minimum
  ; VAR(inMax) : Input Range Maximum
  ; VAR(outMin): Output Range Minimum
  ; VAR(outMax): Output Range Maximum
  ; RET : the Value val scaled to the Output Range
  ; ============================================================================
    ProcedureReturn (outMax - outMin)/(inMax - inMin) * (val - inMin) + outMin
  EndProcedure
  
  
  ; Invertiert einen Wertebereich (Messrichtungsumkehr), vertauscht sozusagen Ober- und Untergrenze.
  ; Bei symetrischen Wertebereichen: MIN = -MAX ist das einfach eine Vorzeichenumkehr.
  ; Ein Wert, der im Wertebereich mit T={0..1} von [20..100] läuft wird dann zu [100..20]  
  ;
  ;   MIN=-100 MAX=100 VALUE=20 : ret= -20
  ;   MIN=  20 MAX=100 VALUE=20 : ret= 100
  ;                    VALUE=50 : ret=  70 
  
  Macro mac_InvertRange(val, Min, Max)
    ; ret = Max - Val + Min
    Max - Val + Min
  EndMacro
    
  Procedure.d BinomialCoefficient(N.i, K.i)
  ; ======================================================================
  ; NAME: BinomialCoefficient
  ; DESC: Calculate Binominal Coefficient N over K
  ; DESC:  
  ; DESC:                               N! 
  ; DESC:   BinomialCoefficient = -----------------
  ; DESC:                          ((N - K)! * K!) 
  ; DESC:
  ; DESC: for the calculation, the ROW representation of the algorithm
  ; DESC: is used. An explicite calculation of N! (N-K)! and K!
  ; DESC: ist not necessary. It is a calculation in a Loop
  ; DESC: This code is the port of the Rosetta Code ADA expample from
  ; DESC: https://rosettacode.org/wiki/Evaluate_binomial_coefficients#Ada
  ; VAR(N): N
  ; VAR(K): K
  ; RET.d : Binomial Coefficient 
  ; ======================================================================
     
    Protected.i I, M
    Protected.d ret = 1.0
   
    If N>K
      If K>=1     
        If K > N/2    ; Use symmetry
          M=N-K
        Else
          M=K
        EndIf     
        For I = 1 To M
          ret = ret * ((N-M+I)/I)  
        Next I     
      EndIf
    EndIf      
    ProcedureReturn ret
  EndProcedure
  
  Procedure.i GreatestCommonDivisor(A.i, B.i)   ; GCD(A, B)
  ; ======================================================================
  ; NAME: GreatestCommonDivisor
  ; DESC: Calculates the greatest common divisor of A and B
  ; DESC: Iterative Euclid Algorithm
  ; VAR(A.i): First Value As Integer
  ; VAR(B.i): Second Value As Integer
  ; RET.i: Greatest common Divisor of A and B
  ; ======================================================================
    Protected.i C
    While B
      C = A
      A = B
      B = C % B
    Wend
    ProcedureReturn A
  EndProcedure

  Procedure BresenhamLine(x1 ,y1 ,x2 ,y2, Color.l=0)
   ;  Bersenham Algorithmus to draw a Line of Pixeles
    Protected xSteep, error
    Protected x, y, dx, dy, xstep, ystep
    
    If Abs(y2 - y1) > Abs(x2 - x1);
      xSteep = #True 
      Swap x1, y1
      Swap x2, y2
    EndIf    
    
    If x1 > x2 
       Swap x1, x2
       Swap y1, y2
    EndIf 
    
    dx = x2 - x1
    dy = Abs(y2 - y1)
    error = dx / 2
    
    y = y1 
    If y1 < y2  
      ystep = 1
    Else
      ystep = -1 
    EndIf 
    
    For x = x1 To x2
      If xSteep 
        Plot(y,x, Color)
      Else 
        Plot(x,y, Color)
      EndIf
      
      error - dy      
      If error < 0 
        y + ystep
        error + dx
      EndIf
    Next        
  EndProcedure
  
CompilerIf #PB_Compiler_IsMainFile    
  ;- ----------------------------------------------------------------------
  ;- TEST-CODE
  ;- ----------------------------------------------------------------------

  EnableExplicit
  UseModule Math
  
  ; ----------------------------------------------------------------------
  ;  Define Variables
  ; ----------------------------------------------------------------------
  
     
  

CompilerEndIf
; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 192
; FirstLine = 135
; Folding = --
; Markers = 193
; Optimizer
; CPU = 5