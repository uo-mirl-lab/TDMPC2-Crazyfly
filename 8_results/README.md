# Results

| Folder | What it is |
|---|---|
| `flights/` | Every real flight of Dec 7 and 8, 2026: one line per 20 ms (`.csv`), the settings, and why it stopped |
| `reports/FLIGHT_DAY_2026-12-08.md` | The second lab day: `delay4` at 1.3 cm, every flight and every failure |
| `reports/FLIGHT_DAY_2026-12-07.md` | The first lab day: why the first model bounced |
| `reports/WAVE9_REPORT.pdf` | Retraining with the real delay (the recipe of `delay4` and `follow4`) |
| `reports/BATCH3_EXPLAINED.pdf` | All the simulation experiments before that, in plain language |
| `retrained_models_tables/` | The simulation scores of the retrained models, per seed |
| `videos/` | The real drone hovering at three points, and following an object |

In the logs, `20261208_204507` is the 1.3 cm hover of `delay4` and `20261208_204227` the 8.8 cm hover of `medium`.

The reports were written during the project, so the file paths inside them are those of the branch
`research/batch3-small-dr`. "Wave 9" is the retraining with the real delay.
