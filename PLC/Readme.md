# 🔌 Industrial PLC Communication Subframework

This directory houses the **Industrial PLC & Fieldbus Communication** subsystem of the PureBasic Framework (`PbFw`). Built for **automation engineers, commissioning specialists, and test-rig developers**, it provides lightweight, direct read/write access to industrial controllers (Siemens S7, Modbus TCP/RTU) right from PureBasic.

### Why This Subframework Exists
During commissioning, troubleshooting, or endurance testing, engineers often need direct access to PLC variables—to log live process data, inject test values, simulate missing plant components, or build quick diagnostic tools—without setting up heavy SCADA systems, OPC UA servers, or complex commercial middleware.

Combined with the **Automation Engineering & Physics** subframework, this toolkit enables you to read real-time sensor values straight from a running PLC, validate them against physical models on the fly, and write calculated parameters or lookup tables directly back into controller data blocks.

---

## 📁 Directory Structure & Modules

The subsystem wraps established industrial communication protocols and native libraries into clean, thread-safe, and easy-to-use PureBasic modules:

* **`PbFw_Module_S7.pb`** — Unified high-level abstraction layer for Siemens S7 communication, simplifying connection management and data block access across different backend drivers.
* **`PbFw_Module_Snap7.pb` & `Snap7.pbi`** — Native PureBasic wrapper and header declarations for the **Snap7** library, supporting modern Siemens S7-1200 / S7-1500 (non-optimized DBs), S7-300/400 controllers via Ethernet (ISO-on-TCP).
* **`PbFw_Module_Libnodave.pb` & `Libnodave.pbi`** — Wrapper and declarations for **Libnodave**, ideal for legacy Siemens S7-200 / S7-300 / S7-400 systems as well as MPI / PROFIBUS adapters and serial connections.
* **`PbFw_Module_ModBus.pb`** — Native implementation of the **Modbus** protocol for communicating with frequency inverters (VFDs), energy meters, smart sensors, I/O couplers, and third-party controllers.
* **`DLL/`** — Precompiled native dynamic link libraries (`snap7.dll`, `libnodave.dll`, etc.) required for plug-and-play execution without hunting down external binaries.

---

## 🎯 Typical Engineering Use Cases

* **On-Site Commissioning & Live Diagnostics:** Quickly build custom diagnostic dashboards or CLI monitors to watch specific PLC flags, timers, and process values.
* **Data Logging:** Record events, commissioning curves, or PID tuning responses directly to CSV files for later analysis—faster and more flexible than standard PLC trace tools.
* **Hardware-in-the-Loop (HiL) & Plant Simulation:** Simulate physical processes (e.g., thermal inertia, tank levels, or pressure drops using the `Physics` modules) on your laptop and feed simulated sensor signals directly into the PLC inputs during factory acceptance testing (FAT).
* **Automated Parameterization & Table Injection:** Write pre-calculated linearization arrays, refrigerant curves, or recipe parameters directly into PLC Data Blocks (`DB`).

---

## 🛠️ Technical & Operational Advantages

* **Zero Infrastructure Overhead:** Connects directly over standard Ethernet/TCP without requiring OPC servers, gateways, or PLC program modifications (when accessing standard memory areas or non-optimized DBs).
* **Portable & Self-Contained:** Pair your compiled PureBasic executable with the included `DLL/` files on a USB stick—ready to run on any commissioning laptop.
* **End-to-End Engineering Workflow:** Seamlessly bridges physical engineering calculations (`Modules/Physics`) with live industrial hardware (`PLC`).
