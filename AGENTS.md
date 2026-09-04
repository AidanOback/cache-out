# Cache Out Development Rules

## Project

Cache Out is a Roblox first-person extraction shooter.

Tech stack:

- Roblox Studio
- Luau
- Rojo

## Main Architecture

Client code:
src/client

Server code:
src/server

Shared modules and configuration:
src/shared

## Server Authority

The server must control important gameplay state.

The server is authoritative for:

- weapon damage
- health changes caused by combat
- loot ownership
- inventories
- extraction success
- progression
- currency
- item rewards
- permanent saved data

The client must never be trusted to decide:

- damage amounts
- whether an enemy was killed
- whether an item was awarded
- whether extraction succeeded
- permanent inventory changes

Clients may handle:

- player input
- camera
- UI
- weapon visual effects
- animations
- cosmetic effects
- recoil visuals

## Coding Rules

Use Luau.

Before implementing a feature, inspect the existing project.

Do not create duplicate systems when an existing one can be extended.

Prefer modular systems instead of large scripts.

Do not rename existing files, folders, modules, or remotes unless necessary.

Put configurable gameplay values into configuration modules when appropriate.

Avoid hardcoding weapon values into weapon logic.

Use descriptive names.

Do not silently restructure the project.

## AI Workflow

Whenever implementing a feature:

1. Inspect relevant existing files.
2. Make the smallest reasonable changes.
3. Preserve existing functionality.
4. Tell me which files were created.
5. Tell me which files were modified.
6. Tell me whether I need to do anything manually in Roblox Studio.
7. Give me exact playtesting instructions.

Do not build unrelated features unless specifically requested.
