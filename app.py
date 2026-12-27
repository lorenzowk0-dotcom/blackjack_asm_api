from pathlib import Path
import subprocess
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

app = FastAPI(title="x86 Assembly API Wrapper")
EXE_PATH = Path(__file__).parent / "program.exe"

class RunRequest(BaseModel):
    inputs: list[str] = ["S"]

@app.get("/health")
def health():
    return {"status": "ok", "binary_found": EXE_PATH.exists()}

@app.post("/run")
def run_assembly(payload: RunRequest):
    if not EXE_PATH.exists():
        raise HTTPException(status_code=404, detail="Compiled binary not found")
    stdin_data = "\n".join(payload.inputs) + ("\n" if payload.inputs else "")
    try:
        result = subprocess.run([str(EXE_PATH)], input=stdin_data, text=True, capture_output=True, timeout=2)
        return {"exit_code": result.returncode, "timed_out_at_prompt": False, "stdout": result.stdout, "stderr": result.stderr}
    except subprocess.TimeoutExpired as exc:
        out = exc.stdout.decode(errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
        err = exc.stderr.decode(errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or "")
        return {"exit_code": None, "timed_out_at_prompt": True, "stdout": out, "stderr": err}
