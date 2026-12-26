"""
Project  : Reading Comprehension by Cultural Familiarity, QAR Type and
           Background Knowledge
Script   : Data Cleaning & Reshaping (wide to long)
Author   : Abdulrahman Sirelkhatim
Date     : November 2026
Input    : 1_data/raw/raw_data.xlsx
Output   : 1_data/cleaned/cleaned_data.xlsx
"""

import re

import pandas as pd

RAW_PATH = "1_data/raw/raw_data.xlsx"
OUTPUT_PATH = "1_data/cleaned/cleaned_data.xlsx"

TEXTS = ["CFT1", "CUFT1", "CFT2", "CUFT2"]
QAR_CODES = {"Explicit": "ex", "Implicit": "im", "Schematic": "sch"}
# Raw header for the second familiar text is misspelled as "BGKFCT2"
BK_PREFIXES = {
    "CFT1": "bgkcft1",
    "CUFT1": "bgkcuft1",
    "CFT2": "bgkfct2",
    "CUFT2": "bgkcuft2",
}
SUM_KEYS = ["sum", "sum1", "sum2", "sum3"]
N_ITEMS = 5
BK_MAX = 15


def normalise(header):
    return re.sub(r"[^a-z0-9]", "", str(header).lower())


def find_column(frame, prefix, exact=False):
    hits = [
        col
        for col in frame.columns
        if (normalise(col) == prefix if exact else normalise(col).startswith(prefix))
    ]
    assert len(hits) == 1, f"{prefix}: expected one column, found {hits}"
    return hits[0]


raw = pd.read_excel(RAW_PATH, sheet_name=0)

qar_cols = {
    (text, qar): find_column(raw, text.lower() + code)
    for text in TEXTS
    for qar, code in QAR_CODES.items()
}
bk_cols = {text: find_column(raw, BK_PREFIXES[text]) for text in TEXTS}
sum_cols = [find_column(raw, key, exact=True) for key in SUM_KEYS]

# The sheet ends with a column-totals row, which has no background knowledge scores
is_total = raw[list(bk_cols.values())].isna().all(axis=1)
assert is_total.sum() == 1 and is_total.iloc[-1]
score_cols = list(qar_cols.values()) + sum_cols
assert (raw[~is_total][score_cols].sum() == raw[is_total][score_cols].iloc[0]).all()
wide = raw[~is_total].reset_index(drop=True)
assert wide[list(bk_cols.values())].notna().all().all()

for sum_col, text in zip(sum_cols, TEXTS):
    parts = [qar_cols[(text, qar)] for qar in QAR_CODES]
    assert (wide[sum_col] == wide[parts].sum(axis=1)).all()

wide["participant_id"] = range(1, len(wide) + 1)

frames = []
for text in TEXTS:
    for qar in QAR_CODES:
        frames.append(
            pd.DataFrame(
                {
                    "participant_id": wide["participant_id"],
                    "pair": "P" + text[-1],
                    "text": text,
                    "culture": "CFT" if text.startswith("CFT") else "CUFT",
                    "qar": qar,
                    "correct": wide[qar_cols[(text, qar)]].astype(int),
                    "bk": wide[bk_cols[text]].astype(int),
                }
            )
        )

cleaned = pd.concat(frames, ignore_index=True)
cleaned["incorrect"] = N_ITEMS - cleaned["correct"]
cleaned = cleaned[
    ["participant_id", "pair", "text", "culture", "qar", "correct", "incorrect", "bk"]
]
cleaned = cleaned.sort_values(["participant_id", "pair", "culture", "qar"])
cleaned = cleaned.reset_index(drop=True)

assert cleaned["correct"].between(0, N_ITEMS).all()
assert cleaned["bk"].between(0, BK_MAX).all()
assert len(cleaned) == len(wide) * len(TEXTS) * len(QAR_CODES)

cleaned.to_excel(OUTPUT_PATH, index=False)

print(f"Participants: {wide.shape[0]}")
print(f"Cleaned shape: {cleaned.shape}")
print(cleaned.groupby(["culture", "qar"])["correct"].mean().round(2))
