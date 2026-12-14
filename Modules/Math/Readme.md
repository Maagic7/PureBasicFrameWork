# 📐 3D CAD, Geometry & STEP/OpenCascade Subframework

This directory houses the **3D CAD, Solid Modeling & Geometric Data Exchange** subsystem of the PureBasic Framework (`PbFw`). Designed for **engineering tools, CAM/CNC preprocessors, 3D viewers, and industrial geometry automation**, 

---

## 📁 Subframework Architecture & Modules

The subframework is organized into four logical layers:


### 🧊 Solid Modeling, B-Rep & OpenCascade Kernel
* **`PbFw_Module_BRep3D.pb`** — **Boundary Representation (B-Rep)** topological structures (solids, shells, faces, edges, vertices) for exact analytical geometry handling.
* **`PbFw_Module_Mesh3D.pb`** — 3D surface mesh generation, triangulation, normal calculation, and vertex buffer management.

### 🛠️ CAD Utilities, Layers & Path Routing
* **`PbFw_Module_LAYER.pb`** — CAD layer management, visibility states, color coding, and entity grouping.
* **`PbFw_Module_ROUTf.pb` & `PbFw_Module_TRACKd.pb`** — 3D pipe/cable routing algorithms (`ROUTf`) and double-precision path/trajectory tracking (`TRACKd`) for kinematics, CNC toolpaths, or plant layout piping.

### 🖥️ 3D Engine Integration
* **`PbFw_Module_O3D.pb`** — Bridge module connecting CAD meshes and B-Rep shapes directly to **PureBasic's native OGRE 3D engine** for hardware-accelerated viewport rendering.

---

## 🎯 Typical Engineering Use Cases

* **STEP / IGES Inspection & Conversion:** Parse vendor STEP assemblies to extract bounding boxes, mounting points, or convert exact CAD solids into lightweight STL/OGRE meshes.
* **Parametric Part & Piping Generation:** Programmatically generate 3D machine parts, ducts, or cable routing tracks (`ROUTf` / `TRACKd`) from engineering calculations.
* **Custom 3D Viewers & Configurators:** Build standalone, zero-dependency 3D visualization tools using `O3D` and `Mesh3D` without requiring expensive CAD viewer licenses on the shop floor.

---

## 🛠️ Key Design Principles

* **Hybrid Native + Kernel Approach:** Combines pure, dependency-free PureBasic parsers (`STEP3D`, `IGES`, `STL`, `CSGf`) with optional **OpenCascade (OCCT)** bindings when full industrial B-Rep kernel operations are needed.
* **Precision-Matched Math:** Uses floating-point (`f`) for fast rendering/CSG meshes and double-precision (`d`) where exact path and trajectory accuracy (`TRACKd`) is required.
