# Artifacts

HTML pages made with Claude during the project and published as private claude.ai artifacts. The live pages open only for their owner, so the repo keeps a copy of each. Every file is self-contained (fonts come from Google Fonts) and opens in any browser.

| File | Stage | What it shows | Live page |
|---|---|---|---|
| [stage1-visual-directions.html](stage1-visual-directions.html) | 1 | The three visual directions (A Card room, B Instrument, C Color code), four screens each, light and dark | [Trainer Visual Directions](https://claude.ai/artifact/631vFuaL9eJ56TVsZo77JT) |
| [stage1-instrument-direction.html](stage1-instrument-direction.html) | 1 | The chosen direction: B with C's playing cards ([D15](../DECISIONS.md)) | [Instrument Direction Mockup](https://claude.ai/artifact/UMWrE9VCdBDJZbekU2ajiF) |
| [stage2-references.html](stage2-references.html) | 2 | References for the strategy chart and the Hi-Lo indices, and true count rounding ([D16](../DECISIONS.md)) | [Źródła dla Stage 2](https://claude.ai/artifact/BB2jwuGdo98zrmQriDyK4A) (the Polish version the team discussed) |
| [stage3-training-plan.html](stage3-training-plan.html) | 3 | The Stage 3 plan: three PRs and the tuning of adaptive difficulty, mastery, levels, sessions and chapters ([D18](../DECISIONS.md)) | [Plan Stage 3](https://claude.ai/artifact/2eWVTAagPBvChhKBMjpaqk) (Polish) |

Rules:
- [DESIGN.md](../DESIGN.md) and [DECISIONS.md](../DECISIONS.md) win where a page and the docs differ. A page records how a decision was reached; it is not the specification.
- When a live page changes in a way that matters, update its copy here in the same PR as the decision it supports.
- No copyrighted text from reference books: numbers and page references only. The books themselves stay in the git-ignored `references/` folder.
