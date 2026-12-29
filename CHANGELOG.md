# Changelog

All notable changes to org.nvim, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project
uses [Semantic Versioning](https://semver.org/). Each entry is a merged
pull request, by its [Conventional Commits](https://www.conventionalcommits.org/) title.

This file is generated from the git history by `make changelog`
(`scripts/changelog.lua`); edit the pull request titles, not this file.

## [v3.14.3] - 2026-12-29

### Fixes

- **ci:** Shard weekly coverage run and parallelize perf spec under coverage ([#520](https://github.com/xheisenbugx/org.nvim/pull/520))

## [v3.14.2] - 2026-12-24

### Fixes

- **mappings:** Stop insert-mode completion before editing actions ([#516](https://github.com/xheisenbugx/org.nvim/pull/516))

## [v3.14.1] - 2026-12-22

<details><summary>Tests, CI and chores (1)</summary>

- **test(difftest):** A nested item's text absorbed by Emacs's tab in Org export is a known difference ([#511](https://github.com/xheisenbugx/org.nvim/pull/511))

</details>

## [v3.14.0] - 2026-12-18

### Features

- **transclusion:** Take a search target from link types ([#507](https://github.com/xheisenbugx/org.nvim/pull/507))

## [v3.13.1] - 2026-12-18

### Fixes

- **structure:** Keep an inserted block and its heading open ([#503](https://github.com/xheisenbugx/org.nvim/pull/503))
- **archive:** Keep the parent open when tagging a folded headline ARCHIVE ([#502](https://github.com/xheisenbugx/org.nvim/pull/502))

## [v3.13.0] - 2026-12-16

### Features

- **ui:** Support Neovim 0.13 conceal-aware 'wrap' ([#496](https://github.com/xheisenbugx/org.nvim/pull/496))

## [v3.12.3] - 2026-12-15

### Fixes

- **lists:** Keep a list item visible when indenting gives it a deeper fold ([#492](https://github.com/xheisenbugx/org.nvim/pull/492))

## [v3.12.2] - 2026-12-14

### Fixes

- **lists:** Add Normal-mode M-RET item after an item without text ([#487](https://github.com/xheisenbugx/org.nvim/pull/487))
- **fold:** Let edits at the start of a line below a closed fold through ([#488](https://github.com/xheisenbugx/org.nvim/pull/488))

## [v3.12.1] - 2026-12-13

### Fixes

- **export:** Drop a verse's indentation the way Emacs does ([#482](https://github.com/xheisenbugx/org.nvim/pull/482))

<details><summary>Tests, CI and chores (1)</summary>

- **test(checklist):** Freeze clock in repeating task spec ([f82f135](https://github.com/xheisenbugx/org.nvim/commit/f82f135184dd839e0e815a18c0d0546d825f1a01))

</details>

## [v3.12.0] - 2026-12-11

### Features

- **site:** Redesign the org.nvim website as an illustrated field guide ([#477](https://github.com/xheisenbugx/org.nvim/pull/477))

## [v3.11.0] - 2026-12-11

### Features

- **transclusion:** Edit in place of the virtual lines ([#452](https://github.com/xheisenbugx/org.nvim/pull/452))

### Fixes

- **caldav:** Keep the sync baseline when local saves fail ([#453](https://github.com/xheisenbugx/org.nvim/pull/453))
- **refile:** Track and verify the source before deleting it ([#454](https://github.com/xheisenbugx/org.nvim/pull/454))
- **write:** Finish failed hooks before a synchronous retry ([#455](https://github.com/xheisenbugx/org.nvim/pull/455))
- **mobile:** Reject refiling into the source subtree ([#456](https://github.com/xheisenbugx/org.nvim/pull/456))
- **mobile:** Protect pending captures and reject staging collisions ([#457](https://github.com/xheisenbugx/org.nvim/pull/457))
- **mobile:** Retain failed archive requests for retry ([#458](https://github.com/xheisenbugx/org.nvim/pull/458))
- **mobile:** Stop publication when source saves fail ([#459](https://github.com/xheisenbugx/org.nvim/pull/459))
- **refile:** Leave destinations visible in other tabs unsaved ([#461](https://github.com/xheisenbugx/org.nvim/pull/461))
- **agenda:** Invalidate disk caches on file identity changes ([#460](https://github.com/xheisenbugx/org.nvim/pull/460))
- **refile:** Resolve cached copy targets by ID or outline path ([#462](https://github.com/xheisenbugx/org.nvim/pull/462))
- **outline:** Honor odd destination levels in capture and refile ([#463](https://github.com/xheisenbugx/org.nvim/pull/463))
- **capture:** Respect blockwise and exclusive Visual selections ([#464](https://github.com/xheisenbugx/org.nvim/pull/464))
- **date:** Catch up long-overdue hourly repeaters ([#465](https://github.com/xheisenbugx/org.nvim/pull/465))

### Performance

- **bench:** Measure agenda refresh and indexing latency ([#469](https://github.com/xheisenbugx/org.nvim/pull/469))

### Refactors

- **extensions:** Share file operations through org.api ([#471](https://github.com/xheisenbugx/org.nvim/pull/471))

<details><summary>Tests, CI and chores (6)</summary>

- **test(remote):** Detect RPC timeout support on development builds ([#466](https://github.com/xheisenbugx/org.nvim/pull/466))
- **test(table):** Pin unresolved Calc examples to Org 9.8.13 ([#467](https://github.com/xheisenbugx/org.nvim/pull/467))
- **test(parity):** Distinguish partial comparisons from complete matches ([#468](https://github.com/xheisenbugx/org.nvim/pull/468))
- **test(async):** Diagnose interpreter and watcher failures under load ([#470](https://github.com/xheisenbugx/org.nvim/pull/470))
- **test(babel):** Wait for screen to write the pasted output ([#472](https://github.com/xheisenbugx/org.nvim/pull/472))
- **test(cli):** Fix clock JSON assertions across minute boundaries ([#473](https://github.com/xheisenbugx/org.nvim/pull/473))

</details>

## [v3.10.2] - 2026-12-11

### Fixes

- **structure:** Keep the next heading folded on C-RET in Insert mode ([#449](https://github.com/xheisenbugx/org.nvim/pull/449))

## [v3.10.1] - 2026-12-10

### Fixes

- **agenda:** Keep a wide character at the habit graph column ([#445](https://github.com/xheisenbugx/org.nvim/pull/445))

## [v3.10.0] - 2026-12-09

### Features

- **dates:** Show timestamps in the Persian or Islamic calendar ([#439](https://github.com/xheisenbugx/org.nvim/pull/439))

### Fixes

- Build and test cleanly on Neovim 0.13 ([#441](https://github.com/xheisenbugx/org.nvim/pull/441))

## [v3.9.1] - 2026-12-05

### Fixes

- **export:** A reveal.js root URL without a version loads reveal.js 4 plugins ([#435](https://github.com/xheisenbugx/org.nvim/pull/435))

## [v3.9.0] - 2026-12-05

### Features

- **export:** reveal.js back-end, a port of ox-reveal ([#432](https://github.com/xheisenbugx/org.nvim/pull/432))

## [v3.8.0] - 2026-12-02

### Features

- **checklist:** Uncheck RESET_CHECK_BOXES entries when they are marked done ([#428](https://github.com/xheisenbugx/org.nvim/pull/428))

## [v3.7.3] - 2026-11-29

### Fixes

- **difftest:** Stop comparing commands after Emacs raised an error ([#423](https://github.com/xheisenbugx/org.nvim/pull/423)) ([#424](https://github.com/xheisenbugx/org.nvim/pull/424))

## [v3.7.2] - 2026-11-26

### Fixes

- **structure:** Match src/export/verbatim block types case-insensitively ([#420](https://github.com/xheisenbugx/org.nvim/pull/420))

## [v3.7.1] - 2026-11-25

### Fixes

- **lists:** Count only headlines at the toggled level in TODO statistics cookies ([#415](https://github.com/xheisenbugx/org.nvim/pull/415))

<details><summary>Tests, CI and chores (1)</summary>

- **test(views):** Read resized layout before restoring vim.o.columns ([eb0bf90](https://github.com/xheisenbugx/org.nvim/commit/eb0bf9040cda82204b85c3d60067428fc20b210a))

</details>

## [v3.7.0] - 2026-11-23

### Features

- **extensions:** Promote src_lsp to stable ([#393](https://github.com/xheisenbugx/org.nvim/pull/393))
- **config:** Warn on unknown top-level setup() options with suggestions ([#396](https://github.com/xheisenbugx/org.nvim/pull/396))
- **api:** Add api.option() (API 1.5) and decouple extensions from org.config ([#397](https://github.com/xheisenbugx/org.nvim/pull/397))
- **api:** Add API 1.6 helpers and decouple 11 extensions from internal modules ([#400](https://github.com/xheisenbugx/org.nvim/pull/400))
- **mappings:** Add mappings.short_desc for concise keymap descriptions ([#411](https://github.com/xheisenbugx/org.nvim/pull/411))

### Fixes

- **export:** Preserve empty leading text node when indent precedes an object ([#407](https://github.com/xheisenbugx/org.nvim/pull/407))
- **mappings:** Keep \<C-c>\<C-c> working with which-key.nvim ([#410](https://github.com/xheisenbugx/org.nvim/pull/410))

### Performance

- **startup:** Defer statusline, yank, agenda index and guard mode-line check ([#390](https://github.com/xheisenbugx/org.nvim/pull/390))
- **lazy:** Defer heavy facade parts across fold, clock, table, links and columns ([#399](https://github.com/xheisenbugx/org.nvim/pull/399))

### Refactors

- **utils:** Split org.utils into focused domain submodules ([#398](https://github.com/xheisenbugx/org.nvim/pull/398))
- **parser:** Share Org line classifiers and affiliated keyword tables across element, export and lint ([#401](https://github.com/xheisenbugx/org.nvim/pull/401))

<details><summary>Tests, CI and chores (6)</summary>

- **chore(lint):** Sync CI stylua paths, track guide stats and update .gitignore ([#391](https://github.com/xheisenbugx/org.nvim/pull/391))
- **chore(coverage):** Sync coverage_floor.txt with typecheck_strict.txt ([#392](https://github.com/xheisenbugx/org.nvim/pull/392))
- **test(capture):** Wait on screen snapshot instead of RPC and unquarantine capture_visual_spec ([#394](https://github.com/xheisenbugx/org.nvim/pull/394))
- **chore(typecheck):** Fix remaining strict warnings and cover all of lua/org ([#395](https://github.com/xheisenbugx/org.nvim/pull/395))
- **chore(parity):** Measure against Org 9.8.13 ([#409](https://github.com/xheisenbugx/org.nvim/pull/409))
- **test(yank):** Cover clipboard backends and file drop paths ([#408](https://github.com/xheisenbugx/org.nvim/pull/408))

</details>

## [v3.6.1] - 2026-11-21

### Fixes

- **cli:** Append right under a capture's timestamp line ([#387](https://github.com/xheisenbugx/org.nvim/pull/387))

## [v3.6.0] - 2026-11-21

### Performance

- **cli:** Run org mcp's tool calls in its own Neovim (--isolated keeps one per call) ([#383](https://github.com/xheisenbugx/org.nvim/pull/383))

## [v3.5.1] - 2026-11-20

### Fixes

- **cli:** Put multi-line capture text at %? as typed, not like %i ([#379](https://github.com/xheisenbugx/org.nvim/pull/379))

## [v3.5.0] - 2026-11-19

### Features

- **caldav:** Sync on opening and on saving a calendar's file ([#375](https://github.com/xheisenbugx/org.nvim/pull/375))

## [v3.4.0] - 2026-11-18

### Features

- Extensions on org.api 1.3, and :Org log for swallowed errors ([#366](https://github.com/xheisenbugx/org.nvim/pull/366))
- **extensions:** Promote cli, code, diagrams, drill, hugo, journal, literate, lsp, pomodoro, review and timeline to stable ([#368](https://github.com/xheisenbugx/org.nvim/pull/368))

### Fixes

- **lists:** Bullet cycling, C-c C-c and C-c ^ as Emacs does them ([#370](https://github.com/xheisenbugx/org.nvim/pull/370))
- Skip files tagged ARCHIVE, read custom habit notes, ignore backwards clocks ([#369](https://github.com/xheisenbugx/org.nvim/pull/369))

### Performance

- **api:** Cheaper handles and clock dates, and a faster timeline with clocks ([#371](https://github.com/xheisenbugx/org.nvim/pull/371))

<details><summary>Tests, CI and chores (2)</summary>

- **test(parity):** Compare plain-list editing and capture with Emacs output ([#365](https://github.com/xheisenbugx/org.nvim/pull/365))
- **test(babel):** Wait up to 10 s for the Processing sketch to start ([#367](https://github.com/xheisenbugx/org.nvim/pull/367))

</details>

## [v3.3.6] - 2026-11-17

### Fixes

- 50 bugs from a bug hunt across links, capture, agenda, babel, tables, dates and extensions ([#361](https://github.com/xheisenbugx/org.nvim/pull/361))
- **ics:** Give a fetch command that isn't curl `-o FILE URL` again ([#362](https://github.com/xheisenbugx/org.nvim/pull/362))

<details><summary>Tests, CI and chores (2)</summary>

- **test:** Fix the timing flakes in the coverage run, the clock specs and the babel session specs ([#358](https://github.com/xheisenbugx/org.nvim/pull/358))
- **ci:** Open an issue when the merge-back or the weekly coverage run fails ([#359](https://github.com/xheisenbugx/org.nvim/pull/359))

</details>

## [v3.3.5] - 2026-11-16

### Fixes

- **agenda:** Keep a side-by-side agenda window's height on redo ([#356](https://github.com/xheisenbugx/org.nvim/pull/356))

## [v3.3.4] - 2026-11-15

### Fixes

- **mappings:** Don't loop when a key falls back to a \<script> or self-starting global map ([#354](https://github.com/xheisenbugx/org.nvim/pull/354))

## [v3.3.3] - 2026-11-15

### Fixes

- **babel:** A Lua session function prints into the block that calls it ([#350](https://github.com/xheisenbugx/org.nvim/pull/350))
- **caldav:** Say how many tasks a sync left out when todos is off ([#351](https://github.com/xheisenbugx/org.nvim/pull/351))

## [v3.3.2] - 2026-11-11

### Fixes

- **cli:** Parallel commands don't fail when both mkdir tries lose the race ([#346](https://github.com/xheisenbugx/org.nvim/pull/346))

## [v3.3.1] - 2026-11-11

### Fixes

- **lists:** Don't split sections at inline tasks in the item fuzz check ([#344](https://github.com/xheisenbugx/org.nvim/pull/344))

## [v3.3.0] - 2026-11-09

### Features

- **extensions:** Caldav, two-way sync with CalDAV calendars ([#340](https://github.com/xheisenbugx/org.nvim/pull/340))

### Documentation

- **caldav:** Getting started, Google Calendar setup and the messages of a sync ([#341](https://github.com/xheisenbugx/org.nvim/pull/341))

## [v3.2.6] - 2026-11-09

<details><summary>Tests, CI and chores (1)</summary>

- **chore:** Check the README's numbers, add a security policy and the Sponsor button ([#337](https://github.com/xheisenbugx/org.nvim/pull/337))

</details>

## [v3.2.5] - 2026-11-09

### Fixes

- **export:** Keep spliced uninterpreted objects as separate strings ([#334](https://github.com/xheisenbugx/org.nvim/pull/334))
- **babel:** Run a quoted program through PowerShell with the call operator ([#335](https://github.com/xheisenbugx/org.nvim/pull/335))

## [v3.2.4] - 2026-11-07

### Fixes

- **babel:** Run shell commands without sh on Windows ([#330](https://github.com/xheisenbugx/org.nvim/pull/330))

## [v3.2.3] - 2026-11-06

### Fixes

- **images:** Size JPEG, GIF, BMP and WebP previews from their pixels ([#325](https://github.com/xheisenbugx/org.nvim/pull/325))

## [v3.2.2] - 2026-11-03

### Fixes

- **images:** Place side-by-side images right on Neovim with conceal-aware 'wrap' ([#322](https://github.com/xheisenbugx/org.nvim/pull/322))
- **archive:** Ask to create a missing archive directory instead of failing with E212 ([#321](https://github.com/xheisenbugx/org.nvim/pull/321))

## [v3.2.1] - 2026-10-29

### Fixes

- **parser:** Read no clock from a CLOCK line inside a verse block ([#317](https://github.com/xheisenbugx/org.nvim/pull/317))
- **element, babel:** Narrow to block, element motions, C-c : and C-c C-v d like Emacs ([#318](https://github.com/xheisenbugx/org.nvim/pull/318))

<details><summary>Tests, CI and chores (1)</summary>

- **chore:** Verify maps for outline editing and TODO, element coverage, 21 more strict modules ([#315](https://github.com/xheisenbugx/org.nvim/pull/315))

</details>

## [v3.2.0] - 2026-10-28

### Features

- **cli:** Org lsp for other editors, agenda index at startup, extensions ready for promotion ([#313](https://github.com/xheisenbugx/org.nvim/pull/313))

## [v3.1.0] - 2026-10-28

### Features

- Verify-org for every area, scrolling menus, tables like Emacs ([#311](https://github.com/xheisenbugx/org.nvim/pull/311))

<details><summary>Tests, CI and chores (1)</summary>

- **chore(agents):** Verify-org skill, feature map and verify driver ([#308](https://github.com/xheisenbugx/org.nvim/pull/308))

</details>

## [v3.0.0] - 2026-10-28

### ⚠ Breaking changes

- **ui:** Draw all highlighting with the parser engine and make it the default ([#300](https://github.com/xheisenbugx/org.nvim/pull/300))
- **ui:** Remove the syntax highlighter; the parser highlighter is the only one ([#302](https://github.com/xheisenbugx/org.nvim/pull/302))

### Features

- **ui:** Draw emphasis from a port of Emacs fontification (ui.highlighter = "parser") ([#298](https://github.com/xheisenbugx/org.nvim/pull/298))

### Fixes

- **syntax:** Show json and markdown src blocks as typed ([#299](https://github.com/xheisenbugx/org.nvim/pull/299))
- **ui:** Close the parser highlighter's Emacs differences and the [#300](https://github.com/xheisenbugx/org.nvim/pull/300) follow-ups ([#301](https://github.com/xheisenbugx/org.nvim/pull/301))
- **config:** No removed-option warning for ui.highlighter, which no release had ([#303](https://github.com/xheisenbugx/org.nvim/pull/303))
- **ui:** A #+begin_src line in a raw block no longer colours what follows ([#304](https://github.com/xheisenbugx/org.nvim/pull/304))
- About 50 bugs from an area-by-area comparison with Emacs Org 9.8.10 ([#305](https://github.com/xheisenbugx/org.nvim/pull/305))

## [v2.16.3] - 2026-10-26

### Fixes

- **lists, export:** Match Emacs on ill-formed list parents and lone line breaks ([#296](https://github.com/xheisenbugx/org.nvim/pull/296))

## [v2.16.2] - 2026-10-23

### Fixes

- **fold:** Make Tab cycle reliably inside closed folds and around short child folds ([#292](https://github.com/xheisenbugx/org.nvim/pull/292))

## [v2.16.1] - 2026-10-22

### Fixes

- **agenda:** Make `0 r` show every TODO keyword ([#290](https://github.com/xheisenbugx/org.nvim/pull/290))

## [v2.16.0] - 2026-10-22

### Features

- LSP completion/formatting/hints/lenses, src block LSP, sticky context, plugin adapters, more Babel sessions, in-place capture and [#285](https://github.com/xheisenbugx/org.nvim/pull/285) follow-ups ([#287](https://github.com/xheisenbugx/org.nvim/pull/287))

## [v2.15.0] - 2026-10-21

### Features

- Review batch — attachment export, more Babel languages, health, docs, tutor, CI and refactors ([#285](https://github.com/xheisenbugx/org.nvim/pull/285))

## [v2.14.4] - 2026-10-21

### Fixes

- **columns:** Keep the leader and which-key working after the overlay view ([#283](https://github.com/xheisenbugx/org.nvim/pull/283))

<details><summary>Tests, CI and chores (1)</summary>

- **chore(parity):** Measure against Org 9.8.12 ([#280](https://github.com/xheisenbugx/org.nvim/pull/280))

</details>

## [v2.14.3] - 2026-10-19

### Fixes

- **agenda:** Outline path echo matches Emacs ([#278](https://github.com/xheisenbugx/org.nvim/pull/278))

## [v2.14.2] - 2026-10-18

### Fixes

- **export:** LaTeX verse blank lines match Emacs ([#274](https://github.com/xheisenbugx/org.nvim/pull/274))

## [v2.14.1] - 2026-10-14

### Fixes

- C-RET blank line and repeat SCHEDULED removal match Emacs ([#271](https://github.com/xheisenbugx/org.nvim/pull/271))

## [v2.14.0] - 2026-10-14

### Features

- **cli:** MCP for AI agents: add, append, set title, compact results, prompts ([#264](https://github.com/xheisenbugx/org.nvim/pull/264))
- **capture:** Newest-first date trees with datetree = { reversed = true } ([#268](https://github.com/xheisenbugx/org.nvim/pull/268))

### Fixes

- **links:** File prompt completion keeps ~, .. and $VAR as typed ([#269](https://github.com/xheisenbugx/org.nvim/pull/269))

## [v2.13.0] - 2026-10-13

### Features

- Publish releases to LuaRocks ([#262](https://github.com/xheisenbugx/org.nvim/pull/262))
- **cli:** MCP server (org mcp) ([#261](https://github.com/xheisenbugx/org.nvim/pull/261))

### Fixes

- **capture:** C-c C-k waits for its second key in Insert mode ([#260](https://github.com/xheisenbugx/org.nvim/pull/260))

## [v2.12.2] - 2026-10-12

### Fixes

- **capture:** C-c C-k, C-c C-c and C-c C-w work from Insert mode ([#258](https://github.com/xheisenbugx/org.nvim/pull/258))

## [v2.12.1] - 2026-10-12

<details><summary>Tests, CI and chores (1)</summary>

- **chore(parity):** Measure against Org 9.8.11 ([#256](https://github.com/xheisenbugx/org.nvim/pull/256))

</details>

## [v2.12.0] - 2026-10-12

### Features

- **tutor:** Six new lessons and a playground with captions, progress and follow-along ([#252](https://github.com/xheisenbugx/org.nvim/pull/252))

### Fixes

- Difftest differences from Emacs ([#251](https://github.com/xheisenbugx/org.nvim/pull/251)) ([#254](https://github.com/xheisenbugx/org.nvim/pull/254))

## [v2.11.0] - 2026-10-11

### Fixes

- Empty Emacs known-differences list, nvim-orgmode migration, reload on change, strict types for most of the code ([#248](https://github.com/xheisenbugx/org.nvim/pull/248))
- Priority wrap-around, references in quoted formula strings, {{{n}}} in export keywords ([#249](https://github.com/xheisenbugx/org.nvim/pull/249))

## [v2.10.0] - 2026-10-11

### Fixes

- Emacs-parity fixes from new differential tests, strict types, faster first open and agenda, :checkhealth sections ([#246](https://github.com/xheisenbugx/org.nvim/pull/246))

## [v2.9.1] - 2026-10-11

### Fixes

- Difftest differences from Emacs ([#243](https://github.com/xheisenbugx/org.nvim/pull/243)) ([#244](https://github.com/xheisenbugx/org.nvim/pull/244))

## [v2.9.0] - 2026-10-10

### Features

- **pickers:** \<M-CR> takes the typed text even when entries match ([#241](https://github.com/xheisenbugx/org.nvim/pull/241))

### Fixes

- Difftest differences from [#238](https://github.com/xheisenbugx/org.nvim/pull/238) (fuzzy link target, imaginary hline, planning-range blocks) ([#240](https://github.com/xheisenbugx/org.nvim/pull/240))

### Documentation

- **links:** Explain the gap a wrapped line leaves for a hidden link target ([#237](https://github.com/xheisenbugx/org.nvim/pull/237))

## [v2.8.0] - 2026-10-09

### Features

- **site:** Redesign the playground page ([#235](https://github.com/xheisenbugx/org.nvim/pull/235))

## [v2.7.0] - 2026-10-09

### Features

- Journal extension, :Org preview, docs playground, nightly Emacs difftest, extension promotion ([#227](https://github.com/xheisenbugx/org.nvim/pull/227))

### Fixes

- **pickers:** Send the selection to the quickfix list with \<C-q> ([#232](https://github.com/xheisenbugx/org.nvim/pull/232))

## [v2.6.1] - 2026-10-09

### Fixes

- **mappings:** Label the Emacs C-c C-x / C-c C-v groups for which-key ([#229](https://github.com/xheisenbugx/org.nvim/pull/229))

## [v2.6.0] - 2026-10-08

### Features

- **pickers:** Send chosen places to the quickfix list ([#225](https://github.com/xheisenbugx/org.nvim/pull/225))

## [v2.5.0] - 2026-10-08

### Features

- **pickers:** Add picker_opts and split / vsplit / tab keys ([#222](https://github.com/xheisenbugx/org.nvim/pull/222))

### Fixes

- **links:** Move the cursor through concealed link text like Emacs ([#223](https://github.com/xheisenbugx/org.nvim/pull/223))

## [v2.4.1] - 2026-10-07

### Fixes

- 56 bugs from a bug hunt across core, agenda, export, tables and extensions ([#219](https://github.com/xheisenbugx/org.nvim/pull/219))

## [v2.4.0] - 2026-10-07

### Features

- **timeline:** Add an hour zoom that shows about a week ([#216](https://github.com/xheisenbugx/org.nvim/pull/216))
- **agenda:** Add a per-item `filter` to agenda blocks ([#217](https://github.com/xheisenbugx/org.nvim/pull/217))

### Documentation

- Explain installing without lazy.nvim ([#215](https://github.com/xheisenbugx/org.nvim/pull/215))

## [v2.3.3] - 2026-10-07

### Documentation

- Add a star history section to the README ([#210](https://github.com/xheisenbugx/org.nvim/pull/210))

## [v2.3.2] - 2026-10-07

### Fixes

- **fold:** End the TAB cycle when the cursor moves ([#208](https://github.com/xheisenbugx/org.nvim/pull/208))

## [v2.3.1] - 2026-10-06

### Fixes

- **fold:** Update folds whose levels an edit changed away from it ([#205](https://github.com/xheisenbugx/org.nvim/pull/205))
- **actions:** Show Vim's error for a failed key, not a Lua traceback ([#206](https://github.com/xheisenbugx/org.nvim/pull/206))

## [v2.3.0] - 2026-10-05

### Features

- Hugo export (ox-hugo port) and interactive :Org tutor ([#202](https://github.com/xheisenbugx/org.nvim/pull/202))

## [v2.2.0] - 2026-10-05

### Features

- Background agenda index, async babel and export, outline symbols, strict core types, module splits ([#194](https://github.com/xheisenbugx/org.nvim/pull/194))
- **textobjects:** Element, list item, table, link and timestamp objects; counts repeat edits ([#195](https://github.com/xheisenbugx/org.nvim/pull/195))
- **babel:** Show a running block's output live below it ([#196](https://github.com/xheisenbugx/org.nvim/pull/196))
- **commands:** Live 'inccommand' previews for :Org subcommands ([#197](https://github.com/xheisenbugx/org.nvim/pull/197))
- **syntax:** Highlight src blocks with tree-sitter when a parser exists ([#198](https://github.com/xheisenbugx/org.nvim/pull/198))
- **remote:** Run CLI and org-protocol requests in the running Neovim ([#199](https://github.com/xheisenbugx/org.nvim/pull/199))

### Performance

- **agenda:** Parse agenda files on worker threads in the background ([#200](https://github.com/xheisenbugx/org.nvim/pull/200))

## [v2.1.0] - 2026-10-04

### Features

- **keys:** Repeat org edits with . (dot-repeat) ([#184](https://github.com/xheisenbugx/org.nvim/pull/184))

### Fixes

- **keys:** Dot-repeat keeps the cursor when a fold is closed ([#185](https://github.com/xheisenbugx/org.nvim/pull/185))

## [v2.0.6] - 2026-10-04

### Fixes

- **site:** Render the manual's key and option lists as tables ([#182](https://github.com/xheisenbugx/org.nvim/pull/182))

## [v2.0.5] - 2026-10-04

### Fixes

- **agenda:** Every column view cell can be reached with the cursor ([#171](https://github.com/xheisenbugx/org.nvim/pull/171))

### Refactors

- **links:** Split links.lua into parse, search, open, shell, store, insert and commands ([#172](https://github.com/xheisenbugx/org.nvim/pull/172))
- **clock:** Split clock.lua into lua/org/clock/ by concern ([#176](https://github.com/xheisenbugx/org.nvim/pull/176))
- **capture:** Split capture.lua into templates, expand, target, place, session and buffer ([#175](https://github.com/xheisenbugx/org.nvim/pull/175))
- **fold:** Split fold.lua into lua/org/fold/ by concern ([#178](https://github.com/xheisenbugx/org.nvim/pull/178))
- **table:** Split table.lua into command parts ([#174](https://github.com/xheisenbugx/org.nvim/pull/174))
- **structure:** Split structure.lua into lua/org/structure/ parts ([#173](https://github.com/xheisenbugx/org.nvim/pull/173))

<details><summary>Tests, CI and chores (1)</summary>

- **chore(typecheck):** Strict nil and type checks for api/ and parser.lua ([#177](https://github.com/xheisenbugx/org.nvim/pull/177))

</details>

## [v2.0.4] - 2026-10-04

### Fixes

- **agenda:** r turns column view back on when view_columns_initially is set ([#165](https://github.com/xheisenbugx/org.nvim/pull/165))
- **agenda:** e on a DEADLINE or SCHEDULED column cell opens the date prompt ([#166](https://github.com/xheisenbugx/org.nvim/pull/166))
- **agenda:** Column view shows a parent's summary of its children ([#167](https://github.com/xheisenbugx/org.nvim/pull/167))
- **menu:** Don't show default keys when mappings.disable_all is set ([#168](https://github.com/xheisenbugx/org.nvim/pull/168))
- **agenda:** The tag filter prompt says Esc quits ([#169](https://github.com/xheisenbugx/org.nvim/pull/169))

<details><summary>Tests, CI and chores (1)</summary>

- **chore(changelog):** Don't capitalize a one-letter key at the start of a title ([bc37564](https://github.com/xheisenbugx/org.nvim/commit/bc37564eee0133c8fe060e65a446614c73ca9e2e))

</details>

## [v2.0.3] - 2026-10-03

### Fixes

- **fold:** The archived subtree message names the force-cycle key ([#156](https://github.com/xheisenbugx/org.nvim/pull/156))
- **fold:** VISIBILITY all leaves drawers open under nohidedrawers ([#157](https://github.com/xheisenbugx/org.nvim/pull/157))
- **export:** HTML export keeps going on a search link to a non-org file ([#158](https://github.com/xheisenbugx/org.nvim/pull/158))
- **agenda:** Column view shows values the way the column view does ([#160](https://github.com/xheisenbugx/org.nvim/pull/160))
- **agenda:** A custom command's settings set its column view format ([#162](https://github.com/xheisenbugx/org.nvim/pull/162))
- **tags:** The fast tag selection footer says Esc quits ([#161](https://github.com/xheisenbugx/org.nvim/pull/161))

### Documentation

- **examples:** The tutorial's ddg link encodes its search words ([#155](https://github.com/xheisenbugx/org.nvim/pull/155))

<details><summary>Tests, CI and chores (2)</summary>

- **ci:** Time the perf specs alone and split the Windows run over three runners ([#153](https://github.com/xheisenbugx/org.nvim/pull/153))
- **test(agenda):** The custom command column spec expects DEADLINE shown inactive ([#164](https://github.com/xheisenbugx/org.nvim/pull/164))

</details>

## [v2.0.2] - 2026-10-03

### Fixes

- **agenda:** . keeps the span and moves to today ([#140](https://github.com/xheisenbugx/org.nvim/pull/140))
- **timestamps:** A repeated insert right after a timestamp makes a range ([#144](https://github.com/xheisenbugx/org.nvim/pull/144))
- **links:** Store a link to a target at the start or end of a line ([#150](https://github.com/xheisenbugx/org.nvim/pull/150))
- **links:** A target inside a link's description isn't the link's target ([#145](https://github.com/xheisenbugx/org.nvim/pull/145))
- **columns:** A stores allowed values where Emacs does ([#148](https://github.com/xheisenbugx/org.nvim/pull/148))
- **ui:** Pickers are wide enough for their title and footer ([#142](https://github.com/xheisenbugx/org.nvim/pull/142))
- **capture:** Capture from Visual mode with the selection as %i ([#147](https://github.com/xheisenbugx/org.nvim/pull/147))
- **babel:** One-line message for a cached result ([#146](https://github.com/xheisenbugx/org.nvim/pull/146))
- **completion:** Custom IDs complete after [[# with omnifunc ([#149](https://github.com/xheisenbugx/org.nvim/pull/149))
- **core:** Keep typed-ahead keys when leaving Visual mode ([#143](https://github.com/xheisenbugx/org.nvim/pull/143))
- **export:** Multi-step PDF compiles no longer crash ([#141](https://github.com/xheisenbugx/org.nvim/pull/141))
- **fold:** C-c C-c on a #+ line keeps the folds, :edit applies #+STARTUP again ([#139](https://github.com/xheisenbugx/org.nvim/pull/139))

### Documentation

- **tutorial:** Make every exercise work as written ([#151](https://github.com/xheisenbugx/org.nvim/pull/151))

## [v2.0.1] - 2026-10-03

### Fixes

- **calendar:** Hint q/Esc to cancel, like the other menus ([#137](https://github.com/xheisenbugx/org.nvim/pull/137))

## [v2.0.0] - 2026-10-03

### ⚠ Breaking changes

- Public API, pickers, CLI JSON envelope, docs site, CI checks, perf budgets and module splits ([#135](https://github.com/xheisenbugx/org.nvim/pull/135))

## [v1.2.5] - 2026-10-02

### Fixes

- **ui:** Quit menus and views with q as well as Esc, unless q is taken ([#132](https://github.com/xheisenbugx/org.nvim/pull/132))
- **tests:** Stop two specs failing near a week or month end ([#134](https://github.com/xheisenbugx/org.nvim/pull/134))

## [v1.2.4] - 2026-10-02

### Fixes

- **agenda:** Don't add the file a TODO change edits to the buffer list ([#130](https://github.com/xheisenbugx/org.nvim/pull/130))

## [v1.2.3] - 2026-10-02

### Documentation

- **readme:** Check every claim against the code; fix(health): pandoc and PDF checks ([#127](https://github.com/xheisenbugx/org.nvim/pull/127))

## [v1.2.2] - 2026-10-02

### Fixes

- **ui:** Rendering sweep: folding, highlighting, concealing and display bugs ([#125](https://github.com/xheisenbugx/org.nvim/pull/125))

## [v1.2.1] - 2026-10-02

### Fixes

- **syntax:** Don't highlight headline stars as bold markup ([#120](https://github.com/xheisenbugx/org.nvim/pull/120))
- **syntax:** Keep highlighting on long paragraph lines (E363) ([#122](https://github.com/xheisenbugx/org.nvim/pull/122))
- **fold:** Keep a folded headline's highlighting ([#123](https://github.com/xheisenbugx/org.nvim/pull/123))

## [v1.2.0] - 2026-10-02

### Features

- Emacs parity fixtures, source lint, extmark positions, in-place agenda updates, caches, fuzzing, write hooks, faster startup ([#113](https://github.com/xheisenbugx/org.nvim/pull/113))

### Fixes

- **test:** Wait for async shell links to finish before checking output ([#116](https://github.com/xheisenbugx/org.nvim/pull/116))

### Documentation

- Move the README media to the media branch ([#115](https://github.com/xheisenbugx/org.nvim/pull/115))

<details><summary>Tests, CI and chores (1)</summary>

- **ci:** Run spec files in parallel worker processes ([#114](https://github.com/xheisenbugx/org.nvim/pull/114))

</details>

## [v1.1.0] - 2026-10-01

### Features

- **notifications:** Windows toast notifications through powershell.exe ([#107](https://github.com/xheisenbugx/org.nvim/pull/107))
- Windows support: the specs pass on Windows, and the fixes that took ([#106](https://github.com/xheisenbugx/org.nvim/pull/106))

### Fixes

- Treat Windows drive and UNC paths as absolute, and find home without $HOME ([#108](https://github.com/xheisenbugx/org.nvim/pull/108))
- Write files with LF line endings on Windows too ([#109](https://github.com/xheisenbugx/org.nvim/pull/109))
- Plugin-wide review — security, data-loss, parity and performance fixes ([#110](https://github.com/xheisenbugx/org.nvim/pull/110))

## [v1.0.1] - 2026-10-01

### Documentation

- Drop the mentions of the gcal extension ([#98](https://github.com/xheisenbugx/org.nvim/pull/98))
- License org.nvim under MIT ([#99](https://github.com/xheisenbugx/org.nvim/pull/99))
- Mark each extension as stable or experimental ([#103](https://github.com/xheisenbugx/org.nvim/pull/103))

<details><summary>Tests, CI and chores (4)</summary>

- **chore:** Add issue forms and a pull request template ([#100](https://github.com/xheisenbugx/org.nvim/pull/100))
- **chore:** Group the release notes by kind of change ([#101](https://github.com/xheisenbugx/org.nvim/pull/101))
- **ci:** Check formatting with stylua 2.5.2 ([#102](https://github.com/xheisenbugx/org.nvim/pull/102))
- **test(sidebar):** Freeze the clock in the pomodoro phase spec ([#105](https://github.com/xheisenbugx/org.nvim/pull/105))

</details>

## [v1.0.0] - 2026-10-01

### ⚠ Breaking changes

- Require Neovim 0.11 ([#89](https://github.com/xheisenbugx/org.nvim/pull/89))

### Features

- Core: config, date engine, parser, edit primitives, actions, mappings, test runner ([e004c1a](https://github.com/xheisenbugx/org.nvim/commit/e004c1a6cc384df67ac83841ea23d2d390c0403a))
- Add feature modules: structure, folding, lists, TODO/clock/dates, agenda, capture/links/refile/archive, tables/babel/export, syntax, completion ([8c7dd7f](https://github.com/xheisenbugx/org.nvim/commit/8c7dd7fddcf37ced5296603ff4189b18bd6d7777))
- **mappings:** Promote/demote headings with Alt+Left/Right ([#2](https://github.com/xheisenbugx/org.nvim/pull/2))
- **mappings:** Emacs Org keybindings (C-c C-t, C-RET, C-c C-x …) ([#5](https://github.com/xheisenbugx/org.nvim/pull/5))
- **table:** Emacs-compatible spreadsheet formulas ([#8](https://github.com/xheisenbugx/org.nvim/pull/8))
- Close Emacs Org 9.8 parity gaps across tables, structure, TODO/clock, agenda and babel/export ([#13](https://github.com/xheisenbugx/org.nvim/pull/13))
- **babel:** Sessions, evaluating :var references and Emacs parity ([#16](https://github.com/xheisenbugx/org.nvim/pull/16))
- **clock:** Emacs parity for clocking, clock tables and resolving ([#17](https://github.com/xheisenbugx/org.nvim/pull/17))
- Emacs Org 9.8 parity review: bugs, Emacs defaults, missing features, documented gaps ([#19](https://github.com/xheisenbugx/org.nvim/pull/19))
- **agenda:** Support %%(org-calendar-holiday) with Emacs's holiday lists ([#23](https://github.com/xheisenbugx/org.nvim/pull/23))
- **health:** Check that the terminal can send the keys org maps ([#24](https://github.com/xheisenbugx/org.nvim/pull/24))
- **health:** Check kitty, WezTerm and Alacritty keys too ([#25](https://github.com/xheisenbugx/org.nvim/pull/25))
- **ui:** Inline image and LaTeX previews (vim.ui.img, with snacks/image.nvim fallback) ([#29](https://github.com/xheisenbugx/org.nvim/pull/29))
- **ui:** Bring image and LaTeX previews to Emacs parity ([#30](https://github.com/xheisenbugx/org.nvim/pull/30))
- Group the g? keymap help by topic ([#39](https://github.com/xheisenbugx/org.nvim/pull/39))
- **agenda:** Evaluate side-effect-free Elisp in diary sexps ([#42](https://github.com/xheisenbugx/org.nvim/pull/42))
- **babel:** Honor :async on session blocks like Emacs ([#43](https://github.com/xheisenbugx/org.nvim/pull/43))
- **calendar:** Redesign the date picker ([#44](https://github.com/xheisenbugx/org.nvim/pull/44))
- Close the Emacs Org parity roadmap gaps ([#45](https://github.com/xheisenbugx/org.nvim/pull/45))
- Close the roadmap and org-differences parity gaps (round 4) ([#47](https://github.com/xheisenbugx/org.nvim/pull/47))
- Measured Emacs Org 9.8.10 parity and the missing features (round 5) ([#72](https://github.com/xheisenbugx/org.nvim/pull/72))
- **ui:** Floating choice lists and clearer key menus ([#73](https://github.com/xheisenbugx/org.nvim/pull/73))
- **extensions:** Load optional built-in extensions from setup ([#66](https://github.com/xheisenbugx/org.nvim/pull/66))
- **roam:** Add an optional org-roam extension ([#71](https://github.com/xheisenbugx/org.nvim/pull/71))
- **present:** Slideshows of org buffers, like org-present ([#68](https://github.com/xheisenbugx/org.nvim/pull/68))
- **ql, super-agenda:** Add org-ql and org-super-agenda extensions ([#69](https://github.com/xheisenbugx/org.nvim/pull/69))
- **extensions:** 16 opt-in extensions beyond Emacs parity ([#82](https://github.com/xheisenbugx/org.nvim/pull/82))
- **version:** Take the release from the latest git tag ([#91](https://github.com/xheisenbugx/org.nvim/pull/91))

### Fixes

- **syntax:** Show only the description of links with one ([#1](https://github.com/xheisenbugx/org.nvim/pull/1))
- **utils:** Load buffers despite existing swap files ([#3](https://github.com/xheisenbugx/org.nvim/pull/3))
- **ui:** Draw decorations at redraw time to stop icon flicker ([#6](https://github.com/xheisenbugx/org.nvim/pull/6))
- **ui:** Quit menus with Esc so q can be a menu key ([#7](https://github.com/xheisenbugx/org.nvim/pull/7))
- **priority:** Don't scroll when a key removes the priority ([#10](https://github.com/xheisenbugx/org.nvim/pull/10))
- **table:** Map \<M-Up>/\<M-Down> to move rows ([#12](https://github.com/xheisenbugx/org.nvim/pull/12))
- **lists:** Normal-mode M-RET at column 0 of an item adds the item after it ([#21](https://github.com/xheisenbugx/org.nvim/pull/21))
- **ui:** Indent mode draws bullets and hidden stars over the stars ([#22](https://github.com/xheisenbugx/org.nvim/pull/22))
- **ui:** Draw snacks/image.nvim previews at the link, not after it ([#31](https://github.com/xheisenbugx/org.nvim/pull/31))
- Address review findings on [#36](https://github.com/xheisenbugx/org.nvim/pull/36) ([#37](https://github.com/xheisenbugx/org.nvim/pull/37))
- Preserve Org data and implement parity follow-ups ([#40](https://github.com/xheisenbugx/org.nvim/pull/40))
- **columns:** Keep cell faces off separators and hide fold bands ([#46](https://github.com/xheisenbugx/org.nvim/pull/46))
- **agenda:** Take the time of a \<%%(...)> stamp from the sexp ([#49](https://github.com/xheisenbugx/org.nvim/pull/49))
- **babel:** Only evaluate inline code that is a real object ([#60](https://github.com/xheisenbugx/org.nvim/pull/60))
- **table:** Add Calc floats in decimal and round times of day ([#64](https://github.com/xheisenbugx/org.nvim/pull/64))
- **mappings:** Don't fall back to the key after removing a date or toggling off ([#63](https://github.com/xheisenbugx/org.nvim/pull/63))
- **mappings:** Move todo_select to \<prefix>S so it is no prefix of the table keys ([#62](https://github.com/xheisenbugx/org.nvim/pull/62))
- **agenda:** Skip timestamps in comments and verbatim blocks ([#61](https://github.com/xheisenbugx/org.nvim/pull/61))
- **table:** Named columns after a row reference and in formula order ([#59](https://github.com/xheisenbugx/org.nvim/pull/59))
- **structure:** Sort entries when the last child is followed by a blank line ([#51](https://github.com/xheisenbugx/org.nvim/pull/51))
- **export:** Print a target's list ordinal in ASCII link notes ([#58](https://github.com/xheisenbugx/org.nvim/pull/58))
- **entities:** First duplicate wins, show only one-character symbols ([#56](https://github.com/xheisenbugx/org.nvim/pull/56))
- **mappings:** Map insert_drawer in Visual mode ([#55](https://github.com/xheisenbugx/org.nvim/pull/55))
- **export:** Honour visible-only and root properties in subtree exports ([#54](https://github.com/xheisenbugx/org.nvim/pull/54))
- **capture:** Keep prompting after %^g on a heading line ([#53](https://github.com/xheisenbugx/org.nvim/pull/53))
- **mappings:** Give \<C-c>\<C-x>\<C-r> to toggle_radio_button only ([#57](https://github.com/xheisenbugx/org.nvim/pull/57))
- **keymaps:** Let agenda keys wait for leader maps; free G in the agenda ([#74](https://github.com/xheisenbugx/org.nvim/pull/74))
- **notifications:** Send each reminder once, from one Neovim ([#79](https://github.com/xheisenbugx/org.nvim/pull/79))
- **roam:** Insert-mode links, backlinks window navigation and faster lookups ([#81](https://github.com/xheisenbugx/org.nvim/pull/81))
- **table:** Round exact ties to even in formula formats ([#93](https://github.com/xheisenbugx/org.nvim/pull/93))
- **special:** Keep the edit buffer when its source lines were deleted ([#92](https://github.com/xheisenbugx/org.nvim/pull/92))
- Hash strings with NUL bytes when sha256() rejects them ([#90](https://github.com/xheisenbugx/org.nvim/pull/90))
- **babel:** Run C# programs with DOTNET_ROOT of the SDK that built them ([#88](https://github.com/xheisenbugx/org.nvim/pull/88))
- **date:** Make local time follow a TZ changed at runtime on glibc ([#85](https://github.com/xheisenbugx/org.nvim/pull/85))

### Performance

- Keep editing fast in large Org files ([#48](https://github.com/xheisenbugx/org.nvim/pull/48))
- **agenda:** Cache hot paths of multi-file views ([#95](https://github.com/xheisenbugx/org.nvim/pull/95))

### Documentation

- Add documentation (README, :h org.nvim), tutorial, health check refinements ([6476d3b](https://github.com/xheisenbugx/org.nvim/commit/6476d3b3c3b4ef77e0b5cc8a7bfca661381908b8))
- Use real repository name in install snippets ([095a2fb](https://github.com/xheisenbugx/org.nvim/commit/095a2fbb2772357a21870c77140295cf505dac4f))
- Rename repository to org.nvim ([030f5e0](https://github.com/xheisenbugx/org.nvim/commit/030f5e0d8e4e9d6b4f1bc3563f291847b1d5f07c))
- Refresh README, add CONTRIBUTING guide and doc quick start ([#4](https://github.com/xheisenbugx/org.nvim/pull/4))
- **examples:** Expand the tutorial into a section per feature ([#9](https://github.com/xheisenbugx/org.nvim/pull/9))
- Note tmux extended-keys requirement for \<S-CR> ([#14](https://github.com/xheisenbugx/org.nvim/pull/14))
- LuaLS types for setup() options + fixes for bugs they surfaced ([#15](https://github.com/xheisenbugx/org.nvim/pull/15))
- **readme:** Add Ko-fi link ([#26](https://github.com/xheisenbugx/org.nvim/pull/26))
- **readme:** Show every feature with GIFs and screenshots ([#27](https://github.com/xheisenbugx/org.nvim/pull/27))
- **readme:** Add demos for lists, table editing and more ([#28](https://github.com/xheisenbugx/org.nvim/pull/28))
- Explain where image previews work (tmux, Neovim version, terminals) ([#32](https://github.com/xheisenbugx/org.nvim/pull/32))
- **readme:** Explain why org.nvim exists next to nvim-orgmode ([#33](https://github.com/xheisenbugx/org.nvim/pull/33))
- **readme:** Add demos for heading jumps, timers, reminders and more ([#34](https://github.com/xheisenbugx/org.nvim/pull/34))
- **readme:** Drop the "And the rest" screenshots ([#35](https://github.com/xheisenbugx/org.nvim/pull/35))
- Add a parity scorecard to the README ([#41](https://github.com/xheisenbugx/org.nvim/pull/41))
- **examples:** One hands-on org file per feature area ([#50](https://github.com/xheisenbugx/org.nvim/pull/50))
- Fix \<C-c>\<C-y> result format and clock timestamp keys ([#52](https://github.com/xheisenbugx/org.nvim/pull/52))
- Add AGENTS.md with guidance for coding agents ([#65](https://github.com/xheisenbugx/org.nvim/pull/65))
- Add project logo ([#67](https://github.com/xheisenbugx/org.nvim/pull/67))
- **readme:** Bring the README up to date ([#76](https://github.com/xheisenbugx/org.nvim/pull/76))
- Use the new app-icon logo ([#77](https://github.com/xheisenbugx/org.nvim/pull/77))
- **media:** Re-record the README GIFs and screenshots after the UI update ([#78](https://github.com/xheisenbugx/org.nvim/pull/78))

<details><summary>Tests, CI and chores (5)</summary>

- **ci:** Run tests on pull requests and release from release branches ([#83](https://github.com/xheisenbugx/org.nvim/pull/83))
- **test:** Fail a describe whose body errors without leaking it into later files ([#94](https://github.com/xheisenbugx/org.nvim/pull/94))
- **test(health):** Wait for :checkhealth to finish on Neovim 0.13 ([#86](https://github.com/xheisenbugx/org.nvim/pull/86))
- **test(ctags):** Record the fake ctags arguments with printf, not echo ([#84](https://github.com/xheisenbugx/org.nvim/pull/84))
- **style:** Format the code base with stylua and make lint pass ([#96](https://github.com/xheisenbugx/org.nvim/pull/96))

</details>

[v3.14.3]: https://github.com/xheisenbugx/org.nvim/compare/v3.14.2...v3.14.3
[v3.14.2]: https://github.com/xheisenbugx/org.nvim/compare/v3.14.1...v3.14.2
[v3.14.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.14.0...v3.14.1
[v3.14.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.13.1...v3.14.0
[v3.13.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.13.0...v3.13.1
[v3.13.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.12.3...v3.13.0
[v3.12.3]: https://github.com/xheisenbugx/org.nvim/compare/v3.12.2...v3.12.3
[v3.12.2]: https://github.com/xheisenbugx/org.nvim/compare/v3.12.1...v3.12.2
[v3.12.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.12.0...v3.12.1
[v3.12.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.11.0...v3.12.0
[v3.11.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.10.2...v3.11.0
[v3.10.2]: https://github.com/xheisenbugx/org.nvim/compare/v3.10.1...v3.10.2
[v3.10.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.10.0...v3.10.1
[v3.10.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.9.1...v3.10.0
[v3.9.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.9.0...v3.9.1
[v3.9.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.8.0...v3.9.0
[v3.8.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.7.3...v3.8.0
[v3.7.3]: https://github.com/xheisenbugx/org.nvim/compare/v3.7.2...v3.7.3
[v3.7.2]: https://github.com/xheisenbugx/org.nvim/compare/v3.7.1...v3.7.2
[v3.7.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.7.0...v3.7.1
[v3.7.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.6.1...v3.7.0
[v3.6.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.6.0...v3.6.1
[v3.6.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.5.1...v3.6.0
[v3.5.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.5.0...v3.5.1
[v3.5.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.4.0...v3.5.0
[v3.4.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.6...v3.4.0
[v3.3.6]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.5...v3.3.6
[v3.3.5]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.4...v3.3.5
[v3.3.4]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.3...v3.3.4
[v3.3.3]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.2...v3.3.3
[v3.3.2]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.1...v3.3.2
[v3.3.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.3.0...v3.3.1
[v3.3.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.6...v3.3.0
[v3.2.6]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.5...v3.2.6
[v3.2.5]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.4...v3.2.5
[v3.2.4]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.3...v3.2.4
[v3.2.3]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.2...v3.2.3
[v3.2.2]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.1...v3.2.2
[v3.2.1]: https://github.com/xheisenbugx/org.nvim/compare/v3.2.0...v3.2.1
[v3.2.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.1.0...v3.2.0
[v3.1.0]: https://github.com/xheisenbugx/org.nvim/compare/v3.0.0...v3.1.0
[v3.0.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.16.3...v3.0.0
[v2.16.3]: https://github.com/xheisenbugx/org.nvim/compare/v2.16.2...v2.16.3
[v2.16.2]: https://github.com/xheisenbugx/org.nvim/compare/v2.16.1...v2.16.2
[v2.16.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.16.0...v2.16.1
[v2.16.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.15.0...v2.16.0
[v2.15.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.14.4...v2.15.0
[v2.14.4]: https://github.com/xheisenbugx/org.nvim/compare/v2.14.3...v2.14.4
[v2.14.3]: https://github.com/xheisenbugx/org.nvim/compare/v2.14.2...v2.14.3
[v2.14.2]: https://github.com/xheisenbugx/org.nvim/compare/v2.14.1...v2.14.2
[v2.14.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.14.0...v2.14.1
[v2.14.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.13.0...v2.14.0
[v2.13.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.12.2...v2.13.0
[v2.12.2]: https://github.com/xheisenbugx/org.nvim/compare/v2.12.1...v2.12.2
[v2.12.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.12.0...v2.12.1
[v2.12.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.11.0...v2.12.0
[v2.11.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.10.0...v2.11.0
[v2.10.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.9.1...v2.10.0
[v2.9.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.9.0...v2.9.1
[v2.9.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.8.0...v2.9.0
[v2.8.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.7.0...v2.8.0
[v2.7.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.6.1...v2.7.0
[v2.6.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.6.0...v2.6.1
[v2.6.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.5.0...v2.6.0
[v2.5.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.4.1...v2.5.0
[v2.4.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.4.0...v2.4.1
[v2.4.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.3.3...v2.4.0
[v2.3.3]: https://github.com/xheisenbugx/org.nvim/compare/v2.3.2...v2.3.3
[v2.3.2]: https://github.com/xheisenbugx/org.nvim/compare/v2.3.1...v2.3.2
[v2.3.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.3.0...v2.3.1
[v2.3.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.2.0...v2.3.0
[v2.2.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.1.0...v2.2.0
[v2.1.0]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.6...v2.1.0
[v2.0.6]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.5...v2.0.6
[v2.0.5]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.4...v2.0.5
[v2.0.4]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.3...v2.0.4
[v2.0.3]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.2...v2.0.3
[v2.0.2]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.1...v2.0.2
[v2.0.1]: https://github.com/xheisenbugx/org.nvim/compare/v2.0.0...v2.0.1
[v2.0.0]: https://github.com/xheisenbugx/org.nvim/compare/v1.2.5...v2.0.0
[v1.2.5]: https://github.com/xheisenbugx/org.nvim/compare/v1.2.4...v1.2.5
[v1.2.4]: https://github.com/xheisenbugx/org.nvim/compare/v1.2.3...v1.2.4
[v1.2.3]: https://github.com/xheisenbugx/org.nvim/compare/v1.2.2...v1.2.3
[v1.2.2]: https://github.com/xheisenbugx/org.nvim/compare/v1.2.1...v1.2.2
[v1.2.1]: https://github.com/xheisenbugx/org.nvim/compare/v1.2.0...v1.2.1
[v1.2.0]: https://github.com/xheisenbugx/org.nvim/compare/v1.1.0...v1.2.0
[v1.1.0]: https://github.com/xheisenbugx/org.nvim/compare/v1.0.1...v1.1.0
[v1.0.1]: https://github.com/xheisenbugx/org.nvim/compare/v1.0.0...v1.0.1
[v1.0.0]: https://github.com/xheisenbugx/org.nvim/releases/tag/v1.0.0
