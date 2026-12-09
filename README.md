# Print Prep — SketchUp extension (v0.5)

Requires SketchUp 2023 or newer.

Checks a house model before 3D printing:

- **Solid check.** Lists every group/component that isn't a closed solid. These are the parts that make Subtract/Intersect/Split fail.
- **Scale vs. printer bed.** Shows the printed size at 1:N, how many pieces it needs, and the largest scale that fits in one piece.
- **Thin walls.** Shoots rays through each part to find its thinnest wall, then flags parts that end up below the minimum wall thickness at the chosen scale.
- **Tags from names.** Puts every group named like `Roof - left [tag: B - right]` on that tag (creating it if needed) and removes the bracket from the name. Use it for models from other tools: COLLADA (.dae) and similar files can't carry tags, but they keep group names.
- **Highlights.** Draws problems over the model without changing it: red lines on edges that break the solid (holes, internal faces, stray lines), orange on faces too thin at the chosen scale, and a purple line with the measured value across the thinnest wall. **Show** zooms to one part, **Show spot** to its thinnest wall, and **Highlight all problems** shows everything at once. Highlights clear when the model is edited; analyze again to refresh them.

## Install (Windows)
1. Go to the repo's **Releases** page and download `print_prep.rbz` from the newest release.
2. In SketchUp: **Extensions > Extension Manager > Install Extension...** and pick the file.
3. Open it from **Extensions > Print Prep...**

## Updates
A few seconds after SketchUp starts, Print Prep checks this repo's newest release. If there's a newer version it asks whether to install it; the new version is active after restarting SketchUp. Saying No skips that version until the next one comes out. **Extensions > Print Prep: Check for updates** checks on demand.

Versions before 0.3 have no updater: install 0.3 or newer by hand once (steps above).

## Use
1. Pick the printer (or type the bed size), the scale, and the minimum wall.
   0.8 mm is a safe default for FDM with a 0.4 mm nozzle; resin printers can go lower.
2. Click **Analyze** (whole model or just the selection). It runs in the background: SketchUp stays usable, the dialog shows how many parts are checked, and **Cancel** stops it and shows the partial results. Editing the model during a run stops it, because the geometry being measured changed; analyze again afterwards.
3. Change the scale freely afterwards: everything recalculates without re-analyzing.

### Tags from names
Run it from the **Organize** card in the dialog (uses the Whole model / Selection only choice), or from **Extensions > Print Prep: Tags from names** (selection if something is selected, otherwise the whole model).

Nested groups each get their own tag. SketchUp hides an object when its own tag **or any parent's tag** is off, so a model organized like this toggles by floor and by side independently:

```
House
├─ 1. ground floor [tag: 1. ground floor]
│   ├─ Ground floor - left  [tag: A - left]
│   └─ Ground floor - right [tag: B - right]
└─ 3. roof [tag: 3. roof]
    ├─ Roof - left  [tag: A - left]
    └─ Roof - right [tag: B - right]
```

`[tag = ...]` and any capitalization also work.

**Names from imported files.** SketchUp's COLLADA import cuts names at the first space, so a .dae made by another tool should use the space-free form, where `_` stands for a space: `Ground_floor_-_left__tag__A_-_left` becomes the name "Ground floor - left" on tag "A - left". The .dae must also use `<library_nodes>` / `<instance_node>` (as SketchUp's own export does), otherwise SketchUp flattens it into one component. Groups without a bracket are left alone. It's a single operation: **Edit > Undo** reverts all of it.

## Limitations (v0.5)
- The analysis is read-only. **Tags from names** is the only command that changes the model.
- "Pieces" is a straight-grid estimate; real cuts can be smarter.
- Thickness is measured from up to 800 faces per part (marked `*` when sampled), so a tiny thin detail on a huge part can be missed, and only measured faces can turn orange.
- Faces sitting directly in the model (not inside a group) are only counted, not checked.
- Hidden parts and parts on hidden tags are skipped.
- Use Solid Inspector² to actually fix non-solid parts.

## For development (Windows)
Tests for the tagging logic run with plain Ruby, without SketchUp: `ruby tests/test_tagger.rb`.

Download the repo (**Code > Download ZIP**, or `git clone`), then double-click:

- **`install-dev.bat`** copies the extension straight into SketchUp's Plugins folder. Restart SketchUp to load it. This is the fastest way to try a change.
- **`build.bat`** creates `print_prep.rbz` in the same folder, if you want a file to share.

You don't normally need `build.bat`: every push to `main` builds the `.rbz` on GitHub and attaches it to a Release (see `.github/workflows/release.yml`). Changes go through pull requests; merging one into `main` publishes a release, which installed copies then offer as an update. Every PR that touches the extension must bump `ext.version` in `print_prep.rb` (a check on the PR enforces it).
