# Full-roster test balance lab

- This directory owns the test-version balance lab, its report, tests and output.
- Do not write generated files into `../defense/` and do not change game tuning here.
- `src/test-game-adapter.js` is the only boundary allowed to read the full-roster test engine. The build must assert the 58-hero / 16-expansion roster contract.
- Measurements use three states: condition off, representative condition, and maximum condition. Damage, team support, control, economy and merge/reaction utility remain separate evidence axes.
- A complete upgrade warning requires no weaker normalized comparison axis and no missing unique utility. Damage alone is not enough.
