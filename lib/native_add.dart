import 'dart:ffi';
import 'dart:io';

// ── Type definitions ──────────────────────────────
typedef NativeAddFunc = Int32 Function(Int32 a, Int32 b);
typedef DartAddFunc   = int  Function(int  a, int  b);

// ── Load the library ──────────────────────────────
DynamicLibrary _openLib() {
  if (Platform.isAndroid) return DynamicLibrary.open('libnative_add.so');
  if (Platform.isIOS)     return DynamicLibrary.process(); // statically linked
  if (Platform.isMacOS)   return DynamicLibrary.open('libnative_add.dylib');
  if (Platform.isWindows) return DynamicLibrary.open('native_add.dll');
  throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
}

// ── Lookup and bind ───────────────────────────────
final _lib = _openLib();

final DartAddFunc nativeAdd = _lib
    .lookupFunction<NativeAddFunc, DartAddFunc>('native_add');
