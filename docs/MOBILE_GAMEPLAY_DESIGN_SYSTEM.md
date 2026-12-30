# Mobile Gameplay Design System

## Camera and navigation
- Landscape-only, third-person over-the-shoulder camera.
- Independent camera rig follows the player with exponential smoothing and a collision-aware spring arm.
- Drag on the right half of the screen to orbit; left thumb controls movement.
- Movement is camera-relative and analog, with a circular dead zone and normalized diagonal speed.

## Touch surfaces
- Left: 168 px translucent glass movement stick with a subtle dual rim and low-opacity thumb cap.
- Right: circular action surfaces with shared geometry, typography, pressed state, and restrained silver highlights.
- Attack is the primary large action; jump, dodge, sprint, Qi and interaction are secondary actions.
- Every touch surface owns its finger index so movement, camera look and actions can happen simultaneously.
- HUD uses a dark glass panel, fine silver border, compact status hierarchy and a minimal health track.

## Visual tokens
- Glass base: `#080D14` at 12–54% opacity depending on hierarchy.
- Silver rim: `#D6E1EC` at 24–68% opacity.
- Primary text: `#E9EFF5`; secondary text: `#AEB9C5`.
- No rectangular combat buttons, heavy frames, neon bloom or opaque joystick puck.

## Locomotion
- CharacterBody3D capsule remains the gameplay collision source.
- Camera-relative acceleration, braking, air steering, jump buffering and coyote time are retained.
- Rig motion responds to horizontal velocity, sprint state and grounded state: stride, counter-swing, forward momentum lean, lateral lean, knee flex and impact bob.
- Terrain3D streaming is backed by a lightweight deterministic collision mesh to prevent transient foot-through-ground failures.

## Mobile performance budget
- 60 FPS target with 60 Hz physics.
- GL Compatibility renderer for broad Android support.
- No full-screen glow pass; shorter shadow distance; reduced alpha-overdraw foliage and grass.
- Recast navigation is not baked over the whole world at boot when no NavigationAgent3D is active.
- Voxel underground LOD and viewer distance are bounded for phone-class hardware.
- Dynamic world lighting/weather material updates are throttled to 8 Hz.
