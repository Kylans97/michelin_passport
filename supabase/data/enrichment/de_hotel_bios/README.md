# DE hotel bios: starting values from each hotel's own website

Product owner, 2026-11-30: "Yes, Germany's hotels" (after the Benelux hotels,
`../benelux_hotel_bios/`). Same method, rules and table.

**Status: PAUSED 2026-11-30, nothing written.** Product owner: "pauze this
please until we get more tokens". The four reading agents were stopped
before they finished; none of their output was kept.

## To resume

- `research/todo.csv`: the production list read that day (142 open DE
  hotels, none with a starting value or an about submission; 134 with a
  `website_url`, the other 8 blank by rule). Re-query production first, in
  case a starting value was added meanwhile.
- `research/BRIEF.md`: the agent brief (the Benelux hotel brief with
  Germany). `research/batch1.csv` to `batch4.csv`: the 134 split in four.
- Run one reading agent per batch, writing `out_batchN.csv` and
  `out_batchN_evidence.csv`; copy them into `research/` and run
  `python3 -I build.py research`. Then review every bio, test the load on a
  throwaway Postgres, show the product owner, load only on their go.
