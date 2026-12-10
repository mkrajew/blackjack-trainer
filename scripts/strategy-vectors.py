#!/usr/bin/env python3
"""Writes the basic strategy test vectors for 6D-S17-DAS-LS.

The expected plays come from the *text* version of the reference, written here independently of the chart file
(BlackjackKit/Sources/BlackjackCore/Resources/Strategy/4to8D-S17.json), so a transcription slip in either one fails
the Swift tests.

Reference: Wizard of Odds (Michael Shackleford), 4-Deck to 8-Deck Blackjack Strategy, "Basic Strategy in Text"
(dealer stands on soft 17, surrender allowed), https://wizardofodds.com/games/blackjack/strategy/4-decks/,
checked 2026-12-10. "Start at the top, and follow the first rule that applies." Plus the page's note on a pair of
aces that cannot be split. See D16.

Run from the repository root: python3 scripts/strategy-vectors.py
"""

import json
import pathlib

OUTPUT = pathlib.Path("BlackjackKit/Tests/BlackjackCoreTests/Vectors/strategy-6D-S17-DAS-LS.json")
RULES = "6D-S17-DAS-LS"
DAS = True
MAX_HANDS = 4
DEALER = ["2", "3", "4", "5", "6", "7", "8", "9", "T", "A"]
VALUE = {"2": 2, "3": 3, "4": 4, "5": 5, "6": 6, "7": 7, "8": 8, "9": 9, "T": 10, "J": 10, "Q": 10, "K": 10, "A": 1}


def totals(cards):
    hard = sum(VALUE[c] for c in cards)
    soft = "A" in cards and hard + 10 <= 21
    return (hard + 10 if soft else hard), soft


def pair_rank(cards):
    if len(cards) != 2:
        return None
    a, b = cards
    if VALUE[a] == 10 and VALUE[b] == 10:
        return "T"
    return a if a == b else None


def text_strategy(cards, dealer, can_double, can_split, can_surrender):
    """The reference's text rules, in their order."""
    total, soft = totals(cards)
    pair = pair_rank(cards)
    d = 11 if dealer == "A" else VALUE[dealer]

    # Surrender
    if can_surrender and not soft:
        if total == 16 and pair != "8" and d in (9, 10, 11):
            return "R"
        if total == 15 and d == 10:
            return "R"

    # Split
    if pair and can_split:
        if pair in ("A", "8"):
            return "P"
        if pair in ("2", "3") and (4 <= d <= 7 or (d in (2, 3) and DAS)):
            return "P"
        if pair == "4" and DAS and d in (5, 6):
            return "P"
        if pair == "6" and (3 <= d <= 6 or (d == 2 and DAS)):
            return "P"
        if pair == "7" and 2 <= d <= 7:
            return "P"
        if pair == "9" and (2 <= d <= 6 or d in (8, 9)):
            return "P"

    # The page's note: a pair of aces that cannot be split doubles against a 6, otherwise hits.
    if pair == "A" and not can_split:
        return "D" if d == 6 and can_double else "H"

    # Double
    if can_double:
        if not soft and total == 9 and 3 <= d <= 6:
            return "D"
        if not soft and total == 10 and d not in (10, 11):
            return "D"
        if not soft and total == 11 and d != 11:
            return "D"
        if soft and total in (13, 14) and d in (5, 6):
            return "D"
        if soft and total in (15, 16) and 4 <= d <= 6:
            return "D"
        if soft and total in (17, 18) and 3 <= d <= 6:
            return "D"

    # Hit or stand
    if not soft:
        if total <= 11:
            return "H"
        if total == 12:
            return "S" if 4 <= d <= 6 else "H"
        if 13 <= total <= 16:
            return "S" if 2 <= d <= 6 else "H"
        return "S"
    if total <= 17:
        return "H"
    if total == 18:
        return "H" if d in (9, 10, 11) else "S"
    return "S"


def vector(cards, dealer, from_split=False, hands_on_spot=1, row=None):
    two = len(cards) == 2
    pair = pair_rank(cards)
    can_double = two and (not from_split or DAS)
    can_split = pair is not None and hands_on_spot < MAX_HANDS and (pair != "A" or not from_split)
    can_surrender = two and hands_on_spot == 1 and not from_split
    entry = {"rules": RULES, "hand": cards, "dealer": dealer}
    if from_split:
        entry["fromSplit"] = True
    if hands_on_spot != 1:
        entry["handsOnSpot"] = hands_on_spot
    entry["row"] = row
    entry["expected"] = text_strategy(cards, dealer, can_double, can_split, can_surrender)
    return entry


def main():
    two_card_hard = {5: ["2", "3"], 6: ["2", "4"], 7: ["2", "5"], 8: ["2", "6"], 9: ["2", "7"], 10: ["2", "8"],
                     11: ["2", "9"], 12: ["T", "2"], 13: ["T", "3"], 14: ["T", "4"], 15: ["T", "5"], 16: ["T", "6"],
                     17: ["T", "7"], 18: ["T", "8"], 19: ["T", "9"]}
    vectors = []
    for dealer in DEALER:
        # Every chart cell, with every option open where the hand allows it.
        vectors.append(vector(["2", "2"], dealer, from_split=True, hands_on_spot=MAX_HANDS, row="hard 4"))
        for total, cards in two_card_hard.items():
            vectors.append(vector(cards, dealer, row=f"hard {total}"))
        vectors.append(vector(["T", "T"], dealer, from_split=True, hands_on_spot=MAX_HANDS, row="hard 20"))
        vectors.append(vector(["7", "7", "7"], dealer, row="hard 21"))
        vectors.append(vector(["A", "A"], dealer, hands_on_spot=MAX_HANDS, row="soft 12"))
        for second in ["2", "3", "4", "5", "6", "7", "8", "9"]:
            vectors.append(vector(["A", second], dealer, row=f"soft {11 + VALUE[second]}"))
        vectors.append(vector(["A", "5", "5"], dealer, row="soft 21"))
        for rank in ["2", "3", "4", "5", "6", "7", "8", "9", "T", "A"]:
            vectors.append(vector([rank, rank], dealer, row=f"pair {rank}"))

        # Fallbacks: three cards (no double, no surrender) and pairs that cannot be split any more.
        for total in range(6, 21):
            cards = ["2", "2", str(total - 4)] if total <= 13 else ["2", str(total - 12), "T"]
            if total == 14:
                cards = ["2", "2", "T"]
            vectors.append(vector(cards, dealer, row=f"hard {total}"))
        for total in range(13, 21):
            cards = {13: ["A", "A", "A"], 14: ["A", "A", "2"]}.get(total, ["A", "2", str(total - 13)])
            vectors.append(vector(cards, dealer, row=f"soft {total}"))
        for rank in ["2", "3", "4", "5", "6", "7", "8", "9", "T"]:
            vectors.append(vector([rank, rank], dealer, from_split=True, hands_on_spot=MAX_HANDS,
                                  row=f"hard {2 * VALUE[rank]}"))

    for entry in vectors:
        total, soft = totals(entry["hand"])
        assert entry["row"] in (f"hard {total}", f"soft {total}") or entry["row"].startswith("pair"), entry
    document = {
        "description": "Basic strategy plays for 6D-S17-DAS-LS, generated by scripts/strategy-vectors.py from the "
                       "text version of the reference (Wizard of Odds, 4-Deck to 8-Deck Blackjack Strategy, "
                       "'Basic Strategy in Text', checked 2026-12-10), independently of the chart file. 'row' is the "
                       "chart row the hand should be read from. Expected: H hit, S stand, D double, P split, "
                       "R surrender.",
        "vectors": vectors,
    }
    lines = ",\n".join("    " + json.dumps(v) for v in vectors)
    header = json.dumps({"description": document["description"]}, indent=2)[:-2]
    OUTPUT.write_text(header + ',\n  "vectors": [\n' + lines + "\n  ]\n}\n")
    print(f"{len(vectors)} vectors written to {OUTPUT}")


if __name__ == "__main__":
    main()
