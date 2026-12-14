# 🧱 Core Framework Modules & Subframeworks (`Modules`)

This directory forms the heart of the **PureBasic Framework (`PbFw`)**. It combines a comprehensive collection of **general-purpose base modules** (strings, memory, data structures, UI/gadgets, system utilities, and PureBasic tooling) with **specialized domain subframeworks** organized into dedicated subdirectories.

---

## 📂 Specialized Domain Subframeworks

For complex engineering, scientific, and graphics workloads, the framework is modularized into self-contained subdirectories:

* **[`AI/`](./AI)** — *(Proof-of-Concept)* Signal-theoretic neural networks (`IQC` / Inphase-Quadrature-Chirp wave neurons) and baseline scalar MLPs.
* **[`CAD/`](./CAD)** — 3D CAD exchange (`STEP`, `IGES`, `STL`), Boundary Representation (`B-Rep`), Constructive Solid Geometry (`CSG`), routing, and OpenCascade bindings.
* **[`DSP/`](./DSP)** — Digital Signal Processing, filtering, spectral transforms, and signal analysis utilities.
* **[`Grafics/`](./Grafics)** — Direct image manipulation, 2D FFT, backend-interchangeable 2D drawing (`VDraw` ↔ `glDraw`), splines, and scattered-data surface gridding (`SurFit`).
* **[`Math/`](./Math)** — High-performance linear algebra, vectors/matrices (`f`/`d`), AVX/SSE SIMD vector headers, spatial trees (`BVH3D`), and triangulation (`Delaunay`, `CDT2D`).
* **[`Physics/`](./Physics)** — **Automation Engineering & Industrial Physics** toolkit for commissioning checks, thermodynamics, HVAC, fluid dynamics, refrigeration, VDE electrical sizing, and drive trains.

---

## 🛠️ Core Base Modules

The root of `Modules/` provides foundational utilities designed for zero-dependency, everyday PureBasic development:

### 🚀 Master Include & Framework Foundations
* **`PbFw_Main_Inculde.pbi`** — Central entry point for including core framework modules cleanly.
* **`PbFw_Module_PbFw.pb`** — Core framework constants, version metadata, and shared environment helpers.
* **`PbFw_Module_Template.pb`** — Standardized module boilerplate template for creating new `PbFw` modules.
* **`PbFw_Module_VisualBasic.pb`** — Compatibility helpers and familiar functions easing migration from legacy Visual Basic codebases.

### 🔤 Strings, Parsing & Phonetics
* **`PbFw_Module_String.pb` — Extended string manipulation, formatting, splitting, and parsing utilities.
* **`PbFw_Module_FastString.pb`** — High-speed string manipulation.
* **`PbFw_Module_StringSSE.pb`** — SSE-accelerated string operations.
* **`PbFw_Module_NaturalSort.pb`** — Human-friendly alphanumeric sorting (e.g., `"Item 2"` before `"Item 10"`).
* **`PbFw_Module_Phonetics.pb` & `PbFw_Module_Metaphone3.pb`** — Phonetic indexing and fuzzy name/word matching (*Metaphone 3* algorithm).
* **`PbFw_Module_RPN.pb`** — **Reverse Polish Notation (RPN)** mathematical expression parser and stack evaluator.
* **`PbFw_Module_Roman.pb`** — Roman numeral conversion utilities.

### 🗃️ Data Structures, Buffers & File I/O
* **`PbFw_Module_Buffer.pb`** — Dynamic binary memory buffers and stream readers/writers.
* **`PbFw_Module_RingBuffer.pb`** — Lock-friendly circular FIFO buffers for streaming telemetry, audio, or serial/PLC data.
* **`PbFw_Module_SlotMap.pb`** — Generation-indexed associative container (`SlotMap`) providing $O(1)$ lookup with safe handle validation (preventing dangling references).
* **`PbFw_Module_Props.pb`** — Key-value property containers and configuration management.
* **`PbFw_Module_FileSystem.pb`** — Extended path handling, recursive directory scanning, and file system utilities.

### 🔢 Low-Level Types, Bitwise Ops & Hardware Acceleration
* **`PbFw_Module_Bit.pb` & `BSwapVar_Macro.pbi`** — Bit manipulation, flag testing, and endianness byte-swapping macros (`BSwap`).
* **`PbFw_Module_Integer.pb`, `PbFw_Module_Float.pb`, `PbFw_Module_IsNumeric.pb`** — Numeric validation and precision helpers.
* **`PbFw_ASM_Macros.pbi`** — Inline assembly helper macros for performance-critical routines.
* **`PbFw_Module_CPU.pb`** — CPU feature detection (SSE/AVX capabilities, core count, architecture info).
* **`Module_OpenCL.pb`** — Bindings and helpers for GPU/parallel compute via **OpenCL**.

### 🖥️ GUI, Gadgets, Colors & Multimedia
* **`PbFw_Module_GadgetEx.pb`** — Extended PureBasic gadget behaviors, custom events, and UI helpers.
* **`PbFw_Module_GEdit.pb`** — Graphical/interactive editor canvas and object manipulation helpers.
* **`PbFw_Module_RubberbandDrawing.pb`** — Interactive selection rectangles and rubberband drawing overlays.
* **`PbFw_Module_Menu.pb` & `PbFw_Module_MyToolBarStandard.pb`** — Simplified menu creation and extended toolbar management.
* **`PbFw_Module_FntMgr.pb`, `PbFw_Module_ImgMgr.pb`, `PbFw_Module_SndMgr.pb`** — Centralized resource managers for fonts, images, and sounds.
* **`PbFw_Module_COLOR.pb`, `PbFw_Module_VectorColor.pb`, `PbFw_Module_X11Colors.pb`** — Color space conversions (RGB/HSL/HSV), alpha blending, and standard X11 named color palettes.
* **`PbFw_Module_Win_Glyph.pb`** — Windows TrueType glyph and font rendering utilities.

### ⚙️ System, OS, Threading & Diagnostics
* **`PbFw_Module_System.pb` & `PbFw_Module_OperatingSystem.pb`** — OS version detection, environment queries, and system-level helpers.
* **`PbFw_Module_Windows.pb`** — Windows-specific API wrappers and desktop integration helpers.
* **`PbFw_Module_LPT_Port.pb`** — Direct low-level parallel/LPT port I/O access for legacy hardware control.
* **`PbFw_Module_Thread.pb`** — Thread synchronization, worker management, and safe inter-thread communication.
* **`PbFw_Module_LOG.pb`, `PbFw_Module_Debug.pb`, `PbFw_Module_Exception.pb`** — Structured file/console logging, debugging aids, and exception/crash diagnostics.
* **`PbFw_Module_JulianDate.pb`** — Astronomical Julian Day number conversions and calendar date arithmetic.
* **`PbFw_Module_PX.pb`** — Purebasic Code Extention

### 🔧 PureBasic Tooling, Source Parsing & Code Generation
* **`PbFw_Module_PureBasic.pb`** — PureBasic language keywords, constants, and metadata helpers.
* **`PbFw_Module_PBSource.pb`** — Tokenizer and parser for analyzing PureBasic `.pb` / `.pbi` source files.
* **`PbFw_Module_PbCompiler.pb` & `PbFw_Module_PbSdk.pb`** — Automation interfaces for invoking the PureBasic compiler and interacting with the PB SDK.
* **`PbFw_Module_CodeCreation.pb` & `PbFw_Module_DbCodeCreation.pb`** — Automated PureBasic source code and database access layer generators.
