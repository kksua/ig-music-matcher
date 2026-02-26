import csv
import time
import requests

BACKEND_URL = "http://localhost:8000/recommend"
TIMEOUT_SECONDS = 120

TEST_INPUTS = [
    "it's my friend's birthday tonight",
    "late night study session, need focus",
    "gym workout, intense and energetic",
    "rainy day, cozy and warm",
    "heartbroken, need sad songs",
    "road trip with friends, fun vibes",
    "romantic dinner date",
    "morning coffee, calm start",
    "feeling confident, main character energy",
    "party night, dance and hype",
    "sunset walk by the beach",
    "nostalgic, thinking about old memories",
    "gaming session, upbeat background music",
    "relaxing yoga and stretching",
    "cleaning my room, need motivation",
    "deep work, no lyrics, instrumental only",
    "late night city lights, dreamy vibe",
    "chill lofi for studying, no distractions",
    "celebration after exams",
    "soft indie, mellow and sweet"
]

def safe_get(d, key, default=""):
    v = d.get(key, default)
    return v if v is not None else default

def tracks_to_string(tracks, max_n=15):
    """
    Convert list of track dicts to a single string:
    title - artist | title - artist | ...
    """
    out = []
    for t in (tracks or [])[:max_n]:
        title = safe_get(t, "title", "")
        artist = safe_get(t, "artist", "")
        if title or artist:
            out.append(f"{title} - {artist}".strip())
    return " | ".join(out)

def call_backend(text: str):
    payload = {"image_base64": None, "text": text}
    start = time.time()
    r = requests.post(BACKEND_URL, json=payload, timeout=TIMEOUT_SECONDS)
    latency = time.time() - start
    r.raise_for_status()
    return r.json(), latency

def main():
    rows = []

    for i, text in enumerate(TEST_INPUTS, start=1):
        print(f"Running test {i}: {text}")
        try:
            data, latency = call_backend(text)

            vibe = data.get("vibe") or {}
            notes = data.get("notes") or {}

            top_matches = data.get("top_matches") or []
            ig_picks = data.get("ig_picks") or []

            row = {
                "case_id": f"t{i:02d}",
                "input_text": text,
                "latency_seconds": round(latency, 3),
                "mood": safe_get(vibe, "mood", ""),
                "aesthetic": safe_get(vibe, "aesthetic", ""),
                "energy": safe_get(vibe, "energy", ""),
                "valence": safe_get(vibe, "valence", ""),
                "acousticness": safe_get(vibe, "acousticness", ""),
                "danceability": safe_get(vibe, "danceability", ""),
                "tempo_range": vibe.get("tempo_range", ""),
                "note_top_matches": safe_get(notes, "top_matches", ""),
                "note_ig_picks": safe_get(notes, "ig_picks", ""),
                "top_matches_count": len(top_matches),
                "ig_picks_count": len(ig_picks),
                "top_matches_top15": tracks_to_string(top_matches, max_n=15),
                "ig_picks_top15": tracks_to_string(ig_picks, max_n=15),
            }

        except Exception as e:
            row = {
                "case_id": f"t{i:02d}",
                "input_text": text,
                "latency_seconds": "",
                "mood": "",
                "aesthetic": "",
                "energy": "",
                "valence": "",
                "acousticness": "",
                "danceability": "",
                "tempo_range": "",
                "note_top_matches": "",
                "note_ig_picks": "",
                "top_matches_count": "",
                "ig_picks_count": "",
                "top_matches_top15": "",
                "ig_picks_top15": "",
                "error": str(e),
            }

        rows.append(row)

    fieldnames = [
        "case_id",
        "input_text",
        "latency_seconds",
        "mood",
        "aesthetic",
        "energy",
        "valence",
        "acousticness",
        "danceability",
        "tempo_range",
        "note_top_matches",
        "note_ig_picks",
        "top_matches_count",
        "ig_picks_count",
        "top_matches_top15",
        "ig_picks_top15",
        "error",
    ]

    with open("recommend_eval_results.csv", "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)

    print("Wrote recommend_eval_results.csv")

if __name__ == "__main__":
    main()