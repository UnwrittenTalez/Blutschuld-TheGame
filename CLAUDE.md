# Claude Code Game Studios -- Game Studio Agent Architecture

Indie game development managed through 49 coordinated Claude Code subagents.
Each agent owns a specific domain, enforcing separation of concerns and quality.

## Technology Stack

- **Engine**: Godot 4.7.2 (`F:\Godot\Engine\4.7.2\Godot_v4.7.2-stable_win64.exe`), Forward+, Physik Jolt
- **Language**: GDScript mit Typangaben
- **Version Control**: Git with trunk-based development
- **Build System**: keiner (GDScript); Rauchtest `Godot_v4.7.2-stable_win64_console.exe --headless --path .`
- **Asset Pipeline**: glTF (Blender) → Mesh2Motion (Rigging) → `assets/`; Texturen aus Material Maker (`F:\Godot\Tools\material_maker_1_8`)
- **Erweiterungen**: Terrain3D 1.1.0, Voxel Tools 1.7x, Effekseer 1.80.5.1 (`addons/`); FastNoiseLite, meshoptimizer, Recast eingebaut

## Projekt Blutschuld (gilt vor allem anderen)
- `modes.automation` in `project.yaml` hat Vorrang vor dem Collaboration Protocol unten (zurzeit `autonomous`: ohne Rueckfragen arbeiten, Entscheidungen in `production/session-logs/decision-log.md` protokollieren).
- Vampir-Rollenspiel, Hannover 1843. Portierung aus Unreal 5.8: Plan und Modul-Zuordnung in `docs/PORTIERUNG.md`.
  Referenz (nur lesen): `F:\UnrealEngine\UE_5.8\Projekte\BlutschuldUE` (dort `CLAUDE.md` für Regeln, Zahlen, Story).
- Antworten an den Nutzer auf Deutsch. Der Nutzer macht die Assets (Meshy, Mesh2Motion, Material Maker), Claude den Code.
- Story, Figuren, Quests und Spielregeln aus der UE-Fassung übernehmen und nicht ändern, ohne zu fragen. Keine fremden Assets laden, ohne zu fragen.
- Fertig ist eine Phase, wenn der nachgebaute Selbsttest dieselben Sollwerte wie in UE liefert.

> **Note**: Engine-specialist agents exist for Godot, Unity, and Unreal with
> dedicated sub-specialists. Use the set matching your engine.

## Project Structure

@.claude/docs/directory-structure.md

## Engine Version Reference

<!-- ENGINE-REFERENCE-IMPORT: the line under this comment is engine-specific,
     and there is none until an engine is set. /setup-engine, the grow's record
     step and /project-settings (engine.name) write
     @docs/engine-reference/<engine>/VERSION.md here for the chosen engine. Skills
     that need the pinned version read that file on demand either way. -->
@docs/engine-reference/godot/VERSION.md


## Technical Preferences

`project.yaml` at the repo root is the primary config store — engine, specialists,
naming, platform, performance, modes. Skills resolve it via `resolve_config`
(see `.claude/docs/config-resolution.md`).

`.claude/docs/technical-preferences.md` is the **legacy fallback**, read on demand
when a key is absent from `project.yaml`. It is not imported here: before
`/setup-engine` runs it is almost entirely `[TO BE CONFIGURED]` placeholders, and
after it runs `project.yaml` holds the real values.

## Coordination Rules

@.claude/docs/coordination-rules.md

## Collaboration Protocol

**User-driven collaboration, not autonomous execution.**
Every task follows: **Question -> Options -> Decision -> Draft -> Approval**

- Agents MUST ask "May I write this to [filepath]?" before using Write/Edit tools
  (exempt: `active.md` appends, agent memory, a subagent's new file at the path
  its orchestrating skill named; see `.claude/rules/agent-memory.md`)
- Agents MUST show drafts or summaries before requesting approval
- Multi-file changes require explicit approval for the full changeset
- No commits without user instruction
- A skipped or dismissed question is not an answer: act on nothing, re-ask in
  plain text and wait
- Started outside this file's folder? Warn first: hooks, deny rules and the
  ask-first mode load only when Claude Code starts here

See `docs/COLLABORATIVE-DESIGN-PRINCIPLE.md` for full protocol and examples.

> **First session?** Say "make me a game" (`/prototype`), or run `/start` to begin
> the guided onboarding flow.

## Coding Standards

@.claude/docs/coding-standards.md

## Context Management

Read `.claude/docs/context-management.md` on demand — it is a reference, not
session context. Two of its conventions are load-bearing and cited by name
elsewhere in the repo, so they are restated here rather than lost:

- **`production/session-state/active.md` is the session checkpoint.** The file is
  the memory, not the conversation. Read it first after any compaction, crash, or
  `/clear`.
- **Helpers in `.claude/scripts/` emit observations, never verdicts.** A script
  that scores or judges will eventually contradict a mode or override it cannot
  see. (Cited by `artifact-check.sh` and `adr-dep-graph.sh`.)
