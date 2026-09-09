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

## Sessions with a mid-session survey failure (2026)
The session log (Randomization_Order) records two sessions on
26.05.2026 in which the LimeSurvey platform failed partway
through the LB condition and the experimenters attempted to
reconstruct the ratings from memory.

KA14RE15. All five LB ratings, including the baseline, were
stored as 99. A single mistyped 9 would not repeat five times, so
99 is a placeholder for ratings that were never recorded. The
range validation in 03_subset_analysis.R sets these to missing.

CA04TU11. The LB ratings fall inside the valid 0-10 range and no
automatic check can detect them, but the session log records the
same failure and the same reconstruction attempt. A momentary
self-report reconstructed after the session does not measure the
same construct as one given in the moment, which matters here
because effort is the predictor. All four LB block ratings are
therefore set to missing.

The note reads "LimeSurvey failed in LB second to last section",
which taken literally would point to a single block. The parallel
case decides the reading: the identical note for KA14RE15
accompanies the loss of the entire LB condition, baseline
included. The failure therefore cost the whole response rather
than one field, and the whole condition is treated as invalid in
both cases.

Both are declared in config/excluded_ratings.csv. Every declared
exclusion must match at least one rating or the script stops, so
a typo fails loudly instead of silently doing nothing. Because
the decision rests on a judgement about measurement validity
rather than on the data, sensitivity check (d) refits the primary
model with the reconstructed ratings retained: the estimate moves
from 0.0311 to 0.0319 and p from .252 to .236, so the exclusion
does not drive the result.