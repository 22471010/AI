# Neon Range

A compact first-person 3D sci-fi scanning arena built with Godot 4.8. The Android target is a landscape ARM64 APK using the GL Compatibility renderer.

## Gameplay

- Real-time 3D first-person camera and movement.
- Mobile touch movement on the left side of the screen.
- Mobile right-side drag for camera look.
- On-screen **SCAN** and **JUMP** controls.
- Desktop test controls: WASD, mouse look, Space to jump, E to scan, Escape to release the mouse.
- Floating holographic data nodes can be scanned through the center reticle for points.
- Procedurally assembled arena with a metallic floor, grid lighting, perimeter structures, pillars, emissive trim, ambient lighting and floating targets.

This is a non-realistic arcade training environment. It does not depict real-world weapons or real-world combat.

## Android build

Pushing to main or manually starting the workflow named **Build Neon Range Android APK** in GitHub Actions exports the file at build/NeonRange.apk.

The workflow checks that the APK exists, tests the ZIP container, prints its SHA-256 hash, checks Android package metadata, and uploads the APK as the Neon-Range-Android-APK artifact.

The APK is a CI debug-signed build intended for direct device testing. It is not a Play Store release build.

## Build environment

- Godot 4.8 stable
- Android SDK and Java 17
- ARM64 (arm64-v8a)
- Godot GL Compatibility renderer

## Important verification boundary

A successful GitHub Actions export proves that the project was imported and packaged by the selected Godot toolchain and that the resulting APK passed the workflow's file/package checks. It does not replace installing and testing the APK on a physical Android device.
