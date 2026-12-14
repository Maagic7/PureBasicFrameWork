# 🎨 Image Manipulation, 2D/OpenGL Drawing & Surface Gridding

This directory houses the **Image Processing, Interchangeable 2D Rendering & Scientific Surface Interpolation** subsystem of the PureBasic Framework (`PbFw`). Designed for **fast pixel manipulation, zoomable 2D technical graphics, and scientific data visualization**, it unifies direct image processing, dual-backend 2D drawing (`VDraw` / `glDraw`), spline curves, and classic geostatistical surface gridding algorithms in native PureBasic.

---

## 📁 Subframework Architecture & Modules

### 🖼️ Image Manipulation & Spectral Processing
* **`PbFw_Module_Image.pb`** — Core image manipulation toolkit for fast direct-memory pixel access, filtering, color space operations, blending, and bitmap transformations.
* **`PbFw_Module_ImageFFT.pb`** — **2D Fast Fourier Transform (FFT)** for images, supporting frequency-domain filtering, magnitude/phase spectrum analysis, and periodic pattern processing.

### ✏️ Interchangeable 2D Drawing Backends (`VDraw` & `glDraw`)
* **`PbFw_Module_VDraw.pb`** — Resolution-independent 2D vector drawing engine built on PureBasic's native 2D vector library.
* **`PbFw_Module_glDraw.pb`** — Hardware-accelerated **OpenGL 2D drawing backend**.
  > **💡 Drop-In Backend Compatibility:** `VDraw` and `glDraw` share **identical procedure signatures and API conventions**. You can write your 2D drawing logic once and switch seamlessly between CPU-based vector rendering (`VDraw`) and hardware-accelerated OpenGL rendering (`glDraw`) without rewriting your drawing code.
* **`PbFw_Module_OpenGL.pb`** — Low-level OpenGL context management, viewport setup, and helper routines powering `glDraw` and 3D scenes.
* **`PbFw_Module_SVG.pb`** — Native **Scalable Vector Graphics (`.svg`)** parser and exporter for saving 2D vector drawings and contour plots cleanly.

### 📈 Curves, Surface Gridding & Contouring
* **`PbFw_Module_Spline.pb`** — Parametric curve interpolation (Cubic Splines, Bezier, B-Splines) for smooth 2D path and profile generation.
* **`PbFw_Module_SurFit.pb`** — **2D Surface Fitting, Gridding & Contouring Suite** (ported from classic Visual Basic engineering routines). Reconstructs continuous grids and isolines from scattered $(x, y, z)$ measurement points using proven numerical algorithms:
  * **`Gradient2D`** — Finite-difference gradient calculation across 2D scalar fields.
  * **`QSHEP2`** — Quadratic Shepard scattered-data interpolation (*ACM Collected Algorithms No. 660*).
  * **`KTB2D`** — 2D Ordinary/Simple Kriging for geostatistical gridding (*based on GSLIB — Geostatistical Software Library*).
  * **`CONREC`** — 2D contouring / isoline extraction algorithm (*Paul Bourke, 1987*).

---

## 🎯 Typical Engineering & Visualization Use Cases

* **Fast Image Processing & FFT Analysis:** Manipulate bitmaps directly in memory (`Image`) or inspect frequency spectra and phase components (`ImageFFT`).
* **Scalable 2D Viewports with Flexible Rendering:** Develop CAD previews, schematics, or live measurement plots using unified 2D drawing calls—prototyping with `VDraw` and switching to `glDraw` when high frame rates are needed.
* **Measurement Field Interpolation & Isolines:** Turn scattered sensor readings (e.g., temperature fields, pressure distributions, terrain/surface scans) into smooth grids (`QSHEP2`, `KTB2D`), compute gradients (`Gradient2D`), and render contour lines (`CONREC`) exported as `SVG`.
