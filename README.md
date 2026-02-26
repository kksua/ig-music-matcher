<h1 align="center">🎵 IG Music Matcher</h1>

<p align="center">
AI-powered music recommendation system that transforms text or images into curated Spotify track lists.
</p>

---

## Overview

IG Music Matcher is an AI-driven music recommendation engine that:

- Extracts musical vibe from text or images  
- Builds a Spotify candidate pool using smart query expansion  
- Uses GPT to intelligently re-rank tracks  
- Returns curated lists:

It combines language models, vision models, and Spotify search to simulate a digital music curator.

---

## 🎬 Demo

https://github.com/user-attachments/assets/67203219-2e1a-4876-8fb3-32f863340861


---

> [!IMPORTANT]
> This project requires Spotify API credentials and an OpenAI API key to run locally.  
> All credentials must be stored securely in a `.env` file.  
> Keys are never exposed to the frontend.

---

## 🛠 Tech Stack

| Layer        | Technology |
|-------------|------------|
| Backend     | FastAPI |
| AI Model    | OpenAI GPT-4o-mini |
| Vision      | GPT Vision |
| Music API   | Spotify Web API |
| Database    | Supabase |
| Language    | Python |
| Frontend    | Flutter |

---

## Installation

### 1️⃣ Clone the repository

```bash
git clone https://github.com/your-username/ig-music-matcher.git
cd ig-music-matcher/backend
```
### 2️⃣ Create virtual environment

```bash
python -m venv venv
source venv/bin/activate
```
Windows:
```bash
venv\Scripts\activate
```
### 3️⃣ Install dependencies
```bash
pip install -r requirements.txt
```

### 4️⃣ Create .env file

```bash
Create a .env file inside the backend folder:

OPENAI_API_KEY=your_openai_key
OPENAI_MODEL=gpt-4o-mini

SPOTIFY_CLIENT_ID=your_spotify_client_id
SPOTIFY_CLIENT_SECRET=your_spotify_client_secret

SUPABASE_URL=your_supabase_url
SUPABASE_SERVICE_ROLE_KEY=your_supabase_key
```

### 5️⃣ Run backend

```bash
uvicorn main:app --reload

API available at:

http://127.0.0.1:8000
```

