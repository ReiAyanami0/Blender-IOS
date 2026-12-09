# Patches

Fixes applied to the Blender iOS source before it is built. Each fix is a
`git diff` saved as `NN-what-it-fixes.patch`; the build applies them in name
order and stops if one no longer applies.

- `01-memory-log-in-files-app.patch`: writes the app's memory use and the limit iOS
  gives it to `Blender-memory.txt`, in the app's folder of the Files app, when Blender
  starts and when iOS warns it about memory. It shows whether the higher memory limit is
  on, and how close a scene came to it.
- `02-keep-shader-cache-on-memory-warning.patch`: when iOS warned the app about memory, the
  iOS version deleted Blender's cache of compiled shaders and left it deleted, so the next
  redraw crashed (`GPUPassCache::update()`, address `0x2c0`), typically while rendering a
  heavy scene. Now it only asks the cache to free the shaders that nothing uses.
