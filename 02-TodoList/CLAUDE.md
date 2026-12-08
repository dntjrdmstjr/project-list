# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A personal to-do app built with plain HTML/CSS/JavaScript (UI text in Korean). Three source files: `index.html`, `style.css`, `app.js`. `README.md` holds the manual acceptance test procedure (criteria 1–9) and keyboard usage. Check it after behavior changes.

## Hard constraints

- No external libraries, CDNs, build tools, or package.json. The app must work offline when `index.html` is opened by double-click (`file://`). Because of that, `app.js` is loaded with a plain `<script>`, not an ES module. Don't add `import`/`export`, `fetch`, or remote URLs.
- `app.js` is one IIFE in ES5 style (`var`, `function`, no globals exported). Keep that style, and keep the file near ~300 lines of code (user requirement). Every function has a short Korean comment above it.
- User input goes into the DOM only via `textContent`, `.value`, or `setAttribute`, never `innerHTML` (XSS).
- Layout: single column, max-width 600px. It must not scroll horizontally at 360px wide, and every tap target must be at least 44×44px (`--tap` token).
- Category colors: work=blue, personal=green, study=orange. Badges always show the text label too, not just the color.

## Running / testing

- Run: open `index.html` in a browser. There is no build or lint step.
- There is no test suite in the repo. Earlier verification used jsdom (`npm i jsdom` in a temp directory, never in this repo). The approach was to load `index.html` with its `<script>` tags removed, polyfill `HTMLFormElement.prototype.requestSubmit`, `eval` `app.js`, then drive the DOM. To test a reload, seed a new jsdom window's `localStorage` with the old one's contents. Headless Edge (`--dump-dom`/`--screenshot`) produced no output on this machine.
- Manual checks: follow `README.md` → "수동 테스트 절차".

## Architecture (app.js)

**Two kinds of state.**
- `state = { todos, filter, lastCategory }` is persisted. Every change to it goes through `commit()` = `save()` then `render()`.
- `ui = { editingId, draft, focus, undo, timer }` is transient. Changes to it call `render()` directly and are never saved.

**Persistence.**
- localStorage keys are `todoApp.v1.todos`, `todoApp.v1.filter` and `todoApp.v1.lastCategory`. `save()` rewrites all three each time.
- `load()` passes stored todos through `sanitize()`.
- If the todos JSON fails to parse, the raw string is copied to `todoApp.v1.todos.backup` and the app starts empty.
- If storage throws (private mode, quota), `storageOk = false`. The app then runs in memory only and `render()` shows the `#storage-warning` banner.

**Todo shape.** `{ id, text (1–100 chars, trimmed), category: 'work'|'personal'|'study', completed, createdAt, completedAt|null }`. `newId()` uses `crypto.randomUUID()` and falls back to `Date.now()` plus a random string.

**Rendering is a full redraw.**
- `render()` updates the warning banner, then runs `renderSummary()` (progress bar, text, per-category mini bars, celebration message, filter tab active state and counts). Then it runs `renderList()` and `applyFocus()`.
- List items are cloned from `<template id="todo-item-template">` and `<template id="todo-edit-template">` in `index.html`. `createItem()` finds elements by class name (`.todo-check`, `.badge`, `.todo-text`, `.edit-btn`, `.delete-btn`, `.edit-input`, `.edit-category`, …). If you rename classes in the templates, update `createItem()` too.
- `state.todos` stays in insertion order. Sorting (incomplete first, then `createdAt`) and filtering happen only in `getVisibleTodos()`.
- `getProgress()` always counts all todos, whatever the current filter. A filter tab's count is `total - done` taken from the same result.

**Focus survives the redraw.** Before a change that triggers a redraw, handlers set `ui.focus = { id | index, selector }`. After the redraw, `applyFocus()` moves focus there, or to the input if the target is gone. Preserve this when adding interactions, because keyboard use depends on it.

**Editing.**
- One item can be edited at a time (`ui.editingId`). Typing is mirrored into `ui.draft`, so a redraw doesn't lose unsaved text.
- `finishEdit(save, silent)` handles both save and cancel. Saving empty text keeps the original. Starting another edit, or switching filter tabs, first saves the current edit silently.
- Enter is ignored while Korean IME composition is active (`isComposing` / `keyCode 229`).

**Delete/undo.**
- `removeWhere(test)` serves both single delete and "clear completed". It returns `[{ todo, index }]` in ascending index order. `restore()` splices the items back at those indexes.
- The toast lasts 5 seconds (`UNDO_MS`), and the timer pauses while the toast has focus. A new delete replaces the pending undo.

**Events use delegation.** Listeners are attached once each on `#add-form`, `#filters`, `#todo-list`, `#clear-completed` and the toast. Never attach them to individual list items.

## Styling (style.css)

- Design tokens are on `:root`, with a `prefers-color-scheme: dark` override.
- Per-category styling uses `[data-category="work|personal|study"]` attribute selectors on items, badges, mini bars and segment buttons.
- `.visually-hidden` provides screen-reader labels.
- A `max-width: 400px` media query tightens spacing for 360px screens.
