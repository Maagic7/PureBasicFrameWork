# 🧮 High-Performance Mathematics, Linear Algebra & Computational Geometry

This directory houses the **Core Mathematics, Linear Algebra & Computational Geometry** subsystem of the PureBasic Framework (`PbFw`). It serves as the foundational mathematical engine powering the **3D CAD**, **Automation & Industrial Physics**, and **Signal-Theoretic AI** subframeworks.

### Why This Subframework Exists
Engineering simulations, 3D geometry processing, and neural network evaluations require fast, deterministic, and precision-matched mathematical primitives. Instead of repeatedly rewriting vector operations, matrix transformations, or triangulation algorithms, this subsystem provides a unified, zero-dependency math library—featuring both standard PureBasic implementations and **C-backend SIMD (AVX/SSE) optimizations** for maximum throughput.

---

## 📁 Subframework Architecture & Modules

The subframework is organized into four functional groups:

### ⚡ SIMD / C-Backend Acceleration & Vector Macros
* **`PbFw_HeaderSection_C_AvxSse_Vector.pbi`** — Hardware-accelerated C-backend intrinsics utilizing **AVX / SSE SIMD instructions** for high-speed vectorized math.
* **`PbFw_HeaderSection_C_universal_Vector.pbi`** — Portable C-backend vector header definitions for cross-platform compilation without hardware-specific assembly constraints.
* **`PbFw_PB_VectorMacros.pbi`** — Zero-overhead inline PureBasic macros for fast component-wise vector arithmetic (`+`, `-`, dot/cross products, normalization).

### 📐 Vectors & Transformation Matrices (`f` / `d` / `w`)
* **`PbFw_Module_VECf.pb` & `PbFw_Module_VECd.pb`** — Lightweight 2D/3D/4D vector operations in single-precision float (`f`) and double-precision (`d`).
* **`PbFw_Module_VECTORf.pb`, `PbFw_Module_VECTORd.pb`, `PbFw_Module_VECTORw.pb`** — Dynamic vector arrays, bulk buffer operations, and multi-precision (`float`, `double`, `word`) vector utilities.
* **`PbFw_Module_M2Df.pb` & `PbFw_Module_M2Dd.pb`** — 2D transformation matrices (translation, rotation, scaling, affine transforms) in single (`f`) and double (`d`) precision.
* **`PbFw_Module_M3Dd.pb`** — Double-precision 3D transformation matrices, coordinate frame conversions, and spatial projections.

### 🔺 Computational Geometry & Spatial Indexing
* **`PbFw_Module_BVH3D.pb`** — **Bounding Volume Hierarchy (BVH)** 3D spatial tree for fast raycasting, collision detection, and nearest-neighbor queries on complex 3D meshes.
* **`PbFw_Module_Delaunay.pb`** — **Delaunay Triangulation** routines for generating well-shaped triangle meshes from unstructured point clouds.
* **`PbFw_Module_CDT2D.pb`** — **Constrained Delaunay Triangulation (2D)** supporting fixed boundary edges, holes, and CAD polygon meshing.

### 🔢 General, Complex & Discrete Mathematics
* **`PbFw_Module_Math.pb`** — Core mathematical helpers, interpolation, clamping, numerical solvers, and statistical utilities.
* **`PbFw_Module_Complex.pb`** — Complex number arithmetic ($a + bi$, polar/cartesian conversions, phase/magnitude operations) supporting signal processing and IQC wave neurons.
* **`PbFw_Module_Prime.pb`** — Prime number generation, primality testing, and factorization helpers.
* **`PbFw_Module_Hash.pb`** — Fast non-cryptographic hashing routines for spatial grids, lookup tables, and data deduplication.

---

## 🛠️ Key Design Principles

* **Explicit Precision Suffixes (`f`, `d`):** Modules clearly distinguish between single-precision float (`f` for 3D rendering and fast graphics), double-precision (`d` for CAD geometry and physical simulations) arithmetic.
* **PureBasic 6.x C-Backend Ready:** Seamlessly leverages PureBasic's C-backend compiler with optional AVX/SSE vector headers for compute-heavy workloads.
* **Zero External Dependencies:** Everything compiles directly into standalone native binaries without external BLAS, LAPACK, or geometry libraries.
