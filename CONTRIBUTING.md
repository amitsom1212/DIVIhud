# Contributing to DIVIhud

Thank you for helping improve **DIVIhud**!

## Workflow (Issues → Branch / Worktree → PR)

1. **Search or open an Issue** using the structured templates under `.github/ISSUE_TEMPLATE/`:
   - **Bug Report** (`bug`): visual glitches, crashes, compatibility issues
   - **Feature Request** (`enhancement`): new HUD details, triggers, settings
   - **Subtitle / POI Fix** (`i18n`): caption typos, translations, POI labels
2. **Create a branch or git worktree** from `main`:
   ```bash
   git checkout -b fix/issue-12-short-name
   ```
3. **Make changes & keep constraints intact**:
   - **Pure Lua 5.1 only** (no LuaJIT, `ffi`, or `bit` libraries).
   - **No copyrighted game assets or proprietary fonts** committed to Git.
   - **No hardcoded local drive paths** — put your machine paths in a gitignored `local_paths.json` (copy from `local_paths.example.json`).
4. **Open a Pull Request** targeting `main`, reference the issue with `Fixes #<number>`, and wait for the **CI** check to pass.

## Local Build Setup (Optional)

Copy `local_paths.example.json` to `local_paths.json` and point it to your local `base/` ZIP, `build/` cache, and extracted audio/texture directories (gitignored). Any `git worktree` automatically inherits `local_paths.json` from the main repository root.

```bash
python build.py --font-profile ofl
python verify.py --font-profile ofl --preview
```
