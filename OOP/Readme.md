# 🧩 Lightweight Object-Oriented Programming (OOP) in PureBasic

This directory provides a simple, clean, and native **Object-Oriented Programming (OOP) pattern** for the PureBasic Framework (`PbFw`).

### Why This Exists & How It Works
Out of the box, **PureBasic is a procedural language** and does not offer native `Class` keywords, constructors, or inheritance syntax. However, PureBasic natively supports two powerful features:
1. **`Interface`** (Virtual Method Tables / vTables for calling methods on an object pointer)
2. **`Module`** (Strict encapsulation of private procedures, data structures, and initialization logic)

By combining **Modules** (as class definitions) with **Interfaces** (as public object contracts), you can build a lightweight, and zero-overhead OOP architecture using 100% pure, standard PureBasic without external preprocessors or compiler hacks.

---

## 📁 Core Files

* **`PbFw_Class_OOP.pb`** — The core base class / root foundation of the OOP system. It provides fundamental object lifecycle management, shared base methods, reference/memory handling, and standard conventions inherited by derived classes.
* **`PbFw_Class_Template.pb`** — A ready-to-use **boilerplate template** for creating new classes. It demonstrates the exact structure required to define properties, private methods, constructors (`New`), destructors (`Free`), and interface mappings in a clean, standardized way.

*(Note: Other files in this directory—such as `PbFw_Class_GadgetBase.pb` or `PbFw_Class_StringGadget.pb`—are experimental prototypes exploring how native PureBasic UI gadgets can be wrapped into object-oriented classes.)*

---

## 🛠️ Key Design Principles

* **100% Native PureBasic:** Relies strictly on built-in `Interface`, `Structure`, and `Module` features—fully compatible with x86, x64, and the C-backend compiler.
* **Clean Encapsulation:** Internal object state (`Structure`) and helper routines remain hidden inside the module, exposing only the defined `Interface` methods to the outside world.
* **Copy-Paste Scaffolding:** Simply duplicate `PbFw_Class_Template.pb`, rename the module and interface, add your custom fields and methods, and your new class is ready to instantiate.
* **AI-Ready Blueprint:** Feed `PbFw_Class_Template.pb` as context to an AI assistant and let it automatically generate complete, pattern-compliant classes with all required vTable mappings and boilerplate code.