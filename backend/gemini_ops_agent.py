"""MacroPrep Phase 2 Backend AI Ops Agent Service (Google Cloud Run / Gemini API).

Run locally:
  export GEMINI_API_KEY="AIza..."
  python3 backend/gemini_ops_agent.py

Deploy to Cloud Run:
  gcloud run deploy macroprep-ops-agent --source ./backend --region us-central1 \
    --set-env-vars GEMINI_API_KEY="$GEMINI_API_KEY"
"""

from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
import urllib.request

GEMINI_MODEL = os.environ.get("GEMINI_MODEL", "gemini-2.5-flash")
GEMINI_API_KEY = os.environ.get("GEMINI_API_KEY", "")


def query_gemini_ops(question: str, telemetry: dict) -> dict:
    if not GEMINI_API_KEY:
        return {
            "poweredByGemini": False,
            "answer": "GEMINI_API_KEY is not set on the server. Configure it to enable live Gemini responses.",
        }

    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{GEMINI_MODEL}:generateContent?key={GEMINI_API_KEY}"
    )
    body = {
        "systemInstruction": {
            "parts": [
                {
                    "text": (
                        "You are MacroPrep AI Ops Agent for a personalised meal-prep "
                        "middle-agent platform connecting customers and partner restaurants. "
                        "Restaurants manage their own inventory and accept or propose alternatives "
                        "(max 3 back-and-forth exchanges, 5-minute turn timer). "
                        "Provide crisp, grounded operational insights from the JSON telemetry."
                    )
                }
            ]
        },
        "contents": [
            {
                "role": "user",
                "parts": [
                    {
                        "text": f"TELEMETRY:\n{json.dumps(telemetry)}\n\nQUESTION: {question}"
                    }
                ],
            }
        ],
    }

    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        data = json.loads(resp.read().decode("utf-8"))
        text = data["candidates"][0]["content"]["parts"][0]["text"].strip()
        return {"poweredByGemini": True, "model": GEMINI_MODEL, "answer": text}


class OpsAgentHandler(BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path != "/ops/ask":
            self.send_response(404)
            self.end_headers()
            return
        length = int(self.headers.get("Content-Length", "0"))
        payload = json.loads(self.rfile.read(length).decode("utf-8"))
        result = query_gemini_ops(
            question=payload.get("question", ""),
            telemetry=payload.get("telemetry", {}),
        )
        encoded = json.dumps(result).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8081"))
    print(f"MacroPrep Gemini Ops Agent listening on :{port}")
    HTTPServer(("0.0.0.0", port), OpsAgentHandler).serve_forever()
