# Village centres: build report

Generated 2026-11-29 by `build_wine_region_commune_centres.py`.
GISCO file sha256 `ae07901e0a11cb7891d1a6d6a31cfd833e25672ca318908856b0e34a1acca594`.

- Rows in the village lists: 13305; given a centre: 13304; held back: 1.
- Distinct units with a centre: 12952.
- Boundary source per unit: GISCO LAU 2024 12381, au_units.geojson 9, au_za7_units.geojson 17, br_mx_units.geojson 7, gb_ge_units.geojson 12, held_units.geojson 276, jp_cn_units.geojson 3, lb_uy_units.geojson 2, na_asia7_units.geojson 8, nl_finer_units.geojson 6, nz_units.geojson 21, sa7_units.geojson 91, sa_units.geojson 88, us_ca_units.geojson 7, us_units.geojson 5, za8_units.geojson 12, za_units.geojson 7.
- Centroid used: 12843; point on surface (centroid fell outside the unit): 109.
- Whole units whose centre falls outside their region outline (beyond ~1 km): 13.
- Partial units whose centre falls outside their region outline: 0 (expected: the unit is drawn whole, only part is in the region).

## Whole units outside their region outline

The centre is inside the unit itself in every case; it is the
region's drawn outline that leaves the unit out (the outline drops
pieces and closes notches when simplified, see outlines/README.md).
Kept, not moved; the three over 10 km away are worth a look at the
outline, not at the centre.

- wr_0068 CH_CH6610 (46.35265, 6.19406), 7.0 km outside
- wr_0101 ES_47204 (41.43411, -5.31517), 1.3 km outside
- wr_0114 FR_74305 (46.20421, 6.26067), 8.1 km outside
- wr_0152 DE_BW_GMK_0150 (49.48495, 9.77051), 3.4 km outside
- wr_0152 DE_BW_GMK_0158 (49.46651, 9.8277), 2.5 km outside
- wr_0152 DE_BW_GMK_0753 (49.09239, 8.96134), 1.4 km outside
- wr_0152 DE_BW_GMK_0755 (49.17067, 8.94681), 1.5 km outside
- wr_0152 DE_BW_GMK_3490 (49.05684, 8.80275), 2.0 km outside
- wr_0189 ES_50006 (41.77202, -1.53035), 51.3 km outside
- wr_0192 DE_16074089 (50.80469, 11.61993), 6.6 km outside
- wr_0200 AT_10607 (47.7921, 16.29628), 1.5 km outside
- wr_0213 CZ_517836 (49.50846, 17.44847), 34.3 km outside
- wr_0213 CZ_588474 (49.30025, 17.61666), 15.0 km outside

## Held back, no centre

- PT_310310: wr_0105 lists the whole municipality of Funchal under the id of one parish, Funchal (Sé), whose land in LAU 2024 is mostly the Selvagens islands, 280 km south. A centre would land there. Needs the list fixed first.

## Point on surface instead of centroid

- AR_DEP_50063
- AT_10824
- AT_31605
- BE_62122
- CH_CH5118
- CH_CH5429
- CH_CH5586
- CH_CH5719
- CH_CH5831
- CH_CH6152
- CH_CH6293
- CH_CH6624
- CL_COM_05502
- CL_COM_16101
- CZ_586391
- DE_06439003
- DE_07141041
- DE_07141135
- DE_07231012
- DE_07231086
- DE_07231105
- DE_07235077
- DE_07235111
- DE_07337052
- DE_08315007
- DE_08335066
- DE_08435036
- DE_08435059
- DE_09674139
- DE_09676119
- DE_15084590
- DE_16071004
- DE_BW_GMK_0363
- DE_BW_GMK_0371
- DE_BW_GMK_0374
- EL_02010110
- EL_37020108
- EL_37020301
- EL_37040413
- EL_43050509
- ES_08068
- ES_09369
- ES_20042
- ES_22908
- ES_26066
- ES_31030
- ES_31163
- ES_35015
- ES_38023
- ES_38026
- ES_43050
- ES_48077
- FR_02439
- FR_07259
- FR_10170
- FR_24335
- FR_2A130
- FR_2B182
- FR_2B298
- FR_33035
- FR_33123
- FR_34012
- FR_34166
- FR_34207
- FR_39142
- FR_39434
- FR_51398
- FR_67362
- FR_68255
- FR_68280
- FR_71084
- FR_74291
- FR_81117
- GE_MUN_GE2936
- HR_02631
- HR_03034
- HR_04740
- HU_33808
- IT_001084
- IT_005119
- IT_024081
- IT_025048
- IT_025050
- IT_027029
- IT_028089
- IT_030069
- IT_049004
- IT_050009
- IT_051015
- IT_052036
- IT_068039
- IT_069038
- IT_081008
- IT_091028
- IT_091061
- IT_092037
- IT_111076
- LU_1103
- PT_010310
- PT_061126
- PT_100617
- PT_111203
- PT_140304
- PT_160115
- PT_160626
- PT_170814
- PT_182301
- ZA_district_central-orange-river
- ZA_district_worcester

## Partial units outside their region outline

None.
