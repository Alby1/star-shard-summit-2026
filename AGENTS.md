# Agent environment notes

- This project uses Godot 4.8 .NET (C#).
- Godot is installed at `C:\Program Files\Godot\Godot_v4.8-stable_mono_win64`; the executable may have a `.exe` extension hidden by Windows Explorer.
- When Godot tools cannot find the engine, use `GODOT_PATH` pointing to the actual executable (or expose it as `C:\Program Files\Godot\Godot.exe`) and restart Zed so the tools inherit the updated environment.

## Inspector property descriptions

- Keep a `##` documentation comment immediately above every exported GDScript property so the Inspector tooltip explains its purpose.
- Update the description whenever an exported property's name, behavior, or relevant constraints change; add one whenever a new exported property is introduced.
