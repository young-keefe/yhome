# Android NDK / "Clang could not be found" (this machine)

If you see:

```text
Target dart_build failed: Error: Android NDK Clang could not be found.
```

**1. Use `ndk.dir` in `local.properties` (already set)**  
`local.properties` should contain:

- `sdk.dir=...`
- `ndk.dir=<sdk.dir>/ndk/28.2.13676358`  
  Example: `ndk.dir=/Users/lakshmana/projects/android_sdk/ndk/28.2.13676358`

**2. If it still fails, set NDK in the environment before building**

```bash
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/28.2.13676358"
# or, if you use a custom SDK path:
export ANDROID_NDK_HOME="/Users/lakshmana/projects/android_sdk/ndk/28.2.13676358"

flutter clean
flutter build apk
```

**3. Confirm Clang is present**

```bash
ls "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/"*/bin/clang
```

**4. Other machine**  
The other machine likely has `ANDROID_NDK_HOME` set or an NDK path that Flutter picks up automatically. This file and `ndk.dir` in `local.properties` are only for fixing this setup.
