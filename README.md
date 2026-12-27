# Blackjack x86 Assembly API

Wraps a 32 bit MASM x86 assembly Blackjack program (`Simplified_Blackjack.asm`) behind Python FastAPI using `subprocess`.

## Run Locally
1. Build `Simplified_Blackjack.asm` into `program.exe`.
2. Run `py -m pip install -r requirements.txt`.
3. Run `py -m uvicorn app:app` and test `POST /run` at `/docs`.
