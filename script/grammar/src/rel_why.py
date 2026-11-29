"""Dative relative-pronoun frames name what causes the dative inside the relative clause (user report: "dem ich zur Vorsicht rate" -> because of "raten")."""
TAIL = " Genus und Numerus kommen vom Bezugswort."
VERB = {"homeoffice": "schicken", "schicken": "schicken", "angebot": "schicken", "verdanken": "verdanken", "gefallen": "gefallen", "helfen": "helfen",
        "erklaeren": "erklären", "vertrauen": "vertrauen", "zustimmen": "zustimmen", "widersprechen": "widersprechen", "begegnen": "begegnen",
        "danken": "danken", "raten": "raten", "folgen": "folgen", "gehoeren": "gehören", "schaden": "schaden", "imponieren": "imponieren",
        "abhelfen": "helfen", "verbieten": "verbieten", "auffallen": "auffallen", "gratulieren": "gratulieren"}
PREP = {"team": "mit", "lernen": "von", "telefonieren": "mit", "arbeiten": "bei", "fahren": "zu", "streit": "mit", "uebernachten": "bei"}

def why_text(frame_id, text):
    """Returns the new trigger text for a dative relative frame, or None when the frame is not covered."""
    parts = frame_id.split(".")
    if parts[0] != "rel" or parts[1] != "dat":
        return None
    key = parts[2]
    if key == "sitzen":
        return "Das Relativpronomen steht im Dativ, weil „neben“ hier „Wo?“ fragt (Wechselpräposition: Wo? = Dativ)." + TAIL
    if key in PREP and any(f"{PREP[key]} ___" in text for _ in [0]):
        return f"Das Relativpronomen steht im Dativ, weil „{PREP[key]}“ den Dativ verlangt." + TAIL
    if key in VERB:
        return f"Das Relativpronomen steht im Dativ, weil „{VERB[key]}“ den Dativ verlangt." + TAIL
    return None
