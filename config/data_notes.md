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

## 2024 baseline check-up columns (resolved)
The 2024 baseline check-up columns use generic codes
(CUAbas[SQ001_SQ004] etc.) without item names, unlike CUBbas, which
names effort/boredom/pain explicitly. SQ001 = effort, SQ002 = boredom,
SQ003 = pain. The three questions were delivered by the same
standardised audio recording in both conditions, so their order is
fixed by design and cannot differ between condition A and B; the
explicit naming in CUBbas therefore applies to CUAbas as well. The
value distributions are consistent with this mapping.

## 2026 survey: two exports
The 2026 folder contains two LimeSurvey exports of the same survey
(20260702 and 20260713). Column headers are identical. The 07-13 export
contains 31 responses, the 07-02 export 30; every participant code in
the earlier export is also present in the later one (setdiff returns
empty). The 07-13 export is therefore treated as the complete version.
Both files are ingested; only 07-13 enters the analysis, to avoid
duplicating participants. Both exports pass through the same ID
corrections before this comparison, so the truncated code in the
06-16 record is resolved on both sides and does not create a
spurious mismatch.

## 2026 balance output
Provided separately by the supervisors after the initial data release.
Added to 2026_balance/ on [08.25.2026].

## Participant AN07IE11 (2026)
Initial assessment: balance parameters and the trial folders
sAN07IE11_A_HB and sAN07IE11_B_LB exist, but no matching participant
code appeared in either 2026 survey export. The nearest survey ID was
at edit distance 4, so no correction could be justified and the
participant was excluded from the effort-sway analysis.

Revised after inspecting the raw exports. The survey record dated
16.06.2026 carries the participant code "AN": the entry was truncated
at data entry rather than misspelled, which is why an edit-distance
search over complete codes could not find it. Two independent lines of
evidence identify it as AN07IE11:

1. Submission order. Both survey exports are ordered by submission
   date; the balance output is ordered by session date, not
   alphabetically. The truncated record sits between DO11ÜEB30
   (15.06.2026) and AN06AN18 (17.06.2026), and AN07IE11 occupies the
   same position between the same two neighbours in the balance output.
2. Condition order. The truncated record reports condition_order
   HB_LB, which matches the folder labels sAN07IE11_A_HB and
   sAN07IE11_B_LB.

The correction is declared in config/id_corrections.csv with source
"survey". Because a two-character code could in principle match several
records, apply_id_corrections() now requires every declared correction
to match exactly one record and stops otherwise. The code "AN" occurs
exactly once in each 2026 export.

Unlike the two umlaut corrections, which are unambiguous at the string
level, this correction rests on indirect evidence and is documented as
such. The participant contributes 8 observations; the analysis sample
is 41 participants and 304 observations.