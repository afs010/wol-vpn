#!/usr/bin/env bash
set -Eeuo pipefail

# ============================================================
# WOL VPN - Compilación Android completa
# Basado en el script de build del proyecto weift
# ============================================================

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

cd "$PROJECT_DIR"

echo
echo "=========================================="
echo "       WOL VPN - BUILD ANDROID"
echo "=========================================="

# ------------------------------------------------------------
# 1. Configurar entorno
# ------------------------------------------------------------

echo
echo "==> Configurando entorno..."

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"

export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/30.0.16248370}"
export ANDROID_NDK_ROOT="$ANDROID_NDK_HOME"
export NDK_HOME="$ANDROID_NDK_HOME"

if [[ -d /usr/lib/jvm/temurin-21-jdk ]]; then
    export JAVA_HOME="$(readlink -f /usr/lib/jvm/temurin-21-jdk)"
else
    export JAVA_HOME="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}"
fi

export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"

hash -r

# ------------------------------------------------------------
# 2. Comprobar dependencias
# ------------------------------------------------------------

echo
echo "==> Comprobando dependencias..."

for herramienta in cargo rustc dx python3 java; do
    if ! command -v "$herramienta" >/dev/null 2>&1; then
        echo "ERROR: No se encuentra $herramienta." >&2
        exit 1
    fi
done

if [[ ! -d "$ANDROID_HOME" ]]; then
    echo "ERROR: No se encuentra Android SDK: $ANDROID_HOME" >&2
    exit 1
fi

if [[ ! -d "$NDK_HOME" ]]; then
    echo "ERROR: No se encuentra Android NDK: $NDK_HOME" >&2
    exit 1
fi

if [[ ! -x "$JAVA_HOME/bin/java" ]]; then
    echo "ERROR: No se encuentra Java: $JAVA_HOME" >&2
    exit 1
fi

echo "Java:"
java -version

echo
echo "Rust:"
rustc --version

echo
echo "Dioxus:"
dx --version

# ------------------------------------------------------------
# 3. Configurar compilador Android
# ------------------------------------------------------------

echo
echo "==> Configurando compilador Android..."

export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang"
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang"

export CC_aarch64_linux_android="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang"
export AR_aarch64_linux_android="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ar"

export CC_x86_64_linux_android="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang"
export AR_x86_64_linux_android="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ar"

# ------------------------------------------------------------
# 4. Cargo build ARM64
# ------------------------------------------------------------

echo
echo "==> Ejecutando cargo build ARM64..."

cargo build \
    --profile release \
    --target aarch64-linux-android \
    --verbose \
    --bin wol-app \
    2>&1 | tee cargo-android-arm64.log

# ------------------------------------------------------------
# 5. Dioxus build ARM64 (móviles reales)
# ------------------------------------------------------------

echo
echo "==> Compilando Dioxus Android ARM64..."

# Limpia librerías nativas de compilaciones anteriores (evita ABIs obsoletas)
rm -rf "$PROJECT_DIR/target/dx/wol-app/release/android/app/app/src/main/jniLibs"

dx build \
    --platform android \
    --target aarch64-linux-android \
    --release \
    --verbose

# ------------------------------------------------------------
# 7. Preparar proyecto Android
# ------------------------------------------------------------

echo
echo "==> Preparando proyecto Android..."

ANDROID_PROJECT="$PROJECT_DIR/target/dx/wol-app/release/android/app"

if [[ ! -d "$ANDROID_PROJECT" ]]; then
    echo "ERROR: No se encuentra el proyecto Android generado: $ANDROID_PROJECT" >&2
    exit 1
fi

printf 'sdk.dir=%s\n' "$ANDROID_HOME" > "$ANDROID_PROJECT/local.properties"

python3 "$PROJECT_DIR/scripts/prepare-android.py" "$ANDROID_PROJECT"

# ------------------------------------------------------------
# 8. Generar APK Debug
# ------------------------------------------------------------

echo
echo "==> Generando APK Debug..."

cd "$ANDROID_PROJECT"

chmod +x gradlew

./gradlew --no-daemon assembleDebug

APK="$ANDROID_PROJECT/app/build/outputs/apk/debug/app-debug.apk"

if [[ ! -f "$APK" ]]; then
    echo "ERROR: No se ha generado la APK." >&2
    exit 1
fi

# ------------------------------------------------------------
# 9. Resultado
# ------------------------------------------------------------

echo
echo "=========================================="
echo "       COMPILACIÓN COMPLETADA"
echo "=========================================="

echo
echo "APK generada:"
echo "$APK"

echo
echo "Arquitectura compilada:"
echo "- ARM64 (arm64-v8a)"

echo
echo "Para instalarla manualmente:"
echo "adb install -r \"$APK\""

echo
echo "=========================================="
