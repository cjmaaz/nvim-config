# nvim-config

From-scratch Neovim config (lazy.nvim). Built one slice at a time.

## Docs

| Doc | Contents |
| --- | --- |
| [docs/keymaps/](docs/keymaps/README.md) | Custom shortcuts (split by topic; start at README) |
| [docs/anki/](docs/anki/README.md) | Importable Anki deck for config and native Neovim keys |
| [docs/diagnostics/](docs/diagnostics/README.md) | Diagnostic UI, settings, Java non-project FAQ |
| [docs/TOOLS.md](docs/TOOLS.md) | Host tools: Neovim, fonts, `rg` / `fd`, … |
| [docs/COMMITIZEN.md](docs/COMMITIZEN.md) | Optional conventional-commit CLI |

## Layout

```text
nvim-config/
├── docs/
│   ├── keymaps/          # shortcut cheatsheets (interlinked)
│   │   ├── README.md     # index, leaders, UI notes
│   │   ├── core.md       # buffers, windows, diagnostics keys, …
│   │   ├── git.md
│   │   ├── explorer.md
│   │   ├── project.md     # multi-ecosystem scaffolds + task runner
│   │   ├── localleader.md # context-aware file/project actions
│   │   ├── markdown.md    # inline render + side preview
│   │   ├── telescope.md
│   │   ├── treesitter.md
│   │   ├── lsp.md        # LSP, blink, format, lint
│   │   ├── salesforce.md # sf.nvim <leader>S…
│   │   ├── comment.md    # Comment / TODO / breadcrumbs
│   │   └── which-key.md
│   ├── anki/
│   │   ├── README.md     # import instructions and tag guide
│   │   └── neovim-keymaps.tsv # 748-card Anki import
│   ├── diagnostics/      # where diagnostics show + settings + Java FAQ
│   │   ├── README.md
│   │   ├── display.md
│   │   ├── quiet.md
│   │   └── java.md
│   ├── examples/
│   │   └── java-maven-minimal/  # sample Maven tree for jdtls
│   ├── KEYMAPS.md        # stub → docs/keymaps/
│   ├── DIAGNOSTICS.md    # stub → docs/diagnostics/
│   ├── TOOLS.md          # external prerequisites / optional tools
│   └── COMMITIZEN.md     # optional cz helper
├── tests/
│   ├── minimal_init.lua  # headless Plenary runtime
│   ├── async_scoping_spec.lua # cursor/TS/linter async target regressions
│   ├── dependency_pins_spec.lua # reproducible tool/scaffold specs
│   ├── keymaps_spec.lua # diagnostic sign toggle isolation
│   ├── local_actions_spec.lua # project/provider/map lifecycle specs
│   └── salesforce/       # mocked Org Browser/security/cache/retrieve specs
├── init.lua              # entry: loader, leaders, require config.*
├── lazy-lock.json        # pinned plugin commits (commit this)
├── queries/
│   └── apex/
│       └── rainbow-delimiters.scm # missing upstream Apex rainbow query
└── lua/
    ├── config/           # editor core — load before plugins
    │   ├── options.lua   # everyday editing options
    │   ├── keymaps.lua   # non-plugin maps (buffers, windows, diagnostics, …)
    │   ├── project_scaffold.lua # CLI-backed new-project picker
    │   ├── project_runner.lua # project-aware run / build / test terminal
    │   ├── project_context.lua # shared start-path/root helpers + SF gate
    │   ├── local_actions.lua # context provider registry + owned buffer maps
    │   ├── tool_versions.lua # exact transient scaffold dependency pins
    │   ├── local_actions/
    │   │   ├── file.lua # absolute/relative path clipboard actions
    │   │   ├── project.lua # native runner capabilities
    │   │   ├── salesforce.lua # guarded Salesforce capabilities
    │   │   └── soql.lua # standalone-safe SOQL mappings
    │   ├── gremlins.lua  # invisible/confusable Unicode diagnostics
    │   ├── autocmds.lua  # yank, trim, final newline (Apex exempt), filetypes
    │   ├── winbar.lua    # non-overlapping file + LSP context row
    │   ├── lazy.lua      # bootstrap lazy.nvim + import plugins/
    │   ├── telescope/
    │   │   └── multigrep.lua # content grep + raw file-glob mode
    │   └── salesforce/
    │       ├── process.lua # shared argv-only CLI/cancellation helpers
    │       ├── terminal.lua # argv-only SFTerm float
    │       ├── actions.lua # captured-buffer Salesforce command adapters
    │       ├── org_context.lua # project-scoped effective target orgs
    │       ├── safety.lua # contained cache writes/removal
    │       ├── sobject.lua # staged apex_ls SObject definitions
    │       ├── metadata.lua # org inventory, sf_cache, manifests, actions
    │       ├── browser.lua # advanced fzf metadata batch actions
    │       ├── org_browser/ # Neo-tree source, nodes, renderers, commands
    │       ├── manifests.lua # search/retrieve/deploy project manifests
    │       ├── vlocity.lua # managed-package DataPack retrieval
    │       ├── schema.lua # org-scoped SObject describe cache
    │       ├── completion.lua # Blink SOQL completion source
    │       └── query.lua # SOQL builder and SFTerm runner
    └── plugins/          # one plugin (or small family) per file
        ├── init.lua      # empty list; keeps `import = "plugins"` valid
        ├── colorscheme.lua # Noctis Bordo + retained background/alternates
        ├── icons.lua     # shared devicons; Salesforce cloud for Apex
        ├── statusline.lua  # ordered dark bubble footer
        ├── bufferline.lua # matching buffer bar (not tabpages)
        ├── cursor.lua     # calm smear animation across buffers/windows
        ├── explorer.lua  # filesystem + Salesforce Neo-tree sources
        ├── yazi.lua      # optional executable-gated terminal file manager
        ├── markdown.lua  # rendered Markdown + side preview
        ├── telescope.lua # fuzzy find / grep / buffers
        ├── grug-far.lua  # reviewable project-wide search and replace
        ├── guess-indent.lua # EditorConfig-aware indent detection
        ├── treesitter.lua # parsers, highlight, folds, text objects, autotag
        ├── indent.lua    # indent-blankline (ibl) guides
        ├── autopairs.lua # auto (), {}, quotes
        ├── lsp.lua       # Mason + language servers (lua always; others on demand)
        ├── completion.lua # blink.cmp + LuaSnip
        ├── formatting.lua # conform; <leader>cf / tf
        ├── linting.lua   # nvim-lint; <leader>cl / tl; lazy Mason
        ├── salesforce.lua # sf.nvim + Org Browser; <leader>S… (SE tree, Su batch)
        ├── comment.lua   # Comment.nvim + context-commentstring
        ├── neogen.lua    # lazy docstring/Javadoc/Doxygen generation
        ├── todo-comments.lua # colored annotations + Telescope/Trouble TODO views
        ├── breadcrumbs.lua # disabled Dropbar alternate
        ├── git.lua       # gitsigns signs + hunk keymaps
        └── which-key.lua # leader popup / group labels
```

## Tests

Run all mocked project/localleader/Salesforce suites without executing a project task or contacting an org:

```sh
nvim --headless -u tests/minimal_init.lua \
  -c "PlenaryBustedDirectory tests { minimal_init = 'tests/minimal_init.lua', sequential = true }"
```

## Quick start

1. Install host tools from [docs/TOOLS.md](docs/TOOLS.md) (Neovim **0.12+**, Git, a Nerd Font, **`rg` + `fd`**, **tree-sitter CLI** + C compiler; **JDK** if you edit Apex; **`sf` CLI** for Salesforce projects).
2. Point Neovim at this config (symlink, `NVIM_APPNAME`, or clone as your `~/.config/nvim`).
3. Open Neovim once — lazy.nvim bootstraps and installs plugins from `lazy-lock.json` (Treesitter/Mason may download on first use).
4. Skim [docs/keymaps/](docs/keymaps/README.md) — global actions use Space; contextual project/file actions use `\p`, `\r`, `\b`, and `\t` when available.
