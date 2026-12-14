# ⚙️ Automation Engineering & Physics Subframework

This directory houses the **Automation Engineering & Industrial Physics** subsystem of the PureBasic Framework (`PbFw`). Designed specifically for **automation engineers, controls developers, and system integrators**, it provides high-precision, deterministic, and production-ready mathematical models for designing, sizing, and programming industrial control systems (PLCs, IPCs, and SCADA/HMI applications).

Instead of isolated formulas, this subframework unifies **Thermodynamics, Fluid Dynamics, HVAC/Clima, Electrical Engineering, Drive Systems, and Unit Conversions** into a single cohesive toolkit—making it ideal for real-time process control, digital twins, machine sizing, and PLC logic prototyping (including IEC 61131-3 / SCL references).

---

## 📁 Subframework Architecture & Modules

The subframework is organized into specialized engineering domains that seamlessly interlock:

### 🌡️ Thermodynamics, HVAC & Psychrometrics
* **`PbFw_Module_TD.pb` & `PbFw_Module_TD_Schlatter.pb`** — Core thermodynamic state calculations, enthalpy, entropy, and phase-change modeling.
* **`PbFw_TheromDynamic_DataSection.pbi`** — Precompiled lookup tables for zero-overhead runtime performance.
* **`PbFw_Module_AIR.pb` & `PbFw_Module_CLIMA.pb`** — Moist air properties, psychrometric calculations (dew point, relative/absolute humidity, wet-bulb temperature), and climate control logic.
* **`PbFw_Module_HeatEx.pb`** — Heat exchanger sizing, thermal transfer efficiency, and LMTD/NTU modeling.

### 💧 Fluid Dynamics, Piping & Process Media
* **`PbFw_Module_Fluid.pb` & `PbFw_Module_FluidMath.pb`** — Pressure drop, Reynolds numbers, flow regimes, and hydraulic resistance calculations.
* **`PbFw_Module_FluidNet.pb`** — Pipe network modeling and flow distribution analysis.
* **`PbFw_Module_Duct.pb` & `PbFw_Module_Valves.pb`** — Ventilation duct sizing, air velocity/pressure losses, and control valve $K_v$ / $C_v$ flow characteristics.
* **`PbFw_Module_FluidDrive.pb` & `PbFw_Module_AffinityLaws.pb`** — Centrifugal pump and fan scaling laws (flow, head, and power vs. speed).
* **`PbFw_Module_FluidDB.pb`, `PbFw_Module_Water.pb`, `PbFw_Module_Alcohol.pb`, `PbFw_Module_HOil.pb`** — Thermophysical property databases for water, glycol/alcohol mixtures, and thermal/hydraulic oils.

### 💨 Gases & Refrigeration Cycles
* **`PbFw_Module_GasDB.pb`, `PbFw_Module_GasMath.pb`, `PbFw_Module_GasMix.pb`** — Real and ideal gas equations, compressibility, and multi-component gas mixture properties.
* **`PbFw_Module_RefDB.pb` & `PbFw_Module_RefSat.pb`** — Refrigerant property tables and saturation curve lookups (pressure-temperature relationships for refrigeration and heat pump control).

### ⚡ Electrical Engineering & Drive Trains
* **`PbFw_Module_VDE.pb` (`VDE`)** — Cable sizing, current-carrying capacity (DIN VDE 0298-4), derating factors, voltage drop, and loop impedance / breaker tripping checks (DIN VDE 0100-410).
* **`PbFw_Module_ElectricalTreePhase.pb` (`E3P`)** — Balanced and unbalanced three-phase AC power analytics ($W$, $VA$, $var$), neutral conductor current ($I_N$), and power factor correction ($\cos\varphi$).
* **`PbFw_Module_ElectricalDrive.pb` (`EDRV`)** — VFD frequency-to-RPM modulation (including 87Hz/95Hz constant-torque curves), motor nameplate torque/efficiency derivation, gearbox ratios, and linear conveyor kinematics.
* **`PbFw_Module_Ohm.pb`** — Fundamental electrical resistance, power, and circuit laws.

### 📐 Core Physics, Acoustics & Utilities
* **`PbFw_Module_Physics.pb`** — Foundational mechanics, kinematics, energy, and general physical constants.
* **`PbFw_Module_Acoustics.pb`** — Sound pressure/power level conversions ($dB$), attenuation, and acoustic summation for machinery noise compliance.
* **`PbFw_Module_Wind.pb`** — Wind load, dynamic pressure, and airflow velocity modeling.
* **`PbFw_Module_UC.pb` (`UC`)** — Standardized engineering unit conversion macros (pressure, temperature, flow, power, speed, length).
* **`PbFw_Module_ExpCalc.pb`** — Thermodynamic solver for diaphragm expansion vessels according to DIN EN 12828
* **`PbFw_Module_FanMover.pb`** — Specialized kinematics and actuator positioning for fan/damper control systems.

---

## 💡 Cross-Domain Automation Example

The strength of this subframework lies in connecting process physics (e.g., hydraulics/HVAC) directly with drive sizing and electrical cabinet compliance in a single calculation pipeline:

```purebasic
; ==============================================================================
;  Example: Fan/Pump Drive Sizing & VDE Cable Compliance for Control Systems
; ==============================================================================
EnableExplicit

; 1. Process & Fluid/Air Requirements (Affinity Laws & Duct/Pipe Sizing)
X_DesignFlow_m3h.d   = 12000.0 ; Target airflow: 12,000 m³/h
X_NominalSpeed_rpm.d = 1450.0  ; Nominal fan speed at 50 Hz
X_OperatingFlow.d    = 9600.0  ; Part-load operating point (80%)

; Scale required speed and shaft power using Affinity Laws
Define TargetRpm.d     = AffinityLaws::CalcSpeedFromFlow(X_NominalSpeed_rpm, X_DesignFlow_m3h, X_OperatingFlow)
Define RequiredVfdHz.d = EDRV::GetFrequencyFromRequiredRpm(TargetRpm, 2, 1.0) ; 4-pole motor, direct drive

; 2. Electrical Grid Load Profiling (7.5 kW motor at 400V 3-phase, cos phi 0.86)
Define LineCurrentA.d  = E3P::GetCurrentFromActivePower(7500.0, 400.0, 0.86)

; 3. Control Cabinet & Field Cabling Check (DIN VDE 0298-4, 45m shielded motor cable)
Define VoltsDropPct.d  = VDE::CalcVoltageDrop(400.0, LineCurrentA, 45.0, 2.5, #True)
Define MaxCableLen.d   = VDE::CalcMaxCableLength(400.0, 3.0, LineCurrentA, 2.5, #True)

Debug "VFD Target Setpoint : " + StrD(RequiredVfdHz, 2) + " Hz"
Debug "Motor Line Current  : " + StrD(LineCurrentA, 2) + " A"
Debug "Voltage Drop (45m)  : " + StrD(VoltsDropPct, 2) + " % (Max safe length: " + StrD(MaxCableLen, 1) + " m)"
```

---

## 🛠️ Industrial & Control Engineering Standards

* **IEEE Double-Precision (`.d`):** All physical and thermodynamic calculations use 64-bit floating-point arithmetic to prevent cumulative drift in integrators, PID loops, and energy counters.
* **PLC-Friendly Math & Safety Clamps:** Division-by-zero guards, domain clamping (preventing `NaN` or negative square roots on out-of-range sensor inputs), and clear input/output parameter conventions matching IEC 61131-3 function blocks.
* **PureBasic 6.41+ Optimized:** Tested x64, and the C-backend compiler for maximum execution speed.
