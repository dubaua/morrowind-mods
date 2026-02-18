_G.__TEST = true

_G.mwse = {
  loadTranslations = function() return function(key) return key end end,
  loadConfig = function() return nil end,
}

_G.event = {register = function() end}

do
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

  _G.tes3 = {weaponType = weaponType, attribute = {luck = 0}}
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
_G.__TEST = true
dofile(modPath)
local mod = _G.__dubaua_critical_exports

TestEnhancedCritical = {}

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
  }
end

function TestEnhancedCritical:testGetSkillTier()
  luaunit.assertEquals(mod.getSkillTier(0), mod.SkillTiers.novice)
  luaunit.assertEquals(mod.getSkillTier(24), mod.SkillTiers.novice)
  luaunit.assertEquals(mod.getSkillTier(25), mod.SkillTiers.apprentice)
  luaunit.assertEquals(mod.getSkillTier(49), mod.SkillTiers.apprentice)
  luaunit.assertEquals(mod.getSkillTier(50), mod.SkillTiers.journeyman)
  luaunit.assertEquals(mod.getSkillTier(74), mod.SkillTiers.journeyman)
  luaunit.assertEquals(mod.getSkillTier(75), mod.SkillTiers.expert)
  luaunit.assertEquals(mod.getSkillTier(100), mod.SkillTiers.expert)
end

function TestEnhancedCritical:testMathRound()
  luaunit.assertEquals(mod.mathRound(0), 0)
  luaunit.assertEquals(mod.mathRound(0.04), 0)
  luaunit.assertEquals(mod.mathRound(0.05), 0.1)
  luaunit.assertEquals(mod.mathRound(1.04), 1.0)
  luaunit.assertEquals(mod.mathRound(1.05), 1.1)
  luaunit.assertEquals(mod.mathRound(1.15), 1.2)
end

function TestEnhancedCritical:testGetCritChanceFromLuck()
  luaunit.assertEquals(mod.getCritChanceFromLuck(nil, 0.1, 0.2), 0)

  local min = 0.1
  local max = 0.2
  local minLuck = mod.LuckMinForCrit
  local maxLuck = mod.LuckMaxForCrit

  luaunit.assertEquals(mod.getCritChanceFromLuck(minLuck, min, max), min)
  luaunit.assertEquals(mod.getCritChanceFromLuck(maxLuck, min, max), max)
  luaunit.assertEquals(mod.getCritChanceFromLuck(minLuck - 999, min, max), min)
  luaunit.assertEquals(mod.getCritChanceFromLuck(maxLuck + 999, min, max), max)

  local midLuck = (minLuck + maxLuck) / 2
  local expected = min + (max - min) * ((midLuck - minLuck) / (maxLuck - minLuck))
  luaunit.assertAlmostEquals(mod.getCritChanceFromLuck(midLuck, min, max), expected, 1e-6)
end

function TestEnhancedCritical:testGetCritStatsForWeapon()
  local weapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.shortBladeOneHand,
    speed = 1.5,
    isProjectile = false,
  }

  local mobileLowSkill = makeMobile {skillId = 0, skillBase = 10, luck = mod.LuckMaxForCrit}
  local chance0, mult0 = mod.getCritStatsForWeapon(weapon, mobileLowSkill)
  luaunit.assertEquals(chance0, 0)
  luaunit.assertEquals(mult0, 1.0)

  local mobile = makeMobile {skillId = 0, skillBase = 60, luck = mod.LuckMaxForCrit}
  local chance, mult = mod.getCritStatsForWeapon(weapon, mobile)

  luaunit.assertEquals(chance, mod.CritChanceByTier[mod.SkillTiers.journeyman].max)
  luaunit.assertEquals(mult, 3.0 * 1.5)

  local weaponNoType = makeWeapon {skillId = 0, type = 99999, speed = 1.0, isProjectile = false}
  local chance2, mult2 = mod.getCritStatsForWeapon(weaponNoType, mobile)
  luaunit.assertEquals(chance2, mod.CritChanceByTier[mod.SkillTiers.journeyman].max)
  luaunit.assertEquals(mult2, 1.0)

  local thrownWeapon = makeWeapon {
    skillId = 0,
    type = _G.tes3.weaponType.marksmanThrown,
    speed = 1.0,
    isProjectile = true,
  }
  local mobileWithReadied = makeMobile {
    skillId = 0,
    skillBase = 75,
    luck = mod.LuckMaxForCrit,
    readiedWeapon = {object = {speed = 2.0}},
  }
  local chance3, mult3 = mod.getCritStatsForWeapon(thrownWeapon, mobileWithReadied)
  luaunit.assertEquals(chance3, mod.CritChanceByTier[mod.SkillTiers.expert].max)
  luaunit.assertEquals(mult3, 3.0 * 2.0)
end

function TestEnhancedCritical:testGetCritStatsForCreature()
  local mobileNil = nil
  local chance0, mult0 = mod.getCritStatsForCreature(mobileNil)
  luaunit.assertEquals(chance0, 0)
  luaunit.assertEquals(mult0, 1.0)

  local mobLow = makeMobile {luck = mod.LuckMaxForCrit, level = 1}
  local chanceLow, multLow = mod.getCritStatsForCreature(mobLow)
  luaunit.assertEquals(chanceLow, 0.10)
  luaunit.assertEquals(multLow, 1.5)

  local mobHigh = makeMobile {luck = mod.LuckMaxForCrit, level = 20}
  local chanceHigh, multHigh = mod.getCritStatsForCreature(mobHigh)
  luaunit.assertEquals(chanceHigh, 0.30)
  luaunit.assertEquals(multHigh, 3.5)

  local mobOver = makeMobile {luck = mod.LuckMaxForCrit, level = 100}
  local chanceOver, multOver = mod.getCritStatsForCreature(mobOver)
  luaunit.assertEquals(chanceOver, 0.30)
  luaunit.assertEquals(multOver, 4.0)
end

return TestEnhancedCritical
