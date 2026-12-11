# START HERE — 1-MINUTE ONBOARDING

You do **not** need to memorize slash commands, Git commands, or Roblox tool flags.
Just open this folder in **Antigravity IDE** (or your AI IDE) and chat normally in **English or Thai**.

---

## Step 1: Copy-Paste This Setup Prompt (First Time Only)

Paste this single line into your AI chat and press Enter:

> **Set up this Roblox project and install any missing tools for me. Tell me step by step if I need to click anything.**

*(Thai works automatically too: "ช่วยติดตั้งเครื่องมือและเซ็ตโปรเจกต์นี้ให้พร้อมทำงานหน่อย ถ้าต้องกดอนุญาตตรงไหนบอกทีละขั้น")*

---

## Step 2: Daily Natural-Language Examples

| What you want | Example message to AI (English or Thai) | What happens behind the scenes |
| :--- | :--- | :--- |
| **Continue previous work** | "Continue from yesterday" / "ทำต่อจากเมื่อวาน" | Runs `mem.py resume` (~100 tokens) to restore context |
| **Check machine health** | "Check if everything is ready" / "เช็กเครื่องให้หน่อย" | Runs `doctor.py` (Python, Git, Rokit, Rojo port, hooks) |
| **Build a new feature** | "Add a slide action when sprinting and pressing Crouch" | Enters `PLAN` (checks memory + contracts) -> waits for your approval -> checkpoints -> builds -> runs `gate.py` |
| **Small config tweak** | "Change sprint speed to 26" | Enters `MICRO` -> checkpoints -> patches immediately -> runs `gate.py` |
| **Fix a bug** | "TPS zoom broke" + paste red Studio Output error | Enters `FIX` -> checkpoints -> logs bug -> minimal patch -> runs `gate.py` |
| **Confirm bug fixed** | "Fixed, works now" / "หายแล้ว" | Enters `LEARN` -> moves bug to fixed + distills 1-line lesson |
| **Undo a bad AI edit** | "Undo that, go back" / "พังแล้ว ย้อนกลับก่อน" | Runs `ops.py undo` to restore the pre-edit checkpoint |
| **Save & commit changes** | "Save and commit my changes" / "เซฟงานลง Git" | Runs `ops.py sync` (runs `gate.py`, commits, and syncs safely if remote exists) |

---

## Golden Tip to Keep AI Fast & Cheap
When a feature is finished or a bug is closed, click **New Chat**.
The AI will **not** forget your project—all lessons and current state live in `logs/` and reload automatically via `mem.py`.
