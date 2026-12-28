#!/usr/bin/env python3
"""Prepara el proyecto Android generado por Dioxus para WoL VPN.

Basado en el script de preparación del proyecto weift:
- Instala el icono (normal y adaptativo) desde app/assets/icon.png
  e app/assets/icon_foreground.png.
- Cambia el namespace/applicationId, versión y nombre de la app.
- Ajusta el icono y el nombre en el AndroidManifest.
"""
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


ANDROID_NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID_NS)

PACKAGE = "com.afarfandev.wolvpn"
APP_NAME = "WoL VPN"
VERSION_CODE = "2"
VERSION_NAME = "0.2.0"
ICON_BACKGROUND = "#0b080f"


def attr(name: str) -> str:
    return f"{{{ANDROID_NS}}}{name}"


def main() -> None:
    project = Path(sys.argv[1]).resolve()
    mobile_dir = Path(__file__).resolve().parents[1]
    assets_dir = mobile_dir / "assets"
    icon_source = assets_dir / "icon.png"
    foreground_source = assets_dir / "icon_foreground.png"

    # ------------------------------------------------------------
    # 1. Iconos de la app
    # ------------------------------------------------------------
    icon_dir = project / "app/src/main/res/mipmap-nodpi"
    icon_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(icon_source, icon_dir / "wol_icon.png")

    foreground_dir = project / "app/src/main/res/drawable-nodpi"
    foreground_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(foreground_source, foreground_dir / "wol_icon_foreground.png")

    adaptive_icon_dir = project / "app/src/main/res/mipmap-anydpi-v26"
    adaptive_icon_dir.mkdir(parents=True, exist_ok=True)
    (adaptive_icon_dir / "wol_icon.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/wol_icon_background" />
    <foreground android:drawable="@drawable/wol_icon_foreground" />
</adaptive-icon>
""",
        encoding="utf-8",
    )

    values_dir = project / "app/src/main/res/values"
    values_dir.mkdir(parents=True, exist_ok=True)
    (values_dir / "wol_icon.xml").write_text(
        f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="wol_icon_background">{ICON_BACKGROUND}</color>
</resources>
""",
        encoding="utf-8",
    )

    # ------------------------------------------------------------
    # 2. Nombre de la app
    # ------------------------------------------------------------
    strings_path = values_dir / "strings.xml"
    if strings_path.exists():
        strings_source = strings_path.read_text(encoding="utf-8")
        strings_source = strings_source.replace(
            '<string name="app_name">WolApp</string>',
            f'<string name="app_name">{APP_NAME}</string>',
        )
        strings_path.write_text(strings_source, encoding="utf-8")

    # ------------------------------------------------------------
    # 3. Gradle: paquete y versión
    # ------------------------------------------------------------
    gradle_path = project / "app/build.gradle.kts"
    gradle_source = gradle_path.read_text(encoding="utf-8")
    gradle_source = gradle_source.replace(
        'namespace="com.example.WolApp"', f'namespace="{PACKAGE}"'
    )
    gradle_source = gradle_source.replace(
        'namespace = "com.example.WolApp"', f'namespace = "{PACKAGE}"'
    )
    gradle_source = gradle_source.replace(
        'applicationId = "com.example.WolApp"', f'applicationId = "{PACKAGE}"'
    )
    gradle_source = gradle_source.replace(
        "versionCode = 1", f"versionCode = {VERSION_CODE}"
    )
    gradle_source = gradle_source.replace(
        'versionName = "0.1.0"', f'versionName = "{VERSION_NAME}"'
    )
    gradle_path.write_text(gradle_source, encoding="utf-8")

    # ------------------------------------------------------------
    # 4. MainActivity: BuildConfig del nuevo paquete
    # ------------------------------------------------------------
    kotlin_dir = project / "app/src/main/kotlin/dev/dioxus/main"
    activity_path = kotlin_dir / "MainActivity.kt"
    if activity_path.exists():
        activity_source = activity_path.read_text(encoding="utf-8")
        activity_source = activity_source.replace(
            "com.example.WolApp.BuildConfig", f"{PACKAGE}.BuildConfig"
        )
        activity_source = activity_source.replace(
            "package dev.dioxus.main", "package dev.dioxus.main", 1
        )
        activity_path.write_text(activity_source, encoding="utf-8")

    for kt_file in kotlin_dir.glob("*.kt"):
        source = kt_file.read_text(encoding="utf-8")
        if "com.example.WolApp" in source:
            kt_file.write_text(
                source.replace("com.example.WolApp", PACKAGE), encoding="utf-8"
            )

    # ------------------------------------------------------------
    # 5. AndroidManifest: icono y nombre
    # ------------------------------------------------------------
    manifest_path = project / "app/src/main/AndroidManifest.xml"
    tree = ET.parse(manifest_path)
    manifest = tree.getroot()

    app = manifest.find("application")
    if app is None:
        raise RuntimeError(f"No <application> element in {manifest_path}")

    app.set(attr("icon"), "@mipmap/wol_icon")
    app.set(attr("roundIcon"), "@mipmap/wol_icon")
    app.set(attr("label"), "@string/app_name")

    tree.write(manifest_path, encoding="utf-8", xml_declaration=True)

    print(f"Proyecto Android preparado: {project}")
    print(f"  Paquete: {PACKAGE}")
    print(f"  Versión: {VERSION_NAME} ({VERSION_CODE})")
    print(f"  Icono:   {icon_source}")


if __name__ == "__main__":
    main()
