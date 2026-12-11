; ===========================================================================
;  FILE: PbFw_Module_FluidNet.pb
;  NAME: Module FluidNet [FluidNet::]
;  DESC: Hydraulic network solver for piping loops and duct systems
;  DESC: Enhanced version supporting dynamic three-way junctions (Tees)
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/11/07
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  0.2 Enhanced Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

XIncludeFile "PbFw_Module_FluidMath.pb"  ; FluidMath:: Shared Hydraulic Engine

; ===========================================================================
;  FILE: PbFw_Module_FluidNet.pb
;  NAME: Module FluidNet [FluidNet::]
;  DESC: Hydraulic network solver for piping loops and duct systems
;  DESC: Enhanced version supporting dynamic Three-Way Tees and Heat Exchangers
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/11/07
; COAUTHOR :  AI Assistant (Gemini)
; VERSION  :  0.3 Enhanced Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

XIncludeFile "PbFw_Module_FluidMath.pb"  ; FluidMath:: Shared Hydraulic Engine

DeclareModule FluidNet
  EnableExplicit
  
  ; Classification types for network elements (Updated for Heat Exchangers)
  Enumeration ElementType
    #NET_ELEMENT_Pipe       
    #NET_ELEMENT_Fitting    
    #NET_ELEMENT_Transition 
    #NET_ELEMENT_TeeStraight 
    #NET_ELEMENT_TeeBranch   
    #NET_ELEMENT_HeatExSide  ; Single fluid side of a Plate Heat Exchanger (PWT)
  EndEnumeration

  Enumeration NetworkFluidType
    #NET_FLUID_Water
    #NET_FLUID_Oil
    #NET_FLUID_Air
  EndEnumeration

  ; Core structure holding data for a single network segment (Updated)
  Structure NetworkElement
    ID.i                
    Name.s              
    Type.i              
    FluidType.i         
    Density.d           
    Viscosity.d         
    
    ; Hydraulic Boundaries
    FlowRate_m3h.d      ; Volumetric flow rate passing this specific element [m³/h]
    Diameter_m.d        ; Flow inner diameter [m] (or internal channel equivalent)
    
    ; Tee Junction Fields
    FlowRateBranch_m3h.d 
    AreaTotal_m2.d       
    AreaBranch_m2.d      
    JunctionMode.i       
    
    ; --- Heat Exchanger Specific Fields ---
    HexPressureFactor.d  ; Manufacturer curve factor where: dP_Pa = Factor * V_dot²
    
    ; Geometry specific properties
    Length_m.d          
    Roughness_mm.d      
    Zeta.d              
    
    ; Output Calculated Results
    Velocity.d          
    Reynolds.d          
    PressureDrop_Pa.d   
  EndStructure

  ; Public Functions - Network Management
  Declare.i CreateNetwork()
  Declare.i ClearNetwork()
  Declare.i AddPipe(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRate_m3h.d, Diameter_m.d, Length_m.d, Roughness_mm.d = 0.05)
  Declare.i AddFitting(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRate_m3h.d, Diameter_m.d, Zeta.d)
  Declare.i AddTeeStraight(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRateTotal_m3h.d, FlowRateBranch_m3h.d, Diameter_m.d, AreaTotal_m2.d, AreaBranch_m2.d, JunctionMode.i = FluidMath::#FLUID_JUNCTION_Dividing)
  Declare.i AddTeeBranch(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRateTotal_m3h.d, FlowRateBranch_m3h.d, Diameter_m.d, AreaTotal_m2.d, AreaBranch_m2.d, JunctionMode.i = FluidMath::#FLUID_JUNCTION_Dividing)
  
  ; --- New Heat Exchanger Fluid Side Inserter ---
  Declare.i AddHeatExchangerSide(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRate_m3h.d, ConnectionDiameter_m.d, HexPressureFactor.d)
  
  ; Network Calculation Execution
  Declare.d SolveNetworkPressureDrop()
  
  Global NewList Network.NetworkElement()
EndDeclareModule

Module FluidNet
  EnableExplicit
  
  Global.i ElementCounter = 0
  
  Procedure.i CreateNetwork()
    ClearList(Network())
    ElementCounter = 0
    ProcedureReturn #True
  EndProcedure

  Procedure.i ClearNetwork()
    Protected Count.i = ListSize(Network())
    ClearList(Network())
    ElementCounter = 0
    ProcedureReturn Count
  EndProcedure

  Procedure.i AddPipe(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRate_m3h.d, Diameter_m.d, Length_m.d, Roughness_mm.d = 0.05)
    ElementCounter + 1
    AddElement(Network())
    Network()\ID              = ElementCounter
    Network()\Name            = Name
    Network()\Type            = #NET_ELEMENT_Pipe
    Network()\FluidType       = FluidType
    Network()\Density         = Density
    Network()\Viscosity       = Viscosity
    Network()\FlowRate_m3h    = FlowRate_m3h
    Network()\Diameter_m      = Diameter_m
    Network()\Length_m        = Length_m
    Network()\Roughness_mm    = Roughness_mm
    ProcedureReturn ElementCounter
  EndProcedure

  Procedure.i AddFitting(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRate_m3h.d, Diameter_m.d, Zeta.d)
    ElementCounter + 1
    AddElement(Network())
    Network()\ID              = ElementCounter
    Network()\Name            = Name
    Network()\Type            = #NET_ELEMENT_Fitting
    Network()\FluidType       = FluidType
    Network()\Density         = Density
    Network()\Viscosity       = Viscosity
    Network()\FlowRate_m3h    = FlowRate_m3h
    Network()\Diameter_m      = Diameter_m
    Network()\Zeta            = Zeta
    ProcedureReturn ElementCounter
  EndProcedure

  Procedure.i AddTeeStraight(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRateTotal_m3h.d, FlowRateBranch_m3h.d, Diameter_m.d, AreaTotal_m2.d, AreaBranch_m2.d, JunctionMode.i = FluidMath::#FLUID_JUNCTION_Dividing)
    ElementCounter + 1
    AddElement(Network())
    Network()\ID                  = ElementCounter
    Network()\Name                = Name
    Network()\Type                = #NET_ELEMENT_TeeStraight
    Network()\FluidType           = FluidType
    Network()\Density             = Density
    Network()\Viscosity           = Viscosity
    Network()\FlowRate_m3h        = FlowRateTotal_m3h
    Network()\FlowRateBranch_m3h  = FlowRateBranch_m3h
    Network()\Diameter_m          = Diameter_m
    Network()\AreaTotal_m2        = AreaTotal_m2
    Network()\AreaBranch_m2       = AreaBranch_m2
    Network()\JunctionMode        = JunctionMode
    ProcedureReturn ElementCounter
  EndProcedure

  Procedure.i AddTeeBranch(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRateTotal_m3h.d, FlowRateBranch_m3h.d, Diameter_m.d, AreaTotal_m2.d, AreaBranch_m2.d, JunctionMode.i = FluidMath::#FLUID_JUNCTION_Dividing)
    ElementCounter + 1
    AddElement(Network())
    Network()\ID                  = ElementCounter
    Network()\Name                = Name
    Network()\Type                = #NET_ELEMENT_TeeBranch
    Network()\FluidType           = FluidType
    Network()\Density             = Density
    Network()\Viscosity           = Viscosity
    Network()\FlowRate_m3h        = FlowRateTotal_m3h
    Network()\FlowRateBranch_m3h  = FlowRateBranch_m3h
    Network()\Diameter_m          = Diameter_m
    Network()\AreaTotal_m2        = AreaTotal_m2
    Network()\AreaBranch_m2       = AreaBranch_m2
    Network()\JunctionMode        = JunctionMode
    ProcedureReturn ElementCounter
  EndProcedure

  ; ======================================================================
  ; NAME: AddHeatExchangerSide
  ; DESC: Appends a specific fluid side of a heat exchanger to the loop.
  ; VAR(ConnectionDiameter_m.d): Inner diameter of the connection ports [m]
  ; VAR(HexPressureFactor.d): Dynamic curve scale multiplier factor.
  ; ======================================================================
  Procedure.i AddHeatExchangerSide(Name.s, FluidType.i, Density.d, Viscosity.d, FlowRate_m3h.d, ConnectionDiameter_m.d, HexPressureFactor.d)
    ElementCounter + 1
    AddElement(Network())
    Network()\ID                 = ElementCounter
    Network()\Name               = Name
    Network()\Type               = #NET_ELEMENT_HeatExSide
    Network()\FluidType          = FluidType
    Network()\Density            = Density
    Network()\Viscosity          = Viscosity
    Network()\FlowRate_m3h       = FlowRate_m3h
    Network()\Diameter_m         = ConnectionDiameter_m
    Network()\HexPressureFactor  = HexPressureFactor
    ProcedureReturn ElementCounter
  EndProcedure

  Procedure.d SolveNetworkPressureDrop()
    Protected TotalLoss_Pa.d = 0.0
    Protected CalculatedLoss_bar.d = 0.0
    Protected Lambda.d = 0.0
    Protected DynamicZeta.d = 0.0
    
    ForEach Network()
      Network()\Velocity = FluidMath::VolumeFlowToVelocity(Network()\FlowRate_m3h, Network()\Diameter_m)
      Network()\Reynolds = FluidMath::GetReynoldsNumber(Network()\Velocity, Network()\Diameter_m, Network()\Viscosity)
      
      Select Network()\Type
        Case #NET_ELEMENT_Pipe
          Lambda = FluidMath::GetFrictionFactor(Network()\Reynolds, Network()\Diameter_m, Network()\Roughness_mm)
          CalculatedLoss_bar = FluidMath::GetPipePressureDrop(Network()\Length_m, Network()\Diameter_m, Network()\Velocity, Network()\Density, Lambda)
          Network()\PressureDrop_Pa = CalculatedLoss_bar * 100000.0
          
        Case #NET_ELEMENT_Fitting
          CalculatedLoss_bar = FluidMath::GetLocalPressureDrop(Network()\Zeta, Network()\Velocity, Network()\Density)
          Network()\PressureDrop_Pa = CalculatedLoss_bar * 100000.0
          
        Case #NET_ELEMENT_TeeStraight
          DynamicZeta = FluidMath::GetZetaTeeStraight(Network()\FlowRate_m3h, Network()\FlowRateBranch_m3h, Network()\AreaTotal_m2, Network()\AreaBranch_m2, Network()\JunctionMode)
          CalculatedLoss_bar = FluidMath::GetLocalPressureDrop(DynamicZeta, Network()\Velocity, Network()\Density)
          Network()\PressureDrop_Pa = CalculatedLoss_bar * 100000.0
          
        Case #NET_ELEMENT_TeeBranch
          DynamicZeta = FluidMath::GetZetaTeeBranch(Network()\FlowRate_m3h, Network()\FlowRateBranch_m3h, Network()\AreaTotal_m2, Network()\AreaBranch_m2, Network()\JunctionMode)
          CalculatedLoss_bar = FluidMath::GetLocalPressureDrop(DynamicZeta, Network()\Velocity, Network()\Density)
          Network()\PressureDrop_Pa = CalculatedLoss_bar * 100000.0
          
        Case #NET_ELEMENT_HeatExSide
          ; Characteristic quadratic law: dP = Factor * V_dot²
          Network()\PressureDrop_Pa = Network()\HexPressureFactor * Pow(Network()\FlowRate_m3h, 2.0)
          
        Default
          Network()\PressureDrop_Pa = 0.0
      EndSelect
      
      TotalLoss_Pa + Network()\PressureDrop_Pa
    Next
    
    ProcedureReturn TotalLoss_Pa
  EndProcedure
EndModule

; --- Complete Module Test Application for Open-Source Release ---
CompilerIf #PB_Compiler_IsMainFile
  
  ; Setup mock-up calibrated medium boundaries for a 40 °C Water Loop
  Define Visc_Water.d = 0.658 ; Kinematic viscosity at 40°C [mm²/s]
  Define Rho_Water.d  = 992.2 ; Density at 40°C [kg/m³]
  
  ; Network flow configurations
  Define TargetFlow.d = 12.0  ; 12.0 m³/h volumetric flow rate
  Define MainPipeDN.d = 0.050 ; Main pipe (50 mm inner diameter = 0.050m)
  
  ; Manufacturer PWT curve characteristics: dP = Factor * V_dot²
  ; Example: Catalog states 25,000 Pa drop at 10.0 m³/h -> Factor = 25000 / 10² = 250.0
  Define PwtFactor_Primary.d = 250.0 
  
  Debug "======================================================================"
  Debug "===             NETWORK SOLVER WITH HEAT EXCHANGER TEST            ==="
  Debug "======================================================================"
  Debug "Initializing piping layout tracking with inline heat exchanger..."
  
  ; 1. Instantiate a clean loop buffer
  FluidNet::CreateNetwork()
  
  ; 2. Build the system piping loop segment by segment
  FluidNet::AddPipe("Primary District Heating Feed", FluidNet::#NET_FLUID_Water, Rho_Water, Visc_Water, TargetFlow, MainPipeDN, 20.0, 0.045)
  FluidNet::AddFitting("Main Flow Control Valve", FluidNet::#NET_FLUID_Water, Rho_Water, Visc_Water, TargetFlow, MainPipeDN, 1.50)
  
  ; Inline entry of the Heat Exchanger flow resistance side
  FluidNet::AddHeatExchangerSide("PWT Kelvion (Primary Hot Side)", FluidNet::#NET_FLUID_Water, Rho_Water, Visc_Water, TargetFlow, 0.040, PwtFactor_Primary)
  
  FluidNet::AddPipe("Primary Circuit Return Line", FluidNet::#NET_FLUID_Water, Rho_Water, Visc_Water, TargetFlow, MainPipeDN, 15.0, 0.045)
  FluidNet::AddFitting("Return Non-Return Valve", FluidNet::#NET_FLUID_Water, Rho_Water, Visc_Water, TargetFlow, MainPipeDN, 2.20)
  
  ; 3. Execute the simultaneous calculation loop
  Define TotalSystemLoss_Pa.d = FluidNet::SolveNetworkPressureDrop()
  
  Debug "Successfully solved " + Str(ListSize(FluidNet::Network())) + " piping network elements."
  Debug "----------------------------------------------------------------------"
  
  ; 4. Log individual component breakdowns to debug console
  ForEach FluidNet::Network()
    Debug "Element #" + Str(FluidNet::Network()\ID) + " | " + LSet(FluidNet::Network()\Name, 32) + 
          " | v: " + StrD(FluidNet::Network()\Velocity, 2) + " m/s" +
          " | dP: " + StrD(FluidNet::Network()\PressureDrop_Pa, 1) + " Pa"
  Next
  
  Debug "----------------------------------------------------------------------"
  Debug "TOTAL ACCUMULATED STATIC LOOP LOSS : " + StrD(TotalSystemLoss_Pa, 1) + " Pa"
  Debug "CONVERTED SYSTEM EXHAUST PRESSURE  : " + StrD(TotalSystemLoss_Pa / 100000.0, 4) + " bar"
  Debug "======================================================================"
  
  ; Clear runtime memory allocations
  FluidNet::ClearNetwork()
  
CompilerEndIf

; IDE Options = PureBasic 6.41 (Windows - x64)
; CursorPosition = 110
; FirstLine = 106
; Folding = --
; DPIAware
; CPU = 5