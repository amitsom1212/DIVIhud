"""Local path resolver shared across the main repo and git worktrees.

Reads configuration in priority order:
  1. Environment variables (DIVIHUD_*)
  2. local_paths.json in this worktree root
  3. local_paths.json in the main repository root (via `git rev-parse --git-common-dir`)
  4. Portable repo-relative defaults
"""
import json
import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def _main_repo_root() -> Path:
    try:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "rev-parse", "--git-common-dir"],
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        common = Path(out)
        if not common.is_absolute():
            common = (ROOT / common).resolve()
        if common.name == ".git":
            return common.parent
    except Exception:
        pass
    return ROOT


def _load_local_config() -> dict:
    explicit = os.environ.get("DIVIHUD_LOCAL_CONFIG")
    candidates = [Path(explicit)] if explicit else []
    candidates.append(ROOT / "local_paths.json")
    main_root = _main_repo_root()
    if main_root != ROOT:
        candidates.append(main_root / "local_paths.json")
    for path in candidates:
        if path and path.is_file():
            return json.loads(path.read_text(encoding="utf-8"))
    return {}


CONFIG = _load_local_config()


def get_path(key: str, env_var: str, default: Path) -> Path:
    raw = os.environ.get(env_var) or CONFIG.get(key)
    if raw:
        return Path(raw).expanduser()
    return default


def get_paths(key: str, env_var: str, default: tuple[Path, ...]) -> tuple[Path, ...]:
    env_raw = os.environ.get(env_var)
    if env_raw:
        return tuple(Path(p).expanduser() for p in env_raw.split(os.pathsep) if p.strip())
    cfg = CONFIG.get(key)
    if isinstance(cfg, list) and cfg:
        return tuple(Path(p).expanduser() for p in cfg if str(p).strip())
    return default
