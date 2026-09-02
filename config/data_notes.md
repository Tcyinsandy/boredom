# Data Import Notes

## 2024 LimeSurvey export format
The 2024 CSV wraps every line in an extra pair of quotes and doubles all
inner quotes. `read_csv()` therefore parses each line as a single column.
Fix applied at ingest: read as plain text, strip the outer quote pair,
un-double inner quotes, then parse. The raw file is never modified.

Result after fix: 32 rows x 100 columns.

## Check-up questionnaire timing
Both years used four measurement blocks. The 2024 export labels the final
block "pos" (CUApos / CUBpos); this was confirmed to correspond to block 4
in the 2026 export. Both are rated after the final block of the podcast.

Effort was rated verbally on a 0-10 scale (0 = no effort,
10 = maximum effort), as stated in the 2026 survey instructions (column 29).

## Open question
2024 baseline check-up columns use generic codes (CUAbas[SQ001_SQ004] etc.)
without item names, unlike CUBbas which names effort/boredom/pain explicitly.
Assumed order: SQ001 = effort, SQ002 = boredom, SQ003 = pain.
TO VERIFY with supervisors.

## 2026 survey: two exports
The 2026 folder contains two LimeSurvey exports of the same survey
(20260702 and 20260713). Column headers are identical. The 07-13 export
contains 31 responses, the 07-02 export 30; every participant code in
the earlier export is also present in the later one (setdiff returns
empty). The 07-13 export is therefore treated as the complete version.
Both files are ingested; only 07-13 enters the analysis, to avoid
duplicating participants.

## 2026 balance output
Provided separately by the supervisors after the initial data release.
Added to 2026_balance/ on [08.25.2026].

## Participant AN07IE11 (2026)
Balance parameters exist for AN07IE11, and the trial folders
sAN07IE11_A_HB and sAN07IE11_B_LB are present, but no matching
participant code appears in either 2026 survey export. The nearest
survey ID is at edit distance 4, so no correction can be justified.
This participant is therefore excluded from the effort-sway analysis
for want of a predictor, while remaining in the preprocessed dataset.
