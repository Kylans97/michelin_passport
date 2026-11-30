# MICHELIN Brazil (2026-11-30, QA-603)

| File | What | State |
|---|---|---|
| `prepared_oro_20261130.sql` | Oro, rest_4266, two stars | Applied 2026-11-30 |
| `prepared_brazil_20261130.sql` | The other 19 missing starred restaurants, rest_4267 to rest_4285, with award rows, cuisines and Mee's hotel link | Applied 2026-11-30 |
| `brazil_restaurant_bios.csv`, `_evidence.csv`, `_load.sql` | Bios for the 24 starred restaurants, written from each venue's own site: 20 written, 4 blank (reasons in `notes`) | Load applied 2026-11-30 |
| `lasai_moved_20261130.sql` | Lasai's new address (Largo dos Leões 35, Humaitá) and pin, plus its MICHELIN page and website | Applied 2026-11-30 |
| `place_ids_20261130.csv`, `prepared_place_ids_20261130.sql` | Place IDs for rest_4266 to rest_4285 (20 confirmed, 0 to 42 m), plus Lasai's existing ID checked and kept (Google already shows it at Av. Vieira Souto 460) | Prepared, not applied |

Source of the list: guide.michelin.com/en/br/restaurants/all-starred and each
restaurant's MICHELIN page, read 2026-11-30. Websites as MICHELIN links them;
Kuro's (kuroeshiro.com.br) confirmed by address on the site; Mee's and
Tangará Jean-Georges' are the hotel's own page about the restaurant. No own
site found for Oseille, Kan Suke or Fame Osteria, so `website_url` is empty.
