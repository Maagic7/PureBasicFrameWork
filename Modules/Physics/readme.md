# ⚙️ Automation Engineering & Industrial Physics Subframework

This directory houses the **Automation Engineering & Industrial Physics** subsystem of the PureBasic Framework (`PbFw`). Built by practitioners out of real-world field necessity, it serves as an **engineering companion and verification toolkit for automation engineers** who design, commission, and program industrial control systems.

### Origin & Evolution
For years, this codebase existed as a scattered collection of standalone procedures. Often written quick-and-dirty on the fly during commissioning and engineering projects whenever a calculation was urgently needed. Some of these routines even date back to old **Visual Basic** tools or were extracted from **Excel calculation sheets**. 

With the help of modern AI-assisted refactoring, these isolated legacy snippets have now been **consolidated, standardized, and unified into a clean, modular architecture**. Beyond just cleaning up the old code, AI was also used to **fill in missing gaps and expand the modules**, rounding out the collection into a complete, coherent, and immediately usable engineering toolkit.

### Why This Subframework Exists
During system engineering and on-site commissioning, automation engineers rarely have every thermodynamic, hydraulic, or electrical formula memorized—yet they constantly need to validate process parameters, cross-check vendor specifications, and pre-calculate data for their control logic. Instead of relying blindly on third-party datasheets or spending hours digging through textbooks, this toolkit lets you **rapidly verify calculations, simulate operating points, and generate precomputed lookup tables** (e.g., refrigerant saturation curves or linearization tables for PLC blocks).

Unifying **Thermodynamics, Fluid Dynamics, HVAC/Clima, Refrigeration, Electrical Engineering, Drive Systems, and Unit Conversions** in one cohesive library, this collection bridges the gap between physical process engineering and practical control system development.

### Why PureBasic?
For an automation engineer working on-site or in the office, **PureBasic** hits a unique sweet spot that few other languages match:

* **Install and Run — That's It:** Even the PureBasic IDE itself is lightweight, fast, and completely self-contained. There are no gigabytes of SDKs, complex build toolchains, or package managers to configure—just install it (or run it directly from a USB drive) and start coding immediately.
* **Instant "On-the-Fly" Execution:** Thanks to its ultra-fast compiler, PureBasic feels just like an interactive scripting tool. You can write or tweak a formula, hit compile, and see results in milliseconds—ideal for quick plausibility checks during commissioning.
* **From Quick Script to Full Application:** Unlike pure scripting languages, PureBasic is a complete IDE for building real software. A calculation snippet written on the fly can effortlessly evolve into a standalone desktop utility with a native GUI, visualization, or file exporters.
* **Zero Dependencies & Portable Executables:** Compiled programs are tiny, standalone native binaries with **zero external runtime dependencies** (no .NET, Java, or Python environment required). You can drop a compiled calculation tool onto any locked-down commissioning laptop and run it right away.
* **Built-In Data & File Handling:** Native string manipulation, math libraries, and straightforward file I/O make it effortless to crunch numbers and export ready-to-import **CSV files, lookup arrays, or IEC 61131-3 / SCL source blocks** for your PLC.
* **Readable, Engineering-Friendly Syntax:** Its clean, BASIC-style syntax keeps mathematical and physical formulas transparent and easy to audit - even years later or when migrating legacy Visual Basic and Excel logic.


---

## 📁 Subframework Architecture & Modules

The subframework is organized into specialized engineering domains that seamlessly interlock:

### 🌡️ Thermodynamics, HVAC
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
