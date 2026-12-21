# Salesforce (sf.nvim + safe project adapters)

Org, retrieve/deploy, Apex tests/coverage, managed-package Vlocity, SOQL, metadata lists, and SF terminal.

Plugin: `lua/plugins/salesforce.lua`. Language intelligence stays in [lsp.md](./lsp.md) (`apex_ls`).

**Host:** `sf` CLI (`sf --version`); npm `vlocity` for managed-package DataPacks — [TOOLS.md](../TOOLS.md).
**Project:** cwd or file under a folder with `sfdx-project.json` or `.forceignore`.  
**Check:** `:check sf` · `:lua require("sf.util").get_sf_root()`

Nav: [index](./README.md) · [localleader](./localleader.md) · [lsp](./lsp.md) · [which-key](./which-key.md) · [telescope](./telescope.md)

---

## Discover maps

`<leader>` is **Space**. Press **`Space` then `S`** (capital **S**), wait ~300ms — which-key shows the **Salesforce** group.

Search stays on lowercase `<leader>s…` (Telescope). Child labels omit the redundant `SF:` prefix because the group already supplies that context.

Also: `:SF` then Tab for command categories.

---

## Keymaps

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>SF` | n | Refresh the org list for the current Salesforce project |
| `<leader>So` | n | Set the **local target** org only |
| `<leader>SO` | n | Set the **global target** org (no automatic metadata refresh) |
| `<leader>Sb` | n | Open target org in browser |
| `<leader>SB` | n | Open current metadata in org |
| `<leader>Sr` | n | Retrieve current file from org |
| `<leader>Sp` | n | **Save and deploy** current file |
| `<leader>Sx` | n | **Cancel** active SF terminal/background actions, even when their float is unfocused/hidden |
| `<leader>Sd` | n | Diff current file vs target org |
| `<leader>Sl` | n | Pull debug log |
| `<leader>Se` | n | Toggle sf.nvim terminal |
| `<leader>St` | n | Run test under cursor |
| `<leader>ST` | n | Test under cursor **with coverage** |
| `<leader>Sa` | n | All tests in this file |
| `<leader>SA` | n | All tests in file **with coverage** |
| `<leader>SR` | n | Repeat last tests |
| `<leader>Sv` | n | Toggle coverage signs |
| `]v` / `[v` | n | Next / previous uncovered line |
| `<leader>SV` | n | Retrieve scoped or full managed-package Vlocity DataPacks |
| `<leader>SQ` | n | Open the schema-aware SOQL builder |
| `<leader>Sq` | n | Save and run the current `.soql` file |
| `<leader>Sq` | x | Run **visual** selection as SOQL |
| `<leader>Sm` | n | Pick cached metadata to retrieve (fzf-lua) |
| `<leader>Su` | n | Open the advanced cached metadata browser (multi-select/package.xml) |
| `<leader>SE` | n | Toggle the live Salesforce Org Browser sidebar |
| `<leader>SU` | n | Update **Common** or **All** metadata inventory |
| `<leader>SP` | n | Search package manifests under `manifest/` and its subdirectories |
| `<leader>Ss` | n | Refresh SObject definitions (helps `apex_ls`) |
| `<leader>Sc` | n | Create Apex ctags (needs `universal-ctags`) |

---

## Context-aware localleader

Salesforce local actions follow the current file, not just the presence of a Salesforce project:

| Key | Where | Action |
| --- | --- | --- |
| `<localleader>p` (`\p`) | Apex, recognized Salesforce metadata, or SOQL file in a Salesforce project | Open relevant file actions |
| `<localleader>r` (`\r`) | `.cls` / `.apex` file in a Salesforce project | Run the saved file anonymously (save edits first) |
| `<localleader>b` (`\b`) | Metadata file in a configured Salesforce package source folder | Save and deploy the current metadata |
| `<localleader>R` (`\R`) | Metadata file in a configured Salesforce package source folder | Retrieve the current metadata from the target org |
| `<localleader>t` (`\t`) | Apex file in a configured package's `classes/` folder | Run the test under the cursor |

`.cls` / `.apex` buffers never include Node/project tasks. Classes in package source folders offer deploy, retrieve, diff, open-in-org, and tests (including coverage) through `\p`, with deploy and retrieve also on `\b` / `\R`; standalone Apex scripts offer anonymous execution without metadata/test actions. Ordinary Node scripts do not include Salesforce actions.

Metadata detection follows `packageDirectories` in `sfdx-project.json`, not the buffer's language. Files beneath each package's `main/default/<metadata-type>/` get deploy, retrieve, diff, and open-in-org actions: LWC CSS/JS/HTML/XML/assets, Aura, Layouts, Objects/Fields, Flows, permissions, static resources, and other metadata. Direct package layouts also recognize `*-meta.xml`, Apex classes/triggers, and Aura/LWC/Visualforce/static-resource content. Package config, manifests, hidden tooling files, and project scripts outside source folders do not get these actions. Salesforce CLI resolves the metadata component from the current file and reports unsupported types or org restrictions; tests and anonymous execution remain Apex-only.

In an LWC JavaScript/TypeScript buffer, `\p` still includes both **Salesforce** and **Node / TypeScript** sections. Salesforce’s higher-priority save-and-deploy action owns `\b`; Node still supplies `\r` and `\t` when its corresponding scripts exist. SOQL is the highest-priority file domain and preserves the four mappings documented below.

Full behavior and project matrices: [localleader.md](./localleader.md).

---

## Managed-package Vlocity retrieval (`<leader>SV`)

This is Vlocity Build Tool **DataPack** retrieval for managed-package CMT orgs. It is separate from Metadata API OmniStudio types such as `OmniScript`; `sf project retrieve -m Omni*` is not a substitute.

The picker discovers YAML jobs below the Salesforce project’s `vlocity/` directory and prefers `ExportOmni.yaml`. It resolves `node_modules/.bin/vlocity` first, then the npm-global `vlocity` command. A project-local executable must resolve inside that project’s `node_modules`, and Neovim asks you to trust both its resolved script and the chosen YAML. Editing either file requires renewed trust.

| Mode | Behavior |
| --- | --- |
| **Retrieve one DataPack** | Search cached remote keys plus local `vlocity/Type/Key` folders, refresh the remote key inventory, or enter `Type/Key` manually |
| **Full configured export** | Run the selected job’s `packExport` only after explicit confirmation; warns when local `vlocity/` changes exist |
| **Refresh key inventory** | Run `packGetAllAvailableExports --json` and cache only key/type/label/status fields |

Scoped exports preserve the selected job’s dependency-depth settings. Full export never includes inactive bulk export or cleanup operations. Both exports run in SFTerm; cancel with `Esc` or `<leader>Sx`. Exit status and a newly written `VlocityBuildLog.yaml` are checked, but partial errors still require reviewing the terminal/log.

The inventory cache is org-scoped below `sf_cache/metadata-browser/`. It never stores access tokens, org URLs, record IDs, creator names, or sample DataPack data.

---

## SOQL builder, completion, and runner

`<leader>SQ` selects a queryable SObject, lazily caches its describe data, opens a multi-select field picker, and writes an org-scoped draft below `sf_cache/query-builder/`. Drafts stay outside deployable package directories.

Blink completion in `.soql` buffers uses the disk/memory cache only:

- SObjects after `FROM`;
- fields and relationships in query clauses;
- cached related-object fields after `.`;
- SOQL keywords, functions, operators, and date literals.

Schema cache entries refresh after 24 hours. Network requests happen while opening the builder or explicitly changing an object—not while typing.

Inside the SOQL field picker, `<Tab>` toggles a field and `<CR>` confirms the selection.

| Query-buffer key | Action |
| --- | --- |
| `<localleader>f` (`\f`) | Pick fields and replace the draft’s SELECT list |
| `<localleader>o` (`\o`) | Change SObject / open its draft |
| `<localleader>r` (`\r`) | Save and run standard SOQL |
| `<localleader>t` (`\t`) | Save and run through the Tooling API |

These are registered on the first named `.soql` buffer even when sf.nvim has not loaded yet. They remain buffer-local and are owned by the shared context registry, so they appear alongside Salesforce/project actions in `\p` and clean up consistently when the buffer context changes. Actions that need an org validate Salesforce project/target context when invoked.

Normal `<leader>Sq` saves the whole `.soql` buffer before execution. Visual `<leader>Sq` sends the selected text as one literal CLI argument. Results use the argv-only SFTerm and the captured project/org context.

---

## Org Browser (`<leader>SE`)

`<leader>SE` opens a VS Code-inspired Neo-tree source in the normal left sidebar. `<leader>fe` switches that sidebar back to project files. The tree is:

`target org → metadata type → folder (when required) → component`

Inventory stays project- and org-scoped below `sf_cache/metadata-browser/`. Cached nodes render immediately. Catalog/type/folder slices older than five minutes refresh in the background; uncached children are fetched only when expanded. This avoids the several-minute eager scan required by `<leader>SU` → **All**. `R` always bypasses freshness and requests the selected branch live.

Rows show cached count/age plus `stale`, `refreshing`, `empty`, `read-only`, or retryable error state. Expansion and cursor location survive asynchronous redraws. Installed metadata that Salesforce marks non-editable remains visible but cannot be retrieved.

| Key | Action |
| --- | --- |
| `<CR>` / `l` | Expand a type/folder; on a component, confirm, retrieve, and open its first source file |
| `h` | Collapse the current branch or move to its parent |
| `r` | Confirm and retrieve the focused component without opening it |
| `A` | Refresh and retrieve every retrievable component of the focused type |
| `R` | Force-refresh the catalog, type, folder, or component’s parent branch |
| `K` | Show descriptor/audit details in a float |
| `o` | Change the local target org and redraw from that org’s cache |
| `/` | Open the live `Category/Component` filter |
| `P` | Open the advanced cached fzf batch browser |
| `?` | Show source-local Neo-tree help |
| `q` | Close the sidebar |

Filter text before the separator searches metadata categories only: `Apex` matches category names without opening matches hidden in collapsed components. Add `/` inside the prompt to search within that category: `ApexClass/Account` filters loaded Apex classes, while `Report/Sales/Pipeline` can match a loaded folder/component path. With an inner query active, matching loaded branches expand automatically; an unloaded category remains selectable so `<CR>` / `l` can fetch it. `Enter` commits the filter, `Esc` restores the value from before the prompt opened, and submitting an empty value clears it.

Every retrieve names the target org and warns that existing local source can be overwritten. It first runs without `--ignore-conflicts`; only an explicit second confirmation retries a reported conflict with overwrite enabled. Single-component retrieval opens a source file in the editor window, not inside the Neo-tree sidebar. Folder-type `A` retrieval enumerates Report, Dashboard, Document, or EmailTemplate folders and their components instead of retrieving folder definitions alone. `<leader>Sx` cancels active list/retrieve jobs.

### Advanced batch browser (`<leader>Su` or `P` inside Org Browser)

The browser uses three panes: focused-item audit details across the upper-left, searchable results below, and live selected-item summaries on the right. Member details include creator/date, modifier/date, metadata ID, file, namespace, and manageable state; category details show descriptor/cache fields. A selected category appears once in the right pane as `Type — all N cached members` with a distinct color rather than listing every child.

Categories start collapsed. Expand only the types you need; cached categories reload in place so the query and cursor stay put. Their members render as `Type / folder / member`, so fzf patterns can match any level. A query ending at `Type /` keeps that category row first for quick collapse or selection. On narrow windows/fullscreen, the right pane hides cleanly while details and results remain usable.

| Key | macOS key | Action |
| --- | --- | --- |
| `<Tab>` | `Tab` | Toggle the current member or an entire category |
| `<C-a>` | `⌃A` (Control-A) | Toggle all filtered entries |
| `<C-e>` | `⌃E` (Control-E) | Expand / collapse the current category; uncached categories fetch first |
| `<CR>` | `Return` | Retrieve selected members; a selected category retrieves all its cached members |
| `<C-g>` | `⌃G` (Control-G) | Generate `package.xml` from selected members/categories |
| `<C-d>` | `⌃D` (Control-D) | Deploy matching local metadata after confirmation |
| `<C-x>` | `⌃X` (Control-X) | Remote-only delete: dry-run, typed `DELETE`, then final confirmation |
| `<C-u>` | `⌃U` (Control-U) | Refresh the current metadata type |

On macOS, `<C-…>` means **Control (`⌃`)**, not Command (`⌘`). Terminal applications generally intercept Command themselves and do not send it to Neovim, so these browser actions use portable Control keys.

The in-picker two-line header uses compact caret notation (`^G` = `Ctrl-G`, `^E` = `Ctrl-E`, etc.) to avoid truncation on narrower windows.

Category-wide selection applies to retrieval and package generation. Deploy and remote delete intentionally require explicit member selections. Deploy never adds ignore-conflict/error/warning flags automatically. Remote delete uses temporary `package.xml` / `destructiveChangesPost.xml` files below `sf_cache/metadata-browser/`, preserves local source, and does not purge the org recycle bin.

`Ctrl-G` prompts for a filename, strips a supplied `.xml` suffix, and writes `manifest/shard/<name>_YYYYMMDD_HHMMSS.xml` using the project API version. Empty names, path traversal, and separators are rejected.

`sf_cache/` is generated project data. Add it to each Salesforce project’s `.gitignore`; this config deliberately does not modify arbitrary project repositories.

---

## Package manifest picker (`<leader>SP`)

Opens a single-select fzf search over XML files anywhere beneath `manifest/` (including `manifest/shard/` and other subdirectories), with the manifest content in the preview.

| Key | macOS key | Action |
| --- | --- | --- |
| `<CR>` | `Return` | Retrieve the selected manifest from the target org |
| `<C-d>` | `⌃D` (Control-D) | Confirm, then deploy the selected manifest to the target org |

Both actions run in SFTerm. Toggle the float with `<leader>Se`; cancel with `Esc` or focus-independent `<leader>Sx`.

---

## Notes

- **Project isolation:** Salesforce actions retain the canonical project root, originating buffer, and that project’s effective CLI target org. Switching to another project while a picker/process is pending cannot retarget it. Ordinary HTML/JS/TS/SOQL projects keep lightweight guarded mappings only.
- **Org flow:** `<leader>SF` refreshes the current project’s org list; `<leader>So` changes only that project’s local target, while `<leader>SO` changes the CLI global fallback. Every operation still passes its captured org explicitly. The Org Browser fetches stale branches lazily; `<leader>SU` remains the explicit Common/All eager inventory refresh.
- **SFTerm** executes argv lists directly—filenames, org aliases, and SOQL are never interpolated into a shell command. It stays open after current-file, advanced batch, deploy, manifest, query, and test actions. Org Browser sidebar jobs report status in the tree and notifications. `<leader>Se` toggles SFTerm; focused `q` also hides it.
- **Cancel:** `Esc` and `<leader>Sx` send Ctrl-C to running SFTerm channels and stop background inventory processes without requiring `<C-w>w`, whether the float is focused, unfocused, hidden, or absent. Normal-mode `<C-c>` inside SFTerm also cancels; terminal-mode `<C-c>` remains the terminal’s native interrupt. With nothing running, normal-mode `Esc` still clears search highlighting. Cancellation is best-effort after Salesforce has accepted a server-side deploy job.
- **fzf-lua** is installed for metadata pickers only; everyday file search remains **Telescope** (`<leader>sf` / `sg`). Needs host **`fzf`** (`brew install fzf` · `sudo pacman -S fzf`) — see [TOOLS.md](../TOOLS.md).
- Coverage signs appear after a **coverage** test run (`ST` / `SA`) when `auto_display_code_sign` is on.
- Optional statusline: target org + coverage appear in lualine once `sf.nvim` is loaded (`statusline.lua` / CodeOSS-style).
- Custom objects / `__mdt` “Invalid type” in `apex_ls`: set the project target org, then `<leader>Ss` to stage fresh SObject stubs under `.sfdx/tools/sobjects/`. Existing definitions remain intact if any list/describe/write step fails.
- `sf_cache` and `.sfdx/tools/sobjects` must be real project-contained directories. Escaping symlinks are refused before writes or recursive cleanup, and the destination outside the project is never touched.

Nav: [index](./README.md) · [localleader](./localleader.md) · [lsp](./lsp.md) · [which-key](./which-key.md)
