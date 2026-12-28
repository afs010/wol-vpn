# WoL por VPN

móvil -> VPN -> SSH (servidor en tu LAN) -> `wakeonlan <MAC>` -> magic packet -> PC

## Servidor (misma red que el PC)
Solo necesitas un servidor SSH (OpenSSH) en la máquina de tu LAN con `wakeonlan` instalado:

    sudo apt install wakeonlan openssh-server

La app se conecta por SSH (IP dentro de la VPN, puerto, usuario y contraseña) y ejecuta `wakeonlan <MAC>`.
No hace falta abrir ningún puerto extra en el router: usa el SSH que ya tengas en la VPN.

## App (Android)
Necesitas Android Studio con SDK y NDK.

    cargo install dioxus-cli
    rustup target add aarch64-linux-android
    cd app
    dx serve --platform android --device

En la app rellena:
- Servidor SSH: IP del servidor dentro de la VPN (p. ej. `10.8.0.1`)
- Puerto SSH: normalmente `22`
- Usuario y contraseña SSH
- MAC del PC que quieres despertar

Al pulsar "Encender" envía la orden SSH `wakeonlan <MAC>` y el servidor manda el magic packet a la LAN.

## PC
Activa Wake on LAN en la BIOS y en la tarjeta de red (Linux: ethtool -s INTERFAZ wol g). Usa cable.
