# Context-aware localleader

`<localleader>` is backslash (`\`). Unlike global Space mappings, these mappings exist only when the current file or project provides the corresponding action.

Nav: [index](./README.md) · [project](./project.md) · [salesforce](./salesforce.md) · [which-key](./which-key.md)

---

## File and project actions

| Key | Action |
| --- | --- |
| `<localleader>p` (`\p`) | Show every action available for the current file/project |
| `<localleader>y` (`\y`) | Copy the current file's path relative to the working directory to the system clipboard |
| `<localleader>Y` (`\Y`) | Copy the current file's absolute path to the system clipboard |
| `<localleader>n` (`\n`) | Copy the current file's name (basename with extension, no directories) to the system clipboard |
| `<localleader>r` (`\r`) | Run; Apex runs the current saved file anonymously; project tasks open a picker when several exist |
| `<localleader>b` (`\b`) | Build; Salesforce metadata uses save-and-deploy |
| `<localleader>R` (`\R`) | Salesforce metadata only: retrieve the current file from the target org |
| `<localleader>t` (`\t`) | Test; SOQL intentionally overrides this with Tooling API query |

Path actions work in every named normal file buffer, including files outside supported projects and new files not yet saved. Relative paths use the originating window's working directory (or the current cwd for hidden buffers), including `../` for files outside it. Both copy characterwise, without a trailing newline.

Unavailable actions are not mapped. An unnamed buffer, help, terminal, prompt, or Neo-tree keeps the normal `\` behavior.

which-key labels the prefix with the current providers—for example **Local · File**, **Local · Java — Maven + File**, or **Local · Salesforce + File**. Press `\`, then pause to discover only the actions valid in that buffer.

---

## Supported project detection

The current file is the starting point. Detection walks upward and keeps only the nearest supported project root.

| Project | Marker | Direct actions |
| --- | --- | --- |
| Rust | `Cargo.toml` | run for binaries · build · test |
| Node / Vite | `package.json` | preferred run scripts (`dev`, `start`, `preview`) · `build` · `test` |
| Python | `pyproject.toml` | console script or `main.py` · package build · pytest when `tests/` exists |
| Go | `go.mod` | run · build · test |
| Java — Maven | `pom.xml` | prompted/detected main class · package · test |
| Flutter | `pubspec.yaml` | run · release target picker · test |
| C / C++ — CMake | `CMakeLists.txt` | configured run target when available · build · test |

Every other detected script/action remains available in `\p`. If multiple ecosystems share the same nearest root, their menus merge; a direct key opens a scoped picker when equal-priority candidates compete.

Tasks reuse the existing bottom project terminal. `<leader>pr` remains the global project action entry point and uses the same runner implementation.

---

## Domain precedence

Providers merge their menu actions but compete deterministically for direct keys:

1. SOQL file actions
2. Salesforce metadata actions
3. General project actions

Examples:

- A normal Node file uses `\r` dev/start, `\b` build, and `\t` test.
- An LWC JavaScript file can show both Salesforce and Node actions in `\p`; Salesforce save-and-deploy owns `\b`, while Node still owns `\r` and `\t`.
- An ordinary Salesforce-project script such as `scripts/setup.ts` keeps Node’s `\b`; metadata actions follow the configured Salesforce package source folders, not the filetype.
- LWC CSS/XML/assets, Layouts, Objects/Fields, Flows, permissions, and other files under a configured package's `main/default/<metadata-type>/` use `\b` for save-and-deploy and `\R` for retrieve; `\p` also includes diff and open-in-org. Direct package layouts also recognize `*-meta.xml` files and Apex/Aura/LWC/Visualforce/static-resource content. Salesforce CLI validates the actual metadata type.
- `.cls` and `.apex` files show Salesforce actions plus common file utilities, never Node/project tasks (even before their Apex filetype is set). `\r` runs the saved file anonymously; save edits first.
- Apex files under a configured package's `classes/` folder also use `\b` for save-and-deploy, `\R` for retrieve, and `\t` for the test under the cursor. Diff, open-in-org, and coverage tests are available in `\p`. Apex scripts outside metadata folders do not offer deploy/retrieve/test actions.
- A SOQL draft preserves `\f` fields, `\o` SObject, `\r` standard query, and `\t` Tooling query.

Mappings are buffer-local and re-evaluated after entering, renaming, or changing the file/project. The registry removes only mappings it owns; a foreign buffer-local mapping is preserved and reported instead of overwritten.
