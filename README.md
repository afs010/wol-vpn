# WoL por VPN

móvil -> VPN -> SSH (servidor en tu LAN) -> `wakeonlan <MAC>` -> magic packet -> PC

## Servidor (misma red que el PC)
Solo necesitas un servidor SSH (OpenSSH) en la máquina de tu LAN con `wakeonlan` instalado:

    sudo apt install wakeonlan openssh-server

La app se conecta por SSH (IP dentro de la VPN, puerto, usuario y contraseña) y ejecuta `wakeonlan <MAC>`.
No hace falta abrir ningún puerto extra en el router: usa el SSH que ya tengas en la VPN.

## App (Android)
Necesitas Android Studio con SDK y NDK (y `dioxus-cli` 0.7.x).

    rustup target add aarch64-linux-android
    cd app
    ./scripts/build-android.sh

El script (adaptado del proyecto weift) compila ARM64 (arm64-v8a), ejecuta
`scripts/prepare-android.py` (que aplica el icono de `app/assets/`, generado a
partir del logo de la raíz, el nombre "WoL VPN", el paquete y la versión) y
genera la APK con Gradle en:

    app/target/dx/wol-app/release/android/app/app/build/outputs/apk/debug/app-debug.apk

Para desarrollo también puedes usar:

    dx serve --platform android --device

En la app rellena:
- Servidor SSH: IP del servidor dentro de la VPN (p. ej. `10.8.0.1`)
- Puerto SSH: normalmente `22`
- Usuario y contraseña SSH
- MAC del PC que quieres despertar

Al pulsar "Encender" envía la orden SSH `wakeonlan <MAC>` y el servidor manda el magic packet a la LAN.

## PC
Activa Wake on LAN en la BIOS y en la tarjeta de red (Linux: ethtool -s INTERFAZ wol g). Usa cable.
