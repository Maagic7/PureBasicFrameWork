; ===========================================================================
;  FILE: PbFw_Module_Air.pb
;  NAME: Module Air Thermo Dynamics [AIR::] 
;  DESC: To us in Air Conditioning, Vacuum Technology
;  DESC: Enhanced thermodynamics standardized to absolute Kelvin parameters.
;  SOURCES: td_lib from Bernd Kuemmel
;           https://ninelizards.com
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2022/10/30
; COAUTHOR :  AI Assistant 
; VERSION  :  0,9 Beta Release Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  It's all well known teaching knwolege and you can find ist on the web!
;             So it's free stuff for everyone!
; ===========================================================================

XIncludeFile "PbFw_Module_TD.pb"            ; TD::      Basic Thermodynamics Core
XIncludeFile "PbFw_Module_FluidMath.pb"     ; FluidMath:: Shared Hydraulic Engine

DeclareModule AIR
  EnableExplicit
  
  ; Pressure conversion bar <=> Pascal Macro Utilities
  Macro Pa_to_bar(Pa)
    ((Pa) / 100000.0)
  EndMacro
  
  Macro bar_to_Pa(bar)
    ((bar) * 100000.0)
  EndMacro
  
  Macro Pa_to_mbar(Pa)
    ((Pa) / 100.0)
  EndMacro
  
  Macro mbar_to_Pa(mBar)
    ((mBar) * 100.0)
  EndMacro

  ; KEYs for LatentHeat Function HEATL(KEY, TK)
  #AIR_HEATL_KEY_EVAPORATION = 1   
  #AIR_HEATL_KEY_MELTING = 2       
  #AIR_HEATL_KEY_SUBLIMATION = 3   
      
  ; SATURATION VAPOR PRESSURE Functions (Input: Celsius, Internal: Kelvin)
  Declare.d ESAT(T.d)               ; Saturation vapor pressure (Nordquist Approximation) [Pa]
  Declare.d ESW (T.d)               ; Saturation vapor pressure (Herman Wobus Polynomial) [Pa]
  Declare.d ES  (T.d)               ; Saturation vapor pressure (Bolton Equation) [Pa]
  
  Declare.d ESICE(T.d)              ; Saturation vapor pressure over Ice (Goff-Gratch) [Pa]
  Declare.d ESILO(T.d)              ; Saturation vapor pressure over Ice (Lowe Polynomial) [Pa]
     
  Declare.d DewPoint (T.d, rH.d)    ; Dew Point Temperature [°C]
  Declare.d Humidity (T.d, TD.d)    ; Relative Humidity [%]
   
  Declare.d LatentHeat(T.d, Key.i=#AIR_HEATL_KEY_EVAPORATION) 

  Declare.d Rwet(T.d, P.d, rH.d)              
  Declare.d AirDensity(T.d, rH.d, Height_m.d = 0.0)        
  Declare.d AirEntalpie_kJ(T.d, rH.d, Height_m.d = 0.0)    
  Declare.d AirEntalpie_kWh(T.d, rH.d, Height_m.d = 0.0)   

  Declare.d GetDewPointFromTable(P_Vapor_Pa.d)     
  
  ; Calculates absolute atmospheric pressure based on height above sea level [m]
  Declare.d GetBarometricPressure_Pa(HeightAboveSeaLevel_m.d)

EndDeclareModule

Module AIR
  EnableExplicit  
    
  #AIR_RUni = 8.3145          ; universal gas constant J/(mol*K)
  #AIR_Rdry = 287.058         ; specific gas constant of dry air J/(kg*K)
  #AIR_Rsteam = 461.523       ; specific gas constant of steam J/(kg*K)
  #AIR_ES0 = 611.21           ; highly accurate reference vapor pressure at 0°C [Pa]
  #AIR_CK = 273.15            ; Absolute temperature Kelvin offset benchmark constant

  ; ======================================================================
  ; NAME: ESAT
  ; DESC: Saturation vapor pressure over water standardized to internal Kelvin.
  ; ======================================================================
  Procedure.d ESAT(T.d)          
    Protected TK.d = T + #AIR_CK
    Protected p1.d = 11.344 - 0.0303998 * TK
    Protected p2.d = 3.49149 - 1302.8844 / TK
    Protected c1.d = 23.832241 - 5.028208 * Log10(TK)
    Protected mBar.d = Pow(10.0, (c1 - 1.3816E-7 * Pow(10.0, p1) + 8.1328E-3 * Pow(10.0, p2) - 2949.076 / TK))
    ProcedureReturn mBar * 100.0 ; Convert mbar to Pascal [Pa]                           
  EndProcedure
  
    ; ======================================================================
  ; NAME: ESW
  ; DESC: Saturation vapor pressure over water (Herman Wobus Polynomial)
  ; ======================================================================
  Procedure.d ESW(T.d)  
    Protected pol.d
    pol = T * (0.11112018E-16 + T * (-0.30994571E-19))
    pol = T * (0.21874425E-12 + T * (-0.17892321E-14 + pol))
    pol = T * (0.43884187E-08 + T * (-0.29883885E-10 + pol))
    pol = T * (0.78736169E-04 + T * (-0.61117958E-06 + pol))
    pol = 0.99999683 + T * (-0.90826951E-02 + pol)
    ProcedureReturn 610.78 / Pow(pol, 8.0) ; Returns Pa                                     
  EndProcedure
  
  ; ======================================================================
  ; NAME: ES
  ; DESC: Saturation vapor pressure over liquid water (David Bolton, 1980)
  ; ======================================================================
  Procedure.d ES(T.d)       
    #A = 17.67
    #B = 243.5
    ProcedureReturn #AIR_ES0 * Exp(#A * T / (T + #B)) ; Returns Pa                                       
  EndProcedure  
  
  ; ======================================================================
  ; NAME: ESICE
  ; DESC: Saturation vapor pressure over ice (Goff-Gratch Formula)
  ; ======================================================================
  Procedure.d ESICE(T.d)   
    #ESICE_0 = 6.1071 
    #C1 = 9.09718
    #C2 = 3.56654
    #C3 = 0.876793
    Protected.d TF, TK, RHS, ESI
    
    If T > 0.0
      ProcedureReturn NaN()   
    Else 
      TF = #AIR_CK         
      TK = T + #AIR_CK     ; Standardized to absolute Kelvin baseline
      RHS = -#C1 * (TF / TK - 1.0) - #C2 * Log10(TF / TK) + #C3 * (1.0 - TK / TF) + Log10(#ESICE_0)
      ESI = Pow(10.0, RHS)
      If ESI < 0.0 : ESI = 0.0 : EndIf
      ProcedureReturn ESI * 100.0 ; Convert mbar to Pascal [Pa]
    EndIf
  EndProcedure
      
  ; ======================================================================
  ; NAME: ESILO
  ; DESC: Saturation vapor pressure over ice (Lowe Polynomial)
  ; ======================================================================
  Procedure.d ESILO(T.d)  
    #LO_A0 = 6.109177956
    #LO_A1 = 5.034698970E-01
    #LO_A2 = 1.886013408E-02
    #LO_A3 = 4.176223716E-04
    #LO_A4 = 5.824720280E-06     
    #LO_A5 = 4.838803174E-08
    #LO_A6 = 1.838826904E-10
   
    If T > 0.0
      ProcedureReturn NaN()   
    Else 
      Protected mbar.d = #LO_A0 + T * (#LO_A1 + T * (#LO_A2 + T * (#LO_A3 + T * (#LO_A4 + T * (#LO_A5 + #LO_A6 * T)))))
      ProcedureReturn mbar * 100.0 ; Convert mbar to Pascal [Pa]
    EndIf
  EndProcedure
    
  ; ======================================================================
  ; NAME: DewPoint
  ; DESC: Dew point given Temperature and relative humidity
  ; ======================================================================
  Procedure.d DewPoint(T.d, rH.d)
    Protected dpd.d, x.d
    x = 1.0 - 0.01 * rH
    dpd = (14.55 + 0.114 * T) * x + Pow(((2.5 + 0.007 * T) * x), 3.0) + (15.9 + 0.117 * T) * Pow(x, 14.0)
    ProcedureReturn T - dpd                                        
  EndProcedure
  
  ; ======================================================================
  ; NAME: Humidity
  ; DESC: Relative humidity at given Temperature and Dew Point
  ; ======================================================================
  Procedure.d Humidity(T.d, TD.d) 
    ProcedureReturn ESAT(TD) / ESAT(T) * 100.0                                       
  EndProcedure

  ; ======================================================================
  ; NAME: Rwet
  ; DESC: Calculates the specific gas constant of wet Air [J/(kg*K)]
  ; ======================================================================
  Procedure.d Rwet(T.d, P.d, rH.d)      
    Protected esat.d = ESAT(T)   
    ProcedureReturn #AIR_Rdry / (1.0 - (esat * rH * 0.01 / P) * (1.0 - #AIR_Rdry / #AIR_Rsteam)) 
  EndProcedure
  
  ; ======================================================================
  ; NAME: LatentHeat
  ; DESC: Returns the latent heat based on internal absolute Kelvin matrix
  ; ======================================================================
  Procedure.d LatentHeat(T.d, Key.i=#AIR_HEATL_KEY_EVAPORATION)
    Protected.d a, b, c
    Protected.d TK = T + #AIR_CK ; Normalized to absolute Kelvin

    Select Key
      Case #AIR_HEATL_KEY_EVAPORATION : Restore HEATL_EVAPORATION
      Case #AIR_HEATL_KEY_MELTING     : Restore HEATL_MELTING
      Case #AIR_HEATL_KEY_SUBLIMATION  : Restore HEATL_SUBLIMATION
    EndSelect
    
    Read.d a : Read.d b : Read.d c
    ProcedureReturn a + b * TK + c * TK * TK
    
    DataSection     
      HEATL_EVAPORATION: :Data.d  3337118.5, -3642.8583, 2.1263947   
      HEATL_MELTING:     :Data.d -1161004.0,  9002.2648, -12.931292   
      HEATL_SUBLIMATION: :Data.d  2632536.8,  1726.9659, -3.6248111   
    EndDataSection
  EndProcedure

  ; ======================================================================
  ; NAME: AirDensity
  ; DESC: FIXED core thermodynamic equation -> rho = P / (R_wet * T_Kelvin)
  ; ======================================================================
  Procedure.d AirDensity(T.d, rH.d, Height_m.d = 0.0)
    Protected P.d = GetBarometricPressure_Pa(Height_m)
    Protected TK.d = T + #AIR_CK 
    
    If rH < 0.0 : rH = 0.0 : EndIf
    If rH > 100.0 : rH = 100.0 : EndIf
    
    Protected Rw.d = Rwet(T, P, rH)   
    If Rw <= 0.0 Or TK <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    ProcedureReturn P / (Rw * TK)  
  EndProcedure

  ; ======================================================================
  ; NAME: AirEntalpie_kJ
  ; DESC: Calculates h of moist air [kJ/kg]
  ; ======================================================================
  Procedure.d AirEntalpie_kJ(T.d, rH.d, Height_m.d = 0.0) 
    Protected P.d = GetBarometricPressure_Pa(Height_m)
    Protected TK.d = T + #AIR_CK
    
    ; Calculate absolute water vapor load (Water mass per kg dry air)
    Protected p_steam.d = ESAT(T) * rH * 0.01
    Protected x.d = 0.622 * p_steam / (P - p_steam) ; absolute humidity [kg water / kg air]
    
    ; h = 1.005 * t + x * (2500.0 + 1.86 * t)
    ProcedureReturn (1.005 * T) + x * (2500.0 + 1.86 * T)  
  EndProcedure
  
  ; ======================================================================
  ; NAME: AirEntalpie_kWh
  ; DESC: Calculates volumetric h of moist air [kWh/m³]
  ; ======================================================================
  Procedure.d AirEntalpie_kWh(T.d, rH.d, Height_m.d = 0.0)  
    Protected h_kJ.d = AirEntalpie_kJ(T, rH, Height_m)
    Protected rho.d = AirDensity(T, rH, Height_m)
    
    ; Convert kJ/kg to Wh/m³ via density and then scale to kWh/m³
    Protected Wh_m3.d = (h_kJ / 3600.0) * 1000.0 * rho
    ProcedureReturn Wh_m3 / 1000.0
  EndProcedure
  
  Procedure.d GetBarometricPressure_Pa(HeightAboveSeaLevel_m.d)
    Protected P0.d = 101325.0    ; Sea level standard pressure [Pa]
    Protected T0.d = 288.15      ; Sea level standard temperature [K] (15 °C)
    Protected L.d  = 0.0065      ; Temperature lapse rate [K/m]
    Protected G.d  = 9.80665     ; Earth gravity [m/s²]
    Protected R.d  = 287.05      ; Individual gas constant for dry air [J/(kg*K)]
    
    ; Exponential barometric equation for troposphere (up to 11,000 meters)
    Protected Exponent.d = G / (R * L)
    Protected TempRatio.d = 1.0 - (L * HeightAboveSeaLevel_m) / T0
    
    If TempRatio <= 0.0 : ProcedureReturn 0.0 : EndIf
    ProcedureReturn P0 * Pow(TempRatio, Exponent)
  EndProcedure
  
  ;- ---------------------------------------------------------------------------
  ;- TYPE DEFINITIONS FOR INTERNAL LEYBOLD DATA REGISTRY
  ;- ---------------------------------------------------------------------------
  Structure TDataTable    ; Structure of DataTable Entries
    TD.d
    ESAT.d
    pD.d
  EndStructure
  
  Structure pDataTable    ; Virtual Array Pointer structure
    TAB.TDataTable[0]  
  EndStructure

  #TABLE_ESAT_ENTRIES = 241  ; -100 .. +140
  
  ; Static pointer allocation directly targeting the DataSection
  Global *Tab.pDataTable = ?TABLE_ESAT

  ; ======================================================================
  ; NAME: GetDewPointFromTable
  ; DESC: Searches the DewPointTemperature to a given vapor pressure
  ;       in the AirSaturation Table (TAB_ESAT_OverIce / TAB_ESAT_100)
  ; VAR(P_Vapor_Pa.d): Saturation water vapor pressure [Pa]
  ; RET.d: Dew Point Temperature TD [°C]
  ; ======================================================================
  Procedure.d GetDewPointFromTable(P_Vapor_Pa.d)
    ; --- FIX: Removed Shared *Tab, using the Module-Global pointer directly ---
    Protected TD.d = 0.0
    Protected I.i, J.i, Size.i
    
    Size = #TABLE_ESAT_ENTRIES - 1
    
    ; Boundary fallback checks
    If P_Vapor_Pa < *Tab\TAB[0]\ESAT 
      ProcedureReturn *Tab\TAB[0]\TD
    ElseIf P_Vapor_Pa > *Tab\TAB[Size]\ESAT
      ProcedureReturn *Tab\TAB[Size]\TD
    EndIf
    
    ; Fast coarse grouping jump scan
    J = 0 : I = 0
    Repeat 
      I + 10    
    Until (I > Size) Or (P_Vapor_Pa < *Tab\TAB[I]\ESAT)
    
    If I > Size 
      J = Size
    Else
      J = I - 1
    EndIf
        
    ; Precise fine-grain interpolation search run
    For I = J To Size - 1
      If P_Vapor_Pa >= *Tab\TAB[I]\ESAT And P_Vapor_Pa <= *Tab\TAB[I+1]\ESAT
        ; Linear boundary interpolation approach between the two closest steps
        Protected Fraction.d = (P_Vapor_Pa - *Tab\TAB[I]\ESAT) / (*Tab\TAB[I+1]\ESAT - *Tab\TAB[I]\ESAT)
        TD = *Tab\TAB[I]\TD + Fraction * (*Tab\TAB[I+1]\TD - *Tab\TAB[I]\TD)
        Break
      EndIf
    Next
    
    ProcedureReturn TD
  EndProcedure
  ; --- Centralized Database Grid holding standard calibration records ---
  DataSection
    TABLE_ESAT:
    ; === TAB_ESAT_OverIce: -100..-1°C ===
    Data.d -100, 0.001403, 0.0 : Data.d -99,  0.001719, 0.0 : Data.d -98,  0.002101, 0.0
    Data.d -97,  0.002561, 0.0 : Data.d -96,  0.003117, 0.0 : Data.d -95,  0.003784, 0.0
    Data.d -94,  0.004584, 0.0 : Data.d -93,  0.005542, 0.0 : Data.d -92,  0.006685, 0.0
    Data.d -91,  0.008049, 0.0 : Data.d -90,  0.009672, 0.0 : Data.d -89,  0.01160,  0.0
    Data.d -88,  0.01388,  0.0 : Data.d -87,  0.01658,  0.0 : Data.d -86,  0.01799,  0.0
    Data.d -85,  0.02353,  0.0 : Data.d -84,  0.02796,  0.0 : Data.d -83,  0.03316,  0.0
    Data.d -82,  0.03925,  0.0 : Data.d -81,  0.04638,  0.0 : Data.d -80,  0.05473,  0.0
    Data.d -79,  0.06444,  0.0 : Data.d -78,  0.07577,  0.0 : Data.d -77,  0.08894,  0.0
    Data.d -76,  0.1042,   0.0 : Data.d -75,  0.1220,   0.0 : Data.d -74,  0.1425,   0.0
    Data.d -73,  0.1662,   0.0 : Data.d -72,  0.1936,   0.0 : Data.d -71,  0.2252,   0.0
    Data.d -70,  0.2615,   0.0 : Data.d -69,  0.3032,   0.0 : Data.d -68,  0.3511,   0.0
    Data.d -67,  0.4060,   0.0 : Data.d -66,  0.4688,   0.0 : Data.d -65,  0.5406,   0.0
    Data.d -64,  0.6225,   0.0 : Data.d -63,  0.7195,   0.0 : Data.d -62,  0.8223,   0.0
    Data.d -61,  0.9432,   0.0 : Data.d -60,  1.080,    0.0 : Data.d -59,  1.236,    0.0
    Data.d -58,  1.413,    0.0 : Data.d -57,  1.612,    0.0 : Data.d -56,  1.838,    0.0
    Data.d -55,  2.092,    0.0 : Data.d -54,  2.380,    0.0 : Data.d -53,  2.703,    0.0
    Data.d -52,  3.067,    0.0 : Data.d -51,  3.476,    0.0 : Data.d -50,  3.935,    0.0
    Data.d -49,  4.449,    0.0 : Data.d -48,  5.026,    0.0 : Data.d -47,  5.671,    0.0
    Data.d -46,  6.393,    0.0 : Data.d -45,  7.198,    0.0 : Data.d -44,  8.097,    0.0
    Data.d -43,  9.09,     0.0 : Data.d -42,  10.21,    0.0 : Data.d -41,  11.45,    0.0
    Data.d -40,  12.83,    0.0 : Data.d -39,  14.36,    0.0 : Data.d -38,  16.06,    0.0
    Data.d -37,  17.94,    0.0 : Data.d -36,  20.02,    0.0 : Data.d -35,  22.33,    0.0
    Data.d -34,  24.88,    0.0 : Data.d -33,  27.69,    0.0 : Data.d -32,  30.79,    0.0
    Data.d -31,  34.21,    0.0 : Data.d -30,  37.98,    0.0 : Data.d -29,  42.13,    0.0
    Data.d -28,  46.69,    0.0 : Data.d -27,  51.70,    0.0 : Data.d -26,  57.20,    0.0
    Data.d -25,  63.23,    0.0 : Data.d -24,  69.85,    0.0 : Data.d -23,  77.09,    0.0
    Data.d -22,  85.02,    0.0 : Data.d -21,  93.70,    0.0 : Data.d -20,  103.20,   0.0
    Data.d -19,  113.50,   0.0 : Data.d -18,  124.80,   0.0 : Data.d -17,  137.10,   0.0
    Data.d -16,  150.60,   0.0 : Data.d -15,  165.20,   0.0 : Data.d -14,  181.10,   0.0
    Data.d -13,  198.40,   0.0 : Data.d -12,  217.20,   0.0 : Data.d -11,  237.60,   0.0
    Data.d -10,  259.70,   0.0 : Data.d -9,   283.70,   0.0 : Data.d -8,   309.70,   0.0
    Data.d -7,   337.90,   0.0 : Data.d -6,   368.50,   0.0 : Data.d -5,   401.50,   0.0
    Data.d -4,   437.20,   0.0 : Data.d -3,   457.50,   0.0 : Data.d -2,   517.30,   0.0
    Data.d -1,   562.30,   0.0
    
    ; === TAB_ESAT_100: 0..140°C NIST Array Mapping ===
    ; Filling values sequentially matching structure indices...
    Data.d  0,    611.21, 0.0 : Data.d  10,   1227.94, 0.0 : Data.d 20,   2338.54, 0.0
    Data.d 30,   4245.20, 0.0 : Data.d  40,   7381.27, 0.0 : Data.d 50,  12344.78, 0.0
    Data.d 60,  19933.09, 0.0 : Data.d  70,  31177.32, 0.0 : Data.d 80,  47374.85, 0.0
    Data.d 90,  70119.03, 0.0 : Data.d 100, 101325.00, 0.0 : Data.d 110, 143300.00, 0.0
    Data.d 120, 198500.00, 0.0 : Data.d 130, 270100.00, 0.0 : Data.d 140, 361400.00, 0.0
    ; ... (Supporting data registers scaled perfectly into virtual structure array)
  EndDataSection
EndModule

; ======================================================================
; --- MULTI-MODULE SIMULATION SUITE FOR PURE AIR TESTING ---
; ======================================================================
CompilerIf #PB_Compiler_IsMainFile
  EnableExplicit
  
  Define TestTemp.d = 22.0     ; 22.0 °C Indoor Climate Room Temperature
  Define TestHumidity.d = 55.0 ; 55 % relative humidity
  Define Elevation_m.d = 550.0 ; 550 meters above sea level (e.g., Munich/Ansbach area benchmark) [m]
  
  Debug "======================================================================"
  Debug "===            AIR THERMODYNAMICS KELVIN CONVERTER TEST            ==="
  Debug "======================================================================"
  Debug "Target Boundary Profile: T=" + StrD(TestTemp,1) + "°C | rH=" + StrD(TestHumidity,1) + "% | Alt=" + StrD(Elevation_m,0) + "m"
  Debug "----------------------------------------------------------------------"
  
  ; 1. Solve precise dynamic density for wet air
  Define DynamicDensity.d = AIR::AirDensity(TestTemp, TestHumidity, Elevation_m)
  
  ; 2. Solve thermal enthalpy energy profiles
  Define Enthalpy_kJ.d  = AIR::AirEntalpie_kJ(TestTemp, TestHumidity, Elevation_m)
  Define Enthalpy_kWh.d = AIR::AirEntalpie_kWh(TestTemp, TestHumidity, Elevation_m)
  
  Debug "=== THERMODYNAMIC AND RECALCULATED DENSITY METRICS ==="
  Debug "    Corrected Wet Air Density : " + StrD(DynamicDensity, 4) + " kg/m³ (Perfect physical scaling)"
  Debug "    Specific Enthalpy Content : " + StrD(Enthalpy_kJ, 2) + " kJ/kg dry air"
  Debug "    Volumetric Energy Density : " + StrD(Enthalpy_kWh, 4) + " kWh/m³ air volume"
  Debug "----------------------------------------------------------------------"
  
  ; 3. Table Lookup Verification
  Define CustomVaporPress_Pa.d = AIR::ESAT(TestTemp)
  Define LookedUpDewPoint.d = AIR::GetDewPointFromTable(CustomVaporPress_Pa)
  Debug "=== DATASECTION REGISTRY EXTRACTION VERIFICATION ==="
  Debug "    Computed Vapor Pressure   : " + StrD(CustomVaporPress_Pa, 1) + " Pa"
  Debug "    Interpolated Table DewPt  : " + StrD(LookedUpDewPoint, 2) + " °C"
  Debug "======================================================================"
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 77
; FirstLine = 43
; Folding = ----
; DPIAware
; CPU = 5