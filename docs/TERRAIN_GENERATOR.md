# Procedural Terrain BSP Generator

The generator is an independent Godot tool scene and does not replace the game's main scene.

Run `res://scenes/tools/terrain_generator.tscn` with **Play Current Scene**. It starts with a deterministic demo height map, so the full MVP pipeline is visible immediately.

## Current pipeline

1. Import a grayscale PNG or an 8/16-bit little-endian RAW file.
2. Downsample very large inputs to at most 512 pixels per axis for interactive analysis.
3. Calculate normalized height, slope, curvature, and 3×3 local height difference fields.
4. Classify pixels into Rock, Ground, Sand/Gravel, Shore, and River/water.
5. Force an initial small-cell BSP grid, then recursively build an adaptive BSP tree from terrain and height error.
6. Assign one terrain colour to each BSP leaf after subdivision. Optionally merge touching same-colour leaves that form a rectangle, then draw only merged borders.
7. Preview the source, classification, or BSP-coloured abstraction; export the final abstract PNG and versioned JSON tree.

## Hydrology

Enable **River Simulation** to run a grid-based hydrology pass before terrain classification: Priority-Flood fills closed depressions, the flood parent relation provides D8-like downhill routing, and reverse routing accumulates upstream flow. Flow above the selected threshold becomes a river; the shoreline radius creates the surrounding shallow-water band.

Hydrology then influences BSP in two ways: river coverage/flow variation contributes to region error, and high-flow regions receive a smaller target cell size down to **Main river min**. This keeps trunks and confluences detailed without forcing the entire map to the same resolution.

Three editable **River colour** pickers form a flow ramp from low to high accumulated flow. The terrain classification view and final BSP river regions sample that same ramp.

## Tree ecology

Enable **Tree Generation** to create a separate tree-density layer from height, slope, accumulated-flow wetness, terrain class, and seeded noise. Tree-density variation contributes to BSP error through **Vegetation strength**, so forest boundaries can be preserved by extra subdivision. The 3D preview overlays each generated tree as a trunk plus a simple conical crown with a height derived from local density.

## Saved preferences

The generator saves UI parameters, selected palette, custom colours, and view selections in `user://terrain_generator_settings.cfg`. Use **Reset Settings** to remove only that tool preference file and restore defaults on the next scene reload.

## Colour palettes

Choose Natural Terrain, Cyber Signal, Frame Glitch, Monochrome, or Custom in the native UI. Cyber Signal uses Electric Cyan `#00f0ff`, Signal Red `#ff003c`, Matrix Green `#00ffc3`, Cyber Purple `#a26ce8`, and Static White `#fafafa`; the tool background is Dark Void `#1a1a1a`. BSP borders use a low-opacity Static White so they remain visible without overpowering the map.

Frame Glitch is an additional palette extracted from the supplied Frame / Magdiel Lopez reference: poster teal `#079797`, coral `#ef9294`, pink `#ed5f98`, ice blue `#bce5ef`, and muted mauve `#ad8290`.

The **Colour offset** menu assigns each final rectangle one discrete colour. **Higher + larger deeper** makes taller and larger rectangles darker and more saturated. **Smaller more saturated** uses average height for brightness while making small rectangles vivid and large rectangles progressively less saturated toward their terrain base colour. **Region boundary blend** preserves those region colours, then blends only across borders between different BSP regions; its width is configurable from `0–16` pixels. The full-range strength slider spans `0–2.5` for the first two offset modes; all modes remain bounded so terrain colours never collapse to black or grey.

The disabled simulation toggles mark stable extension points for hydrology, vegetation, random patches, and terrain-edge refinement. These later stages should consume the analysis dictionary and update the classification field before BSP construction.

## RAW input

Set RAW width and height before importing. File length determines whether the data is interpreted as unsigned 8-bit or unsigned 16-bit little-endian. RAW files do not carry dimensions in the file itself.

## Export contract

JSON uses format identifier `terrain-bsp-v1`. Every node contains `rect`, `level`, dominant terrain, mean height, water presence, subdivision error, ecology placeholder, and zero or two children.

## Navigation and random splitting

The 2D preview supports mouse-wheel zoom and left or middle mouse drag panning. The former post-subdivision-and-merge option was removed. Instead, use the BSP controls directly: **Vertical preference**, **Direction randomness**, and **Minimum aspect ratio** produce both horizontal and vertical cuts while protecting against repeated short-axis cuts that create thin strips. Keep **Preserve aspect ratio** enabled for longest-axis-only balancing.

The **3D Height Blocks** mode renders the same final rectangles as coloured cuboids using each region's mean height.

The 3D camera is a free-flight camera: WASD moves in the view direction, Q rises, E descends, mouse drag freely controls yaw and pitch, and the wheel adjusts field of view. Cuboids render explicit upward-facing top faces with double-sided material culling disabled.

Enable **Simple lighting + shadows** for a directional light with shadows and per-pixel material lighting. Leave it off for flat, exact colour previews.

## Progressive stopping

Enable **Progressive probability stop** to introduce an additional deterministic stopping roll after the mandatory initial grid has been reached. Its chance grows with BSP depth; the **Stop probability multiplier** slider scales the curve and is recorded in the exported BSP settings.

Enable **Random subdivision** to add detail in regions whose terrain error would normally stop subdivision. Its multiplier controls the continuation probability, which decreases with depth to avoid runaway micro-rectangles. Both probability systems are deterministic for a given seed.
