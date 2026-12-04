# Login backdrop photographs

Three photographs from Unsplash, used under the Unsplash License (free for
commercial use, no attribution required; https://unsplash.com/license).
Chosen 2026-12-04 for the login screen (product owner: "a feeling on that
login page where users know that the app is about connecting with friends
over wine and food ... it has to come alive", then "recurate the foto's but
with free foto's for now"). Candlelit, without faces, so they read as a
private evening rather than an advert. Downloaded at 1080 px wide through
Unsplash's own image service, then given one shared grade with ffmpeg
(slightly darker, less saturated, a touch warmer:
`eq=brightness=-0.03:contrast=1.04:saturation=0.86:gamma=0.96,colorbalance=rs=0.04:bs=-0.05:rm=0.03:bm=-0.03`).

| File | Unsplash photo | Photographer |
|---|---|---|
| 01_pour.jpg | https://unsplash.com/photos/Qw_KG1-U1pI | Mauro Lima |
| 02_table_hands.jpg | https://unsplash.com/photos/l0ct9f8Cgpg | Brandee Taylor |
| 03_set_table.jpg | https://unsplash.com/photos/JE2TskHX4Wc | Max Griss |

Replace with our own photographs when a shoot is done; the list lives in
`LoginBackdrop.photos`.
