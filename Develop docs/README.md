# Develop Docs

Design notes, plans, and AI prompt packages for Endless Runner.  
Not shipped in the APK (see `export_presets.cfg` exclude).

## Folder layout

| Folder | Contents |
|--------|----------|
| **[start/](start/)** | START prompts — run these first for a package |
| **[prompts/](prompts/)** | Numbered prompt lists (execute one at a time) |
| **[plans/](plans/)** | High-level design / feature plans |
| **[refs/](refs/)** | Reference art (cyber city mood boards) |
| **[meta/](meta/)** | Step controller, brief copy, current step pointer |

## Chronological packages

| Order | START | Prompts | Plan | Progress log |
|------:|-------|---------|------|--------------|
| 1 | [start/START_PROMPT.md](start/START_PROMPT.md) | [prompts/prompts_3D.md](prompts/prompts_3D.md) | [plans/3D_Complete_Plan.md](plans/3D_Complete_Plan.md) | `progress_logs/01_base_3d.md` |
| 2 | [start/START_PROMPT_Polish.md](start/START_PROMPT_Polish.md) | [prompts/prompts_Polish.md](prompts/prompts_Polish.md) | [plans/Polish_Plan_3D.md](plans/Polish_Plan_3D.md) | `progress_logs/02_polish.md` |
| 3 | [start/START_PROMPT_NextPhase.md](start/START_PROMPT_NextPhase.md) | [prompts/prompts_NextPhase.md](prompts/prompts_NextPhase.md) | — | `progress_logs/03_nextphase.md` |
| 4 | [start/12_START_PROMPT_ProDesign.md](start/12_START_PROMPT_ProDesign.md) | [prompts/11_prompts_ProDesign.md](prompts/11_prompts_ProDesign.md) | — | `progress_logs/04_prodesign.md` |
| 5 | [start/14_START_PROMPT_TwoFloors.md](start/14_START_PROMPT_TwoFloors.md) | [prompts/13_prompts_TwoFloors_Ramp.md](prompts/13_prompts_TwoFloors_Ramp.md) | — | `progress_logs/05_twofloors.md` |
| 6 | [start/16_START_PROMPT_TopTier.md](start/16_START_PROMPT_TopTier.md) | [prompts/15_TOP_TIER_PROMPTS.md](prompts/15_TOP_TIER_PROMPTS.md) | — | `progress_logs/06_toptier.md` |
| 7 | [start/18_START_EMERGENCY.md](start/18_START_EMERGENCY.md) | [prompts/17_EMERGENCY_PLAYABLE_PASS.md](prompts/17_EMERGENCY_PLAYABLE_PASS.md) | — | `progress_logs/07_emergency.md` |
| 8 | [start/23_START_PROMPT_Obstacles_Underground.md](start/23_START_PROMPT_Obstacles_Underground.md) | [prompts/22_prompts_Obstacles_Underground.md](prompts/22_prompts_Obstacles_Underground.md) | [plans/21_Plan_Obstacles_Underground.md](plans/21_Plan_Obstacles_Underground.md) | `progress_logs/08_obstacles_underground.md` |
| 9 | [start/26_START_PROMPT_Sound_Design.md](start/26_START_PROMPT_Sound_Design.md) | [prompts/25_prompts_Sound_Design.md](prompts/25_prompts_Sound_Design.md) | [plans/24_Plan_Sound_Design.md](plans/24_Plan_Sound_Design.md) | `progress_logs/09_sound_design.md` |
| 10 | [start/27_START_PROMPT_MainMenu_BG.md](start/27_START_PROMPT_MainMenu_BG.md) | (single task) | — | `progress_logs/10_mainmenu_bg.md` |
| 11 | [start/29_START_PROMPT_Premium.md](start/29_START_PROMPT_Premium.md) | [prompts/28_prompts_Premium_Feel.md](prompts/28_prompts_Premium_Feel.md) | — | `progress_logs/11_premium.md` |
| 12 | [start/32_START_PROMPT_Full_Audit.md](start/32_START_PROMPT_Full_Audit.md) | [prompts/31_prompts_Full_Audit.md](prompts/31_prompts_Full_Audit.md) | [plans/30_Master_Plan_2026.md](plans/30_Master_Plan_2026.md) | `progress_logs/12_full_audit.md` |
| 13 | [start/35_START_PROMPT_Professional_Flow.md](start/35_START_PROMPT_Professional_Flow.md) | [prompts/34_prompts_Professional_Flow.md](prompts/34_prompts_Professional_Flow.md) | [plans/33_Plan_Professional_Flow.md](plans/33_Plan_Professional_Flow.md) | `progress_logs/13_professional_flow.md` |
| 14 | [start/37_START_PROMPT_Long_Full.md](start/37_START_PROMPT_Long_Full.md) | [prompts/36_prompts_Long_Full_Obstacles.md](prompts/36_prompts_Long_Full_Obstacles.md) | — | `progress_logs/14_long_full.md` |
| 15 | [start/40_START_PROMPT_QA_Godmode.md](start/40_START_PROMPT_QA_Godmode.md) | [prompts/39_prompts_QA_Godmode.md](prompts/39_prompts_QA_Godmode.md) | [plans/38_Plan_QA_Godmode.md](plans/38_Plan_QA_Godmode.md) | `progress_logs/17_qa_godmode.md` |
| 16 | [start/40_START_PROMPT_Color_Readability.md](start/40_START_PROMPT_Color_Readability.md) | (single task) | — | `progress_logs/18_color_readability.md` |

## How to run a package

1. Open the **START** file in `start/`.
2. Follow the linked plan + prompts under `plans/` and `prompts/`.
3. After each prompt, append a summary to the matching file in **`progress_logs/`** (repo root sibling folder).

## Meta tools

- [meta/19_STEP_CONTROLLER.md](meta/19_STEP_CONTROLLER.md) + [start/20_START_ONE_STEP.md](start/20_START_ONE_STEP.md) — one-step TopTier controller  
- [meta/current_step.txt](meta/current_step.txt) — last step id for controller  
