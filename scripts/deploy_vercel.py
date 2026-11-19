"""Publica o build web do OnSupport na Vercel pela API REST (sem Node/CLI).

Uso:
    flutter build web --release --dart-define-from-file=config/supabase.json
    VERCEL_TOKEN=... python scripts/deploy_vercel.py [--preview] [--project onsupport]

Variáveis opcionais: VERCEL_TEAM_ID (conta de time) e VERCEL_PROJECT.
O token é criado em https://vercel.com/account/tokens e nunca deve ir para o Git.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

API = "https://api.vercel.com"
BUILD_DIR = Path(__file__).resolve().parent.parent / "build" / "web"


def request(method: str, path: str, token: str, *, body: bytes | None = None,
            headers: dict[str, str] | None = None, team: str | None = None) -> dict:
    url = f"{API}{path}"
    if team:
        url += ("&" if "?" in url else "?") + f"teamId={team}"
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("Authorization", f"Bearer {token}")
    for key, value in (headers or {}).items():
        req.add_header(key, value)
    try:
        with urllib.request.urlopen(req, timeout=120) as response:
            data = response.read()
            return json.loads(data) if data else {}
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")
        raise SystemExit(f"Vercel {method} {path} -> HTTP {error.code}: {detail}") from None


def collect_files() -> list[tuple[str, Path, str, int]]:
    if not (BUILD_DIR / "index.html").exists():
        raise SystemExit(
            "build/web não encontrado. Rode antes:\n"
            "  flutter build web --release --dart-define-from-file=config/supabase.json"
        )
    files = []
    for path in sorted(BUILD_DIR.rglob("*")):
        if path.is_file():
            data = path.read_bytes()
            relative = path.relative_to(BUILD_DIR).as_posix()
            files.append((relative, path, hashlib.sha1(data).hexdigest(), len(data)))
    return files


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--preview", action="store_true", help="publica como prévia, não produção")
    parser.add_argument("--project", default=os.environ.get("VERCEL_PROJECT", "onsupport"))
    args = parser.parse_args()

    token = os.environ.get("VERCEL_TOKEN", "").strip()
    if not token:
        raise SystemExit("Defina VERCEL_TOKEN (https://vercel.com/account/tokens).")
    team = os.environ.get("VERCEL_TEAM_ID") or None

    files = collect_files()
    total = sum(size for *_, size in files)
    print(f"Enviando {len(files)} arquivos ({total / 1_048_576:.1f} MB)...")
    for index, (relative, path, sha, size) in enumerate(files, 1):
        request("POST", "/v2/files", token, body=path.read_bytes(), team=team, headers={
            "Content-Type": "application/octet-stream",
            "Content-Length": str(size),
            "x-vercel-digest": sha,
        })
        if index % 20 == 0 or index == len(files):
            print(f"  {index}/{len(files)}")

    payload = {
        "name": args.project,
        "files": [{"file": rel, "sha": sha, "size": size} for rel, _, sha, size in files],
        # Arquivos já compilados: a Vercel só serve, sem etapa de build.
        "projectSettings": {
            "framework": None,
            "buildCommand": None,
            "installCommand": None,
            "outputDirectory": None,
        },
    }
    if not args.preview:
        payload["target"] = "production"
    deployment = request(
        "POST", "/v13/deployments?skipAutoDetectionConfirmation=1", token,
        body=json.dumps(payload).encode("utf-8"), team=team,
        headers={"Content-Type": "application/json"},
    )
    deployment_id = deployment["id"]
    print(f"Deploy criado: https://{deployment['url']} (aguardando ficar pronto)")

    for _ in range(90):
        state = request("GET", f"/v13/deployments/{deployment_id}", token, team=team)
        status = state.get("readyState") or state.get("status")
        if status == "READY":
            aliases = state.get("alias") or []
            print("Publicado!")
            for alias in aliases:
                print(f"  https://{alias}")
            print(f"  https://{state['url']}")
            return
        if status in {"ERROR", "CANCELED"}:
            raise SystemExit(f"Deploy falhou: {status} {state.get('errorMessage', '')}")
        time.sleep(4)
    raise SystemExit("Tempo esgotado aguardando o deploy; confira no painel da Vercel.")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(130)
