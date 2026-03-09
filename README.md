# Flutter FFI — Every Step Explained

---

## The Big Picture

Before diving in, here's what happens at a high level:

```
Your C code  →  compiled into a native library  →  Dart loads it at runtime  →  calls it directly
```

FFI is essentially a **bridge** that lets Dart speak to compiled C code without going through the Flutter engine's message system.

---

## Step 1: The C File (`native/native_add.c`)

```c
#include <stdint.h>

__attribute__((visibility("default"))) __attribute__((used))
int32_t native_add(int32_t a, int32_t b) {
    return a + b;
}
```

**Why `#include <stdint.h>`?**
This header gives you fixed-width integer types like `int32_t`. Without it, a plain `int` could be 16, 32, or 64 bits depending on the CPU architecture. `int32_t` guarantees exactly 32 bits on every platform — important when Dart's FFI needs to map types precisely.

**Why `__attribute__((visibility("default")))`?**
When a C file is compiled into a shared library (`.so`/`.dylib`), the linker can *hide* (strip) symbols it thinks are internal. This attribute explicitly marks the function as **public/exported**, so the dynamic linker can find it by name at runtime when Dart calls `lookupFunction`. Without this, you'd get a "symbol not found" error.

**Why `__attribute__((used))`?**
The compiler may optimize away functions it thinks are never called internally. This attribute tells the compiler "keep this function even if nothing inside this file calls it" — because Dart will call it externally.

**Why `int32_t` instead of `int`?**
Dart's FFI type `Int32` maps to exactly 32 bits. Using `int32_t` on the C side ensures both sides agree on the exact size. If they don't match, you get corrupted values.

---

## Step 2: Android — `CMakeLists.txt`

```cmake
cmake_minimum_required(VERSION 3.22.1)
project(native_add)

add_library(
  native_add
  SHARED
  ../../native/native_add.c
)
```

**What is CMake?**
CMake is a build system generator — it doesn't compile your code directly, but generates the actual build instructions (Ninja/Makefile) that the NDK then uses to compile your C code.

**`cmake_minimum_required(VERSION 3.22.1)`**
Declares the minimum CMake version needed. Android Gradle Plugin 8.x requires at least 3.18.1. We use 3.22.1 to match what's installed in the SDK. Using an older version causes the "CMake handshake failed" error.

**`project(native_add)`**
Names this CMake project. This is mostly metadata — it doesn't affect the library name.

**`add_library(...)`**
This is the core instruction. It tells CMake:
- `native_add` → name the output library `native_add` (produces `libnative_add.so` — Android always adds the `lib` prefix automatically)
- `SHARED` → build it as a shared library (`.so`) that can be loaded at runtime, as opposed to `STATIC` which would bake it into the app at compile time
- `../../native/native_add.c` → the path to the source file, relative to where `CMakeLists.txt` lives (`android/app/`), so `../..` goes up to the project root

---

## Step 3: Android — `build.gradle.kts`

```kotlin
android {
    ndkVersion = "28.2.13676358"

    defaultConfig {
        ndk {
            abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")
        }
    }

    externalNativeBuild {
        cmake {
            path = file("CMakeLists.txt")
            version = "3.22.1"
        }
    }
}
```

**What is the NDK?**
The Android NDK (Native Development Kit) is a toolset that lets you compile C/C++ code for Android. It includes a cross-compiler (Clang) that targets Android's CPU architectures. Without it, you cannot compile C code for Android.

**`ndkVersion`**
Pins the exact NDK version to use. If you don't pin it, Gradle picks a default that might not match what's installed, causing version mismatch errors. Always match this to what you have installed in your SDK.

**`abiFilters`**
Android devices run on different CPU architectures:
- `arm64-v8a` → modern 64-bit ARM phones (most phones today)
- `armeabi-v7a` → older 32-bit ARM phones
- `x86_64` → Android emulators on your Mac

Without `abiFilters`, the NDK compiles for all architectures, which increases build time and APK size. This list tells it to only compile for these three.

**`externalNativeBuild`**
This block tells Gradle: "there is a C/C++ build system involved." Without it, Gradle has no idea your project has native code.

**`path = file("CMakeLists.txt")`**
Points Gradle to the CMakeLists.txt file. Gradle passes this to CMake at build time. Note: in Kotlin DSL (`.kts` files), you must use `= file(...)` — not just a bare string like Groovy DSL allows.

**`version = "3.22.1"`**
Tells Gradle which specific CMake version to use from the SDK. Must match an installed version.

---

## Step 4: iOS — Adding the C file to Xcode

On iOS, instead of a separate build script, we add `native_add.c` directly to Xcode's **Compile Sources** build phase.

**What does "Compile Sources" mean?**
Xcode's build process is divided into phases. "Compile Sources" is the phase where all source files (`.swift`, `.m`, `.c`, etc.) get compiled into object files. By adding our `.c` file here, Xcode compiles it using its own Clang compiler as part of the normal iOS build — no extra scripts needed.

**Why `DynamicLibrary.process()` on iOS?**
On Android, our C code lives in a separate `.so` file that gets loaded at runtime — hence `DynamicLibrary.open('libnative_add.so')`.

On iOS, because we added the `.c` file directly into the Runner target, it gets compiled **into the app binary itself** — the same executable as all the Swift code. `DynamicLibrary.process()` tells Dart: "look for the symbol in the currently running process" rather than in a separate file. This is called **static linking**.

---

## Step 5: Dart FFI Bindings (`lib/native_add.dart`)

### Part A — Type Definitions

```dart
typedef NativeAddFunc = Int32 Function(Int32 a, Int32 b);
typedef DartAddFunc   = int  Function(int  a, int  b);
```

FFI requires **two** typedefs for every function:

The **Native typedef** uses FFI types (`Int32`, `Float`, `Pointer`, etc.) that map to exact C types. This is how Dart understands what the C function looks like in memory.

The **Dart typedef** uses regular Dart types (`int`, `double`, etc.) — this is the signature you actually call in your Dart code.

Dart uses both together to automatically convert between the two worlds when you call the function.

| C type | FFI (Native) type | Dart type |
|---|---|---|
| `int32_t` | `Int32` | `int` |
| `int64_t` | `Int64` | `int` |
| `float` | `Float` | `double` |
| `double` | `Double` | `double` |
| `char*` | `Pointer<Utf8>` | `String` (with conversion) |

### Part B — Loading the Library

```dart
DynamicLibrary _openLib() {
  if (Platform.isAndroid) return DynamicLibrary.open('libnative_add.so');
  if (Platform.isIOS)     return DynamicLibrary.process();
  ...
}
```

`DynamicLibrary` represents a loaded native library. It's how Dart gets a handle to the compiled C code.

`DynamicLibrary.open(name)` tells the OS dynamic linker: "find and load this shared library file." On Android, the OS knows to look inside the APK's `lib/` folder for `.so` files.

`DynamicLibrary.process()` says: "look in the current process's memory space." Used on iOS because the C code is baked into the app binary, not a separate file.

### Part C — Looking Up the Function

```dart
final DartAddFunc nativeAdd = _lib
    .lookupFunction<NativeAddFunc, DartAddFunc>('native_add');
```

`lookupFunction` does three things:
1. Searches the loaded library for a symbol named `'native_add'` (must match exactly what you exported in C)
2. Reads its memory address
3. Wraps it in a Dart function using the two typedefs, so Dart can call it safely

After this, `nativeAdd` is just a regular Dart function you can call anywhere — Dart handles all the type conversion automatically.

### Part D — Calling It

```dart
final result = nativeAdd(3, 7);  // synchronous, no await needed
```

This is a **direct call** — Dart converts `int` → `Int32`, jumps to the C function's memory address, executes it, converts the `Int32` result back to Dart `int`, and returns. No message passing, no async overhead — just a function call.

---

## The Full Flow Visualized

```
flutter run
    │
    ├─ Android Build ──► NDK + CMake compile native_add.c
    │                        └─► libnative_add.so packaged inside APK
    │
    └─ iOS Build ──────► Xcode compiles native_add.c into app binary
    
At App Runtime:
    │
    ├─ DynamicLibrary.open()  ──► OS loads libnative_add.so into memory (Android)
    │  DynamicLibrary.process() ► finds symbols in current process (iOS)
    │
    ├─ lookupFunction()  ──────► finds 'native_add' symbol, wraps it
    │
    └─ nativeAdd(3, 7)  ───────► direct C call → returns 10
```