# 🌊 Signal-Theoretic AI & Neural Network Proof-of-Concept (`Modules/AI`)

> **⚠️ Status: Experimental Proof-of-Concept (PoC)**
> The modules in this directory are currently an early-stage **Proof-of-Concept** implementing signal-theoretic neural network mechanics in native PureBasic.
>
> For the full theoretical paper, mathematical derivations, and interactive browser benchmarks, please see the dedicated repository:
> 👉 **[Maagic7/IQC-Spectral-AI — Signal-Theoretic Neurons: Inphase-Quadrature-Chirp (IQC / former AFPB)](https://github.com/Maagic7/IQC-Spectral-AI)**

---

## 🧠 Core Concept: Why Signal-Theoretic Neurons?

Classical Artificial Neural Networks (such as standard scalar MLPs) entangle signal energy, frequency, and spatial alignment inside unstructured scalar weights ($y = \sigma(W \cdot x + b)$). This leads to well-known bottlenecks like **Spectral Bias** (slow convergence on high-frequency patterns), loss of phase continuity across layers, and opaque black-box behavior.

This subsystem explores an alternative approach grounded in **RF engineering and wave physics**:
* **Explicit Wave Parameterization (IQC):** Instead of scalar step functions, neurons act as tunable wave oscillators decoupling **Operating directly in complex space - **Inphase / Quadrature / Chirp (IQC).
* **Fast Spectral Locking:** Because frequency drift and phase are explicit trainable parameters, networks lock onto periodic, high-frequency, and chirp-like signals in a fraction of the training cycles and parameters required by standard MLPs.
* **Runtime Equalizer Interpretability:** Individual spectral channels can be inspected and adjusted live at runtime (e.g., scaling channel amplitudes without distorting phase geometry).

---

## 📁 Modules Overview

* **`PbFw_Module_AICore.pb`** — Shared mathematical primitives and core data structures for the AI proof-of-concept.
* **`PbFw_Module_MLP.pb`** — Classical scalar **Multi-Layer Perceptron (MLP)** implementation used as a baseline reference for benchmarking convergence speed and parameter efficiency.
* **`PbFw_Module_IQC.pb`** — Core implementation of **Inphase-Quadrature-Chirp (IQC)** signal-theoretic wave neurons (formerly AFPB).
* **`PbfW_Module_IQCML.pb`** — Multi-layer architecture and training routines combining IQC wave neurons into deep spectral networks.

---

## 🛠️ Design Goals in PureBasic

* **100% Native & Dependency-Free:** Pure PureBasic implementation with zero external ML libraries, Python runtimes, or C++ frameworks required.
* **Fast CPU Execution:** Lightweight array/matrix math optimized for rapid prototyping and direct benchmark comparisons between scalar MLPs and IQC wave networks.
