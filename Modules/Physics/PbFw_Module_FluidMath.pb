; ===========================================================================
;  FILE: PbFw_Module_FluidMath.pb
;  NAME: Module FluidMath FluidMath::
;  DESC: Pure mathematical equations for general fluid dynamics
;  LANG: English code and comments
; ===========================================================================

DeclareModule FluidMath
  EnableExplicit
  
  Enumeration eFluidFlowRegime
    #FLUID_REGIME_Laminar
    #FLUID_REGIME_Transition
    #FLUID_REGIME_Turbulent
  EndEnumeration
   ; Flow direction configuration for three-way junctions
  Enumeration eFluidJunctionMode
    #FLUID_JUNCTION_Dividing    ; Main stream splits up into two sub-streams (Abzweig / T-Stueck Trennung)
    #FLUID_JUNCTION_Combining   ; Two sub-streams merge into one main stream (Mischung / T-Stueck Vereinigung)
  EndEnumeration

  ; Calculates the dimensionless Reynolds Number (Re = v * d / nu)
  Declare.d GetReynoldsNumber(Velocity.d, PipeDiameter_m.d, KinematicViscosity.d)
  
  ; Calculates the Darcy-Weisbach pipe friction factor (Lambda) using Haaland approximation
  Declare.d GetFrictionFactor(ReynoldsNumber.d, PipeDiameter_m.d, Roughness_mm.d)
  
  ; Calculates the pressure loss in bar based on Darcy-Weisbach friction loss
  Declare.d GetPipePressureDrop(Length_m.d, PipeDiameter_m.d, Velocity.d, Density.d, FrictionFactor.d)
  
  Declare.d GetVolumeFlowRate(CrossSectionArea.d, Velocity.d)
  Declare.d GetMassFlowRate(VolumeFlow_m3h.d, Density.d)
  Declare.d VolumeFlowToVelocity(VolumeFlow_m3h.d, PipeDiameter_m.d)
   
  ; Calculates local pressure drop for valves, bends, and fittings using Zeta factors
  Declare.d GetLocalPressureDrop(Zeta.d, Velocity.d, Density.d)
  
  ; Calculates the hydraulic diameter for non-circular ducts/channels
  Declare.d GetHydraulicDiameter(CrossSectionArea_m2.d, WettedPerimeter_m.d)
  
  ; Returns the structural flow regime as an easily readable enumeration/integer
  Declare.i GetFlowRegime(ReynoldsNumber.d)
  
  ; Calculates dynamic Zeta for a sudden cross-section contraction (Verjuengung)
  Declare.d GetZetaContraction(DiameterLarge_m.d, DiameterSmall_m.d)
  
  ; Calculates dynamic Zeta for a sudden cross-section expansion (Erweiterung / Borda-Carnot)
  Declare.d GetZetaExpansion(DiameterLarge_m.d, DiameterSmall_m.d)
  
  ; Calculates dynamic Zeta for a conical, gradual pipe contraction (Konische Reduzierung)
  Declare.d GetZetaConicalContraction(DiameterLarge_m.d, DiameterSmall_m.d, ConeAngle_Deg.d = 30.0)
  
  ; Calculates dynamic Zeta for an asymmetrical, gradual duct contraction (Asymmetrische Reduzierung)
  Declare.d GetZetaAsymmetricContraction(AreaLarge_m2.d, AreaSmall_m2.d, SlopeAngle_Deg.d = 30.0)
  
  ; Calculates dynamic Zeta for an asymmetrical, gradual duct expansion (Asymmetrische Erweiterung / Diffusor)
  Declare.d GetZetaAsymmetricExpansion(AreaLarge_m2.d, AreaSmall_m2.d, DiffusorAngle_Deg.d = 15.0)
  
  ; Computes the dynamic Zeta factor for the straight-through run of a T-piece
  Declare.d GetZetaTeeStraight(FlowRateTotal.d, FlowRateBranch.d, AreaTotal.d, AreaBranch.d, Mode.i = #FLUID_JUNCTION_Dividing)
  
  ; Computes the dynamic Zeta factor for the 90-degree angular branch of a T-piece
  Declare.d GetZetaTeeBranch(FlowRateTotal.d, FlowRateBranch.d, AreaTotal.d, AreaBranch.d, Mode.i = #FLUID_JUNCTION_Dividing)

EndDeclareModule

Module FluidMath
  EnableExplicit
    
  Procedure.d GetReynoldsNumber(Velocity.d, PipeDiameter_m.d, KinematicViscosity.d)
    If KinematicViscosity <= 0.0 Or PipeDiameter_m <= 0.0 : ProcedureReturn 0.0 : EndIf
    ; Convert kinematic viscosity from mm²/s to m²/s (divide by 1,000,000)
    Protected Viscosity_m2s.d = KinematicViscosity / 1000000.0
    ProcedureReturn (Abs(Velocity) * PipeDiameter_m) / Viscosity_m2s
  EndProcedure

  Procedure.d GetFrictionFactor(ReynoldsNumber.d, PipeDiameter_m.d, Roughness_mm.d)
    Protected Lambda.d = 0.0
    
    If ReynoldsNumber <= 50.0
      ProcedureReturn 0.0
    ElseIf ReynoldsNumber <= 2300.0
      ; Laminar flow regime (Hagen-Poiseuille)
      Lambda = 64.0 / ReynoldsNumber
    Else
      ; Turbulent flow regime (Haaland approximation of Colebrook-White)
      Protected RelativeRoughness.d = (Roughness_mm / 1000.0) / PipeDiameter_m
      Protected TempLog.d = Log10(Pow(RelativeRoughness / 3.7, 1.11) + 6.9 / ReynoldsNumber)
      If TempLog < 0.0 
        Lambda = 1.0 / Pow(-1.8 * TempLog, 2.0) 
      Else 
        Lambda = 0.025 ; Standard fallback for edge numerical bounds
      EndIf
    EndIf
    
    ProcedureReturn Lambda
  EndProcedure

  Procedure.d GetPipePressureDrop(Length_m.d, PipeDiameter_m.d, Velocity.d, Density.d, FrictionFactor.d)
    ; Calculate dynamic pressure (p_dyn = 0.5 * rho * v²)
    Protected DynamicPressure_Pa.d = 0.5 * Density * Pow(Velocity, 2.0)
    ; Darcy-Weisbach equation for pressure loss in Pascal (Pa)
    Protected PressureDrop_Pa.d = FrictionFactor * (Length_m / PipeDiameter_m) * DynamicPressure_Pa
    ProcedureReturn PressureDrop_Pa / 100000.0 ; Convert Pascal to bar
  EndProcedure
  
  ; ======================================================================
  ; Add these to your Module FluidMath
  ; ======================================================================
  Procedure.d GetVolumeFlowRate(CrossSectionArea.d, Velocity.d)
    ProcedureReturn CrossSectionArea * Velocity
  EndProcedure
  
  Procedure.d GetMassFlowRate(VolumeFlow_m3h.d, Density.d)
    Protected VolumeFlow_m3s.d = VolumeFlow_m3h / 3600.0
    ProcedureReturn VolumeFlow_m3s * Density
  EndProcedure
  
  Procedure.d VolumeFlowToVelocity(VolumeFlow_m3h.d, PipeDiameter_m.d)
    Protected Area.d
    If PipeDiameter_m <= 0.0 : ProcedureReturn 0.0 : EndIf
    Area = #PI * (PipeDiameter_m * PipeDiameter_m) / 4.0
    ProcedureReturn (VolumeFlow_m3h / 3600.0) / Area
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetLocalPressureDrop
  ; DESC: Calculates the localized pressure drop across fittings, valves, 
  ;       or bends using the dimensionless resistance coefficient (Zeta).
  ; VAR(Zeta.d): Loss coefficient [-] (e.g., ~0.5 for 90° bend, ~2.0 for valve)
  ; VAR(Velocity.d): Flow velocity [m/s]
  ; VAR(Density.d): Fluid density [kg/m³]
  ; RET.d: Local pressure loss [bar]
  ; ======================================================================
  Procedure.d GetLocalPressureDrop(Zeta.d, Velocity.d, Density.d)
    If Zeta <= 0.0 Or Velocity = 0.0 Or Density <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    ; Calculate dynamic pressure: p_dyn = 0.5 * rho * v² (in Pascal)
    Protected DynamicPressure_Pa.d = 0.5 * Density * Pow(Velocity, 2.0)
    
    ; Local loss: DeltaP = Zeta * p_dyn
    Protected PressureDrop_Pa.d = Zeta * DynamicPressure_Pa
    
    ProcedureReturn PressureDrop_Pa / 100000.0 ; Convert Pascal to bar
  EndProcedure

  ; ======================================================================
  ; NAME: GetHydraulicDiameter
  ; DESC: Computes the hydraulic diameter for non-circular geometries 
  ;       (ovals, rectangular ducts, or concentric annular rings).
  ; VAR(CrossSectionArea_m2.d): Total inner flow cross-section [m²]
  ; VAR(WettedPerimeter_m.d): Inner perimeter touching the fluid [m]
  ; RET.d: Equivalent hydraulic diameter [m]
  ; ======================================================================
  Procedure.d GetHydraulicDiameter(CrossSectionArea_m2.d, WettedPerimeter_m.d)
    If WettedPerimeter_m <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    ; Standard hydraulic diameter definition: d_h = 4 * A / P
    ProcedureReturn (4.0 * CrossSectionArea_m2) / WettedPerimeter_m
  EndProcedure

  ; ======================================================================
  ; NAME: GetFlowRegime
  ; DESC: Classifies the physical state of the flow based on fluid dynamics.
  ; VAR(ReynoldsNumber.d): Dimensionless Reynolds number [-]
  ; RET.i: Flow regime constant (#FLUID_REGIME_Laminar, etc.)
  ; ======================================================================
  Procedure.i GetFlowRegime(ReynoldsNumber.d)
    If ReynoldsNumber <= 2300.0
      ProcedureReturn #FLUID_REGIME_Laminar
    ElseIf ReynoldsNumber > 2300.0 And ReynoldsNumber < 4000.0
      ProcedureReturn #FLUID_REGIME_Transition
    Else
      ProcedureReturn #FLUID_REGIME_Turbulent
    EndIf
  EndProcedure
  
    ; ======================================================================
  ; NAME: GetZetaContraction
  ; DESC: Calculates the dynamic Zeta value for a sudden pipe contraction.
  ;       Formula based on the area ratio (A_small / A_large).
  ; VAR(DiameterLarge_m.d): Internal diameter of the larger pipe [m]
  ; VAR(DiameterSmall_m.d): Internal diameter of the smaller pipe [m]
  ; RET.d: Dynamic Zeta coefficient [-] referenced to the smaller pipe velocity
  ; ======================================================================
  Procedure.d GetZetaContraction(DiameterLarge_m.d, DiameterSmall_m.d)
    If DiameterLarge_m <= 0.0 Or DiameterSmall_m <= 0.0 Or DiameterSmall_m >= DiameterLarge_m
      ProcedureReturn 0.0
    EndIf
    
    ; Calculate area ratio (d_small² / d_large²)
    Protected AreaRatio.d = Pow(DiameterSmall_m / DiameterLarge_m, 2.0)
    
    ; Empirical hydrodynamic contraction scaling formula
    ProcedureReturn 0.5 * Pow(1.0 - AreaRatio, 0.75)
  EndProcedure

  ; ======================================================================
  ; NAME: GetZetaExpansion
  ; DESC: Calculates the dynamic Zeta value for a sudden pipe expansion 
  ;       using the analytical Borda-Carnot equation.
  ; VAR(DiameterLarge_m.d): Internal diameter of the larger pipe [m]
  ; VAR(DiameterSmall_m.d): Internal diameter of the smaller pipe [m]
  ; RET.d: Dynamic Zeta coefficient [-] referenced to the smaller pipe velocity
  ; ======================================================================
  Procedure.d GetZetaExpansion(DiameterLarge_m.d, DiameterSmall_m.d)
    If DiameterLarge_m <= 0.0 Or DiameterSmall_m <= 0.0 Or DiameterSmall_m >= DiameterLarge_m
      ProcedureReturn 0.0
    EndIf
    
    ; Calculate area ratio (d_small² / d_large²)
    Protected AreaRatio.d = Pow(DiameterSmall_m / DiameterLarge_m, 2.0)
    
    ; Borda-Carnot head loss equation scaled to smaller pipe velocity
    ProcedureReturn Pow(1.0 - AreaRatio, 2.0)
  EndProcedure
  
    ; ======================================================================
  ; NAME: GetZetaConicalContraction
  ; DESC: Calculates the dynamic Zeta value for a gradual, conical pipe 
  ;       contraction based on diameter ratio and the cone angle.
  ; VAR(DiameterLarge_m.d): Internal diameter of the larger pipe [m]
  ; VAR(DiameterSmall_m.d): Internal diameter of the smaller pipe [m]
  ; VAR(ConeAngle_Deg.d): Total included cone angle in degrees (Default: 30.0°)
  ; RET.d: Dynamic Zeta coefficient [-] referenced to the smaller pipe velocity
  ; ======================================================================
  Procedure.d GetZetaConicalContraction(DiameterLarge_m.d, DiameterSmall_m.d, ConeAngle_Deg.d = 30.0)
    If DiameterLarge_m <= 0.0 Or DiameterSmall_m <= 0.0 Or DiameterSmall_m >= DiameterLarge_m
      ProcedureReturn 0.0
    EndIf
    
    ; Clamp cone angle to standard engineering boundaries (0 to 180 degrees)
    If ConeAngle_Deg < 0.0   : ConeAngle_Deg = 0.0   : EndIf
    If ConeAngle_Deg > 180.0 : ConeAngle_Deg = 180.0 : EndIf
    
    ; 1. Calculate the standard sudden contraction baseline Zeta
    Protected AreaRatio.d = Pow(DiameterSmall_m / DiameterLarge_m, 2.0)
    Protected ZetaSudden.d = 0.5 * Pow(1.0 - AreaRatio, 0.75)
    
    ; 2. Apply the conical correction factor (R foreign engineering standards)
    ; For angles up to 45°, the friction loss drops exponentially.
    Protected CorrectionFactor.d = 1.0
    
    If ConeAngle_Deg <= 45.0
      ; Smooth transition zone: severe drop in turbulence
      CorrectionFactor = Sin(ConeAngle_Deg * (#PI / 180.0))
    ElseIf ConeAngle_Deg <= 90.0
      ; Moderate transition zone
      CorrectionFactor = 0.707 + 0.293 * Sin((ConeAngle_Deg - 45.0) * (#PI / 45.0))
    Else
      ; Blunts toward a sudden contraction layout
      CorrectionFactor = 1.0
    EndIf
    
    ProcedureReturn ZetaSudden * CorrectionFactor
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetZetaAsymmetricContraction
  ; DESC: Calculates the dynamic Zeta value for an asymmetrical rectangular 
  ;       duct transition based on cross-section areas and slope angle.
  ; VAR(AreaLarge_m2.d): Cross-section area of the larger duct [m²]
  ; VAR(AreaSmall_m2.d): Cross-section area of the smaller duct [m²]
  ; VAR(SlopeAngle_Deg.d): Angle of the sloped transformation wall (Default: 30.0°)
  ; RET.d: Dynamic Zeta coefficient [-] referenced to the smaller duct velocity
  ; ======================================================================
  Procedure.d GetZetaAsymmetricContraction(AreaLarge_m2.d, AreaSmall_m2.d, SlopeAngle_Deg.d = 30.0)
    If AreaLarge_m2 <= 0.0 Or AreaSmall_m2 <= 0.0 Or AreaSmall_m2 >= AreaLarge_m2
      ProcedureReturn 0.0
    EndIf
    
    ; Clamp the single-sided slope angle to engineering limits (0 to 90 degrees)
    If SlopeAngle_Deg < 0.0  : SlopeAngle_Deg = 0.0  : EndIf
    If SlopeAngle_Deg > 90.0 : SlopeAngle_Deg = 90.0 : EndIf
    
    ; 1. Calculate area ratio (A_small / A_large)
    Protected AreaRatio.d = AreaSmall_m2 / AreaLarge_m2
    
    ; 2. Sudden asymmetrical contraction baseline approximation
    Protected ZetaSudden.d = 0.5 * Pow(1.0 - AreaRatio, 0.75)
    
    ; 3. Asymmetric correction factor
    ; An asymmetrical transition causes a non-uniform velocity profile.
    ; At 30° it performs well, but steep angles near 60° generate extra core friction.
    Protected RadAngle.d = SlopeAngle_Deg * (#PI / 180.0)
    Protected CorrectionFactor.d = Sin(RadAngle)
    
    ; Apply asymmetry penalty (+15% flow separation drag compared to symmetric cone)
    If SlopeAngle_Deg < 90.0
      CorrectionFactor = CorrectionFactor * 1.15
      If CorrectionFactor > 1.0 : CorrectionFactor = 1.0 : EndIf
    EndIf
    
    ProcedureReturn ZetaSudden * CorrectionFactor
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetZetaAsymmetricExpansion
  ; DESC: Calculates the dynamic Zeta value for an asymmetrical rectangular 
  ;       duct expansion (diffusor) based on cross-section areas and slope angle.
  ; VAR(AreaLarge_m2.d): Cross-section area of the larger downstream duct [m²]
  ; VAR(AreaSmall_m2.d): Cross-section area of the smaller upstream duct [m²]
  ; VAR(DiffusorAngle_Deg.d): Angle of the sloped expansion wall (Default: 15.0°)
  ; RET.d: Dynamic Zeta coefficient [-] referenced to the smaller duct velocity
  ; ======================================================================
  Procedure.d GetZetaAsymmetricExpansion(AreaLarge_m2.d, AreaSmall_m2.d, DiffusorAngle_Deg.d = 15.0)
    If AreaLarge_m2 <= 0.0 Or AreaSmall_m2 <= 0.0 Or AreaSmall_m2 >= AreaLarge_m2
      ProcedureReturn 0.0
    EndIf
    
    ; Clamp the single-sided diffusor angle to typical limits (0 to 90 degrees)
    If DiffusorAngle_Deg < 0.0  : DiffusorAngle_Deg = 0.0  : EndIf
    If DiffusorAngle_Deg > 90.0 : DiffusorAngle_Deg = 90.0 : EndIf
    
    ; 1. Calculate area ratio (A_small / A_large)
    Protected AreaRatio.d = AreaSmall_m2 / AreaLarge_m2
    
    ; 2. Analytical Borda-Carnot baseline for sudden expansion
    Protected ZetaSudden.d = Pow(1.0 - AreaRatio, 2.0)
    
    ; 3. Gradual expansion correction factor (Gibson / Idelchik approximation)
    ; Diffusors perform best at very slim angles (around 7° to 10°).
    ; Asymmetric diffusors suffer from early flow separation at the straight/sloped transition.
    Protected CorrectionFactor.d = 1.0
    
    If DiffusorAngle_Deg <= 20.0
      ; Optimum performance zone: severe reduction of Carnot shock losses
      ; We add an asymmetry friction penalty (+25% compared to symmetric configurations)
      CorrectionFactor = 3.2 * Pow(Tan(DiffusorAngle_Deg * (#PI / 180.0)), 1.25) * 1.25
      If CorrectionFactor > 1.0 : CorrectionFactor = 1.0 : EndIf
    ElseIf DiffusorAngle_Deg <= 60.0
      ; Flow separation zone: severe swirling, stall conditions dominate
      CorrectionFactor = 1.0 + 0.15 * Sin((DiffusorAngle_Deg - 20.0) * (#PI / 40.0))
    Else
      ; Blunt transition: acts effectively like a sudden cross-section break
      CorrectionFactor = 1.0
    EndIf
    
    ProcedureReturn ZetaSudden * CorrectionFactor
  EndProcedure
  
  ; ======================================================================
  ; NAME: GetZetaTeeStraight
  ; DESC: Computes the dynamic Zeta factor for the straight passage of a T-piece.
  ; VAR(FlowRateTotal.d): Total combined volumetric flow rate [m³/h]
  ; VAR(FlowRateBranch.d): Volumetric flow rate separating/joining via the branch [m³/h]
  ; VAR(AreaTotal.d): Inner cross-section area of the main entry/exit pipe [m²]
  ; VAR(AreaBranch.d): Inner cross-section area of the 90° branching pipe [m²]
  ; VAR(Mode.i): #FLUID_JUNCTION_Dividing or #FLUID_JUNCTION_Combining
  ; RET.d: Dynamic friction loss Zeta coefficient [-] (Referenced to total velocity)
  ; ======================================================================
  Procedure.d GetZetaTeeStraight(FlowRateTotal.d, FlowRateBranch.d, AreaTotal.d, AreaBranch.d, Mode.i = #FLUID_JUNCTION_Dividing)
    If FlowRateTotal <= 0.0 Or AreaTotal <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    ; Flow ratio indicator (V_branch / V_total)
    Protected q.d = FlowRateBranch / FlowRateTotal 
    
    If q < 0.0 : q = 0.0 : EndIf
    If q > 1.0 : q = 1.0 : EndIf
    
    Protected Zeta.d = 0.0
    
    Select Mode
      Case #FLUID_JUNCTION_Dividing
        ; Standard empirical formula for straight-through stream pressure drop during a split
        Zeta = 0.4 * q + Pow(q, 2.0)
        
      Case #FLUID_JUNCTION_Combining
        ; Analytical friction loss during confluence mixing (momentum exchange)
        Zeta = 1.0 - Pow(1.0 - q, 2.0) - 0.4 * q
        
      Default
        Zeta = 0.20 ; Engineering safe-sided fallback constant
    EndSelect
    
    ProcedureReturn Zeta
  EndProcedure

  ; ======================================================================
  ; NAME: GetZetaTeeBranch
  ; DESC: Computes the dynamic Zeta factor for the 90° bent branch of a T-piece.
  ; VAR(FlowRateTotal.d): Total combined volumetric flow rate [m³/h]
  ; VAR(FlowRateBranch.d): Volumetric flow rate separating/joining via the branch [m³/h]
  ; VAR(AreaTotal.d): Inner cross-section area of the main entry/exit pipe [m²]
  ; VAR(AreaBranch.d): Inner cross-section area of the 90° branching pipe [m²]
  ; VAR(Mode.i): #FLUID_JUNCTION_Dividing or #FLUID_JUNCTION_Combining
  ; RET.d: Dynamic friction loss Zeta coefficient [-] (Referenced to total velocity)
  ; ======================================================================
  Procedure.d GetZetaTeeBranch(FlowRateTotal.d, FlowRateBranch.d, AreaTotal.d, AreaBranch.d, Mode.i = #FLUID_JUNCTION_Dividing)
    If FlowRateTotal <= 0.0 Or AreaTotal <= 0.0 Or AreaBranch <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    Protected q.d = FlowRateBranch / FlowRateTotal
    Protected AreaRatio.d = AreaBranch / AreaTotal
    
    If q < 0.0 : q = 0.0 : EndIf
    If q > 1.0 : q = 1.0 : EndIf
    
    Protected Zeta.d = 0.0
    
    Select Mode
      Case #FLUID_JUNCTION_Dividing
        ; Sharp 90-degree flow separation generates separation bubbles and recirculation vortices
        Zeta = 1.0 - Pow(1.0 - q, 2.0) + 1.2 * Pow(q / AreaRatio, 2.0)
        
      Case #FLUID_JUNCTION_Combining
        ; Squeeze and collision turbulence when two streams force themselves together
        Zeta = -1.0 + 2.0 * q + Pow(q / AreaRatio, 2.0) * (1.0 - 2.0 * AreaRatio)
        
      Default
        Zeta = 1.20 ; Engineering safe-sided fallback constant
    EndSelect
    
    ProcedureReturn Zeta
  EndProcedure

EndModule

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 105
; FirstLine = 75
; Folding = ----
; DPIAware
; CPU = 5