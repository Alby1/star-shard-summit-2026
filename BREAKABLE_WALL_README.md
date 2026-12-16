# Breakable Voronoi wall

Open `breakable_wall_demo.tscn` to try the wall. Press **Space** to break it;
individual shards become rigid bodies with convex collision and fall under
normal 3D gravity. Any physics body entering the wall's impact area also
breaks it by default.

To use the wall elsewhere, instance `breakable_voronoi_wall.tscn`. Its
`break_wall()` method can also be called from another script, for example:

```gdscript
$BreakableVoronoiWall.break_wall()
```

The wall has a live preview in the editor's 3D view; changing its size,
thickness, material, or frame settings updates the preview without running the
game. Its settings are exported on the scene root. Assign a `Material` to
`wall_material` to use it on the intact wall and all shards. The optional 3D
frame is controlled by `frame_enabled`, `frame_width`, `frame_depth`, and
`frame_material`; it stays intact when the wall breaks. The wall scene starts
with a blue-gray wall material and a gold frame material assigned.
