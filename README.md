# Shift Terakhir — Godot 4 Edition (iOS + Desktop)

Game 3D *first-person psychological horror* bergaya **Fears to Fathom** yang dibangun ulang penuh di **Godot 4.7.2 (Mobile / Metal Native Renderer)** dengan tekstur foto-realistis PBR (Normal + Roughness), karakter `.glb` beranimasi, volumetric flashlight beam, post-processing VHS/CRT, kontrol FPS halus berinersia, audio horor 3D Spatial + Room Reverb, serta kontrol sentuh iPhone/iOS.

## Fitur Utama
- **Episode 1 — *Jaya Mart 24 Jam* (01:15 WIB):** Minimarket pinggir jalan hujan deras, rak produk lokal Indonesia realistis, restock gudang, buang sampah luar + motor plat dilakban, 2 pelanggan + penyusup berjaket gelap, **Monitor CCTV 4-Channel live 3D**, blackout + senter volumetric, 4 spot sembunyi, tahan napas, dan patroli polisi.
- **Episode 2 — *Kamar 304 — Kostan Lantai 2* (23:40 WIB):** Kamar kost, kamar mandi, balkon hujan, koridor 301–304, **Lubang Intip (Peephole) live 3D**, ketukan & gagang pintu dicoba, blackout, 3 spot sembunyi, dan ending/checkpoint.

## Menjalankan di Windows
```powershell
godot --path .
```

## Build `.ipa` iOS Otomatis
Setiap push ke branch `main` menjalankan workflow macOS [`.github/workflows/build-ios-ipa.yml`](.github/workflows/build-ios-ipa.yml) yang menghasilkan artifact **`ShiftTerakhir-Godot-iOS-IPA`** (`ShiftTerakhir-Godot-unsigned.ipa`) untuk di-sideload via **Sideloadly / AltStore / SideStore**.
