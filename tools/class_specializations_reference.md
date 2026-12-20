# Class & Specialization Reference
*Proposed identities — review and correct as needed*

---

## System Primer (read before designing notables)

Skills come from **weapons** (`granted_skills` on ItemData). The passive tree **never grants skills directly** — it modifies stats and combat mechanics only.

**Stats the tree can modify:**
- Offensive: `PHYS_ATK`, `MAG_ATK`, `CRIT_RATE`, `LUCK`
- Defensive: `PHYS_DEF`, `MAG_DEF`, `MAX_HP`, `MAX_MP`
- Mobility: `SPEED`
- Conditional: status effect proc chance/damage, gem reach, weapon-type bonuses, counter-attack, HP thresholds

**Weapon type tags (for conditional passives):**
- `MELEE` — Swords, Maces, Axes, Daggers
- `RANGED` — Bows
- `MAGIC` — Staffs, Wands, Rods, Scepters

**Status effects:** Burn, Chill, Poison, Shock, Bleed (planned), Silence (planned)

**Gem system:** Gems modify adjacent items in the Tetris grid via reach patterns. Passives can boost gem reach, gem bonus strength, or conditional rules.

**Design rule:** Specializations marked ⚠️ require a new item type or combat mechanic — design freely, but flag for later implementation. The passive nodes for those specs can be written now; the underlying mechanic gets built when the spec is implemented.

---

## 1. Archer
**Identity:** Ranged physical damage dealer. Master of distance, precision, and mobility. Excels at picking enemies apart before they close in.
**Primary weapon type:** RANGED (Bow)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Sniper** | Single-target precision. Patience, high crit multipliers, and lethal finishing shots. | CRIT_RATE, CRIT_DAMAGE, PHYS_ATK at range |
| **Hunter** | Traps, marks, and persistent damage. Tracks prey with Poison/DoT and terrain control. | Poison proc chance, SPEED, LUCK, conditional damage vs debuffed targets |
| **Volley** | Multi-arrow AoE. Crowd suppression, spread shots, and pin-down mechanics. | PHYS_ATK for RANGED, Shock/Chill proc chance, hit count bonuses |

---

## 2. Cleric
**Identity:** Divine spellcaster. Channels holy power to heal allies and punish the wicked. The backbone of any party — but also capable of righteous wrath.
**Primary weapon type:** MAGIC (Staff)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Restoration** | Pure healing focus. Maximizes recovery, resurrection, and protective wards. | MAX_HP, MAX_MP, MAG_ATK for healing, MP regen |
| **Inquisitor** | Offensive holy magic. Smite, debuffs, and divine judgment against enemies. | MAG_ATK, status resist penetration, bonus vs debuffed/Burned targets |
| **Guardian** | Protective auras and party-wide buffs. Makes the whole team harder to kill. | PHYS_DEF, MAG_DEF, MAX_HP flat bonuses, counter-attack chance |

---

## 3. Monk
**Identity:** Unarmed martial artist who channels inner energy (chi). Strikes fast and hard, then flows away before the enemy can respond.
**Primary weapon type:** MELEE (Dagger / unarmed — no weapon equipped bonus passives)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Striker** | Raw burst and combo chains. Maximum hits per turn, crushing finishers. | PHYS_ATK, CRIT_RATE, bonus on consecutive hits |
| **Tempest** | Wind and speed. Evasion, counter-attacks, and interrupting enemy actions. | SPEED, counter-attack chance, PHYS_DEF when not hit last turn |
| **Enlightened** | Chi mastery. Energy regen, passive buffs, and wisdom-based stat scaling. | MAX_MP, MP regen, MAG_DEF, conditional bonus from full MP |

---

## 4. Paladin
**Identity:** Holy warrior in heavy armor. Balanced between dealing divine punishment and protecting allies. Immovable on the front line.
**Primary weapon type:** MELEE (Sword or Mace) + Shield

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Crusader** | Aggressive holy offense. Charges, smite damage, and judgment on evil targets. | PHYS_ATK, MAG_ATK for Burn/Shock, bonus vs debuffed enemies |
| **Sentinel** | Pure tank. Damage reduction, taunt, and retribution when struck. | PHYS_DEF, MAX_HP, counter-attack on hit, HP threshold bonuses |
| **Devotion** | Faith auras and resistance. Buffs the whole team through spiritual presence. | MAG_DEF, status resistance, MAX_MP, bonus from high HP % |

---

## 5. Assassin
**Identity:** Shadow operative. Strikes from concealment for devastating burst damage, then vanishes. Fragile but lethal when the moment is right.
**Primary weapon type:** MELEE (Dagger)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Shadow** | Stealth mechanics, backstab multipliers, and evasion after striking. | CRIT_RATE, SPEED, bonus damage on first hit, LUCK |
| **Venomancer** | Poison and DoT stacking. Applies crippling conditions that compound over time. | Poison proc chance, Poison damage, CRIT_RATE for multi-stack |
| **Cutthroat** | Pure burst and execute. Finishes wounded targets with brutal, unconditional damage. | PHYS_ATK, bonus damage below HP threshold (enemy), CRIT_RATE |

---

## 6. Wizard
**Identity:** Pure elemental caster. Commands fire, ice, and lightning at extreme power. No armor, no melee — just overwhelming magical output.
**Primary weapon type:** MAGIC (Staff / Wand)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Pyromancer** | Fire and Burn DoT. Area explosions, spreading flames, and melt-over-time. | MAG_ATK, Burn proc chance, Burn damage/duration |
| **Cryomancer** | Ice and slow. Freeze control, brittle debuffs, and area denial. | MAG_ATK, Chill proc chance, Chill duration, SPEED penalty on enemies |
| **Stormcaller** | Lightning and speed. Chain lightning, initiative bonuses, and Shock paralysis. | MAG_ATK, Shock proc chance, SPEED, bonus vs Shocked targets |

---

## 7. Battle Mage
**Identity:** Melee fighter who fuses physical attacks with arcane power. Hits hard, takes hits, and casts spells in the same breath.
**Primary weapon type:** MELEE (Sword/Mace) + MAGIC (Staff/Scepter in off-hand)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Spellblade** | Enchanted weapons. Melee attacks trigger status effects; stat bonuses when both MELEE and MAGIC weapons are equipped simultaneously. | PHYS_ATK + MAG_ATK hybrid, Burn/Shock proc on melee hits |
| **Arcane Warrior** | Tanky mage. Uses armor to extend survivability long enough to cast. | PHYS_DEF, MAG_DEF, MAX_HP, MAG_ATK scaling with DEF |
| **Runemaster** | Gem power amplification. Gems in the inventory grid affect more items with greater force. | Gem reach bonus, gem bonus strength, conditional gem effects |

---

## 8. Druid
**Identity:** Nature conduit. Shapeshifts, commands the elements of the wild, and summons natural allies. Highly flexible — strength comes from committing to one form.
**Primary weapon type:** MAGIC (Staff) or MELEE (form-dependent)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Shapeshifter** ⚠️ | Transforms into a beast form via a Form item. Each form changes your active weapon type bonuses and visual. The tree amplifies form bonuses and reduces shift cost. | PHYS_ATK (beast form), form bonus strength, form duration/cost *(requires Form item type — see Future Mechanics)* |
| **Naturalist** | Nature spells and status spread. Vines, thorns, roots — Poison and Chill applied through magic. | MAG_ATK, Poison + Chill proc chance, DoT damage |
| **Summoner** ⚠️ | Places Familiar items in the grid. Familiars act as passive allies or buff emitters in combat. The tree boosts familiar stats and reach. | Familiar ATK/DEF/HP, familiar ability strength *(requires Familiar item type — see Future Mechanics)* |

---

## 9. Troubadour
**Identity:** Performance mage. Uses music and art as weapons and shields. Buffs, debuffs, and crowd control through inspiration and dissonance.
**Primary weapon type:** MAGIC (Wand / Rod) or any — identity is in gem/inventory arrangement

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Minstrel** | Party-wide morale and support. Healing amplification and MAX_MP for sustained casting. | MAX_MP, MP regen, MAG_ATK for buffs, MAX_HP |
| **Dissonance** | Debuffs and mental damage. Silence, Shock, and crumbling enemy resistances. | Shock/Silence proc chance, MAG_ATK, LUCK, SPEED penalty application |
| **Virtuoso** ⚠️ | Gets stronger the more actions they take in a fight. Stats scale with combat turn counter. | PHYS_ATK or MAG_ATK, CRIT_RATE, SPEED — all scaling with action count *(requires per-battle action counter mechanic — see Future Mechanics)* |

---

## 10. Drunken Master
**Identity:** Unpredictable brawler who fights better the more chaotic the situation. Luck, improvisation, and stumbling into devastating attacks.
**Primary weapon type:** MELEE (Mace / Dagger — improvised weapons)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Carouser** | Luck and chaos. High variance but powerful effects; LUCK converts into combat power. | LUCK (heavily), random status effect proc, PHYS_ATK scaling with LUCK |
| **Swaying Reed** | Drunken evasion and counter-attack. Impossible to pin down; strikes on the riposte. | SPEED, counter-attack chance, PHYS_DEF, bonus from low HP |
| **Brewmaster** | Status effect specialist. Applies Poison, Chill, Burn through improvised means. | Status proc chance (all types), LUCK, PHYS_ATK bonus while any status is active on target |

---

## 11. Tribal Warrior (Berserker)
**Identity:** Rage-fueled frontline destroyer. Sacrifices defense entirely for overwhelming, escalating offense. Gets stronger the more damage they take.
**Primary weapon type:** MELEE (Axe / Mace, preferably 2H)

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Berserker** | Pure rage damage. PHYS_ATK scales inversely with current HP — the lower they drop, the harder they hit. | PHYS_ATK, bonus at low HP, Bleed proc chance |
| **Warchief** ⚠️ | Battle cries and intimidation. Passive auras that boost the full party's combat stats. | Party PHYS_ATK aura, SPEED (team), PHYS_DEF reduction on enemies *(requires party passive aura mechanic — see Future Mechanics)* |
| **Ancestral** | Spiritual rage. Status effects from tribal magic alongside physical fury. | Burn + Poison proc from MELEE, MAG_ATK secondary, LUCK |

---

## 12. Battle Healer
**Identity:** Fist fighter with a razor-thin life pool. Each punch costs them health (recoil damage), but they regenerate every turn. A constant cycle of self-destruction and recovery.
**Primary weapon type:** MELEE (Gauntlets/Fists) ⚠️ *requires Gauntlet weapon type with built-in self-damage on attack*

| Spec | Identity | Stat Focus |
|------|----------|------------|
| **Iron Fist** | Maximize punch output. The self-damage becomes fuel — more regen = more hits = more damage. | PHYS_ATK, MAX_HP (small pool management), HP regen rate |
| **Bloodrush** | Accelerate the cycle. Faster regen, faster hits, high SPEED to act more often per regen tick. | SPEED, HP regen, PHYS_ATK on consecutive turns, CRIT_RATE |
| **Penitent** | Masochistic faith. Taking self-damage empowers MAG_ATK — suffering becomes holy strength. | MAG_ATK scaling with HP lost per battle, PHYS_DEF, MAX_MP |

---

## Future Mechanics to Implement

These are flagged as needed by the specializations above. None block passive tree design — the notables can reference these mechanics now and the system gets built later.

| Mechanic | Needed By | Description |
|----------|-----------|-------------|
| **Form item type** | Druid/Shapeshifter | A new equippable item (Totem / Talisman subtype) that puts the character into a named beast form. Form changes active weapon-type bonuses and possibly the character model. Passives boost form bonus strength and reduce shift cost/duration. |
| **Familiar item type** | Druid/Summoner | Small 1×1 or 1×2 items placed in the grid that spawn a passive ally in combat. Allies have ATK/DEF/HP stats drawn from the item and amplified by passives. |
| **Per-battle action counter** | Troubadour/Virtuoso | A combat variable that increments each time the character takes an action. Passive nodes reference it as a scaling multiplier. Resets at battle start. |
| **Party passive aura** | Tribal Warrior/Warchief | A passive effect category that applies stat bonuses to all party members (not just the character). Needs a distinct slot or tag in the passive effects system so it isn't double-applied. |
| **Gauntlet/Fist weapon type** | Battle Healer | A new MELEE weapon subtype. Grants skills, deals PHYS_ATK damage, but deals a fixed HP cost to the attacker on each attack. Small damage, paired with per-turn regen passives to sustain the loop. |
