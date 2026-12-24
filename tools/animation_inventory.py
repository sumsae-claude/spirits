"""Generate the static field/duel inventory. Run with Python 3 and Pillow."""
import csv
import json
import re
from collections import Counter
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def data(name):
    return json.loads(read(f"data/{name}.json"))


def catalog(name):
    raw = read("scripts/battle/duel_moves.gd").split(f"const {name} := {{")[1].split("\n}")[0]
    return {key: json.loads(value) for key, value in
            re.findall(r'^\s*"([^"]+)":\s*(\[[^\]]+\])', raw, re.M)}


species = data("spirits")
skills = data("skills")
previews = data("spirit_previews")
summoner_skills = data("summoner_skills")
basic, moves = catalog("BASIC"), catalog("SKILLS")
profiles = read("scripts/battle/duel_profiles.gd")
rigs = set(re.findall(r'^\t"([^"]+)":', profiles.split("const V4_RIGS := {")[1].split("\n}")[0], re.M))
summoners = dict(re.findall(r'"(\w+)": \{"name": "([^"]+)", "en": "[^"]+", "weapon":',
                            read("scripts/autoload/game_state.gd")))
assert set(summoners) == set(data("summoner")["profiles"])
game = read("scripts/autoload/game_data.gd")
fps = re.search(r'const WALK_FPS := ([\d.]+)', game)[1]
frames = int(re.search(r'const WALK_FRAMES := (\d+)', game)[1])
used, missing = set(), set()


def check(path):
    used.add(path)
    if not (ROOT / path).is_file():
        missing.add(path)
        return "누락 " + path
    return path


def strip(path):
    if check(path) == path:
        with Image.open(ROOT / path) as image:
            n, r = divmod(image.width, image.height)
        if r or (path.endswith(".webp") and n != frames):
            missing.add(f"규격 오류 {path}")
        return f"{path} ({n}f)"
    return "누락 " + path


def stage(sid):
    n = 1
    for _ in range(3):
        sid = next((k for k, sp in species.items() if sp.get("evolves_to") == sid), None)
        if not sid:
            break
        n += 1
    return n


def character(sid, sp, summoner):
    el = sp["element"]
    folder = f"assets/spirit_previews/{sid}"
    preview = previews.get(sid, {})
    rig = "V4" if sid in rigs else "공통"
    hit = rig
    if summoner:
        kind = "소환사"
        sheet = f"assets/sprites/summoner_walk/{el}"
        walk = strip(sheet + ".png") + " + " + strip(sheet + "_64.png")
        idle = sheet + ".png #0"
    else:
        kind = "수호정령" if sp.get("guardian") else "동반자" if sp.get("companion") else "정령"
        sprite = f"assets/sprites/spirits/{sid}.png"
        portrait = f"assets/portraits/{sid}.png"
        idle = portrait if (ROOT / portrait).is_file() else sprite
        if preview and not preview.get("duel_only"):
            idle = folder + "/portrait.webp"
            if (ROOT / folder / "hit.webp").is_file() or preview.get("hit"):
                hit = check(folder + "/hit.webp")
        if preview.get("duel_idle"):
            idle = folder + "/duel_idle.webp"
        check(idle)
        if preview and (ROOT / folder / "walk.webp").is_file():
            walk = strip(folder + "/walk.webp")
        else:
            walk = "공통 sprite_pose " + check(sprite)
    return {"ID": sid, "이름": sp["name"], "구분": kind, "속성": el,
            "단계": stage(sid) if kind == "정령" else "-", "걷기": walk,
            "필드 대기": f"{fps} FPS " + ("공통 pose" if walk.startswith("공통") else "걷기 순환"),
            "전투 대기": idle, "피격": hit, "미스 회피": rig, "복귀": rig}


def actions(sp, summoner):
    yield "basic", "기본", "기본 공격"
    if summoner:
        for key, sk in summoner_skills.items():
            if sk.get("element_req") in (None, sp["element"]):
                yield key, "기술" if sk["type"] == "attack" else "지원", sk["name"]
        yield "dispel", "계약", "디스펠"
    else:
        for sk in sp["skills"]:
            yield sk["id"], "기술", skills[sk["id"]]["name"]
        if key := sp.get("hidden_skill"):
            yield key, "히든", skills[key]["name"]


def build():
    rows = []
    roster = {**species, **{"summoner_" + el: {"name": name, "element": el}
                            for el, name in summoners.items()}}
    for sid, sp in roster.items():
        actor = character(sid, sp, sid not in species)
        for key, kind, name in actions(sp, sid not in species):
            score = basic.get(sid) if key == "basic" else moves.get(key)
            motion, glyph, finish, beats = score or ["arc", "star", "flare", 2]
            cast = previews.get(sid, {}).get("casts", {}).get(key)
            if not score and not cast:
                missing.add(f"동작표 {sid}/{key}")
            source = "공통 DuelSequence"
            if sid in ("crimsonfox", "heavenfox") or key in ("foxfire_dance", "heaven_descent"):
                source = "V3 " + check("assets/battle/vfx/fire_v3_sheet.png")
            fx = motion + " / " + glyph
            if cast:
                path = f"assets/spirit_previews/{sid}/{key}"
                source = check(path + ".webp")
                fx = check(path + "_vfx.webp") if "effect" in cast else "시트 내장"
                finish = fx
            rows.append({**actor, "행동": kind, "기술 ID": key, "기술명": name,
                         "공격 준비": source, "투사체 또는 궤적": fx, "명중 또는 종결": finish,
                         "시전 프레임": cast["frames"] if cast else "-",
                         "발사 비율": cast.get("release", "-") if cast else "-",
                         "타격 비율": cast.get("impact", "-") if cast else "-",
                         "연결": "정적 등록" if score else ("시트 등록·동작표 기본값" if cast else "기본값 대체")})
    drafts = dict(re.findall(r'^\| (\S+) `(\w+)` \|', read("docs/WATER_ANIMATION_HANDOFF.md"), re.M))
    names = {v: k for k, v in drafts.items()}
    for path in sorted((ROOT / "art/water_walk").glob("*/walk.webp")):
        sid = path.parent.name
        rows.append({"ID": "draft/" + sid, "이름": names.get(sid, sid), "구분": "시안",
                     "속성": "water", "걷기": strip(path.relative_to(ROOT).as_posix()), "연결": "미등록"})
    return rows


if __name__ == "__main__":
    rows = build()
    with (ROOT / "docs/animation_inventory.csv").open("w", encoding="utf-8-sig", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print(Counter(row.get("행동", "시안") for row in rows))
    print(Counter(row["구분"] for row in rows if row.get("행동") == "기본"))
    print("V4", len(rigs), "V4 미등록", sorted(species.keys() - rigs))
    print("시전 시트", Counter(row["속성"] for row in rows if row.get("시전 프레임", "-") != "-"))
    unseen = {p.relative_to(ROOT).as_posix() for p in (ROOT / "assets/spirit_previews").rglob("*.webp")} - used
    print("미참조 시트", sorted(unseen))
    print("동작표 기본값", [(r["ID"], r["기술 ID"]) for r in rows if "기본값" in r["연결"]])
    print("미할당 기술", sorted(skills.keys() - {r.get("기술 ID") for r in rows}))
    print("미할당 동작표", sorted(moves.keys() - {r.get("기술 ID") for r in rows}))
    print("누락", sorted(missing))
    if missing:
        raise SystemExit(1)
