# Solmar District

An original 400×400 m high-density 3D open-world driving & exploration game built in **Godot 4.8**.

- **Play online (WebGL2)**: https://sepehrmohebbi18.github.io/solmar-district/
- **Desktop**: `Forward+` (Vulkan) with real 2K HDRI skies, `SSAO`, `SSR`, `SSIL`, `AgX` tonemapping, and `4096` shadows.
- **Web / Mobile**: Single-threaded WebGL2 (`GL Compatibility`) export deployed to GitHub Pages (`gh-pages` branch). Texture imports are capped at 512px WebP (1024px HDRIs) so the web build stays around ~63 MB (`index.pck` 31.89 MB + `index.wasm` 30.53 MB).

## Controls
- `WASD` / Arrow Keys — Move / Drive
- `Shift` — Sprint
- `Space` — Jump (on foot) / Handbrake Drift (driving)
- `E` / `F` — Enter / Exit Vehicle
- Mouse Drag (Left/Right) — Orbit Camera
- `T` — Cycle Time of Day (Noon / Sunset / Night)
- `N` — Toggle Procedural Audio Mute
- `M` — Toggle Mobile Touch Controls

## Features
- 400×400 m coastal district: 4×4 street grid, crosswalks, animated traffic lights, Central Park, Solmar Fuel gas station (drive under canopy to repair), open parking lot & diner, explorable alleys.
- 7 vehicle types (`coupe`, `sedan`, `suv`, `police`, `taxi`, `pickup`, `hatchback`), traffic AI, parked cars.
- Animated player & sidewalk pedestrians reacting to vehicles.
- Wanted stars & chasing police cruisers with flashing lightbars.
- 6 hidden golden alley briefcases (`+$100`) & repeatable **Courier Run** checkpoint race (`+$350`).

See [CREDITS.md](CREDITS.md) for asset attributions and licenses.
