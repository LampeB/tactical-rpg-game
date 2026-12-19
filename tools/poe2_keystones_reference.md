# PoE2 Keystones Reference
Source: https://game8.co/games/Path-of-Exile-2/archives/494052
Total: 35 keystones (34 active + 1 removed)

---

| Keystone | Effect |
|---|---|
| **Lord of the Wilds** *(NEW 0.4.0)* | You can equip a non-Unique Sceptre while wielding a Talisman / 50% less Spirit / Non-Minion Skills have 50% less Reservation Efficiency |
| **Primal Hunger** *(NEW 0.4.0)* | 100% more Maximum Rage / Regenerate 1 Rage per second per 4 Rage spent Recently / No rage effect |
| **Scarred Faith** *(NEW 0.4.0)* | 5% of Physical Damage prevented Recouped as Energy Shield per enemy Power / Energy Shield does not Recharge / You cannot Recover Energy Shield from Regeneration / You cannot Recover Energy Shield to above Armour |
| **Wildsurge Incantation** *(NEW 0.4.0)* | Storm and Plant Spells deal 50% more damage / Cost 50% less / Have 75% less duration |
| **Crimson Assault** | Bleeding you inflict is Aggravated / Base Bleeding Duration is 1 second |
| **Trusted Kinship** | You can have two Companions of different types / You have 30% less Defences / Companions have +1 to each Defence for every 2 of that Defence you have |
| **Acrobatics** | Can Evade all Hits / 75% less Evasion Rating |
| **Ancestral Bond** | Unlimited number of Summoned Totems / Totems reserve 75 Spirit each |
| **Avatar of Fire** | 75% of Damage Converted to Fire Damage / Deal no Non-Fire Damage |
| **Blackflame Covenant** | Fire Spells Convert 100% of Fire Damage to Chaos Damage / Chaos Damage from Fire Spells contributes to Flammability and Ignite Magnitude / Ignite inflicted with Fire Spells deals Chaos Damage instead of Fire Damage |
| **Blood Magic** | You have no Mana / Skill Mana Costs Converted to Life Costs |
| **Bulwark** | Dodge Roll cannot Avoid Damage / Take 30% less Damage from Hits while Dodge Rolling |
| **Chaos Inoculation** | Maximum Life becomes 1 / Immune to Chaos Damage and Bleeding |
| **Conduit** | If you would gain a Charge, Allies in your Presence gain that Charge instead |
| **Dance with Death** | 25% more Skill Speed while Off Hand is empty and you have a One-Handed Martial Weapon equipped in Main Hand |
| **Eldritch Battery** | Converts all Energy Shield to Mana / Doubles Mana Cost |
| **Elemental Equilibrium** | Infusion Remnants you create are always a Random Element |
| **Eternal Youth** | Life Recharges instead of Energy Shield / 50% less Life Recovery from Flasks |
| **Giant's Blood** | You can wield Two-Handed Axes, Maces, and Swords in one hand / Triple Attribute requirements of Martial Weapons / Inherent Life granted by Strength is halved |
| **Glancing Blows** | Chance to Evade is Unlucky / Chance to Deflect is Lucky |
| **Heartstopper** | Take 50% less Damage over Time if you've started taking DoT in the past second / Take 50% more Damage over Time if you haven't |
| **Hollow Palm Technique** | Can Attack as though using a Quarterstaff while both hand slots are empty / Unarmed Attacks gain Physical damage based on Skill Level / +1% Attack Speed per 25 Item Evasion Rating on Armour / +0.1% Critical Hit Chance per 10 Item Energy Shield on Armour |
| **Iron Reflexes** | Converts all Evasion Rating to Armour |
| **Mind Over Matter** | All Damage is taken from Mana before Life / 50% less Mana Recovery Rate |
| **Necromantic Talisman** | All bonuses from an Equipped Amulet apply to Minions instead of you |
| **Oasis** | Cannot use Charms / 30% more Recovery from Flasks |
| **Pain Attunement** | 30% less Critical Damage Bonus when on Full Life / 30% more Critical Damage Bonus when on Low Life |
| **Resolute Technique** | Accuracy Rating is Doubled / Never deal Critical Hits |
| **Resonance** | Gain Power Charges instead of Frenzy Charges / Gain Frenzy Charges instead of Endurance Charges / Gain Endurance Charges instead of Power Charges |
| **Ritual Cadence** | Invocation Skills instead Trigger Spells every 2 seconds / Cannot gain Energy while Triggering / Invoked Spells consume 50% less Energy |
| **Unwavering Stance** | Cannot be Light Stunned / Cannot Dodge Roll or Sprint |
| **Vaal Pact** | Life Leech is Instant / Cannot use Life Flasks |
| **Whispers of Doom** | You can apply an Additional Curse / Double Activation Delay of Curses |
| **Zealot's Oath** | Excess Life Recovery from regeneration is applied to Energy Shield / Energy Shield does not Recharge |
| ~~Walker of the Wilds~~ *(REMOVED)* | ~~Mana Leech recovers based on Elemental Damage Types instead of Physical Damage~~ |

---

## Design Patterns — What Makes a Good Keystone

Every keystone follows one of these structures:

### 1. Conversion (flip a core stat)
- Iron Reflexes: Evasion → Armour
- Eldritch Battery: Energy Shield → Mana
- Eternal Youth: Life Recharge instead of Energy Shield
- Blood Magic: Mana → Life costs
- Resonance: Rotate charge types

### 2. Big gain + big loss (tradeoff)
- Acrobatics: Can dodge anything / 75% less Evasion
- Giant's Blood: Wield 2H in one hand / triple requirements, halved life
- Pain Attunement: -30% crit at full life / +30% crit at low life
- Chaos Inoculation: Immune to chaos / 1 max life
- Vaal Pact: Instant leech / no life flasks
- Heartstopper: -50% DoT if recently hit / +50% DoT if not

### 3. Total playstyle lock
- Hollow Palm Technique: Entire build around being unarmed
- Ancestral Bond: Infinite totems but everything costs spirit
- Unwavering Stance: Cannot be stunned, cannot dodge — commit to tanking
- Resolute Technique: Never crit, but double accuracy

### 4. Ally/minion redirect
- Conduit: Your charges go to allies instead of you
- Necromantic Talisman: Amulet bonuses go to minions, not you
- Trusted Kinship: Two companions, but you lose 30% defences

### 5. Resource flip
- Primal Hunger: Double rage cap, rage regens but no rage effect
- Wildsurge Incantation: Spells hit 50% harder but last 75% shorter
- Crimson Assault: All bleeds are aggravated but last only 1 second

---

## Key Takeaway for Our Game

Keystones should feel like **a different game within the game**. The best ones:
- Make the player rethink their entire build strategy
- Have a penalty that creates new gameplay constraints (not just a stat nerf)
- Enable builds that are impossible without the keystone
- Are mutually exclusive with other keystones in spirit (you can only use one at a time meaningfully)
