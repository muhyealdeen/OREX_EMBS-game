---
name: procedural-threejs-amman
description: Guides creation of recognizable, lightweight procedural 3D models and CanvasTextures in Three.js for the Amman, Jordan endless runner (OREX hoodie character, Jordanian Coaster buses, and limestone buildings).
---

# Procedural Three.js Asset Rules

1. **No External `.glb` Dependencies:**
   - Build all models using grouped Three.js primitives (`BoxGeometry`, `CylinderGeometry`, `CapsuleGeometry`) so the game loads instantly with zero broken asset paths.
2. **OREX Hoodie Character:**
   - Generate a high-contrast `CanvasTexture` with bold **"OREX"** lettering/logo and map it to the **back face** of the character's torso mesh so it is always clearly visible from the third-person camera.
   - Animate running limbs (arms/legs swing) using sine waves tied to game speed, plus distinct squash/stretch poses for Jump and Duck.
3. **Jordanian Coaster Buses (باصات كوستر):**
   - Model as elongated white minibuses with rounded front windshields, dark side windows, and classic red/blue/green side stripes.
   - Use `CanvasTexture` on the front windshield header to render crisp Arabic destination plaques (e.g., `صويلح`, `وسط البلد`, `الجامعة الأردنية`).
4. **Amman Environment:**
   - Use warm, sunlit white/beige limestone palettes (`#EAE0D5`, `#D8CBB8`) for terraced buildings along both sides of the road, paired with a warm dusty-gold sky and fog (`THREE.FogExp2`) to hide chunk spawning.
5. **Object Pooling:**
   - Reuse road chunks, Coaster buses, and coin meshes instead of creating/destroying geometries every frame to keep garbage collection spikes at zero.