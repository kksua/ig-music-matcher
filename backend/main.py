from fastapi import FastAPI
from pydantic import BaseModel
import base64
from typing import Optional, List, Dict, Any, Set, Tuple
from PIL import Image
import io
import time
import os
import json

import requests
from dotenv import load_dotenv
from supabase import create_client, Client
from openai import OpenAI

load_dotenv()

app = FastAPI()

# -----------------------------
# Supabase
# -----------------------------
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_SERVICE_ROLE_KEY = os.getenv("SUPABASE_SERVICE_ROLE_KEY")
supabase: Optional[Client] = None
if SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY:
    supabase = create_client(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

# -----------------------------
# OpenAI
# -----------------------------
OPENAI_API_KEY = os.getenv("OPENAI_API_KEY")
OPENAI_MODEL = os.getenv("OPENAI_MODEL", "gpt-4o-mini")
client = OpenAI(api_key=OPENAI_API_KEY) if OPENAI_API_KEY else None

# -----------------------------
# Spotify (Client Credentials)
# -----------------------------
SPOTIFY_CLIENT_ID = os.getenv("SPOTIFY_CLIENT_ID")
SPOTIFY_CLIENT_SECRET = os.getenv("SPOTIFY_CLIENT_SECRET")

_SPOTIFY_TOKEN: Optional[str] = None
_SPOTIFY_TOKEN_EXPIRES_AT: float = 0.0

class RecommendRequest(BaseModel):
    image_base64: Optional[str] = None
    text: Optional[str] = None


@app.get("/health")
def health():
    return {"ok": True}


# -----------------------------
# Helpers
# -----------------------------
def optimize_image_to_jpeg(image_bytes: bytes, max_size: int = 768, quality: int = 70) -> bytes:
    image = Image.open(io.BytesIO(image_bytes)).convert("RGB")
    image.thumbnail((max_size, max_size))
    buf = io.BytesIO()
    image.save(buf, format="JPEG", quality=quality, optimize=True)
    return buf.getvalue()


def _safe_parse_json(s: str):
    try:
        return json.loads(s)
    except Exception:
        start = s.find("{")
        end = s.rfind("}")
        if start != -1 and end != -1 and end > start:
            try:
                return json.loads(s[start : end + 1])
            except Exception:
                return None
    return None


def _clamp(x: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, x))


def _sanitize_query_text(s: str) -> str:
    return " ".join((s or "").split())


# -----------------------------
# Spotify auth
# -----------------------------
def _spotify_get_token() -> str:
    global _SPOTIFY_TOKEN, _SPOTIFY_TOKEN_EXPIRES_AT

    if not SPOTIFY_CLIENT_ID or not SPOTIFY_CLIENT_SECRET:
        raise RuntimeError("Missing SPOTIFY_CLIENT_ID or SPOTIFY_CLIENT_SECRET")

    now = time.time()
    if _SPOTIFY_TOKEN and now < (_SPOTIFY_TOKEN_EXPIRES_AT - 30):
        return _SPOTIFY_TOKEN

    basic = base64.b64encode(f"{SPOTIFY_CLIENT_ID}:{SPOTIFY_CLIENT_SECRET}".encode()).decode()

    resp = requests.post(
        "https://accounts.spotify.com/api/token",
        headers={
            "Authorization": f"Basic {basic}",
            "Content-Type": "application/x-www-form-urlencoded",
        },
        data={"grant_type": "client_credentials"},
        timeout=20,
    )

    resp.raise_for_status()
    data = resp.json()

    _SPOTIFY_TOKEN = data["access_token"]
    _SPOTIFY_TOKEN_EXPIRES_AT = now + int(data.get("expires_in", 3600))
    return _SPOTIFY_TOKEN


def _spotify_headers() -> Dict[str, str]:
    return {"Authorization": f"Bearer {_spotify_get_token()}"}


# -----------------------------
# Spotify search only
# -----------------------------
def _spotify_search_tracks(keyword: str, limit: int = 10, market: Optional[str] = "FR") -> List[Dict[str, Any]]:
    keyword = _sanitize_query_text(keyword)
    if not keyword:
        return []

    params = {"q": keyword, "type": "track", "limit": limit}
    if market:
        params["market"] = market

    resp = requests.get(
        "https://api.spotify.com/v1/search",
        headers=_spotify_headers(),
        params=params,
        timeout=20,
    )

    resp.raise_for_status()
    data = resp.json()
    tracks = data.get("tracks", {}).get("items", []) or []
    return tracks


# -----------------------------
# Vibe -> search query list
# -----------------------------
def _derive_keyword_from_vibe(vibe: Dict[str, Any]) -> str:
    energy = float(vibe.get("energy", 0.5))
    valence = float(vibe.get("valence", 0.5))
    acousticness = float(vibe.get("acousticness", 0.5))

    # Base keyword from numeric vibe only
    if energy < 0.35 and acousticness > 0.6:
        keyword = "peaceful acoustic"
    elif energy < 0.35:
        keyword = "ambient"
    elif energy > 0.7 and valence > 0.6:
        keyword = "happy upbeat"
    elif energy > 0.7:
        keyword = "energetic"
    elif valence > 0.65:
        keyword = "feel good"
    elif valence < 0.35:
        keyword = "melancholic"
    else:
        keyword = "mellow indie"

    return _sanitize_query_text(keyword)


def _build_search_queries(vibe: Dict[str, Any]) -> List[str]:
    """
    Multiple queries increases variety using only /search.
    """
    mood = (vibe.get("mood") or "").strip()
    aesthetic = (vibe.get("aesthetic") or "").strip()

    mood = _sanitize_query_text(mood)
    aesthetic = _sanitize_query_text(aesthetic)

    base = _derive_keyword_from_vibe(vibe)

    queries: List[str] = []
    if base:
        queries.append(base)

    # Soft expansions, sanitized
    if mood:
        queries.append(f"{mood} ambient")
        queries.append(f"{mood} acoustic")
        queries.append(f"{mood} instrumental")

    if aesthetic:
        queries.append(f"{aesthetic} ambient")
        queries.append(f"{aesthetic} piano")
        queries.append(f"{aesthetic} acoustic guitar")

    queries.append("lofi mellow instrumental")
    queries.append("ambient simple instrumental")
    queries.append("peaceful acoustic instrumental")
    queries.append("soft piano instrumental")

    # unique
    seen = set()
    out = []
    for q in queries:
        q2 = _sanitize_query_text(" ".join(q.split()).strip())
        if q2 and q2 not in seen:
            seen.add(q2)
            out.append(q2)

    return out[:10]


# -----------------------------
# Track formatting + dedupe
# -----------------------------
def _format_track_item(track: Dict[str, Any]) -> Dict[str, Any]:
    artists = track.get("artists", []) or []
    artist_name = artists[0].get("name") if artists else ""

    album = track.get("album", {}) or {}
    album_name = album.get("name") or ""

    images = album.get("images", []) or []
    cover_url = images[0].get("url") if images else None

    return {
        "id": track.get("id"),
        "title": track.get("name"),
        "artist": artist_name,
        "album": album_name,
        "release_date": album.get("release_date"),
        "spotify_url": ((track.get("external_urls") or {}).get("spotify")),
        "preview_url": track.get("preview_url"),
        "cover_url": cover_url,
    }


def _dedupe_tracks(tracks: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    seen: Set[str] = set()
    out: List[Dict[str, Any]] = []
    for t in tracks:
        tid = (t or {}).get("id")
        if not tid or tid in seen:
            continue
        seen.add(tid)
        out.append(t)
    return out


# -----------------------------
# GPT ranking (two modes)
# -----------------------------
def _compact_track_for_gpt(track: Dict[str, Any]) -> Dict[str, Any]:
    artists = track.get("artists", []) or []
    artist_name = artists[0].get("name") if artists else ""
    album = track.get("album", {}) or {}
    album_name = album.get("name") or ""
    release_date = album.get("release_date")

    return {
        "id": track.get("id"),
        "title": track.get("name"),
        "artist": artist_name,
        "album": album_name,
        "release_date": release_date,
        "has_preview": bool(track.get("preview_url")),
    }


def _gpt_rank_tracks(
    vibe: Dict[str, Any],
    tracks: List[Dict[str, Any]],
    top_n: int,
    mode: str,
) -> Tuple[List[Dict[str, Any]], Optional[str]]:
    """
    mode:
      - "top_matches": best fit to vibe
      - "ig_picks": more shareable and aesthetic picks, prefer has_preview when possible
    """
    if client is None:
        return (tracks[:top_n], "GPT disabled: no OPENAI_API_KEY configured")

    tracks = tracks[:100]
    items = [_compact_track_for_gpt(t) for t in tracks if t.get("id")]
    items = [x for x in items if x.get("id") and x.get("title")]

    if not items:
        return (tracks[:top_n], "No candidate metadata to rank")

    if mode == "ig_picks":
        sys = (
            "You are a music curator preparing IG story picks.\n"
            "Rank tracks by: aesthetic vibe, shareability, and pleasing titles/album naming.\n"
            "Prefer tracks with has_preview=true when quality is similar.\n"
            "Use ONLY the provided metadata.\n"
            "Return ONLY valid JSON.\n\n"
            "Output schema:\n"
            "{\n"
            '  "ranked_ids": ["track_id_1", "track_id_2", ...],\n'
            '  "notes": "one short sentence explaining the IG picks"\n'
            "}\n"
        )
    else:
        sys = (
            "You are a music curator.\n"
            "Rank tracks by how well they match the user's vibe.\n"
            "Use ONLY the provided metadata.\n"
            "Return ONLY valid JSON.\n\n"
            "Output schema:\n"
            "{\n"
            '  "ranked_ids": ["track_id_1", "track_id_2", ...],\n'
            '  "notes": "one short sentence about why these match"\n'
            "}\n"
        )

    user_payload = {
        "vibe": {
            "mood": vibe.get("mood"),
            "aesthetic": vibe.get("aesthetic"),
            "energy": vibe.get("energy"),
            "valence": vibe.get("valence"),
            "tempo_range": vibe.get("tempo_range"),
            "acousticness": vibe.get("acousticness"),
            "danceability": vibe.get("danceability"),
        },
        "top_n": int(top_n),
        "tracks": items,
    }

    resp = client.chat.completions.create(
        model=OPENAI_MODEL,
        messages=[
            {"role": "system", "content": sys},
            {"role": "user", "content": json.dumps(user_payload)},
        ],
        temperature=0.25,
    )

    raw = resp.choices[0].message.content or "{}"
    parsed = _safe_parse_json(raw)
    if not isinstance(parsed, dict):
        return (tracks[:top_n], "GPT returned non-JSON output")

    ranked_ids = parsed.get("ranked_ids")
    notes = parsed.get("notes")
    if not isinstance(notes, str):
        notes = None

    if not isinstance(ranked_ids, list):
        return (tracks[:top_n], notes or "GPT JSON missing ranked_ids")

    ranked_ids = [str(x) for x in ranked_ids if isinstance(x, (str, int))]
    ranked_ids = ranked_ids[:top_n]

    by_id = {t.get("id"): t for t in tracks if t.get("id")}
    ranked_tracks: List[Dict[str, Any]] = []
    used = set()

    for tid in ranked_ids:
        t = by_id.get(tid)
        if t and tid not in used:
            ranked_tracks.append(t)
            used.add(tid)

    if len(ranked_tracks) < top_n:
        for t in tracks:
            tid = t.get("id")
            if tid and tid not in used:
                ranked_tracks.append(t)
                used.add(tid)
            if len(ranked_tracks) >= top_n:
                break

    return (ranked_tracks, notes)

# -----------------------------
# Text input -> vibe (no image) 
# -----------------------------
def _extract_vibe_from_text(text: str) -> Dict[str, Any]:
    text = (text or "").strip()
    if not text:
        return {
            "mood": "neutral",
            "aesthetic": "general",
            "energy": 0.5,
            "valence": 0.5,
            "tempo_range": [90, 120],
            "acousticness": 0.5,
            "danceability": 0.5,
        }

    if client is None:
        # Fallback if no OpenAI key
        return {
            "mood": text[:60],
            "aesthetic": "from text",
            "energy": 0.5,
            "valence": 0.5,
            "tempo_range": [90, 120],
            "acousticness": 0.5,
            "danceability": 0.5,
        }

    sys = (
        "Return ONLY valid JSON. No extra text. "
        "Schema: {"
        "\"mood\": string, "
        "\"aesthetic\": string, "
        "\"energy\": number (0..1), "
        "\"valence\": number (0..1), "
        "\"tempo_range\": [int,int], "
        "\"acousticness\": number (0..1), "
        "\"danceability\": number (0..1)"
        "}"
    )

    resp = client.chat.completions.create(
        model=OPENAI_MODEL,
        messages=[
            {"role": "system", "content": sys},
            {"role": "user", "content": f"Extract the musical vibe from this text:\n{text}"},
        ],
        temperature=0.25,
    )

    raw = resp.choices[0].message.content or "{}"
    parsed = _safe_parse_json(raw)
    return parsed if isinstance(parsed, dict) else {"raw": raw}


# -----------------------------
# Main endpoint
# -----------------------------
@app.post("/recommend")
async def recommend(req: RecommendRequest):
    if not req.image_base64 and not req.text:
        return {"error": "Provide image or text"}

    vibe: Dict[str, Any] = {}
    used_queries: List[str] = []

    try:
        # 1) Extract vibe
        if req.image_base64:
            image_bytes = base64.b64decode(req.image_base64)
            optimized_bytes = optimize_image_to_jpeg(image_bytes, max_size=768, quality=70)

            if client is None:
                vibe = {
                    "mood": "soft dreamy",
                    "aesthetic": "pastel cozy",
                    "energy": 0.4,
                    "valence": 0.7,
                    "tempo_range": [85, 110],
                    "acousticness": 0.7,
                    "danceability": 0.5,
                }
            else:
                data_url = "data:image/jpeg;base64," + base64.b64encode(optimized_bytes).decode()
                resp = client.chat.completions.create(
                    model=OPENAI_MODEL,
                    messages=[
                        {
                            "role": "system",
                            "content": (
                                "Return ONLY valid JSON. No extra text. "
                                "Schema: {"
                                "\"mood\": string, "
                                "\"aesthetic\": string, "
                                "\"energy\": number (0..1), "
                                "\"valence\": number (0..1), "
                                "\"tempo_range\": [int,int], "
                                "\"acousticness\": number (0..1), "
                                "\"danceability\": number (0..1)"
                                "}"
                            ),
                        },
                        {
                            "role": "user",
                            "content": [
                                {"type": "text", "text": "Extract the musical vibe of this image."},
                                {"type": "image_url", "image_url": {"url": data_url}},
                            ],
                        },
                    ],
                )
                raw = resp.choices[0].message.content or "{}"
                parsed = _safe_parse_json(raw)
                vibe = parsed if isinstance(parsed, dict) else {"raw": raw}
        else:
            vibe = _extract_vibe_from_text(req.text or "")
            vibe["input_text"] = req.text

        # sanitize vibe
        vibe["energy"] = float(_clamp(float(vibe.get("energy", 0.5)), 0.0, 1.0))
        vibe["valence"] = float(_clamp(float(vibe.get("valence", 0.5)), 0.0, 1.0))
        vibe["acousticness"] = float(_clamp(float(vibe.get("acousticness", 0.5)), 0.0, 1.0))
        vibe["danceability"] = float(_clamp(float(vibe.get("danceability", 0.5)), 0.0, 1.0))

        # 2) Spotify: build pool using search only
        if not (SPOTIFY_CLIENT_ID and SPOTIFY_CLIENT_SECRET):
            return {
                "vibe": vibe,
                "top_matches": [],
                "ig_picks": [],
                "notes": {"top_matches": "No Spotify credentials", "ig_picks": "No Spotify credentials"},
            }

        used_queries = _build_search_queries(vibe)

        pool_tracks: List[Dict[str, Any]] = []
        for q in used_queries:
            pool_tracks.extend(_spotify_search_tracks(q, limit=10, market="FR"))

        pool_tracks = _dedupe_tracks(pool_tracks)

        # 3) Two different GPT rankings
        top_ranked, top_notes = _gpt_rank_tracks(vibe=vibe, tracks=pool_tracks, top_n=25, mode="top_matches")
        ig_ranked, ig_notes = _gpt_rank_tracks(vibe=vibe, tracks=pool_tracks, top_n=25, mode="ig_picks")

        return {
            "vibe": vibe,
            "top_matches": [_format_track_item(t) for t in top_ranked],
            "ig_picks": [_format_track_item(t) for t in ig_ranked],
            "notes": {
                "top_matches": top_notes,
                "ig_picks": ig_notes,
            },
            "debug": {
                "spotify_queries": used_queries,
                "candidate_pool_size": len(pool_tracks),
            },
        }

    except Exception as e:
        return {"error": str(e)}