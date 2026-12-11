; ==============================================================================
;  Module:       IRHeat (Continuous IR Conveyor Oven & VSG Heating Model)
;  Filename:     PbFw_Module_IRHeat.pb
;  Dependencies: VsgDB::
; ==============================================================================

XIncludeFile "PbFw_Module_VsgDB.pb"

DeclareModule IRHeat
  EnableExplicit

  #SIGMA_SB = 5.670374419e-8 ; Stefan-Boltzmann constant in W/(m²·K⁴)

  ; --- Heraeus Reflector Coating Presets ---
  Enumeration
    #Reflector_Gold       ; Gold coating (~92% effective reflectance)
    #Reflector_QRC        ; Quartz Reflective Coating QRC (~86% reflectance)
    #Reflector_None       ; Bare quartz tube (~55% forward efficiency)
  EndEnumeration
  
  ; --- Heraeus / Excelitas Noblelight Emitter Types (add to DeclareModule IRHeat) ---
  Enumeration
    #Emitter_SWIR           ; Short-wave IR halogen (~2400 K at 100%)
    #Emitter_FastMediumWave ; Fast Medium-Wave / Schnelle Mittelwelle (~1950 K at 100%)
    #Emitter_CarbonCIR      ; Carbon IR / CIR (~1473 K at 100%)
    #Emitter_MediumWave     ; Standard Medium-Wave (~1173 K at 100%)
  EndEnumeration
  
  Enumeration
    #Wall_UntreatedSteel  ; Raw / untreated mild steel sheet (eps ~ 0.70, oxidized in service)
    #Wall_BlackSteel      ; Coated / heavily oxidized black steel (eps ~ 0.85)
    #Wall_StainlessSteel  ; Brushed stainless steel (eps ~ 0.25, high reflection)
    #Wall_AluminizedSteel ; Aluminized / bright steel (eps ~ 0.15, very high reflection)
  EndEnumeration

  Structure ConveyorOven
    OvenLengthM.d
    OvenWidthM.d
    BeltSpeedMmin.d
    AirTempC.d
    WallTempC.d             ; Average oven wall/roller temperature in °C
    WallEmissivity.d        ; Emissivity of interior tunnel walls (0.15 - 0.90)
    WallReflectionFactor.d  ; Additional indirect radiation redirected to glass (0.0 - 0.25)
    ConvectionCoeff.d       ; Heat transfer coeff. alpha in W/(m²·K) (typ. 6 - 12)
    EmittersTopCount.i
    EmittersBotCount.i
    PowerPerEmitterW.d
    EmitterTempK.d
    ReflectorEfficiency.d
    RadiationTransferEff.d  ; Geometric view factor / tunnel efficiency (typ. 0.30 - 0.50)
    DistanceM.d   
    EmitterAgingFactor.d    ; Emitter & reflector aging factor (1.0 = new, e.g., 0.85 = aged)
  EndStructure

  ; --- Laminated Glass Layer Stack linked to VsgDB:: ---
  Structure GlassStack
    Glass1_Mat.VsgDB::MaterialData
    Glass1_ThickM.d
    Interlayer_Mat.VsgDB::MaterialData
    Interlayer_ThickM.d
    Glass2_Mat.VsgDB::MaterialData
    Glass2_ThickM.d
    Temp_Glass1_K.d
    Temp_Interlayer_K.d
    Temp_Glass2_K.d
    IsOverheated.i
  EndStructure
  
  Structure SingleEmitter
    IsTop.i          ; #True = Top, #False = Bottom
    NominalPowerW.d  ; e.g., 5700.0 W
    AgingFactor.d    ; 1.0 = new, 0.85 = aged
    OperatingHours.d ; Optional: auto-calculate AgingFactor from hours
  EndStructure

  Declare InitConveyorOven(*Oven.ConveyorOven, LengthM.d, WidthM.d, BeltSpeedMmin.d, AirTempC.d, EmittersTop.i, EmittersBot.i, PowerPerEmitterW.d, EmitterTempK.d, ReflectorType.i = #Reflector_Gold)
  Declare.i InitGlassStack(*Stack.GlassStack, Glass1Code.s, Thick1M.d, FoilCode.s, ThickFoilM.d, Glass2Code.s, Thick2M.d, StartTempC.d = 20.0)
  Declare SimulateStep(*Oven.ConveyorOven, *Stack.GlassStack, TimeStepSec.d)
  Declare.d RunConveyorPass(*Oven.ConveyorOven, *Stack.GlassStack, TimeStepSec.d = 0.05)
  
  Declare SetOvenWallMaterial(*Oven.ConveyorOven, WallMaterial.i)
  Declare AddOvenZone(List Zones.ConveyorOven(), LengthM.d, WidthM.d, BeltSpeedMmin.d, AirTempC.d, EmittersTop.i, EmittersBot.i, EmitterType.i, NominalPowerW.d, PowerPercent.d, ConvectionCoeff.d = 8.0, RadiationEff.d = 0.35)
  Declare.d RunMultiZoneOven(List Zones.ConveyorOven(), *Stack.GlassStack, TimeStepSec.d = 0.05)
 
  Declare SetEmitterPowerPercent(*Oven.ConveyorOven, EmitterType.i, NominalPowerW.d, PowerPercent.d)
  
  ; --- Public Speed Optimizer Declarations (add to DeclareModule IRHeat) ---
  Declare.d FindSpeedForFoilTemp(List Zones.ConveyorOven(), *StackTemplate.GlassStack, TargetFoilTempC.d, MinSpeedMmin.d = 0.2, MaxSpeedMmin.d = 10.0)
  Declare.d FindSpeedForGlassTemp(List Zones.ConveyorOven(), *StackTemplate.GlassStack, TargetGlassTempC.d, MinSpeedMmin.d = 0.2, MaxSpeedMmin.d = 10.0)
  
  Declare.i CalibrateFromMeasurements(*Oven.ConveyorOven, *StackTemplate.GlassStack, MeasTempNoIR_C.d, MeasTempWithIR_C.d, ActivePowerPercent.d, EmitterType.i, NominalPowerW.d)


EndDeclareModule

Module IRHeat
  EnableExplicit

  Procedure.d ShortWaveFraction(EmitterTempK.d)
    ; Fraction of blackbody radiation below 2.7 µm (glass transmission window)
    Protected LambdaT.d = 2.7 * EmitterTempK
    If LambdaT <= 2000.0 : ProcedureReturn 0.02 : EndIf
    If LambdaT >= 6500.0 : ProcedureReturn 0.78 : EndIf
    ProcedureReturn 0.02 + ((LambdaT - 2000.0) / 4000.0) * 0.72
  EndProcedure

  Procedure InitConveyorOven(*Oven.ConveyorOven, LengthM.d, WidthM.d, BeltSpeedMmin.d, AirTempC.d, EmittersTop.i, EmittersBot.i, PowerPerEmitterW.d, EmitterTempK.d, ReflectorType.i = #Reflector_Gold)
    If *Oven = 0 : ProcedureReturn : EndIf
    *Oven\OvenLengthM          = LengthM
    *Oven\OvenWidthM           = WidthM
    *Oven\BeltSpeedMmin        = BeltSpeedMmin
    *Oven\AirTempC             = AirTempC
    *Oven\WallTempC            = AirTempC * 0.55 ; Realistic cooler tunnel walls/rollers
    *Oven\ConvectionCoeff      = 8.0             ; Realistic flat-plate oven convection
    *Oven\EmittersTopCount     = EmittersTop
    *Oven\EmittersBotCount     = EmittersBot
    *Oven\PowerPerEmitterW     = PowerPerEmitterW
    *Oven\EmitterTempK         = EmitterTempK
    *Oven\RadiationTransferEff = 0.35            ; View factor for sparse emitter spacing
    *Oven\DistanceM            = 0.15
    *Oven\EmitterAgingFactor = 1.0 ; 100% new emitter condition

    Select ReflectorType
      Case #Reflector_Gold : *Oven\ReflectorEfficiency = 0.92
      Case #Reflector_QRC  : *Oven\ReflectorEfficiency = 0.86
      Default              : *Oven\ReflectorEfficiency = 0.55
    EndSelect
  EndProcedure

  Procedure.i InitGlassStack(*Stack.GlassStack, Glass1Code.s, Thick1M.d, FoilCode.s, ThickFoilM.d, Glass2Code.s, Thick2M.d, StartTempC.d = 20.0)
    If *Stack = 0 : ProcedureReturn #False : EndIf
    If Not VsgDB::GetMaterial(Glass1Code, @*Stack\Glass1_Mat) : ProcedureReturn #False : EndIf
    If Not VsgDB::GetMaterial(FoilCode, @*Stack\Interlayer_Mat) : ProcedureReturn #False : EndIf
    If Not VsgDB::GetMaterial(Glass2Code, @*Stack\Glass2_Mat) : ProcedureReturn #False : EndIf

    *Stack\Glass1_ThickM     = Thick1M
    *Stack\Interlayer_ThickM = ThickFoilM
    *Stack\Glass2_ThickM     = Thick2M
    *Stack\Temp_Glass1_K     = StartTempC + 273.15
    *Stack\Temp_Interlayer_K = StartTempC + 273.15
    *Stack\Temp_Glass2_K     = StartTempC + 273.15
    *Stack\IsOverheated      = #False
    ProcedureReturn #True
  EndProcedure

  Procedure SimulateStep(*Oven.ConveyorOven, *Stack.GlassStack, TimeStepSec.d)
    
    If *Oven\WallEmissivity <= 0.0 : SetOvenWallMaterial(*Oven, #Wall_UntreatedSteel) : EndIf

    If *Oven = 0 Or *Stack = 0 Or TimeStepSec <= 0.0 : ProcedureReturn : EndIf
    Protected OvenArea.d = *Oven\OvenLengthM * *Oven\OvenWidthM
    If OvenArea <= 0.0 : ProcedureReturn : EndIf

    ; Heat capacities C = rho * cp * d [J/(m²·K)]
    Protected C_G1.d   = *Stack\Glass1_Mat\DensityKgM3     * *Stack\Glass1_Mat\SpecificHeatJkgK     * *Stack\Glass1_ThickM
    Protected C_Foil.d = *Stack\Interlayer_Mat\DensityKgM3 * *Stack\Interlayer_Mat\SpecificHeatJkgK * *Stack\Interlayer_ThickM
    Protected C_G2.d   = *Stack\Glass2_Mat\DensityKgM3     * *Stack\Glass2_Mat\SpecificHeatJkgK     * *Stack\Glass2_ThickM

    ; Incident irradiance [W/m²] including view factor and wall stray reflection
    Protected ReflBoost.d  = 1.0 + *Oven\WallReflectionFactor
    Protected DistFactor.d = 1.0 / (1.0 + 1.2 * *Oven\DistanceM)
    Protected Q_Top_In.d   = ((*Oven\EmittersTopCount * *Oven\PowerPerEmitterW) / OvenArea) * *Oven\ReflectorEfficiency * *Oven\RadiationTransferEff * DistFactor * ReflBoost
    Protected Q_Bot_In.d   = ((*Oven\EmittersBotCount * *Oven\PowerPerEmitterW) / OvenArea) * *Oven\ReflectorEfficiency * *Oven\RadiationTransferEff * DistFactor * ReflBoost

    Protected f_SW.d = ShortWaveFraction(*Oven\EmitterTempK)
    Protected f_LW.d = 1.0 - f_SW

    Protected Trans_G1.d = Exp(-*Stack\Glass1_Mat\AbsorptionCoeffSWIR * *Stack\Glass1_ThickM)
    Protected Abs_Foil.d = 1.0 - Exp(-*Stack\Interlayer_Mat\AbsorptionCoeffSWIR * *Stack\Interlayer_ThickM)
    Protected Trans_G2.d = Exp(-*Stack\Glass2_Mat\AbsorptionCoeffSWIR * *Stack\Glass2_ThickM)

    ; Absorbed fluxes from Top + Bottom emitters
    Protected Q_Abs_G1.d   = Q_Top_In * (f_LW * *Stack\Glass1_Mat\EmissivityLW + f_SW * (1.0 - Trans_G1) * 0.92) + Q_Bot_In * (f_SW * Trans_G2 * (1.0 - Abs_Foil) * (1.0 - Trans_G1) * 0.92)
    Protected Q_Abs_Foil.d = (Q_Top_In * Trans_G1 + Q_Bot_In * Trans_G2) * (f_SW * Abs_Foil * 0.92)
    Protected Q_Abs_G2.d   = Q_Bot_In * (f_LW * *Stack\Glass2_Mat\EmissivityLW + f_SW * (1.0 - Trans_G2) * 0.92) + Q_Top_In * (f_SW * Trans_G1 * (1.0 - Abs_Foil) * (1.0 - Trans_G2) * 0.92)

    ; Internal conduction
    Protected R_12.d = (*Stack\Glass1_ThickM / (2.0 * *Stack\Glass1_Mat\ThermalCondWmK)) + (*Stack\Interlayer_ThickM / (2.0 * *Stack\Interlayer_Mat\ThermalCondWmK))
    Protected R_23.d = (*Stack\Interlayer_ThickM / (2.0 * *Stack\Interlayer_Mat\ThermalCondWmK)) + (*Stack\Glass2_ThickM / (2.0 * *Stack\Glass2_Mat\ThermalCondWmK))
    Protected Q_Cond_12.d = (*Stack\Temp_Glass1_K - *Stack\Temp_Interlayer_K) / R_12
    Protected Q_Cond_23.d = (*Stack\Temp_Interlayer_K - *Stack\Temp_Glass2_K) / R_23

    ; Convective & radiative exchange with circulating air and steel tunnel walls
    Protected T_AirK.d      = *Oven\AirTempC + 273.15
    Protected T_WallK.d     = *Oven\WallTempC + 273.15
    Protected Eps_Eff_Top.d = 1.0 / ((1.0 / *Stack\Glass1_Mat\EmissivityLW) + (1.0 / *Oven\WallEmissivity) - 1.0)
    Protected Eps_Eff_Bot.d = 1.0 / ((1.0 / *Stack\Glass2_Mat\EmissivityLW) + (1.0 / *Oven\WallEmissivity) - 1.0)

    Protected Q_Loss_Top.d  = *Oven\ConvectionCoeff * (*Stack\Temp_Glass1_K - T_AirK) + Eps_Eff_Top * #SIGMA_SB * (Pow(*Stack\Temp_Glass1_K, 4) - Pow(T_WallK, 4))
    Protected Q_Loss_Bot.d  = (*Oven\ConvectionCoeff * 0.7) * (*Stack\Temp_Glass2_K - T_AirK) + Eps_Eff_Bot * #SIGMA_SB * (Pow(*Stack\Temp_Glass2_K, 4) - Pow(T_WallK, 4))

    *Stack\Temp_Glass1_K     + ((Q_Abs_G1 - Q_Cond_12 - Q_Loss_Top) / C_G1) * TimeStepSec
    *Stack\Temp_Interlayer_K + ((Q_Abs_Foil + Q_Cond_12 - Q_Cond_23) / C_Foil) * TimeStepSec
    *Stack\Temp_Glass2_K     + ((Q_Abs_G2 + Q_Cond_23 - Q_Loss_Bot) / C_G2) * TimeStepSec

    If (*Stack\Temp_Interlayer_K - 273.15) > *Stack\Interlayer_Mat\MaxTempC : *Stack\IsOverheated = #True : EndIf
  EndProcedure

  Procedure.d RunConveyorPass(*Oven.ConveyorOven, *Stack.GlassStack, TimeStepSec.d = 0.05)
    ; Runs complete pass through oven and returns residence time in seconds
    If *Oven = 0 Or *Stack = 0 Or *Oven\BeltSpeedMmin <= 0.0 : ProcedureReturn 0.0 : EndIf
    Protected ResidenceSec.d = (*Oven\OvenLengthM / *Oven\BeltSpeedMmin) * 60.0
    Protected t.d = 0.0
    While t < ResidenceSec
      SimulateStep(*Oven, *Stack, TimeStepSec)
      t + TimeStepSec
    Wend
    ProcedureReturn ResidenceSec
  EndProcedure
  
  Procedure SetOvenWallMaterial(*Oven.ConveyorOven, WallMaterial.i)
  ; ============================================================================
  ; NAME: SetOvenWallMaterial
  ; DESC: Configures interior oven wall emissivity, wall equilibrium temperature,
  ;       and stray reflection factor.
  ; ============================================================================
    If *Oven = 0 : ProcedureReturn : EndIf

    Select WallMaterial
      Case #Wall_UntreatedSteel
        *Oven\WallEmissivity       = 0.72 ; Typical raw mild steel with light service oxide
        *Oven\WallReflectionFactor = 0.07 ; Low stray reflection (~7%)
        *Oven\WallTempC            = *Oven\AirTempC * 0.75
      Case #Wall_BlackSteel
        *Oven\WallEmissivity       = 0.85
        *Oven\WallReflectionFactor = 0.03
        *Oven\WallTempC            = *Oven\AirTempC * 0.80
      Case #Wall_StainlessSteel
        *Oven\WallEmissivity       = 0.25
        *Oven\WallReflectionFactor = 0.18
        *Oven\WallTempC            = *Oven\AirTempC * 0.60
      Case #Wall_AluminizedSteel
        *Oven\WallEmissivity       = 0.15
        *Oven\WallReflectionFactor = 0.24
        *Oven\WallTempC            = *Oven\AirTempC * 0.50
      Default
        *Oven\WallEmissivity       = 0.72
        *Oven\WallReflectionFactor = 0.07
        *Oven\WallTempC            = *Oven\AirTempC * 0.75
    EndSelect
  EndProcedure

  Procedure AddOvenZone(List Zones.ConveyorOven(), LengthM.d, WidthM.d, BeltSpeedMmin.d, AirTempC.d, EmittersTop.i, EmittersBot.i, EmitterType.i, NominalPowerW.d, PowerPercent.d, ConvectionCoeff.d = 8.0, RadiationEff.d = 0.35)
  ; ============================================================================
  ; NAME: AddOvenZone
  ; DESC: Appends a calibrated heated tunnel zone to a multi-zone oven line.
  ; ============================================================================
    AddElement(Zones())
    InitConveyorOven(@Zones(), LengthM, WidthM, BeltSpeedMmin, AirTempC, EmittersTop, EmittersBot, NominalPowerW, 1173.15, #Reflector_Gold)
    SetEmitterPowerPercent(@Zones(), EmitterType, NominalPowerW, PowerPercent)
    Zones()\ConvectionCoeff      = ConvectionCoeff
    Zones()\RadiationTransferEff = RadiationEff
  EndProcedure  
  
  Procedure.d RunMultiZoneOven(List Zones.ConveyorOven(), *Stack.GlassStack, TimeStepSec.d = 0.05)
  ; ============================================================================
  ; NAME: RunMultiZoneOven
  ; DESC: Simulates continuous glass transport through all configured oven zones.
  ; RET.d: Total residence time across all zones in seconds
  ; ============================================================================
    If *Stack = 0 Or ListSize(Zones()) = 0 : ProcedureReturn 0.0 : EndIf

    Protected TotalTimeSec.d = 0.0
    ForEach Zones()
      TotalTimeSec + RunConveyorPass(@Zones(), *Stack, TimeStepSec)
    Next

    ProcedureReturn TotalTimeSec
  EndProcedure
  
  Procedure SetEmitterPowerPercent(*Oven.ConveyorOven, EmitterType.i, NominalPowerW.d, PowerPercent.d)
    If *Oven = 0 : ProcedureReturn : EndIf
    If PowerPercent < 0.0   : PowerPercent = 0.0   : EndIf
    If PowerPercent > 100.0 : PowerPercent = 100.0 : EndIf
    If *Oven\EmitterAgingFactor <= 0.0 : *Oven\EmitterAgingFactor = 1.0 : EndIf

    Protected T_NominalK.d
    Protected T_AmbientK.d = *Oven\AirTempC + 273.15

    Select EmitterType
      Case #Emitter_SWIR           : T_NominalK = 2400.0
      Case #Emitter_FastMediumWave : T_NominalK = 1950.0
      Case #Emitter_CarbonCIR      : T_NominalK = 1473.15
      Case #Emitter_MediumWave     : T_NominalK = 1173.15
      Default                      : T_NominalK = 1173.15
    EndSelect

    ; Effective power fraction reduced by emitter/reflector aging
    Protected EffFraction.d = (PowerPercent / 100.0) * *Oven\EmitterAgingFactor
    *Oven\PowerPerEmitterW  = NominalPowerW * EffFraction

    If EffFraction <= 0.0
      *Oven\EmitterTempK = T_AmbientK
    Else
      Protected T4.d = Pow(T_AmbientK, 4) + EffFraction * (Pow(T_NominalK, 4) - Pow(T_AmbientK, 4))
      *Oven\EmitterTempK = Pow(T4, 0.25)
    EndIf
  EndProcedure
  
  Procedure.d FindSpeedForFoilTemp(List Zones.ConveyorOven(), *StackTemplate.GlassStack, TargetFoilTempC.d, MinSpeedMmin.d = 0.2, MaxSpeedMmin.d = 10.0)
  ; ============================================================================
  ; NAME: FindSpeedForFoilTemp
  ; DESC: Finds the optimal belt speed (m/min) across all zones to reach the 
  ;       desired interlayer (PVB) exit temperature.
  ; ============================================================================
    If *StackTemplate = 0 Or ListSize(Zones()) = 0 Or MinSpeedMmin <= 0.0 Or MaxSpeedMmin <= MinSpeedMmin
      ProcedureReturn 0.0
    EndIf

    NewList TempZones.ConveyorOven()
    CopyList(Zones(), TempZones())

    Protected TestStack.GlassStack
    Protected LowSpeed.d  = MinSpeedMmin
    Protected HighSpeed.d = MaxSpeedMmin
    Protected MidSpeed.d, ExitFoilC.d, i.i

    For i = 1 To 25
      MidSpeed = 0.5 * (LowSpeed + HighSpeed)
      CopyStructure(*StackTemplate, @TestStack, GlassStack)

      ForEach TempZones()
        TempZones()\BeltSpeedMmin = MidSpeed
      Next

      RunMultiZoneOven(TempZones(), @TestStack, 0.1)
      ExitFoilC = TestStack\Temp_Interlayer_K - 273.15

      ; Higher speed = shorter residence time = lower exit temperature
      If ExitFoilC > TargetFoilTempC
        LowSpeed = MidSpeed
      Else
        HighSpeed = MidSpeed
      EndIf
    Next

    ProcedureReturn 0.5 * (LowSpeed + HighSpeed)
  EndProcedure

  Procedure.d FindSpeedForGlassTemp(List Zones.ConveyorOven(), *StackTemplate.GlassStack, TargetGlassTempC.d, MinSpeedMmin.d = 0.2, MaxSpeedMmin.d = 10.0)
  ; ============================================================================
  ; NAME: FindSpeedForGlassTemp
  ; DESC: Finds the optimal belt speed (m/min) across all zones to reach the 
  ;       desired top glass surface exit temperature (measurable via pyrometer).
  ; ============================================================================
    If *StackTemplate = 0 Or ListSize(Zones()) = 0 Or MinSpeedMmin <= 0.0 Or MaxSpeedMmin <= MinSpeedMmin
      ProcedureReturn 0.0
    EndIf

    NewList TempZones.ConveyorOven()
    CopyList(Zones(), TempZones())

    Protected TestStack.GlassStack
    Protected LowSpeed.d  = MinSpeedMmin
    Protected HighSpeed.d = MaxSpeedMmin
    Protected MidSpeed.d, ExitGlassC.d, i.i

    For i = 1 To 25
      MidSpeed = 0.5 * (LowSpeed + HighSpeed)
      CopyStructure(*StackTemplate, @TestStack, GlassStack)

      ForEach TempZones()
        TempZones()\BeltSpeedMmin = MidSpeed
      Next

      RunMultiZoneOven(TempZones(), @TestStack, 0.1)
      ExitGlassC = TestStack\Temp_Glass1_K - 273.15

      If ExitGlassC > TargetGlassTempC
        LowSpeed = MidSpeed
      Else
        HighSpeed = MidSpeed
      EndIf
    Next

    ProcedureReturn 0.5 * (LowSpeed + HighSpeed)
  EndProcedure
  
  Procedure.i CalibrateFromMeasurements(*Oven.ConveyorOven, *StackTemplate.GlassStack, MeasTempNoIR_C.d, MeasTempWithIR_C.d, ActivePowerPercent.d, EmitterType.i, NominalPowerW.d)
  ; ============================================================================
  ; NAME: CalibrateFromMeasurements
  ; DESC: Automatically calibrates *Oven\ConvectionCoeff and *Oven\RadiationTransferEff
  ;       using two real pyrometer exit measurements (0% IR vs. active IR power).
  ; RET.i: #True if calibration succeeded
  ; ============================================================================
    If *Oven = 0 Or *StackTemplate = 0 Or ActivePowerPercent <= 0.0 : ProcedureReturn #False : EndIf

    Protected TestStack.GlassStack
    Protected LowVal.d, HighVal.d, MidVal.d, SimTempC.d, i.i

    ; --- STEP 1: Calibrate ConvectionCoeff (Emitters OFF / 0% Power) ---
    SetEmitterPowerPercent(*Oven, EmitterType, NominalPowerW, 0.0)
    LowVal  = 1.0   ; Min convection W/(m²·K)
    HighVal = 40.0  ; Max convection W/(m²·K)

    For i = 1 To 25
      MidVal = 0.5 * (LowVal + HighVal)
      *Oven\ConvectionCoeff = MidVal
      CopyStructure(*StackTemplate, @TestStack, GlassStack)
      RunConveyorPass(*Oven, @TestStack, 0.1)
      SimTempC = TestStack\Temp_Glass1_K - 273.15

      If SimTempC < MeasTempNoIR_C
        LowVal = MidVal
      Else
        HighVal = MidVal
      EndIf
    Next
    *Oven\ConvectionCoeff = 0.5 * (LowVal + HighVal)

    ; --- STEP 2: Calibrate RadiationTransferEff (Emitters ON at ActivePowerPercent) ---
    SetEmitterPowerPercent(*Oven, EmitterType, NominalPowerW, ActivePowerPercent)
    LowVal  = 0.05  ; Min view factor / transfer efficiency
    HighVal = 1.00  ; Max view factor / transfer efficiency

    For i = 1 To 25
      MidVal = 0.5 * (LowVal + HighVal)
      *Oven\RadiationTransferEff = MidVal
      CopyStructure(*StackTemplate, @TestStack, GlassStack)
      RunConveyorPass(*Oven, @TestStack, 0.1)
      SimTempC = TestStack\Temp_Glass1_K - 273.15

      If SimTempC < MeasTempWithIR_C
        LowVal = MidVal
      Else
        HighVal = MidVal
      EndIf
    Next
    *Oven\RadiationTransferEff = 0.5 * (LowVal + HighVal)

    ProcedureReturn #True
  EndProcedure
  
EndModule

;- --- Verification Test ---
CompilerIf #PB_Compiler_IsMainFile
  OpenConsole("IRHeat - Conveyor Oven Simulation")
  Define Oven.IRHeat::ConveyorOven
  Define VSG.IRHeat::GlassStack

  ; 2.5m long x 1.2m wide oven, 2.0 m/min belt speed, 80°C circulating air
  ; 12 emitters top, 10 emitters bottom, 2000 W each, 1950 K radiation temp
  IRHeat::InitConveyorOven(@Oven, 2.5, 1.2, 2.0, 80.0, 12, 10, 2000.0, 1950.0, IRHeat::#Reflector_Gold)
  IRHeat::InitGlassStack(@VSG, "FLOAT_STD", 0.004, "PVB_STD", 0.00076, "FLOAT_STD", 0.004, 22.0)

  Define ResTime.d = IRHeat::RunConveyorPass(@Oven, @VSG)
  PrintN("Residence Time : " + StrD(ResTime, 1) + " s")
  PrintN("Exit Glass Top : " + StrD(VSG\Temp_Glass1_K - 273.15, 1) + " °C")
  PrintN("Exit PVB Core  : " + StrD(VSG\Temp_Interlayer_K - 273.15, 1) + " °C")
  PrintN("Exit Glass Bot : " + StrD(VSG\Temp_Glass2_K - 273.15, 1) + " °C")
  PrintN("")
  
  ;OpenConsole("IRHeat - Medium-Wave VSG Conveyor Oven Simulation")
  Define Oven.IRHeat::ConveyorOven
  Define VSG.IRHeat::GlassStack

  ; Oven Geometry & Process: 1.8m length, 2.6m width, 2.0 m/min belt speed, 220°C circulating air
  ; 3 emitters top, 3 emitters bottom, 5.7 kW (5700 W) each, Gold Reflector
  IRHeat::InitConveyorOven(@Oven, 1.8, 2.6, 2.0, 220.0, 3, 3, 5700.0, 1173.15, IRHeat::#Reflector_Gold)

  ; Set Standard Medium-Wave emitters (900°C nominal, 5700 W each) to 80% power
  IRHeat::SetEmitterPowerPercent(@Oven, IRHeat::#Emitter_MediumWave, 5700.0, 80.0)

  ; Glass Stack: 4mm Standard Float + 0.76mm PVB + 4mm Standard Float starting at 20°C
  IRHeat::InitGlassStack(@VSG, "FLOAT_STD", 0.004, "PVB_STD", 0.00076, "FLOAT_STD", 0.004, 20.0)

  Define ResTime.d = IRHeat::RunConveyorPass(@Oven, @VSG)

  PrintN("--- Process Parameters ---")
  PrintN("Oven Dimensions    : " + StrD(Oven\OvenLengthM, 1) + " m x " + StrD(Oven\OvenWidthM, 1) + " m")
  PrintN("Belt Speed         : " + StrD(Oven\BeltSpeedMmin, 2) + " m/min (Residence: " + StrD(ResTime, 1) + " s)")
  PrintN("Circulating Air    : " + StrD(Oven\AirTempC, 1) + " °C")
  PrintN("Emitter Temp @ 80% : " + StrD(Oven\EmitterTempK - 273.15, 0) + " °C (" + StrD(Oven\EmitterTempK, 0) + " K)")
  PrintN("Active Power/Emit. : " + StrD(Oven\PowerPerEmitterW, 0) + " W (Total: " + StrD(Oven\PowerPerEmitterW * 6.0 / 1000.0, 2) + " kW)")
  PrintN("")
  PrintN("--- VSG Exit Temperatures ---")
  PrintN("Exit Glass Top     : " + StrD(VSG\Temp_Glass1_K - 273.15, 1) + " °C")
  PrintN("Exit PVB Core      : " + StrD(VSG\Temp_Interlayer_K - 273.15, 1) + " °C")
  PrintN("Exit Glass Bot     : " + StrD(VSG\Temp_Glass2_K - 273.15, 1) + " °C")
  If VSG\IsOverheated
    PrintN("WARNING            : PVB max temperature exceeded!")
  EndIf
  PrintN("")
  
  NewList OvenLine.IRHeat::ConveyorOven()
  Define VSG.IRHeat::GlassStack

  ; Define 3 consecutive zones (each 1.8m x 2.6m, 2.0 m/min, 3 top / 3 bottom 5.7kW Medium-Wave)
  ; Zone 1: Preheating at 70% power, 200°C air
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 200.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 70.0)
  ; Zone 2: Main heating at 85% power, 220°C air
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 220.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 85.0)
  ; Zone 3: Equalizing at 65% power, 220°C air
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 220.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 65.0)

  ; 4mm Float + 0.76mm PVB + 4mm Float starting at 20°C
  IRHeat::InitGlassStack(@VSG, "FLOAT_STD", 0.004, "PVB_STD", 0.00076, "FLOAT_STD", 0.004, 20.0)

  Define TotalSec.d = IRHeat::RunMultiZoneOven(OvenLine(), @VSG)

  PrintN("--- 3-Zone Line Exit Results (Total Time: " + StrD(TotalSec, 1) + " s) ---")
  PrintN("Exit Glass Top : " + StrD(VSG\Temp_Glass1_K - 273.15, 1) + " °C")
  PrintN("Exit PVB Core  : " + StrD(VSG\Temp_Interlayer_K - 273.15, 1) + " °C")
  PrintN("Exit Glass Bot : " + StrD(VSG\Temp_Glass2_K - 273.15, 1) + " °C")
  
  ; OpenConsole("IRHeat - Belt Speed Optimizer")

  NewList OvenLine.IRHeat::ConveyorOven()
  Define BaseVSG.IRHeat::GlassStack

  ; 3-Zone Line (each 1.8m x 2.6m, 3 top / 3 bottom 5.7kW Medium-Wave)
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 200.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 70.0)
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 220.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 85.0)
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 220.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 65.0)
  PrintN("")

  ; 6mm Float + 0.76mm PVB + 6mm Float starting at 20°C
  IRHeat::InitGlassStack(@BaseVSG, "FLOAT_STD", 0.006, "PVB_STD", 0.00076, "FLOAT_STD", 0.006, 20.0)

  Define SpeedForFoil.d  = IRHeat::FindSpeedForFoilTemp(OvenLine(), @BaseVSG, 75.0)
  Define SpeedForGlass.d = IRHeat::FindSpeedForGlassTemp(OvenLine(), @BaseVSG, 80.0)

  PrintN("--- Optimal Belt Speeds for 6+6 mm VSG ---")
  PrintN("Target PVB Core   75.0 °C -> Set Belt Speed: " + StrD(SpeedForFoil, 2) + " m/min")
  PrintN("Target Glass Top  80.0 °C -> Set Belt Speed: " + StrD(SpeedForGlass, 2) + " m/min")
  
   ; OpenConsole("IRHeat - Automatic Oven Calibration Check")
  Define Oven.IRHeat::ConveyorOven
  Define RefVSG.IRHeat::GlassStack

  ; Setup single oven zone (1.8m x 2.6m, 2.0 m/min, 220°C air, 3 top / 3 bottom 5.7kW)
  IRHeat::InitConveyorOven(@Oven, 1.8, 2.6, 2.0, 220.0, 3, 3, 5700.0, 1173.15, IRHeat::#Reflector_Gold)
  IRHeat::InitGlassStack(@RefVSG, "FLOAT_STD", 0.004, "PVB_STD", 0.00076, "FLOAT_STD", 0.004, 20.0)

  ; Example Pyrometer Measurements: 34.5 °C without IR (0%), 48.0 °C with IR at 80%
  If IRHeat::CalibrateFromMeasurements(@Oven, @RefVSG, 34.5, 48.0, 80.0, IRHeat::#Emitter_MediumWave, 5700.0)
    PrintN("--- Calibration Successful ---")
    PrintN("Calibrated ConvectionCoeff      : " + StrD(Oven\ConvectionCoeff, 2) + " W/(m²·K)")
    PrintN("Calibrated RadiationTransferEff : " + StrD(Oven\RadiationTransferEff, 3))
  EndIf
  PrintN("")
  ;OpenConsole("IRHeat - Calibrated 3-Zone Line Simulation")

  NewList OvenLine.IRHeat::ConveyorOven()
  Define VSG.IRHeat::GlassStack

  ; Example calibrated values from CalibrateFromMeasurements():
  Define CalibAlpha.d  = 7.45  ; W/(m²·K)
  Define CalibRadEff.d = 0.382 ; Geometric radiation transfer factor

  ; Add 3 calibrated zones (1.8m x 2.6m, 2.0 m/min, 3 top / 3 bottom 5.7kW Medium-Wave)
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 200.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 70.0, CalibAlpha, CalibRadEff)
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 220.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 85.0, CalibAlpha, CalibRadEff)
  IRHeat::AddOvenZone(OvenLine(), 1.8, 2.6, 2.0, 220.0, 3, 3, IRHeat::#Emitter_MediumWave, 5700.0, 65.0, CalibAlpha, CalibRadEff)

  IRHeat::InitGlassStack(@VSG, "FLOAT_STD", 0.004, "PVB_STD", 0.00076, "FLOAT_STD", 0.004, 20.0)
  IRHeat::RunMultiZoneOven(OvenLine(), @VSG)

  PrintN("Calibrated 3-Zone Line Exit Temperatures:")
  PrintN("Exit Glass Top : " + StrD(VSG\Temp_Glass1_K - 273.15, 1) + " °C")
  PrintN("Exit PVB Core  : " + StrD(VSG\Temp_Interlayer_K - 273.15, 1) + " °C")
  PrintN("Exit Glass Bot : " + StrD(VSG\Temp_Glass2_K - 273.15, 1) + " °C")
  Input()

  Input()

CompilerEndIf

End
; ==============================================================================
;  CALIBRATION GUIDE: Matching IRHeat:: Simulation to Real Conveyor Oven Data
; ==============================================================================
;  To achieve high prediction accuracy across different glass thicknesses and
;  belt speeds, calibrate the two main transfer parameters in two steps:
;
;  STEP 1: Convection Calibration (*Oven\ConvectionCoeff)
;    1. Turn OFF all IR emitters (0% power) and run the oven with circulating
;       hot air only (e.g., 220 °C).
;    2. Pass a known reference glass stack (e.g., 4+4 mm Float) at standard
;       belt speed and measure the top glass exit temperature via pyrometer.
;    3. Adjust *Oven\ConvectionCoeff (typical range: 5.0 to 14.0 W/(m²·K))
;       until the simulated exit temperature matches the pyrometer reading.
;
;  STEP 2: Radiation View-Factor Calibration (*Oven\RadiationTransferEff)
;    1. Turn ON the IR emitters to normal operating power (e.g., 80%).
;    2. Pass the same reference glass stack at the same belt speed and
;       measure the top glass exit temperature via pyrometer.
;    3. Adjust *Oven\RadiationTransferEff (typical range: 0.25 to 0.55)
;       until the simulated exit temperature matches the second measurement.
;
;  NOTE: Once calibrated for your tunnel geometry and untreated steel walls,
;        the model remains valid for other glass thicknesses (e.g., 6+6 mm,
;        8+8 mm), interlayers, and belt speeds without re-tuning.
; ==============================================================================

; ==============================================================================
;  MODELING TIP: Unheated Transfer / Equalizing Sections (Oven Exit to Nip Rolls)
; ==============================================================================
;  In real VSG production lines, there is usually an unheated roller conveyor
;  section between the last IR oven zone and the calender / nip press rolls.
;  During this transfer time:
;    - The outer glass surfaces cool down slightly in ambient factory air.
;    - Stored heat continues to conduct from the glass into the PVB interlayer.
;
;  HOW TO SIMULATE THIS IN RunMultiZoneOven():
;  Simply append an additional zone to your OvenLine() list with 0 emitters
;  and ambient air temperature (e.g., 25 °C) using the exact transfer length:
;
;    ; Example: 0.8 m unheated roller transfer section at 25 °C ambient air
;    IRHeat::AddOvenZone(OvenLine(), 0.8, 2.6, 2.0, 25.0, 0, 0, IRHeat::#Emitter_MediumWave, 0.0, 0.0, 6.5, 0.0)
;
;  NOTE: Use a slightly lower convection coefficient (e.g., 5.0 to 7.0 W/(m²·K))
;        for unheated sections because there is no forced oven air circulation.
;        When calling FindSpeedForFoilTemp() or FindSpeedForGlassTemp(), this
;        transfer section is automatically included in the speed optimization.
; ==============================================================================

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 50
; FirstLine = 27
; Folding = ---
; EnableXP
; DPIAware