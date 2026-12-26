#!/usr/bin/env python3
"""Sinh data/tournament/lion_fighters.json từ hai file trong data/tournament/source/.
Cập nhật danh sách: sửa file nguồn rồi chạy  python3 tools/import_fighters.py YYYY-MM-DD
Ngày là ngày chép dữ liệu. Mã võ sĩ (slug) được file lưu dùng nên đừng đổi."""
import json, re, sys, datetime, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "data" / "tournament"
DIVISIONS = {"48kg nữ": "f48", "52kg nữ": "f52", "56kg nữ": "f56", "52kg nam": "m52",
             "56kg nam": "m56", "60kg nam": "m60", "65kg nam": "m65", "70kg nam": "m70", "77kg nam": "m77"}

def main(date):
    datetime.date.fromisoformat(date)
    ranking = json.loads((ROOT / "source/lion_bxh.json").read_text(encoding="utf-8"))
    fighters, seen = [], set()
    lines = (ROOT / "source/lion_vo_si.txt").read_text(encoding="utf-8").splitlines()
    for number, line in enumerate(lines, 1):
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split("|")
        if len(parts) not in (5, 6) or not re.fullmatch(r"\d+-\d+-\d+", parts[3]):
            sys.exit(f"Dòng {number} sai định dạng: {line}")
        slug, name, label, record, country = parts[:5]
        if slug in seen or (label and label not in DIVISIONS):
            sys.exit(f"Dòng {number}: trùng mã hoặc hạng cân lạ: {line}")
        seen.add(slug)
        division = DIVISIONS.get(label, "")
        champion = len(parts) == 6 and parts[5] == "V"
        ranked = ranking["xep_hang"].get(division, [])
        rank = ranked.index(slug) + 1 if slug in ranked else 0
        wins, losses, draws = map(int, record.split("-"))
        fighters.append({
            "id": slug, "name": name, "nationality": country, "division": division,
            "gender": "" if not division else ("nu" if division[0] == "f" else "nam"),
            "wins": wins, "losses": losses, "draws": draws,
            "champion": champion, "rank": rank,
            # Chỉ coi là đang thi đấu khi có trong bảng xếp hạng hoặc đang giữ đai.
            "status": "champion" if champion else ("active" if rank else "unknown"),
            "title_note": ranking["ghi_chu_dai"].get(slug, ""),
            "history": ranking["lich_su"].get(slug, []),
            "url": f"https://lionchampionship.vn/vo-si/{slug}.html",
        })
    listed = {s for ids in ranking["xep_hang"].values() for s in ids} | set(ranking["lich_su"])
    if listed - seen:
        sys.exit(f"Bảng xếp hạng nhắc tới mã không có trong danh sách: {sorted(listed - seen)}")
    out = {
        "source": {
            "name": "LION Championship Fanzone (trang cộng đồng, không chính thức)",
            "url": "https://lionchampionship.vn/vo-si.html",
            "ranking_url": ranking["url"], "ranking_date": ranking["ngay_nguon"],
            "retrieved": date, "official": False,
        },
        "fighters": fighters,
    }
    (ROOT / "lion_fighters.json").write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(len(fighters), "võ sĩ;", sum(f["champion"] for f in fighters), "vô địch;",
          sum(f["status"] == "active" for f in fighters), "đang thi đấu")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Cách dùng: python3 tools/import_fighters.py YYYY-MM-DD")
    main(sys.argv[1])
