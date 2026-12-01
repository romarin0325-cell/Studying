# Full-roster test balance lab

- This directory owns the test-version balance lab, its report, tests and output.
- Do not write generated files into `../defense/` and do not change game tuning here.
- `src/test-game-adapter.js` is the only boundary allowed to read the full-roster test engine. The build must assert the 58-hero / 16-expansion roster contract.
- Measurements use three states: condition off, representative condition, and maximum condition. Damage, team support, control, protection, economy and merge/reaction utility remain separate evidence axes.
- Every condition label must be executed by the fixture of that state (real merge, kill, boss pattern or formation). If a state adds nothing, mark it with `same` instead of presenting a copy as a separate measurement.
- A complete upgrade requires a budget-normalised main-axis win, no weaker raw axis, every peer utility and unique effect (`src/mechanics.js`), and it must hold in the subject's environment, with its condition off and with all seven debuffs. Damage alone is a budget advantage, not an upgrade.
- Report conclusions and the page's findings come from `src/verdicts.js`. Do not hand-write numbers in report prose.
