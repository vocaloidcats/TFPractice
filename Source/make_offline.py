"""TFPractice without the online leaderboard: python make_offline.py
Copies TFPractice to Offline/TFPractice, cuts out everything that belongs to the leaderboard and makes the screens again
without it. Nothing that can send or ask for anything over the internet is left; at the end that is checked.
Every cut has to be found exactly once, so a change in the scripts can never leave a part behind unnoticed."""
import json, os, re, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "Offline"
S = OUT / "TFPractice" / "Script"
# Words that only the leaderboard uses. None of them may be left in any file.
LEFT = re.compile(r"http|\burl\b|websocket|://|leaderboard|TFPracticeBoard|TFPracticePick|EmbarkHttp|ServerRun|ServerLook|ServerForget|board-key|NewGuid|\bOnline\b|BoardTrack|BoardGun|BoardList|TrackOnline", re.I)


def cut(name, *steps):
    """Steps: ("text to remove", "text instead") or (first words, words where it goes on again, None)."""
    p = S / f"TFPractice{name}.as"
    s = p.read_bytes().decode("utf-8")
    for step in steps:
        a = step[0]
        if s.count(a) != 1:
            sys.exit(f"{p.name}: found {s.count(a)} times instead of once: {a[:90]!r}")
        i = s.index(a)
        end = s.index(step[1], i + len(a)) if len(step) == 3 else i + len(a)
        s = s[:i] + ("" if len(step) == 3 else step[1]) + s[end:]
    p.write_bytes(s.encode("utf-8"))


def main():
    shutil.rmtree(OUT, ignore_errors=True)
    shutil.copytree(HERE / "TFPractice", OUT / "TFPractice")
    (S / "TFPracticeBoard.as").unlink()
    (S / "TFPracticePick.as").unlink()
    cut("Core",
        ("    // The last answer of the leaderboard,", "    // The other player: their name", None),
        ("    // A finished run in a scenario, times in", "    // See TFPracticeSets::Write.", None),
        ("        TFPracticeBoard::Update();\n", ""))
    cut("Guns",
        ("    // The online leaderboards of the scenarios:", "    // How fast everything moves in the scenarios", None))
    cut("Guns",
        ("        if (Option == Race)\n            return 2;", "        if (Option == Race)\n            return 1;"))
    cut("Race",
        ("no bar, the own best, or the player picked for this scenario.", "no bar or the own best."),
        ("    const int32 Picked = 2;\n", ""),
        ("        // ---- Picked ----", "        // ---- Own ----", None),
        ("        // ---- Own ----\n", ""))
    cut("Score",
        ("        SendRun();\n", ""),
        ("    // ---- Leaderboard ----", "    // ---- Panel ----", None))
    cut("Result",
        ("over the time, and the\n// leaderboard. TFPracticeScore.as", "over the time.\n// TFPracticeScore.as"),
        ("    // The leaderboard was asked for, the run", "    void Empty()", None),
        ("        bAsked = false;\n        bSent = false;\n", ""),
        ("        DrawBoard();\n", ""),
        ("    // ---- Leaderboard ----", "    // ---- Buttons ----", None))
    cut("Menu",
        (", 4 = scenarios, 5 = leaderboard", ", 4 = scenarios"),
        ("    // The leaderboard on the screen, and which", "    private TArray<FString> ButtonNames;", None),
        ("Index < 6; Index++)\n                AddButton(\"Tab\"", "Index < 5; Index++)\n                AddButton(\"Tab\""),
        ("Index < 6; Index++)\n        {\n            FString Tab", "Index < 5; Index++)\n        {\n            FString Tab"),
        ("            AddButton(\"Pick25_0\");", "            for (int32 Index = 0; Index < TFPracticeGuns::Count; Index++)\n                AddButton(\"Gun\"", None),
        ("            if (Page == 5)\n                ShowBoard(Local);\n", ""),
        ("        if (Page == 5)\n            ShowBoard(Local);\n", ""),
        ("        if (Name.StartsWith(\"Board\"))\n", "        bLastStyle = false;", None),
        ("            if (Page == 5)\n            {\n                Changed();", "        }\n        Changed();", None),
        ("    // ---- Leaderboard ----", "    private bool Over(", None),
        ("        else if (Page == 5)\n            DrawBoard();\n", ""),
        ("        UpdateBoard(DeltaTime);\n", ""))
    about = OUT / "TFPractice" / "mod.json"
    mod = json.loads(about.read_text("utf-8-sig"))
    mod["description"] += " Offline version: without the online leaderboard and its web requests."
    about.write_text(json.dumps(mod, indent=2) + "\n", "utf-8")
    # The screens: the same script, told to leave the leaderboard out, working in this copy.
    for f in ("make_practice.py", "make_range.py"):
        shutil.copy(HERE / f, OUT / f)
    shutil.copytree(HERE / "ui", OUT / "ui", ignore=shutil.ignore_patterns("__pycache__"))
    (OUT / "TFDuels" / "Assets").mkdir(parents=True)
    shutil.copy(HERE / "TFDuels" / "Assets" / "TFDuels.json", OUT / "TFDuels" / "Assets")
    subprocess.run([sys.executable, "-B", "make_practice.py"], cwd=OUT, env={**os.environ, "OFFLINE": "1"}, check=True, stdout=subprocess.DEVNULL)
    for f in OUT.iterdir():
        if f.name != "TFPractice":
            shutil.rmtree(f) if f.is_dir() else f.unlink()
    left = [(p.name, m.group()) for p in (OUT / "TFPractice").rglob("*") if p.suffix in (".as", ".json", ".hlsl") and p != about for m in LEFT.finditer(p.read_text("utf-8-sig"))]
    if left:
        sys.exit(f"Something of the leaderboard is left: {left[:10]}")
    print(f"Offline/TFPractice {mod['version']}: nothing of the leaderboard is left")


if __name__ == "__main__":
    main()
