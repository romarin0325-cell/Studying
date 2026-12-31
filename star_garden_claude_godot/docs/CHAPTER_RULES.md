# Four-chapter test-edition rules

Scope: `star_garden_claude_godot` only. The campaign remains 36 stages (four chapters of nine). HP, route length, enemy composition, gold, progression and rewards are unchanged. Tuning lives in `game/content/journey.json`. These defaults are reversible, not final full-version balance.

## Chapter contract

| Stage numbers | Rule ID | Theme and behavior |
|---|---|---|
| 1–9 | `empire` | 마도제국: recover 20 shared starlight at each wave start, capped at the ordinary maximum. Skill costs stay unchanged. |
| 10–18 | `temple` | 축복의신전: global allied ultimate-buff potency ×2. See exact boundaries below. |
| 19–27 | `ruins` | 고대유적: first awakening at wave time 10 s, repeats every 18 s; warning 2 s, awakening 4 s. A successful ultimate resolves, then all unprotected deployed allies are stunned for 1.5 s. |
| 28–36 | `canyon` | 천둥의협곡: strike at wave time 12 s, then every 12 s; warning 2.5 s. The central cross is stunned for 2 s. No damage or starlight drain. |

Timers reset for every new wave and use simulation time, so pauses and reward screens do not advance them. Ruins is active on `[10,14)`, `[28,32)`, etc. Canyon strikes at 12, 24, 36 seconds, etc.

The canyon cross is zero-based row-major cells `[7,11,12,13,17]`: centre `(row 2,column 2)` and its four orthogonal neighbours on the 5×5 board. Player-facing coordinates are row 2 column 3, row 3 columns 2/3/4, row 4 column 3. Paths, enemy travel and collision geometry are not changed.

## Temple boundaries

At rank 1, without additional modifiers:

- Siren haste: +35% → +70% attack speed
- Ancient Dragon awaken: +40% → +80% attack power
- Silver Rabbit march: +20% → +40% attack speed; its global on-hit divine status 1 → 2 stacks, still 6 s
- Santa festive: +20% → +40% attack speed; still exactly one summon
- Jasmine radiance: +50% → +100% attack power; its direct 5× hit and cleanse are unchanged
- Harmonious harmony: +25% → +50% power and speed; training additions also double
- Rumi echo: 65% → 130% additional-attack coefficient; still one extra attack
- Cure Master lemonade: global invulnerability has no numeric potency, so only duration doubles from 4 → 8 s; cleanse is applied once

For numerical buffs, duration is unchanged. Rank, training, enhancement and relic effects compose with the doubled bonus. Same-family global buffs still use the strongest effect; they do not add together. Spotlight retains its saved recipient. Personal transformations (Trauma, Cinderella), enemy debuffs, direct damage, summons, and Rumi's rank-six damage form are not amplified. Native divine effects without March are not amplified.

## Cast and protection behavior

`cast(id)` keeps the same successful/failed command result. During ruins awakening a successful manual cast is allowed, pays normally, resolves normally, and then causes backlash. An invalid or unaffordable cast causes no backlash. Direct, scheduled and automatic casts share that same resolver; there is no exempt hidden cast path.

The Auto adviser waits instead of choosing an unsafe ultimate. The UI reservation queue must call `rule_cast_warning(next_cast)` before removing the reservation and wait while it is nonempty. This guard is advisory: a deliberate immediate manual cast remains available. Cure Master's invulnerability resolves before backlash and can protect the team. Santa is conservatively warned when there is an empty cell: a new summon does not inherit the existing units' temporary invulnerability. The preview never consumes the summon RNG. Existing Antropy immunity, Cure Master adjacency and Golden Dragon charge protection are retained. Protection for every affected cell is snapshotted before any ally is disabled.

## Presentation API

`b.rule_status()` is read-only and consumes no RNG. It returns:

- `id`, `name`
- `phase`: `passive` for untimed rules, `inactive` outside combat for timed rules, otherwise `idle`, `warning`, or `active`
- `cells`: canyon cross for canyon, all 25 cells for ruins, otherwise empty (legacy moonlit has its existing separate `s.moonlit`)
- `remaining`: seconds until the next strike/awakening, or remaining awakening duration
- `total`: warning/active segment duration, or the rule period during idle
- `warning`, `active`: booleans
- `stun`: configured stun seconds

`b.rule_cast_warning(id)` returns an empty string when safe, otherwise a Korean explanation. `b.chapter_ult_factor(key)` returns the applicable positive-buff factor. Combat skill readouts already show the live amplified numbers.

Semantic events use the existing event queue:

| Event | Payload in addition to `type`, `time` |
|---|---|
| `ruleStarlight` | `rule`, `amount` (float, actually recovered after capping; UI may format decimals and should suppress zero), `requested`, `text` |
| `ruleWarning`, `ruleAwaken`, `ruleSleep` | rule-status fields, `rule`, `text` |
| `ruleThunder` | `rule`, `cells`, `victims`, `guarded`, `stun`, `text` |
| `ruleBacklash` | same as thunder plus `hero` |

These events and `rule_status` are separate from `s.telegraph`; boss and chapter warnings can coexist. Presentation should use the semantic clock/state rather than start a second timer.

## Saved runs and other modes

Old in-flight `shower`, `moonlit`, `mist`, and `march` runs remain supported with their old semantics. New journeys select only the four new IDs. No new mutable timing field is needed in checkpoints; `waveTime` reconstructs the status. Restoring does not re-award Empire starlight. Legacy 108-stage main runs and non-main modes receive none of the new chapter rules. Existing profile/reward schemas are unchanged.

## Verification entry point

`godot --headless --path game --script res://tools/chapter_rules_check.gd`

The focused test uses artificial isolated fixtures, plus real in-memory journal begin/save/import/resume/settlement commands. It is not a manual-play or fresh-profile-clear claim. Final evidence and limitations are recorded separately in the implementation report.
