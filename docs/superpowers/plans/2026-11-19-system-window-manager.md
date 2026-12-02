# System Window Manager Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** One manager owns input routing, mouse mode, the XR pointer and the "is a System window blocking?" question for all floating System windows. Today four directors each do these themselves and `main.gd` orders them by hand. Player-visible behaviour is unchanged.

**Why:** the gate-alert final review found that this branch's bugs came from that coupling: an E/click race, two directors writing the mouse mode, and directors calling each other. The review recommended building a manager before the next window. Rickey asked for overnight progress on best assumptions; this refactor is my call.

**Architecture:**
- `SystemWindows` (`scripts/system/system_windows.gd`, a Node in `main.gd` as `windows`) holds a priority-ordered list of directors.
- Each director implements a small duck-typed contract.
- Every frame, the manager picks the **top interactive window** (the highest priority whose `interactive()` is true). Only that window receives clicks, OK/accept and cancel keys, the XR ray and poke, and the A intent.
- The manager alone writes `Input.mouse_mode` for System windows. The mouse is freed while an interactive window shows and `menu_open` is false, and recaptured once when that ends. Rocky's `set_menu` still owns the menu cases.
- `main.notify` asks `windows.blocking()` instead of naming the title and Status.
- One `WindowPointer` instance, owned by the manager, replaces the per-director instances.

**Spec:** this plan (refactor, no behaviour change). The existing behaviour specs are `docs/superpowers/specs/2026-11-18-system-window-daily-quest-design.md`, `2026-11-19-title-screen-design.md`, `2026-11-19-status-window-design.md` and `2026-11-19-gate-alert-design.md`.

## Global Constraints

- **The director contract** (methods each director provides; keep the existing public methods that tests use):
  - `func window_node() -> SystemWindow`
  - `func priority() -> int`
  - `func interactive() -> bool` (buttons showing and the window accepting input)
  - `func on_accept() -> void` (E / Enter (not Space) / A)
  - `func on_cancel() -> bool` (Esc; returns true if it consumed the key)
  - `func blocks_notices() -> bool`
- **Priorities:** title 40, status 30, daily_quest 20, gate_alert 10.
- **`SystemWindows` API:**
  - `func register(director) -> void`
  - `func top() -> Variant` (a director or null)
  - `func handle_event(event: InputEvent) -> bool` (consumed?)
  - `func handle_intent(id: String) -> bool`
  - `func update_xr(delta: float) -> void`
  - `func blocking() -> bool`
  - `func _process(delta)` (mouse ownership)
- **What moves:**
  - The input branches in `main.gd` `_unhandled_input`, and the System parts of `handle_intent`, `on_browser_pause` and the XR physics block, collapse into calls on `windows`.
  - The title's special "swallow everything while active" rule stays as the title's own `on_cancel`/consume behaviour, through the manager: while the title is active, the manager consumes every key and click.
- **No behaviour change.**
  - All current `tests/system_tests.gd` checks keep passing. Edit a test only where it reaches a removed private member, such as a director's own `_pointer` or `_mouse_freed`. Then point it at the manager, and say in the report which checks changed and why.
  - `tests/run_tests.gd` stays 172/0 unedited, `tests/visual_playtest.gd` 9/0 windowed unedited, and `combat_tests` 53/0.
- **New tests:**
  - the priority order;
  - with the gate alert and the Daily Quest offer both interactive, E goes to the offer;
  - a single writer of `mouse_mode` (the directors no longer touch `Input.mouse_mode`; grep-style assertion that the director scripts don't contain `mouse_mode`);
  - `blocking()` is true during the title and Status.
- No attribution lines. Run `--import` after a new `class_name`.
- Tests: `GODOT_MCP_DISABLE_SERVER=1 /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tests/<file>.gd`.

## Review Focus

1. **The title still swallows Esc, Tab, F1 and clicks**, and Space still doesn't start it.
2. **XR:** one gold pointer cube, never left visible after a window closes, and the A intent goes only to the top window.
3. **Web:** `on_browser_pause` is still ignored while any interactive window shows.
4. **The Status window hiding the Daily Quest window, and held notices**, are unchanged.
5. **No director writes `Input.mouse_mode`** after the refactor.

---

### Task 1: SystemWindows manager and director migration

**Files:**
- Create: `scripts/system/system_windows.gd`
- Modify: `scripts/main.gd`, the four directors, `scripts/system/window_pointer.gd` if needed, and `tests/system_tests.gd`

- [ ] Write the new failing tests.
- [ ] Add the manager, migrate the directors one at a time (run `system_tests` after each), and collapse the `main.gd` branches.
- [ ] Run all three suites and `visual_playtest` windowed. Export Web once to check that it still builds. Commit "System windows: one manager for input, mouse and pointer".
