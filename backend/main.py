from fastapi import FastAPI
from pydantic import BaseModel
import base64
from typing import Optional
from PIL import Image
import io

app = FastAPI()


class RecommendRequest(BaseModel):
    image_base64: Optional[str] = None
    text: Optional[str] = None


@app.get("/health")
def health():
    return {"ok": True}


@app.post("/recommend")
async def recommend(req: RecommendRequest):

    if not req.image_base64 and not req.text:
        return {"error": "Provide image or text"}

    original_size_kb = 0
    optimized_size_kb = 0

    if req.image_base64:
        image_bytes = base64.b64decode(req.image_base64)
        original_size_kb = len(image_bytes) / 1024

        # Open image
        image = Image.open(io.BytesIO(image_bytes))

        # Resize if needed
        max_size = 768
        image.thumbnail((max_size, max_size))

        # Convert to JPEG compressed
        buffer = io.BytesIO()
        image.convert("RGB").save(buffer, format="JPEG", quality=70)
        optimized_bytes = buffer.getvalue()

        optimized_size_kb = len(optimized_bytes) / 1024

    vibe = {
        "mood": "soft dreamy",
        "aesthetic": "pastel cozy",
        "energy": 0.4,
        "valence": 0.7,
        "tempo_range": [85, 110]
    }

    return {
        "vibe": vibe,
        "tracks": [
            {"title": "Mock Song 1", "artist": "Mock Artist", "score": 0.92},
            {"title": "Mock Song 2", "artist": "Mock Artist", "score": 0.88},
        ],
        "metrics": {
            "image_size_kb": round(original_size_kb, 2),
            "optimized_size_kb": round(optimized_size_kb, 2),
            "compression_ratio": round(
                optimized_size_kb / original_size_kb, 2
            ) if original_size_kb else 0,
            "tokens_used": 0,
        },
    }