local MENU_INVENTORY_ID = tes3ui.registerID("MenuInventory")
local BUTTON_ID = tes3ui.registerID("unequip_all:inventory_button")
local CONFIG_PATH = "dubaua_unequip_all"
local i18n = mwse.loadTranslations("dubaua.unequip_all")
local config = mwse.loadConfig(CONFIG_PATH, {enabled = true})

local function unequipAllEquipped()
  local mobile = tes3.mobilePlayer
  if not mobile or not mobile.object then return end

  local equipment = mobile.object.equipment
  if not equipment or #equipment == 0 then return end

  -- Copy stacks first to avoid mutating the list during iteration.
  local stacks = {}
  for i = 1, #equipment do
    local stack = equipment[i]
    if stack and stack.object then stacks[#stacks + 1] = stack end
  end

  for i = 1, #stacks do
    local stack = stacks[i]
    mobile:unequip({item = stack.object, itemData = stack.itemData})
  end
end

local function addInventoryButton(menu)
  if not menu then return end
  if not config.enabled then
    local existing = menu:findChild(BUTTON_ID)
    if existing then existing:destroy() end
    return
  end
  if menu:findChild(BUTTON_ID) then return end

  local parent
  local candidateIds = {
    tes3ui.registerID("MenuInventory_Panel"), tes3ui.registerID("MenuInventory_Container"),
    tes3ui.registerID("MenuInventory_RightPanel"),
  }

  for _, id in ipairs(candidateIds) do
    local element = menu:findChild(id)
    if element then
      parent = element
      break
    end
  end

  parent = parent or menu

  local button = parent:createButton({id = BUTTON_ID, text = i18n("ui.button.text")})
  button:register("mouseClick", unequipAllEquipped)

  menu:updateLayout()
end

event.register("uiActivated", function(e)
  if e.newlyCreated then
    addInventoryButton(e.element)
  else
    local menu = tes3ui.findMenu(MENU_INVENTORY_ID)
    addInventoryButton(menu)
  end
end, {filter = "MenuInventory"})

local function registerModConfig()
  local EasyMCM = require("easyMCM.EasyMCM")
  local template = EasyMCM.createTemplate(i18n("mod.name"))
  template:saveOnClose(CONFIG_PATH, config)

  local settingsPage = template:createSidebarPage({label = i18n("mcm.settings.label")})
  settingsPage.sidebar:createInfo({text = i18n("mcm.info")})

  settingsPage:createYesNoButton({
    label = i18n("mcm.enabled.label"),
    description = i18n("mcm.enabled.desc"),
    variable = mwse.mcm.createTableVariable({id = "enabled", table = config}),
  })

  EasyMCM.register(template)
end

local function init() mwse.log("[Dubaua Unequip All] Initialized") end

event.register("modConfigReady", registerModConfig)
event.register("initialized", init)
