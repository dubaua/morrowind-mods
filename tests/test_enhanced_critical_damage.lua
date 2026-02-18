_G.__TEST = true

_G.mwse = _G.mwse or {
  loadTranslations = function() return function(key) return key end end,
  loadConfig = function() return nil end,
}

_G.event = _G.event or {register = function() end}

do
  if not _G.tes3 then _G.tes3 = {} end

  if not _G.tes3.weaponType then
    local weaponType = {}
    local nextId = 1
    local function add(name)
      weaponType[name] = nextId
      nextId = nextId + 1
    end

    add("shortBladeOneHand")
    add("longBladeOneHand")
    add("longBladeTwoClose")
    add("bluntOneHand")
    add("bluntTwoClose")
    add("bluntTwoWide")
    add("spearTwoWide")
    add("axeOneHand")
    add("axeTwoHand")
    add("marksmanBow")
    add("marksmanCrossbow")
    add("marksmanThrown")
    add("arrow")
    add("bolt")

    _G.tes3.weaponType = weaponType
  end

  if not _G.tes3.attribute then _G.tes3.attribute = {luck = 0} end

  if not _G.tes3.skill then _G.tes3.skill = {handToHand = 1} end

  if not _G.tes3.actorType then _G.tes3.actorType = {player = 0, npc = 1, creature = 2} end

  if not _G.tes3.playSound then _G.tes3.playSound = function() end end
end

local luaunit = require("luaunit")

local function getScriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then source = source:sub(2) end
  return source:match("^(.*)[/\\\\]") or "."
end

local sep = package.config:sub(1, 1)
local testDir = getScriptDir()
local modPath = table.concat({testDir, "..", "enhanced_critical", "main.lua"}, sep)
dofile(modPath)
local mod = _G.__dubaua_critical_exports
if not mod then error("enhanced_critical exports not found") end
if not mod.config then mod.config = mod.defaultConfig or {playerCanCrit = true, enemyCanCrit = true} end

local function makeMobile(params)
  local skills = {}
  for i = 1, 30 do skills[i] = {base = 0} end

  local attributes = {}
  for i = 1, 10 do attributes[i] = {current = 0} end

  local mobile = {
    skills = skills,
    attributes = attributes,
    readiedWeapon = params and params.readiedWeapon or nil,
    level = params and params.level or nil,
    object = params and params.object or nil,
    actorType = params and params.actorType or _G.tes3.actorType.player,
  }

  if params and params.skillId ~= nil and params.skillBase ~= nil then
    skills[params.skillId + 1].base = params.skillBase
  end

  if params and params.luck ~= nil then
    attributes[_G.tes3.attribute.luck + 1].current = params.luck
  end

  return mobile
end

local function makeWeapon(params)
  return {
    skillId = params.skillId,
    type = params.type,
    speed = params.speed,
    isProjectile = params.isProjectile,
    slashMax = params.slashMax,
    chopMax = params.chopMax,
    thrustMax = params.thrustMax,
  }
end

TestEnhancedCriticalDamage = {}

-- Run onDamage with an optional forced RNG value.
-- If forcedRandom is set, math.random() returns that value for this call.
local function runOnDamage(e, forcedRandom)
  local origRandom = math.random
  if forcedRandom ~= nil then math.random = function() return forcedRandom end end

  mod.onDamage(e)

  math.random = origRandom
end

local function runOnDamageFatigue(e, forcedRandom)
  local origRandom = math.random
  if forcedRandom ~= nil then math.random = function() return forcedRandom end end

  mod.onDamageFatigue(e)

  math.random = origRandom
end

local function setConfig(playerCanCrit, enemyCanCrit)
  if mod.config then
    mod.config.playerCanCrit = playerCanCrit
    mod.config.enemyCanCrit = enemyCanCrit
  end
  if mod.defaultConfig then
    mod.defaultConfig.playerCanCrit = playerCanCrit
    mod.defaultConfig.enemyCanCrit = enemyCanCrit
  end
end

function TestEnhancedCriticalDamage:testOnDamage_Melee_NoVanilla_OurCritWins()
  -- Melee: no vanilla crit flagged; our crit exceeds base damage and wins.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 2.0,
    isProjectile = false,
    slashMax = 30,
    chopMax = 30,
    thrustMax = 30,
  }

  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }

  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}

  runOnDamage(e, 0)

  luaunit.assertEquals(e.damage, 80)
end

function TestEnhancedCriticalDamage:testOnDamage_Melee_VanillaCrit_OurLowerAfterCorrection()
  -- Melee: vanilla crit flagged; our corrected crit is lower, keep vanilla damage.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.longBladeTwoClose,
    speed = 1.0,
    isProjectile = false,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }

  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }

  local e = {source = "attack", attacker = mobile, reference = {}, damage = 20, projectile = nil}

  runOnDamage(e, 0)

  luaunit.assertEquals(e.damage, 20)
end

function TestEnhancedCriticalDamage:testOnDamage_RangedProjectile_VanillaCrit_OurHigherAfterCorrection()
  -- Ranged projectile: vanilla crit flagged; our corrected crit is higher, override.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.marksmanBow,
    speed = 1.0,
    isProjectile = true,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }

  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }

  local e = {
    source = "attack",
    attacker = mobile,
    reference = {},
    damage = 16,
    projectile = {firingWeapon = weapon},
  }

  runOnDamage(e, 0)

  -- Our crit after vanilla correction: 16 * 3.0 / 2.5 = 19.2.
  luaunit.assertEquals(e.damage, 19.2)
end

function TestEnhancedCriticalDamage:testOnDamage_RangedProjectile_VanillaCrit_OurLowerAfterCorrection()
  -- Ranged projectile: vanilla crit flagged; our corrected crit is lower, keep vanilla damage.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.marksmanCrossbow,
    speed = 1.0,
    isProjectile = true,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }

  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }

  local e = {
    source = "attack",
    attacker = mobile,
    reference = {},
    damage = 16,
    projectile = {firingWeapon = weapon},
  }

  runOnDamage(e, 0)

  -- Our crit after vanilla correction: 16 * 2.0 / 2.5 = 12.8 < 16.
  luaunit.assertEquals(e.damage, 16)
end

function TestEnhancedCriticalDamage:testOnDamage_NoCrit()
  -- No crit roll: damage should remain unchanged.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 2.0,
    isProjectile = false,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }

  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }

  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}

  runOnDamage(e, 1)

  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_NotAttack()
  -- Non-attack source should exit early.
  local e = {source = "magic", attacker = {}, damage = 10}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_NoAttacker()
  -- Missing attacker should exit early.
  local e = {source = "attack", attacker = nil, damage = 10}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_UnknownActorType()
  -- Unknown actor type should exit early.
  local e = {source = "attack", attacker = {actorType = 999}, damage = 10}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_NoWeapon()
  -- No weapon object (no projectile and no readied weapon) should exit early.
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_SkillTooLow()
  -- Skill under 25 should result in no crit effect.
  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 2.0,
    isProjectile = false,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 10,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_PlayerCritDisabled()
  -- Player crits disabled should exit early.
  setConfig(false, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 2.0,
    isProjectile = false,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_EnemyCritDisabled_Npc()
  -- NPC crits disabled should exit early.
  setConfig(true, false)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 2.0,
    isProjectile = false,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.npc,
    readiedWeapon = {object = weapon},
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_EarlyExit_EnemyCritDisabled_Creature()
  -- Creature crits disabled should exit early.
  setConfig(true, false)

  local mobile = makeMobile {
    luck = mod.LuckMaxForCrit,
    level = 10,
    actorType = _G.tes3.actorType.creature,
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 10)
end

function TestEnhancedCriticalDamage:testOnDamage_NpcCritApplied()
  -- NPC crits enabled should apply our crit.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 1.0,
    isProjectile = false,
    slashMax = 100,
    chopMax = 100,
    thrustMax = 100,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.npc,
    readiedWeapon = {object = weapon},
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 40)
end

function TestEnhancedCriticalDamage:testOnDamage_CreatureCritApplied()
  -- Creature uses creature crit curve and applies crit on success.
  setConfig(true, true)

  local mobile = makeMobile {
    luck = mod.LuckMaxForCrit,
    level = 1,
    actorType = _G.tes3.actorType.creature,
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 10, projectile = nil}
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 15)
end

function TestEnhancedCriticalDamage:testOnDamage_ThrownCountsAsRanged()
  -- Thrown weapons count as ranged for vanilla crit detection.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.marksmanThrown,
    speed = 1.0,
    isProjectile = false,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }
  local e = {source = "attack", attacker = mobile, reference = {}, damage = 16, projectile = nil}
  runOnDamage(e, 0)
  -- Our crit after vanilla correction: 16 * 3.0 / 2.5 = 19.2.
  luaunit.assertEquals(e.damage, 19.2)
end

function TestEnhancedCriticalDamage:testOnDamage_ProjectileUsesReadiedSpeed()
  -- Projectile crit uses readied weapon speed multiplier.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.marksmanBow,
    speed = 1.0,
    isProjectile = true,
    slashMax = 100,
    chopMax = 100,
    thrustMax = 100,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = {speed = 2.0}},
  }
  local e = {
    source = "attack",
    attacker = mobile,
    reference = {},
    damage = 10,
    projectile = {firingWeapon = weapon},
  }
  runOnDamage(e, 0)
  luaunit.assertEquals(e.damage, 60)
end

function TestEnhancedCriticalDamage:testOnDamage_VanillaThresholdEdgeNotVanilla()
  -- Damage equal to vanilla threshold should not count as vanilla crit.
  setConfig(true, true)

  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.marksmanBow,
    speed = 1.0,
    isProjectile = true,
    slashMax = 10,
    chopMax = 10,
    thrustMax = 10,
  }
  local mobile = makeMobile {
    skillId = 0,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = {object = weapon},
  }
  local e = {
    source = "attack",
    attacker = mobile,
    reference = {},
    damage = 15,
    projectile = {firingWeapon = weapon},
  }
  runOnDamage(e, 0)
  -- Not a vanilla crit; full crit applies: 15 * 3.0 = 45.
  luaunit.assertEquals(e.damage, 45)
end

function TestEnhancedCriticalDamage:testOnDamage_HandToHand_UsesDamageFatigue()
  setConfig(true, true)

  local handToHandId = _G.tes3.skill.handToHand
  local mobile = makeMobile {
    skillId = handToHandId,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = nil,
  }
  local e = {
    source = "attack",
    attacker = mobile,
    reference = {},
    damageFatigue = 10,
    projectile = nil,
  }

  runOnDamageFatigue(e, 0)

  luaunit.assertEquals(e.damageFatigue, 40)
  luaunit.assertNil(e.damage)
end

function TestEnhancedCriticalDamage:testOnDamage_HandToHand_NoCritRoll_DamageUnchanged()
  setConfig(true, true)

  local handToHandId = _G.tes3.skill.handToHand
  local mobile = makeMobile {
    skillId = handToHandId,
    skillBase = 80,
    luck = mod.LuckMaxForCrit,
    actorType = _G.tes3.actorType.player,
    readiedWeapon = nil,
  }
  local e = {
    source = "attack",
    attacker = mobile,
    reference = {},
    damageFatigue = 10,
    projectile = nil,
  }

  runOnDamageFatigue(e, 1)

  luaunit.assertEquals(e.damageFatigue, 10)
  luaunit.assertNil(e.damage)
end

return TestEnhancedCriticalDamage
