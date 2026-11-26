
## compat/client.lua
```lua
-- some abstraction to allow multi-client code
local _, _, _, client = GetBuildInfo()
client = client or 11200

local _G = client == 11200 and getfenv(0) or _G
local gfind = string.gmatch or string.gfind

pfExtendCompat = {}
pfExtendCompat.mod = mod or math.mod
pfExtendCompat.gfind = string.gmatch or string.gfind
pfExtendCompat.itemsuffix = client > 11200 and ":0:0:0:0:0:0:0" or ":0:0:0"
pfExtendCompat.rotateMinimap = client > 11200 and GetCVar("rotateMinimap") ~= "0" and true or nil
pfExtendCompat.client = client

-- addon-compat: use and cache the original function if CTMod overwrites global API calls
local GetQuestLogTitle = CT_QuestLevels_oldGetQuestLogTitle or GetQuestLogTitle

-- tbc+wotlk: change behaviour of later expansions to the vanilla one
pfExtendCompat.GetQuestLogTitle = function(id)
  local title, level, tag, group, header, collapsed, complete, daily, _
  if client <= 11200 then    -- vanilla
    title, level, tag, header, collapsed, complete = GetQuestLogTitle(id)
  elseif client > 11200 then -- tbc & wotlk
    title, level, tag, group, header, collapsed, complete, daily = GetQuestLogTitle(id)
  end

  return title, level, tag, header, collapsed, complete
end

-- wotlk: changed from GetDifficultyColor to GetQuestDifficultyColor in 3.2
pfExtendCompat.GetDifficultyColor = GetQuestDifficultyColor or GetDifficultyColor

-- wotlk: changed from QuestWatchFrame to WatchFrame in 3.3
pfExtendCompat.QuestWatchFrame = QuestWatchFrame or WatchFrame

-- wotlk: changed questlog related frame names in 3.3
pfExtendCompat.QuestLogQuestTitle = QuestLogQuestTitle or QuestInfoTitleHeader
pfExtendCompat.QuestLogObjectivesText = QuestLogObjectivesText or QuestInfoObjectivesText
pfExtendCompat.QuestLogQuestDescription = QuestLogQuestDescription or QuestInfoDescriptionText
pfExtendCompat.QuestLogDescriptionTitle = QuestLogDescriptionTitle or QuestInfoDescriptionHeader

-- wotlk: disable builtin quest progress tooltips
if client >= 30300 then
  SetCVar("showQuestTrackingTooltips", 0)
end

-- vanilla+tbc+wotlk: base function to insert quest links to the chat
pfExtendCompat.InsertQuestLink = function(questid, name)
  local questid = questid or 0
  local fallback = name or UNKNOWN
  local level = pfDB["quests"]["data"][questid] and pfDB["quests"]["data"][questid]["lvl"] or 0
  local name = pfDB["quests"]["loc"][questid] and pfDB["quests"]["loc"][questid]["T"] or fallback
  local hex = pfUI.api.rgbhex(pfExtendCompat.GetDifficultyColor(level))

  ChatFrameEditBox:Show()
  if pfQuest_config["questlinks"] == "1" then
    ChatFrameEditBox:Insert(hex .. "|Hquest:" .. questid .. ":" .. level .. "|h[" .. name .. "]|h|r")
  else
    ChatFrameEditBox:Insert("[" .. name .. "]")
  end
end

-- vanilla+tbc: do the best to detect the minimap arrow
local minimaparrow = ({ Minimap:GetChildren() })[9]
for k, v in pairs({ Minimap:GetChildren() }) do
  if v:IsObjectType("Model") and not v:GetName() then
    if string.find(strlower(v:GetModel()), "interface\\minimap\\minimaparrow") then
      minimaparrow = v
      break
    end
  end
end

-- vanilla+tbc: return the player facing based on the minimap arrow
pfExtendCompat.GetPlayerFacing = GetPlayerFacing or function()
  if pfExtendCompat.rotateMinimap then
    return (MiniMapCompassRing:GetFacing() * -1)
  else
    return minimaparrow:GetFacing()
  end
end

-- vanilla: overwrite the out-of-memory popup on vanilla clients, to provide some help
-- on how to increase the limits, and also displaying a link to an example.
if client <= 11200 then
  local memlimit = "插件占用的内存已经超过 %dMB 。\n\n" ..
      "在角色选择界面，点击左下角的'|cffffee55【插件】|r'按钮，将 '|cffffee55插件内存|r' 设置为 '|cffffee550|r' :"

  local striptex = function(frame)
    for _, v in ipairs({ frame:GetRegions() }) do
      if v.GetTexture and string.find(v:GetTexture(), "ChatInputBorder") then v:Hide() end
    end
  end

  _G.StaticPopupDialogs["MEMORY_EXHAUSTED"] = {
    text = TEXT(memlimit),
    button1 = TEXT(QUIT_NOW),
    button2 = TEXT(CANCEL),
    hasEditBox = 1,
    showAlert = 1,
    OnShow = function()
      pfUI.api.CreateBackdrop(getglobal(this:GetName() .. "EditBox"), 3, true)
      getglobal(this:GetName() .. "EditBox"):SetText("https://shagu.org/script-memory.jpg")
      getglobal(this:GetName() .. "EditBox"):SetTextInsets(5, 5, 5, 5)
      getglobal(this:GetName() .. "EditBox"):SetJustifyH("CENTER")
      getglobal(this:GetName() .. "EditBox"):SetWidth(220)
      getglobal(this:GetName() .. "EditBox"):SetFocus()
      getglobal(this:GetName() .. "Button2"):Disable()
      striptex(getglobal(this:GetName() .. "EditBox"))
    end,
    OnAccept = function()
      ForceQuit()
    end,
    timeout = 0,
    whileDead = 1,
  }
end

-- vanilla: add colors to quest links
if client <= 11200 then
  local ParseQuestLevels = function(frame, text, a1, a2, a3, a4, a5)
    if text then
      for oldhex, questid, level in gfind(text, "(|c%x+)|Hquest:(.-):(.-)|h") do
        local questid = tonumber(questid)
        local level = tonumber(level)

        if not level or level == 0 then
          level = pfDB["quests"]["data"][questid] and pfDB["quests"]["data"][questid]["lvl"] or 0
        end

        if level and level > 0 then
          local newhex = pfUI.api.rgbhex(pfExtendCompat.GetDifficultyColor(level))
          text = string.gsub(text, oldhex .. "|Hquest:" .. questid, newhex .. "|Hquest:" .. questid)
        end
      end
    end

    frame.pfQuestHookAddMessage(frame, text, a1, a2, a3, a4, a5)
  end

  for i = 1, NUM_CHAT_WINDOWS do
    _G["ChatFrame" .. i].pfQuestHookAddMessage = _G["ChatFrame" .. i].pfQuestHookAddMessage or
    _G["ChatFrame" .. i].AddMessage
    _G["ChatFrame" .. i].AddMessage = ParseQuestLevels
  end
end












--C_Timer库
if not C_Timer then
  -- 生成计时器函数
  local function GenerateTimer()
    local Timer = CreateFrame("Frame")
    local TimerObject = {}

    Timer.Infinite = 0 -- -1 无限循环，0 停止，1..n 循环 n 次
    Timer.ElapsedTime = 0

    function Timer:Start(duration, callback)
      if type(duration) ~= "number" then
        duration = 0
      end

      self:SetScript("OnUpdate", function()
        self.ElapsedTime = self.ElapsedTime + arg1

        if self.ElapsedTime >= duration and type(callback) == "function" then
          callback()
          self.ElapsedTime = 0

          if self.Infinite == 0 then
            self:SetScript("OnUpdate", nil)
          elseif self.Infinite > 0 then
            self.Infinite = self.Infinite - 1
          end
        end
      end)
    end

    function TimerObject:IsCancelled()
      return not Timer:GetScript("OnUpdate")
    end

    function TimerObject:Cancel()
      if Timer:GetScript("OnUpdate") then
        Timer:SetScript("OnUpdate", nil)
        Timer.Infinite = 0
        Timer.ElapsedTime = 0
      end
    end

    return Timer, TimerObject
  end

  C_Timer = {
    After = function(duration, callback)
      GenerateTimer():Start(duration, callback)
    end,
    NewTimer = function(duration, callback)
      local timer, timerObj = GenerateTimer()
      timer:Start(duration, callback)
      return timerObj
    end,
    NewTicker = function(duration, callback, ...)
      local timer, timerObj = GenerateTimer()
      local iterations = unpack(arg)

      if type(iterations) ~= "number" or iterations < 0 then
        iterations = 0         -- 无限循环
      end

      timer.Infinite = iterations - 1
      timer:Start(duration, callback)
      return timerObj
    end
  }
end
```

## compat/global.lua
```lua
pfExtend_Locales = {}
PfExtend_Database = {}
PfExtend_Config = {}
PfExtend_Config_Template = {}
PfExtend_Config_Index = {}
PfExtend_Global = {}
pfExtend_Path = "Interface\\AddOns\\pfExtend"


function table.shallowCopy(original)
    local copy = {}
    for key, value in pairs(original) do
        if type(value) == "table" then
            copy[key] = value["select"]
        else
            copy[key] = value
        end
    end
    return copy
end

PfExtend_Global.ReadSetting = function(module, config)
    if PfExtend_Config[module] == nil then
        PfExtend_Config[module] = table.shallowCopy(PfExtend_Config_Template[module])
        return PfExtend_Config_Template[module][config]
    end
    if PfExtend_Config[module][config] == nil then
        if type(PfExtend_Config_Template[module][config]) == "table" then
            PfExtend_Config[module][config] = PfExtend_Config_Template[module][config]["select"]
        else
            PfExtend_Config[module][config] = PfExtend_Config_Template[module][config]
        end
    end
    return PfExtend_Config[module][config]
end

PfExtend_Global.sortKeyValueTable = function(t, sortBy, descending)
    sortBy = sortBy or "key"
    descending = descending or false

    -- 转换为键值对数组
    local arr = {}
    for k, v in pairs(t) do
        table.insert(arr, { key = k, value = v })
    end

    -- 排序比较函数
    local cmp
    if sortBy == "key" then
        cmp = function(a, b)
            if descending then
                return a.key > b.key
            else
                return a.key < b.key
            end
        end
    else -- sortBy == "value"
        cmp = function(a, b)
            if descending then
                return a.value > b.value
            else
                return a.value < b.value
            end
        end
    end

    table.sort(arr, cmp)
    return arr
end

--去重
table.unique = function(t)
    local seen = {}
    local result = {}

    for _, v in ipairs(t) do
        if not seen[v] then
            seen[v] = true
            table.insert(result, v)
        end
    end

    return result
end
--合并
table.add = function(t1, t2)
    for _, v in ipairs(t2) do
        table.insert(t1, v)
    end
    return t1
end

table.countNum = function(t)
    local ret = 0

    for k, v in pairs(t) do
        ret = ret + 1
    end

    return ret
end

table.contain = function(table, value)
    if table == nil then return false end
    for _, v in pairs(table) do
        if v == value then
            return true
        end
    end
    return false
end
table.IsEmpty = function(tabl)
  for k,v in pairs(tabl) do
    return false
  end
  return true
end
```

## compat/pfUI.lua
```lua
-- Initialize pfUI core table for non-pfUI environments
if not pfUI then
  pfUI = {
    ["api"] = {},
    ["cache"] = {},
    ["backdrop"] = {
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true,
      tileSize = 16,
      edgeSize = 16,
      insets = { left = 3, right = 3, top = 3, bottom = 3 }
    },
    ["backdrop_small"] = {
      bgFile = "Interface\\BUTTONS\\WHITE8X8",
      tile = false,
      tileSize = 0,
      edgeFile = "Interface\\BUTTONS\\WHITE8X8",
      edgeSize = 1,
      insets = { left = 0, right = 0, top = 0, bottom = 0 },
    },
    ["font_default"] = STANDARD_TEXT_FONT,

  }

  pfUI_config = {
    ["appearance"] = {
      ["border"] = {
        ["default"] = "3",
      }
    },
    ["global"] = {
      ["font_size"] = 12
    },
    -- fix for old questie releases
    ["disabled"] = {
      ["minimap"] = "1"
    }
  }

  pfUI.api.emulated = true
end

if not pfUI.media then
  pfUI.media = { ["img:down"] = pfExtend_Path.."\\compat\\down" }
end

pfUI.api.SetButtonFont = pfUI.api.SetButtonFont or function(button, font, size, flags)
  if button.SetFont then
    -- vanilla + tbc
    button:SetFont(font, size, flags)
  else
    -- wotlk
    local buttonText = button:GetFontString()
    if buttonText then
      buttonText:SetFont(font, size, flags)
    else
      -- create new font string if not existing
      buttonText = button:CreateFontString(nil, "OVERLAY")
      buttonText:SetFont(font, size, flags)
      buttonText:SetPoint("CENTER", button, "CENTER")
      button:SetFontString(buttonText)
    end
  end
end

pfUI.api.SetButtonFontColor = pfUI.api.SetButtonFontColor or function(button, r, g, b, a)
  if button.SetTextColor then
    -- vanilla + tbc
    button:SetTextColor(r, g, b, a)
  else
    -- wotlk
    local buttonText = button:GetFontString()
    if buttonText then buttonText:SetTextColor(r, g, b, a) end
  end
end


pfUI.api.strsplit = pfUI.api.strsplit or function(delimiter, subject)
  if not subject then return nil end
  local delimiter, fields = delimiter or ":", {}
  local pattern = string.format("([^%s]+)", delimiter)
  string.gsub(subject, pattern, function(c) fields[table.getn(fields) + 1] = c end)
  return unpack(fields)
end

local sanitize_cache = {}
pfUI.api.SanitizePattern = pfUI.api.SanitizePattern or function(pattern, dbg)
  if not sanitize_cache[pattern] then
    local ret = pattern
    -- escape magic characters
    ret = gsub(ret, "([%+%-%*%(%)%?%[%]%^])", "%%%1")
    -- remove capture indexes
    ret = gsub(ret, "%d%$", "")
    -- catch all characters
    ret = gsub(ret, "(%%%a)", "%(%1+%)")
    -- convert all %s to .+
    ret = gsub(ret, "%%s%+", ".+")
    -- set priority to numbers over strings
    ret = gsub(ret, "%(.%+%)%(%%d%+%)", "%(.-%)%(%%d%+%)")
    -- cache it
    sanitize_cache[pattern] = ret
  end

  return sanitize_cache[pattern]
end

pfUI.api.SetAllPointsOffset = pfUI.api.SetAllPointsOffset or function(frame, parent, offset)
  frame:SetPoint("TOPLEFT", parent, "TOPLEFT", offset, -offset)
  frame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -offset, offset)
end

local er, eg, eb, ea = .4, .4, .4, 1
local br, bg, bb, ba = 0, 0, 0, 1
pfUI.api.CreateBackdrop = pfUI.api.CreateBackdrop or function(f, inset, legacy, transp)
  -- exit if now frame was given
  if not f then return end

  -- use default inset if nothing is given
  local border = inset
  if not border then
    border = tonumber(pfUI_config.appearance.border.default)
  end

  if transp then ba = transp end

  -- use legacy backdrop handling
  if legacy then
    f:SetBackdrop(pfUI.backdrop)
    f:SetBackdropColor(br, bg, bb, ba)
    f:SetBackdropBorderColor(er, eg, eb, ea)
    return
  end

  -- increase clickable area if available
  if f.SetHitRectInsets then
    f:SetHitRectInsets(-border, -border, -border, -border)
  end

  -- use new backdrop behaviour
  if not f.backdrop then
    f:SetBackdrop(nil)

    local border = tonumber(border) - 1
    local backdrop = pfUI.backdrop
    if border < 1 then backdrop = pfUI.backdrop_small end
    local b = CreateFrame("Frame", nil, f)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", -border, border)
    b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", border, -border)

    local level = f:GetFrameLevel()
    if level < 1 then
      --f:SetFrameLevel(level + 1)
      b:SetFrameLevel(level)
    else
      b:SetFrameLevel(level - 1)
    end

    f.backdrop = b
    b:SetBackdrop(backdrop)
  end

  local b = f.backdrop
  b:SetBackdropColor(br, bg, bb, ba)
  b:SetBackdropBorderColor(er, eg, eb, ea)
end

pfUI.api.SkinArrowButton = pfUI.api.SkinArrowButton or function(button, dir, size)
  if not button then return end

  pfUI.api.SkinButton(button)

  button:SetHitRectInsets(-3, -3, -3, -3)

  button:SetNormalTexture(nil)
  button:SetPushedTexture(nil)
  button:SetHighlightTexture(nil)
  button:SetDisabledTexture(nil)

  if size then
    button:SetWidth(size)
    button:SetHeight(size)
  end

  if not button.icon then
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAlpha(.8)
    pfUI.api.SetAllPointsOffset(button.icon, button, 3)
  end

  button.icon:SetTexture(pfUI.media["img:" .. dir])

  if not button.pficonfade then
    local button, state = button, nil
    button.pficonfade = CreateFrame("Frame", nil, button)
    button.pficonfade:SetScript("OnUpdate", function()
      if state == button:IsEnabled() then return end
      state = button:IsEnabled()

      if state > 0 then
        button.icon:SetVertexColor(.8, .8, .8, 1)
      else
        button.icon:SetVertexColor(.2, .2, .2, 1)
      end
    end)
  end
end

pfUI.api.SkinButton = pfUI.api.SkinButton or function(button, cr, cg, cb)
  local b = getglobal(button)
  if not b then b = button end
  if not b then return end
  if not cr or not cg or not cb then
    _, class = UnitClass("player")
    local color = RAID_CLASS_COLORS[class]
    cr, cg, cb = color.r, color.g, color.b
  end
  pfUI.api.CreateBackdrop(b, nil, true)
  b:SetNormalTexture(nil)
  b:SetHighlightTexture(nil)
  b:SetPushedTexture(nil)
  b:SetDisabledTexture(nil)
  local funce = b:GetScript("OnEnter")
  local funcl = b:GetScript("OnLeave")
  b:SetScript("OnEnter", function()
    if funce then funce() end
    pfUI.api.CreateBackdrop(b, nil, true)
    b:SetBackdropBorderColor(cr, cg, cb, 1)
  end)
  b:SetScript("OnLeave", function()
    if funcl then funcl() end
    pfUI.api.CreateBackdrop(b, nil, true)
  end)
  pfUI.api.SetButtonFont(b, pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
end

pfUI.api.CreateScrollFrame = pfUI.api.CreateScrollFrame or function(name, parent)
  local f = CreateFrame("ScrollFrame", name, parent)

  -- create slider
  f.slider = CreateFrame("Slider", nil, f)
  f.slider:SetOrientation('VERTICAL')
  f.slider:SetPoint("TOPLEFT", f, "TOPRIGHT", -7, 0)
  f.slider:SetPoint("BOTTOMRIGHT", 0, 0)
  f.slider:SetThumbTexture("Interface\\BUTTONS\\WHITE8X8")
  f.slider.thumb = f.slider:GetThumbTexture()
  f.slider.thumb:SetHeight(50)
  f.slider.thumb:SetTexture(.3, 1, .8, .5)

  local selfevent = false
  f.slider:SetScript("OnValueChanged", function()
    if selfevent then return end
    selfevent = true
    f:SetVerticalScroll(this:GetValue())
    f.UpdateScrollState()
    selfevent = false
  end)

  f.UpdateScrollState = function()
    f.slider:SetMinMaxValues(0, f:GetVerticalScrollRange())
    f.slider:SetValue(f:GetVerticalScroll())

    local m = f:GetHeight() + f:GetVerticalScrollRange()
    local v = f:GetHeight()
    local ratio = v / m

    if ratio < 1 then
      local size = math.floor(v * ratio)
      f.slider.thumb:SetHeight(size)
      f.slider:Show()
    else
      f.slider:Hide()
    end
  end

  f.Scroll = function(self, step)
    local step = step or 0

    local current = f:GetVerticalScroll()
    local max = f:GetVerticalScrollRange()
    local new = current - step

    if new >= max then
      f:SetVerticalScroll(max)
    elseif new <= 0 then
      f:SetVerticalScroll(0)
    else
      f:SetVerticalScroll(new)
    end

    f:UpdateScrollState()
  end

  f:EnableMouseWheel(1)
  f:SetScript("OnMouseWheel", function()
    this:Scroll(arg1 * 10)
  end)

  return f
end

pfUI.api.CreateScrollChild = pfUI.api.CreateScrollChild or function(name, parent)
  local f = CreateFrame("Frame", name, parent)

  -- dummy values required
  f:SetWidth(1)
  f:SetHeight(1)
  f:SetAllPoints(parent)

  parent:SetScrollChild(f)

  f:SetScript("OnUpdate", function()
    this:GetParent():UpdateScrollState()
  end)

  return f
end

-- [ round ]
-- Rounds a float number into specified places after comma.
-- 'input'      [float]         the number that should be rounded.
-- 'places'     [int]           amount of places after the comma.
-- returns:     [float]         rounded number.
pfUI.api.round = pfUI.api.round or function(input, places)
  if not places then places = 0 end
  if type(input) == "number" and type(places) == "number" then
    local pow = 1
    for i = 1, places do pow = pow * 10 end
    return floor(input * pow + 0.5) / pow
  end
end

-- [ rgbhex ]
-- Returns color format from color info
-- 'r'          [table or number]  color table or r color component
-- 'g'          [number] optional g color component
-- 'b'          [number] optional b color component
-- 'a'          [number] optional alpha component
-- returns color string in the form of '|caaxxyyzz'
local hexcolor_cache = {}
pfUI.api.rgbhex = pfUI.api.rgbhex or function(r, g, b, a)
  local key
  if type(r) == "table" then
    local _r, _g, _b, _a
    if r.r then
      _r, _g, _b, _a = r.r, r.g, r.b, r.a or 1
    elseif table.getn(r) >= 3 then
      _r, _g, _b, _a = r[1], r[2], r[3], r[4] or 1
    end
    if _r and _g and _b and _a then
      key = string.format("%s%s%s%s", _r, _g, _b, _a)
      if hexcolor_cache[key] == nil then
        hexcolor_cache[key] = string.format("|c%02x%02x%02x%02x", _a * 255, _r * 255, _g * 255, _b * 255)
      end
    end
  elseif tonumber(r) and g and b then
    a = a or 1
    key = string.format("%s%s%s%s", r, g, b, a)
    if hexcolor_cache[key] == nil then
      hexcolor_cache[key] = string.format("|c%02x%02x%02x%02x", a * 255, r * 255, g * 255, b * 255)
    end
  end
  return hexcolor_cache[key] or ""
end

-- [ GetColorGradient ] --
-- 'perc'     percentage (0-1)
-- return r,g,b and hexcolor
local gradientcolors = {}
pfUI.api.GetColorGradient = pfUI.api.GetColorGradient or function(perc)
  perc = perc > 1 and 1 or perc
  perc = perc < 0 and 0 or perc
  perc = floor(perc * 100) / 100

  local index = perc
  if not gradientcolors[index] then
    local r1, g1, b1, r2, g2, b2

    if perc <= 0.5 then
      perc = perc * 2
      r1, g1, b1 = 1, 0, 0
      r2, g2, b2 = 1, 1, 0
    else
      perc = perc * 2 - 1
      r1, g1, b1 = 1, 1, 0
      r2, g2, b2 = 0, 1, 0
    end

    local r = pfUI.api.round(r1 + (r2 - r1) * perc, 4)
    local g = pfUI.api.round(g1 + (g2 - g1) * perc, 4)
    local b = pfUI.api.round(b1 + (b2 - b1) * perc, 4)
    local h = pfUI.api.rgbhex(r, g, b)

    gradientcolors[index] = {}
    gradientcolors[index].r = r
    gradientcolors[index].g = g
    gradientcolors[index].b = b
    gradientcolors[index].h = h
  end

  return gradientcolors[index].r,
      gradientcolors[index].g,
      gradientcolors[index].b,
      gradientcolors[index].h
end


-- [ GetBestAnchor ]
-- Returns the best anchor of a frame, based on its position
-- 'self'       [frame]        the frame that should be checked
-- returns:     [string]       the name of the best anchor
pfUI.api.GetBestAnchor = pfUI.api.GetBestAnchor or function(self)
  local scale = self:GetScale()
  local x, y = self:GetCenter()
  local a = GetScreenWidth() / scale / 3
  local b = GetScreenWidth() / scale / 3 * 2
  local c = GetScreenHeight() / scale / 3 * 2
  local d = GetScreenHeight() / scale / 3
  if not x or not y then return end

  if x < a and y > c then
    return "TOPLEFT"
  elseif x > a and x < b and y > c then
    return "TOP"
  elseif x > b and y > c then
    return "TOPRIGHT"
  elseif x < a and y > d and y < c then
    return "LEFT"
  elseif x > a and x < b and y > d and y < c then
    return "CENTER"
  elseif x > b and y > d and y < c then
    return "RIGHT"
  elseif x < a and y < d then
    return "BOTTOMLEFT"
  elseif x > a and x < b and y < d then
    return "BOTTOM"
  elseif x > b and y < d then
    return "BOTTOMRIGHT"
  end
end

-- [ ConvertFrameAnchor ]
-- Converts a frame anchor into another one while preserving the frame position
-- 'self'       [frame]        the frame that should get another anchor.
-- 'anchor'     [string]       the new anchor that shall be used
-- returns:     anchor, x, y   can directly be used in SetPoint()
pfUI.api.ConvertFrameAnchor = pfUI.api.ConvertFrameAnchor or function(self, anchor)
  local scale, x, y, _ = self:GetScale(), nil, nil, nil

  if anchor == "CENTER" then
    x, y = self:GetCenter()
    x, y = x - GetScreenWidth() / 2 / scale, y - GetScreenHeight() / 2 / scale
  elseif anchor == "TOPLEFT" then
    x, y = self:GetLeft(), self:GetTop() - GetScreenHeight() / scale
  elseif anchor == "TOP" then
    x, _ = self:GetCenter()
    x, y = x - GetScreenWidth() / 2 / scale, self:GetTop() - GetScreenHeight() / scale
  elseif anchor == "TOPRIGHT" then
    x, y = self:GetRight() - GetScreenWidth() / scale, self:GetTop() - GetScreenHeight() / scale
  elseif anchor == "RIGHT" then
    _, y = self:GetCenter()
    x, y = self:GetRight() - GetScreenWidth() / scale, y - GetScreenHeight() / 2 / scale
  elseif anchor == "BOTTOMRIGHT" then
    x, y = self:GetRight() - GetScreenWidth() / scale, self:GetBottom()
  elseif anchor == "BOTTOM" then
    x, _ = self:GetCenter()
    x, y = x - GetScreenWidth() / 2 / scale, self:GetBottom()
  elseif anchor == "BOTTOMLEFT" then
    x, y = self:GetLeft(), self:GetBottom()
  elseif anchor == "LEFT" then
    _, y = self:GetCenter()
    x, y = self:GetLeft(), y - GetScreenHeight() / 2 / scale
  end

  return anchor, pfUI.api.round(x, 2), pfUI.api.round(y, 2)
end

if pfUI.api.CreateDropDownButton == nil then
  local _, class = UnitClass("player")
  local color = RAID_CLASS_COLORS[class]

  local function ListEntryOnShow()
    if this.parent.id == this.id then
      this.icon:Show()
    else
      this.icon:Hide()
    end
  end

  local function ListEntryOnClick()
    this.parent:SetSelection(this.id)

    if this.parent.mode == "MULTISELECT" then
      this.parent:ShowMenu()
    else
      this.parent:HideMenu()
    end

    if this.parent.menu[this.id].func then
      this.parent.menu[this.id].func()
    end
  end

  local function ListEntryOnEnter()
    this.hover:Show()
  end

  local function ListEntryOnLeave()
    this.hover:Hide()
  end

  local function ListButtonOnClick()
    if this.ToggleMenu then
      this:ToggleMenu()
    else
      this:GetParent():ToggleMenu()
    end
  end

  local function MenuOnUpdate()
    if not MouseIsOver(this, 100, -100, -100, 100) then
      this.button:HideMenu()
    end
  end

  local function ListButtonOnEnter()
    this.button:SetBackdropBorderColor(this.button.cr, this.button.cg, this.button.cb, (this.button.ca or 1))
  end

  local function ListButtonOnLeave()
    this.button:SetBackdropBorderColor(this.button.rr, this.button.rg, this.button.rb, (this.button.ra or 1))
  end

  local handlers = {
    ["SetSelection"] = function(self, id)
      if id and self.menu and self.menu[id] then
        self.text:SetText(self.menu[id].text)
        self.id = id
      end
    end,
    ["SetSelectionByText"] = function(self, name)
      self:UpdateMenu()
      for id, entry in pairs(self.menu) do
        if entry.text == name then
          self:SetSelection(id)
          return true
        end
      end

      self.text:SetText(name)
      return nil
    end,
    ["GetSelection"] = function(self)
      self:UpdateMenu()
      if self.menu and self.menu[self.id] then
        return self.id, self.menu[self.id].text, self.menu[self.id].func
      end
    end,
    ["SetMenu"] = function(self, menu)
      if type(menu) == "function" then
        self.menu = menu()
        self.menufunc = menu
      else
        self.menu = menu
        self.menufunc = nil
      end
    end,
    ["GetMenu"] = function(self)
      self:UpdateMenu()
      return self.menu
    end,
    ["ShowMenu"] = function(self)
      self:UpdateMenu()
      self.menuframe:SetFrameLevel(self:GetFrameLevel() + 8)
      self.menuframe:SetHeight(table.getn(self.menu) * 20 + 4)
      self.menuframe:Show()
    end,
    ["HideMenu"] = function(self)
      self.menuframe:Hide()
    end,
    ["ToggleMenu"] = function(self)
      if self.menuframe:IsShown() then
        self:HideMenu()
      else
        self:ShowMenu()
      end
    end,
    ["UpdateMenu"] = function(self)
      -- run/reload menu function if available
      if self.menufunc then self.menu = self.menufunc() end
      if not self.menu then return end

      -- set caption to the current value
      self.text:SetText(self.menu[self.id] and self.menu[self.id].text or "")

      -- refresh menu buttons
      for id, element in pairs(self.menuframe.elements) do
        element:Hide()
      end

      for id, data in pairs(self.menu) do
        self:CreateMenuEntry(id)
      end
    end,
    ["CreateMenuEntry"] = function(self, id)
      if not self.menu[id] then return end

      local frame, entry
      for count, existing in pairs(self.menuframe.elements) do
        if not existing:IsShown() then
          frame = existing
          entry = count
          break
        end
      end

      if not frame and not entry then
        entry = table.getn(self.menuframe.elements) + 1
        frame = CreateFrame("Button", nil, self.menuframe)
        frame:SetFrameStrata("FULLSCREEN")
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", self.menuframe, "TOPLEFT", 2, -(entry - 1) * 20 - 2)
        frame:SetPoint("TOPRIGHT", self.menuframe, "TOPRIGHT", -2, -(entry - 1) * 20 - 2)
        frame:SetHeight(20)
        frame.parent = self

        frame.icon = frame:CreateTexture(nil, "OVERLAY")
        frame.icon:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
        frame.icon:SetHeight(16)
        frame.icon:SetWidth(16)
        frame.icon:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")

        frame.text = frame:CreateFontString(nil, "OVERLAY")
        frame.text:SetFontObject(GameFontWhite)
        frame.text:SetFont(pfUI.font_default, pfUI_config.global.font_size - 1, "OUTLINE")
        frame.text:SetJustifyH("RIGHT")
        frame.text:SetPoint("LEFT", frame, "LEFT", 2, 0)
        frame.text:SetPoint("RIGHT", frame.icon, "LEFT", -2, 0)

        frame.hover = frame:CreateTexture(nil, "BACKGROUND")
        frame.hover:SetAllPoints(frame)
        frame.hover:SetTexture(.4, .4, .4, .4)
        frame.hover:Hide()

        table.insert(self.menuframe.elements, frame)
      end

      frame.id = id
      frame.text:SetText(self.menu[id].text)

      frame:SetScript("OnShow", ListEntryOnShow)
      frame:SetScript("OnClick", ListEntryOnClick)
      frame:SetScript("OnEnter", ListEntryOnEnter)
      frame:SetScript("OnLeave", ListEntryOnLeave)
      frame:Show()
    end,
  }
  function pfUI.api.CreateDropDownButton(name, parent)
    local frame = CreateFrame("Button", name, parent)
    frame:SetScript("OnEnter", ListButtonOnEnter)
    frame:SetScript("OnLeave", ListButtonOnLeave)
    frame:SetScript("OnClick", ListButtonOnClick)
    frame:SetHeight(20)
    frame.id = nil

    pfUI.api.CreateBackdrop(frame, nil, true)

    local button = CreateFrame("Button", nil, frame)
    button:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
    button:SetWidth(16)
    button:SetHeight(16)
    button:SetScript("OnClick", ListButtonOnClick)
    pfUI.api.SkinArrowButton(button, "down")
    button.icon:SetVertexColor(1, .9, .1)

    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(GameFontWhite)
    text:SetFont(pfUI.font_default, pfUI_config.global.font_size - 1, "OUTLINE")
    text:SetPoint("RIGHT", button, "LEFT", -4, 0)
    text:SetJustifyH("RIGHT")

    local menuframe = CreateFrame("Frame", tostring(frame) .. "menu", parent)
    menuframe.button = frame
    menuframe.elements = {}
    menuframe:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -2)
    menuframe:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 2)
    menuframe:SetScript("OnUpdate", MenuOnUpdate)
    menuframe:Hide()
    pfUI.api.CreateBackdrop(menuframe, nil, true)

    for name, func in pairs(handlers) do
      frame[name] = func
    end

    frame.menuframe = menuframe
    frame.button = button
    frame.text = text

    return frame
  end
end
```

## dbOverwrite.lua
```lua

local function overwrite(type, id, data)
    if pfDB[type]["data"][id] then
        pfDB[type]["data"][id] = data
    end
end
do -- area trigger
end

do -- items
    overwrite("items", 30017, { ["U"] = { [10184] = 2.5 } })
    overwrite("items", 30018, { ["U"] = { [60748] = 2.5 } })
end

do -- units/npcs
end

do -- quests

end
```

## init/compat.xml
```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/">
  <Include file="..\compat\global.lua"/>
  <Include file="..\compat\pfUI.lua"/>
  <Include file="..\compat\client.lua"/>
</Ui>
```

## init/locales.xml
```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/">
  <Include file="..\locales\locales_enUS.lua"/>
  
  <Include file="..\locales\locales_zhCN.lua"/>


  <Include file="..\locales\manager.lua"/>
</Ui>
```

## init/main.xml
```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.blizzard.com/wow/ui/
..\FrameXML\UI.xsd">
  <Include file="..\pfExtend.lua"/>
	<Frame name="PfExtendFrame">
		<Scripts>
			<OnLoad>  
				pfExtend_OnLoad();
			</OnLoad>
			<OnEvent>
				pfExtend_OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9);
			</OnEvent>
		</Scripts>
	</Frame>
</Ui>
```

## init/modules.xml
```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/">
  <Include file="..\modules\manager.lua"/>


  <Include file="..\modules\About\config.lua"/>

  <Include file="..\modules\ShowLoots\config.lua"/>
  <Include file="..\modules\ShowLoots\main.lua"/>
  <Include file="..\modules\ShowLoots\browser.lua"/>

  <Include file="..\modules\QuestHelper\config.lua"/>
  <Include file="..\modules\QuestHelper\rewards_data.lua"/>
  <Include file="..\modules\QuestHelper\main.lua"/>
  <Include file="..\modules\QuestHelper\browser.lua"/>
  <Include file="..\modules\QuestHelper\chainviewer.lua"/>
  <Include file="..\modules\QuestHelper\detailviewer.lua"/>
  <Include file="..\modules\QuestHelper\rewards.lua"/>

</Ui>
```

## locales/locales_enUS.lua
```lua
pfExtend_Locales["enUS"] = {
    ["windowTitle_ShowLoots"] = "|cff33ffccShow|rLoots",
    ["windowTitle_QuestHelper"] = "|cff33ffccQuest|rHelper",
    ["Looted from"] = "Looted from",
    ["Sold by"] = "Sold by",
    ["ToolTips_and"] = "and",
    ["ToolTips_others"] = "others",
    ["Close"] = "Close",
    ["Hide browser window"] = "Hide browser window",
    ["Search"] = "Search",
    ["Show pfQuest Browser"] = "Show pfQuest Browser",
    ["Press <Alt> for details"] = "Press <Ctrl+Alt> for details",
    ["... %d loots hidden ..."] = "... %d loots hidden ...",
    ["No loots"] = "No loots",
    ["All %d loots"] = "All %d loots",
    ["No %s or better loots"] = "No %s or better loots",
    ["%d %s or better loots(of %d)"] = "%d %s or better loots(of %d)",
    ["Setting"] = "Config",
    ["Open Config Window"] = "Open Config Window",
    ["Hold <Ctrl> and Click to track Pre-quest on the other map"] =
    "Hold <Ctrl> and Click to track Pre-quest on the other map",
    ["Click to fix on the map"] = "Click to fix on the map",
    ["Click to track the quest on the other map"] = "Click to track the quest on other map",

    ["QuestHelper_FLAG_Finished"] = "(Finished)",
    ["QuestHelper_FLAG_Active"] = "(Active)",
    ["QuestHelper_FLAG_Race"] = "(Race)",
    ["QuestHelper_FLAG_Class"] = "(Class)",
    ["QuestHelper_FLAG_Skill"] = "(Skill)",
    ["QuestHelper_FLAG_Event"] = "(Event)",
    ["QuestHelper_FLAG_Prereq"] = "(Prereq)",
    ["QuestHelper_FLAG_High-Level"] = "(High-Level)",
    ["QuestHelper_FLAG_Hidden"] = "(Hidden)",
    ["QuestHelper_FLAG_Available"] = "(Available)",


    ["windowTitle_Config"] = "|cff33ffccC|ronfig",
    ["Config_About"] = "About",
    ["Config_About_Author"] = "Author",
    ["Config_About_Version"] = "Version",
    ["Config_About_Github"] = "Github",

    ["Config_ShowLoots"] = "ShowLoots",
    ["Config_ShowLoots_enable"] = "Enabled",
    ["Config_ShowLoots_showNum"] = "Number of lines listed in the tooltips",
    ["Config_ShowLoots_showIds"] = "Display item ID",
    ["Config_ShowLoots_itemQualityFilter"] = "Dropped item quality filter",
    ["Config_ShowLoots_itemQualityFilter_0"] = "|cff9d9d9dPoor",
    ["Config_ShowLoots_itemQualityFilter_1"] = "|cffffffffCommon",
    ["Config_ShowLoots_itemQualityFilter_2"] = "|cff1eff00Uncommon",
    ["Config_ShowLoots_itemQualityFilter_3"] = "|cff0070ddRare",
    ["Config_ShowLoots_itemQualityFilter_4"] = "|cffa335eeEpic",
    ["Config_ShowLoots_itemQualityFilter_5"] = "|cffff8000Legendary",
    ["Config_ShowLoots_updateData"] = "DataBase",

    ["Config_QuestHelper"] = "QuestHelper",
    ["Config_QuestHelper_enable"] = "Enabled",
    ["Config_QuestHelper_updateData"] = "DataBase",
    ["Config_QuestHelper_hideRace"] = "Hide non-current-RACE tasks",
    ["Config_QuestHelper_hideClass"] = "Hide non-current-CLASS tasks",
    ["Config_QuestHelper_hideSkill"] = "Hide non-current-SKILL tasks",
    ["Config_QuestHelper_hideEvent"] = "Hide EVENT tasks",
    ["Config_QuestHelper_questlogChain"] = "Show quest chain button in quest log",
    ["Config_QuestHelper_showRewards"] = "Show rewards (XP/money/items) in quest tooltips",
    ["QuestHelper_ChainTitle"] = "Quest Chain",
    ["QuestHelper_ChainTip"] = "Show the follow-up quest chain",
    ["QuestHelper_ChainEmpty"] = "No follow-up quests to display",
    ["QuestHelper_RewardXP"] = "Experience: %d",
    ["QuestHelper_RewardMoney"] = "Max-level money: %s",
    ["QuestHelper_RewardItems"] = "Rewards:",
    ["QuestHelper_RewardChoice"] = "Choice of:",
    ["QuestHelper_DetailDesc"] = "Description",
    ["QuestHelper_DetailRewards"] = "Rewards",
    ["QuestHelper_RewardYouGet"] = "You will receive:",
    ["QuestHelper_Gold"] = "g",
    ["QuestHelper_Silver"] = "s",
    ["QuestHelper_Copper"] = "c",

    ["Btn_updateData"] = "Update",
    ["Btn_updateSuccess"] = "Success",
    ["Btn_updateFailed"] = "Failed",
    ["Update_Error_Hint"] = "Error: pfQuest database not found. Please verify that pfQuest and PfUI are installed.",
    ["Update_Success_Hint"] = "pfExtend database updated successfully!",

    ["Sort_Chance"] = "Chance",
    ["Sort_ID"] = "ID",
    ["Sort_Quality"] = "Quality",

    ["Quests"] = "Quests"
}
```

## locales/locales_zhCN.lua
```lua
pfExtend_Locales["zhCN"] = {
    ["windowTitle_ShowLoots"] = "|cff33ffcc详细|r掉落",
    ["windowTitle_QuestHelper"] = "|cff33ffcc任务|r助手",
    ["Looted from"] = "掉落自",
    ["Sold by"] = "售卖自",
    ["ToolTips_and"] = "和其它",
    ["ToolTips_others"] = "项",
    ["Close"] = "关闭",
    ["Hide browser window"] = "关闭窗口",
    ["Search"] = "搜索",
    ["Show pfQuest Browser"] = "显示pfQuest浏览器",
    ["Press <Alt> for details"] = "按<Ctrl+Alt>查看详情",
    ["... %d loots hidden ..."] = "...还有 %d 种掉落物...",
    ["No loots"] = "无掉落物",
    ["All %d loots"] = "有如下%d种掉落物",
    ["No %s or better loots"] = "没有%s及以上的掉落物",
    ["%d %s or better loots(of %d)"] = "%d件%s及以上的掉落物(共%d件)",
    ["Setting"] = "设置",
    ["Open Config Window"] = "打开设置窗口",
    ["Hold <Ctrl> and Click to track Pre-quest on the other map"] = "按住<Ctrl>并点击将在另一张地图上追踪前置任务",
    ["Click to fix on the map"] = "点击将任务位置固定在地图上",
    ["Click to track the quest on the other map"] = "点击将在另一张地图上查看该任务",

    ["QuestHelper_FLAG_Finished"] = "(已完成)",
    ["QuestHelper_FLAG_Active"] = "(进行中)",
    ["QuestHelper_FLAG_Race"] = "(种族限定)",
    ["QuestHelper_FLAG_Class"] = "(职业限定)",
    ["QuestHelper_FLAG_Skill"] = "(专业限定)",
    ["QuestHelper_FLAG_Event"] = "(活动限定)",
    ["QuestHelper_FLAG_Prereq"] = "(有前置)",
    ["QuestHelper_FLAG_High-Level"] = "(高等级)",
    ["QuestHelper_FLAG_Hidden"] = "(隐藏)",
    ["QuestHelper_FLAG_Available"] = "(可接取)",

    ["windowTitle_Config"] = "|cff33ffcc设|r置",
    ["Config_About"] = "关于",
    ["Config_About_Author"] = "作者",
    ["Config_About_Version"] = "版本",
    ["Config_About_Github"] = "Github",

    ["Config_ShowLoots"] = "掉落显示",
    ["Config_ShowLoots_enable"] = "启用",
    ["Config_ShowLoots_showNum"] = "提示框中掉落列举的行数",
    ["Config_ShowLoots_showIds"] = "显示物品ID",
    ["Config_ShowLoots_itemQualityFilter"] = "掉落稀有度筛选",
    ["Config_ShowLoots_itemQualityFilter_0"] = "|cff9d9d9d垃圾",
    ["Config_ShowLoots_itemQualityFilter_1"] = "|cffffffff普通",
    ["Config_ShowLoots_itemQualityFilter_2"] = "|cff1eff00罕见",
    ["Config_ShowLoots_itemQualityFilter_3"] = "|cff0070dd稀有",
    ["Config_ShowLoots_itemQualityFilter_4"] = "|cffa335ee史诗",
    ["Config_ShowLoots_itemQualityFilter_5"] = "|cffff8000传说",
    ["Config_ShowLoots_updateData"] = "数据库",

    ["Config_QuestHelper"] = "任务助手",
    ["Config_QuestHelper_enable"] = "启用",
    ["Config_QuestHelper_updateData"] = "数据库",
    ["Config_QuestHelper_hideRace"] = "隐藏非当前种族任务",
    ["Config_QuestHelper_hideClass"] = "隐藏非当前职业任务",
    ["Config_QuestHelper_hideSkill"] = "隐藏非当前专业任务",
    ["Config_QuestHelper_hideEvent"] = "隐藏活动任务",
    ["Config_QuestHelper_questlogChain"] = "任务日志显示任务链按钮",
    ["Config_QuestHelper_showRewards"] = "任务提示中显示奖励(经验/金钱/物品)",
    ["QuestHelper_ChainTitle"] = "任务链",
    ["QuestHelper_ChainTip"] = "查看该任务的后续任务链",
    ["QuestHelper_ChainEmpty"] = "没有可显示的后续任务",
    ["QuestHelper_RewardXP"] = "经验值: %d",
    ["QuestHelper_RewardMoney"] = "满级金钱: %s",
    ["QuestHelper_RewardItems"] = "奖励:",
    ["QuestHelper_RewardChoice"] = "自选其一:",
    ["QuestHelper_DetailDesc"] = "描述",
    ["QuestHelper_DetailRewards"] = "奖励",
    ["QuestHelper_RewardYouGet"] = "你将得到:",
    ["QuestHelper_Gold"] = "金",
    ["QuestHelper_Silver"] = "银",
    ["QuestHelper_Copper"] = "铜",


    ["Btn_updateData"] = "更新",
    ["Btn_updateSuccess"] = "更新成功",
    ["Btn_updateFailed"] = "更新失败",
    ["Update_Error_Hint"] = "错误：未找到pfQuest数据库，请检查是否安装pfQuest和PfUI！",
    ["Update_Success_Hint"] = "成功从pfQuest更新数据库！",

    ["Sort_Chance"] = "掉率",
    ["Sort_ID"] = "ID",
    ["Sort_Quality"] = "品质",

    ["Quests"] = "任务"
}
```

## locales/manager.lua
```lua

pfExtend_Loc = setmetatable(pfExtend_Locales[GetLocale()] or {}, {
    __index = function(tab, key)
        local value = pfExtend_Locales["enUS"][key] or key
        rawset(tab, key, value )
        return value
    end
})



```

## modules/About/config.lua
```lua
PfExtend_Config["About"]={}
PfExtend_Config_Index["About"]={"Author","Version","Github"}
PfExtend_Config_Template["About"]={
    ["Author"]=function ()
        return {text="Cliencer(海蓝钢板)"}
    end,
    ["Version"]=function ()
        return {text="1.1.1"}
    end,
    ["Github"]=function ()
        return {text="https://github.com/Cliencer/pfExtend"}
    end,

}



```

## modules/manager.lua
```lua
pfExtendConfig = CreateFrame("Frame", "pfExtendConfig", UIParent)
pfExtendConfig.Captions = { "About", "ShowLoots", "QuestHelper" }
local Captions = {}
local compat = pfExtendCompat;
local Tabs = {}
local change = {}




ShowTooltip = function()
    if not this.tooltips then return end
    GameTooltip_SetDefaultAnchor(GameTooltip, this)
    GameTooltip:ClearLines()
    for k, v in pairs(this.tooltips) do
        if k == 1 then
            GameTooltip:AddLine(v, 1, 1, 1)
        else
            GameTooltip:AddLine(v)
        end
    end
    GameTooltip:Show()
end
EnableTooltips = function(frame, tooltips)
    frame.tooltips = tooltips
    frame:SetScript("OnEnter", ShowTooltip)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end








pfExtendConfig:Hide()
pfExtendConfig:SetWidth(600)
pfExtendConfig:SetHeight(400)
pfExtendConfig:SetPoint("CENTER", 0, 0)
pfExtendConfig:SetFrameStrata("DIALOG")
pfExtendConfig:SetMovable(true)
pfExtendConfig:EnableMouse(true)
pfExtendConfig:RegisterEvent("PLAYER_ENTERING_WORLD")


pfUI.api.CreateBackdrop(pfExtendConfig, nil, true, 0.75)
--table.insert(UISpecialFrames, "pfExtendConfig")

pfExtendConfig.title = pfExtendConfig:CreateFontString("Status", "LOW", "GameFontNormal")
pfExtendConfig.title:SetFontObject(GameFontWhite)
pfExtendConfig.title:SetPoint("TOP", pfExtendConfig, "TOP", 0, -8)
pfExtendConfig.title:SetJustifyH("LEFT")
pfExtendConfig.title:SetFont(pfUI.font_default, 18)
pfExtendConfig.title:SetText("|cff33ffccpf|rExtend-" .. pfExtend_Loc["windowTitle_Config"])

pfExtendConfig.close = CreateFrame("Button", "pfExtendConfigClose", pfExtendConfig)
pfExtendConfig.close:SetPoint("TOPRIGHT", -5, -5)
pfExtendConfig.close:SetHeight(20)
pfExtendConfig.close:SetWidth(20)
pfExtendConfig.close.texture = pfExtendConfig.close:CreateTexture("pfExtendConfigCloseTex")
pfExtendConfig.close.texture:SetTexture(pfExtend_Path .. "\\compat\\close")
pfExtendConfig.close.texture:ClearAllPoints()
pfExtendConfig.close.texture:SetVertexColor(1, .25, .25, 1)
pfExtendConfig.close.texture:SetPoint("TOPLEFT", pfExtendConfig.close, "TOPLEFT", 4, -4)
pfExtendConfig.close.texture:SetPoint("BOTTOMRIGHT", pfExtendConfig.close, "BOTTOMRIGHT", -4, 4)
pfExtendConfig.close:SetScript("OnClick", function()
    this:GetParent():Hide()
end)
EnableTooltips(pfExtendConfig.close, {
    pfExtend_Loc["Close"],
    pfExtend_Loc["Hide browser window"],
})
pfUI.api.SkinButton(pfExtendConfig.close, 1, .5, .5)

pfExtendConfig.CaptionsFrame = pfUI.api.CreateScrollFrame("pfExtendConfigCaptions", pfExtendConfig)
pfExtendConfig.CaptionsFrame:SetPoint("TOPLEFT", pfExtendConfig, "TOPLEFT", 10, -40)
pfExtendConfig.CaptionsFrame:SetPoint("BOTTOMRIGHT", pfExtendConfig, "BOTTOM", -100, 10)
pfExtendConfig.CaptionsFrame:Show()
pfExtendConfig.CaptionsFrame.backdrop = CreateFrame("Frame", "pfExtendConfigCaptionsBackdrop",
    pfExtendConfig.CaptionsFrame)
pfExtendConfig.CaptionsFrame.backdrop:SetFrameLevel(1)
pfExtendConfig.CaptionsFrame.backdrop:SetPoint("TOPLEFT", pfExtendConfig.CaptionsFrame, "TOPLEFT", -5, 5)
pfExtendConfig.CaptionsFrame.backdrop:SetPoint("BOTTOMRIGHT", pfExtendConfig.CaptionsFrame, "BOTTOMRIGHT", 5, -5)
pfUI.api.CreateBackdrop(pfExtendConfig.CaptionsFrame.backdrop, nil, true)
pfExtendConfig.CaptionsFrame.backdrop:SetBackdropColor(0, 0, 0, 0.75)
pfExtendConfig.CaptionsFrame.list = pfUI.api.CreateScrollChild("pfExtendConfigCaptionsScroll",
    pfExtendConfig.CaptionsFrame)
pfExtendConfig.CaptionsFrame.list:SetWidth(180)






local function ButtonLeave()
    if pfExtendConfig.selectState then
        pfExtendConfig.selectState = "clean"
    end
    if compat.mod(this:GetID(), 2) == 1 then
        this.tex:SetTexture(1, 1, 1, .02)
    else
        this.tex:SetTexture(1, 1, 1, .04)
    end
    GameTooltip:Hide()
end

local function ButtonEnter()
    this.tex:SetTexture(1, 1, 1, .1)
end


CaptionClick = function(caption)
    for id, frame in pairs(pfExtendConfig.tabs) do
        frame:Hide()
    end
    for c, frame in pairs(Captions) do
        frame.text:SetTextColor(1, 1, 1, .7)
    end
    Captions[caption].text:SetTextColor(.2, 1, .8, 1)
    Captions[caption]:Hide()
    Captions[caption]:Show()
    pfExtendConfig.tabs[caption]:Show()
end



local function RefreshCaption(i, caption)
    if Tabs[caption] == nil then
        Captions[caption] = CreateFrame("Button", nil, pfExtendConfig.CaptionsFrame.list)
        Captions[caption]:SetPoint("TOPLEFT", pfExtendConfig.CaptionsFrame.list, "TOPLEFT", 5, -i * 25 + 15)
        Captions[caption]:SetPoint("BOTTOMRIGHT", pfExtendConfig.CaptionsFrame.list, "TOPRIGHT", 5, -i * 25 - 5)
        Captions[caption]:SetID(i)
        Captions[caption].caption = caption;
        Captions[caption].tex = Captions[caption]:CreateTexture("BACKGROUND")
        Captions[caption].tex:SetAllPoints(Captions[caption])
        Captions[caption].tex:SetTexture(1, 1, 1, (compat.mod(i, 2) == 1 and .02 or .04))
        -- text properties
        Captions[caption].text = Captions[caption]:CreateFontString("Caption", "LOW", "GameFontWhite")
        Captions[caption].text:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
        Captions[caption].text:SetPoint("LEFT", Captions[caption], "LEFT", 20, 0)
        Captions[caption].text:SetText(pfExtend_Loc["Config_" .. caption])
        pfUI.api.SkinButton(Captions[caption])
        Captions[caption]:SetScript("OnLeave", ButtonLeave)
        Captions[caption]:SetScript("OnEnter", ButtonEnter)

        Captions[caption]:SetScript("OnClick", function()
            CaptionClick(caption)
        end)
        Captions[caption]:Show()
    end
end





CreateTabsWindow = function(fname)
    if not pfExtendConfig.tabs then pfExtendConfig.tabs = {} end
    if pfExtendConfig.tabs[fname] then return end
    pfExtendConfig.tabs[fname] = pfUI.api.CreateScrollFrame("pfExtendConfig" .. fname, pfExtendConfig)
    pfExtendConfig.tabs[fname]:SetPoint("TOPLEFT", pfExtendConfig, "TOP", -80, -40)
    pfExtendConfig.tabs[fname]:SetPoint("BOTTOMRIGHT", pfExtendConfig, "BOTTOMRIGHT", -10, 10)
    pfExtendConfig.tabs[fname]:Hide()
    pfExtendConfig.tabs[fname].buttons = {}

    pfExtendConfig.tabs[fname].backdrop = CreateFrame("Frame", "pfExtendConfig" .. fname .. "Backdrop",
        pfExtendConfig.tabs[fname])
    pfExtendConfig.tabs[fname].backdrop:SetFrameLevel(1)
    pfExtendConfig.tabs[fname].backdrop:SetPoint("TOPLEFT", pfExtendConfig.tabs[fname], "TOPLEFT", -5, 5)
    pfExtendConfig.tabs[fname].backdrop:SetPoint("BOTTOMRIGHT", pfExtendConfig.tabs[fname], "BOTTOMRIGHT", 5, -5)
    pfUI.api.CreateBackdrop(pfExtendConfig.tabs[fname].backdrop, nil, true)

    pfExtendConfig.tabs[fname].list = pfUI.api.CreateScrollChild("pfExtendConfig" .. fname .. "Scroll",
        pfExtendConfig.tabs[fname])
    pfExtendConfig.tabs[fname].list:SetWidth(360)
    return pfExtendConfig.tabs[fname]
end


function EntryUpdate()
    -- detect and skip during dropdowns
    local focus = GetMouseFocus()
    if focus and focus.parent and focus.parent.menu then
        if this.over then
            this.tex:Hide()
            this.over = nil
        end
        return
    end

    if MouseIsOver(this) and not this.over then
        this.tex:Show()
        this.over = true
    elseif not MouseIsOver(this) and this.over then
        this.tex:Hide()
        this.over = nil
    end
end

RefreshTabs = function(caption, i, tab)
    if Tabs[caption] == nil then Tabs[caption] = {} end
    if Tabs[caption][tab] == nil then
        if type(PfExtend_Config_Template[caption][tab]) == "nil" then return end

        Tabs[caption][tab] = CreateFrame("Button", nil, pfExtendConfig.tabs[caption].list)
        Tabs[caption][tab]:SetPoint("TOPLEFT", pfExtendConfig.tabs[caption].list, "TOPLEFT", 5, -i * 25 + 15)
        Tabs[caption][tab]:SetPoint("BOTTOMRIGHT", pfExtendConfig.tabs[caption].list, "TOPRIGHT", 5, -i * 25 - 5)
        Tabs[caption][tab]:SetID(i)
        Tabs[caption][tab].saveType = type(PfExtend_Config_Template[caption][tab]);

        Tabs[caption][tab].caption = caption;
        Tabs[caption][tab].tab = tab;

        --Tabs[caption][tab]:SetScript("OnUpdate", EntryUpdate)
        Tabs[caption][tab].tex = Tabs[caption][tab]:CreateTexture("BACKGROUND")
        Tabs[caption][tab].tex:SetAllPoints()
        Tabs[caption][tab].tex:SetTexture(1, 1, 1, .05)
        Tabs[caption][tab].tex:Hide()
        -- text properties
        Tabs[caption][tab].text = Tabs[caption][tab]:CreateFontString("Caption", "LOW", "GameFontWhite")
        Tabs[caption][tab].text:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
        Tabs[caption][tab].text:SetPoint("LEFT", Tabs[caption][tab], "LEFT", 20, 0)
        Tabs[caption][tab].text:SetText(pfExtend_Loc["Config_" .. caption .. "_" .. tab])





        if Tabs[caption][tab].saveType == "number" or Tabs[caption][tab].saveType == "string" then
            Tabs[caption][tab].input = CreateFrame("EditBox", nil, Tabs[caption][tab])
            Tabs[caption][tab].input:SetTextColor(.2, 1, .8, 1)
            Tabs[caption][tab].input:SetJustifyH("RIGHT")
            Tabs[caption][tab].input:SetTextInsets(5, 5, 5, 5)
            Tabs[caption][tab].input:SetWidth(100)
            Tabs[caption][tab].input:SetHeight(16)
            Tabs[caption][tab].input:SetPoint("RIGHT", -20, 0)
            Tabs[caption][tab].input:SetFontObject(GameFontNormal)
            Tabs[caption][tab].input:SetAutoFocus(false)
            Tabs[caption][tab].input:SetScript("OnEscapePressed", function(self)
                this:ClearFocus()
            end)

            Tabs[caption][tab].input:SetText(PfExtend_Global.ReadSetting(caption, tab))

            Tabs[caption][tab].input:SetScript("OnTextChanged", function(self)
                if change[caption] == nil then change[caption] = {} end
                if Tabs[caption][tab].saveType == "number" and tonumber(this:GetText()) then
                    change[caption][tab] = math.max(0, math.floor(tonumber(this:GetText())))
                end
            end)

            pfUI.api.CreateBackdrop(Tabs[caption][tab].input, nil, true)
        elseif Tabs[caption][tab].saveType == "boolean" then
            Tabs[caption][tab].input = CreateFrame("CheckButton", nil, Tabs[caption][tab], "UICheckButtonTemplate")
            Tabs[caption][tab]:SetNormalTexture("")
            Tabs[caption][tab]:SetPushedTexture("")
            Tabs[caption][tab]:SetHighlightTexture("")
            pfUI.api.CreateBackdrop(Tabs[caption][tab].input, nil, true)
            Tabs[caption][tab].input:SetWidth(16)
            Tabs[caption][tab].input:SetHeight(16)
            Tabs[caption][tab].input:SetPoint("RIGHT", -20, 0)

            if PfExtend_Global.ReadSetting(caption, tab) == true then
                Tabs[caption][tab].input:SetChecked()
            end
            Tabs[caption][tab].input:SetScript("OnClick", function()
                if change[caption] == nil then change[caption] = {} end

                if this:GetChecked() then
                    change[caption][tab] = true;
                else
                    change[caption][tab] = false;
                end
            end)
        elseif Tabs[caption][tab].saveType == "table" then
            Tabs[caption][tab].input = pfUI.api.CreateDropDownButton("Config_DropDown_" .. caption .. "_" .. tab,
                Tabs[caption][tab])
            Tabs[caption][tab].input:SetBackdrop(nil)
            Tabs[caption][tab].input.menuframe:SetParent(pfExtendConfig)

            Tabs[caption][tab].input:SetPoint("RIGHT", -20, 0)
            Tabs[caption][tab].input:SetWidth(180)
            Tabs[caption][tab].input:SetMenu(function()
                local menu = {}
                for i, k in ipairs(PfExtend_Config_Template[caption][tab]["selectTable"]) do
                    local entry = {}
                    entry.text = pfExtend_Loc["Config_" .. caption .. "_" .. tab .. "_" .. k]
                    entry.func = function()
                        pfExtend_change_callback(caption, tab,
                            PfExtend_Config_Template[caption][tab]["selectTable"][this.id])
                    end
                    if PfExtend_Global.ReadSetting(caption, tab) == k then
                        Tabs[caption][tab].input.current = i
                    end
                    table.insert(menu, entry)
                end
                return menu
            end)
            Tabs[caption][tab].input:SetSelection(Tabs[caption][tab].input.current)
        elseif Tabs[caption][tab].saveType == "function" and type(PfExtend_Config_Template[caption][tab]()) == "table" then
            if PfExtend_Config_Template[caption][tab]()["func"] == nil then
                Tabs[caption][tab].input = Tabs[caption][tab]:CreateFontString("Caption", "LOW", "GameFontWhite")
                Tabs[caption][tab].input:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
                Tabs[caption][tab].input:SetTextColor(.2, 1, .8, 1)
                Tabs[caption][tab].input:SetPoint("RIGHT", -20, 0)
                Tabs[caption][tab].input:SetText(PfExtend_Config_Template[caption][tab]()["text"])
            else
                Tabs[caption][tab].input = CreateFrame("Button", nil, Tabs[caption][tab])
                Tabs[caption][tab].input:SetPoint("RIGHT", -20, 0)

                Tabs[caption][tab].input:SetHeight(16)
                Tabs[caption][tab].input.text = Tabs[caption][tab].input:CreateFontString("Caption", "LOW",
                    "GameFontWhite")
                Tabs[caption][tab].input.text:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
                Tabs[caption][tab].input.text:SetPoint("CENTER", 0, 0)
                Tabs[caption][tab].input.text:SetText(PfExtend_Config_Template[caption][tab]()["text"])
                Tabs[caption][tab].input:SetWidth(Tabs[caption][tab].input.text:GetWidth() + 20)
                Tabs[caption][tab].input:SetScript("OnClick", function()
                    this:Disable()
                    local text = PfExtend_Config_Template[caption][tab]()["func"]()
                    if text then
                        this.text:SetText(text)
                        this:SetWidth(this.text:GetWidth() + 20)
                    end
                    this:Enable()
                end)
                pfUI.api.SkinButton(Tabs[caption][tab].input)
            end
        end


        pfUI.api.SkinButton(Tabs[caption][tab])
        Tabs[caption][tab]:SetScript("OnLeave", ButtonLeave)
        Tabs[caption][tab]:SetScript("OnEnter", ButtonEnter)
        Tabs[caption][tab]:Show()
    end
end


pfExtendConfig:SetScript("OnHide", function()
    if change == {} then return end
    for caption, tabs in pairs(change) do
        for tab, value in pairs(tabs) do
            PfExtend_Config[caption][tab] = value
        end
    end
    change = {}
end)

pfExtendConfig:SetScript("OnMouseDown", function()
    this:StartMoving()
end)

pfExtendConfig:SetScript("OnMouseUp", function()
    this:StopMovingOrSizing()
end)

pfExtendConfig:SetScript("OnUpdate", function()

end)

pfExtendConfig:SetScript("OnShow", function()
    change = {}
    for i, caption in ipairs(pfExtendConfig.Captions) do
        RefreshCaption(i, caption)
        CreateTabsWindow(caption)
        if type(PfExtend_Config_Index[caption]) == "table" then
            for j, k in ipairs(PfExtend_Config_Index[caption]) do
                RefreshTabs(caption, j, k)
            end
        end
    end
    CaptionClick("About")
end)



pfExtend_change_callback = function(caption, tab, value)
    if change[caption] == nil then change[caption] = {} end
    change[caption][tab] = value
end
```

## modules/QuestHelper/browser.lua
```lua


local items, units, objects, quests, zones, refloot, itemreq, areatrigger, professions

items = pfDB["items"]["data"]
units = pfDB["units"]["data"]
objects = pfDB["objects"]["data"]
quests = pfDB["quests"]["data"]
zones = pfDB["zones"]["data"]
refloot = pfDB["refloot"]["data"]
itemreq = pfDB["quests-itemreq"]["data"]
areatrigger = pfDB["areatrigger"]["data"]
professions = pfDB["professions"]["loc"]





PFEXQuestHelper.Browser = CreateFrame("Frame", "QuestHelperBrowser", WorldMapFrame)
PFEXQuestHelper.Browser:Hide()
PFEXQuestHelper.Browser:SetWidth(500)
-- PFEXQuestHelper.Browser:SetHeight(WorldMapFrame:GetHeight())
PFEXQuestHelper.Browser:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 0, 0)
PFEXQuestHelper.Browser:SetPoint("BOTTOMLEFT", WorldMapFrame, "BOTTOMRIGHT", 0, 0)
PFEXQuestHelper.Browser:SetFrameStrata("FULLSCREEN_DIALOG")

PFEXQuestHelper.Browser:SetScript("OnHide", function()
    PFEXQuestHelper.MapToggleButton:Show()
end)
PFEXQuestHelper.Browser:SetScript("OnShow", function()
    -- OnMapChange内部已带缓存判断，数据未变化时不会重建，此处无需再调BuildTree
    PFEXQuestHelper.OnMapChange()
end)
pfUI.api.CreateBackdrop(PFEXQuestHelper.Browser, nil, true, 0.75)

PFEXQuestHelper.Browser.title = PFEXQuestHelper.Browser:CreateFontString("Status", "LOW", "GameFontNormal")
PFEXQuestHelper.Browser.title:SetFontObject(GameFontWhite)
PFEXQuestHelper.Browser.title:SetPoint("TOP", PFEXQuestHelper.Browser, "TOP", 0, -8)
PFEXQuestHelper.Browser.title:SetJustifyH("LEFT")
PFEXQuestHelper.Browser.title:SetFont(pfUI.font_default, 14)
PFEXQuestHelper.Browser.title:SetText("|cff33ffccpf|rExtend-" .. pfExtend_Loc["windowTitle_QuestHelper"])

-- 任务统计文本
PFEXQuestHelper.Browser.questStats = PFEXQuestHelper.Browser:CreateFontString("QuestStats", "LOW", "GameFontNormal")
PFEXQuestHelper.Browser.questStats:SetFontObject(GameFontWhite)
PFEXQuestHelper.Browser.questStats:SetPoint("TOP", PFEXQuestHelper.Browser, "TOP", 0, -28)
PFEXQuestHelper.Browser.questStats:SetJustifyH("CENTER")
PFEXQuestHelper.Browser.questStats:SetFont(pfUI.font_default, 12)
PFEXQuestHelper.Browser.questStats:SetText("")

PFEXQuestHelper.Browser.close = CreateFrame("Button", "QuestHelperBrowserClose", PFEXQuestHelper.Browser)
PFEXQuestHelper.Browser.close:SetPoint("TOPRIGHT", -5, -5)
PFEXQuestHelper.Browser.close:SetHeight(20)
PFEXQuestHelper.Browser.close:SetWidth(20)
PFEXQuestHelper.Browser.close.texture = PFEXQuestHelper.Browser.close:CreateTexture("pfQuestionDialogCloseTex")
PFEXQuestHelper.Browser.close.texture:SetTexture(pfExtend_Path .. "\\compat\\close")
PFEXQuestHelper.Browser.close.texture:ClearAllPoints()
PFEXQuestHelper.Browser.close.texture:SetVertexColor(1, .25, .25, 1)
PFEXQuestHelper.Browser.close.texture:SetPoint("TOPLEFT", PFEXQuestHelper.Browser.close, "TOPLEFT", 4, -4)
PFEXQuestHelper.Browser.close.texture:SetPoint("BOTTOMRIGHT", PFEXQuestHelper.Browser.close, "BOTTOMRIGHT", -4, 4)
PFEXQuestHelper.Browser.close:SetScript("OnClick", function()
    this:GetParent():Hide()
end)
EnableTooltips(PFEXQuestHelper.Browser.close, {
    pfExtend_Loc["Close"],
    pfExtend_Loc["Hide browser window"],
})
pfUI.api.SkinButton(PFEXQuestHelper.Browser.close, 1, .5, .5)


PFEXQuestHelper.Browser.setting = CreateFrame("Button", "QuestHelperSettingOpen", PFEXQuestHelper.Browser)
PFEXQuestHelper.Browser.setting:SetPoint("TOPRIGHT", -30, -5)
PFEXQuestHelper.Browser.setting:SetHeight(20)
PFEXQuestHelper.Browser.setting:SetWidth(20)
PFEXQuestHelper.Browser.setting.texture = PFEXQuestHelper.Browser.setting:CreateTexture("QuestHelperSettingOpenTex")
PFEXQuestHelper.Browser.setting.texture:SetTexture(pfExtend_Path .. "\\compat\\tracker_settings")
PFEXQuestHelper.Browser.setting.texture:ClearAllPoints()
PFEXQuestHelper.Browser.setting.texture:SetPoint("TOPLEFT", PFEXQuestHelper.Browser.setting, "TOPLEFT", 2, -2)
PFEXQuestHelper.Browser.setting.texture:SetPoint("BOTTOMRIGHT", PFEXQuestHelper.Browser.setting, "BOTTOMRIGHT", -2, 2)
PFEXQuestHelper.Browser.setting:SetScript("OnClick", function()
    WorldMapFrame:Hide()
    pfExtendConfig:Show()
    CaptionClick("QuestHelper")
end)
EnableTooltips(PFEXQuestHelper.Browser.setting, {
    pfExtend_Loc["Setting"],
    pfExtend_Loc["Open Config Window"],
})
pfUI.api.SkinButton(PFEXQuestHelper.Browser.setting)





PFEXQuestHelper.Browser.scroll = pfUI.api.CreateScrollFrame("QuestHelperBrowserScroll", PFEXQuestHelper.Browser)
PFEXQuestHelper.Browser.scroll:SetPoint("TOPLEFT", PFEXQuestHelper.Browser, "TOPLEFT", 10, -65)
PFEXQuestHelper.Browser.scroll:SetPoint("BOTTOMRIGHT", PFEXQuestHelper.Browser, "BOTTOMRIGHT", -10, 10)
PFEXQuestHelper.Browser.scroll:Show()
PFEXQuestHelper.Browser.scroll.buttons = {}
PFEXQuestHelper.Browser.scroll.backdrop = CreateFrame("Frame", "QuestHelperBrowserScrollBackdrop",
    PFEXQuestHelper.Browser.scroll)
PFEXQuestHelper.Browser.scroll.backdrop:SetFrameLevel(1)
PFEXQuestHelper.Browser.scroll.backdrop:SetPoint("TOPLEFT", PFEXQuestHelper.Browser.scroll, "TOPLEFT", -5, 5)
PFEXQuestHelper.Browser.scroll.backdrop:SetPoint("BOTTOMRIGHT", PFEXQuestHelper.Browser.scroll, "BOTTOMRIGHT", 5, -5)
pfUI.api.CreateBackdrop(PFEXQuestHelper.Browser.scroll.backdrop, nil, true)

PFEXQuestHelper.Browser.content = pfUI.api.CreateScrollChild("QuestHelperBrowserScrollScroll",
    PFEXQuestHelper.Browser.scroll)
PFEXQuestHelper.Browser.content:SetWidth(PFEXQuestHelper.Browser:GetWidth() - 30)
PFEXQuestHelper.Browser.content:SetHeight(PFEXQuestHelper.Browser:GetHeight() - 75)

PFEXQuestHelper.Browser.nodes = {}      -- 所有节点
PFEXQuestHelper.Browser.rootNodes = {}  -- 根节点
PFEXQuestHelper.Browser.lineHeight = 20 -- 行高
PFEXQuestHelper.Browser.indent = 20     -- 缩进宽度
PFEXQuestHelper.Browser.pinTitles = {}
PFEXQuestHelper.nodes = {}
PFEXQuestHelper.pins = {}
 PFEXQuestHelper.expandToId={}

function PFEXQuestHelper.Browser:InitFramePool()
    -- Frame 池
    self.framePool = {
        buttons = {}, -- 主按钮池
        toggles = {}, -- 切换按钮池
        icons = {},   -- 图标池
        inUse = {},   -- 正在使用的 Frame
    }

    -- 预创建一些 Frame
    for i = 1, 50 do
        self:CreatePooledButton(i)
    end
end

-- 创建池化按钮
function PFEXQuestHelper.Browser:CreatePooledButton(index)
    -- 主按钮
    local button = CreateFrame("Button", nil, self.content)
    button:SetHeight(self.lineHeight)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pfUI.api.SkinButton(button)

    button.tex = button:CreateTexture("BACKGROUND")
    button.tex:SetAllPoints()
    button.tex:SetTexture(1, 1, 1, .05)
    button.tex:Hide()


    button.texClickable = button:CreateTexture("BACKGROUND")
    button.texClickable:SetAllPoints()
    button.texClickable:SetTexture(1, 0.84, 0, .5)
    button.texClickable:Hide()
    -- 切换按钮
    local toggle = CreateFrame("Button", nil, button)
    toggle:SetWidth(16)
    toggle:SetHeight(16)

    toggle.tex = toggle:CreateTexture(nil, "ARTWORK")
    toggle.tex:SetAllPoints()

    -- 文本
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.text:SetPoint("LEFT", toggle, "RIGHT", 5, 0)

    -- 图标（可选，需要时动态创建）
    button.pin = button:CreateTexture(nil,"ARTWORK")
    button.pin:SetWidth(8)
    button.pin:SetHeight(8)
    button.pin:ClearAllPoints()
    button.pin:SetPoint("TOPLEFT",toggle,"TOPRIGHT",1,0)
    button.pin:SetTexture(pfExtend_Path.."\\compat\\track")
    button.pin:Hide()

    -- 存入池中
    button:Hide()
    toggle:Hide()

    table.insert(self.framePool.buttons, {
        button = button,
        toggle = toggle,
        used = false,
        nodeRef = nil, -- 关联的 node
    })
end

-- 从池中获取 Frame
function PFEXQuestHelper.Browser:AcquireFrame()
    -- 查找未使用的
    for _, pooled in ipairs(self.framePool.buttons) do
        if not pooled.used then
            pooled.used = true
            pooled.button:Show()
            pooled.toggle:Show()
            pooled.button.pin:Hide()
            return pooled
        end
    end

    -- 池已满，创建新的
    self:CreatePooledButton(table.countNum(self.framePool.buttons) + 1)
    local pooled = self.framePool.buttons[table.countNum(self.framePool.buttons)]
    pooled.used = true
    pooled.button:Show()
    pooled.toggle:Show()
    pooled.button.pin:Hide()
    return pooled
end

-- 释放 Frame 回池中
function PFEXQuestHelper.Browser:ReleaseFrame(pooled)
    pooled.used = false
    pooled.nodeRef = nil
    pooled.button:Hide()
    pooled.button.tex:Hide()
    pooled.button.texClickable:Hide()
    pooled.toggle:Hide()

    -- 清理脚本
    pooled.button:SetScript("OnClick", nil)
    pooled.button:SetScript("OnEnter", nil)
    pooled.button:SetScript("OnLeave", nil)
    pooled.toggle:SetScript("OnClick", nil)
    pooled.toggle:SetScript("OnDoubleClick", nil)

    -- 清理图标
    if pooled.button.icon then
        pooled.button.icon:Hide()
    end
end

-- 释放所有 Frame
function PFEXQuestHelper.Browser:ReleaseAllFrames()
    for _, pooled in ipairs(self.framePool.buttons) do
        if pooled.used then
            self:ReleaseFrame(pooled)
        end
    end
end

-- ==========================================
-- 修改后的 CreateNode（复用 Frame）
-- ==========================================

function PFEXQuestHelper.Browser:CreateNode(data, parentNode, level, pooledFrame)
    -- 尝试复用旧 node 的 Frame（如果存在）
    local pooled = pooledFrame or self:AcquireFrame()

    local node = {
        data = data,
        parent = parentNode,
        level = level or 0,
        expanded = false,
        children = {},
        visible = true,
        pooled = pooled, -- 关联的 Frame 池对象
        clickType = nil,
        mapNode = false,
        mapNodeTitle = nil,
    }

    pooled.nodeRef = node
    node.clickTimer = nil

    -- 设置 Frame 位置和大小
    local button = pooled.button
    local toggle = pooled.toggle

    button:SetWidth(self.content:GetWidth() - (level * self.indent))
    toggle:SetPoint("LEFT", 5 + (level * self.indent), 0)

    -- 设置文本
    local flag = data.flag

    -- 自动展开到进行中的任务（"auto"标记：只展开，不高亮）
    if flag.DOING and not flag.FINISHED and not flag.UNKNOWN then
        PFEXQuestHelper.expandToId[data.id] = "auto"
    end
    local text = PFEXQuestHelper.FormatQuestText(flag, data.id)

    button.text:SetText(text)

    if flag.HASPRE and node.level == 0 then
        node.clickType = "FINDPRE"
    end
    if flag.HASPRE and PfExtend_Database["QuestHelper"]["ZoneQuestData"][PFEXQuestHelper.zone][data.id] == nil then
        node.clickType = "OTHERZONE"
    end

    -- 点击事件
    toggle:SetScript("OnClick", function()
        if node.clickTimer then
            node.clickTimer:Cancel()
            node.clickTimer = nil
            return
        end
        node.clickTimer = C_Timer.NewTimer(0.2, function()
            node.clickTimer = nil
            self:ToggleNode(node)
        end)
    end)

    toggle:SetScript("OnDoubleClick", function()
        if node.clickTimer then
            node.clickTimer:Cancel()
            node.clickTimer = nil
        end
        self:ToggleNodeAll(node)
    end)

    button:SetScript("OnClick", function()
        if arg1 == "RightButton" then
            PFEXQuestHelper.ShowQuestDetail(data.id)
            return
        end
        if IsControlKeyDown() and node.clickType == "FINDPRE" then
            local preId, preZone = PFEXQuestHelper.FindPreUndo(node.data.id)
            PFEXQuestHelper.expandToId[data.id] = true 
            pfMap:SetMapByID(preZone)
        elseif node.clickType == "OTHERZONE" then
            if PfExtend_Database["QuestHelper"]["QuestZoneData"][data.id] then
                PFEXQuestHelper.expandToId[data.id] = true 
                pfMap:SetMapByID(PfExtend_Database["QuestHelper"]["QuestZoneData"][data.id][1])
            end
        else
            node.mapNode = not node.mapNode
            if node.mapNode then
                button.pin:Show()
                node.mapNodeTitle = PFEXQuestHelper.AddMapNode(data.id, true)
                PFEXQuestHelper.Browser.pinTitles[node.mapNodeTitle] = true
            else
                button.pin:Hide()
                pfMap:DeleteNode("PFEX", node.mapNodeTitle)
                PFEXQuestHelper.Browser.pinTitles[node.mapNodeTitle] = false
            end
        end
    end)
    button:SetScript("OnEnter", function()
        if node.clickType then button.texClickable:Show() else button.tex:Show() end
        pfDatabase:ShowExtendedTooltip(data.id, GameTooltip, button, "ANCHOR_RIGHT", 0, 0)
        GameTooltip:AddLine(" ", 0.55, 0.55, 0.55);
        if node.clickType == "FINDPRE" then
            GameTooltip:AddLine(pfExtend_Loc["Click to fix on the map"], 0.55, 0.55, 0.55);
            GameTooltip:AddLine(pfExtend_Loc["Hold <Ctrl> and Click to track Pre-quest on the other map"], 0.55, 0.55,
                0.55);
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 42);
        elseif node.clickType == "OTHERZONE" then
            GameTooltip:AddLine(pfExtend_Loc["Click to track the quest on the other map"], 0.55, 0.55, 0.55);
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 28);
        else
            GameTooltip:AddLine(pfExtend_Loc["Click to fix on the map"], 0.55, 0.55, 0.55);
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 28);
        end
        local width = 0
        for line = 1, GameTooltip:NumLines() do
            width = math.max(width, getglobal(GameTooltip:GetName() .. "TextLeft" .. line):GetWidth())
        end
        GameTooltip:SetWidth(20 + width);
        if not node.mapNode then
            for i, pin in pairs(PFEXQuestHelper.pins) do
                if pin.title == node.mapNodeTitle then
                    pin:Show()
                end
            end
        end
        pfMap.highlight = node.mapNodeTitle
    end)

    button:SetScript("OnLeave", function()
        button.tex:Hide()
        button.texClickable:Hide()
        GameTooltip:Hide()
        --隐藏节点
        pfMap.highlight = nil
        for i, pin in pairs(PFEXQuestHelper.pins) do
            if pin.title == node.mapNodeTitle then
                pin:Hide()
            end
        end
    end)

    -- 存储 node
    table.insert(self.nodes, node)
    if parentNode then
        table.insert(parentNode.children, node)
    else
        table.insert(self.rootNodes, node)
    end

    -- 递归创建子节点
    if data.children then
        for _, childData in ipairs(data.children) do
            self:CreateNode(childData, node, level + 1)
        end
    end

    -- 展开到指定 ID
    local expandMode = PFEXQuestHelper.expandToId[data.id]
    if expandMode then
        local pnode = node
        for i = level, 0, -1 do
            pnode.expanded = true
            pnode = pnode.parent or pnode
        end
        -- 自动展开的（进行中任务）不高亮；玩家主动点击定位的保持高亮
        if expandMode ~= "auto" then
            button.texClickable:Show()
        end
        PFEXQuestHelper.expandToId[data.id] = false
        if not PFEXQuestHelper.expandToRootId then PFEXQuestHelper.expandToRootId = pnode.data.id end
    end


    node.mapNodeTitle = PFEXQuestHelper.AddMapNode(data.id, false)
    if self.pinTitles[node.mapNodeTitle] then
        node.mapNode = true
        button.pin:Show()
    end
    -- local needAdd = true
    -- for i, pin in pairs(PFEXQuestHelper.pins) do
    --     if pin.title == node.mapNodeTitle then
    --         needAdd = false
    --     end
    -- end
                
    self:UpdateNodeVisual(node)
    return node
end

-- 计算当前地图任务统计
function PFEXQuestHelper.Browser:UpdateQuestStats(dataList)
    local total = 0
    local finished = 0
    
    local function CountNodes(nodes)
        for _, node in ipairs(nodes) do
            total = total + 1
            if node.flag and node.flag.FINISHED then
                finished = finished + 1
            end
            if node.children then
                CountNodes(node.children)
            end
        end
    end
    
    CountNodes(dataList)
    
    if total > 0 then
        local color = finished == total and "|cff00ff00" or "|cffffff00"
        self.questStats:SetText(color .. finished .. "|r/" .. total .. " " .. pfExtend_Loc["Quests"])
    else
        self.questStats:SetText("")
    end
end

function PFEXQuestHelper.Browser:BuildTree(dataList)
    -- 初始化 Frame 池（如果还没有）
    if not self.framePool then
        self:InitFramePool()
    end
    -- 释放所有旧 Frame 回池中
    self:ReleaseAllFrames()

    -- 清空 node 数据
    wipe(self.nodes)
    wipe(self.rootNodes)

    --清除pins
    PFEXQuestHelper.nodes = {}
    
    -- 更新任务统计
    self:UpdateQuestStats(dataList)



    -- 构建新树（会自动从池中获取 Frame）
    for _, data in ipairs(dataList) do
        self:CreateNode(data, nil, 0)
    end
    self:RefreshLayout()
    if PFEXQuestHelper.expandToRootId then
        local i = 0
        local quit = false
        for _, rootNode in ipairs(self.rootNodes) do
            if rootNode.data.id == PFEXQuestHelper.expandToRootId then
                quit = true
            end
            if not quit then i = i + 1 end
        end
        self.scroll:SetVerticalScroll(math.min(i * self.lineHeight,
            math.max(self.content:GetHeight() - self:GetHeight() + 76, 0))) --无语。。得手动算scroll高度。。内置函数有延迟

        PFEXQuestHelper.expandToRootId = nil
    else
        self.scroll:SetVerticalScroll(0)
    end

    PFEXQuestHelper.UpdateNodes()
end

function PFEXQuestHelper.Browser:UpdateNodeVisual(node)
    local toggle = node.pooled.toggle

    if table.countNum(node.children) > 0 then
        toggle.tex:SetTexture(node.expanded
            and "Interface\\Buttons\\UI-MinusButton-Up"
            or "Interface\\Buttons\\UI-PlusButton-Up")
        toggle:SetHighlightTexture(node.expanded
            and "Interface\\Buttons\\UI-MinusButton-Hilight"
            or "Interface\\Buttons\\UI-PlusButton-Hilight")
        toggle:Show()
    else
        toggle.tex:SetTexture("Interface\\Buttons\\UI-Panel-Button-Down")
        -- toggle:SetHeight(16)
        -- toggle:SetWidth(16)
    end

    -- 递归更新子节点
    for _, child in ipairs(node.children) do
        child.visible = node.expanded and node.visible
        if child.visible then
            child.pooled.button:Show()
        else
            child.pooled.button:Hide()
        end
        self:UpdateNodeVisual(child)
    end
end

function PFEXQuestHelper.Browser:RefreshLayout()
    local visibleNodes = {}

    local function CollectVisible(nodes)
        for _, node in ipairs(nodes) do
            if node.visible then
                table.insert(visibleNodes, node)
                if node.expanded then
                    CollectVisible(node.children)
                end
            end
        end
    end

    CollectVisible(self.rootNodes)

    -- 设置位置
    for i, node in ipairs(visibleNodes) do
        local button = node.pooled.button
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -(i - 1) * self.lineHeight)
        button:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, -(i - 1) * self.lineHeight)
    end

    local totalHeight = table.countNum(visibleNodes) * self.lineHeight

    self.content:SetHeight(math.max(totalHeight, self:GetHeight() - 76))
    self.scroll:SetScrollChild(self.content)
end

-- 展开/收起节点
function PFEXQuestHelper.Browser:ToggleNode(node)
    if table.countNum(node.children) == 0 then return end

    node.expanded = not node.expanded
    self:UpdateNodeVisual(node)
    self:RefreshLayout()
end

-- 展开/收起节点全部
function PFEXQuestHelper.Browser:ToggleNodeAll(node)
    if table.countNum(node.children) == 0 then return end

    node.expanded = not node.expanded


    local function setChildren(node)
        for _, child in ipairs(node.children) do
            if table.countNum(child.children) > 0 then
                child.expanded = node.expanded
                setChildren(child)
            end
        end
    end
    setChildren(node)

    self:UpdateNodeVisual(node)
    self:RefreshLayout()
end

---------地图标点部分-------------
local best, neighbors = { index = 1, neighbors = 0 }, 0
local cache, cacheindex = {}
local ymin, ymax, xmin, ymax
local layers = {
    -- regular icons
    [pfQuestConfig.path .. "\\img\\available"]         = 1,
    [pfQuestConfig.path .. "\\img\\available_c"]       = 2,
    [pfQuestConfig.path .. "\\img\\complete"]          = 3,
    [pfQuestConfig.path .. "\\img\\complete_c"]        = 4,
    [pfQuestConfig.path .. "\\img\\startendstart"]     = 5,
    [pfQuestConfig.path .. "\\img\\icon_vendor"]       = 5,
    [pfQuestConfig.path .. "\\img\\fav"]               = 6,

    -- cluster textures
    [pfQuestConfig.path .. "\\img\\cluster_item"]      = 9,
    [pfQuestConfig.path .. "\\img\\cluster_mob"]       = 9,
    [pfQuestConfig.path .. "\\img\\cluster_misc"]      = 9,
    [pfQuestConfig.path .. "\\img\\cluster_mob_mono"]  = 9,
    [pfQuestConfig.path .. "\\img\\cluster_item_mono"] = 9,
    [pfQuestConfig.path .. "\\img\\cluster_misc_mono"] = 9,
}

local function GetLayerByTexture(tex)
    if layers[tex] then return layers[tex] else return 1 end
end
local function getcluster(tbl, name)
    local count = 0
    best.index, best.neighbors = 1, 0
    cacheindex = string.format("%s:%s", name, table.getn(tbl))

    -- calculate new cluster if nothing is cached
    if not cache[cacheindex] then
        for index, data in pairs(tbl) do
            -- precalculate the limits, and compare directly.
            -- This way is much faster than the math.abs function.
            xmin, xmax = data[1] - 5, data[1] + 5
            ymin, ymax = data[2] - 5, data[2] + 5
            neighbors = 0
            count = count + 1

            for _, compare in pairs(tbl) do
                if compare[1] > xmin and compare[1] < xmax and compare[2] > ymin and compare[2] < ymax then
                    neighbors = neighbors + 1
                end
            end

            if neighbors > best.neighbors then
                best.neighbors = neighbors
                best.index = index
            end
        end

        cache[cacheindex] = { tbl[best.index][1] + .001, tbl[best.index][2] + .001, count }
    end

    return cache[cacheindex][1], cache[cacheindex][2], cache[cacheindex][3]
end

local unifiedcache = {}
local similar_nodes = {}
function PFEXQuestHelper.AddMapNode(id, ispfDB)
    local meta = { ["addon"] = "PFEX" }
    local maps = maps or {}
    local quests = pfDB["quests"]["data"]
    meta["questid"] = id
    meta["quest"] = pfDB.quests.loc[id] and pfDB.quests.loc[id].T
    if meta["quest"] then
        meta["quest"] = meta["quest"] .. " (" .. id .. ")"
    end
    if not quests[id] then return meta["quest"] end
    meta["qlvl"] = quests[id]["lvl"]
    meta["qmin"] = quests[id]["min"]
    if meta.quest then
        unifiedcache[meta.quest] = {}
    end


    -- search quest-starter
    if quests[id]["start"] then
        -- units
        if quests[id]["start"]["U"] then
            for _, unit in pairs(quests[id]["start"]["U"]) do
                meta["QTYPE"] = "NPC_START"
                meta["layer"] = meta["layer"] or 4
                meta["texture"] = pfQuestConfig.path .. "\\img\\available_c"
                if ispfDB then
                    maps = pfDatabase:SearchMobID(unit, meta, maps, 0)
                else
                    maps = PFEXQuestHelper.SearchMobID(unit, meta, maps, 0)
                end
            end
        end

        -- objects
        if quests[id]["start"]["O"] then
            for _, object in pairs(quests[id]["start"]["O"]) do
                meta["QTYPE"] = "OBJECT_START"
                meta["texture"] = pfQuestConfig.path .. "\\img\\available_c"
                if ispfDB then
                    maps = pfDatabase:SearchObjectID(object, meta, maps, 0)
                else
                    maps = PFEXQuestHelper.SearchObjectID(object, meta, maps, 0)
                end
            end
        end
        -- items
        if quests[id]["start"]["I"] then
            for _, object in pairs(quests[id]["start"]["I"]) do
                meta["QTYPE"] = "ITEM_OBJECTIVE_LOOT"
                --meta["texture"] = pfQuestConfig.path .. "\\img\\available_c"
                if ispfDB then
                    local tempv = pfQuest_config.mindropchance
                    pfQuest_config.mindropchance = 0
                    maps = pfDatabase:SearchItemID(object, meta, maps, { ["U"] = true, ["I"] = true })
                    pfQuest_config.mindropchance = tempv
                else
                    maps = PFEXQuestHelper.SearchItemID(object, meta, maps, { ["U"] = true, ["I"] = true })
                end
            end
        end
    end

    if not ispfDB then
        -- search quest-ender
        if quests[id]["end"] then
            -- units
            if quests[id]["end"]["U"] then
                -- a quest can have a recorded ender but no recorded starter,
                -- so quests[id]["start"] may be nil here
                local startUnits = quests[id]["start"] and quests[id]["start"]["U"]
                for _, unit in pairs(quests[id]["end"]["U"]) do
                    if startUnits and table.contain(startUnits, unit) then
                        meta["texture"] = pfQuestConfig.path .. "\\img\\startendstart"
                    else
                        meta["texture"] = pfQuestConfig.path .. "\\img\\complete"
                    end

                    meta["QTYPE"] = "NPC_END"
                    if ispfDB then
                        maps = pfDatabase:SearchMobID(unit, meta, maps, 0)
                    else
                        maps = PFEXQuestHelper.SearchMobID(unit, meta, maps, 0)
                    end
                end
            end

            -- objects
            if quests[id]["end"]["O"] then
                -- same here: the ender can exist without a recorded starter
                local startObjects = quests[id]["start"] and quests[id]["start"]["O"]
                for _, object in pairs(quests[id]["end"]["O"]) do
                    if startObjects and table.contain(startObjects, object) then
                        meta["texture"] = pfQuestConfig.path .. "\\img\\startendstart"
                    else
                        meta["texture"] = pfQuestConfig.path .. "\\img\\complete"
                    end
                    meta["QTYPE"] = "OBJECT_END"
                    if ispfDB then
                        maps = pfDatabase:SearchObjectID(object, meta, maps, 0)
                    else
                        maps = PFEXQuestHelper.SearchObjectID(object, meta, maps, 0)
                    end
                end
            end
        end
    end
    if PFEXQuestHelper.nodes["PFEX"] then
        for map in pairs(PFEXQuestHelper.nodes["PFEX"]) do
            if meta.quest and unifiedcache[meta.quest] and unifiedcache[meta.quest][map] then
                for hash, data in pairs(unifiedcache[meta.quest][map]) do
                    meta            = data.meta
                    meta["title"]   = meta["quest"]
                    meta["cluster"] = true
                    meta["zone"]    = map

                    local icon      = pfQuest_config["clustermono"] == "1" and "_mono" or ""

                    if meta.item then
                        meta["x"], meta["y"], meta["priority"] = getcluster(data.coords, meta["quest"] .. hash .. map)
                        meta["texture"] = pfQuestConfig.path .. "\\img\\cluster_item" .. icon
                    elseif meta.spawntype and meta.spawntype == pfQuest_Loc["Unit"] and meta.spawn and not meta.itemreq then
                        meta["x"], meta["y"], meta["priority"] = getcluster(data.coords, meta["quest"] .. hash .. map)
                        meta["texture"] = pfQuestConfig.path .. "\\img\\cluster_mob" .. icon
                    else
                        meta["x"], meta["y"], meta["priority"] = getcluster(data.coords, meta["quest"] .. hash .. map)
                        meta["texture"] = pfQuestConfig.path .. "\\img\\cluster_misc" .. icon
                    end
                    if ispfDB then
                        pfMap:AddNode(meta)
                    else
                        PFEXQuestHelper.AddNode(meta)
                    end
                end
            end
        end
    end

    return meta["quest"]
end

function PFEXQuestHelper.UpdateNodes()
    local color = pfQuest_config["spawncolors"] == "1" and "spawn" or "title"
    local map = pfMap:GetMapID(GetCurrentMapContinent(), GetCurrentMapZone())
    local i = 1

    -- reset tracker
    pfQuest.tracker.Reset()

    -- reset route
    pfQuest.route:Reset()

    -- refresh all nodes
    for addon, _ in pairs(PFEXQuestHelper.nodes) do
        if PFEXQuestHelper.nodes[addon][map] then
            for coords, node in pairs(PFEXQuestHelper.nodes[addon][map]) do
                for title, info in pairs(node) do
                    if not PFEXQuestHelper.pins[i] then
                        PFEXQuestHelper.pins[i] = pfMap:BuildNode("pfEXMapPin" .. i, WorldMapButton)
                    end
                    pfMap:UpdateNode(PFEXQuestHelper.pins[i], { [title] = info }, color)
                    -- set position
                    local _, _, x, y = strfind(coords, "(.*)|(.*)")

                    -- populate quest list on map
                    for title, node in pairs(PFEXQuestHelper.pins[i].node) do
                        pfQuest.tracker.ButtonAdd(title, node)
                    end

                    x = x / 100 * WorldMapButton:GetWidth()
                    y = y / 100 * WorldMapButton:GetHeight()
                    PFEXQuestHelper.pins[i]:ClearAllPoints()
                    PFEXQuestHelper.pins[i]:SetPoint("CENTER", WorldMapButton, "TOPLEFT", x, -y)
                    PFEXQuestHelper.pins[i]:Hide()
                    i = i + 1
                end
            end
        end
    end



    -- hide remaining pins
    for j = i, table.getn(PFEXQuestHelper.pins) do
        if PFEXQuestHelper.pins[j] then PFEXQuestHelper.pins[j]:Hide() end
    end
end

function PFEXQuestHelper.AddNode(meta)
    if not meta then return end
    if not meta["zone"] then return end
    if not meta["title"] then return end

    meta["description"] = pfDatabase:BuildQuestDescription(meta)

    local addon = meta["addon"] or "PFEX"
    local map = meta["zone"]
    local coords = meta["x"] .. "|" .. meta["y"]
    local title = meta["title"]
    local layer = GetLayerByTexture(meta["texture"])
    local spawn = meta["spawn"]
    local item = meta["item"]

    local sindex = string.format("%s:%s:%s:%s:%s:%s",
        (addon or ""), (map or ""), (coords or ""), (title or ""), (layer or ""), (spawn or ""), (item or ""))

    -- use prioritized clusters
    if layer >= 9 and meta["priority"] then
        layer = layer + (10 - min(meta["priority"], 10))
    end

    if not PFEXQuestHelper.nodes[addon] then PFEXQuestHelper.nodes[addon] = {} end
    if not PFEXQuestHelper.nodes[addon][map] then PFEXQuestHelper.nodes[addon][map] = {} end
    if not PFEXQuestHelper.nodes[addon][map][coords] then PFEXQuestHelper.nodes[addon][map][coords] = {} end

    -- skip early on existing nodes
    if PFEXQuestHelper.nodes[addon][map][coords][title] then
        if item and table.getn(PFEXQuestHelper.nodes[addon][map][coords][title].item) > 0 then
            -- check if item already exists
            for id, name in pairs(PFEXQuestHelper.nodes[addon][map][coords][title].item) do
                if name == item then return end
            end

            -- add new item and exit
            table.insert(PFEXQuestHelper.nodes[addon][map][coords][title].item, item)
            return
        end

        if PFEXQuestHelper.nodes[addon][map][coords][title] and PFEXQuestHelper.nodes[addon][map][coords][title].layer and layer and
            PFEXQuestHelper.nodes[addon][map][coords][title].layer >= layer then
            -- identical node already exists, exit here
            return
        end
    end

    -- create new combined data node from given meta data
    if not similar_nodes[sindex] then
        similar_nodes[sindex] = {}
        for key, val in pairs(meta) do similar_nodes[sindex][key] = val end
        similar_nodes[sindex].item = { [1] = item }
    end

    -- set current node to combined node
    PFEXQuestHelper.nodes[addon][map][coords][title] = similar_nodes[sindex]

    -- add node to unified cluster cache
    if not meta["cluster"] and not meta["texture"] then
        local node_index = meta.item or meta.spawn or UNKNOWN
        local x, y = tonumber(meta.x), tonumber(meta.y)

        -- create prerequisite table structure
        unifiedcache[title] = unifiedcache[title] or {}
        unifiedcache[title][map] = unifiedcache[title][map] or {}

        if not unifiedcache[title][map][node_index] then
            -- create new unified node from given meta data
            local unified_meta = {}
            for key, val in pairs(meta) do unified_meta[key] = val end

            -- save node to unified cache
            unifiedcache[title][map][node_index] = { meta = unified_meta, coords = {} }
        end

        -- append new coords to unified cache unified cache
        table.insert(unifiedcache[title][map][node_index].coords, { x, y })
    end
end

function PFEXQuestHelper.SearchMobID(id, meta, maps, prio)
    if not units[id] or not units[id]["coords"] then return maps end
    local maps = maps or {}
    local prio = prio or 1
    for _, data in pairs(units[id]["coords"]) do
        local x, y, zone, respawn = unpack(data)

        if zone > 0 then
            -- add all gathered data
            meta              = meta or {}
            meta["spawn"]     = pfDB.units.loc[id]
            meta["spawnid"]   = id

            meta["title"]     = meta["quest"] or meta["item"] or meta["spawn"]
            meta["zone"]      = zone
            meta["x"]         = x
            meta["y"]         = y

            meta["level"]     = units[id]["lvl"] or UNKNOWN
            meta["spawntype"] = pfQuest_Loc["Unit"]
            meta["respawn"]   = respawn > 0 and SecondsToTime(respawn)

            maps[zone]        = maps[zone] and maps[zone] + prio or prio
            PFEXQuestHelper.AddNode(meta)
        end
    end
    return maps
end

function PFEXQuestHelper.SearchObjectID(id, meta, maps, prio)
    if not objects[id] or not objects[id]["coords"] then return maps end

    local skill, caption = pfDatabase:SearchObjectSkill(id)
    local maps = maps or {}
    local prio = prio or 1

    for _, data in pairs(objects[id]["coords"]) do
        local x, y, zone, respawn = unpack(data)

        if zone > 0 then
            -- add all gathered data
            meta              = meta or {}
            meta["spawn"]     = pfDB.objects.loc[id]
            meta["spawnid"]   = id

            meta["title"]     = meta["quest"] or meta["item"] or meta["spawn"]
            meta["zone"]      = zone
            meta["x"]         = x
            meta["y"]         = y

            meta["level"]     = skill and string.format("%s [%s]", skill, caption) or nil
            meta["spawntype"] = pfQuest_Loc["Object"]
            meta["respawn"]   = respawn and SecondsToTime(respawn)

            maps[zone]        = maps[zone] and maps[zone] + prio or prio
            PFEXQuestHelper.AddNode(meta)
        end
    end

    return maps
end

function PFEXQuestHelper.SearchItemID(id, meta, maps, allowedTypes)
    if not items[id] then return maps end

    local maps = maps or {}
    local meta = meta or {}

    meta["itemid"] = id
    meta["item"] = pfDB.items.loc[id]



    -- search unit drops
    if items[id]["U"] and ((not allowedTypes) or allowedTypes["U"]) then
        for unit, chance in pairs(items[id]["U"]) do
            if chance >= 0 then
                meta["texture"] = nil
                meta["droprate"] = chance
                meta["sellcount"] = nil
                maps = PFEXQuestHelper.SearchMobID(unit, meta, maps)
            end
        end
    end

    -- search object loot (veins, chests, ..)
    if items[id]["O"] and ((not allowedTypes) or allowedTypes["O"]) then
        for object, chance in pairs(items[id]["O"]) do
            if chance >= 0 and chance > 0 then
                meta["texture"] = nil
                meta["droprate"] = chance
                meta["sellcount"] = nil
                maps = PFEXQuestHelper.SearchObjectID(object, meta, maps)
            end
        end
    end

    -- search reference loot (objects, creatures)
    if items[id]["R"] then
        for ref, chance in pairs(items[id]["R"]) do
            if chance >= 0 and refloot[ref] then
                -- ref creatures
                if refloot[ref]["U"] and ((not allowedTypes) or allowedTypes["U"]) then
                    for unit in pairs(refloot[ref]["U"]) do
                        meta["texture"] = nil
                        meta["droprate"] = chance
                        meta["sellcount"] = nil
                        maps = PFEXQuestHelper.SearchMobID(unit, meta, maps)
                    end
                end

                -- ref objects
                if refloot[ref]["O"] and ((not allowedTypes) or allowedTypes["O"]) then
                    for object in pairs(refloot[ref]["O"]) do
                        meta["texture"] = nil
                        meta["droprate"] = chance
                        meta["sellcount"] = nil
                        maps = PFEXQuestHelper.SearchObjectID(object, meta, maps)
                    end
                end
            end
        end
    end

    -- search vendor goods
    if items[id]["V"] and ((not allowedTypes) or allowedTypes["V"]) then
        for unit, chance in pairs(items[id]["V"]) do
            meta["texture"] = pfQuestConfig.path .. "\\img\\icon_vendor"
            meta["droprate"] = nil
            meta["sellcount"] = chance
            maps = PFEXQuestHelper.SearchMobID(unit, meta, maps)
        end
    end

    return maps
end
```

## modules/QuestHelper/chainviewer.lua
```lua
-- 任务日志"任务链"功能：在每个已接取且有后续的任务行上显示链条按钮，
-- 点击后弹出该任务的后续环节查看窗口

local LINE_HEIGHT = 18
local INDENT = 16

-- ============================================================
-- 任务链查看窗口
-- ============================================================
-- 注意：部分客户端在插件加载阶段尚未创建QuestLogFrame，这里用UIParent兜底，
-- 首次显示时再通过AnchorToQuestLog重新挂靠
local frame = CreateFrame("Frame", "PFEXQuestChainFrame", QuestLogFrame or UIParent)
frame:Hide()
frame:SetWidth(300)
frame:SetFrameStrata("DIALOG")
frame:EnableMouse(1)
pfUI.api.CreateBackdrop(frame, nil, true, 0.75)

local function AnchorToQuestLog()
    if not QuestLogFrame then return end
    if frame:GetParent() ~= QuestLogFrame then
        frame:SetParent(QuestLogFrame)
    end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", QuestLogFrame, "TOPRIGHT", 2, 0)
    frame:SetPoint("BOTTOMLEFT", QuestLogFrame, "BOTTOMRIGHT", 2, 0)
end

if QuestLogFrame then
    AnchorToQuestLog()
else
    frame:SetPoint("LEFT", UIParent, "CENTER", 200, 0)
    frame:SetHeight(400)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080pfExtend: 加载时QuestLogFrame尚未创建，已延迟挂靠")
end

frame.title = frame:CreateFontString("Status", "LOW", "GameFontNormal")
frame.title:SetFontObject(GameFontWhite)
frame.title:SetPoint("TOP", frame, "TOP", 0, -8)
frame.title:SetJustifyH("LEFT")
frame.title:SetFont(pfUI.font_default, 13)
frame.title:SetWidth(260)

frame.close = CreateFrame("Button", "PFEXQuestChainFrameClose", frame)
frame.close:SetPoint("TOPRIGHT", -5, -5)
frame.close:SetHeight(20)
frame.close:SetWidth(20)
frame.close.texture = frame.close:CreateTexture("PFEXQuestChainFrameCloseTex")
frame.close.texture:SetTexture(pfExtend_Path .. "\\compat\\close")
frame.close.texture:ClearAllPoints()
frame.close.texture:SetVertexColor(1, .25, .25, 1)
frame.close.texture:SetPoint("TOPLEFT", frame.close, "TOPLEFT", 4, -4)
frame.close.texture:SetPoint("BOTTOMRIGHT", frame.close, "BOTTOMRIGHT", -4, 4)
frame.close:SetScript("OnClick", function()
    this:GetParent():Hide()
end)
pfUI.api.SkinButton(frame.close, 1, .5, .5)

frame.scroll = pfUI.api.CreateScrollFrame("PFEXQuestChainFrameScroll", frame)
frame.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -30)
frame.scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
frame.scroll:Show()

frame.content = pfUI.api.CreateScrollChild("PFEXQuestChainFrameScrollChild", frame.scroll)
frame.content:SetWidth(260)
frame.content:SetHeight(1)

-- 行池
local chainRows = {}

local function GetChainRow(index)
    if chainRows[index] then return chainRows[index] end

    local row = CreateFrame("Button", nil, frame.content)
    row:SetHeight(LINE_HEIGHT)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -(index - 1) * LINE_HEIGHT)
    row:SetPoint("TOPRIGHT", frame.content, "TOPRIGHT", 0, -(index - 1) * LINE_HEIGHT)

    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetAllPoints()
    row.hl:SetTexture(1, 1, 1, .05)
    row.hl:Hide()

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetFont(pfUI.font_default, tonumber(pfUI_config.global.font_size) or 12)
    row.text:SetPoint("LEFT", 0, 0)
    row.text:SetJustifyH("LEFT")

    -- 单击：打开世界地图并定位；Shift+单击：插入任务链接；右键：任务详情窗口
    row:SetScript("OnClick", function()
        local questid = row.questid
        if not questid then return end
        if arg1 == "RightButton" then
            PFEXQuestHelper.ShowQuestDetail(questid)
            return
        end
        if IsShiftKeyDown() then
            pfExtendCompat.InsertQuestLink(questid)
            return
        end
        local zones = PfExtend_Database["QuestHelper"]["QuestZoneData"][questid]
        if zones and zones[1] then
            PFEXQuestHelper.expandToId[questid] = true
            PFEXQuestHelper.cacheKey = nil -- 强制重建以使展开生效
            if not WorldMapFrame:IsShown() then ToggleWorldMap() end
            pfMap:SetMapByID(zones[1])
            PFEXQuestHelper.Browser:Show()
            PFEXQuestHelper.MapToggleButton:Hide()
            -- 若SetMapByID未触发重建（区域未变），手动触发一次
            PFEXQuestHelper.OnMapChange()
        end
    end)
    row:SetScript("OnEnter", function()
        row.hl:Show()
        if row.questid then
            pfDatabase:ShowExtendedTooltip(row.questid, GameTooltip, row, "ANCHOR_RIGHT", 0, 0)
        end
    end)
    row:SetScript("OnLeave", function()
        row.hl:Hide()
        GameTooltip:Hide()
    end)

    chainRows[index] = row
    return row
end

-- 先序遍历，把树扁平化为带缩进层级的列表
local function FlattenTree(nodes, level, out)
    for _, node in ipairs(nodes) do
        table.insert(out, { data = node, level = level })
        if node.children then
            FlattenTree(node.children, level + 1, out)
        end
    end
end

function frame:ShowChain(questid)
    if not questid then return end
    AnchorToQuestLog()
    PFEXQuestHelper.GetPlayerData()

    local name = pfDB["quests"]["loc"][questid] and pfDB["quests"]["loc"][questid]["T"] or "?"
    self.title:SetText("|cff33ffcc" .. pfExtend_Loc["QuestHelper_ChainTitle"] .. "|r " .. name)

    local tree = PFEXQuestHelper.QuestChainBuilder({ questid })
    local list = {}
    FlattenTree(tree, 0, list)

    for i, entry in ipairs(list) do
        local row = GetChainRow(i)
        row.questid = entry.data.id
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", 4 + entry.level * INDENT, 0)
        row.text:SetText(PFEXQuestHelper.FormatQuestText(entry.data.flag, entry.data.id))
        row:Show()
    end
    for j = table.getn(list) + 1, table.getn(chainRows) do
        chainRows[j]:Hide()
    end

    if table.getn(list) == 0 then
        local row = GetChainRow(1)
        row.questid = nil
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", 4, 0)
        row.text:SetText("|cff9d9d9d" .. pfExtend_Loc["QuestHelper_ChainEmpty"] .. "|r")
        row:Show()
    end

    self.content:SetHeight(math.max(table.getn(list) * LINE_HEIGHT, self:GetHeight() - 40))
    self.scroll:SetVerticalScroll(0)
    self:Show()
end

-- ============================================================
-- 任务日志行内按钮
-- ============================================================
local chainButtons = {}

local function GetChainButton(rowButton)
    if not rowButton then return nil end
    if chainButtons[rowButton] then return chainButtons[rowButton] end

    local btn = CreateFrame("Button", nil, rowButton)
    btn:SetWidth(14)
    btn:SetHeight(14)
    btn:SetPoint("RIGHT", rowButton, "RIGHT", -2, 0)
    btn:SetFrameLevel(rowButton:GetFrameLevel() + 2)

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
    btn.icon:SetTexture(pfExtend_Path .. "\\compat\\track")
    btn.icon:SetVertexColor(1, .84, 0)

    btn:SetScript("OnClick", function()
        if btn.questid then
            frame:ShowChain(btn.questid)
        end
    end)
    btn:SetScript("OnEnter", function()
        btn.icon:SetVertexColor(1, 1, 1)
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:SetText(pfExtend_Loc["QuestHelper_ChainTip"], 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        btn.icon:SetVertexColor(1, .84, 0)
        GameTooltip:Hide()
    end)
    btn:Hide()

    chainButtons[rowButton] = btn
    return btn
end

-- 刷新所有可见行的链条按钮
local function UpdateChainButtons()
    local enabled = PfExtend_Global.ReadSetting("QuestHelper", "enable") and
        PfExtend_Global.ReadSetting("QuestHelper", "questlogChain")
    local questAfter = PfExtend_Database["QuestHelper"] and
        PfExtend_Database["QuestHelper"]["QuestAfter"]

    local function UpdateRow(rowButton, qlogid)
        local btn = GetChainButton(rowButton)
        if not btn then return end

        local questid
        if qlogid then
            local title, _, _, header = pfExtendCompat.GetQuestLogTitle(qlogid)
            if title and not header then
                local ids = pfDatabase:GetQuestIDs(qlogid)
                questid = ids and ids[1] and tonumber(ids[1])
            end
        end

        if enabled and questid and questAfter and questAfter[questid] and
            table.getn(questAfter[questid]) > 0 then
            btn.questid = questid
            btn:Show()
        else
            btn:Hide()
        end
    end

    if pfExtendCompat.client >= 30300 then
        -- wotlk: 3.3 后任务日志行结构改变
        for _, rowButton in pairs(QuestLogScrollFrame.buttons) do
            UpdateRow(rowButton, rowButton:GetID())
        end
    else
        -- vanilla/tbc
        local offset = FauxScrollFrame_GetOffset(QuestLogListScrollFrame)
        for i = 1, QUESTS_DISPLAYED do
            UpdateRow(getglobal("QuestLogTitle" .. i), i + offset)
        end
    end
end

-- hook QuestLog_Update（pfQuest也hook了它，此处在其之后执行）
local pfExHook_QuestLog_Update = QuestLog_Update
QuestLog_Update = function()
    pfExHook_QuestLog_Update()
    UpdateChainButtons()
end
```

## modules/QuestHelper/config.lua
```lua
PfExtend_Config["QuestHelper"] = {}
PfExtend_Config_Index["QuestHelper"] = { "enable", "updateData","hideRace","hideClass","hideSkill","hideEvent","questlogChain","showRewards" }
PfExtend_Config_Template["QuestHelper"] = {
    ["enable"] = true,
    ["updateData"] = function()
        return {
            text = pfExtend_Loc["Btn_updateData"],
            func = function()
                if PFEXQuestHelper.UpdateDatabase() then
                    return pfExtend_Loc["Btn_updateSuccess"]
                else
                    return pfExtend_Loc["Btn_updateFailed"]
                end
            end
        }
    end,
    ["hideRace"] = true,
    ["hideClass"] = true,
    ["hideSkill"] = true,
    ["hideEvent"] = false,
    ["questlogChain"] = true,
    ["showRewards"] = true,

}
```

## modules/QuestHelper/detailviewer.lua
```lua
-- 任务详情查看窗口：右键点击任务(任务助手浏览器/任务链窗口)后打开，
-- 显示任务目标、描述文本与奖励(经验/金钱/物品图标)
-- 文本数据来自 pfDB.quests.loc (T标题/O目标/D描述)，奖励来自 PfExtend_QuestRewards

local compat = pfExtendCompat

local ICON_SIZE = 30
local ROW_HEIGHT = 36
local CONTENT_WIDTH = 300
local GOLD = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local GRAY = { 0.75, 0.75, 0.75 }
local GREEN = { 0.25, 1, 0.25 }

-- ============================================================
-- 窗口框架
-- ============================================================
local frame = CreateFrame("Frame", "PFEXQuestDetailFrame", UIParent)
frame:Hide()
frame:SetWidth(340)
frame:SetHeight(480)
frame:SetPoint("CENTER", 0, 0)
frame:SetFrameStrata("FULLSCREEN_DIALOG")
frame:SetToplevel(true)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
pfUI.api.CreateBackdrop(frame, nil, true, 0.85)
table.insert(UISpecialFrames, "PFEXQuestDetailFrame") -- Esc关闭

frame:SetScript("OnMouseDown", function() this:StartMoving() end)
frame:SetScript("OnMouseUp", function() this:StopMovingOrSizing() end)

frame.title = frame:CreateFontString("Status", "LOW", "GameFontNormal")
frame.title:SetFontObject(GameFontWhite)
frame.title:SetPoint("TOP", frame, "TOP", 0, -10)
frame.title:SetJustifyH("LEFT")
frame.title:SetFont(pfUI.font_default, 15)
frame.title:SetWidth(280)

frame.close = CreateFrame("Button", "PFEXQuestDetailFrameClose", frame)
frame.close:SetPoint("TOPRIGHT", -5, -5)
frame.close:SetHeight(20)
frame.close:SetWidth(20)
frame.close.texture = frame.close:CreateTexture("PFEXQuestDetailFrameCloseTex")
frame.close.texture:SetTexture(pfExtend_Path .. "\\compat\\close")
frame.close.texture:ClearAllPoints()
frame.close.texture:SetVertexColor(1, .25, .25, 1)
frame.close.texture:SetPoint("TOPLEFT", frame.close, "TOPLEFT", 4, -4)
frame.close.texture:SetPoint("BOTTOMRIGHT", frame.close, "BOTTOMRIGHT", -4, 4)
frame.close:SetScript("OnClick", function()
    this:GetParent():Hide()
end)
pfUI.api.SkinButton(frame.close, 1, .5, .5)

frame.scroll = pfUI.api.CreateScrollFrame("PFEXQuestDetailFrameScroll", frame)
frame.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -36)
frame.scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
frame.scroll:Show()

frame.content = pfUI.api.CreateScrollChild("PFEXQuestDetailFrameScrollChild", frame.scroll)
frame.content:SetWidth(CONTENT_WIDTH)
frame.content:SetHeight(1)

-- ============================================================
-- 控件池 (文本行 / 物品图标行)
-- ============================================================
local textPool = {}
local iconPool = {}

local function GetTextRow(index)
    if textPool[index] then return textPool[index] end
    local fs = frame.content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(pfUI.font_default, tonumber(pfUI_config.global.font_size) or 12)
    fs:SetWidth(CONTENT_WIDTH)
    fs:SetJustifyH("LEFT")
    textPool[index] = fs
    return fs
end

local function GetIconRow(index)
    if iconPool[index] then return iconPool[index] end
    local row = CreateFrame("Button", nil, frame.content)
    row:SetHeight(ROW_HEIGHT)
    row:SetWidth(CONTENT_WIDTH)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(0, 0, 0, 0.4)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetWidth(ICON_SIZE)
    row.icon:SetHeight(ICON_SIZE)
    row.icon:SetPoint("LEFT", row, "LEFT", 3, 0)

    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 0, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetFont(pfUI.font_default, tonumber(pfUI_config.global.font_size) or 12)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    row.name:SetWidth(CONTENT_WIDTH - ICON_SIZE - 14)
    row.name:SetJustifyH("LEFT")

    row:SetScript("OnEnter", function()
        row.bg:SetTexture(1, 1, 1, 0.08)
        if not row.itemid then return end
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        if GetItemInfo(row.itemid) then
            -- 仅对已缓存物品使用超链接, 避免1.12客户端查询未缓存物品掉线
            GameTooltip:SetHyperlink("item:" .. row.itemid .. compat.itemsuffix)
        else
            GameTooltip:SetText(row.itemname or ("item:" .. row.itemid))
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        row.bg:SetTexture(0, 0, 0, 0.4)
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function()
        -- Shift+点击: 物品链接插入聊天框
        if IsShiftKeyDown() and row.itemid and ChatFrameEditBox:IsShown() then
            local name, link = GetItemInfo(row.itemid)
            if link then ChatFrameEditBox:Insert(link) end
        end
    end)

    iconPool[index] = row
    return row
end

local function HideAll()
    for _, fs in pairs(textPool) do fs:Hide() end
    for _, row in pairs(iconPool) do row:Hide() end
end

-- ============================================================
-- 数据辅助
-- ============================================================
-- 任务文本占位符替换: $B换行 $N玩家名 $C职业 $R种族
local function QuestText(text)
    if not text then return nil end
    text = string.gsub(text, "%$B", "\n")
    text = string.gsub(text, "%$N", UnitName("player") or "")
    text = string.gsub(text, "%$C", UnitClass("player") or "")
    text = string.gsub(text, "%$R", UnitRace("player") or "")
    return text
end

-- 任务在任务日志中的目标进度 (不在日志中返回nil)
local function GetLeaderBoard(questid)
    for i = 1, GetNumQuestLogEntries() do
        local title, _, _, isHeader = pfExtendCompat.GetQuestLogTitle(i)
        if title and not isHeader then
            local ids = pfDatabase:GetQuestIDs(i)
            for _, id in ipairs(ids or {}) do
                if tonumber(id) == questid then
                    local lines = {}
                    for j = 1, GetNumQuestLeaderBoards(i) do
                        local text, _, finished = GetQuestLogLeaderBoard(j, i)
                        if text then
                            table.insert(lines, { text = text, finished = finished })
                        end
                    end
                    return lines
                end
            end
        end
    end
    return nil
end

-- 任务等级着色 (失败时白色)
local function LevelColor(level)
    if level and GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and c then return c.r, c.g, c.b end
    end
    return 1, 1, 1
end

-- ============================================================
-- 内容构建
-- ============================================================
local ti, ii, y -- 文本池/图标池索引与当前纵坐标

local function AddText(text, color, indent, spacing)
    ti = ti + 1
    local fs = GetTextRow(ti)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", frame.content, "TOPLEFT", indent or 0, -y)
    fs:SetText(text)
    fs:SetTextColor(unpack(color or WHITE))
    fs:Show()
    y = y + fs:GetHeight() + (spacing or 6)
    return fs
end

local function AddIconRow(entry)
    local itemid, count
    if type(entry) == "table" then
        itemid, count = entry[1], entry[2]
    else
        itemid, count = entry, 1
    end
    ii = ii + 1
    local row = GetIconRow(ii)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -y)
    row.itemid = itemid

    local name, _, quality, _, _, _, _, _, texture = GetItemInfo(itemid)
    name = name or (pfDB.items.loc[itemid] or ("item:" .. itemid))
    row.itemname = name
    row.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    if count and count > 1 then
        row.count:SetText(count)
    else
        row.count:SetText("")
    end
    if quality and ITEM_QUALITY_COLORS[quality] then
        local c = ITEM_QUALITY_COLORS[quality]
        row.name:SetTextColor(c.r, c.g, c.b)
    else
        row.name:SetTextColor(1, 1, 1)
    end
    row.name:SetText(name)
    row:Show()
    y = y + ROW_HEIGHT + 2
end

local function FormatMoneyText(copper)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(compat.mod(copper, 10000) / 100)
    local cop = compat.mod(copper, 100)
    local parts = {}
    if gold > 0 then table.insert(parts, gold .. pfExtend_Loc["QuestHelper_Gold"]) end
    if silver > 0 then table.insert(parts, silver .. pfExtend_Loc["QuestHelper_Silver"]) end
    if cop > 0 then table.insert(parts, cop .. pfExtend_Loc["QuestHelper_Copper"]) end
    return table.concat(parts, " ")
end

local function BuildContent(questid)
    ti, ii, y = 0, 0, 4
    HideAll()

    local loc = pfDB["quests"]["loc"] and pfDB["quests"]["loc"][questid]
    local data = pfDB["quests"]["data"] and pfDB["quests"]["data"][questid]
    local rewards = PfExtend_QuestRewards and PfExtend_QuestRewards[questid]

    -- 标题 (含等级, 按难度着色)
    local title = (loc and loc.T) or ("quest:" .. questid)
    frame.title:SetText(title)
    if data and data.lvl then
        local r, g, b = LevelColor(data.lvl)
        frame.title:SetTextColor(r, g, b)
        frame.title:SetText("|cffffffff[" .. data.lvl .. "]|r " .. title)
    else
        frame.title:SetTextColor(1, 1, 1)
    end

    -- 目标 (O文本)
    local objective = QuestText(loc and loc.O)
    if objective then
        AddText(objective, WHITE)
    end

    -- 目标进度 (仅任务日志中的任务)
    local boards = GetLeaderBoard(questid)
    if boards then
        for _, line in ipairs(boards) do
            AddText(line.text, line.finished and GREEN or GRAY, 8, 2)
        end
        y = y + 4
    end

    -- 描述 (D文本)
    local desc = QuestText(loc and loc.D)
    if desc then
        AddText(pfExtend_Loc["QuestHelper_DetailDesc"], GOLD, 0, 4)
        AddText(desc, GRAY)
    end

    -- 奖励
    if rewards then
        AddText(pfExtend_Loc["QuestHelper_DetailRewards"], GOLD, 0, 4)
        if rewards.xp and rewards.xp > 0 then
            AddText(string.format(pfExtend_Loc["QuestHelper_RewardXP"], rewards.xp), WHITE, 8, 2)
        end
        if rewards.mml and rewards.mml > 0 then
            AddText(string.format(pfExtend_Loc["QuestHelper_RewardMoney"],
                FormatMoneyText(rewards.mml)), WHITE, 8, 2)
        end
        if rewards.reward then
            AddText(pfExtend_Loc["QuestHelper_RewardYouGet"], WHITE, 8, 2)
            for _, entry in ipairs(rewards.reward) do
                AddIconRow(entry)
            end
        end
        if rewards.choice then
            AddText(pfExtend_Loc["QuestHelper_RewardChoice"], WHITE, 8, 2)
            for _, entry in ipairs(rewards.choice) do
                AddIconRow(entry)
            end
        end
    end

    frame.content:SetHeight(math.max(y, 1))
    frame.scroll:SetVerticalScroll(0)
end

function PFEXQuestHelper.ShowQuestDetail(questid)
    if not questid then return end
    if not pfDB or not pfDB["quests"] then return end
    BuildContent(questid)
    frame:Show()
end
```

## modules/QuestHelper/main.lua
```lua
PFEXQuestHelper = {
    PANEL_WIDTH = 250,     -- 侧边面板宽度
    BUTTON_SIZE = 32,      -- 按钮大小
    BUTTON_OFFSET_X = -40, -- 按钮相对于地图右上角的X偏移
    BUTTON_OFFSET_Y = -25, -- 按钮相对于地图右上角的Y偏移
    panel = nil,
    mapButton = nil,
    isPanelOpen = false,
    TreeData = {},
    plevel = nil,
    pclass = nil,
    prace = nil,
    pfaction = nil,
    expandToId = nil,
    zone = nil,
    cacheKey = nil,      -- 上次构建TreeData时的缓存键
    skillsVersion = 0    -- 专业技能变动计数（用于缓存失效）
}




local items, units, objects, quests, zones, refloot, itemreq, areatrigger, professions
PFEXQuestHelper.Reload = function()
    items = pfDB["items"]["data"]
    units = pfDB["units"]["data"]
    objects = pfDB["objects"]["data"]
    quests = pfDB["quests"]["data"]
    zones = pfDB["zones"]["data"]
    refloot = pfDB["refloot"]["data"]
    itemreq = pfDB["quests-itemreq"]["data"]
    areatrigger = pfDB["areatrigger"]["data"]
    professions = pfDB["professions"]["loc"]
    if PfExtend_Database["QuestHelper"] == nil then
        PfExtend_Database["QuestHelper"] = {
            ["QuestZoneData"] = {},
            ["ZoneQuestData"] = {},
            ["QuestAfter"] = {},
            ["updated"] = false,
            ["version"] = nil,
        };
    end
    if PfExtend_Database["QuestHelper"]["QuestAfter"] == nil then
        PfExtend_Database["QuestHelper"]["QuestAfter"] = {}
    end
end

PFEXQuestHelper.Reload()

PFEXQuestHelper.GetPlayerData = function()
    PFEXQuestHelper.plevel = UnitLevel("player")
    local pfaction = UnitFactionGroup("player")
    if pfaction == "Horde" then
        PFEXQuestHelper.pfaction = "H"
    elseif pfaction == "Alliance" then
        PFEXQuestHelper.pfaction = "A"
    else
        PFEXQuestHelper.pfaction = "GM"
    end
    local _, race = UnitRace("player")
    PFEXQuestHelper.prace = pfDatabase:GetBitByRace(race)
    local _, class = UnitClass("player")
    PFEXQuestHelper.pclass = pfDatabase:GetBitByClass(class)
end

PFEXQuestHelper.FindPreUndo = function(id)
    if quests[id]["pre"] then
        local one_complete = nil
        local level = 0
        local thislevel = 0
        for _, prequest in pairs(quests[id]["pre"]) do
            thislevel = 1
            if not pfQuest_history[prequest] then
                local flag = PFEXQuestHelper.QuestFilter(prequest)
                thislevel = 2
                if not flag.WRONGRACE and not flag.WRONGCLASS then
                    thislevel = 3
                end
            end
            if thislevel > level then
                one_complete = prequest
                level = thislevel
            end
        end
        if one_complete and PfExtend_Database["QuestHelper"]["QuestZoneData"][one_complete] ~= {} then
            return one_complete, PfExtend_Database["QuestHelper"]["QuestZoneData"][one_complete][1]
        end
    end
end



PFEXQuestHelper.QuestFilter = function(id)
    local ret = {
        min = 999,             --最低等级
        lvl = 999,             --等级
        DOING = false,         --正在做的
        FINISHED = false,      --完成的
        AFTERFINISHED = false, --后续全部完成或无后续任务的
        UNKNOWN = false,       --数据损坏的或未知的
        HASPRE = false,        --有前置
        UNDOPRE = false,       --前置没做
        WRONGRACE = false,     --种族不对
        WRONGCLASS = false,    --职业不对
        WRONGSKILL = false,    --专业不对
        WRONGFACTION = false,  --阵营不对
        LOWLEVEL = false,      --等级不够
        EVENT = false,         --事件任务
        STARTUNIT = false,     --从生物接取
        STARTOBJECT = false,   --从实体单位接取
        STARTITEM = false,     --从物品接取
    }

    if not quests[id] then ret.UNKNOWN = true return ret end

    if quests[id]["lvl"] then ret.lvl = quests[id]["lvl"] end
    if quests[id]["min"] then ret.min = quests[id]["min"] end
    if pfQuest.questlog[id] then ret.DOING = true end
    if pfQuest_history[id] then ret.FINISHED = true end
    if not pfDB.quests.loc[id] or not pfDB.quests.loc[id].T then ret.UNKNOWN = true end
    if quests[id]["pre"] then
        ret.HASPRE = true
        local one_complete = nil
        for _, prequest in pairs(quests[id]["pre"]) do
            if pfQuest_history[prequest] then
                one_complete = true
            end
        end
        if not one_complete then ret.UNDOPRE = true end
    end
    if quests[id]["race"] and not (bit.band(quests[id]["race"], PFEXQuestHelper.prace) == PFEXQuestHelper.prace) then ret.WRONGRACE = true end
    if quests[id]["class"] and not (bit.band(quests[id]["class"], PFEXQuestHelper.pclass) == PFEXQuestHelper.pclass) then ret.WRONGCLASS = true end
    if quests[id]["skill"] and not pfDatabase:GetPlayerSkill(quests[id]["skill"]) then ret.WRONGSKILL = true end
    if quests[id]["min"] and quests[id]["min"] > PFEXQuestHelper.plevel then ret.LOWLEVEL = true end
    if quests[id]["event"] then ret.EVENT = true end
    if quests[id]["start"] then
        if quests[id]["start"]["U"] then
            for _, unit in pairs(quests[id]["start"]["U"]) do
                if units[unit] and units[unit]["fac"] and not strfind(units[unit]["fac"], PFEXQuestHelper.pfaction) then
                    ret.WRONGFACTION = true;
                end
            end
            ret.STARTUNIT = true;
        end
        if quests[id]["start"]["O"] then
            for _, object in pairs(quests[id]["start"]["O"]) do
                if objects[object] and objects[object]["fac"] and not strfind(objects[object]["fac"], PFEXQuestHelper.pfaction) then
                    ret.WRONGFACTION = true;
                end
            end
            ret.STARTOBJECT = true;
        end
        if quests[id]["start"]["I"] then
            ret.STARTITEM = true;
        end
    end
    return ret
end

-- 根据任务状态flag生成带颜色标签的显示文本（Browser与任务链窗口共用）
PFEXQuestHelper.FormatQuestText = function(flag, id)
    local color, tag

    if flag.UNKNOWN then
        return "|cff9d9d9dUnknown|r"
    elseif flag.FINISHED and not flag.AFTERFINISHED then
        color = "|cffffff2b"
        tag = pfExtend_Loc["QuestHelper_FLAG_Finished"]
    elseif flag.FINISHED and flag.AFTERFINISHED then
        color = "|cff5a5a5a"
        tag = pfExtend_Loc["QuestHelper_FLAG_Finished"]
    elseif flag.DOING then
        color = "|cff3eff2b"
        tag = pfExtend_Loc["QuestHelper_FLAG_Active"]
    elseif flag.WRONGRACE then
        color = "|cff5a5a5a"
        tag = pfExtend_Loc["QuestHelper_FLAG_Race"]
    elseif flag.WRONGCLASS then
        color = "|cff5a5a5a"
        tag = pfExtend_Loc["QuestHelper_FLAG_Class"]
    elseif flag.WRONGSKILL then
        color = "|cff5a5a5a"
        tag = pfExtend_Loc["QuestHelper_FLAG_Skill"]
    elseif flag.EVENT then
        color = "|cff2b3eff"
        tag = pfExtend_Loc["QuestHelper_FLAG_Event"]
    elseif flag.UNDOPRE then
        color = "|cffff2b2b"
        tag = pfExtend_Loc["QuestHelper_FLAG_Prereq"]
    elseif flag.LOWLEVEL then
        color = "|cffff2b2b"
        tag = pfExtend_Loc["QuestHelper_FLAG_High-Level"]
    elseif flag.STARTITEM then
        color = "|cffffff2b"
        tag = pfExtend_Loc["QuestHelper_FLAG_Hidden"]
    else
        color = "|cffffff2b"
        tag = pfExtend_Loc["QuestHelper_FLAG_Available"]
    end

    if pfDB["quests"]["loc"] and pfDB["quests"]["loc"][id] then
        return color .. tag .. "  " .. pfDB["quests"]["loc"][id]["T"]
    end
    return "|cff9d9d9dUnknown|r"
end

PFEXQuestHelper.ReadCoords = function(id, type)
    local ret = {};
    local data = {
        ["U"] = units,
        ["V"] = units,
        ["O"] = objects
    };

    if data[type][id] and data[type][id]["coords"] then
        for k, v in pairs(data[type][id]["coords"]) do
            table.insert(ret, v[3])
        end
    end
    return table.unique(ret)
end

PFEXQuestHelper.GetStartZones = function(id)
    local ret = {}
    if quests[id]["start"] then
        if quests[id]["start"]["U"] then
            for _, unit in pairs(quests[id]["start"]["U"]) do
                for _, v in ipairs(PFEXQuestHelper.ReadCoords(unit, "U")) do
                    table.insert(ret, v)
                end
            end
        end
        if quests[id]["start"]["O"] then
            for _, object in pairs(quests[id]["start"]["O"]) do
                for _, v in ipairs(PFEXQuestHelper.ReadCoords(object, "O")) do
                    table.insert(ret, v)
                end
            end
        end
        if quests[id]["start"]["I"] then
            for _, item in pairs(quests[id]["start"]["I"]) do --V,U,O,R
                if items[item] then
                    for lootType, lootSources in pairs(items[item]) do
                        if lootType == "R" then
                            for id, chance in pairs(lootSources) do
                                if refloot[id] then
                                    for refLootType, refLootSources in pairs(refloot[id]) do
                                        for refId, _ in pairs(refLootSources) do
                                            for _, v in ipairs(PFEXQuestHelper.ReadCoords(refId, refLootType)) do
                                                table.insert(ret, v)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                        if lootType == "V" or lootType == "U" or lootType == "O" then
                            for id, chance in pairs(lootSources) do
                                for _, v in ipairs(PFEXQuestHelper.ReadCoords(id, lootType)) do
                                    table.insert(ret, v)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return table.unique(ret)
end

PFEXQuestHelper.UpdateDatabase = function()
    if pfDB == nil or (pfDB["zones"]["data"] == nil and pfDB["quests"]["data"] == nil) then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080" .. pfExtend_Loc["Update_Error_Hint"]);
        return false;
    end

    for questId, data in pairs(quests) do
        local questInWhatZone = PFEXQuestHelper.GetStartZones(questId)
        local multiNum = table.getn(questInWhatZone);
        PfExtend_Database["QuestHelper"]["QuestZoneData"][questId] = questInWhatZone;
        for _, zone in pairs(questInWhatZone) do
            if PfExtend_Database["QuestHelper"]["ZoneQuestData"][zone] == nil then
                PfExtend_Database["QuestHelper"]["ZoneQuestData"][zone] = {}
            end
            PfExtend_Database["QuestHelper"]["ZoneQuestData"][zone][questId] = multiNum;
        end
        if PfExtend_Database["QuestHelper"]["QuestAfter"][questId] == nil then PfExtend_Database["QuestHelper"]["QuestAfter"][questId] = {} end
        if data["pre"] then
            for _, pre in pairs(data["pre"]) do
                if PfExtend_Database["QuestHelper"]["QuestAfter"][pre] == nil then PfExtend_Database["QuestHelper"]["QuestAfter"][pre] = {} end
                if not table.contain(PfExtend_Database["QuestHelper"]["QuestAfter"][pre], questId) then
                    table.insert(PfExtend_Database["QuestHelper"]["QuestAfter"][pre], questId)
                end
            end
        end
    end
    PfExtend_Database["QuestHelper"]["LootData"] = db;
    PfExtend_Database["QuestHelper"]["updated"] = true;
    PFEXQuestHelper.cacheKey = nil; -- 数据库重建后使缓存失效
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080" .. pfExtend_Loc["Update_Success_Hint"])
    return true;
end



PFEXQuestHelper.findZoneByLocation = function(location)
    if zones[location] then
        return zones[location][1]
    end
end
PFEXQuestHelper.findLocationByZone = function(Zone)
    local ret = {}
    for k, v in pairs(zones) do
        if v[1] == Zone then
            table.insert(ret, k)
        end
    end
    return table.unique(ret)
end


















local function MapToggleButtonOnClick()

end







PFEXQuestHelper.MapToggleButton = CreateFrame("Button", "PFEXQuestHelperMapToggleButton", WorldMapFrame,
    "UIPanelButtonTemplate")
PFEXQuestHelper.MapToggleButton:SetWidth(40)
PFEXQuestHelper.MapToggleButton:SetHeight(40)
PFEXQuestHelper.MapToggleButton:SetFont(STANDARD_TEXT_FONT, 24)
PFEXQuestHelper.MapToggleButton:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 0, 0)
PFEXQuestHelper.MapToggleButton:SetText("QH")
PFEXQuestHelper.MapToggleButton:Show()
PFEXQuestHelper.MapToggleButton:SetScript("OnClick", function()
    PFEXQuestHelper.Browser:Show()
    PFEXQuestHelper.MapToggleButton:Hide()
end)
pfUI.api.SkinButton("PFEXQuestHelperMapToggleButton")


function PFEXQuestHelper.QuestChainBuilder(questList)
    local QuestAfter = PfExtend_Database["QuestHelper"]["QuestAfter"]
    local processed = {}
    local roots = {}
    local hasParent = {}
    local hide = {
        class = PfExtend_Global.ReadSetting("QuestHelper", "hideClass"),
        race = PfExtend_Global.ReadSetting("QuestHelper", "hideRace"),
        skill = PfExtend_Global.ReadSetting("QuestHelper", "hideSkill"),
        event = PfExtend_Global.ReadSetting("QuestHelper", "hideEvent")
    }
    -- 第一遍：标记父节点
    local function MarkParents(id)
        if processed[id] then return end

        processed[id] = true

        local after = QuestAfter[id]
        if after then
            for _, nextId in ipairs(after) do
                hasParent[nextId] = true
                MarkParents(nextId)
            end
        end
    end

    for _, id in ipairs(questList) do
        MarkParents(id)
    end

    for _, id in ipairs(questList) do
        if not hasParent[id] then
            table.insert(roots, id)
        end
    end

    if table.countNum(roots) == 0 and table.countNum(questList) > 0 then
        table.insert(roots, questList[1])
    end

    wipe(processed)

    -- 构建树结构
    local function BuildNode(id)
        if processed[id] then
            return nil
        end

        processed[id] = true

        local node = {
            id = id,
            flag = PFEXQuestHelper.QuestFilter(id),
            children = {},
        }
        if node.flag.WRONGCLASS and hide.class then return nil end
        if node.flag.WRONGRACE and hide.race then return nil end
        if node.flag.WRONGSKILL and hide.skill then return nil end
        if node.flag.EVENT and hide.event then return nil end
        local after = QuestAfter[id]
        if after then
            for _, nextId in ipairs(after) do
                local child = BuildNode(nextId)
                if child then
                    table.insert(node.children, child)
                end
            end
        end

        return node
    end

    local result = {}
    for _, rootId in ipairs(roots) do
        wipe(processed)
        local tree = BuildNode(rootId)
        if tree then
            table.insert(result, tree)
        end
    end

    -- 自底向上计算 AFTERFINISHED
    local function CalculateAfterFinished(node)
        local allChildrenFinished = true
        local hasChildren = table.countNum(node.children) > 0

        for _, child in ipairs(node.children) do
            CalculateAfterFinished(child)
            if not child.flag.AFTERFINISHED then
                allChildrenFinished = false
            end
        end

        if not hasChildren then
            node.flag.AFTERFINISHED = node.flag.FINISHED or node.flag.WRONGSKILL or node.flag.WRONGCLASS or
                node.flag.WRONGRACE
        else
            node.flag.AFTERFINISHED = (node.flag.FINISHED or node.flag.WRONGSKILL or node.flag.WRONGCLASS or node.flag.WRONGRACE) and
                allChildrenFinished
        end
    end

    for _, tree in ipairs(result) do
        CalculateAfterFinished(tree)
    end

    -- 优先级位定义（从前到后，前面的优先级高，对应低位）
    local PRIORITY = {
        HAS_PRE     = 1,   -- 00000001  有前置（倒数第八）
        FINISHED    = 2,   -- 00000010  已完成（倒数第七）
        AFTER_FIN   = 4,   -- 00000100  后续全完成（倒数第六）
        EVENT       = 8,   -- 00001000  事件任务（倒数第五）
        WRONG_SKILL = 16,  -- 00010000  专业不对（倒数第四）
        WRONG_CLASS = 32,  -- 00100000  职业不对（倒数第三）
        WRONG_RACE  = 64,  -- 01000000  种族不对（倒数第二）
        UNKNOWN     = 128, -- 10000000  数据损坏（最后）
    }

    -- 计算优先级分数（位运算组合）
    local function GetPriorityScore(flag, hasPre)
        local score = 0

        if hasPre then
            score = bit.bor(score, PRIORITY.HAS_PRE)
        end
        if flag.FINISHED then
            score = bit.bor(score, PRIORITY.FINISHED)
        end
        if flag.AFTERFINISHED then
            score = bit.bor(score, PRIORITY.AFTER_FIN)
        end
        if flag.EVENT then
            score = bit.bor(score, PRIORITY.EVENT)
        end
        if flag.WRONGSKILL then
            score = bit.bor(score, PRIORITY.WRONG_SKILL)
        end
        if flag.WRONGCLASS then
            score = bit.bor(score, PRIORITY.WRONG_CLASS)
        end
        if flag.WRONGRACE then
            score = bit.bor(score, PRIORITY.WRONG_RACE)
        end
        if flag.UNKNOWN then
            score = bit.bor(score, PRIORITY.UNKNOWN)
        end

        return score
    end

    -- 对树进行层级排序
    local function SortTree(node, hasPre)
        -- 先递归排序子节点（子节点都有前置）
        for _, child in ipairs(node.children) do
            SortTree(child, true)
        end

        -- 对当前节点的子节点进行排序
        if table.countNum(node.children) > 1 then
            table.sort(node.children, function(a, b)
                local scoreA = GetPriorityScore(a.flag, true) -- 子节点都有前置
                local scoreB = GetPriorityScore(b.flag, true)

                -- 优先级不同，按优先级（分数小的在前）
                if scoreA ~= scoreB then
                    return scoreA < scoreB
                end

                -- 同优先级按等级从小到大
                local lvlA = a.flag.lvl or 999
                local lvlB = b.flag.lvl or 999
                return lvlA < lvlB
            end)
        end
    end

    -- 对所有树进行排序
    for _, tree in ipairs(result) do
        SortTree(tree, false)
    end

    -- 对根节点列表本身也进行排序（根节点没有前置）
    if table.countNum(result) > 1 then
        table.sort(result, function(a, b)
            local scoreA = GetPriorityScore(a.flag, false) -- 根节点无前置
            local scoreB = GetPriorityScore(b.flag, false)

            if scoreA ~= scoreB then
                return scoreA < scoreB
            end

            local lvlA = a.flag.lvl or 999
            local lvlB = b.flag.lvl or 999
            return lvlA < lvlB
        end)
    end

    return result
end

-- 任务日志指纹（接取/放弃任务会改变）
local function GetQuestLogFingerprint()
    local count, sum = 0, 0
    for id in pairs(pfQuest.questlog) do
        count = count + 1
        sum = sum + id
    end
    return count .. ":" .. sum
end

-- 已完成任务数量（完成任务只会增长）
local function GetHistoryCount()
    local count = 0
    for _ in pairs(pfQuest_history) do count = count + 1 end
    return count
end

-- 构建缓存键：任何影响列表结果的因素变动都会导致键变化
PFEXQuestHelper.BuildCacheKey = function(zone)
    return table.concat({
        zone or 0,
        PFEXQuestHelper.plevel or 0,
        PFEXQuestHelper.pfaction or "",
        PFEXQuestHelper.prace or 0,
        PFEXQuestHelper.pclass or 0,
        PFEXQuestHelper.skillsVersion,
        PfExtend_Database["QuestHelper"]["version"] or "",
        tostring(PfExtend_Global.ReadSetting("QuestHelper", "hideClass")),
        tostring(PfExtend_Global.ReadSetting("QuestHelper", "hideRace")),
        tostring(PfExtend_Global.ReadSetting("QuestHelper", "hideSkill")),
        tostring(PfExtend_Global.ReadSetting("QuestHelper", "hideEvent")),
        GetQuestLogFingerprint(),
        GetHistoryCount(),
    }, "|")
end

PFEXQuestHelper.OnMapChange = function()
    -- 面板未显示时不做任何构建（打开面板时OnShow会触发本函数）
    if not PFEXQuestHelper.Browser or not PFEXQuestHelper.Browser:IsShown() then return end
    PFEXQuestHelper.GetPlayerData()
    PFEXQuestHelper.zone = pfMap:GetMapID(GetCurrentMapContinent(), GetCurrentMapZone())

    -- 缓存键未变化则直接复用上次的树，避免重复构建
    local key = PFEXQuestHelper.BuildCacheKey(PFEXQuestHelper.zone)
    if PFEXQuestHelper.cacheKey == key and PFEXQuestHelper.TreeData then
        return
    end
    PFEXQuestHelper.cacheKey = key

    local questList = {}
    local q2z = PfExtend_Database["QuestHelper"]["QuestZoneData"]
    local z2q = PfExtend_Database["QuestHelper"]["ZoneQuestData"]
    if z2q[PFEXQuestHelper.zone] then
        for k, _ in pairs(z2q[PFEXQuestHelper.zone]) do
            table.insert(questList, k)
        end
    end
    local locations = PFEXQuestHelper.findLocationByZone(PFEXQuestHelper.zone)

    for _, location in pairs(locations) do
        if z2q[location] then
            for k, _ in pairs(z2q[location]) do
                table.insert(questList, k)
            end
        end
    end
    questList = table.unique(questList)
    PFEXQuestHelper.TreeData = PFEXQuestHelper.QuestChainBuilder(questList);
    PFEXQuestHelper.Browser:BuildTree(PFEXQuestHelper.TreeData)
end





local frame = CreateFrame("Frame")
PFEXQuestHelper.OnLoad = function()

end
local zone, last_zone

PFEXQuestHelper.OnEvent = function(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    if (event == "SKILL_LINES_CHANGED" or event == "CHAT_MSG_SKILL") then
        -- 专业技能变动会使缓存失效（下次打开地图时重建）
        -- 注意：即使模块当前被禁用也要计数，避免重新启用后用到过期缓存
        PFEXQuestHelper.skillsVersion = PFEXQuestHelper.skillsVersion + 1
        return
    end
    if not PfExtend_Global.ReadSetting("QuestHelper", "enable") then
        if PFEXQuestHelper.MapToggleButton then
            PFEXQuestHelper.MapToggleButton:Hide()
        end
        if PFEXQuestHelper.Browser then
            PFEXQuestHelper.Browser:Hide()
        end
        return
    else
        if PFEXQuestHelper.MapToggleButton:IsShown() and PFEXQuestHelper.Browser:IsShown() then
            PFEXQuestHelper.MapToggleButton:Hide()
        elseif not (PFEXQuestHelper.MapToggleButton:IsShown() or PFEXQuestHelper.Browser:IsShown()) then
            PFEXQuestHelper.MapToggleButton:Show()
        end
    end
    zone = GetCurrentMapZone()
    if (event == "PLAYER_ENTERING_WORLD") then
        PFEXQuestHelper.Reload()
        PFEXQuestHelper.GetPlayerData()
        local version = PfExtend_Config_Template["About"].Version().text
        version = version .. "|" .. tostring(GetAddOnMetadata("pfQuest-octo", "Version") or "nopack")
        if not PfExtend_Database["QuestHelper"]["updated"] or PfExtend_Database["QuestHelper"]["version"] ~= version then
            PFEXQuestHelper.UpdateDatabase();
            PfExtend_Database["QuestHelper"]["version"] = version
        end
    elseif (event == "WORLD_MAP_UPDATE" and last_zone ~= zone) then
        last_zone = zone;
        PFEXQuestHelper.OnMapChange()
    end
end
```

## modules/QuestHelper/rewards.lua
```lua
-- 任务奖励 tooltip 注入：在 pfQuest 的任务扩展 tooltip 之后追加
-- 经验 / 满级金钱 / 物品奖励信息
-- 数据来源：questGaindb/rewards_data.lua (PfExtend_QuestRewards)

local compat = pfExtendCompat

-- 金钱(铜) -> "x金 y银 z铜"
local function FormatMoney(copper)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(compat.mod(copper, 10000) / 100)
    local cop = compat.mod(copper, 100)
    local parts = {}
    if gold > 0 then table.insert(parts, gold .. pfExtend_Loc["QuestHelper_Gold"]) end
    if silver > 0 then table.insert(parts, silver .. pfExtend_Loc["QuestHelper_Silver"]) end
    if cop > 0 then table.insert(parts, cop .. pfExtend_Loc["QuestHelper_Copper"]) end
    return table.concat(parts, " ")
end

-- 物品ID -> 带品质颜色的物品链接文本 (复用ShowLoots的品质缓存与回退逻辑)
local function GetItemLinkText(itemid)
    local quality = PfExtend_Database["ShowLoots"]["itemQualityData"][itemid]
    if quality == nil then
        local _, _, iq = GetItemInfo(itemid)
        quality = iq
        if type(quality) == "number" then
            PfExtend_Database["ShowLoots"]["itemQualityData"][itemid] = quality
        end
    end
    local name = pfDB.items.loc[itemid] or ("item:" .. itemid)
    if type(quality) == "number" then
        local color = "|c" .. string.format("%02x%02x%02x%02x", 255,
            math.floor(ITEM_QUALITY_COLORS[quality].r * 255),
            math.floor(ITEM_QUALITY_COLORS[quality].g * 255),
            math.floor(ITEM_QUALITY_COLORS[quality].b * 255))
        return color .. "|Hitem:" .. itemid .. compat.itemsuffix .. "|h[" .. name .. "]|h|r"
    end
    return "[" .. name .. "]"
end

local function AddItemLines(tooltip, items, header)
    tooltip:AddLine(header, 1, 0.82, 0)
    for _, entry in ipairs(items) do
        local itemid, count
        if type(entry) == "table" then
            itemid, count = entry[1], entry[2]
        else
            itemid, count = entry, 1
        end
        local text = "  " .. GetItemLinkText(itemid)
        if count and count > 1 then
            text = text .. " |cff555555x" .. count .. "|r"
        end
        tooltip:AddLine(text)
    end
end

PFEXQuestHelper.AppendRewards = function(tooltip, questid)
    if not PfExtend_Global.ReadSetting("QuestHelper", "enable") then return end
    if not PfExtend_Global.ReadSetting("QuestHelper", "showRewards") then return end
    local data = PfExtend_QuestRewards and PfExtend_QuestRewards[questid]
    if not data then return end

    local added = false
    if data.xp and data.xp > 0 then
        tooltip:AddLine(" ", 0.55, 0.55, 0.55)
        tooltip:AddLine(string.format(pfExtend_Loc["QuestHelper_RewardXP"], data.xp), 1, 1, 1)
        added = true
    end
    if data.mml and data.mml > 0 then
        if not added then tooltip:AddLine(" ", 0.55, 0.55, 0.55) end
        tooltip:AddLine(string.format(pfExtend_Loc["QuestHelper_RewardMoney"], FormatMoney(data.mml)), 1, 1, 1)
        added = true
    end
    if data.reward then
        AddItemLines(tooltip, data.reward, pfExtend_Loc["QuestHelper_RewardItems"])
        added = true
    end
    if data.choice then
        AddItemLines(tooltip, data.choice, pfExtend_Loc["QuestHelper_RewardChoice"])
        added = true
    end
    if added then
        tooltip:Show() -- 追加行后触发布局重算
    end
end

-- hook pfQuest 的任务扩展 tooltip (QuestHelper浏览器/任务链窗口/pfQuest自身均走此函数)
local pfExHook_ShowExtendedTooltip = pfDatabase.ShowExtendedTooltip
pfDatabase.ShowExtendedTooltip = function(self, id, tooltip, parent, anchor, x, y)
    pfExHook_ShowExtendedTooltip(self, id, tooltip, parent, anchor, x, y)
    if tooltip and id then
        PFEXQuestHelper.AppendRewards(tooltip, id)
    end
end
```

## modules/QuestHelper/rewards_data.lua
```lua
-- pfExtend 任务奖励数据 (物品奖励/经验)
-- 数据来源: https://octowow.st/db/ (分类列表页批量抓取)
-- 生成时间: 2026-09-20 19:32:26
-- 任务数: 5891 (含固定奖励 1644, 含自选奖励 898, 含经验 5239)
-- 物品格式: 单数量写裸ID, 多数量写 { ID, 数量 }
PfExtend_QuestRewards = {
    [2] = { xp = 250 },
    [5] = { xp = 40 },
    [9] = { xp = 110, choice = { 3578, 1561 } },
    [10] = { xp = 440 },
    [11] = { xp = 850, choice = { 2249, 2238 } },
    [12] = { xp = 225 },
    [13] = { xp = 125 },
    [14] = { xp = 160, choice = { 1566, 1480, 12296 } },
    [16] = { reward = { 4536 } },
    [19] = { xp = 260, choice = { 1276, 6093 } },
    [20] = { xp = 170 },
    [22] = { xp = 225, reward = { { 724, 3 }, 2697 } },
    [23] = { xp = 200 },
    [24] = { xp = 220 },
    [25] = { xp = 200 },
    [26] = { xp = 10 },
    [27] = { xp = 10 },
    [28] = { xp = 90 },
    [29] = { xp = 90 },
    [30] = { xp = 90 },
    [31] = { xp = 120, reward = { 16608 } },
    [32] = { xp = 550 },
    [34] = { xp = 200, reward = { 2562 } },
    [35] = { xp = 400 },
    [36] = { xp = 400 },
    [37] = { xp = 200 },
    [38] = { xp = 147, reward = { { 733, 3 }, 728, 1479, 2225 } },
    [39] = { xp = 1100 },
    [40] = { xp = 100 },
    [45] = { xp = 400 },
    [46] = { xp = 850, choice = { 4840, 1158, 1008 } },
    [47] = { xp = 650, reward = { 1191 } },
    [48] = { xp = 380 },
    [49] = { xp = 470 },
    [50] = { xp = 470 },
    [51] = { xp = 470 },
    [52] = { xp = 650, reward = { { 858, 2 } } },
    [53] = { xp = 550, reward = { 744 } },
    [55] = { xp = 390, reward = { 7344 }, choice = { 2954, 2953, 1282 } },
    [56] = { xp = 150 },
    [57] = { xp = 210 },
    [58] = { xp = 250, choice = { 3604, 3605, 1729 } },
    [59] = { xp = 200, choice = { 1171, 2237 } },
    [60] = { xp = 450, reward = { { 1434, 5 } } },
    [61] = { xp = 800, choice = { { 1178, 15 }, { 1177, 5 }, { 2454, 2 } } },
    [62] = { xp = 450 },
    [63] = { xp = 140 },
    [64] = { xp = 225, reward = { { 4541, 10 }, { 1179, 10 } } },
    [65] = { xp = 140 },
    [66] = { xp = 25 },
    [67] = { xp = 120 },
    [68] = { xp = 170 },
    [69] = { xp = 55 },
    [70] = { xp = 170 },
    [71] = { xp = 200 },
    [72] = { xp = 25 },
    [74] = { xp = 120 },
    [75] = { xp = 120 },
    [76] = { xp = 850 },
    [77] = { xp = 440 },
    [78] = { xp = 55 },
    [79] = { xp = 25, reward = { 939 } },
    [80] = { xp = 25 },
    [81] = { xp = 440 },
    [82] = { xp = 320 },
    [83] = { xp = 800, reward = { 2575, 983 } },
    [84] = { xp = 150 },
    [85] = { xp = 150 },
    [86] = { xp = 400 },
    [87] = { xp = 900, reward = { 1359 } },
    [88] = { xp = 800, choice = { 1173, 1182, 11191 } },
    [89] = { xp = 160, choice = { 1310, 1303, 1304 } },
    [90] = { xp = 200, reward = { { 1017, 4 }, 2701 } },
    [91] = { xp = 190 },
    [92] = { xp = 140, reward = { { 1082, 5 }, 2699 } },
    [93] = { xp = 80, reward = { 3683 } },
    [94] = { xp = 130 },
    [95] = { xp = 100 },
    [96] = { xp = 280, reward = { 5177 } },
    [97] = { xp = 25 },
    [98] = { xp = 410, choice = { 2044, 2043 } },
    [99] = { xp = 140, choice = { 3586, 3570, 5242 } },
    [101] = { xp = 260, reward = { 1131 } },
    [102] = { xp = 125, choice = { 1154, 710 } },
    [103] = { xp = 120, reward = { 955, 1180 }, choice = { { 2455, 3 }, { 118, 3 } } },
    [104] = { xp = 160, choice = { 1172, 1557, 5240 } },
    [105] = { xp = 8300, reward = { 17759 } },
    [106] = { xp = 150 },
    [107] = { xp = 150 },
    [109] = { xp = 650 },
    [110] = { xp = 45 },
    [111] = { xp = 150 },
    [112] = { xp = 300 },
    [113] = { xp = 45 },
    [114] = { xp = 800, reward = { { 118, 5 } } },
    [115] = { xp = 230 },
    [116] = { xp = 110, reward = { 1270, 10456 } },
    [117] = { reward = { 1262 } },
    [118] = { xp = 35 },
    [119] = { xp = 70 },
    [120] = { xp = 63 },
    [121] = { xp = 31 },
    [122] = { xp = 170, choice = { 6092, 1302 } },
    [123] = { xp = 200 },
    [124] = { xp = 120 },
    [125] = { xp = 90, reward = { { 2313, 2 } } },
    [126] = { xp = 200, choice = { 1319, 2910 } },
    [127] = { xp = 130, reward = { 3663, 3680, { 1322, 5 } } },
    [128] = { xp = 200 },
    [129] = { xp = 55 },
    [130] = { xp = 25 },
    [131] = { xp = 25, reward = { { 1326, 10 } } },
    [132] = { xp = 70 },
    [133] = { xp = 170 },
    [134] = { xp = 120 },
    [135] = { xp = 70 },
    [136] = { xp = 60 },
    [138] = { xp = 60 },
    [139] = { xp = 60 },
    [140] = { xp = 120, reward = { 2842, 3342, 3344, 3343 } },
    [141] = { xp = 35 },
    [142] = { xp = 140 },
    [143] = { xp = 63 },
    [144] = { xp = 31 },
    [145] = { xp = 100 },
    [146] = { xp = 35 },
    [147] = { xp = 850, choice = { 1360, 1183 } },
    [148] = { xp = 50 },
    [149] = { xp = 50 },
    [150] = { xp = 160, reward = { 3567 } },
    [151] = { xp = 163, reward = { 2165, 1537 } },
    [152] = { xp = 150 },
    [153] = { xp = 110, choice = { 3511, 5944, 12295 } },
    [154] = { xp = 20 },
    [155] = { xp = 170 },
    [156] = { xp = 95 },
    [157] = { xp = 150 },
    [158] = { xp = 50 },
    [159] = { xp = 95 },
    [160] = { xp = 60 },
    [161] = { xp = 140 },
    [162] = { xp = 575 },
    [163] = { xp = 40 },
    [164] = { xp = 90 },
    [165] = { xp = 100 },
    [166] = { xp = 260, choice = { 6087, 2041, 2042 } },
    [167] = { xp = 160, reward = { 1893 } },
    [168] = { xp = 140, choice = { 2037, 2036 } },
    [169] = { xp = 270 },
    [173] = { xp = 120 },
    [174] = { xp = 200 },
    [175] = { xp = 100 },
    [176] = { xp = 450, choice = { 6085, 6084, 6215 } },
    [177] = { xp = 150 },
    [178] = { xp = 140, reward = { { 1970, 3 } } },
    [180] = { xp = 270 },
    [181] = { xp = 250, choice = { 7106, 7107 } },
    [184] = { xp = 600, reward = { { 5057, 5 }, { 4656, 5 } } },
    [185] = { xp = 130 },
    [186] = { xp = 130 },
    [187] = { xp = 210 },
    [188] = { xp = 290, reward = { 4107 } },
    [189] = { xp = 210, reward = { { 4598, 8 } } },
    [190] = { xp = 130 },
    [191] = { xp = 130 },
    [192] = { xp = 220 },
    [193] = { xp = 320, reward = { 4108 } },
    [194] = { xp = 140 },
    [195] = { xp = 140 },
    [196] = { xp = 250 },
    [197] = { xp = 360, reward = { 4119 } },
    [198] = { xp = 65 },
    [199] = { xp = 140 },
    [200] = { xp = 140 },
    [201] = { xp = 25 },
    [202] = { xp = 320, reward = { 4127 } },
    [203] = { xp = 200 },
    [204] = { xp = 270, choice = { 4140, 4126 } },
    [205] = { xp = 320 },
    [206] = { xp = 500, reward = { 4125 } },
    [207] = { xp = 360 },
    [208] = { xp = 525, choice = { 17686, 17687 } },
    [209] = { xp = 350 },
    [210] = { xp = 140 },
    [211] = { xp = 8300, reward = { 17759 } },
    [212] = { xp = 470 },
    [213] = { xp = 280, reward = { 4121 } },
    [214] = { xp = 130, choice = { 2074, 2089, 6094 } },
    [215] = { xp = 130 },
    [216] = { xp = 200 },
    [217] = { xp = 160, choice = { 1436, 6187, 1832 } },
    [219] = { xp = 260, choice = { 3555, 1275, 3431 } },
    [220] = { xp = 45, reward = { 6637 } },
    [221] = { xp = 180 },
    [222] = { xp = 190 },
    [223] = { xp = 320, reward = { 5244 }, choice = { 2902, 1547 } },
    [224] = { xp = 225, reward = { { 414, 5 } } },
    [225] = { xp = 70 },
    [226] = { xp = 130, reward = { { 1127, 5 } } },
    [227] = { xp = 25, reward = { 2154 } },
    [228] = { xp = 210 },
    [229] = { xp = 25 },
    [230] = { xp = 100 },
    [231] = { xp = 140, reward = { 2000 } },
    [232] = { xp = 40 },
    [235] = { xp = 15 },
    [236] = { xp = 388 },
    [237] = { xp = 110, reward = { { 858, 3 } } },
    [238] = { xp = 40 },
    [239] = { xp = 200 },
    [240] = { xp = 80 },
    [243] = { xp = 200 },
    [244] = { xp = 30 },
    [245] = { xp = 130, reward = { 3559 } },
    [246] = { xp = 95 },
    [247] = { xp = 310, reward = { 16658 } },
    [248] = { xp = 130 },
    [249] = { xp = 280, reward = { 5274 } },
    [250] = { xp = 70 },
    [251] = { xp = 25 },
    [252] = { xp = 25, reward = { 3248 } },
    [253] = { xp = 370, reward = { 3560, 6223 } },
    [255] = { xp = 180 },
    [256] = { xp = 180, reward = { 1449 }, choice = { 6189, 6191 } },
    [257] = { xp = 90, choice = { 2903, 2904 } },
    [258] = { xp = 95, reward = { 859, 3572 } },
    [261] = { xp = 300 },
    [262] = { xp = 50 },
    [263] = { xp = 110, reward = { { 2863, 3 } } },
    [264] = { xp = 55 },
    [265] = { xp = 20 },
    [266] = { xp = 20 },
    [267] = { xp = 225 },
    [268] = { xp = 50 },
    [269] = { xp = 60 },
    [270] = { xp = 120 },
    [271] = { xp = 80 },
    [272] = { xp = 90 },
    [273] = { xp = 25 },
    [274] = { xp = 35 },
    [275] = { xp = 270, choice = { 3558, 1273, 2263 } },
    [276] = { xp = 130 },
    [277] = { xp = 190, reward = { { 4606, 10 } } },
    [278] = { xp = 140 },
    [279] = { xp = 180 },
    [280] = { xp = 70 },
    [281] = { xp = 50, reward = { { 929, 5 } } },
    [283] = { xp = 200, choice = { 2907, 2908 } },
    [284] = { xp = 50, reward = { { 422, 10 } } },
    [285] = { xp = 100 },
    [286] = { xp = 150, choice = { 2950, 2949 } },
    [287] = { xp = 600, choice = { 3216, 2900 } },
    [288] = { xp = 20 },
    [289] = { xp = 180 },
    [290] = { xp = 120 },
    [291] = { xp = 400 },
    [292] = { xp = 120 },
    [293] = { xp = 250, reward = { 2943 } },
    [294] = { xp = 200 },
    [295] = { xp = 220 },
    [296] = { xp = 300, reward = { 3682 }, choice = { 3493, 3566, 5246 } },
    [297] = { xp = 140, choice = { 5241, 6186, 3154 } },
    [298] = { xp = 25 },
    [299] = { xp = 230, reward = { 2913 } },
    [301] = { xp = 55 },
    [302] = { xp = 25 },
    [303] = { xp = 250 },
    [304] = { xp = 340, choice = { 2916, 2917 } },
    [305] = { xp = 95 },
    [306] = { xp = 50 },
    [307] = { xp = 140, choice = { 3166, 3161, 3160 } },
    [309] = { xp = 110, choice = { 3217, 6188 } },
    [310] = { xp = 150 },
    [311] = { xp = 650 },
    [312] = { xp = 225, choice = { 6177, 10550 } },
    [313] = { xp = 650 },
    [314] = { xp = 225, choice = { 10549, 2817, 3103 } },
    [315] = { xp = 800, choice = { 2905, 2326 } },
    [317] = { xp = 700 },
    [318] = { xp = 150 },
    [319] = { xp = 550 },
    [320] = { xp = 900, choice = { 1011, 1010, 10547 } },
    [321] = { xp = 60, reward = { 2702 } },
    [322] = { xp = 120 },
    [323] = { xp = 230 },
    [324] = { xp = 180 },
    [325] = { xp = 60 },
    [328] = { xp = 140, reward = { 4122 } },
    [329] = { xp = 140 },
    [330] = { xp = 30 },
    [331] = { xp = 290, choice = { 4139, 4123 } },
    [332] = { xp = 150, reward = { 2723 } },
    [333] = { xp = 100 },
    [334] = { xp = 150 },
    [335] = { xp = 250 },
    [336] = { xp = 250 },
    [337] = { xp = 150 },
    [338] = { xp = 470, reward = { 17688, { 8173, 2 }, { 3928, 3 } } },
    [339] = { xp = 80, reward = { 2756 } },
    [340] = { xp = 80, reward = { 2757 } },
    [341] = { xp = 80, reward = { 2758 } },
    [342] = { xp = 80, reward = { 2759 } },
    [343] = { xp = 20 },
    [344] = { xp = 50 },
    [345] = { xp = 50 },
    [346] = { xp = 200, reward = { 6095 } },
    [347] = { xp = 95 },
    [348] = { xp = 575, reward = { 4113 } },
    [350] = { xp = 25 },
    [351] = { xp = 440 },
    [353] = { xp = 110 },
    [354] = { xp = 450 },
    [355] = { xp = 100 },
    [356] = { xp = 325 },
    [357] = { xp = 550 },
    [358] = { xp = 700, choice = { 6063, 3439 } },
    [359] = { xp = 200 },
    [360] = { xp = 400 },
    [361] = { xp = 450 },
    [362] = { xp = 400 },
    [365] = { xp = 650 },
    [366] = { xp = 350 },
    [367] = { xp = 550, reward = { { 3382, 3 } } },
    [368] = { xp = 800, reward = { { 3434, 5 } } },
    [369] = { xp = 100, reward = { 3442 } },
    [370] = { xp = 800 },
    [371] = { xp = 850 },
    [372] = { xp = 225, choice = { 3445, 3071 } },
    [373] = { xp = 85 },
    [374] = { xp = 650, choice = { 3435, 3437, 12299 } },
    [375] = { xp = 700, choice = { 3833, 5939 } },
    [377] = { xp = 210, choice = { 2033, 2906 } },
    [378] = { xp = 280, choice = { 3562, 1264 } },
    [379] = { xp = 310, reward = { 8524 } },
    [384] = { xp = 650, reward = { { 2888, 5 }, 2889 } },
    [385] = { xp = 110, reward = { 3678, 2240 } },
    [386] = { xp = 200, choice = { 3400, 1317 } },
    [387] = { xp = 270 },
    [388] = { xp = 270 },
    [389] = { xp = 45 },
    [391] = { xp = 240 },
    [392] = { xp = 60 },
    [393] = { xp = 60 },
    [394] = { xp = 25 },
    [395] = { xp = 65 },
    [396] = { xp = 380, reward = { 2933 } },
    [397] = { xp = 25, reward = { 3556 } },
    [398] = { xp = 850, choice = { 5941, 3444 } },
    [399] = { xp = 110 },
    [400] = { xp = 100 },
    [401] = { xp = 190 },
    [404] = { xp = 400 },
    [405] = { xp = 150 },
    [407] = { xp = 150 },
    [408] = { xp = 147, choice = { 3446, 3440 } },
    [409] = { xp = 175 },
    [411] = { xp = 225, reward = { 5940 } },
    [412] = { xp = 850, choice = { 3152, 3153 } },
    [413] = { xp = 400 },
    [414] = { xp = 650 },
    [415] = { xp = 100, reward = { 3087 } },
    [416] = { xp = 450, choice = { 3158, 860 } },
    [417] = { xp = 325, choice = { 2218, 1009 } },
    [418] = { xp = 450, reward = { { 3220, 5 }, 3679 } },
    [419] = { xp = 400, reward = { 3151 } },
    [421] = { xp = 850 },
    [422] = { xp = 450 },
    [423] = { xp = 125 },
    [424] = { xp = 110 },
    [425] = { xp = 175, choice = { 3453, 3583 } },
    [426] = { xp = 900, choice = { 3447, 3834 } },
    [427] = { xp = 700 },
    [428] = { xp = 50 },
    [429] = { xp = 225, reward = { 4597, 4596 } },
    [430] = { xp = 325 },
    [431] = { reward = { 3080 } },
    [432] = { xp = 600 },
    [433] = { xp = 325 },
    [434] = { xp = 190 },
    [435] = { xp = 450, reward = { 3455 } },
    [436] = { xp = 35 },
    [437] = { xp = 125, reward = { 3454 } },
    [438] = { xp = 90 },
    [439] = { xp = 30 },
    [440] = { xp = 60 },
    [441] = { xp = 60 },
    [442] = { xp = 200, choice = { 3461, 3462 } },
    [443] = { xp = 130 },
    [444] = { xp = 30 },
    [445] = { xp = 650 },
    [446] = { xp = 30, reward = { 3251 } },
    [447] = { xp = 225, reward = { { 3448, 20 } } },
    [448] = { xp = 60, reward = { 2313 }, choice = { { 3240, 5 }, { 2863, 5 } } },
    [449] = { xp = 225 },
    [450] = { xp = 140 },
    [451] = { xp = 210, reward = { 2458, 2459 }, choice = { 3451, 3582 } },
    [452] = { xp = 140, choice = { 3450, 2818, 3449 } },
    [453] = { xp = 100 },
    [454] = { xp = 10 },
    [455] = { xp = 130 },
    [460] = { xp = 65 },
    [461] = { xp = 70 },
    [463] = { xp = 85 },
    [464] = { xp = 230 },
    [465] = { xp = 190 },
    [466] = { xp = 180, reward = { 3565 } },
    [467] = { xp = 45 },
    [468] = { xp = 15 },
    [469] = { xp = 85 },
    [470] = { xp = 240, reward = { 3352 } },
    [471] = { xp = 210, reward = { 3681 }, choice = { 2545, 3561 } },
    [472] = { xp = 100 },
    [473] = { xp = 25 },
    [474] = { xp = 260, choice = { 3209, 6194 } },
    [475] = { xp = 250 },
    [476] = { xp = 550 },
    [477] = { xp = 125 },
    [478] = { xp = 94 },
    [479] = { xp = 120 },
    [480] = { xp = 180, choice = { 3452, 3585 } },
    [481] = { xp = 13 },
    [482] = { xp = 13 },
    [483] = { xp = 800, choice = { 9599, 9603 } },
    [484] = { xp = 180 },
    [485] = { xp = 440 },
    [486] = { xp = 300, choice = { 5459, 5587 } },
    [487] = { xp = 700 },
    [488] = { xp = 450, reward = { { 5457, 5 } } },
    [489] = { xp = 650 },
    [491] = { xp = 170, choice = { 3457, 3458, 3581 } },
    [492] = { xp = 450 },
    [493] = { xp = 120 },
    [494] = { xp = 80 },
    [495] = { xp = 30 },
    [496] = { xp = 15 },
    [498] = { xp = 220, reward = { 3734 }, choice = { 3752, 3733 } },
    [499] = { xp = 180 },
    [500] = { xp = 350 },
    [501] = { xp = 200, reward = { 3735 }, choice = { 2230, 3741, 6482 } },
    [502] = { xp = 150 },
    [503] = { xp = 280 },
    [504] = { xp = 470, choice = { 5249, 3763 } },
    [505] = { xp = 200, choice = { 3758, 3759 } },
    [506] = { xp = 210 },
    [507] = { xp = 430 },
    [508] = { xp = 390, choice = { 3764, 3765 } },
    [509] = { xp = 230, reward = { { 2459, 3 }, { 929, 5 } } },
    [510] = { xp = 140 },
    [511] = { xp = 140 },
    [512] = { xp = 280 },
    [513] = { xp = 120 },
    [514] = { xp = 140 },
    [515] = { xp = 310, choice = { 3749, 3747 } },
    [516] = { xp = 130, reward = { 5252 } },
    [517] = { xp = 120 },
    [518] = { xp = 230 },
    [519] = { xp = 330 },
    [520] = { xp = 450 },
    [521] = { xp = 360, reward = { 4430 } },
    [522] = { xp = 70 },
    [523] = { xp = 390 },
    [524] = { xp = 370 },
    [525] = { xp = 140 },
    [526] = { xp = 180 },
    [527] = { xp = 200 },
    [528] = { xp = 200 },
    [529] = { xp = 210 },
    [530] = { xp = 160, reward = { 3235 } },
    [531] = { xp = 160, choice = { 3574, 3573 } },
    [532] = { xp = 210 },
    [533] = { xp = 270 },
    [535] = { xp = 25, reward = { 3601 } },
    [536] = { xp = 190 },
    [537] = { xp = 320 },
    [538] = { xp = 70 },
    [539] = { xp = 230 },
    [540] = { xp = 360 },
    [541] = { xp = 250 },
    [542] = { xp = 360 },
    [543] = { xp = 470 },
    [544] = { xp = 340 },
    [545] = { xp = 210 },
    [546] = { xp = 260, reward = { 3739 } },
    [547] = { xp = 310, choice = { 3750, 3751 } },
    [549] = { xp = 180 },
    [550] = { xp = 260, reward = { 3760 }, choice = { 6282, 3761, 3822 } },
    [551] = { xp = 80 },
    [552] = { xp = 270 },
    [553] = { xp = 330 },
    [554] = { xp = 160 },
    [555] = { xp = 250, reward = { 3737, { 3729, 3 } } },
    [556] = { xp = 260 },
    [557] = { xp = 270 },
    [559] = { xp = 260 },
    [560] = { xp = 25 },
    [561] = { xp = 25 },
    [562] = { xp = 200, reward = { 3755 } },
    [563] = { xp = 320 },
    [564] = { xp = 270, reward = { 3736, { 3728, 5 } }, choice = { 3753, 3754 } },
    [565] = { xp = 270, reward = { 2805 } },
    [566] = { xp = 320, reward = { 2231 } },
    [567] = { xp = 230, reward = { 3732 }, choice = { 3742, 3743, 5250 } },
    [568] = { xp = 280 },
    [569] = { xp = 290, reward = { 4115 } },
    [570] = { xp = 220 },
    [571] = { xp = 250 },
    [572] = { xp = 250 },
    [573] = { xp = 470, reward = { 4112 } },
    [574] = { xp = 290 },
    [575] = { xp = 130 },
    [576] = { xp = 260, reward = { 4114 } },
    [577] = { xp = 140 },
    [578] = { xp = 290 },
    [579] = { choice = { 2154, 3899 } },
    [580] = { xp = 470, reward = { { 17048, 5 } } },
    [581] = { xp = 200 },
    [582] = { xp = 210, choice = { 4133, 4132 } },
    [583] = { xp = 25 },
    [584] = { xp = 330 },
    [585] = { xp = 240 },
    [586] = { xp = 410 },
    [587] = { xp = 170 },
    [588] = { xp = 40 },
    [589] = { xp = 390 },
    [591] = { xp = 500 },
    [592] = { xp = 500, choice = { 4134, 6723 } },
    [593] = { reward = { 3913 } },
    [594] = { xp = 290 },
    [595] = { xp = 250 },
    [596] = { xp = 210, reward = { 4135 } },
    [597] = { xp = 250 },
    [598] = { xp = 350, choice = { 4137, 4136 } },
    [599] = { xp = 80 },
    [600] = { xp = 330, choice = { 5253, 4128 } },
    [601] = { xp = 290 },
    [602] = { xp = 140 },
    [603] = { xp = 140 },
    [604] = { xp = 360 },
    [605] = { xp = 280 },
    [606] = { xp = 80 },
    [607] = { xp = 250 },
    [608] = { xp = 490, reward = { 4138 } },
    [609] = { xp = 380 },
    [610] = { xp = 230 },
    [611] = { xp = 320, reward = { 4120 } },
    [613] = { xp = 470, reward = { 4129 } },
    [614] = { xp = 320, reward = { 11469 } },
    [615] = { xp = 47 },
    [616] = { xp = 30 },
    [617] = { xp = 360, reward = { 4117 } },
    [618] = { xp = 700, reward = { 4130 } },
    [621] = { xp = 380, reward = { 4131 } },
    [622] = { xp = 290, reward = { 4124 } },
    [623] = { xp = 270 },
    [624] = { xp = 360 },
    [625] = { xp = 360 },
    [626] = { xp = 1200, reward = { 11324 } },
    [627] = { xp = 210 },
    [628] = { xp = 290, reward = { 4109 } },
    [629] = { xp = 290 },
    [630] = { xp = 1450, reward = { 4118 } },
    [631] = { xp = 250 },
    [632] = { xp = 250 },
    [633] = { xp = 250, choice = { 4504, 4505 } },
    [634] = { xp = 130 },
    [635] = { xp = 25 },
    [636] = { xp = 25 },
    [637] = { xp = 250 },
    [638] = { xp = 70 },
    [639] = { xp = 290 },
    [640] = { xp = 320 },
    [641] = { xp = 30 },
    [642] = { xp = 290 },
    [643] = { xp = 330 },
    [644] = { xp = 350 },
    [645] = { xp = 85 },
    [646] = { xp = 430, choice = { 4508, 4507 } },
    [647] = { xp = 310 },
    [648] = { xp = 550, choice = { 9643, 9644 } },
    [649] = { xp = 45 },
    [650] = { xp = 440 },
    [651] = { xp = 290 },
    [652] = { xp = 350 },
    [653] = { xp = 240 },
    [654] = { xp = 410 },
    [655] = { xp = 25 },
    [656] = { xp = 700, reward = { 4743 } },
    [658] = { xp = 280 },
    [659] = { xp = 130 },
    [660] = { xp = 290 },
    [661] = { xp = 360, choice = { 15455, 15456 } },
    [662] = { xp = 320, reward = { 4511 } },
    [663] = { xp = 70 },
    [664] = { xp = 320, reward = { 4509 } },
    [665] = { xp = 320 },
    [666] = { xp = 390, choice = { 4547, 4548 } },
    [667] = { xp = 470, choice = { 4550, 4549 } },
    [668] = { xp = 160 },
    [669] = { xp = 320 },
    [670] = { xp = 320 },
    [671] = { xp = 270 },
    [672] = { xp = 270 },
    [673] = { xp = 320, choice = { 4543, 4545 } },
    [674] = { xp = 25 },
    [675] = { xp = 25 },
    [676] = { xp = 260 },
    [677] = { xp = 260 },
    [678] = { xp = 290 },
    [679] = { xp = 320, choice = { 9520, 9521 } },
    [680] = { xp = 390, choice = { 4976, 4977 } },
    [681] = { xp = 250 },
    [682] = { xp = 360, reward = { 4741 } },
    [683] = { xp = 120 },
    [684] = { xp = 380, reward = { 4744 } },
    [685] = { xp = 390, choice = { 5247, 4745 } },
    [686] = { xp = 120 },
    [687] = { xp = 160 },
    [688] = { xp = 240 },
    [689] = { xp = 250 },
    [690] = { xp = 200 },
    [691] = { xp = 350 },
    [692] = { xp = 330 },
    [693] = { xp = 300 },
    [694] = { xp = 300 },
    [695] = { xp = 30 },
    [696] = { xp = 300 },
    [697] = { xp = 380, choice = { 4975, 15104 } },
    [698] = { xp = 320 },
    [699] = { xp = 350 },
    [700] = { xp = 250, reward = { 4535 } },
    [701] = { xp = 290 },
    [702] = { xp = 30 },
    [703] = { xp = 240, reward = { { 4457, 2 }, 4609 } },
    [705] = { xp = 360, reward = { 4852 }, choice = { 4086, 5248 } },
    [706] = { xp = 390, reward = { 5421 } },
    [707] = { xp = 70 },
    [708] = { xp = 235 },
    [710] = { xp = 290 },
    [711] = { xp = 300 },
    [712] = { xp = 350 },
    [713] = { xp = 290 },
    [714] = { xp = 290 },
    [715] = { xp = 210, reward = { 4624, { 4623, 2 } } },
    [716] = { xp = 260, reward = { 4979 } },
    [717] = { xp = 600, choice = { 11193, 11194, 11195, 11196 } },
    [718] = { xp = 220 },
    [719] = { xp = 280, reward = { 4978 } },
    [720] = { xp = 140 },
    [723] = { xp = 240 },
    [724] = { xp = 320 },
    [725] = { xp = 160 },
    [726] = { xp = 240 },
    [727] = { xp = 80 },
    [728] = { xp = 80 },
    [729] = { xp = 120 },
    [730] = { xp = 63 },
    [731] = { xp = 200 },
    [732] = { xp = 360 },
    [733] = { xp = 320, choice = { 4652, 4653 } },
    [735] = { xp = 550 },
    [736] = { xp = 550 },
    [737] = { xp = 240, reward = { 4984 } },
    [738] = { xp = 150, reward = { 4982, 1529, { 2776, 2 } } },
    [739] = { xp = 350, reward = { 4983 } },
    [741] = { xp = 120, choice = { 5629, 5630, 11936 } },
    [742] = { xp = 15 },
    [743] = { xp = 700 },
    [744] = { xp = 450, choice = { 4968, 4967 } },
    [745] = { xp = 550, reward = { { 4960, 25 } } },
    [746] = { xp = 700, choice = { 4969, 4970 } },
    [748] = { xp = 450 },
    [749] = { xp = 550 },
    [751] = { xp = 550 },
    [754] = { xp = 550 },
    [756] = { xp = 650 },
    [758] = { xp = 700, reward = { 4963 } },
    [759] = { xp = 850 },
    [760] = { xp = 1100, choice = { 3443, 4961 } },
    [761] = { xp = 700 },
    [762] = { xp = 470, reward = { 4987 } },
    [764] = { xp = 650 },
    [765] = { xp = 225, choice = { 4974, 4964 } },
    [766] = { xp = 700, choice = { 4972, 4973 } },
    [767] = { xp = 50 },
    [768] = { xp = 900, choice = { 5936, 4962 } },
    [769] = { xp = 400, reward = { 5083 } },
    [770] = { xp = 225, choice = { 4971, 3079 } },
    [771] = { xp = 650 },
    [772] = { xp = 450, choice = { 4906, 4958 } },
    [773] = { xp = 850 },
    [775] = { xp = 400 },
    [776] = { xp = 163, reward = { 4909 } },
    [778] = { xp = 490, reward = { 2820 } },
    [782] = { xp = 360 },
    [784] = { xp = 650 },
    [786] = { xp = 700, choice = { 4933, 6062 } },
    [791] = { xp = 650, reward = { 11845 } },
    [793] = { xp = 600, choice = { 11193, 11194, 11195, 11196 } },
    [806] = { xp = 225, reward = { 4942 } },
    [807] = { xp = 1833 },
    [808] = { xp = 800, reward = { 4945 } },
    [809] = { xp = 74 },
    [810] = { xp = 750 },
    [811] = { xp = 750, reward = { 6452 } },
    [812] = { xp = 1000, choice = { 4937, 4929 } },
    [813] = { reward = { 4904 } },
    [814] = { xp = 900, reward = { { 2888, 10 } } },
    [815] = { xp = 700, reward = { { 4540, 5 }, { 117, 5 } } },
    [816] = { xp = 450, reward = { 4944 } },
    [817] = { xp = 700 },
    [818] = { xp = 650, reward = { { 4941, 10 } } },
    [819] = { xp = 110 },
    [820] = { xp = 1300 },
    [821] = { xp = 140, reward = { { 4952, 5 } } },
    [822] = { reward = { { 4953, 5 } } },
    [823] = { xp = 300 },
    [824] = { xp = 220, choice = { 16659, 16660, 16661 } },
    [825] = { xp = 700, choice = { 4936, 4928, 4935 } },
    [826] = { xp = 850, choice = { 4946, 4940 } },
    [827] = { xp = 225, choice = { 4947, 4939, 4948 } },
    [828] = { xp = 25 },
    [829] = { xp = 113 },
    [830] = { xp = 650 },
    [831] = { xp = 650 },
    [832] = { xp = 175 },
    [833] = { xp = 650 },
    [834] = { xp = 800 },
    [835] = { xp = 450, choice = { 4932, 4931, 4938 } },
    [836] = { xp = 550, choice = { 9645, 9646 } },
    [837] = { xp = 650 },
    [838] = { xp = 550 },
    [840] = { xp = 113 },
    [841] = { reward = { 8524 } },
    [842] = { xp = 225 },
    [843] = { xp = 190 },
    [844] = { xp = 225 },
    [845] = { xp = 147 },
    [846] = { xp = 210 },
    [847] = { xp = 290, reward = { 4546 } },
    [848] = { xp = 110 },
    [849] = { xp = 210, reward = { 5313 } },
    [850] = { xp = 90 },
    [851] = { xp = 100 },
    [852] = { xp = 110, reward = { 5351 } },
    [853] = { xp = 80, reward = { 5340 }, choice = { { 2458, 4 }, { 2457, 4 }, { 2456, 3 }, { 2459, 2 } } },
    [854] = { xp = 50 },
    [855] = { xp = 163, choice = { 5346, 5344, 5345 } },
    [857] = { xp = 250 },
    [858] = { xp = 140 },
    [860] = { xp = 100 },
    [861] = { xp = 850 },
    [862] = { xp = 190, reward = { 5487, { 5478, 5 }, 10919 } },
    [863] = { xp = 170, choice = { 5326, 5327 } },
    [864] = { xp = 500, choice = { 9634, 9635, 11502 } },
    [865] = { xp = 140, reward = { { 5342, 5 }, 5343 } },
    [866] = { xp = 120, reward = { 5341 } },
    [867] = { xp = 110 },
    [868] = { xp = 180, choice = { 6503, 6502 } },
    [869] = { xp = 147 },
    [870] = { xp = 115 },
    [871] = { xp = 225 },
    [872] = { xp = 110, choice = { 5275, 5328 } },
    [873] = { xp = 280, reward = { 5355 }, choice = { 5356, 5357 } },
    [874] = { xp = 55 },
    [875] = { xp = 120 },
    [876] = { xp = 200, choice = { 5321, 5279, 5318 } },
    [877] = { xp = 120 },
    [878] = { xp = 170 },
    [879] = { xp = 150 },
    [880] = { xp = 120 },
    [881] = { xp = 150 },
    [882] = { xp = 180 },
    [883] = { xp = 130 },
    [884] = { xp = 150 },
    [885] = { xp = 150 },
    [886] = { xp = 100 },
    [887] = { xp = 94 },
    [888] = { xp = 120, choice = { 5337, 5320 } },
    [890] = { xp = 13 },
    [891] = { xp = 160, choice = { 5309, 5310 } },
    [892] = { xp = 13 },
    [893] = { xp = 200, choice = { 5322, 5323 } },
    [894] = { xp = 94 },
    [895] = { xp = 120 },
    [896] = { xp = 170, reward = { 5335 } },
    [897] = { xp = 240 },
    [898] = { xp = 200, choice = { 5311, 5312 } },
    [899] = { xp = 200, choice = { 5314, 6477 } },
    [900] = { xp = 63 },
    [901] = { xp = 94 },
    [902] = { xp = 120, choice = { 5324, 5325 } },
    [903] = { xp = 110 },
    [905] = { xp = 130 },
    [906] = { xp = 310, choice = { 5316, 5317 } },
    [907] = { xp = 170 },
    [908] = { xp = 280 },
    [909] = { xp = 310, choice = { 16886, 16887 } },
    [913] = { xp = 200, reward = { 5299 }, choice = { 5302, 5306 } },
    [914] = { xp = 220, choice = { 6505, 6504 } },
    [918] = { xp = 650, reward = { { 4604, 10 } } },
    [919] = { xp = 800, choice = { 5606, 6061 } },
    [922] = { xp = 300 },
    [923] = { xp = 1000, reward = { 5605 } },
    [924] = { xp = 163, reward = { 5420 } },
    [926] = { reward = { 4986 } },
    [927] = { xp = 113 },
    [929] = { xp = 350 },
    [930] = { xp = 850 },
    [931] = { xp = 850 },
    [932] = { xp = 650, choice = { 5419, 2571 } },
    [933] = { xp = 800 },
    [934] = { xp = 388 },
    [935] = { xp = 550, choice = { 5596, 5595 } },
    [936] = { xp = 45 },
    [937] = { xp = 225, choice = { 5592, 5591 } },
    [938] = { xp = 225, choice = { 5590, 5593, 5618 } },
    [939] = { xp = 4350 },
    [940] = { xp = 225 },
    [941] = { xp = 225, reward = { 5218 } },
    [942] = { xp = 160 },
    [943] = { xp = 240, choice = { 5627, 5626 } },
    [944] = { xp = 65 },
    [945] = { xp = 140 },
    [947] = { xp = 130, reward = { 5610, { 4605, 10 } } },
    [948] = { xp = 65 },
    [949] = { xp = 130 },
    [950] = { xp = 95 },
    [951] = { xp = 200, choice = { 5757, 5615 } },
    [952] = { xp = 450 },
    [953] = { xp = 225 },
    [954] = { xp = 175 },
    [955] = { xp = 225 },
    [956] = { xp = 147 },
    [957] = { xp = 115, choice = { 7229, 5617, 5604 } },
    [958] = { xp = 225, reward = { 5612 } },
    [959] = { xp = 140 },
    [960] = { reward = { 5251 } },
    [961] = { reward = { 5251 } },
    [962] = { xp = 170, reward = { 10919 } },
    [963] = { xp = 90, reward = { 5611 } },
    [964] = { xp = 4500 },
    [965] = { xp = 70 },
    [966] = { xp = 140 },
    [967] = { xp = 100 },
    [968] = { xp = 200 },
    [969] = { xp = 6600 },
    [970] = { xp = 170 },
    [971] = { xp = 280, reward = { 6743 } },
    [972] = { reward = { 6637 } },
    [973] = { xp = 200, choice = { 5622, 5613 } },
    [974] = { xp = 5650 },
    [975] = { reward = { 12384 } },
    [976] = { xp = 290, choice = { 5323, 6721 } },
    [977] = { xp = 4650 },
    [980] = { xp = 2800 },
    [981] = { xp = 250, choice = { 10043, 5614 } },
    [982] = { xp = 130, choice = { 15401, 15402 } },
    [983] = { xp = 850 },
    [984] = { xp = 94 },
    [985] = { xp = 125 },
    [986] = { xp = 160 },
    [990] = { xp = 35 },
    [991] = { xp = 150 },
    [992] = { xp = 310 },
    [993] = { xp = 80 },
    [994] = { xp = 180, reward = { 5609 } },
    [995] = { xp = 80, reward = { 6659 } },
    [997] = { xp = 200 },
    [1000] = { xp = 550 },
    [1001] = { xp = 300 },
    [1002] = { xp = 125 },
    [1003] = { xp = 120, reward = { 2082, { 11846, 5 } } },
    [1004] = { xp = 550 },
    [1007] = { xp = 120 },
    [1008] = { xp = 150 },
    [1009] = { xp = 260, reward = { 5812 } },
    [1010] = { xp = 80 },
    [1011] = { xp = 240 },
    [1012] = { xp = 320, reward = { 5813 } },
    [1013] = { xp = 210, choice = { 6335, 4534 } },
    [1014] = { xp = 330, reward = { 6414 } },
    [1015] = { xp = 550 },
    [1016] = { xp = 200 },
    [1017] = { xp = 260, reward = { 5816 } },
    [1018] = { xp = 550 },
    [1019] = { xp = 550 },
    [1020] = { xp = 200 },
    [1021] = { xp = 260 },
    [1022] = { xp = 250 },
    [1023] = { xp = 130 },
    [1024] = { xp = 85 },
    [1025] = { xp = 200, reward = { { 4542, 10 }, { 1205, 10 } } },
    [1026] = { xp = 220 },
    [1027] = { xp = 230 },
    [1028] = { xp = 170, reward = { 5462 } },
    [1029] = { xp = 25 },
    [1030] = { xp = 170 },
    [1031] = { xp = 260, choice = { 5820, 11229 } },
    [1032] = { xp = 260 },
    [1033] = { xp = 180 },
    [1034] = { xp = 190 },
    [1035] = { xp = 310, choice = { 5814, 6722, 17047 } },
    [1036] = { xp = 65 },
    [1037] = { xp = 60 },
    [1038] = { xp = 60 },
    [1039] = { xp = 120 },
    [1040] = { xp = 60 },
    [1041] = { xp = 120 },
    [1042] = { xp = 25 },
    [1043] = { xp = 250 },
    [1044] = { xp = 310, choice = { 5817, 5818 } },
    [1045] = { xp = 250 },
    [1046] = { xp = 310, reward = { 1116 }, choice = { 5815, 17046 } },
    [1047] = { xp = 550 },
    [1048] = { xp = 525, choice = { 6802, 6803, 10711 } },
    [1049] = { xp = 360, choice = { 7747, 17508, 7749 } },
    [1050] = { xp = 360, reward = { 7746 } },
    [1051] = { xp = 330, reward = { 7751 }, choice = { 7750, 4643 } },
    [1052] = { xp = 160 },
    [1053] = { xp = 470, choice = { 6829, 6830, 6831, 11262 } },
    [1054] = { xp = 200, reward = { { 1970, 2 } } },
    [1055] = { xp = 25 },
    [1056] = { xp = 70 },
    [1057] = { xp = 220 },
    [1058] = { xp = 210, choice = { 6664, 6665 } },
    [1059] = { xp = 220, choice = { 6675, 6676 } },
    [1060] = { xp = 160 },
    [1061] = { xp = 30 },
    [1062] = { xp = 150 },
    [1063] = { xp = 70 },
    [1064] = { xp = 35 },
    [1065] = { xp = 140 },
    [1066] = { xp = 190 },
    [1067] = { xp = 140 },
    [1068] = { xp = 190 },
    [1069] = { xp = 200 },
    [1070] = { xp = 85 },
    [1071] = { xp = 170 },
    [1072] = { xp = 85 },
    [1073] = { xp = 170 },
    [1074] = { xp = 85 },
    [1075] = { xp = 85 },
    [1076] = { xp = 170 },
    [1077] = { xp = 85 },
    [1078] = { xp = 210, reward = { 6677 } },
    [1079] = { xp = 220 },
    [1080] = { xp = 220 },
    [1081] = { xp = 340, reward = { 6678 }, choice = { 7334, 7335, 7336 } },
    [1082] = { xp = 85 },
    [1083] = { xp = 210 },
    [1084] = { xp = 230 },
    [1085] = { xp = 15 },
    [1086] = { xp = 230 },
    [1087] = { xp = 150 },
    [1088] = { xp = 240 },
    [1089] = { xp = 300, reward = { 6669, 6670, 6671 } },
    [1090] = { xp = 220 },
    [1091] = { xp = 15 },
    [1092] = { xp = 130, reward = { 6666 } },
    [1093] = { xp = 170 },
    [1094] = { xp = 85 },
    [1095] = { xp = 110 },
    [1096] = { xp = 220, choice = { 6667, 6668 } },
    [1097] = { xp = 10 },
    [1098] = { xp = 200, reward = { 3324 } },
    [1100] = { xp = 140 },
    [1104] = { xp = 190 },
    [1105] = { xp = 250 },
    [1106] = { xp = 140 },
    [1107] = { xp = 350 },
    [1108] = { xp = 300 },
    [1110] = { xp = 250 },
    [1111] = { xp = 140 },
    [1112] = { xp = 140 },
    [1113] = { xp = 330 },
    [1114] = { xp = 70 },
    [1115] = { xp = 140 },
    [1116] = { xp = 350 },
    [1117] = { xp = 350 },
    [1118] = { xp = 90 },
    [1119] = { xp = 380 },
    [1120] = { xp = 35 },
    [1121] = { xp = 35 },
    [1122] = { xp = 190 },
    [1123] = { xp = 1400 },
    [1124] = { xp = 2800 },
    [1125] = { xp = 5650 },
    [1126] = { xp = 6000 },
    [1127] = { reward = { 5806 } },
    [1131] = { xp = 250 },
    [1132] = { xp = 80 },
    [1133] = { xp = 80 },
    [1134] = { xp = 170 },
    [1135] = { xp = 370, reward = { 6719 } },
    [1136] = { xp = 430, reward = { 6720 } },
    [1137] = { xp = 150, choice = { 6729, 6732 } },
    [1138] = { xp = 130, choice = { 15405, 15406 } },
    [1140] = { xp = 230 },
    [1141] = { xp = 125, reward = { 12225 } },
    [1143] = { xp = 250 },
    [1145] = { xp = 130 },
    [1146] = { xp = 200 },
    [1147] = { xp = 280 },
    [1148] = { xp = 280 },
    [1149] = { xp = 110 },
    [1150] = { xp = 250 },
    [1151] = { xp = 310 },
    [1152] = { xp = 120 },
    [1153] = { xp = 240, reward = { 6741 } },
    [1154] = { xp = 190 },
    [1159] = { xp = 120 },
    [1160] = { xp = 210 },
    [1164] = { xp = 280, choice = { 4443, 2032 } },
    [1166] = { xp = 450, reward = { 10702 } },
    [1167] = { xp = 55 },
    [1168] = { xp = 360, choice = { 9705, 9706 } },
    [1169] = { xp = 525, choice = { 9703, 9704 } },
    [1170] = { xp = 35 },
    [1171] = { xp = 35 },
    [1172] = { xp = 490, choice = { 10700, 10701 } },
    [1173] = { xp = 490, choice = { 10703, 10704 } },
    [1175] = { xp = 270 },
    [1176] = { xp = 190 },
    [1177] = { xp = 280, choice = { 9518, 9519 } },
    [1178] = { xp = 70 },
    [1179] = { xp = 250 },
    [1180] = { xp = 70 },
    [1181] = { xp = 30 },
    [1182] = { xp = 290 },
    [1183] = { xp = 70 },
    [1184] = { xp = 140, choice = { 6737, 6738 } },
    [1185] = { xp = 3000 },
    [1186] = { xp = 30 },
    [1187] = { xp = 330 },
    [1188] = { xp = 80 },
    [1189] = { xp = 80, choice = { 6726, 6727 } },
    [1190] = { xp = 170 },
    [1194] = { xp = 170 },
    [1195] = { xp = 260 },
    [1196] = { xp = 60 },
    [1197] = { xp = 240, choice = { 6739, 6740 } },
    [1198] = { xp = 240 },
    [1199] = { xp = 260, reward = { 6998, 7000 } },
    [1200] = { xp = 330, choice = { 7001, 7002 } },
    [1201] = { xp = 280 },
    [1202] = { xp = 280 },
    [1203] = { xp = 350, reward = { 9622, 5016 } },
    [1204] = { xp = 290 },
    [1205] = { xp = 390 },
    [1206] = { xp = 280 },
    [1218] = { xp = 140, reward = { { 6807, 20 } } },
    [1219] = { xp = 70 },
    [1220] = { xp = 280 },
    [1222] = { xp = 290, reward = { 3825 } },
    [1238] = { xp = 210 },
    [1239] = { xp = 210 },
    [1240] = { xp = 280 },
    [1241] = { xp = 25 },
    [1242] = { xp = 25 },
    [1243] = { xp = 25 },
    [1244] = { xp = 250 },
    [1245] = { xp = 25 },
    [1246] = { xp = 25 },
    [1247] = { xp = 25 },
    [1248] = { xp = 65 },
    [1249] = { xp = 130 },
    [1250] = { xp = 25 },
    [1251] = { xp = 70 },
    [1252] = { xp = 80 },
    [1253] = { xp = 70 },
    [1258] = { xp = 320, reward = { 6801 } },
    [1259] = { xp = 30 },
    [1260] = { xp = 70 },
    [1261] = { xp = 320 },
    [1262] = { xp = 320 },
    [1264] = { xp = 130 },
    [1265] = { xp = 25 },
    [1266] = { xp = 70 },
    [1267] = { xp = 430, reward = { 6757 } },
    [1268] = { xp = 140 },
    [1269] = { xp = 70 },
    [1270] = { xp = 290, reward = { 3825 } },
    [1271] = { reward = { 5951 } },
    [1273] = { xp = 360, choice = { 6797, 6798 } },
    [1274] = { xp = 25 },
    [1275] = { xp = 240, choice = { 7003, 7004 } },
    [1276] = { xp = 140 },
    [1282] = { xp = 25 },
    [1284] = { xp = 140 },
    [1285] = { xp = 30 },
    [1286] = { xp = 290 },
    [1287] = { xp = 290 },
    [1288] = { xp = 30 },
    [1289] = { xp = 29 },
    [1301] = { xp = 70 },
    [1302] = { xp = 70 },
    [1318] = { xp = 825, choice = { 18366, 18367, 18368, 18369 } },
    [1319] = { xp = 25 },
    [1320] = { xp = 140 },
    [1321] = { xp = 25 },
    [1322] = { xp = 290 },
    [1323] = { xp = 140 },
    [1324] = { xp = 220 },
    [1338] = { xp = 125 },
    [1339] = { xp = 55 },
    [1358] = { xp = 110, choice = { 10637, 10638 } },
    [1359] = { xp = 10 },
    [1361] = { xp = 65 },
    [1362] = { xp = 65 },
    [1363] = { xp = 35 },
    [1364] = { xp = 330, choice = { 10747, 10748 } },
    [1365] = { xp = 350 },
    [1366] = { xp = 375, choice = { 6780, 6784 } },
    [1367] = { xp = 65 },
    [1368] = { xp = 65 },
    [1369] = { xp = 270 },
    [1370] = { xp = 140, choice = { 3463, { 3464, 200 }, { 3465, 200 } } },
    [1371] = { xp = 210 },
    [1372] = { xp = 35 },
    [1373] = { xp = 290 },
    [1374] = { xp = 290 },
    [1375] = { xp = 290 },
    [1380] = { xp = 430, choice = { 6773, 6774 } },
    [1381] = { xp = 430, choice = { 6788, 6789 } },
    [1382] = { xp = 210 },
    [1383] = { xp = 430, choice = { 6832, 11265 } },
    [1384] = { xp = 260 },
    [1385] = { xp = 210 },
    [1386] = { xp = 260 },
    [1387] = { xp = 380, reward = { 6790 } },
    [1388] = { xp = 35 },
    [1389] = { xp = 280 },
    [1390] = { xp = 10 },
    [1391] = { xp = 260 },
    [1392] = { xp = 230 },
    [1393] = { xp = 290, reward = { 6828 } },
    [1394] = { xp = 420, choice = { 6804, 6806 } },
    [1395] = { xp = 290 },
    [1396] = { xp = 290 },
    [1398] = { xp = 350 },
    [1418] = { xp = 140 },
    [1419] = { xp = 320 },
    [1420] = { xp = 240 },
    [1421] = { xp = 280 },
    [1423] = { reward = { 6827 } },
    [1424] = { xp = 450 },
    [1425] = { xp = 260 },
    [1426] = { xp = 450 },
    [1427] = { xp = 360, choice = { 9680, 9678, 9679 } },
    [1428] = { xp = 390 },
    [1429] = { xp = 380 },
    [1430] = { xp = 380, reward = { { 9681, 10 }, 9682 } },
    [1431] = { xp = 60 },
    [1432] = { xp = 120 },
    [1433] = { xp = 25 },
    [1434] = { xp = 270 },
    [1435] = { xp = 270 },
    [1436] = { xp = 270, choice = { 6744, 6745 } },
    [1437] = { xp = 200 },
    [1438] = { xp = 270 },
    [1439] = { xp = 270 },
    [1440] = { xp = 330, choice = { 9687, 9698, 9699, 11884 } },
    [1442] = { reward = { 7083 } },
    [1444] = { xp = 380 },
    [1447] = { xp = 130 },
    [1448] = { xp = 360 },
    [1449] = { xp = 180 },
    [1450] = { xp = 90 },
    [1451] = { xp = 180 },
    [1452] = { xp = 360 },
    [1453] = { xp = 130 },
    [1454] = { xp = 300 },
    [1455] = { xp = 150 },
    [1456] = { xp = 300 },
    [1457] = { xp = 230, choice = { 6791, 6792 } },
    [1458] = { xp = 270 },
    [1459] = { xp = 280 },
    [1462] = { reward = { 6635 } },
    [1463] = { reward = { 6635 } },
    [1464] = { reward = { 6636 } },
    [1465] = { xp = 200 },
    [1466] = { xp = 320 },
    [1467] = { xp = 320, choice = { 6793, 6794 } },
    [1469] = { xp = 270 },
    [1470] = { xp = 190 },
    [1471] = { xp = 650 },
    [1472] = { xp = 15 },
    [1473] = { xp = 650 },
    [1474] = { xp = 160, reward = { 22243 } },
    [1476] = { xp = 160 },
    [1477] = { xp = 95 },
    [1478] = { xp = 200 },
    [1480] = { xp = 130 },
    [1481] = { xp = 270 },
    [1482] = { xp = 280 },
    [1483] = { xp = 40 },
    [1484] = { xp = 25 },
    [1485] = { xp = 350 },
    [1486] = { xp = 160, choice = { 6480, 918 } },
    [1487] = { xp = 210, choice = { 6476, 8071, 6481 } },
    [1488] = { xp = 390, choice = { 6746, 6747 } },
    [1489] = { xp = 30 },
    [1490] = { xp = 10 },
    [1491] = { xp = 140 },
    [1492] = { xp = 225 },
    [1498] = { xp = 650 },
    [1499] = { xp = 50, choice = { 4925, 5778 } },
    [1501] = { xp = 450 },
    [1502] = { xp = 200 },
    [1503] = { xp = 850, choice = { 7326, 7328, 7327, 7329 } },
    [1504] = { xp = 325 },
    [1505] = { xp = 100 },
    [1506] = { xp = 200 },
    [1507] = { xp = 15 },
    [1508] = { xp = 40 },
    [1509] = { xp = 40 },
    [1510] = { xp = 80 },
    [1511] = { xp = 160 },
    [1512] = { xp = 40 },
    [1513] = { xp = 120, reward = { 22243 } },
    [1515] = { xp = 120 },
    [1516] = { xp = 250 },
    [1517] = { xp = 250 },
    [1518] = { xp = 450, reward = { 5175 } },
    [1519] = { xp = 250 },
    [1520] = { xp = 200 },
    [1521] = { xp = 450, reward = { 5175 } },
    [1522] = { xp = 400 },
    [1523] = { xp = 400 },
    [1524] = { xp = 325 },
    [1525] = { xp = 225, reward = { 6636 } },
    [1526] = { xp = 196, reward = { 6654 } },
    [1527] = { xp = 196, reward = { 5176 } },
    [1528] = { xp = 80 },
    [1529] = { xp = 80 },
    [1530] = { xp = 45 },
    [1531] = { xp = 250, reward = { 5178 } },
    [1532] = { xp = 250, reward = { 5178 } },
    [1534] = { xp = 140 },
    [1535] = { xp = 85 },
    [1536] = { xp = 130 },
    [1559] = { reward = { 6672 } },
    [1560] = { xp = 600, choice = { 9638, 9642 } },
    [1578] = { xp = 225, reward = { 3609 } },
    [1579] = { xp = 113 },
    [1580] = { xp = 225, reward = { { 6811, 20 } } },
    [1581] = { xp = 700, reward = { { 2449, 6 }, { 785, 6 } } },
    [1582] = { xp = 140, reward = { 6710 } },
    [1598] = { xp = 350 },
    [1599] = { xp = 350 },
    [1618] = { xp = 120, reward = { 6735 } },
    [1638] = { xp = 100 },
    [1639] = { xp = 100 },
    [1640] = { xp = 200 },
    [1641] = { reward = { 6775 } },
    [1642] = { xp = 25 },
    [1643] = { xp = 113 },
    [1644] = { xp = 147 },
    [1645] = { reward = { 6916 } },
    [1646] = { xp = 25 },
    [1647] = { xp = 113 },
    [1648] = { xp = 147 },
    [1649] = { xp = 40 },
    [1650] = { xp = 190 },
    [1651] = { xp = 100 },
    [1652] = { xp = 260, reward = { 9607 } },
    [1653] = { xp = 85 },
    [1654] = { xp = 85 },
    [1655] = { reward = { 6993 } },
    [1665] = { xp = 400 },
    [1666] = { xp = 400 },
    [1667] = { xp = 850, choice = { 6979, 6983, 6980, 6985 } },
    [1678] = { xp = 550 },
    [1679] = { xp = 100 },
    [1680] = { xp = 50 },
    [1681] = { xp = 325 },
    [1682] = { xp = 650, choice = { 6978, 6982, 6981, 6984 } },
    [1683] = { xp = 850 },
    [1684] = { xp = 100 },
    [1685] = { xp = 400 },
    [1686] = { xp = 850 },
    [1688] = { xp = 650 },
    [1689] = { xp = 650 },
    [1690] = { xp = 360 },
    [1691] = { xp = 380 },
    [1692] = { xp = 400 },
    [1693] = { xp = 650, choice = { 6966, 6968, 6969, 6967 } },
    [1698] = { xp = 15 },
    [1699] = { xp = 130 },
    [1700] = { xp = 55 },
    [1701] = { xp = 230 },
    [1702] = { xp = 45, reward = { 6970 } },
    [1703] = { xp = 120 },
    [1704] = { xp = 55 },
    [1705] = { xp = 230 },
    [1706] = { xp = 310, reward = { 6971 } },
    [1707] = { xp = 280, reward = { 8484 } },
    [1708] = { xp = 180 },
    [1709] = { xp = 310, reward = { 6974 } },
    [1710] = { xp = 190 },
    [1711] = { xp = 310, reward = { 6973 } },
    [1712] = { xp = 240 },
    [1713] = { xp = 240 },
    [1714] = { reward = { 6851 } },
    [1715] = { xp = 400 },
    [1716] = { xp = 80 },
    [1717] = { xp = 40 },
    [1718] = { xp = 60 },
    [1719] = { xp = 250 },
    [1738] = { xp = 160 },
    [1739] = { xp = 120, reward = { 22243 } },
    [1740] = { xp = 260, choice = { 6898, 15109 } },
    [1758] = { xp = 60 },
    [1778] = { xp = 41 },
    [1780] = { xp = 41 },
    [1782] = { xp = 340, reward = { 6972 } },
    [1783] = { xp = 115 },
    [1784] = { xp = 115 },
    [1785] = { xp = 196 },
    [1786] = { xp = 115 },
    [1787] = { xp = 115 },
    [1788] = { xp = 196 },
    [1789] = { reward = { 6866 } },
    [1790] = { reward = { 6866 } },
    [1791] = { xp = 25 },
    [1792] = { xp = 390, choice = { 6975, 6977, 6976 } },
    [1793] = { reward = { 6776 } },
    [1794] = { reward = { 6776 } },
    [1795] = { xp = 250, reward = { 22244 } },
    [1796] = { xp = 250 },
    [1798] = { xp = 60 },
    [1799] = { xp = 320 },
    [1801] = { xp = 60 },
    [1802] = { xp = 250 },
    [1803] = { xp = 60 },
    [1804] = { xp = 250 },
    [1805] = { xp = 250 },
    [1806] = { xp = 220, reward = { 6953 } },
    [1818] = { xp = 100 },
    [1819] = { xp = 850 },
    [1820] = { xp = 200 },
    [1821] = { xp = 325 },
    [1822] = { xp = 450, choice = { 7115, 7117, 7116, 7118 } },
    [1823] = { xp = 15 },
    [1824] = { xp = 160, reward = { 7120 } },
    [1825] = { xp = 80 },
    [1838] = { xp = 370 },
    [1839] = { xp = 120 },
    [1840] = { xp = 120 },
    [1841] = { xp = 120 },
    [1842] = { xp = 120 },
    [1843] = { xp = 190, reward = { 7129 } },
    [1844] = { xp = 120 },
    [1845] = { xp = 190, reward = { 7130 } },
    [1846] = { xp = 120 },
    [1847] = { xp = 190, reward = { 7132 } },
    [1848] = { xp = 310, reward = { 7133 } },
    [1858] = { xp = 74, reward = { 7298 } },
    [1859] = { xp = 200 },
    [1860] = { xp = 400 },
    [1861] = { xp = 850, choice = { 7508, 9513 } },
    [1878] = { reward = { 8484 } },
    [1879] = { xp = 100 },
    [1880] = { xp = 850, choice = { 7507, 9514 } },
    [1881] = { xp = 100 },
    [1882] = { xp = 850, choice = { 7507, 9514 } },
    [1883] = { xp = 100 },
    [1884] = { xp = 850, choice = { 7508, 9513 } },
    [1885] = { xp = 200 },
    [1886] = { xp = 115 },
    [1898] = { xp = 41 },
    [1899] = { xp = 41 },
    [1918] = { xp = 55 },
    [1919] = { xp = 10 },
    [1920] = { xp = 120 },
    [1921] = { xp = 80 },
    [1938] = { xp = 230 },
    [1939] = { xp = 110 },
    [1940] = { xp = 160 },
    [1941] = { xp = 110, reward = { 7509 } },
    [1942] = { xp = 210, choice = { 7511, 9516 } },
    [1943] = { xp = 20 },
    [1944] = { xp = 210 },
    [1945] = { xp = 160 },
    [1946] = { xp = 210, choice = { 7512, 9515 } },
    [1947] = { xp = 30 },
    [1948] = { xp = 320 },
    [1949] = { xp = 150 },
    [1950] = { xp = 190 },
    [1951] = { xp = 320 },
    [1952] = { xp = 320, choice = { 7514, 11263, 7513 } },
    [1953] = { xp = 30 },
    [1954] = { xp = 240 },
    [1955] = { xp = 240 },
    [1956] = { xp = 390 },
    [1957] = { xp = 240 },
    [1958] = { xp = 320, choice = { 7515, 9517 } },
    [1959] = { xp = 10 },
    [1960] = { xp = 120 },
    [1961] = { xp = 80 },
    [1962] = { xp = 110, reward = { 7510 } },
    [1963] = { xp = 115 },
    [1978] = { xp = 147, reward = { 7298 } },
    [1998] = { xp = 90 },
    [1999] = { xp = 160 },
    [2038] = { xp = 110, reward = { 12522 } },
    [2039] = { xp = 25 },
    [2040] = { xp = 160, choice = { 7606, 7607 } },
    [2041] = { xp = 25 },
    [2078] = { xp = 120, reward = { { 5996, 5 } } },
    [2098] = { xp = 160 },
    [2118] = { xp = 125 },
    [2138] = { xp = 120 },
    [2139] = { xp = 140, choice = { 7738, 7739 } },
    [2158] = { xp = 100, choice = { { 4656, 5 }, { 159, 5 } } },
    [2159] = { xp = 100, choice = { { 2070, 5 }, { 159, 5 } } },
    [2160] = { xp = 100, choice = { { 117, 5 }, { 159, 5 } } },
    [2161] = { xp = 100, choice = { { 4540, 5 }, { 159, 5 } } },
    [2178] = { xp = 225, reward = { 5486, { 5477, 5 } } },
    [2203] = { xp = 380 },
    [2205] = { xp = 200 },
    [2206] = { xp = 850, reward = { 7298 } },
    [2218] = { xp = 400 },
    [2238] = { xp = 850 },
    [2239] = { xp = 850, reward = { 7298 } },
    [2241] = { xp = 400 },
    [2242] = { xp = 850, reward = { 7298 } },
    [2258] = { xp = 300 },
    [2259] = { xp = 10 },
    [2260] = { xp = 60 },
    [2281] = { xp = 10 },
    [2282] = { xp = 160, reward = { 7907 } },
    [2298] = { xp = 10 },
    [2299] = { xp = 10 },
    [2300] = { xp = 10 },
    [2358] = { xp = 180, reward = { { 7676, 10 } } },
    [2359] = { xp = 200, reward = { 18160 } },
    [2360] = { xp = 40 },
    [2378] = { xp = 10 },
    [2380] = { xp = 10 },
    [2381] = { xp = 140, reward = { { 7676, 10 } } },
    [2382] = { xp = 10 },
    [2383] = { xp = 50 },
    [2399] = { xp = 100, reward = { { 5205, 5 } } },
    [2438] = { xp = 400 },
    [2439] = { xp = 40, reward = { 9587 }, choice = { { 3928, 5 }, { 6149, 5 } } },
    [2440] = { xp = 40, reward = { 9587 }, choice = { { 3928, 5 }, { 6149, 5 } } },
    [2458] = { xp = 120, reward = { 8066 } },
    [2459] = { xp = 900 },
    [2460] = { xp = 15 },
    [2478] = { xp = 200, reward = { 18160 } },
    [2479] = { xp = 110 },
    [2480] = { xp = 15, reward = { 8095 } },
    [2498] = { xp = 100 },
    [2499] = { xp = 1000, choice = { 5458, 5589 } },
    [2500] = { xp = 300 },
    [2501] = { xp = 380 },
    [2518] = { xp = 300 },
    [2519] = { xp = 100 },
    [2520] = { xp = 225, choice = { 9600, 9601 } },
    [2521] = { xp = 8450, reward = { 10752 } },
    [2522] = { reward = { 10752 } },
    [2541] = { xp = 700 },
    [2561] = { xp = 1100, choice = { 9598, 18957 } },
    [2581] = { xp = 470, reward = { 8410 } },
    [2582] = { reward = { 8410 } },
    [2583] = { xp = 470, reward = { 8411 } },
    [2584] = { reward = { 8411 } },
    [2585] = { xp = 470, reward = { 8412 } },
    [2586] = { reward = { 8412 } },
    [2601] = { xp = 470, reward = { 8423 } },
    [2602] = { reward = { 8423 } },
    [2603] = { xp = 470, reward = { 8424 } },
    [2604] = { reward = { 8424 } },
    [2605] = { xp = 460 },
    [2606] = { xp = 45 },
    [2608] = { xp = 15 },
    [2609] = { xp = 120, reward = { 8432 } },
    [2621] = { xp = 120 },
    [2622] = { xp = 120 },
    [2623] = { xp = 5650 },
    [2641] = { xp = 460 },
    [2661] = { xp = 45 },
    [2662] = { reward = { { 8529, 5 } } },
    [2681] = { xp = 7550 },
    [2701] = { xp = 6000, reward = { 10659 } },
    [2702] = { xp = 3000 },
    [2721] = { xp = 6200 },
    [2741] = { xp = 420, reward = { 8647 } },
    [2742] = { xp = 420 },
    [2743] = { xp = 3300 },
    [2744] = { xp = 6600 },
    [2745] = { xp = 25 },
    [2746] = { xp = 65 },
    [2747] = { reward = { 9541 } },
    [2748] = { reward = { 9540 } },
    [2749] = { reward = { 9539 } },
    [2751] = { xp = 260, reward = { 7979 } },
    [2752] = { xp = 260, reward = { 7978 } },
    [2753] = { xp = 280, reward = { 7981 } },
    [2754] = { xp = 280, reward = { 7980 } },
    [2755] = { xp = 30, reward = { 7982 } },
    [2756] = { xp = 320, reward = { 7994 } },
    [2757] = { xp = 160 },
    [2758] = { xp = 320, reward = { 9367 } },
    [2759] = { xp = 160 },
    [2760] = { xp = 320 },
    [2761] = { xp = 390, reward = { 7983 } },
    [2762] = { xp = 390, reward = { 7984 } },
    [2763] = { xp = 390, reward = { 7985 } },
    [2764] = { xp = 290 },
    [2765] = { xp = 390, reward = { 8703 } },
    [2766] = { xp = 390 },
    [2767] = { xp = 490, choice = { 9647, 9648 } },
    [2768] = { xp = 625, choice = { 9533, 9534 } },
    [2769] = { xp = 40 },
    [2770] = { xp = 700, reward = { 11122 } },
    [2771] = { xp = 390 },
    [2772] = { xp = 390 },
    [2773] = { xp = 390 },
    [2781] = { xp = 500 },
    [2782] = { xp = 210 },
    [2783] = { xp = 4500 },
    [2784] = { xp = 45 },
    [2801] = { xp = 600 },
    [2821] = { xp = 410, choice = { 9630, 9631 } },
    [2822] = { xp = 410, choice = { 9633, 9632 } },
    [2841] = { xp = 280, choice = { 9623, 9624, 9625 } },
    [2842] = { xp = 25 },
    [2843] = { reward = { 9173 } },
    [2844] = { xp = 340 },
    [2845] = { xp = 460, choice = { 9656, 9657 } },
    [2846] = { xp = 600, reward = { 9527, 9531 } },
    [2847] = { xp = 200 },
    [2848] = { xp = 290, reward = { 8403 } },
    [2849] = { xp = 290, reward = { 8404 } },
    [2850] = { xp = 290, reward = { 8405 } },
    [2851] = { xp = 290, reward = { 8406 } },
    [2852] = { xp = 290, reward = { 8407 } },
    [2853] = { xp = 390, reward = { 8408 } },
    [2854] = { xp = 200 },
    [2855] = { xp = 290, reward = { 8403 } },
    [2856] = { xp = 290, reward = { 8404 } },
    [2857] = { xp = 290, reward = { 8405 } },
    [2858] = { xp = 290, reward = { 8406 } },
    [2859] = { xp = 290, reward = { 8407 } },
    [2860] = { xp = 390, reward = { 8408 } },
    [2861] = { xp = 40 },
    [2862] = { xp = 260 },
    [2863] = { xp = 270 },
    [2864] = { xp = 40 },
    [2865] = { xp = 390 },
    [2866] = { xp = 270 },
    [2867] = { xp = 180 },
    [2869] = { xp = 270 },
    [2870] = { xp = 290 },
    [2871] = { xp = 390, choice = { 9663, 9664 } },
    [2872] = { xp = 40 },
    [2873] = { xp = 390 },
    [2874] = { xp = 390, choice = { 9636, 9637 } },
    [2875] = { xp = 390 },
    [2876] = { xp = 490 },
    [2877] = { xp = 440 },
    [2879] = { xp = 470, reward = { 9307 } },
    [2880] = { xp = 390 },
    [2902] = { xp = 180 },
    [2903] = { xp = 360, choice = { 9661, 9662 } },
    [2904] = { xp = 250, choice = { 9535, 9536 } },
    [2922] = { xp = 270 },
    [2923] = { xp = 20 },
    [2924] = { xp = 310 },
    [2925] = { xp = 25 },
    [2926] = { xp = 220 },
    [2927] = { xp = 20 },
    [2928] = { xp = 250, choice = { 9608, 9609 } },
    [2929] = { xp = 280, choice = { 9623, 9624, 9625 } },
    [2930] = { xp = 370, reward = { 9605, 9604 } },
    [2931] = { xp = 25 },
    [2932] = { xp = 350 },
    [2933] = { xp = 360 },
    [2934] = { xp = 390 },
    [2935] = { xp = 290 },
    [2936] = { xp = 490 },
    [2937] = { xp = 8450 },
    [2938] = { xp = 8450, choice = { 9649, 9650, 10686 } },
    [2939] = { xp = 40 },
    [2940] = { xp = 40 },
    [2941] = { xp = 110 },
    [2942] = { xp = 470, choice = { 9654, 9655 } },
    [2943] = { xp = 330 },
    [2944] = { xp = 440 },
    [2946] = { xp = 470 },
    [2947] = { xp = 270 },
    [2948] = { xp = 275, reward = { 9538 } },
    [2949] = { xp = 270 },
    [2950] = { xp = 275, reward = { 9588 } },
    [2952] = { xp = 250, reward = { 9363 } },
    [2953] = { reward = { 9363 } },
    [2954] = { xp = 470 },
    [2962] = { xp = 250 },
    [2963] = { xp = 45 },
    [2964] = { xp = 470 },
    [2965] = { xp = 45 },
    [2966] = { xp = 470 },
    [2967] = { xp = 45 },
    [2968] = { xp = 470 },
    [2969] = { xp = 320 },
    [2970] = { xp = 320 },
    [2972] = { xp = 525, choice = { 10705, 10706 } },
    [2973] = { xp = 390 },
    [2974] = { xp = 390 },
    [2975] = { xp = 270 },
    [2976] = { xp = 490, choice = { 11858, 11859 } },
    [2977] = { xp = 45 },
    [2978] = { xp = 180 },
    [2979] = { xp = 410 },
    [2980] = { xp = 380 },
    [2981] = { xp = 90 },
    [2982] = { xp = 380 },
    [2983] = { xp = 400 },
    [2984] = { xp = 400 },
    [2985] = { xp = 80 },
    [2986] = { xp = 80 },
    [2987] = { xp = 360, choice = { 9658, 9660 } },
    [2988] = { xp = 390 },
    [2989] = { xp = 440 },
    [2990] = { xp = 210 },
    [2991] = { xp = 525 },
    [2992] = { xp = 110 },
    [2993] = { xp = 210 },
    [2994] = { xp = 1450, choice = { 9651, 9652 } },
    [2995] = { xp = 320 },
    [2996] = { xp = 60 },
    [2997] = { xp = 25 },
    [2998] = { xp = 50 },
    [2999] = { xp = 25 },
    [3000] = { xp = 50 },
    [3001] = { xp = 60 },
    [3002] = { xp = 210 },
    [3022] = { xp = 210 },
    [3042] = { xp = 390 },
    [3062] = { xp = 600, choice = { 9665, 9666 } },
    [3063] = { xp = 360 },
    [3065] = { xp = 50 },
    [3082] = { xp = 50 },
    [3083] = { xp = 50 },
    [3084] = { xp = 50 },
    [3085] = { xp = 50 },
    [3086] = { xp = 50 },
    [3087] = { xp = 50 },
    [3088] = { xp = 50 },
    [3089] = { xp = 50 },
    [3090] = { xp = 50 },
    [3091] = { xp = 50 },
    [3092] = { xp = 50 },
    [3093] = { xp = 50 },
    [3094] = { xp = 50 },
    [3095] = { xp = 50 },
    [3096] = { xp = 50 },
    [3097] = { xp = 50 },
    [3098] = { xp = 50 },
    [3099] = { xp = 50 },
    [3100] = { xp = 50 },
    [3101] = { xp = 50 },
    [3102] = { xp = 50 },
    [3103] = { xp = 50 },
    [3104] = { xp = 50 },
    [3105] = { xp = 50 },
    [3106] = { xp = 50 },
    [3107] = { xp = 50 },
    [3108] = { xp = 50 },
    [3109] = { xp = 50 },
    [3110] = { xp = 50 },
    [3111] = { xp = 50 },
    [3112] = { xp = 50 },
    [3113] = { xp = 50 },
    [3114] = { xp = 50 },
    [3115] = { xp = 50 },
    [3116] = { xp = 50 },
    [3117] = { xp = 50 },
    [3118] = { xp = 50 },
    [3119] = { xp = 50 },
    [3120] = { xp = 50 },
    [3121] = { xp = 200 },
    [3122] = { xp = 95 },
    [3123] = { xp = 420 },
    [3124] = { xp = 420 },
    [3125] = { xp = 390 },
    [3126] = { xp = 470 },
    [3127] = { xp = 470 },
    [3128] = { xp = 470 },
    [3129] = { xp = 470, choice = { 9684, 9686, 9683, 10652 } },
    [3130] = { xp = 35 },
    [3141] = { xp = 600 },
    [3161] = { xp = 440, choice = { 10827, 10826 } },
    [3181] = { xp = 550 },
    [3182] = { xp = 440 },
    [3201] = { xp = 440, reward = { 5396 } },
    [3221] = { xp = 25 },
    [3261] = { xp = 15 },
    [3281] = { xp = 140, choice = { 11853, 2694 } },
    [3301] = { xp = 110, choice = { 10820, 10821 } },
    [3321] = { xp = 700, reward = { 10418 } },
    [3341] = { xp = 430, reward = { 10823, 10824 } },
    [3362] = { xp = 470 },
    [3366] = { xp = 260 },
    [3367] = { xp = 440 },
    [3368] = { xp = 440 },
    [3369] = { xp = 200, choice = { 10657, 10658 } },
    [3370] = { xp = 200, choice = { 10657, 10658 } },
    [3371] = { xp = 5650 },
    [3372] = { xp = 2050 },
    [3374] = { xp = 550 },
    [3377] = { xp = 45 },
    [3378] = { xp = 600, choice = { 10745, 10746 } },
    [3379] = { xp = 470, reward = { 10461 } },
    [3381] = { xp = 220 },
    [3385] = { xp = 470, reward = { 10462, 10479 } },
    [3402] = { xp = 470, reward = { 10463 } },
    [3441] = { xp = 45 },
    [3442] = { xp = 440 },
    [3443] = { xp = 440 },
    [3444] = { xp = 975 },
    [3445] = { xp = 725 },
    [3448] = { xp = 200 },
    [3449] = { xp = 1000 },
    [3450] = { xp = 200 },
    [3451] = { xp = 200, reward = { 10444 } },
    [3452] = { xp = 470 },
    [3453] = { xp = 45 },
    [3454] = { xp = 470, reward = { 10515 } },
    [3461] = { xp = 3050, choice = { 10707, 10708 } },
    [3462] = { xp = 45 },
    [3463] = { xp = 3050, choice = { 10742, 10743, 10744 } },
    [3481] = { xp = 45, reward = { 10569 } },
    [3482] = { xp = 25 },
    [3483] = { reward = { 10444 } },
    [3501] = { xp = 5650, reward = { 12122 } },
    [3502] = { reward = { 12122 } },
    [3504] = { xp = 1600 },
    [3505] = { xp = 2350 },
    [3506] = { xp = 4350 },
    [3507] = { xp = 7300, choice = { 10709, 11120 } },
    [3508] = { xp = 3100 },
    [3509] = { xp = 6200 },
    [3510] = { xp = 6200 },
    [3511] = { xp = 3100 },
    [3512] = { xp = 4200 },
    [3513] = { xp = 260 },
    [3514] = { xp = 300, choice = { 10653, 10654 } },
    [3517] = { xp = 2050 },
    [3518] = { xp = 1000 },
    [3520] = { xp = 380 },
    [3523] = { xp = 30 },
    [3524] = { xp = 115 },
    [3525] = { xp = 430, reward = { 10710 } },
    [3526] = { xp = 40 },
    [3527] = { xp = 525 },
    [3541] = { xp = 1000 },
    [3542] = { xp = 1000 },
    [3561] = { xp = 1000 },
    [3562] = { xp = 1500 },
    [3563] = { xp = 1500 },
    [3564] = { xp = 1500 },
    [3565] = { xp = 1500 },
    [3566] = { xp = 3050, choice = { 10740, 10741, 10739 } },
    [3568] = { xp = 1000 },
    [3569] = { xp = 200 },
    [3570] = { xp = 2050 },
    [3601] = { xp = 3950, reward = { { 10830, 3 } } },
    [3602] = { xp = 7750 },
    [3621] = { xp = 4650 },
    [3625] = { xp = 625, choice = { 10697, 10698, 10696 } },
    [3626] = { xp = 1550 },
    [3627] = { xp = 8300 },
    [3628] = { xp = 9950, reward = { 10778, 10779, 10959 } },
    [3629] = { xp = 40 },
    [3630] = { xp = 40 },
    [3631] = { xp = 30 },
    [3632] = { xp = 40 },
    [3633] = { xp = 40 },
    [3634] = { xp = 40 },
    [3635] = { xp = 40 },
    [3636] = { xp = 430, reward = { 10823, 10824 } },
    [3637] = { xp = 40 },
    [3638] = { xp = 40 },
    [3639] = { xp = 320, reward = { 10791 } },
    [3640] = { xp = 40 },
    [3641] = { xp = 320, reward = { 10790 } },
    [3642] = { xp = 40 },
    [3643] = { xp = 320, reward = { 10790 } },
    [3644] = { reward = { 10791 } },
    [3645] = { reward = { 10790 } },
    [3646] = { reward = { 10791 } },
    [3647] = { reward = { 10790 } },
    [3681] = { xp = 50 },
    [3701] = { xp = 4350, reward = { 12102 } },
    [3702] = { xp = 430 },
    [3741] = { xp = 140 },
    [3761] = { xp = 470 },
    [3762] = { xp = 45 },
    [3763] = { xp = 45 },
    [3764] = { xp = 470 },
    [3765] = { xp = 150 },
    [3781] = { xp = 45, reward = { { 11022, 20 } } },
    [3782] = { xp = 45, reward = { { 11022, 20 } } },
    [3783] = { xp = 4350 },
    [3784] = { xp = 45 },
    [3785] = { xp = 470, reward = { 11887 } },
    [3786] = { xp = 470, reward = { 11887 } },
    [3787] = { xp = 120 },
    [3789] = { xp = 45 },
    [3790] = { xp = 45 },
    [3801] = { xp = 200 },
    [3802] = { xp = 2050, reward = { 11000 } },
    [3803] = { reward = { 11887 } },
    [3804] = { reward = { 11887 } },
    [3821] = { xp = 2050 },
    [3822] = { xp = 3150, reward = { 11869 } },
    [3823] = { xp = 2050 },
    [3824] = { xp = 3150 },
    [3825] = { xp = 3150, choice = { 11867, 11868 } },
    [3841] = { xp = 110 },
    [3842] = { xp = 210 },
    [3843] = { xp = 420 },
    [3844] = { xp = 500 },
    [3845] = { xp = 2050 },
    [3881] = { xp = 3150 },
    [3882] = { xp = 975, choice = { 11908, 11909 } },
    [3883] = { xp = 2050 },
    [3884] = { xp = 360 },
    [3906] = { xp = 2050 },
    [3907] = { xp = 7300, choice = { 12113, 12114, 12112, 12115 } },
    [3908] = { xp = 2050 },
    [3909] = { xp = 2050 },
    [3912] = { xp = 2050 },
    [3913] = { xp = 1000 },
    [3914] = { xp = 2050 },
    [3921] = { xp = 63 },
    [3922] = { xp = 110 },
    [3923] = { xp = 35 },
    [3924] = { xp = 180, choice = { 11855, 11854 } },
    [3941] = { xp = 500 },
    [3942] = { xp = 4350 },
    [3961] = { xp = 2150 },
    [3962] = { xp = 7300, reward = { 11905 }, choice = { 11902, 11904 } },
    [3981] = { xp = 2050 },
    [3982] = { xp = 4350 },
    [4001] = { xp = 5450 },
    [4002] = { xp = 430 },
    [4003] = { xp = 8050 },
    [4004] = { xp = 9950, choice = { 12544, 12545 } },
    [4005] = { xp = 4350 },
    [4021] = { xp = 200 },
    [4022] = { xp = 4350 },
    [4023] = { xp = 4350 },
    [4024] = { xp = 6200, choice = { 12066, 12082, 12083 } },
    [4041] = { reward = { { 11243, 3 } } },
    [4061] = { xp = 4350 },
    [4062] = { xp = 1100 },
    [4063] = { xp = 6200, choice = { 12109, 12110, 12108, 12111 } },
    [4081] = { xp = 2050 },
    [4082] = { xp = 4350 },
    [4083] = { xp = 5650 },
    [4084] = { xp = 4350 },
    [4101] = { xp = 5650 },
    [4102] = { xp = 5650 },
    [4103] = { reward = { { 11516, 2 } } },
    [4104] = { reward = { { 11516, 2 } } },
    [4105] = { reward = { { 11516, 2 } } },
    [4106] = { reward = { { 11516, 2 } } },
    [4107] = { reward = { { 11516, 2 } } },
    [4108] = { reward = { { 11516, 2 } } },
    [4109] = { reward = { { 11516, 2 } } },
    [4110] = { reward = { { 11516, 2 } } },
    [4111] = { reward = { { 11516, 2 } } },
    [4112] = { reward = { { 11516, 2 } } },
    [4120] = { xp = 2050 },
    [4121] = { xp = 7750 },
    [4122] = { xp = 6200 },
    [4123] = { xp = 5650 },
    [4124] = { xp = 35 },
    [4125] = { xp = 270 },
    [4126] = { xp = 7050, reward = { { 12003, 10 } }, choice = { 11964, 12000 } },
    [4127] = { xp = 35 },
    [4128] = { xp = 550 },
    [4129] = { xp = 35 },
    [4130] = { xp = 35 },
    [4131] = { xp = 280 },
    [4132] = { xp = 7750, reward = { 12059 } },
    [4133] = { xp = 550 },
    [4134] = { xp = 5650, reward = { { 3928, 5 }, { 6149, 5 } }, choice = { 11964, 12000 } },
    [4135] = { xp = 310 },
    [4136] = { xp = 1600, choice = { 11865, 11963, 12049 } },
    [4141] = { xp = 2050 },
    [4142] = { xp = 1500 },
    [4144] = { xp = 2350 },
    [4145] = { xp = 2050 },
    [4146] = { xp = 2050 },
    [4147] = { xp = 1000 },
    [4148] = { xp = 2350, reward = { 11320 } },
    [4161] = { xp = 650, reward = { 5482, { 5472, 3 } } },
    [4181] = { xp = 40 },
    [4182] = { xp = 4350 },
    [4183] = { xp = 3300 },
    [4184] = { xp = 3300 },
    [4185] = { xp = 430 },
    [4186] = { xp = 4350 },
    [4201] = { xp = 4350, choice = { 11962, 11866 } },
    [4223] = { xp = 430 },
    [4224] = { xp = 430 },
    [4241] = { xp = 4350 },
    [4242] = { xp = 4350, choice = { 12018, 12021, 12041 } },
    [4243] = { xp = 1600 },
    [4244] = { xp = 2350 },
    [4245] = { xp = 3950 },
    [4261] = { xp = 7300, choice = { 11873, 11874 } },
    [4262] = { xp = 2050 },
    [4263] = { xp = 5800, choice = { 12113, 12114, 12112, 12115 } },
    [4264] = { xp = 6200 },
    [4265] = { xp = 410 },
    [4266] = { xp = 600, choice = { 11856, 11857 } },
    [4267] = { xp = 40 },
    [4281] = { xp = 280 },
    [4282] = { xp = 6200 },
    [4283] = { xp = 5800 },
    [4284] = { xp = 3150 },
    [4285] = { xp = 2350 },
    [4286] = { xp = 5800, reward = { 11883 } },
    [4287] = { xp = 2350 },
    [4288] = { xp = 2350 },
    [4289] = { xp = 5650 },
    [4290] = { xp = 3150 },
    [4291] = { xp = 3150 },
    [4292] = { xp = 7300, choice = { 11876, 11882 } },
    [4293] = { xp = 2050 },
    [4294] = { xp = 5800 },
    [4296] = { xp = 240 },
    [4297] = { xp = 420 },
    [4298] = { xp = 45, reward = { 11474 } },
    [4300] = { xp = 2050, choice = { 11862, 11863, 11864 } },
    [4301] = { xp = 5650, choice = { 11906, 11907 } },
    [4321] = { xp = 320, reward = { 11482 } },
    [4322] = { xp = 7750, reward = { 12065 }, choice = { 12061, 12062 } },
    [4341] = { xp = 6400 },
    [4342] = { xp = 1600 },
    [4361] = { xp = 6400 },
    [4362] = { xp = 8050 },
    [4363] = { xp = 9650, choice = { 12548, 12543 } },
    [4381] = { reward = { { 11562, 6 } } },
    [4382] = { reward = { { 11563, 6 } } },
    [4383] = { reward = { { 11564, 6 } } },
    [4384] = { reward = { { 11565, 6 } } },
    [4385] = { reward = { { 11566, 6 } } },
    [4386] = { reward = { { 11567, 6 } } },
    [4421] = { xp = 4350 },
    [4441] = { xp = 4350 },
    [4442] = { xp = 4350, reward = { 11445 } },
    [4449] = { xp = 390 },
    [4450] = { xp = 500, choice = { 11860, 11861 } },
    [4451] = { xp = 525 },
    [4463] = { reward = { 11622 } },
    [4481] = { reward = { 11642 } },
    [4482] = { reward = { 11643 } },
    [4483] = { reward = { 11644 } },
    [4484] = { choice = { 11647, 11648, 11649, 11645, 11646 } },
    [4485] = { xp = 30 },
    [4486] = { xp = 30 },
    [4487] = { xp = 30 },
    [4488] = { xp = 30 },
    [4489] = { xp = 30 },
    [4490] = { xp = 30 },
    [4491] = { xp = 5650, choice = { 11910, 11911, 11913 } },
    [4492] = { xp = 2800 },
    [4493] = { xp = 320 },
    [4494] = { xp = 320 },
    [4496] = { xp = 3150 },
    [4501] = { xp = 5650, choice = { 11918, 11919 } },
    [4502] = { xp = 5650 },
    [4503] = { xp = 975, choice = { 11915, 11916, 11917 } },
    [4504] = { xp = 4350 },
    [4505] = { xp = 4350 },
    [4506] = { xp = 4350 },
    [4507] = { xp = 4350 },
    [4508] = { xp = 430 },
    [4509] = { xp = 430 },
    [4510] = { xp = 6500, choice = { 11870, 11871, 11872 } },
    [4511] = { xp = 6500, choice = { 11870, 11871, 11872 } },
    [4512] = { xp = 2550 },
    [4513] = { xp = 5450, choice = { 12050, 12051 } },
    [4521] = { xp = 5800 },
    [4542] = { xp = 50 },
    [4561] = { reward = { 15102 } },
    [4581] = { xp = 60 },
    [4603] = { reward = { 9363 } },
    [4604] = { reward = { 9363 } },
    [4605] = { xp = 250, reward = { 9363 } },
    [4606] = { xp = 250, reward = { 9363 } },
    [4621] = { xp = 995, reward = { 12185 } },
    [4642] = { xp = 7050, choice = { 15702, 15703 } },
    [4661] = { reward = { 15103 } },
    [4681] = { xp = 125, choice = { 15398, 15399, 15400 } },
    [4701] = { xp = 6400, choice = { 15824, 15825, 15827 } },
    [4721] = { xp = 6400 },
    [4722] = { xp = 74 },
    [4723] = { xp = 74 },
    [4724] = { xp = 6400, choice = { 15824, 15825, 15827 } },
    [4725] = { xp = 55 },
    [4726] = { xp = 2050 },
    [4727] = { xp = 55 },
    [4728] = { xp = 63 },
    [4729] = { xp = 6400, reward = { 12264 } },
    [4730] = { xp = 60 },
    [4731] = { xp = 75 },
    [4732] = { xp = 75 },
    [4733] = { xp = 75 },
    [4734] = { xp = 8300, reward = { 12144 } },
    [4735] = { xp = 9950 },
    [4736] = { xp = 65 },
    [4737] = { xp = 65 },
    [4738] = { xp = 65 },
    [4739] = { xp = 65 },
    [4740] = { xp = 170, choice = { 5315, 15403, 15404 } },
    [4741] = { xp = 6200 },
    [4742] = { xp = 8300 },
    [4743] = { xp = 9950, reward = { 12344 } },
    [4761] = { xp = 10 },
    [4762] = { xp = 80 },
    [4763] = { xp = 170, choice = { 15204, 15202, 15203 } },
    [4764] = { xp = 1650 },
    [4765] = { xp = 6600, choice = { 15861, 15860 } },
    [4766] = { xp = 650 },
    [4767] = { xp = 180, reward = { { 4265, 2 } } },
    [4768] = { xp = 8300, choice = { 15861, 15860 } },
    [4769] = { xp = 650 },
    [4770] = { xp = 240 },
    [4771] = { xp = 9950, choice = { 15853, 15854 } },
    [4781] = { xp = 200 },
    [4782] = { xp = 140 },
    [4783] = { xp = 290 },
    [4784] = { xp = 210 },
    [4785] = { reward = { 12293 } },
    [4786] = { xp = 360, reward = { 6900 } },
    [4787] = { xp = 600 },
    [4788] = { xp = 7750 },
    [4801] = { reward = { { 12450, 3 } } },
    [4802] = { reward = { { 12451, 3 } } },
    [4803] = { reward = { { 12455, 3 } } },
    [4804] = { reward = { { 12457, 3 } } },
    [4805] = { reward = { { 12459, 3 } } },
    [4806] = { reward = { { 12460, 3 } } },
    [4807] = { reward = { { 12458, 3 } } },
    [4808] = { xp = 2150 },
    [4809] = { xp = 4350 },
    [4810] = { xp = 2150, choice = { 15862, 15863 } },
    [4811] = { xp = 63 },
    [4812] = { xp = 63 },
    [4813] = { xp = 125, choice = { 15335, 15396, 15397 } },
    [4821] = { xp = 210 },
    [4841] = { xp = 200 },
    [4842] = { xp = 5800, reward = { 15789 } },
    [4861] = { xp = 3200 },
    [4862] = { xp = 6400, reward = { 12529 } },
    [4863] = { xp = 3200 },
    [4864] = { xp = 6400 },
    [4865] = { xp = 110 },
    [4866] = { xp = 9950, reward = { 15873 } },
    [4867] = { xp = 9950, reward = { 15867 } },
    [4881] = { xp = 230 },
    [4882] = { xp = 3200 },
    [4883] = { xp = 6400, choice = { 15796, 15797 } },
    [4901] = { xp = 4800 },
    [4902] = { xp = 6000, choice = { 16622, 16623 } },
    [4903] = { xp = 8300, choice = { 13958, 13959, 13961, 13962, 13963 } },
    [4904] = { xp = 240, choice = { 15469, 15468 } },
    [4906] = { xp = 4350, reward = { 11875 } },
    [4907] = { xp = 650 },
    [4921] = { xp = 120 },
    [4941] = { xp = 6600 },
    [4961] = { xp = 240, reward = { 12642 } },
    [4962] = { xp = 240 },
    [4963] = { xp = 240 },
    [4964] = { xp = 390, choice = { 15108, 15106 } },
    [4965] = { xp = 140 },
    [4966] = { xp = 230, choice = { 15461, 15462, 15463 } },
    [4967] = { xp = 140 },
    [4968] = { xp = 140 },
    [4969] = { xp = 140 },
    [4971] = { xp = 5800, choice = { 15812, 15813 } },
    [4972] = { xp = 5800, reward = { 12650 } },
    [4973] = { reward = { 12650 } },
    [4974] = { xp = 9950, choice = { 13966, 13968, 13965 } },
    [4975] = { xp = 390, choice = { 15107, 15105 } },
    [4976] = { xp = 160 },
    [4981] = { xp = 6400 },
    [4982] = { xp = 6400 },
    [4983] = { xp = 6400, choice = { 15858, 15859 } },
    [4984] = { xp = 3300 },
    [4985] = { xp = 4350 },
    [4986] = { xp = 5800, reward = { 15804 } },
    [4987] = { xp = 5800, reward = { 15804 } },
    [5001] = { xp = 6400 },
    [5002] = { xp = 6400 },
    [5021] = { xp = 1000 },
    [5022] = { xp = 1000 },
    [5023] = { xp = 1000 },
    [5041] = { xp = 125 },
    [5047] = { xp = 6600 },
    [5048] = { xp = 2050 },
    [5049] = { xp = 2050 },
    [5050] = { xp = 1000 },
    [5051] = { xp = 4350, reward = { 13473 } },
    [5052] = { xp = 130 },
    [5054] = { xp = 5800 },
    [5055] = { xp = 6200 },
    [5056] = { xp = 8300, choice = { 15783, 15782 } },
    [5057] = { xp = 3300, reward = { 15704 } },
    [5060] = { xp = 7050, reward = { 13474, 13475 } },
    [5061] = { xp = 120, reward = { 16608 } },
    [5062] = { xp = 220 },
    [5063] = { reward = { 12752 } },
    [5064] = { xp = 230, choice = { 15457, 15458, 15459 } },
    [5065] = { xp = 7750 },
    [5066] = { xp = 45 },
    [5067] = { reward = { 12756 } },
    [5068] = { reward = { 12757 } },
    [5081] = { xp = 8300, choice = { 13958, 13959, 13961, 13962, 13963 } },
    [5082] = { xp = 5800 },
    [5083] = { xp = 2900 },
    [5084] = { xp = 4350 },
    [5085] = { xp = 4350 },
    [5086] = { xp = 5800 },
    [5087] = { xp = 6000 },
    [5088] = { xp = 230, choice = { 15464, 15465, 15466 } },
    [5089] = { xp = 6600 },
    [5090] = { xp = 45 },
    [5091] = { xp = 45 },
    [5092] = { xp = 2050 },
    [5093] = { xp = 45 },
    [5094] = { xp = 45 },
    [5095] = { xp = 45 },
    [5096] = { xp = 3150 },
    [5097] = { xp = 5800 },
    [5098] = { xp = 5800 },
    [5102] = { xp = 9950, choice = { 13966, 13968, 13965 } },
    [5103] = { xp = 6600 },
    [5121] = { xp = 6400, choice = { 15784, 15786, 15787 } },
    [5123] = { xp = 3200 },
    [5124] = { xp = 8300, reward = { 12699, 12631 } },
    [5125] = { xp = 9950, choice = { 17044, 17045 } },
    [5126] = { xp = 650 },
    [5127] = { xp = 8300, reward = { 12696, { 9224, 5 }, 12849 } },
    [5128] = { xp = 6400 },
    [5141] = { xp = 4200 },
    [5142] = { xp = 2800 },
    [5143] = { xp = 4200 },
    [5144] = { xp = 4200 },
    [5145] = { xp = 4200 },
    [5146] = { xp = 4200 },
    [5147] = { xp = 240, choice = { 15471, 15470 } },
    [5148] = { xp = 4200 },
    [5149] = { xp = 2800 },
    [5150] = { reward = { 15699 } },
    [5151] = { xp = 310, reward = { 15467 } },
    [5152] = { xp = 2900 },
    [5153] = { xp = 4350 },
    [5154] = { xp = 5800 },
    [5155] = { xp = 975 },
    [5156] = { xp = 5450 },
    [5157] = { xp = 1500 },
    [5158] = { xp = 1000 },
    [5159] = { xp = 2150 },
    [5160] = { xp = 6600 },
    [5161] = { xp = 650 },
    [5162] = { xp = 6600 },
    [5163] = { xp = 7750, reward = { 15778 } },
    [5164] = { xp = 650 },
    [5165] = { xp = 5650 },
    [5166] = { xp = 9950, choice = { 12895, 83416 } },
    [5167] = { xp = 9950, choice = { 12903, 12945 } },
    [5168] = { xp = 5800 },
    [5181] = { xp = 6000 },
    [5202] = { xp = 5650 },
    [5203] = { xp = 5650 },
    [5204] = { xp = 4500, reward = { 13562 } },
    [5206] = { xp = 6600 },
    [5210] = { xp = 2900 },
    [5211] = { xp = 5650 },
    [5212] = { xp = 6600 },
    [5213] = { xp = 6600, choice = { 13209, 19812 } },
    [5214] = { xp = 8300, reward = { 13171 } },
    [5215] = { xp = 320 },
    [5216] = { xp = 3150 },
    [5217] = { xp = 1600 },
    [5219] = { xp = 5650 },
    [5220] = { xp = 2800 },
    [5222] = { xp = 5650 },
    [5223] = { xp = 2800 },
    [5225] = { xp = 6200 },
    [5226] = { xp = 3100 },
    [5228] = { xp = 320 },
    [5229] = { xp = 3150 },
    [5230] = { xp = 1600 },
    [5231] = { xp = 5650 },
    [5232] = { xp = 2800 },
    [5233] = { xp = 5650 },
    [5234] = { xp = 2800 },
    [5235] = { xp = 6200 },
    [5236] = { xp = 3100 },
    [5237] = { xp = 9300, reward = { 15799 }, choice = { 15801, 15800 } },
    [5238] = { xp = 9300, reward = { 15799 }, choice = { 15801, 15800 } },
    [5241] = { xp = 2900 },
    [5242] = { xp = 9300, choice = { 15707, 15708, 15709 } },
    [5243] = { xp = 6600, reward = { { 3928, 5 }, { 6149, 5 } }, choice = { 13216, 13217 } },
    [5244] = { xp = 575 },
    [5245] = { xp = 5800 },
    [5246] = { xp = 5800 },
    [5247] = { xp = 6000 },
    [5248] = { xp = 4650 },
    [5249] = { xp = 575 },
    [5251] = { xp = 8300 },
    [5252] = { xp = 4650 },
    [5253] = { xp = 6200, choice = { 15791, 15792, 15795 } },
    [5262] = { xp = 8300 },
    [5263] = { xp = 8300 },
    [5264] = { xp = 6600 },
    [5265] = { xp = 9950, choice = { 13246, 13243, 13249 } },
    [5281] = { xp = 6600 },
    [5282] = { xp = 8300, reward = { 13315 } },
    [5283] = { xp = 320 },
    [5284] = { xp = 320 },
    [5301] = { xp = 320 },
    [5302] = { xp = 320 },
    [5305] = { xp = 8300, reward = { 12824 } },
    [5306] = { xp = 8300, reward = { 12821 } },
    [5307] = { xp = 8300, reward = { 12825 } },
    [5321] = { xp = 160, choice = { 15205, 15206, 15207 } },
    [5341] = { xp = 6600 },
    [5342] = { xp = 8300, reward = { 14022 } },
    [5343] = { xp = 6600 },
    [5344] = { xp = 8300, reward = { 14023 } },
    [5361] = { xp = 210 },
    [5381] = { xp = 290 },
    [5382] = { xp = 6600 },
    [5384] = { xp = 8300, reward = { 13544 }, choice = { 15805, 15806 } },
    [5385] = { xp = 7550, choice = { 15706, 15705 } },
    [5386] = { xp = 210, choice = { { 3858, 3 }, { 4304, 5 }, { 4338, 5 } } },
    [5401] = { xp = 550, reward = { 12846 } },
    [5402] = { reward = { 12844 } },
    [5403] = { reward = { 12844 } },
    [5404] = { reward = { 12844 } },
    [5405] = { xp = 550, reward = { 12846 } },
    [5406] = { reward = { 12844 } },
    [5407] = { reward = { 12844 } },
    [5408] = { reward = { 12844 } },
    [5421] = { reward = { 13546 } },
    [5461] = { xp = 6600 },
    [5462] = { xp = 4950 },
    [5463] = { xp = 6600 },
    [5464] = { xp = 8300 },
    [5465] = { xp = 4950 },
    [5466] = { xp = 9950, reward = { 14002 }, choice = { 13982, 13986, 13984 } },
    [5481] = { xp = 200 },
    [5482] = { xp = 550 },
    [5501] = { xp = 230, reward = { 15690 } },
    [5503] = { xp = 550, reward = { 12846 } },
    [5504] = { xp = 6600 },
    [5505] = { xp = 9950, reward = { 13704 } },
    [5507] = { xp = 6600 },
    [5508] = { reward = { 12844 } },
    [5509] = { reward = { 12844 } },
    [5510] = { reward = { 12844 } },
    [5511] = { xp = 9950, reward = { 13704 } },
    [5513] = { xp = 6600 },
    [5515] = { xp = 6600 },
    [5517] = { xp = 830, reward = { 18182 } },
    [5518] = { xp = 660, reward = { 18258 } },
    [5519] = { reward = { 18258 } },
    [5521] = { xp = 830, reward = { 18182 } },
    [5522] = { xp = 4950 },
    [5524] = { xp = 830, reward = { 18182 } },
    [5525] = { xp = 660 },
    [5526] = { xp = 8300, choice = { 18535, 18536 } },
    [5527] = { xp = 6600 },
    [5528] = { reward = { { 18269, 5 }, { 18284, 5 } } },
    [5529] = { xp = 6200 },
    [5531] = { xp = 1650 },
    [5533] = { xp = 550 },
    [5534] = { xp = 3950 },
    [5535] = { xp = 420 },
    [5536] = { xp = 420 },
    [5537] = { xp = 4500 },
    [5541] = { xp = 550 },
    [5542] = { xp = 5800 },
    [5543] = { xp = 5800 },
    [5544] = { xp = 5800 },
    [5545] = { xp = 800 },
    [5561] = { xp = 200, choice = { 15697, 15698 } },
    [5581] = { xp = 360, choice = { 16794, 16873 } },
    [5601] = { xp = 550 },
    [5621] = { xp = 250, reward = { 16604 } },
    [5622] = { xp = 100 },
    [5623] = { xp = 100 },
    [5624] = { xp = 250, reward = { 16605 } },
    [5625] = { xp = 250, reward = { 16605 } },
    [5626] = { xp = 100 },
    [5628] = { xp = 200 },
    [5629] = { xp = 200 },
    [5630] = { xp = 200 },
    [5631] = { xp = 200 },
    [5632] = { xp = 210 },
    [5633] = { xp = 200 },
    [5635] = { xp = 200 },
    [5636] = { xp = 200 },
    [5637] = { xp = 200 },
    [5638] = { xp = 200 },
    [5640] = { xp = 200 },
    [5642] = { xp = 40 },
    [5643] = { xp = 40 },
    [5644] = { xp = 40 },
    [5645] = { xp = 40 },
    [5646] = { xp = 40 },
    [5647] = { xp = 40 },
    [5648] = { xp = 250, reward = { 16606 } },
    [5649] = { xp = 100 },
    [5650] = { xp = 250, reward = { 16607 } },
    [5651] = { xp = 100 },
    [5654] = { xp = 200 },
    [5655] = { xp = 210 },
    [5656] = { xp = 210 },
    [5657] = { xp = 200 },
    [5659] = { xp = 200 },
    [5660] = { xp = 200 },
    [5661] = { xp = 200 },
    [5662] = { xp = 200 },
    [5663] = { xp = 200 },
    [5673] = { xp = 40 },
    [5674] = { xp = 39 },
    [5675] = { xp = 40 },
    [5677] = { xp = 40 },
    [5678] = { xp = 40 },
    [5713] = { xp = 110 },
    [5721] = { xp = 8300, reward = { 15723 } },
    [5722] = { xp = 90 },
    [5723] = { xp = 110 },
    [5724] = { xp = 150, choice = { 15452, 15453 } },
    [5725] = { xp = 150, choice = { 15449, 15450, 15451 } },
    [5726] = { xp = 225 },
    [5727] = { xp = 113 },
    [5728] = { xp = 120 },
    [5729] = { xp = 10 },
    [5730] = { xp = 150, choice = { 15443, 15445, 15424, 15444 } },
    [5741] = { xp = 270 },
    [5742] = { xp = 575 },
    [5761] = { xp = 120 },
    [5762] = { xp = 130 },
    [5763] = { xp = 130 },
    [5781] = { xp = 6000 },
    [5801] = { xp = 4500 },
    [5802] = { xp = 4500 },
    [5803] = { xp = 4950 },
    [5804] = { xp = 4950 },
    [5821] = { xp = 280, reward = { 15689 } },
    [5845] = { xp = 6200 },
    [5846] = { xp = 6200 },
    [5848] = { xp = 6600 },
    [5861] = { xp = 4950 },
    [5862] = { xp = 6600 },
    [5863] = { xp = 460, choice = { 16738, 16739 } },
    [5881] = { xp = 120 },
    [5882] = { xp = 4200, reward = { { 11516, 2 } } },
    [5883] = { xp = 4200, reward = { { 11516, 2 } } },
    [5884] = { xp = 4200, reward = { { 11516, 2 } } },
    [5885] = { xp = 4200, reward = { { 11516, 2 } } },
    [5886] = { xp = 4200, reward = { { 11516, 2 } } },
    [5887] = { reward = { { 11516, 2 } } },
    [5888] = { reward = { { 11516, 2 } } },
    [5889] = { reward = { { 11516, 2 } } },
    [5890] = { reward = { { 11516, 2 } } },
    [5891] = { reward = { { 11516, 2 } } },
    [5901] = { xp = 5650 },
    [5902] = { xp = 2800 },
    [5903] = { xp = 5650 },
    [5904] = { xp = 2800 },
    [5921] = { xp = 200 },
    [5922] = { xp = 200 },
    [5923] = { xp = 100 },
    [5924] = { xp = 100 },
    [5925] = { xp = 100 },
    [5926] = { xp = 100 },
    [5927] = { xp = 100 },
    [5928] = { xp = 100 },
    [5929] = { xp = 400 },
    [5930] = { xp = 400 },
    [5931] = { xp = 100 },
    [5932] = { xp = 100 },
    [5941] = { xp = 3300 },
    [5942] = { xp = 9950, reward = { 15855, 15856, 15857 } },
    [5943] = { xp = 290, choice = { 15691, 15692, 15695 } },
    [5944] = { xp = 9950, choice = { 15411, 15413, 15418, 15421, 16058 } },
    [5961] = { xp = 1450 },
    [6001] = { xp = 850 },
    [6002] = { xp = 850 },
    [6004] = { xp = 5800 },
    [6021] = { xp = 4200 },
    [6022] = { xp = 6200 },
    [6023] = { xp = 6000 },
    [6024] = { xp = 6600, reward = { 15814, 15815 } },
    [6025] = { xp = 6200 },
    [6026] = { xp = 6200 },
    [6027] = { xp = 360, choice = { 16791, 16793 } },
    [6028] = { xp = 1000 },
    [6029] = { xp = 1000 },
    [6030] = { xp = 1000 },
    [6031] = { xp = 5650, choice = { 15822, 15823 } },
    [6032] = { xp = 5650 },
    [6041] = { xp = 6200, reward = { { 5951, 10 }, 17523 }, choice = { 16992, 16993 } },
    [6042] = { xp = 6200 },
    [6061] = { xp = 850 },
    [6062] = { xp = 850 },
    [6063] = { xp = 850 },
    [6064] = { xp = 850 },
    [6065] = { xp = 100 },
    [6066] = { xp = 85 },
    [6067] = { xp = 100 },
    [6068] = { xp = 100 },
    [6069] = { xp = 100 },
    [6070] = { xp = 100 },
    [6071] = { xp = 100 },
    [6072] = { xp = 100 },
    [6073] = { xp = 100 },
    [6074] = { xp = 100 },
    [6075] = { xp = 100 },
    [6076] = { xp = 100 },
    [6081] = { xp = 400 },
    [6082] = { xp = 850 },
    [6083] = { xp = 850 },
    [6084] = { xp = 850 },
    [6085] = { xp = 850 },
    [6086] = { xp = 400 },
    [6087] = { xp = 850 },
    [6088] = { xp = 850 },
    [6089] = { xp = 400 },
    [6101] = { xp = 850 },
    [6102] = { xp = 850 },
    [6103] = { xp = 400 },
    [6121] = { xp = 13 },
    [6122] = { xp = 94 },
    [6123] = { xp = 94 },
    [6124] = { xp = 94, reward = { 15866 } },
    [6125] = { xp = 125 },
    [6126] = { xp = 13 },
    [6127] = { xp = 94 },
    [6128] = { xp = 94 },
    [6129] = { xp = 94, reward = { 15866 } },
    [6130] = { xp = 125 },
    [6131] = { xp = 440, choice = { 21311, 21312 } },
    [6132] = { xp = 230 },
    [6133] = { xp = 6600 },
    [6134] = { xp = 230, choice = { 15864, 15865 } },
    [6135] = { xp = 6600, choice = { 16994, 16995 } },
    [6136] = { xp = 6600, choice = { 17002, 17003, 17004 } },
    [6141] = { xp = 30 },
    [6142] = { xp = 280, choice = { 15585, 15587, 15588 } },
    [6143] = { xp = 280 },
    [6144] = { xp = 650 },
    [6145] = { xp = 6600 },
    [6146] = { xp = 6600 },
    [6147] = { xp = 3300 },
    [6148] = { xp = 8300, choice = { 16996, 16997, 16998 } },
    [6161] = { xp = 280, reward = { 16788, 16789 } },
    [6162] = { xp = 975 },
    [6163] = { xp = 6600, choice = { 18022, 17001 } },
    [6164] = { xp = 1400 },
    [6181] = { xp = 200 },
    [6182] = { xp = 650 },
    [6183] = { xp = 650 },
    [6184] = { xp = 4950 },
    [6185] = { xp = 8300 },
    [6186] = { xp = 6600 },
    [6187] = { xp = 9950, choice = { 16996, 16997, 16998 } },
    [6261] = { xp = 200 },
    [6281] = { xp = 400 },
    [6282] = { xp = 210 },
    [6283] = { xp = 210, choice = { 16990, 16987 } },
    [6284] = { xp = 170, choice = { 16891, 16894 } },
    [6285] = { xp = 1100 },
    [6301] = { xp = 140 },
    [6321] = { xp = 200 },
    [6322] = { xp = 200 },
    [6323] = { xp = 400 },
    [6324] = { xp = 1100 },
    [6341] = { xp = 200 },
    [6342] = { xp = 400 },
    [6343] = { xp = 1100 },
    [6344] = { xp = 200 },
    [6361] = { xp = 200 },
    [6362] = { xp = 400 },
    [6363] = { xp = 200 },
    [6364] = { xp = 1100 },
    [6365] = { xp = 200 },
    [6381] = { xp = 200, choice = { 16985, 16986 } },
    [6382] = { xp = 40 },
    [6384] = { xp = 400 },
    [6385] = { xp = 200 },
    [6386] = { xp = 1100 },
    [6387] = { xp = 200 },
    [6388] = { xp = 200 },
    [6389] = { xp = 5650 },
    [6390] = { xp = 5650 },
    [6391] = { xp = 400 },
    [6392] = { xp = 1100 },
    [6393] = { xp = 200 },
    [6401] = { xp = 100 },
    [6402] = { xp = 650 },
    [6403] = { xp = 9950 },
    [6421] = { xp = 140 },
    [6441] = { xp = 210 },
    [6442] = { xp = 150 },
    [6461] = { xp = 150 },
    [6462] = { xp = 200 },
    [6481] = { xp = 160, choice = { 16981, 1306 } },
    [6482] = { xp = 240 },
    [6501] = { xp = 6600 },
    [6502] = { xp = 8300, reward = { 16309 } },
    [6503] = { xp = 200 },
    [6504] = { xp = 370, choice = { 16740, 16741 } },
    [6521] = { xp = 350, choice = { 17039, 17042, 17043 } },
    [6522] = { xp = 280 },
    [6523] = { xp = 140 },
    [6541] = { xp = 15 },
    [6542] = { xp = 15 },
    [6543] = { xp = 180 },
    [6544] = { xp = 240, choice = { 16889, 16890 } },
    [6545] = { reward = { 16763 } },
    [6546] = { reward = { 16765 } },
    [6547] = { reward = { 16764 } },
    [6548] = { xp = 140 },
    [6561] = { xp = 330, choice = { 7001, 7002 } },
    [6562] = { xp = 45 },
    [6563] = { xp = 180 },
    [6564] = { xp = 130 },
    [6565] = { xp = 270, choice = { 17694, 17695 } },
    [6566] = { xp = 650 },
    [6567] = { xp = 3300 },
    [6568] = { xp = 4950 },
    [6569] = { xp = 6600 },
    [6570] = { xp = 4950 },
    [6571] = { xp = 280, choice = { 16975, 16977, 16978 } },
    [6581] = { reward = { 16742 } },
    [6582] = { xp = 6600 },
    [6583] = { xp = 6600 },
    [6584] = { xp = 6600 },
    [6585] = { xp = 6600 },
    [6601] = { xp = 4950 },
    [6602] = { xp = 9950, reward = { 16309 } },
    [6603] = { xp = 575 },
    [6604] = { xp = 650 },
    [6605] = { xp = 430 },
    [6606] = { xp = 650 },
    [6607] = { xp = 390 },
    [6608] = { xp = 95 },
    [6609] = { xp = 95 },
    [6610] = { xp = 390, reward = { { 16971, 20 } } },
    [6611] = { xp = 95 },
    [6612] = { xp = 95 },
    [6621] = { xp = 270, choice = { 17005, 17006 } },
    [6622] = { xp = 390 },
    [6623] = { xp = 95 },
    [6624] = { xp = 390 },
    [6625] = { xp = 95 },
    [6626] = { xp = 350 },
    [6627] = { xp = 25 },
    [6628] = { xp = 25 },
    [6629] = { xp = 140 },
    [6641] = { xp = 230, reward = { 17692 } },
    [6661] = { xp = 225 },
    [6662] = { xp = 25, reward = { { 17119, 10 } } },
    [6681] = { xp = 200 },
    [6721] = { xp = 100 },
    [6761] = { xp = 550 },
    [6762] = { xp = 1400 },
    [6804] = { xp = 4350 },
    [6805] = { xp = 6000 },
    [6821] = { xp = 8300 },
    [6822] = { xp = 9950 },
    [6823] = { xp = 9950 },
    [6824] = { xp = 9950 },
    [6844] = { xp = 3000 },
    [6845] = { xp = 7550, choice = { 18400, 18402 } },
    [6861] = { reward = { 17384 } },
    [6862] = { reward = { 17410 } },
    [6921] = { xp = 280 },
    [6922] = { xp = 310, choice = { 16886, 16887 } },
    [6981] = { xp = 270 },
    [7001] = { xp = 165 },
    [7002] = { xp = 330 },
    [7003] = { xp = 440, reward = { 19040 } },
    [7026] = { xp = 330 },
    [7027] = { xp = 165 },
    [7028] = { xp = 525, choice = { 17775, 17776, 17777, 17779 } },
    [7029] = { xp = 525, choice = { 17768, 17778, 17770 } },
    [7041] = { xp = 525, choice = { 17768, 17778, 17770 } },
    [7044] = { xp = 340 },
    [7046] = { xp = 575, reward = { 17191 } },
    [7064] = { xp = 1200, choice = { 17705, 17743, 17753 } },
    [7065] = { xp = 1200, choice = { 17705, 17743, 17753 } },
    [7066] = { xp = 1200 },
    [7067] = { xp = 550, reward = { 17774 } },
    [7068] = { xp = 350, choice = { 17772, 17773 } },
    [7070] = { xp = 350, choice = { 17772, 17773 } },
    [7081] = { xp = 660 },
    [7082] = { xp = 660 },
    [7101] = { xp = 660 },
    [7102] = { xp = 660 },
    [7121] = { xp = 65 },
    [7122] = { xp = 660 },
    [7123] = { xp = 65 },
    [7124] = { xp = 660 },
    [7141] = { xp = 995 },
    [7142] = { xp = 995 },
    [7161] = { xp = 660, reward = { 17690, 19483 } },
    [7162] = { xp = 660, reward = { 17691, 19484 } },
    [7163] = { xp = 660, reward = { 17905 } },
    [7164] = { xp = 660, reward = { 17906 } },
    [7165] = { xp = 830, reward = { 17907 } },
    [7166] = { xp = 995, reward = { 17908 } },
    [7167] = { xp = 995, reward = { 17909 } },
    [7168] = { xp = 660, reward = { 17900 } },
    [7169] = { xp = 660, reward = { 17901 } },
    [7170] = { xp = 830, reward = { 17902 } },
    [7171] = { xp = 995, reward = { 17903 } },
    [7172] = { xp = 995, reward = { 17904 } },
    [7181] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [7201] = { xp = 4350, reward = { 12038 } },
    [7202] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [7223] = { xp = 660 },
    [7224] = { xp = 660 },
    [7241] = { xp = 660 },
    [7261] = { xp = 660 },
    [7281] = { xp = 660 },
    [7282] = { xp = 660 },
    [7301] = { xp = 660 },
    [7302] = { xp = 660 },
    [7321] = { xp = 250, reward = { 3737, { 3729, 3 } } },
    [7341] = { reward = { { 18042, 200 } } },
    [7342] = { reward = { { 18042, 200 } } },
    [7361] = { xp = 660 },
    [7362] = { xp = 660 },
    [7363] = { xp = 660 },
    [7364] = { xp = 660 },
    [7365] = { xp = 660 },
    [7366] = { xp = 660 },
    [7367] = { xp = 660 },
    [7368] = { xp = 660 },
    [7381] = { reward = { 50743 } },
    [7382] = { reward = { 50743 } },
    [7383] = { xp = 325 },
    [7401] = { xp = 660 },
    [7402] = { xp = 660 },
    [7421] = { xp = 190 },
    [7422] = { xp = 190 },
    [7423] = { xp = 190 },
    [7424] = { xp = 190 },
    [7425] = { xp = 190 },
    [7426] = { xp = 190 },
    [7427] = { xp = 190 },
    [7428] = { xp = 190 },
    [7441] = { xp = 775, choice = { 18411, 18410 } },
    [7461] = { xp = 1025 },
    [7462] = { xp = 65, choice = { 18420, 18421, 18424 } },
    [7463] = { xp = 660 },
    [7478] = { reward = { 18329 } },
    [7479] = { reward = { 18330 } },
    [7480] = { reward = { 18331 } },
    [7481] = { xp = 830 },
    [7482] = { xp = 830 },
    [7483] = { xp = 165, reward = { 18329 } },
    [7484] = { xp = 165, reward = { 18330 } },
    [7485] = { xp = 165, reward = { 18331 } },
    [7486] = { xp = 9950, choice = { 18399, 18398 } },
    [7487] = { xp = 660 },
    [7488] = { xp = 755, reward = { 18491 } },
    [7489] = { xp = 755, reward = { 18491 } },
    [7490] = { xp = 9950 },
    [7491] = { xp = 9950, choice = { 18406, 18403, 18404 } },
    [7492] = { xp = 150 },
    [7494] = { xp = 150 },
    [7495] = { xp = 9950 },
    [7496] = { xp = 9950, choice = { 18406, 18403, 18404 } },
    [7498] = { xp = 705, reward = { 18465 } },
    [7499] = { xp = 705, reward = { 18466 } },
    [7500] = { xp = 705, reward = { 18468 } },
    [7501] = { xp = 705, reward = { 18472 } },
    [7502] = { xp = 705, reward = { 18467 } },
    [7503] = { xp = 705, reward = { 18473 } },
    [7504] = { xp = 705, reward = { 18469 } },
    [7505] = { xp = 705, reward = { 18471 } },
    [7506] = { xp = 705, reward = { 18470 } },
    [7507] = { xp = 995 },
    [7509] = { xp = 995, reward = { 18348 } },
    [7521] = { xp = 10 },
    [7541] = { xp = 160, choice = { 18585, 18586 } },
    [7562] = { xp = 63 },
    [7563] = { xp = 775 },
    [7564] = { xp = 310 },
    [7581] = { xp = 6600 },
    [7582] = { xp = 6600 },
    [7583] = { xp = 660, reward = { 18602 } },
    [7602] = { xp = 5650 },
    [7603] = { xp = 7050, reward = { 18762 } },
    [7604] = { xp = 6600, reward = { 18592 } },
    [7622] = { xp = 9950, reward = { 18659 } },
    [7623] = { xp = 620 },
    [7624] = { xp = 620 },
    [7625] = { xp = 660 },
    [7626] = { xp = 660 },
    [7627] = { xp = 660 },
    [7628] = { xp = 660 },
    [7629] = { xp = 660 },
    [7630] = { xp = 660 },
    [7631] = { xp = 705 },
    [7632] = { xp = 9950 },
    [7634] = { xp = 9950, reward = { 18714 } },
    [7635] = { xp = 9950, reward = { 18724 } },
    [7636] = { xp = 9950, reward = { 18707 } },
    [7637] = { xp = 65 },
    [7638] = { xp = 65 },
    [7639] = { xp = 65 },
    [7640] = { xp = 660 },
    [7641] = { xp = 65 },
    [7642] = { xp = 165 },
    [7643] = { xp = 495 },
    [7645] = { xp = 65, reward = { 18775 } },
    [7646] = { xp = 330 },
    [7647] = { xp = 995 },
    [7648] = { xp = 660 },
    [7649] = { xp = 660, reward = { 12727 } },
    [7650] = { xp = 6600, reward = { 12726 } },
    [7651] = { xp = 6600, reward = { 12725 } },
    [7653] = { reward = { 12688 } },
    [7654] = { reward = { 12700 } },
    [7655] = { reward = { 12690 } },
    [7656] = { reward = { 12705 } },
    [7657] = { reward = { 12701 } },
    [7658] = { reward = { 12715 } },
    [7659] = { reward = { 12687 } },
    [7666] = { reward = { 18746 } },
    [7667] = { xp = 495 },
    [7668] = { xp = 995, reward = { 18807 } },
    [7701] = { xp = 470, choice = { 19128, 19127 } },
    [7703] = { xp = 830, choice = { 18366, 18367, 18368, 18369 } },
    [7721] = { xp = 440, reward = { 19039 } },
    [7722] = { xp = 470 },
    [7723] = { xp = 460, reward = { 19126 } },
    [7724] = { xp = 460, reward = { 19125 } },
    [7727] = { xp = 460, reward = { 19141 } },
    [7728] = { xp = 440, choice = { 19124, 19123 } },
    [7729] = { xp = 440 },
    [7730] = { xp = 390 },
    [7731] = { xp = 420 },
    [7732] = { xp = 440, choice = { 19038, 19037 } },
    [7733] = { xp = 440, reward = { 19041 } },
    [7734] = { xp = 440, reward = { 19042 } },
    [7761] = { xp = 6600 },
    [7781] = { xp = 995 },
    [7782] = { xp = 995, choice = { 19383, 19366, 19384 } },
    [7783] = { xp = 9950 },
    [7784] = { xp = 995, choice = { 19383, 19366, 19384 } },
    [7786] = { xp = 9950 },
    [7787] = { xp = 1090, reward = { 19019 } },
    [7788] = { xp = 200 },
    [7789] = { xp = 200 },
    [7791] = { xp = 65 },
    [7792] = { xp = 65 },
    [7793] = { xp = 165 },
    [7794] = { xp = 330 },
    [7795] = { xp = 6600 },
    [7798] = { xp = 165 },
    [7799] = { xp = 330 },
    [7800] = { xp = 6600 },
    [7802] = { xp = 65 },
    [7803] = { xp = 165 },
    [7804] = { xp = 330 },
    [7805] = { xp = 6600 },
    [7807] = { xp = 65 },
    [7808] = { xp = 165 },
    [7809] = { xp = 330 },
    [7810] = { xp = 550 },
    [7811] = { xp = 6600 },
    [7813] = { xp = 65 },
    [7814] = { xp = 165 },
    [7815] = { xp = 470, reward = { 19022 } },
    [7816] = { xp = 440 },
    [7817] = { xp = 330 },
    [7818] = { xp = 6600 },
    [7820] = { xp = 65 },
    [7821] = { xp = 165 },
    [7822] = { xp = 330 },
    [7823] = { xp = 6600 },
    [7824] = { xp = 6600 },
    [7826] = { xp = 65 },
    [7827] = { xp = 165 },
    [7828] = { xp = 440 },
    [7829] = { xp = 440 },
    [7830] = { xp = 440 },
    [7831] = { xp = 330 },
    [7833] = { xp = 65 },
    [7834] = { xp = 165 },
    [7835] = { xp = 330 },
    [7836] = { xp = 6600 },
    [7838] = { reward = { 19024 } },
    [7839] = { xp = 440 },
    [7840] = { xp = 460, reward = { 19035 } },
    [7841] = { xp = 440 },
    [7842] = { xp = 550 },
    [7843] = { xp = 600, reward = { 19119 } },
    [7844] = { xp = 440 },
    [7845] = { xp = 975 },
    [7846] = { xp = 1200 },
    [7847] = { xp = 975, choice = { 19114, 19115 } },
    [7848] = { xp = 6600 },
    [7849] = { xp = 600, choice = { 19117, 19116 } },
    [7850] = { xp = 600, reward = { 19118 } },
    [7861] = { xp = 1200, choice = { 19159, 19121 } },
    [7862] = { xp = 1200, reward = { 19120 } },
    [7863] = { xp = 27, reward = { 19150 } },
    [7864] = { xp = 38, reward = { 19151 } },
    [7865] = { xp = 65, reward = { 19152 } },
    [7866] = { xp = 27, reward = { 19154 } },
    [7867] = { xp = 38, reward = { 19155 } },
    [7868] = { xp = 65, reward = { 19153 } },
    [7871] = { xp = 280 },
    [7872] = { xp = 390 },
    [7873] = { xp = 565 },
    [7874] = { xp = 280 },
    [7875] = { xp = 390 },
    [7876] = { xp = 565 },
    [7877] = { xp = 68, choice = { 18420, 18421, 18424 } },
    [7881] = { reward = { 19182 } },
    [7882] = { reward = { { 19182, 4 } } },
    [7883] = { reward = { { 19182, 8 } } },
    [7884] = { reward = { { 19182, 12 } } },
    [7885] = { reward = { { 19182, 20 } } },
    [7889] = { reward = { 19182 } },
    [7890] = { reward = { { 19182, 4 } } },
    [7891] = { reward = { { 19182, 8 } } },
    [7892] = { reward = { { 19182, 12 } } },
    [7893] = { reward = { { 19182, 20 } } },
    [7894] = { reward = { 19182 } },
    [7895] = { reward = { { 19182, 4 } } },
    [7896] = { reward = { { 19182, 8 } } },
    [7897] = { reward = { { 19182, 12 } } },
    [7898] = { reward = { { 19182, 20 } } },
    [7899] = { reward = { 19182 } },
    [7900] = { reward = { { 19182, 4 } } },
    [7901] = { reward = { { 19182, 8 } } },
    [7902] = { reward = { { 19182, 12 } } },
    [7903] = { reward = { { 19182, 20 } } },
    [7905] = { xp = 650, reward = { { 19182, 5 } } },
    [7907] = { reward = { 19288 } },
    [7926] = { xp = 650, reward = { { 19182, 5 } } },
    [7927] = { reward = { 19290 } },
    [7928] = { reward = { 19287 } },
    [7929] = { reward = { 19289 } },
    [7930] = { reward = { 19295 } },
    [7931] = { reward = { 19298 } },
    [7932] = { reward = { 19297 } },
    [7933] = { reward = { 19296 } },
    [7934] = { reward = { 19291 } },
    [7935] = { reward = { 19292 } },
    [7936] = { reward = { 19293 } },
    [7937] = { reward = { 19425 } },
    [7938] = { reward = { 19425 } },
    [7939] = { reward = { { 19182, 20 } } },
    [7940] = { reward = { 19426 } },
    [7941] = { reward = { { 19182, 20 } } },
    [7942] = { reward = { { 19182, 20 } } },
    [7943] = { reward = { { 19182, 20 } } },
    [7944] = { reward = { 19425 } },
    [7945] = { reward = { 19425 } },
    [7946] = { reward = { 19462 } },
    [7981] = { reward = { 19491 } },
    [8053] = { xp = 660, reward = { 19827 } },
    [8054] = { xp = 660, reward = { 19826 } },
    [8055] = { xp = 660, reward = { 19825 } },
    [8056] = { xp = 660, reward = { 19830 } },
    [8057] = { xp = 660, reward = { 19840 } },
    [8058] = { xp = 660, reward = { 19824 } },
    [8059] = { xp = 660, reward = { 19848 } },
    [8060] = { xp = 660, reward = { 19846 } },
    [8061] = { xp = 660, reward = { 19843 } },
    [8062] = { xp = 660, reward = { 19833 } },
    [8063] = { xp = 660, reward = { 19836 } },
    [8064] = { xp = 660, reward = { 19839 } },
    [8065] = { xp = 660, reward = { 19838 } },
    [8066] = { xp = 660, reward = { 19832 } },
    [8067] = { xp = 660, reward = { 19831 } },
    [8068] = { xp = 660, reward = { 19845 } },
    [8069] = { xp = 660, reward = { 20034 } },
    [8070] = { xp = 660, reward = { 19842 } },
    [8071] = { xp = 660, reward = { 19841 } },
    [8072] = { xp = 660, reward = { 19835 } },
    [8073] = { xp = 660, reward = { 19834 } },
    [8074] = { xp = 660, reward = { 19829 } },
    [8075] = { xp = 660, reward = { 19828 } },
    [8076] = { xp = 660, reward = { 19849 } },
    [8077] = { xp = 660, reward = { 20033 } },
    [8078] = { xp = 660, reward = { 19823 } },
    [8079] = { xp = 660, reward = { 19822 } },
    [8080] = { xp = 565 },
    [8105] = { xp = 565 },
    [8114] = { xp = 995 },
    [8115] = { xp = 995, reward = { 20132 } },
    [8120] = { xp = 565 },
    [8121] = { xp = 995 },
    [8122] = { xp = 995, reward = { 20131 } },
    [8123] = { xp = 565 },
    [8151] = { xp = 50 },
    [8153] = { xp = 510 },
    [8154] = { xp = 390 },
    [8155] = { xp = 200 },
    [8156] = { xp = 280 },
    [8160] = { xp = 390 },
    [8161] = { xp = 280 },
    [8162] = { xp = 200 },
    [8166] = { xp = 390 },
    [8167] = { xp = 275 },
    [8168] = { xp = 200 },
    [8169] = { xp = 390 },
    [8170] = { xp = 275 },
    [8171] = { xp = 200 },
    [8181] = { xp = 6200, choice = { 20218, 20219 } },
    [8182] = { xp = 9300 },
    [8183] = { xp = 995, choice = { 19948, 19950, 19949 } },
    [8193] = { choice = { 19970, 19979 } },
    [8195] = { reward = { 19858 } },
    [8196] = { reward = { { 20031, 10 } } },
    [8201] = { xp = 995, choice = { 20213, 20215, 20216, 20217 } },
    [8221] = { reward = { 19972 } },
    [8222] = { reward = { { 19182, 20 } } },
    [8223] = { reward = { { 19182, 20 } } },
    [8224] = { reward = { 19971 } },
    [8225] = { reward = { 19969 } },
    [8227] = { xp = 65 },
    [8228] = { reward = { 19978 } },
    [8229] = { reward = { 19978 } },
    [8231] = { xp = 510 },
    [8232] = { xp = 635, choice = { 20083, 19991, 19992 } },
    [8233] = { xp = 50 },
    [8234] = { xp = 510 },
    [8235] = { xp = 510 },
    [8236] = { xp = 635, choice = { 19984, 20255, 19982 } },
    [8238] = { reward = { 19858 } },
    [8239] = { reward = { 19858 } },
    [8240] = { xp = 660, reward = { 19858 } },
    [8243] = { choice = { 20080, 20079, 20081 } },
    [8246] = { choice = { 20077, 20076, 20078, 65033 } },
    [8250] = { xp = 50 },
    [8251] = { xp = 510 },
    [8252] = { xp = 510 },
    [8253] = { xp = 635, choice = { 20035, 20037, 20036 } },
    [8254] = { xp = 50 },
    [8255] = { xp = 510 },
    [8256] = { xp = 510 },
    [8257] = { xp = 635, choice = { 19990, 20082, 20006 } },
    [8258] = { xp = 995, reward = { 20134, 18807 } },
    [8260] = { xp = 27, reward = { 20233 } },
    [8261] = { xp = 38, reward = { 20236 } },
    [8262] = { xp = 65, reward = { 20231 } },
    [8263] = { xp = 27, reward = { 20229 } },
    [8264] = { xp = 38, reward = { 20230 } },
    [8265] = { xp = 65, reward = { 20228 } },
    [8266] = { xp = 650 },
    [8268] = { xp = 650 },
    [8271] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [8272] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [8273] = { xp = 420, choice = { 20643, 20642 } },
    [8275] = { xp = 2800 },
    [8276] = { xp = 2800 },
    [8277] = { xp = 5650 },
    [8278] = { xp = 600, choice = { { 13446, 2 }, 13444 } },
    [8279] = { xp = 830 },
    [8280] = { xp = 5650 },
    [8281] = { xp = 600 },
    [8282] = { xp = 620, choice = { { 13452, 2 }, { 13447, 2 } } },
    [8283] = { xp = 8050, choice = { 20646, 20647 } },
    [8284] = { xp = 6200 },
    [8285] = { xp = 480 },
    [8286] = { xp = 660 },
    [8287] = { xp = 660 },
    [8288] = { xp = 660 },
    [8290] = { xp = 200 },
    [8291] = { xp = 660 },
    [8294] = { xp = 660 },
    [8295] = { xp = 200 },
    [8297] = { xp = 660 },
    [8299] = { xp = 660 },
    [8301] = { xp = 660, reward = { 20403 } },
    [8302] = { xp = 65, reward = { 20403 } },
    [8304] = { xp = 660 },
    [8305] = { xp = 660 },
    [8306] = { xp = 995, reward = { 20724 } },
    [8307] = { xp = 300 },
    [8308] = { xp = 8300, reward = { 20723 } },
    [8309] = { xp = 880 },
    [8310] = { xp = 830 },
    [8313] = { xp = 600 },
    [8314] = { xp = 530 },
    [8315] = { xp = 995 },
    [8316] = { xp = 660, reward = { 20699, 20710 } },
    [8317] = { xp = 300 },
    [8318] = { xp = 6600 },
    [8320] = { xp = 660 },
    [8321] = { xp = 660, choice = { 20650, 20649 } },
    [8323] = { xp = 640 },
    [8331] = { xp = 65 },
    [8332] = { xp = 660, reward = { 20422 } },
    [8333] = { xp = 660, reward = { 20422 } },
    [8341] = { xp = 660, reward = { 20451 } },
    [8342] = { reward = { 20451 } },
    [8343] = { xp = 65 },
    [8348] = { xp = 880, reward = { 20601 } },
    [8349] = { xp = 65 },
    [8351] = { xp = 65 },
    [8352] = { xp = 1055, reward = { 20602 } },
    [8361] = { xp = 660, reward = { 20603 } },
    [8362] = { reward = { 20603 } },
    [8363] = { reward = { 20601 } },
    [8364] = { xp = 350, reward = { 20602 } },
    [8365] = { xp = 390 },
    [8366] = { xp = 390, choice = { 20640, 20641 } },
    [8367] = { xp = 830 },
    [8368] = { xp = 145, reward = { 50173 } },
    [8369] = { xp = 830 },
    [8370] = { xp = 235, reward = { 50182 } },
    [8371] = { xp = 830 },
    [8372] = { xp = 145, reward = { 50172 } },
    [8374] = { xp = 235, reward = { 50182 } },
    [8376] = { xp = 660, reward = { 20700, 20711 } },
    [8377] = { xp = 660, reward = { 20702, 20713 } },
    [8378] = { xp = 660, reward = { 20703, 20715 } },
    [8379] = { xp = 660, reward = { 20707, 20717 } },
    [8380] = { xp = 660, reward = { 20701, 20712 } },
    [8381] = { xp = 660, reward = { 20705, 20716 } },
    [8382] = { xp = 660, reward = { 20704, 20714 } },
    [8384] = { xp = 120, reward = { 50182 } },
    [8385] = { xp = 660 },
    [8386] = { xp = 73, reward = { 50172 } },
    [8388] = { xp = 660 },
    [8389] = { xp = 73, reward = { 50173 } },
    [8390] = { xp = 120, reward = { 50182 } },
    [8391] = { xp = 150, reward = { 50183 } },
    [8392] = { xp = 225, reward = { 50184 } },
    [8393] = { xp = 300, reward = { 50183 } },
    [8394] = { xp = 455, reward = { 50184 } },
    [8395] = { xp = 640, reward = { 50185 } },
    [8396] = { xp = 660 },
    [8397] = { xp = 320, reward = { 50185 } },
    [8398] = { xp = 330 },
    [8399] = { xp = 235, reward = { 50174 } },
    [8400] = { xp = 300, reward = { 50176 } },
    [8401] = { xp = 455, reward = { 50178 } },
    [8402] = { xp = 640, reward = { 50180 } },
    [8403] = { xp = 660 },
    [8404] = { xp = 120, reward = { 50174 } },
    [8405] = { xp = 150, reward = { 50176 } },
    [8406] = { xp = 225, reward = { 50178 } },
    [8407] = { xp = 320, reward = { 50180 } },
    [8408] = { xp = 330 },
    [8410] = { xp = 380 },
    [8411] = { xp = 380 },
    [8412] = { xp = 510 },
    [8413] = { xp = 635, choice = { 20369, 20503, 20556 } },
    [8414] = { xp = 510 },
    [8415] = { xp = 50 },
    [8416] = { xp = 255 },
    [8417] = { xp = 50 },
    [8418] = { xp = 635, reward = { 20620 }, choice = { 20504, 20512, 20505 } },
    [8419] = { xp = 380 },
    [8420] = { xp = 380 },
    [8421] = { xp = 510 },
    [8422] = { xp = 635, choice = { 20536, 20534, 20530 } },
    [8423] = { xp = 510 },
    [8424] = { xp = 315 },
    [8425] = { xp = 635, choice = { 20521, 20130, 20517 } },
    [8426] = { xp = 235, reward = { 50175 } },
    [8427] = { xp = 300, reward = { 50177 } },
    [8428] = { xp = 455, reward = { 50179 } },
    [8429] = { xp = 640, reward = { 50181 } },
    [8430] = { xp = 660 },
    [8431] = { xp = 120, reward = { 50175 } },
    [8432] = { xp = 150, reward = { 50177 } },
    [8433] = { xp = 225, reward = { 50179 } },
    [8434] = { xp = 320, reward = { 50181 } },
    [8435] = { xp = 330 },
    [8436] = { xp = 300, reward = { 50183 } },
    [8437] = { xp = 455, reward = { 50184 } },
    [8438] = { xp = 640, reward = { 50185 } },
    [8439] = { xp = 660 },
    [8440] = { xp = 150, reward = { 50183 } },
    [8441] = { xp = 225, reward = { 50184 } },
    [8442] = { xp = 320, reward = { 50185 } },
    [8443] = { xp = 330 },
    [8446] = { xp = 995 },
    [8447] = { reward = { 20600 } },
    [8460] = { xp = 440, choice = { 21311, 21312 } },
    [8462] = { xp = 550 },
    [8465] = { xp = 550 },
    [8470] = { xp = 5650, reward = { { 13446, 2 }, { 13444, 2 } } },
    [8471] = { xp = 5800, reward = { { 13446, 3 }, { 13444, 3 } } },
    [8492] = { reward = { { 21436, 10 }, 21509 } },
    [8493] = { reward = { 21436, 21509 } },
    [8494] = { reward = { { 21436, 10 }, 21511 } },
    [8495] = { reward = { { 21436, 5 }, 21511 } },
    [8496] = { xp = 65, reward = { 20800, 20805 } },
    [8497] = { xp = 65, reward = { 20800, 21132 } },
    [8498] = { xp = 65, reward = { 20801, 20809 } },
    [8499] = { reward = { { 21436, 10 }, 21513 } },
    [8500] = { reward = { { 21436, 10 }, 21513 } },
    [8501] = { xp = 65, reward = { 20802 } },
    [8502] = { xp = 65, reward = { 20802 } },
    [8503] = { reward = { { 21436, 10 }, 21510 } },
    [8504] = { reward = { { 21436, 3 }, 21510 } },
    [8505] = { reward = { { 21436, 10 }, 21512 } },
    [8506] = { reward = { { 21436, 7 }, 21512 } },
    [8507] = { choice = { 20808, 21132, 20809 } },
    [8508] = { reward = { 20810 } },
    [8509] = { reward = { { 21436, 10 }, 21513 } },
    [8510] = { reward = { { 21436, 10 }, 21513 } },
    [8511] = { reward = { { 21436, 10 }, 21509 } },
    [8512] = { reward = { 21436, 21509 } },
    [8513] = { reward = { { 21436, 10 }, 21510 } },
    [8514] = { reward = { { 21436, 3 }, 21510 } },
    [8515] = { reward = { { 21436, 10 }, 21512 } },
    [8516] = { reward = { { 21436, 7 }, 21512 } },
    [8517] = { reward = { { 21436, 10 }, 21509 } },
    [8518] = { reward = { 21436, 21509 } },
    [8519] = { xp = 660 },
    [8520] = { reward = { { 21436, 10 }, 21511 } },
    [8521] = { reward = { { 21436, 5 }, 21511 } },
    [8522] = { reward = { { 21436, 10 }, 21513 } },
    [8523] = { reward = { { 21436, 10 }, 21513 } },
    [8524] = { reward = { { 21436, 10 }, 21509 } },
    [8525] = { reward = { { 21436, 3 }, 21509 } },
    [8526] = { reward = { { 21436, 10 }, 21511 } },
    [8527] = { reward = { { 21436, 5 }, 21511 } },
    [8528] = { reward = { { 21436, 10 }, 21512 } },
    [8529] = { reward = { { 21436, 7 }, 21512 } },
    [8532] = { reward = { { 21438, 10 }, 21509 } },
    [8533] = { reward = { 21438, 21509 } },
    [8534] = { xp = 65, reward = { 20801, 21133 } },
    [8535] = { xp = 65, reward = { 20801, 20809 } },
    [8536] = { xp = 65, reward = { 20801, 21133 } },
    [8537] = { xp = 65, reward = { 20801, 20809 } },
    [8538] = { xp = 65, reward = { 21508 } },
    [8539] = { xp = 65, reward = { 20802 } },
    [8540] = { xp = 65, reward = { 20800, 21132 } },
    [8541] = { xp = 65, reward = { 20800, 21132 } },
    [8542] = { reward = { { 21438, 10 }, 21510 } },
    [8543] = { reward = { { 21438, 3 }, 21510 } },
    [8544] = { xp = 995, reward = { 21330 } },
    [8545] = { reward = { { 21438, 10 }, 21512 } },
    [8546] = { reward = { { 21438, 7 }, 21512 } },
    [8548] = { xp = 330, choice = { 21178, 21179, 21187 } },
    [8549] = { reward = { { 21438, 10 }, 21509 } },
    [8550] = { reward = { 21438, 21509 } },
    [8551] = { xp = 320, reward = { 11469 } },
    [8552] = { xp = 240 },
    [8553] = { xp = 45 },
    [8554] = { xp = 700, reward = { 4130 } },
    [8555] = { xp = 65 },
    [8556] = { xp = 660, reward = { 21393 } },
    [8557] = { xp = 660, reward = { 21394 } },
    [8558] = { xp = 660, reward = { 21392 } },
    [8559] = { xp = 995, reward = { 21333 } },
    [8560] = { xp = 995, reward = { 21332 } },
    [8561] = { xp = 995, reward = { 21329 } },
    [8562] = { xp = 995, reward = { 21331 } },
    [8572] = { xp = 330, choice = { 21181, 21182, 21183 } },
    [8573] = { choice = { 21188, 21190, 21180 } },
    [8574] = { xp = 330, choice = { 21184, 21185, 21186, 21189 } },
    [8575] = { xp = 660 },
    [8576] = { xp = 65 },
    [8577] = { xp = 660 },
    [8578] = { xp = 830, reward = { { 18253, 3 } } },
    [8579] = { xp = 650 },
    [8580] = { reward = { { 21438, 10 }, 21511 } },
    [8581] = { reward = { { 21438, 5 }, 21511 } },
    [8582] = { reward = { { 21438, 10 }, 21512 } },
    [8583] = { reward = { { 21438, 7 }, 21512 } },
    [8584] = { xp = 65 },
    [8585] = { xp = 660 },
    [8586] = { xp = 660, reward = { 21025, { 21023, 20 } } },
    [8587] = { xp = 660 },
    [8588] = { reward = { { 21438, 10 }, 21511 } },
    [8589] = { reward = { { 21438, 5 }, 21511 } },
    [8590] = { reward = { { 21438, 10 }, 21512 } },
    [8591] = { reward = { { 21438, 7 }, 21512 } },
    [8592] = { xp = 995, choice = { 21348 } },
    [8593] = { xp = 995, choice = { 21352 } },
    [8594] = { xp = 995, choice = { 21350 } },
    [8596] = { xp = 995, choice = { 21349 } },
    [8597] = { xp = 660 },
    [8598] = { xp = 330 },
    [8599] = { xp = 330 },
    [8600] = { reward = { { 21438, 10 }, 21513 } },
    [8601] = { reward = { { 21438, 10 }, 21513 } },
    [8602] = { xp = 995, choice = { 21376 } },
    [8603] = { xp = 995, choice = { 21351 } },
    [8604] = { reward = { { 21438, 10 }, 21510 } },
    [8605] = { reward = { { 21438, 3 }, 21510 } },
    [8606] = { xp = 660 },
    [8607] = { reward = { { 21438, 10 }, 21512 } },
    [8608] = { reward = { { 21438, 7 }, 21512 } },
    [8609] = { reward = { { 21438, 10 }, 21513 } },
    [8610] = { reward = { { 21438, 10 }, 21513 } },
    [8611] = { reward = { { 21438, 10 }, 21510 } },
    [8612] = { reward = { 21438, 21510 } },
    [8613] = { reward = { { 21438, 10 }, 21512 } },
    [8614] = { reward = { { 21438, 7 }, 21512 } },
    [8615] = { reward = { { 21438, 10 }, 21513 } },
    [8616] = { reward = { { 21438, 10 }, 21513 } },
    [8619] = { reward = { 21100 } },
    [8620] = { xp = 660, reward = { 21517 } },
    [8621] = { xp = 995, choice = { 21373 } },
    [8622] = { xp = 995, choice = { 21374 } },
    [8623] = { xp = 995, choice = { 21372 } },
    [8624] = { xp = 995, choice = { 21375 } },
    [8625] = { xp = 995, choice = { 21345 } },
    [8626] = { xp = 995, reward = { 21365 } },
    [8627] = { xp = 995, choice = { 21389 } },
    [8628] = { xp = 995, choice = { 21387 } },
    [8629] = { xp = 995, choice = { 21390 } },
    [8630] = { xp = 995, choice = { 21391 } },
    [8631] = { xp = 995, choice = { 21346 } },
    [8632] = { xp = 995, choice = { 21347 } },
    [8633] = { xp = 995, choice = { 21343 } },
    [8634] = { xp = 995, choice = { 21344 } },
    [8635] = { reward = { 21100 } },
    [8636] = { reward = { 21100 } },
    [8637] = { xp = 995, reward = { 21359 } },
    [8638] = { xp = 995, reward = { 21364 } },
    [8639] = { xp = 995, reward = { 21360 } },
    [8640] = { xp = 995, reward = { 21362 } },
    [8641] = { xp = 995, reward = { 21361 } },
    [8642] = { reward = { 21100 } },
    [8643] = { reward = { 21100 } },
    [8644] = { reward = { 21100 } },
    [8645] = { reward = { 21100 } },
    [8646] = { reward = { 21100 } },
    [8647] = { reward = { 21100 } },
    [8648] = { reward = { 21100 } },
    [8649] = { reward = { 21100 } },
    [8650] = { reward = { 21100 } },
    [8651] = { reward = { 21100 } },
    [8652] = { reward = { 21100 } },
    [8653] = { reward = { 21100 } },
    [8654] = { reward = { 21100 } },
    [8655] = { xp = 995, choice = { 21388 } },
    [8656] = { xp = 995, reward = { 21370 } },
    [8657] = { xp = 995, reward = { 21366 } },
    [8658] = { xp = 995, reward = { 21368 } },
    [8659] = { xp = 995, reward = { 21367 } },
    [8660] = { xp = 995, choice = { 21338 } },
    [8661] = { xp = 995, choice = { 21334 } },
    [8662] = { xp = 995, choice = { 21337 } },
    [8663] = { xp = 995, choice = { 21336 } },
    [8664] = { xp = 995, choice = { 21335 } },
    [8665] = { xp = 995, choice = { 21355 } },
    [8666] = { xp = 995, choice = { 21357 } },
    [8667] = { xp = 995, choice = { 21353 } },
    [8668] = { xp = 995, choice = { 21356 } },
    [8669] = { xp = 995, choice = { 21354 } },
    [8670] = { reward = { 21100 } },
    [8671] = { reward = { 21100 } },
    [8672] = { reward = { 21100 } },
    [8673] = { reward = { 21100 } },
    [8674] = { reward = { 21100 } },
    [8675] = { reward = { 21100 } },
    [8676] = { reward = { 21100 } },
    [8677] = { reward = { 21100 } },
    [8678] = { reward = { 21100 } },
    [8679] = { reward = { 21100 } },
    [8680] = { reward = { 21100 } },
    [8681] = { reward = { 21100 } },
    [8682] = { reward = { 21100 } },
    [8683] = { reward = { 21100 } },
    [8684] = { reward = { 21100 } },
    [8685] = { reward = { 21100 } },
    [8686] = { reward = { 21100 } },
    [8687] = { xp = 65, reward = { 20802 } },
    [8688] = { reward = { 21100 } },
    [8689] = { xp = 660, reward = { 21412 } },
    [8690] = { xp = 660, reward = { 21400 } },
    [8691] = { xp = 660, reward = { 21415 } },
    [8692] = { xp = 660, reward = { 21409 } },
    [8693] = { xp = 660, reward = { 21406 } },
    [8694] = { xp = 660, reward = { 21418 } },
    [8695] = { xp = 660, reward = { 21397 } },
    [8696] = { xp = 660, reward = { 21403 } },
    [8697] = { xp = 660, reward = { 21411 } },
    [8698] = { xp = 660, reward = { 21399 } },
    [8699] = { xp = 660, reward = { 21414 } },
    [8700] = { xp = 660, reward = { 21408 } },
    [8701] = { xp = 660, reward = { 21405 } },
    [8702] = { xp = 660, reward = { 21417 } },
    [8703] = { xp = 660, reward = { 21396 } },
    [8704] = { xp = 660, reward = { 21402 } },
    [8705] = { xp = 660, reward = { 21410 } },
    [8706] = { xp = 660, reward = { 21398 } },
    [8707] = { xp = 660, reward = { 21413 } },
    [8708] = { xp = 660, reward = { 21407 } },
    [8709] = { xp = 660, reward = { 21404 } },
    [8710] = { xp = 660, reward = { 21416 } },
    [8711] = { xp = 660, reward = { 21395 } },
    [8712] = { xp = 660, reward = { 21401 } },
    [8713] = { reward = { 21100 } },
    [8714] = { reward = { 21100 } },
    [8715] = { reward = { 21100 } },
    [8716] = { reward = { 21100 } },
    [8717] = { reward = { 21100 } },
    [8718] = { reward = { 21100 } },
    [8719] = { reward = { 21100 } },
    [8720] = { reward = { 21100 } },
    [8721] = { reward = { 21100 } },
    [8722] = { reward = { 21100 } },
    [8723] = { reward = { 21100 } },
    [8724] = { reward = { 21100 } },
    [8725] = { reward = { 21100 } },
    [8726] = { reward = { 21100 } },
    [8727] = { reward = { 21100 } },
    [8728] = { xp = 660 },
    [8729] = { xp = 995, choice = { 21526, 21527 } },
    [8730] = { xp = 995, choice = { 21530, 21529 } },
    [8731] = { choice = { 20808, 21266, 20809 } },
    [8732] = { reward = { 20810 } },
    [8734] = { xp = 165 },
    [8735] = { xp = 660 },
    [8736] = { xp = 995, choice = { 21531, 21532 } },
    [8737] = { xp = 65, reward = { 20801, 21133 } },
    [8738] = { xp = 65, reward = { 20801, 21133 } },
    [8739] = { xp = 65, reward = { 20801, 20809 } },
    [8740] = { xp = 65, reward = { 20801, 21133 } },
    [8741] = { xp = 660 },
    [8742] = { xp = 995, reward = { 21175 } },
    [8743] = { reward = { 21176 } },
    [8745] = { xp = 660, choice = { 21523, 21522, 21521, 21520 } },
    [8747] = { xp = 660, reward = { 21196 } },
    [8748] = { xp = 660, reward = { 21197 } },
    [8749] = { xp = 660, reward = { 21198 } },
    [8750] = { xp = 660, reward = { 21199 } },
    [8751] = { xp = 995, reward = { 21200 } },
    [8752] = { xp = 660, reward = { 21201 } },
    [8753] = { xp = 660, reward = { 21202 } },
    [8754] = { xp = 660, reward = { 21203 } },
    [8755] = { xp = 660, reward = { 21204 } },
    [8756] = { xp = 995, reward = { 21205 } },
    [8757] = { xp = 660, reward = { 21206 } },
    [8758] = { xp = 660, reward = { 21207 } },
    [8759] = { xp = 660, reward = { 21208 } },
    [8760] = { xp = 660, reward = { 21209 } },
    [8761] = { xp = 995, reward = { 21210 } },
    [8764] = { choice = { 21210, 21205 } },
    [8765] = { choice = { 21200, 21205 } },
    [8766] = { choice = { 21200, 21210 } },
    [8770] = { xp = 65, reward = { 20802 } },
    [8771] = { xp = 65, reward = { 20802 } },
    [8772] = { xp = 65, reward = { 20802 } },
    [8773] = { xp = 65, reward = { 20802 } },
    [8774] = { xp = 65, reward = { 20802 } },
    [8775] = { xp = 65, reward = { 20802 } },
    [8776] = { xp = 65, reward = { 20802 } },
    [8777] = { xp = 65, reward = { 20802 } },
    [8778] = { xp = 65, reward = { 20800, 20805 } },
    [8779] = { xp = 65, reward = { 20800, 20805 } },
    [8780] = { xp = 65, reward = { 20800, 20805 } },
    [8781] = { xp = 65, reward = { 20800, 20805 } },
    [8782] = { xp = 65, reward = { 20800, 21132 } },
    [8783] = { xp = 65, reward = { 20800, 21132 } },
    [8785] = { xp = 65, reward = { 20800, 21386 } },
    [8786] = { xp = 65, reward = { 20800, 21386 } },
    [8787] = { xp = 65, reward = { 20800, 21386 } },
    [8789] = { choice = { 21242, 21272, 21244, 21269 } },
    [8790] = { choice = { 21273, 21275, 21268 } },
    [8791] = { xp = 995, choice = { 21504, 21507, 21505, 21506 } },
    [8792] = { xp = 650 },
    [8793] = { xp = 650 },
    [8794] = { xp = 650 },
    [8795] = { xp = 650 },
    [8796] = { xp = 650 },
    [8797] = { xp = 650 },
    [8801] = { xp = 995 },
    [8802] = { xp = 995, choice = { 21712, 21710, 21709 } },
    [8804] = { xp = 65, reward = { 20800, 21266 } },
    [8805] = { xp = 65, reward = { 20800, 21266 } },
    [8806] = { xp = 65, reward = { 20800, 21266 } },
    [8807] = { xp = 65, reward = { 20800, 21386 } },
    [8808] = { xp = 65, reward = { 20800, 21266 } },
    [8809] = { xp = 65, reward = { 20800, 21266 } },
    [8810] = { xp = 65, reward = { 20800, 21386 } },
    [8829] = { xp = 65, reward = { 21515 } },
    [8846] = { reward = { 21509 } },
    [8847] = { reward = { 21510 } },
    [8848] = { reward = { 21511 } },
    [8849] = { reward = { 21512 } },
    [8850] = { reward = { 21513 } },
    [8851] = { reward = { 21509 } },
    [8852] = { reward = { 21510 } },
    [8853] = { reward = { 21511 } },
    [8854] = { reward = { 21512 } },
    [8855] = { reward = { 21513 } },
    [8857] = { xp = 995, reward = { 21528 } },
    [8858] = { xp = 995, reward = { 21528 } },
    [8859] = { xp = 995, reward = { 21528 } },
    [8862] = { reward = { 21713, 21640 } },
    [8863] = { reward = { { 21537, 8 } } },
    [8864] = { reward = { 21640 }, choice = { 21157, 21538, 21539 } },
    [8865] = { reward = { 21640 }, choice = { 21541, 21544, 21543 } },
    [8866] = { reward = { 21100 } },
    [8867] = { reward = { 21711 } },
    [8868] = { xp = 660 },
    [8876] = { reward = { 21740, 21640 } },
    [8877] = { reward = { 21738, 21640 } },
    [8878] = { reward = { 21640 }, choice = { 21722, 21723 } },
    [8879] = { reward = { 21742, 21640 } },
    [8880] = { reward = { 21741, 21640 } },
    [8881] = { reward = { 21743, 21640 } },
    [8882] = { reward = { 21737, 21640 } },
    [8883] = { xp = 65 },
    [8893] = { reward = { 8647 } },
    [8905] = { xp = 660, reward = { 22108 } },
    [8906] = { xp = 660, reward = { 22011 } },
    [8907] = { xp = 660, reward = { 22063 } },
    [8908] = { xp = 660, reward = { 22088 } },
    [8909] = { xp = 660, reward = { 22079 } },
    [8910] = { xp = 660, reward = { 22004 } },
    [8911] = { xp = 660, reward = { 22071 } },
    [8912] = { xp = 660, reward = { 21996 } },
    [8913] = { xp = 660, reward = { 22108 } },
    [8914] = { xp = 660, reward = { 22011 } },
    [8915] = { xp = 660, reward = { 22063 } },
    [8916] = { xp = 660, reward = { 22079 } },
    [8917] = { reward = { 22004 } },
    [8918] = { xp = 660, reward = { 22095 } },
    [8919] = { xp = 660, reward = { 22071 } },
    [8920] = { xp = 660, reward = { 21996 } },
    [8921] = { xp = 660, reward = { 22320 } },
    [8922] = { xp = 660 },
    [8923] = { xp = 660 },
    [8924] = { xp = 660 },
    [8925] = { xp = 660 },
    [8926] = { xp = 995, reward = { 22106, 22110 } },
    [8927] = { xp = 995, reward = { 22106, 22110 } },
    [8928] = { xp = 330 },
    [8929] = { xp = 660 },
    [8930] = { xp = 660 },
    [8931] = { xp = 995, reward = { 22010, 22015 } },
    [8932] = { xp = 995, reward = { 22062, 22066 } },
    [8933] = { xp = 995, reward = { 22086, 22090 } },
    [8934] = { xp = 995, reward = { 22078, 22081 } },
    [8935] = { xp = 995, reward = { 22002, 22006 } },
    [8936] = { xp = 995, reward = { 22070, 22077 } },
    [8937] = { xp = 995, reward = { 21994, 21998 } },
    [8938] = { xp = 995, reward = { 22010, 22015 } },
    [8939] = { xp = 995, reward = { 22062, 22066 } },
    [8940] = { xp = 995, reward = { 22078, 22081 } },
    [8941] = { xp = 995, reward = { 22006, 22002 } },
    [8942] = { xp = 995, reward = { 22098, 22099 } },
    [8943] = { xp = 995, reward = { 22070, 22077 } },
    [8944] = { xp = 995, reward = { 21994, 21998 } },
    [8945] = { xp = 830, reward = { 22137 } },
    [8946] = { xp = 660 },
    [8947] = { xp = 660 },
    [8948] = { xp = 660 },
    [8949] = { xp = 660, choice = { 22150, 22149 } },
    [8950] = { xp = 660 },
    [8951] = { xp = 995, reward = { 22107, 22111, 22112 } },
    [8952] = { xp = 995, reward = { 22061, 22017, 22016 } },
    [8953] = { xp = 995, reward = { 22064, 22067, 22068 } },
    [8954] = { xp = 995, reward = { 22087, 22092, 22093 } },
    [8955] = { xp = 995, reward = { 22084, 22085, 22082 } },
    [8956] = { xp = 995, reward = { 22003, 22007, 22008 } },
    [8957] = { xp = 995, reward = { 22096, 22100, 22101 } },
    [8958] = { xp = 995, reward = { 22076, 22072, 22073 } },
    [8959] = { xp = 995, reward = { 21995, 22000, 22001 } },
    [8960] = { xp = 165 },
    [8961] = { xp = 660 },
    [8962] = { xp = 660 },
    [8963] = { xp = 660 },
    [8964] = { xp = 660 },
    [8965] = { xp = 660 },
    [8966] = { xp = 830 },
    [8967] = { xp = 830 },
    [8968] = { xp = 830 },
    [8969] = { xp = 830 },
    [8977] = { xp = 660 },
    [8978] = { xp = 660 },
    [8985] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8986] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8987] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8988] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8989] = { xp = 830 },
    [8990] = { xp = 830 },
    [8991] = { xp = 830 },
    [8992] = { xp = 830 },
    [8994] = { xp = 660 },
    [8995] = { xp = 995 },
    [8996] = { xp = 65, reward = { 22057, 22344 } },
    [8997] = { xp = 65 },
    [8998] = { xp = 65 },
    [8999] = { xp = 165, reward = { 22109, 22113 } },
    [9000] = { xp = 165, reward = { 22013, 22060 } },
    [9001] = { xp = 165, reward = { 22065, 22069 } },
    [9002] = { xp = 165, reward = { 22091, 22089 } },
    [9003] = { xp = 165, reward = { 22080, 22083 } },
    [9004] = { xp = 165, reward = { 22005, 22009 } },
    [9005] = { xp = 165, reward = { 22074, 22075 } },
    [9006] = { xp = 165, reward = { 21999, 21997 } },
    [9007] = { xp = 165, reward = { 22109, 22113 } },
    [9008] = { xp = 165, reward = { 22013, 22060 } },
    [9009] = { xp = 165, reward = { 22080, 22083 } },
    [9010] = { xp = 165, reward = { 22005, 22009 } },
    [9011] = { xp = 165, reward = { 22097, 22102 } },
    [9012] = { xp = 165, reward = { 22074, 22075 } },
    [9013] = { xp = 165, reward = { 21999, 21997 } },
    [9014] = { xp = 165, reward = { 22065, 22069 } },
    [9015] = { xp = 660 },
    [9016] = { xp = 995, reward = { 22107, 22111, 22112 } },
    [9017] = { xp = 995, reward = { 22061, 22017, 22016 } },
    [9018] = { xp = 995, reward = { 22064, 22067, 22068 } },
    [9019] = { xp = 995, reward = { 22084, 22085, 22082 } },
    [9020] = { xp = 995, reward = { 22003, 22007, 22008 } },
    [9021] = { xp = 995, reward = { 22076, 22072, 22073 } },
    [9022] = { xp = 995, reward = { 21995, 22000, 22001 } },
    [9023] = { xp = 660, choice = { 22378, 22379, 22377, 22348, 22347, 22380 } },
    [9032] = { xp = 165 },
    [9033] = { xp = 660 },
    [9034] = { choice = { 22416 } },
    [9036] = { choice = { 22417 } },
    [9037] = { choice = { 22418 } },
    [9038] = { choice = { 22419 } },
    [9039] = { choice = { 22420 } },
    [9040] = { choice = { 22421 } },
    [9041] = { choice = { 22422 } },
    [9042] = { choice = { 22423 } },
    [9043] = { choice = { 22425 } },
    [9044] = { choice = { 22427 } },
    [9045] = { choice = { 22428 } },
    [9046] = { choice = { 22429 } },
    [9047] = { choice = { 22430 } },
    [9048] = { choice = { 22426 } },
    [9049] = { choice = { 22431 } },
    [9050] = { choice = { 22424 } },
    [9051] = { xp = 510 },
    [9052] = { xp = 510, reward = { { 13446, 2 } } },
    [9053] = { xp = 635, choice = { 22274, 22272, 22458 } },
    [9054] = { reward = { 22436 } },
    [9055] = { reward = { 22437 } },
    [9056] = { reward = { 22438 } },
    [9057] = { reward = { 22439 } },
    [9058] = { reward = { 22440 } },
    [9059] = { reward = { 22441 } },
    [9060] = { reward = { 22442 } },
    [9061] = { reward = { 22443 } },
    [9063] = { xp = 50 },
    [9068] = { choice = { 22464 } },
    [9069] = { choice = { 22465 } },
    [9070] = { choice = { 22466 } },
    [9071] = { choice = { 22467 } },
    [9072] = { choice = { 22468 } },
    [9073] = { choice = { 22469 } },
    [9074] = { choice = { 22470 } },
    [9075] = { choice = { 22471 } },
    [9077] = { reward = { 22476 } },
    [9078] = { reward = { 22477 } },
    [9079] = { reward = { 22478 } },
    [9080] = { reward = { 22479 } },
    [9081] = { reward = { 22480 } },
    [9082] = { reward = { 22481 } },
    [9083] = { reward = { 22482 } },
    [9084] = { reward = { 22483 } },
    [9086] = { choice = { 22488 } },
    [9087] = { choice = { 22489 } },
    [9088] = { choice = { 22490 } },
    [9089] = { choice = { 22491 } },
    [9090] = { choice = { 22492 } },
    [9091] = { choice = { 22493 } },
    [9092] = { choice = { 22494 } },
    [9093] = { choice = { 22495 } },
    [9095] = { choice = { 22496 } },
    [9096] = { choice = { 22497 } },
    [9097] = { choice = { 22498 } },
    [9098] = { choice = { 22499 } },
    [9099] = { choice = { 22500 } },
    [9100] = { choice = { 22501 } },
    [9101] = { choice = { 22502 } },
    [9102] = { choice = { 22503 } },
    [9103] = { choice = { 22504 } },
    [9104] = { choice = { 22505 } },
    [9105] = { choice = { 22506 } },
    [9106] = { choice = { 22507 } },
    [9107] = { choice = { 22508 } },
    [9108] = { choice = { 22509 } },
    [9109] = { choice = { 22510 } },
    [9110] = { choice = { 22511 } },
    [9111] = { choice = { 22512 } },
    [9112] = { choice = { 22513 } },
    [9113] = { choice = { 22514 } },
    [9114] = { choice = { 22515 } },
    [9115] = { choice = { 22516 } },
    [9116] = { choice = { 22517 } },
    [9117] = { choice = { 22518 } },
    [9118] = { choice = { 22519 } },
    [9120] = { xp = 995, choice = { 23206, 23207 } },
    [9124] = { xp = 6600, reward = { 22524 } },
    [9125] = { reward = { 22524 } },
    [9126] = { xp = 6600, reward = { 22524 } },
    [9127] = { reward = { 22524 } },
    [9128] = { xp = 6600, reward = { 22523 } },
    [9129] = { reward = { 22523 } },
    [9131] = { xp = 6600, reward = { 22523 } },
    [9132] = { reward = { 22523 } },
    [9136] = { xp = 6600, choice = { 22524, 22523 } },
    [9137] = { choice = { 22523, 22524 } },
    [9141] = { xp = 3300, reward = { 22568 } },
    [9142] = { reward = { 22568 } },
    [9165] = { choice = { 22523, 22524 } },
    [9178] = { choice = { 22524, 22523 } },
    [9179] = { choice = { 22524, 22523 } },
    [9181] = { choice = { 22524, 22523 } },
    [9182] = { choice = { 22524, 22523 } },
    [9183] = { choice = { 22524, 22523 } },
    [9184] = { choice = { 22524, 22523 } },
    [9185] = { choice = { 22524, 22523 } },
    [9186] = { choice = { 22524, 22523 } },
    [9187] = { choice = { 22524, 22523 } },
    [9188] = { choice = { 22524, 22523 } },
    [9190] = { choice = { 22524, 22523 } },
    [9191] = { choice = { 22524, 22523 } },
    [9194] = { choice = { 22524, 22523 } },
    [9195] = { choice = { 22524, 22523 } },
    [9196] = { choice = { 22524, 22523 } },
    [9197] = { choice = { 22524, 22523 } },
    [9198] = { choice = { 22524, 22523 } },
    [9200] = { choice = { 22524, 22523 } },
    [9201] = { choice = { 22524, 22523 } },
    [9202] = { choice = { 22524, 22523 } },
    [9203] = { choice = { 22524, 22523 } },
    [9204] = { choice = { 22524, 22523 } },
    [9205] = { choice = { 22524, 22523 } },
    [9206] = { choice = { 22524, 22523 } },
    [9211] = { reward = { 22636 } },
    [9213] = { reward = { 22638 } },
    [9221] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9222] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9223] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9224] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9225] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9226] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9227] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9228] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9230] = { reward = { 22707 } },
    [9232] = { choice = { 22700, 22699, 22702, 22701 } },
    [9234] = { reward = { 22670 } },
    [9235] = { reward = { 22671 } },
    [9236] = { reward = { 22669 } },
    [9237] = { reward = { 22658 } },
    [9238] = { reward = { 22655 } },
    [9239] = { reward = { 22654 } },
    [9240] = { reward = { 22652 } },
    [9241] = { reward = { 22663 } },
    [9242] = { reward = { 22662 } },
    [9243] = { reward = { 22661 } },
    [9244] = { reward = { 22665 } },
    [9245] = { reward = { 22666 } },
    [9246] = { reward = { 22664 } },
    [9248] = { reward = { 22725 } },
    [9250] = { xp = 660 },
    [9251] = { xp = 660 },
    [9257] = { xp = 1430, reward = { 22631 } },
    [9269] = { xp = 995, reward = { 22632 } },
    [9270] = { xp = 995, reward = { 22589 } },
    [9271] = { xp = 995, reward = { 22630 } },
    [9272] = { reward = { 22746 } },
    [9319] = { xp = 495, reward = { 23083, { 23247, 10 } } },
    [9322] = { xp = 3300, reward = { 23379, { 23247, 10 } } },
    [9323] = { xp = 3300, reward = { 23324, { 23247, 10 } } },
    [9324] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9325] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9326] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9330] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9331] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9332] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9339] = { xp = 4950, reward = { 23323 } },
    [9362] = { xp = 6600 },
    [9364] = { xp = 6600 },
    [9365] = { xp = 4950, reward = { 23323 } },
    [9367] = { xp = 650, reward = { { 23247, 10 }, { 23246, 10 } } },
    [9368] = { xp = 650, reward = { { 23247, 10 }, { 23246, 10 } } },
    [9386] = { reward = { { 23247, 10 } } },
    [9388] = { xp = 1500, choice = { { 23435, 5 }, { 23327, 4 }, { 23326, 5 }, { 23211, 5 } } },
    [9389] = { xp = 1500, choice = { { 23435, 5 }, { 23327, 4 }, { 23326, 5 }, { 23211, 5 } } },
    [9419] = { xp = 6600, choice = { { 13446, 2 }, { 13444, 2 } } },
    [9422] = { xp = 6600, choice = { { 13446, 2 }, { 13444, 2 } } },
    [9664] = { xp = 660 },
    [9665] = { xp = 660 },
    [39000] = { xp = 1040, reward = { 51715 } },
    [39001] = { xp = 2375 },
    [39982] = { xp = 50 },
    [39983] = { xp = 50 },
    [39984] = { xp = 50, reward = { 41059 } },
    [39986] = { xp = 50 },
    [39987] = { xp = 50 },
    [39988] = { xp = 50 },
    [39989] = { xp = 50, reward = { 41059 } },
    [39991] = { xp = 420 },
    [39992] = { xp = 420 },
    [39994] = { xp = 10 },
    [39995] = { xp = 200 },
    [39996] = { xp = 200 },
    [39997] = { xp = 10 },
    [39998] = { xp = 200 },
    [39999] = { xp = 400, reward = { 40065 } },
    [40001] = { xp = 9100 },
    [40002] = { xp = 8400 },
    [40003] = { xp = 9100 },
    [40005] = { xp = 6000, reward = { { 50741, 20 } } },
    [40006] = { xp = 6000, reward = { { 50739, 20 } } },
    [40014] = { xp = 1950 },
    [40015] = { xp = 2350, reward = { 60525 } },
    [40016] = { xp = 2100 },
    [40017] = { xp = 2000 },
    [40018] = { xp = 2475 },
    [40019] = { xp = 2100 },
    [40020] = { xp = 1950 },
    [40021] = { xp = 2000 },
    [40022] = { xp = 2500, reward = { 60124 } },
    [40023] = { xp = 175 },
    [40024] = { xp = 1950 },
    [40025] = { xp = 2250 },
    [40026] = { xp = 850, reward = { 60126 } },
    [40027] = { xp = 2250 },
    [40028] = { xp = 2800, reward = { 60129 } },
    [40029] = { xp = 2700 },
    [40030] = { xp = 2475, choice = { 60131, 60132 } },
    [40031] = { xp = 2350 },
    [40032] = { xp = 2350 },
    [40033] = { xp = 5000 },
    [40034] = { xp = 750 },
    [40035] = { xp = 6000 },
    [40036] = { xp = 5600, reward = { 60138 } },
    [40037] = { xp = 5700 },
    [40038] = { xp = 5700 },
    [40039] = { xp = 6000 },
    [40040] = { xp = 250 },
    [40041] = { xp = 5450 },
    [40042] = { xp = 1000 },
    [40043] = { xp = 250 },
    [40044] = { xp = 5650 },
    [40045] = { xp = 450 },
    [40046] = { xp = 5650 },
    [40047] = { xp = 3250 },
    [40048] = { xp = 1250 },
    [40051] = { xp = 500 },
    [40052] = { xp = 500 },
    [40053] = { xp = 500 },
    [40054] = { xp = 500 },
    [40055] = { xp = 500 },
    [40056] = { xp = 5000 },
    [40057] = { xp = 6250, reward = { 60152, 60153 } },
    [40061] = { xp = 6600, reward = { 40061 } },
    [40062] = { xp = 6500 },
    [40063] = { xp = 5650 },
    [40064] = { xp = 6000, reward = { 60161 } },
    [40065] = { xp = 5500 },
    [40066] = { xp = 5500 },
    [40067] = { xp = 400 },
    [40068] = { xp = 1000, choice = { 60164, 60165 } },
    [40071] = { xp = 600 },
    [40072] = { xp = 2750 },
    [40073] = { xp = 2500 },
    [40074] = { xp = 450 },
    [40075] = { xp = 1850, reward = { 60169 } },
    [40076] = { xp = 2650 },
    [40077] = { xp = 2750 },
    [40078] = { xp = 2750 },
    [40079] = { xp = 2750 },
    [40080] = { xp = 200 },
    [40081] = { xp = 1150 },
    [40082] = { xp = 1450 },
    [40083] = { xp = 950 },
    [40084] = { xp = 1450, reward = { { 3385, 3 } }, choice = { 60379, 60380 } },
    [40085] = { xp = 1050 },
    [40086] = { xp = 200 },
    [40087] = { xp = 980 },
    [40088] = { xp = 1250 },
    [40089] = { xp = 2750 },
    [40090] = { xp = 2750, reward = { 60179 } },
    [40091] = { xp = 3450, choice = { 60180, 60181, 60182, 60183 } },
    [40092] = { xp = 4450 },
    [40093] = { xp = 4450 },
    [40094] = { xp = 4850, reward = { 60187 } },
    [40095] = { xp = 2950 },
    [40096] = { xp = 1150 },
    [40097] = { xp = 1150 },
    [40098] = { xp = 400 },
    [40099] = { xp = 1500 },
    [40100] = { xp = 660 },
    [40101] = { xp = 6600 },
    [40102] = { xp = 660 },
    [40103] = { xp = 6600 },
    [40104] = { xp = 660 },
    [40105] = { xp = 6600 },
    [40106] = { xp = 660 },
    [40107] = { xp = 9950 },
    [40108] = { xp = 660 },
    [40109] = { xp = 6600 },
    [40110] = { xp = 660 },
    [40111] = { xp = 6600 },
    [40112] = { xp = 660 },
    [40113] = { xp = 6600 },
    [40114] = { xp = 660 },
    [40115] = { xp = 9950 },
    [40120] = { xp = 1350 },
    [40121] = { xp = 1650, reward = { 60112 } },
    [40122] = { xp = 2175 },
    [40123] = { xp = 5100 },
    [40124] = { xp = 6000 },
    [40125] = { xp = 2150 },
    [40126] = { xp = 2150 },
    [40127] = { xp = 7150, choice = { 60116, 60117, 60118 } },
    [40128] = { xp = 1075 },
    [40129] = { xp = 4075 },
    [40130] = { xp = 1075 },
    [40131] = { xp = 4075 },
    [40132] = { xp = 8075, reward = { 60518 } },
    [40133] = { xp = 8075, reward = { 60518 } },
    [40136] = { xp = 950 },
    [40137] = { xp = 1100 },
    [40138] = { xp = 1900 },
    [40139] = { xp = 1500 },
    [40140] = { xp = 1900 },
    [40141] = { xp = 4650 },
    [40142] = { xp = 4850 },
    [40143] = { xp = 4850 },
    [40144] = { xp = 6350, choice = { 60209, 60210, 60211 } },
    [40145] = { xp = 400 },
    [40146] = { xp = 400 },
    [40147] = { xp = 3650, choice = { 60213, 60214, 60215, 60216 } },
    [40148] = { xp = 4800 },
    [40149] = { xp = 4800 },
    [40150] = { xp = 5000, choice = { 60220, 60221 } },
    [40151] = { xp = 5200, choice = { 60223, 60224 } },
    [40152] = { xp = 4900 },
    [40153] = { xp = 4650 },
    [40155] = { xp = 4900 },
    [40156] = { xp = 5300, choice = { 60228, 60229 } },
    [40157] = { xp = 6000 },
    [40158] = { xp = 4800 },
    [40159] = { xp = 5600, choice = { 60233, 60234 } },
    [40160] = { xp = 4750 },
    [40161] = { xp = 4800, reward = { 60237 } },
    [40162] = { xp = 4650, reward = { 60239 } },
    [40163] = { xp = 300 },
    [40164] = { xp = 300 },
    [40165] = { xp = 4750 },
    [40166] = { xp = 400 },
    [40167] = { xp = 400 },
    [40168] = { xp = 400 },
    [40169] = { xp = 450 },
    [40170] = { xp = 4750 },
    [40171] = { xp = 450 },
    [40172] = { xp = 300 },
    [40173] = { xp = 750 },
    [40174] = { xp = 750 },
    [40175] = { xp = 2850 },
    [40176] = { xp = 4650 },
    [40177] = { xp = 4700 },
    [40178] = { xp = 750 },
    [40179] = { xp = 1250 },
    [40180] = { xp = 1250 },
    [40183] = { xp = 1000 },
    [40184] = { xp = 500 },
    [40185] = { xp = 1250 },
    [40186] = { xp = 1250 },
    [40187] = { xp = 750 },
    [40188] = { xp = 3700 },
    [40189] = { xp = 4750 },
    [40190] = { xp = 4700 },
    [40191] = { xp = 4650 },
    [40192] = { xp = 1030 },
    [40193] = { xp = 1300 },
    [40194] = { xp = 4900 },
    [40195] = { xp = 6100, choice = { 60268, 60269 } },
    [40196] = { xp = 6100, reward = { 51892 } },
    [40197] = { xp = 1300 },
    [40198] = { xp = 3350, reward = { 60272 } },
    [40199] = { xp = 4750 },
    [40200] = { xp = 6150, choice = { 60274, 60275 } },
    [40201] = { xp = 500 },
    [40202] = { xp = 500 },
    [40203] = { xp = 4500, choice = { 60277, 60278 } },
    [40204] = { xp = 500 },
    [40205] = { xp = 4500, reward = { 60279 } },
    [40206] = { xp = 2250 },
    [40207] = { xp = 2250 },
    [40208] = { xp = 3250 },
    [40209] = { xp = 3250, choice = { 60283, 60284, 60285, 60286 } },
    [40210] = { xp = 400 },
    [40211] = { xp = 4150 },
    [40212] = { xp = 2100 },
    [40213] = { xp = 6250 },
    [40214] = { xp = 6550, choice = { 83513, 83514, 83515 } },
    [40216] = { xp = 950 },
    [40217] = { xp = 800 },
    [40218] = { xp = 4750 },
    [40219] = { xp = 4950, reward = { 60300 } },
    [40220] = { xp = 400 },
    [40221] = { choice = { 23122, 23123 } },
    [40222] = { xp = 1350 },
    [40223] = { xp = 2850 },
    [40224] = { xp = 1050 },
    [40225] = { xp = 1050 },
    [40226] = { xp = 3450, choice = { 60307, 60308, 60309 } },
    [40227] = { xp = 1850 },
    [40228] = { xp = 2750 },
    [40229] = { xp = 2750 },
    [40230] = { xp = 1300 },
    [40231] = { xp = 450 },
    [40232] = { xp = 450 },
    [40233] = { xp = 3550, choice = { 60316, 60317, 60318 } },
    [40234] = { xp = 800 },
    [40235] = { xp = 5850 },
    [40236] = { xp = 450 },
    [40237] = { xp = 7000 },
    [40238] = { xp = 6250 },
    [40239] = { xp = 8250 },
    [40240] = { xp = 300 },
    [40241] = { xp = 8500 },
    [40242] = { xp = 5650 },
    [40243] = { xp = 5800 },
    [40244] = { xp = 5000 },
    [40245] = { xp = 5450 },
    [40246] = { xp = 5650 },
    [40247] = { xp = 370 },
    [40248] = { xp = 8400 },
    [40249] = { xp = 8400 },
    [40250] = { xp = 4200 },
    [40251] = { xp = 2150 },
    [40252] = { xp = 3700 },
    [40253] = { xp = 6500 },
    [40254] = { xp = 7200, choice = { 60333, 60334 } },
    [40255] = { xp = 600 },
    [40256] = { xp = 5800 },
    [40257] = { xp = 5800 },
    [40258] = { xp = 5400 },
    [40259] = { xp = 8500, reward = { 81060 } },
    [40260] = { xp = 1000 },
    [40261] = { xp = 850 },
    [40262] = { xp = 4200 },
    [40263] = { xp = 10000, choice = { 60338, 60339 } },
    [40264] = { xp = 450 },
    [40265] = { xp = 4800 },
    [40266] = { xp = 4800 },
    [40267] = { xp = 3050 },
    [40268] = { xp = 4750 },
    [40269] = { xp = 4850 },
    [40270] = { xp = 6250 },
    [40271] = { xp = 850 },
    [40272] = { xp = 6150, choice = { 60346, 60347, 60348 } },
    [40274] = { xp = 4400, reward = { 6256 } },
    [40275] = { xp = 4700 },
    [40276] = { xp = 5100, choice = { 60220, 60221 } },
    [40277] = { xp = 1750, choice = { 60173, 60175 } },
    [40278] = { xp = 110 },
    [40279] = { xp = 110 },
    [40280] = { xp = 270 },
    [40281] = { xp = 970 },
    [40282] = { xp = 970, choice = { 60392, 60393 } },
    [40283] = { xp = 4950, choice = { 60394, 60395 } },
    [40284] = { xp = 4850 },
    [40285] = { xp = 4600 },
    [40286] = { xp = 5150 },
    [40287] = { xp = 5600 },
    [40288] = { xp = 5250 },
    [40289] = { xp = 1500, reward = { 60400 } },
    [40290] = { xp = 4750 },
    [40291] = { xp = 4850 },
    [40292] = { xp = 4650 },
    [40293] = { xp = 1000 },
    [40294] = { xp = 300 },
    [40295] = { xp = 5100 },
    [40296] = { xp = 750 },
    [40297] = { xp = 6800, choice = { 60405, 60406, 60407 } },
    [40298] = { xp = 7500 },
    [40299] = { reward = { 83417 } },
    [40300] = { xp = 750 },
    [40301] = { xp = 1500 },
    [40302] = { xp = 2000, reward = { 23720 } },
    [40303] = { xp = 5750, choice = { 60451, 60452, 60453 } },
    [40304] = { xp = 6250 },
    [40305] = { xp = 6250 },
    [40306] = { xp = 3150 },
    [40307] = { xp = 3150 },
    [40308] = { xp = 6150 },
    [40309] = { xp = 6150, reward = { 51356 } },
    [40310] = { xp = 6150, choice = { 60459, 60460, 60461 } },
    [40311] = { xp = 6250 },
    [40312] = { xp = 6250 },
    [40313] = { xp = 3150 },
    [40314] = { xp = 3150 },
    [40315] = { xp = 6250 },
    [40316] = { xp = 1250, reward = { 51356 } },
    [40317] = { xp = 7250, choice = { 60463, 60464, 60465 } },
    [40318] = { xp = 1150 },
    [40319] = { xp = 1150 },
    [40320] = { xp = 1350 },
    [40321] = { xp = 1350 },
    [40322] = { xp = 1350 },
    [40323] = { xp = 3850 },
    [40324] = { xp = 4050, reward = { 60470 } },
    [40325] = { xp = 3850 },
    [40326] = { xp = 2450 },
    [40327] = { xp = 3100 },
    [40328] = { xp = 3250, reward = { 60475 } },
    [40329] = { xp = 3450 },
    [40330] = { xp = 1350 },
    [40331] = { xp = 3350 },
    [40332] = { xp = 450 },
    [40333] = { xp = 3250 },
    [40334] = { xp = 850, choice = { 60480, 60481 } },
    [40335] = { xp = 1250 },
    [40336] = { xp = 1250 },
    [40337] = { xp = 1250, reward = { 21114 } },
    [40338] = { xp = 250 },
    [40339] = { xp = 2100, reward = { 60495 } },
    [40342] = { choice = { 60497, 60498, 60499 } },
    [40343] = { xp = 250 },
    [40344] = { xp = 250 },
    [40345] = { xp = 3350 },
    [40346] = { xp = 350 },
    [40347] = { xp = 850 },
    [40348] = { xp = 3850 },
    [40349] = { xp = 250 },
    [40350] = { xp = 3550 },
    [40351] = { xp = 350 },
    [40352] = { xp = 1650 },
    [40353] = { xp = 3650 },
    [40354] = { xp = 1250 },
    [40355] = { xp = 1250 },
    [40356] = { xp = 1250 },
    [40357] = { xp = 1250 },
    [40358] = { xp = 1250 },
    [40359] = { xp = 1250 },
    [40360] = { xp = 1250 },
    [40361] = { xp = 1750 },
    [40362] = { xp = 1250 },
    [40363] = { xp = 8400 },
    [40364] = { xp = 875 },
    [40365] = { xp = 4200 },
    [40366] = { xp = 4200 },
    [40367] = { xp = 1175 },
    [40368] = { xp = 950 },
    [40369] = { xp = 13500, reward = { 81159 } },
    [40370] = { xp = 6784 },
    [40371] = { reward = { 65018 } },
    [40372] = { reward = { 83016 } },
    [40373] = { reward = { 83017 } },
    [40374] = { reward = { 83019 } },
    [40375] = { reward = { 83018 } },
    [40385] = { xp = 1067 },
    [40386] = { xp = 1067 },
    [40387] = { xp = 1067 },
    [40388] = { xp = 6300 },
    [40389] = { xp = 6800 },
    [40390] = { xp = 8800, choice = { 60522, 60523, 60524 } },
    [40391] = { xp = 2100 },
    [40392] = { xp = 175 },
    [40393] = { xp = 1875 },
    [40394] = { xp = 1067 },
    [40395] = { xp = 900 },
    [40396] = { xp = 1950, reward = { 70070 } },
    [40397] = { xp = 6125 },
    [40398] = { xp = 5850 },
    [40399] = { xp = 5950 },
    [40400] = { xp = 6350 },
    [40401] = { xp = 6350, reward = { 60536 } },
    [40402] = { xp = 2750 },
    [40403] = { xp = 1500, reward = { { 60585, 5 } } },
    [40404] = { xp = 2750, reward = { 60587 } },
    [40405] = { xp = 2750, reward = { { 17222, 10 } } },
    [40406] = { xp = 2750, reward = { 3823 } },
    [40407] = { xp = 2650, choice = { 60590, 60591 } },
    [40408] = { xp = 2500, reward = { { 60593, 5 } } },
    [40409] = { xp = 2450 },
    [40410] = { xp = 2650, reward = { 60596 } },
    [40411] = { xp = 1650 },
    [40412] = { xp = 850 },
    [40413] = { xp = 450 },
    [40414] = { xp = 2650, reward = { 60601 } },
    [40415] = { xp = 850 },
    [40416] = { xp = 700 },
    [40417] = { xp = 1250 },
    [40418] = { xp = 2400 },
    [40419] = { xp = 1200 },
    [40420] = { xp = 3500 },
    [40421] = { xp = 4200 },
    [40422] = { xp = 4700 },
    [40423] = { xp = 4200 },
    [40424] = { xp = 4000, choice = { 60608, 60609, 60610 } },
    [40425] = { xp = 6500, reward = { 60622 } },
    [40426] = { xp = 6500 },
    [40427] = { xp = 6500, choice = { 60624, 60625, 60626 } },
    [40428] = { xp = 4850 },
    [40429] = { xp = 4850 },
    [40430] = { xp = 4800, reward = { 60629 } },
    [40431] = { xp = 4650, choice = { 60631, 60632 } },
    [40432] = { xp = 5200 },
    [40433] = { xp = 850 },
    [40434] = { xp = 4750, reward = { { 13446, 2 }, 60636 } },
    [40435] = { xp = 4650 },
    [40436] = { xp = 2150 },
    [40437] = { xp = 3950, reward = { 60639 } },
    [40438] = { xp = 650 },
    [40439] = { xp = 2650 },
    [40440] = { xp = 2650 },
    [40441] = { xp = 4650 },
    [40442] = { xp = 2650 },
    [40443] = { xp = 6450 },
    [40444] = { xp = 7850, choice = { 60646, 60647, 60648, 60649 } },
    [40445] = { xp = 7400, reward = { 60650 } },
    [40446] = { xp = 1700 },
    [40447] = { xp = 1700, reward = { 60654 } },
    [40448] = { xp = 750 },
    [40449] = { xp = 2400, reward = { 60656 } },
    [40450] = { xp = 2250 },
    [40451] = { xp = 2275 },
    [40452] = { xp = 2275, reward = { 60657 } },
    [40453] = { xp = 2350, reward = { 60659 } },
    [40454] = { xp = 450 },
    [40455] = { xp = 450 },
    [40456] = { xp = 1000, reward = { 60661 } },
    [40457] = { xp = 1000, reward = { 60661 } },
    [40458] = { xp = 5600 },
    [40459] = { xp = 5100 },
    [40460] = { xp = 950 },
    [40461] = { xp = 350 },
    [40462] = { xp = 6150 },
    [40463] = { xp = 6150, choice = { 60665, 60666, 60667 } },
    [40464] = { xp = 6550, reward = { 60668 } },
    [40465] = { xp = 5100 },
    [40466] = { xp = 1500 },
    [40467] = { xp = 6200, reward = { 60672 } },
    [40468] = { xp = 6350, reward = { 60673 } },
    [40469] = { xp = 6150, reward = { 60675 } },
    [40470] = { xp = 6800 },
    [40471] = { xp = 1688, choice = { 60678, 60679 } },
    [40472] = { xp = 438 },
    [40473] = { xp = 438 },
    [40474] = { xp = 350 },
    [40475] = { xp = 800 },
    [40476] = { xp = 1350 },
    [40477] = { xp = 1400 },
    [40478] = { xp = 1550, choice = { 60684, 60685, 60686 } },
    [40479] = { xp = 300 },
    [40480] = { xp = 400 },
    [40481] = { xp = 1350 },
    [40482] = { xp = 1300 },
    [40483] = { xp = 350 },
    [40484] = { xp = 450 },
    [40485] = { xp = 2750, choice = { 60690, 60691, 60692 } },
    [40486] = { xp = 2250 },
    [40487] = { xp = 850 },
    [40488] = { xp = 850 },
    [40489] = { xp = 8850, choice = { 60694, 60695, 60696 } },
    [40490] = { xp = 6450, reward = { { 2686, 10 }, 60699 } },
    [40491] = { xp = 5025, choice = { 60700, 60701 } },
    [40492] = { xp = 5300 },
    [40493] = { xp = 5650, choice = { 60742, 60743 } },
    [40494] = { xp = 5100 },
    [40495] = { xp = 6400, reward = { 60715 } },
    [40496] = { xp = 5800 },
    [40497] = { xp = 4800 },
    [40498] = { xp = 6600, choice = { 60717, 60718, 60719 } },
    [40499] = { xp = 5450 },
    [40500] = { xp = 4650 },
    [40501] = { xp = 500 },
    [40502] = { xp = 500 },
    [40503] = { xp = 1000 },
    [40504] = { xp = 4650, choice = { 60734, 60735, 60736 } },
    [40505] = { xp = 5200 },
    [40506] = { xp = 400 },
    [40507] = { xp = 6100 },
    [40508] = { xp = 6100 },
    [40509] = { xp = 6500, reward = { 60739 } },
    [40510] = { xp = 5300 },
    [40511] = { xp = 2750 },
    [40512] = { xp = 3000 },
    [40513] = { xp = 4000, reward = { 60745 } },
    [40514] = { xp = 4500 },
    [40515] = { xp = 2500 },
    [40516] = { xp = 8200 },
    [40517] = { xp = 3500, reward = { 60755 } },
    [40518] = { xp = 2125, reward = { 60757 } },
    [40519] = { xp = 3850, reward = { 60759 } },
    [40520] = { xp = 4100 },
    [40521] = { xp = 3500 },
    [40522] = { xp = 500 },
    [40523] = { xp = 500 },
    [40524] = { xp = 850 },
    [40525] = { xp = 500 },
    [40526] = { xp = 4150 },
    [40527] = { xp = 6250, choice = { 60764, 60765 } },
    [40528] = { xp = 3000 },
    [40529] = { xp = 1000 },
    [40530] = { xp = 250 },
    [40531] = { xp = 3150 },
    [40532] = { xp = 3150 },
    [40533] = { xp = 3150 },
    [40534] = { xp = 4150 },
    [40535] = { xp = 5250 },
    [40536] = { xp = 7300 },
    [40537] = { xp = 7500, reward = { 60770 } },
    [40538] = { xp = 5100 },
    [40539] = { xp = 5900, choice = { 60771, 60772, 60773, 60774 } },
    [40540] = { xp = 1500 },
    [40541] = { xp = 2000 },
    [40542] = { xp = 1500 },
    [40543] = { xp = 1500 },
    [40544] = { xp = 1500 },
    [40545] = { xp = 1500 },
    [40546] = { xp = 2500, reward = { 22114 } },
    [40547] = { xp = 2500, reward = { 22114 } },
    [40548] = { xp = 450 },
    [40549] = { xp = 2750 },
    [40550] = { xp = 600 },
    [40551] = { xp = 2800 },
    [40552] = { xp = 500 },
    [40553] = { xp = 500 },
    [40554] = { xp = 950 },
    [40555] = { xp = 850 },
    [40556] = { xp = 450 },
    [40557] = { xp = 450 },
    [40558] = { xp = 1050 },
    [40559] = { xp = 850 },
    [40560] = { xp = 350 },
    [40561] = { xp = 2750 },
    [40562] = { xp = 2850 },
    [40563] = { xp = 800 },
    [40564] = { xp = 750 },
    [40565] = { xp = 3950, choice = { 60818, 60819, 60820, 60821 } },
    [40566] = { xp = 1500 },
    [40567] = { xp = 450 },
    [40568] = { xp = 500 },
    [40569] = { xp = 1750, reward = { 9197 } },
    [40570] = { xp = 500 },
    [40571] = { xp = 2500, choice = { 60826, 60827, 60828 } },
    [40572] = { xp = 450 },
    [40573] = { xp = 2650 },
    [40574] = { xp = 600 },
    [40575] = { xp = 2800 },
    [40576] = { xp = 450 },
    [40577] = { xp = 800 },
    [40578] = { xp = 450 },
    [40579] = { xp = 450 },
    [40580] = { xp = 400 },
    [40581] = { xp = 500 },
    [40582] = { xp = 800 },
    [40583] = { xp = 1750 },
    [40584] = { xp = 1750 },
    [40585] = { xp = 1750 },
    [40586] = { xp = 7800 },
    [40587] = { xp = 2750 },
    [40588] = { xp = 9000 },
    [40589] = { xp = 4950 },
    [40590] = { xp = 4550 },
    [40591] = { xp = 6150, choice = { 60835, 60847 } },
    [40592] = { xp = 5850, reward = { 60837 } },
    [40593] = { xp = 246 },
    [40594] = { xp = 250 },
    [40595] = { xp = 188 },
    [40596] = { xp = 188 },
    [40597] = { xp = 438 },
    [40598] = { xp = 250 },
    [40599] = { xp = 210 },
    [40600] = { xp = 1300 },
    [40601] = { xp = 400 },
    [40602] = { xp = 1600, choice = { 60843, 60844, 60845 } },
    [40603] = { xp = 350 },
    [40604] = { xp = 2850 },
    [40605] = { xp = 2250 },
    [40606] = { xp = 1150 },
    [40607] = { xp = 4850, reward = { { 4600, 4 } } },
    [40608] = { xp = 1650 },
    [40609] = { xp = 2650 },
    [40610] = { xp = 2750 },
    [40611] = { xp = 2500 },
    [40612] = { xp = 1000 },
    [40613] = { xp = 2950 },
    [40614] = { xp = 3600 },
    [40615] = { xp = 4000 },
    [40616] = { xp = 4000, choice = { 60853, 60854, 60855 } },
    [40620] = { xp = 2650 },
    [40621] = { xp = 350 },
    [40622] = { xp = 2500 },
    [40623] = { xp = 2750 },
    [40624] = { xp = 2800 },
    [40625] = { xp = 1000 },
    [40626] = { xp = 2950 },
    [40627] = { xp = 3600 },
    [40628] = { xp = 4000 },
    [40629] = { xp = 4000, choice = { 60854, 60859, 60860 } },
    [40633] = { xp = 350 },
    [40634] = { xp = 2100 },
    [40635] = { xp = 1900 },
    [40636] = { xp = 1650, choice = { 60863, 60864 } },
    [40637] = { xp = 1750, reward = { 60865 } },
    [40638] = { xp = 500 },
    [40639] = { xp = 1700 },
    [40640] = { xp = 1800 },
    [40641] = { xp = 2150, choice = { 60872, 60873 } },
    [40642] = { xp = 2500 },
    [40643] = { xp = 2250, reward = { 6049, 60876 } },
    [40644] = { xp = 1750 },
    [40645] = { xp = 75 },
    [40646] = { xp = 100 },
    [40647] = { xp = 2100 },
    [40648] = { xp = 3150, choice = { 60887, 60888, 60889 } },
    [40649] = { xp = 2800 },
    [40650] = { xp = 2800 },
    [40651] = { xp = 2800 },
    [40652] = { xp = 3000 },
    [40653] = { xp = 3400, reward = { { 21151, 5 } } },
    [40654] = { xp = 1800 },
    [40655] = { xp = 3600 },
    [40656] = { xp = 4400 },
    [40657] = { xp = 3600 },
    [40658] = { xp = 4400 },
    [40659] = { xp = 1800, reward = { 60896 } },
    [40660] = { xp = 1138 },
    [40661] = { xp = 3100 },
    [40662] = { xp = 1100 },
    [40663] = { xp = 2100 },
    [40664] = { xp = 4550 },
    [40665] = { xp = 9000 },
    [40666] = { xp = 2250 },
    [40667] = { xp = 1500 },
    [40668] = { xp = 275 },
    [40669] = { xp = 1150 },
    [40670] = { xp = 463 },
    [40671] = { xp = 210 },
    [40672] = { xp = 1500 },
    [40673] = { xp = 1650 },
    [40674] = { xp = 2450 },
    [40675] = { xp = 450, choice = { 60915, 60916, 60917 } },
    [40676] = { xp = 2800 },
    [40677] = { xp = 2800, choice = { 60920, 60921, 91765 } },
    [40678] = { xp = 2400 },
    [40679] = { xp = 1800 },
    [40680] = { xp = 1800 },
    [40681] = { xp = 2200 },
    [40682] = { xp = 1850 },
    [40683] = { xp = 1550, reward = { { 1710, 2 } } },
    [40684] = { xp = 120 },
    [40685] = { xp = 120 },
    [40686] = { xp = 820, reward = { 60925 } },
    [40687] = { xp = 3450 },
    [40688] = { xp = 2950, reward = { 60927 } },
    [40689] = { xp = 3450 },
    [40690] = { xp = 2950, choice = { 60928, 60929 } },
    [40691] = { xp = 450 },
    [40692] = { xp = 1850, reward = { 60931 } },
    [40693] = { xp = 2000, reward = { 60933, 60934 } },
    [40694] = { xp = 1350, reward = { { 2594, 2 } } },
    [40695] = { xp = 250 },
    [40696] = { xp = 275 },
    [40697] = { xp = 1650 },
    [40698] = { xp = 1450 },
    [40699] = { xp = 1850, reward = { 60938 } },
    [40700] = { xp = 1350 },
    [40701] = { xp = 1850 },
    [40702] = { xp = 1450 },
    [40703] = { xp = 2850 },
    [40704] = { xp = 1350 },
    [40705] = { xp = 1350 },
    [40706] = { xp = 2100 },
    [40707] = { xp = 1850 },
    [40708] = { xp = 8450 },
    [40712] = { xp = 2550 },
    [40713] = { xp = 2850 },
    [40714] = { xp = 800 },
    [40715] = { xp = 1450 },
    [40716] = { xp = 250 },
    [40717] = { xp = 3550, reward = { 60946, 60947 } },
    [40718] = { xp = 750 },
    [40719] = { xp = 3150 },
    [40720] = { xp = 300 },
    [40721] = { xp = 500 },
    [40722] = { xp = 3950, choice = { 60950, 60951, 60952, 60953 } },
    [40723] = { xp = 750 },
    [40724] = { xp = 5250, reward = { 60970 } },
    [40725] = { xp = 5000 },
    [40726] = { xp = 2500 },
    [40727] = { xp = 5100, reward = { 60960 } },
    [40728] = { xp = 5750, choice = { { 13446, 2 }, { 13444, 2 } } },
    [40729] = { xp = 4800 },
    [40730] = { xp = 1850 },
    [40731] = { xp = 1050 },
    [40732] = { xp = 5100 },
    [40733] = { xp = 500 },
    [40734] = { xp = 5550 },
    [40735] = { xp = 3550 },
    [40736] = { xp = 2550 },
    [40737] = { xp = 2150, reward = { 60955 } },
    [40738] = { xp = 2150 },
    [40739] = { reward = { { 60955, 3 } } },
    [40740] = { reward = { { 60955, 15 } } },
    [40741] = { xp = 5000 },
    [40742] = { xp = 5000, choice = { 60972, 60973, 60974, 60975 } },
    [40743] = { xp = 1250, reward = { { 60984, 10 } } },
    [40744] = { xp = 7500, reward = { 60985 } },
    [40745] = { xp = 8500, reward = { { 17402, 2 } } },
    [40746] = { xp = 8000, reward = { 51060 } },
    [40747] = { xp = 1500, reward = { 60982 } },
    [40748] = { xp = 5600, reward = { { 60983, 5 }, 51255 } },
    [40749] = { xp = 1875 },
    [40752] = { xp = 3500, reward = { 60976, 60979 } },
    [40753] = { xp = 3500, reward = { 60977, 60980 } },
    [40754] = { xp = 3500, reward = { 60978, 60981 } },
    [40755] = { xp = 3500 },
    [40756] = { xp = 300 },
    [40757] = { xp = 5300 },
    [40758] = { xp = 5450 },
    [40759] = { xp = 450 },
    [40760] = { xp = 1250, choice = { 60996, 60997 } },
    [40761] = { xp = 650 },
    [40762] = { xp = 500, reward = { 61068 } },
    [40763] = { xp = 4875 },
    [40764] = { xp = 4500 },
    [40765] = { xp = 650 },
    [40766] = { xp = 1400 },
    [40767] = { xp = 5200, reward = { 61074 } },
    [40768] = { xp = 5400, choice = { 61076, 61077 } },
    [40769] = { xp = 5250, reward = { 61079 } },
    [40770] = { xp = 5850, reward = { { 60954, 5 } } },
    [40771] = { xp = 5850, reward = { 61080 } },
    [40772] = { xp = 5000, reward = { 61082 } },
    [40773] = { xp = 5250 },
    [40774] = { xp = 5350 },
    [40775] = { xp = 5350 },
    [40776] = { xp = 5350 },
    [40777] = { xp = 250 },
    [40778] = { xp = 500, reward = { { 21254, 10 }, { 21241, 10 } } },
    [40779] = { xp = 6000, reward = { 84038 }, choice = { 61086, 61087, 61088 } },
    [40780] = { xp = 175 },
    [40781] = { xp = 175 },
    [40782] = { xp = 250 },
    [40783] = { xp = 250 },
    [40784] = { xp = 1850, reward = { 21044 } },
    [40785] = { xp = 6500, reward = { 61091, 61092 } },
    [40786] = { xp = 5650 },
    [40787] = { xp = 6250, reward = { 61095 } },
    [40788] = { xp = 5450, choice = { { 8952, 10 }, { 8766, 10 } } },
    [40789] = { xp = 850 },
    [40790] = { xp = 1200 },
    [40791] = { xp = 1250, reward = { 61100 } },
    [40792] = { xp = 1850 },
    [40793] = { xp = 2000 },
    [40794] = { xp = 1200 },
    [40796] = { xp = 2150 },
    [40797] = { xp = 1800, choice = { 61154, 61155, 61156 } },
    [40798] = { xp = 2300 },
    [40799] = { xp = 850 },
    [40800] = { xp = 1200, reward = { 23713 } },
    [40801] = { xp = 500 },
    [40802] = { xp = 1000 },
    [40803] = { xp = 2900 },
    [40804] = { xp = 600 },
    [40805] = { xp = 600 },
    [40806] = { xp = 1000, choice = { 61163, 61164, 61165, 61166 } },
    [40807] = { xp = 600 },
    [40808] = { xp = 2000 },
    [40809] = { xp = 2900 },
    [40810] = { xp = 600 },
    [40811] = { xp = 600 },
    [40812] = { xp = 1000, choice = { 61163, 61164, 61165, 61166 } },
    [40813] = { reward = { 61199 } },
    [40814] = { xp = 45, reward = { { 61199, 2 } } },
    [40815] = { xp = 45, reward = { { 61199, 2 } } },
    [40816] = { xp = 45, reward = { { 61199, 2 } } },
    [40817] = { xp = 3183 },
    [40818] = { xp = 3183 },
    [40819] = { xp = 3183 },
    [40820] = { xp = 3183 },
    [40821] = { xp = 3183 },
    [40822] = { xp = 3183 },
    [40823] = { xp = 3183 },
    [40824] = { xp = 3183 },
    [40825] = { xp = 3183 },
    [40826] = { xp = 6483 },
    [40827] = { xp = 9150 },
    [40828] = { xp = 12170 },
    [40829] = { xp = 3183, reward = { 61234 } },
    [40830] = { xp = 3300, reward = { 61259 } },
    [40841] = { xp = 3900, choice = { 61348, 61349 } },
    [40842] = { xp = 2000 },
    [40843] = { xp = 2300, reward = { { 1710, 5 } } },
    [40844] = { xp = 8 },
    [40845] = { xp = 3375 },
    [40846] = { xp = 8 },
    [40847] = { xp = 1275 },
    [40848] = { xp = 3175 },
    [40849] = { xp = 6200, choice = { 61353, 61354, 61355 } },
    [40850] = { xp = 38 },
    [40851] = { xp = 8 },
    [40852] = { xp = 3300 },
    [40853] = { xp = 3800 },
    [40854] = { xp = 3300 },
    [40855] = { xp = 3800 },
    [40856] = { xp = 335, choice = { 61383, 61384, 61385 } },
    [40857] = { xp = 1473, reward = { 61386 } },
    [40858] = { xp = 90 },
    [40859] = { xp = 800, reward = { 61389 } },
    [40860] = { xp = 440, reward = { 61391 } },
    [40861] = { xp = 305, reward = { 61393 } },
    [40862] = { xp = 6000 },
    [40863] = { xp = 1700, reward = { 61396 } },
    [40864] = { xp = 1700 },
    [40865] = { xp = 900, choice = { 61398, 61399 } },
    [40866] = { xp = 6200 },
    [40867] = { xp = 6500 },
    [40868] = { xp = 6800 },
    [40869] = { xp = 1025, choice = { 61404, 61405 } },
    [40870] = { xp = 6200, reward = { 61199, 61410 } },
    [40871] = { xp = 25, reward = { 61199 } },
    [40872] = { xp = 25, reward = { 51433 } },
    [40873] = { xp = 25, reward = { 61222 } },
    [40874] = { xp = 25, reward = { 61223 } },
    [40875] = { xp = 25, reward = { 61179 } },
    [40876] = { xp = 7100, reward = { 61199, 61411 } },
    [40877] = { xp = 650 },
    [40878] = { xp = 3750 },
    [40879] = { xp = 3750 },
    [40880] = { xp = 4083, reward = { 61419, 61420 } },
    [40881] = { xp = 3750 },
    [40882] = { xp = 95, reward = { 61422 } },
    [40883] = { xp = 25, reward = { 61220 } },
    [40884] = { xp = 25, reward = { 61221 } },
    [40885] = { xp = 25, reward = { 61423 } },
    [40886] = { xp = 25, reward = { 61226 } },
    [40888] = { xp = 25, reward = { 61425 } },
    [40889] = { xp = 25, reward = { 61426 } },
    [40890] = { xp = 25, reward = { 61427 } },
    [40891] = { xp = 7200, reward = { 61199, 61199 }, choice = { 61439, 61440 } },
    [40892] = { xp = 7200, reward = { 61199 } },
    [40893] = { xp = 6600, reward = { 61199 } },
    [40894] = { xp = 25, reward = { 61199 } },
    [40895] = { xp = 25, reward = { 61228 } },
    [40897] = { xp = 25, reward = { 61429 } },
    [40898] = { xp = 25, reward = { 61430 } },
    [40899] = { xp = 25, reward = { 61431 } },
    [40900] = { xp = 25, reward = { 61227 } },
    [40902] = { xp = 25, reward = { 61433 } },
    [40903] = { xp = 25, reward = { 61434 } },
    [40904] = { xp = 25, reward = { 61435 } },
    [40905] = { xp = 50 },
    [40906] = { xp = 50, reward = { 61445 } },
    [40907] = { xp = 180 },
    [40908] = { xp = 350, reward = { 61447 } },
    [40909] = { xp = 7200, reward = { 61456, 61199 } },
    [40910] = { xp = 25, reward = { 61437 } },
    [40911] = { xp = 25, reward = { 61436 } },
    [40912] = { xp = 25, reward = { 61438 } },
    [40913] = { xp = 25, reward = { 81160 } },
    [40923] = { xp = 1500, reward = { 61465 } },
    [40924] = { xp = 3700, choice = { 61467, 61468 } },
    [40925] = { xp = 3350 },
    [40926] = { xp = 3350 },
    [40927] = { xp = 3700, choice = { 61471, 61472 } },
    [40928] = { xp = 3300 },
    [40929] = { xp = 550 },
    [40930] = { xp = 3750 },
    [40931] = { xp = 3750, choice = { 61475, 61476 } },
    [40932] = { xp = 2800 },
    [40933] = { xp = 550 },
    [40934] = { xp = 3300 },
    [40935] = { xp = 3800, reward = { 61478 } },
    [40936] = { xp = 3250 },
    [40937] = { xp = 3250 },
    [40938] = { xp = 3650, reward = { 61481 } },
    [40939] = { xp = 2950, reward = { 61483 } },
    [40940] = { xp = 2800 },
    [40941] = { xp = 2800 },
    [40942] = { xp = 4100 },
    [40943] = { xp = 4700, choice = { 61486, 61487 } },
    [40944] = { xp = 350 },
    [40945] = { xp = 4100, reward = { 61489, 61490 } },
    [40946] = { xp = 3150 },
    [40947] = { xp = 3850, reward = { 61492, 61493 } },
    [40948] = { xp = 1100 },
    [40949] = { xp = 3750 },
    [40950] = { xp = 1150 },
    [40951] = { xp = 650 },
    [40952] = { xp = 67 },
    [40953] = { xp = 3950 },
    [40954] = { xp = 350 },
    [40955] = { xp = 3850 },
    [40956] = { xp = 7400, reward = { 61369 }, choice = { 61497, 61498, 61499 } },
    [40957] = { xp = 650 },
    [40958] = { xp = 6500 },
    [40959] = { xp = 9500 },
    [40960] = { xp = 3500 },
    [40961] = { xp = 3500 },
    [40962] = { xp = 6500, reward = { 50545 } },
    [40963] = { xp = 9500, choice = { 61195, 61194, 61193 } },
    [40964] = { xp = 450 },
    [40965] = { xp = 3800 },
    [40966] = { xp = 5500, choice = { 61601, 61602, 61603, 61604 } },
    [40967] = { xp = 4800, reward = { 61605 } },
    [40968] = { xp = 900 },
    [40969] = { xp = 450 },
    [40970] = { xp = 4000 },
    [40971] = { xp = 2000, choice = { 61608, 61609 } },
    [40972] = { xp = 450 },
    [40973] = { reward = { { 61199, 5 } } },
    [40974] = { xp = 4100, choice = { 61490, 61619 } },
    [40975] = { xp = 4850, choice = { 61620, 61621, 61622 } },
    [40976] = { xp = 3450, reward = { 61623 } },
    [40977] = { xp = 3100 },
    [40978] = { xp = 3100 },
    [40979] = { xp = 5200, choice = { 61627, 61628, 61629, 61630 } },
    [40980] = { xp = 4950 },
    [40981] = { xp = 5000 },
    [40982] = { xp = 450, choice = { 61633, 61634 } },
    [40983] = { xp = 35 },
    [40984] = { xp = 6500 },
    [40985] = { xp = 50 },
    [40986] = { xp = 6800 },
    [40987] = { xp = 6500 },
    [40988] = { xp = 6500 },
    [40989] = { xp = 50 },
    [40990] = { xp = 7800, reward = { { 61199, 5 } }, choice = { 61645, 61646, 61647 } },
    [40991] = { xp = 3450 },
    [40992] = { xp = 3450, reward = { { 6048, 3 } } },
    [40993] = { xp = 3750 },
    [40994] = { xp = 4350 },
    [40995] = { xp = 4850 },
    [40996] = { xp = 5100 },
    [40997] = { xp = 95, choice = { 61660, 61661, 61662 } },
    [40998] = { xp = 1550 },
    [40999] = { xp = 5150 },
    [41000] = { xp = 5320 },
    [41001] = { xp = 1550 },
    [41002] = { xp = 1550 },
    [41003] = { xp = 2680 },
    [41004] = { xp = 3150, reward = { 61666 } },
    [41005] = { xp = 25, reward = { { 61675, 5 } } },
    [41006] = { xp = 25, reward = { 51210 } },
    [41007] = { xp = 25, reward = { { 61198, 15 } } },
    [41008] = { xp = 25, reward = { 50535 } },
    [41009] = { xp = 25, reward = { 51362 } },
    [41010] = { xp = 25, reward = { 51360 } },
    [41011] = { xp = 6800 },
    [41012] = { xp = 6500 },
    [41013] = { xp = 7200 },
    [41014] = { reward = { 61696 } },
    [41015] = { xp = 7800, reward = { 61731 } },
    [41016] = { xp = 7800, reward = { 61199, 61703 } },
    [41017] = { xp = 7100, reward = { 61199, 61705 } },
    [41018] = { reward = { 61199 } },
    [41019] = { reward = { 61199 } },
    [41020] = { xp = 8100, reward = { { 61199, 2 } }, choice = { 61708, 61709, 61710 } },
    [41021] = { reward = { 61199 } },
    [41022] = { xp = 6600, reward = { 61199 } },
    [41023] = { xp = 60 },
    [41024] = { xp = 60 },
    [41025] = { xp = 6800 },
    [41026] = { xp = 2500, reward = { 61199, 61717 } },
    [41027] = { xp = 7200 },
    [41028] = { xp = 4000 },
    [41029] = { xp = 7200 },
    [41030] = { xp = 1200, reward = { 61081 } },
    [41031] = { reward = { 61081 } },
    [41032] = { xp = 3550 },
    [41033] = { xp = 3550 },
    [41034] = { xp = 345, reward = { 61723 } },
    [41035] = { xp = 345, reward = { { 2450, 5 }, { 1710, 2 } } },
    [41036] = { xp = 400, choice = { 61725, 61726, 61727 } },
    [41037] = { xp = 350, choice = { 61729, 61730 } },
    [41038] = { choice = { 61650, 61651, 61740 } },
    [41039] = { xp = 3300 },
    [41040] = { xp = 3650 },
    [41041] = { xp = 2900 },
    [41042] = { xp = 800, reward = { 61514 } },
    [41043] = { xp = 3850, reward = { 61513 } },
    [41044] = { xp = 400 },
    [41045] = { xp = 3650, reward = { { 3928, 5 } } },
    [41046] = { xp = 1200 },
    [41047] = { xp = 500 },
    [41048] = { xp = 4050, reward = { 61512 } },
    [41049] = { xp = 700 },
    [41050] = { xp = 3850 },
    [41051] = { xp = 3950 },
    [41052] = { xp = 5120, reward = { 61517 } },
    [41053] = { xp = 1250 },
    [41054] = { xp = 225 },
    [41055] = { reward = { { 61199, 2 } } },
    [41056] = { xp = 25, reward = { 61753 } },
    [41057] = { xp = 25, reward = { 61754 } },
    [41058] = { xp = 25, reward = { 61755 } },
    [41059] = { xp = 25, reward = { 61756 } },
    [41060] = { xp = 25, reward = { 61757 } },
    [41061] = { xp = 25, reward = { 61758 } },
    [41062] = { xp = 6550 },
    [41063] = { xp = 3550 },
    [41064] = { xp = 3550 },
    [41065] = { xp = 6550 },
    [41066] = { xp = 3550 },
    [41067] = { xp = 9550 },
    [41068] = { reward = { { 61199, 2 } } },
    [41069] = { reward = { { 61199, 2 } } },
    [41070] = { xp = 520, reward = { 61762 } },
    [41071] = { xp = 525 },
    [41072] = { xp = 45 },
    [41073] = { xp = 95 },
    [41074] = { xp = 480, reward = { 61765 } },
    [41075] = { xp = 125 },
    [41076] = { xp = 495 },
    [41077] = { xp = 85, reward = { 61767 } },
    [41078] = { xp = 7200 },
    [41079] = { reward = { 92005 } },
    [41080] = { reward = { 92006 } },
    [41081] = { reward = { 92007 } },
    [41082] = { reward = { 92008 } },
    [41087] = { reward = { 9550 } },
    [41088] = { xp = 6450 },
    [41090] = { xp = 5875 },
    [41091] = { xp = 475 },
    [41092] = { xp = 488 },
    [41093] = { xp = 875 },
    [41094] = { xp = 8300 },
    [41095] = { xp = 7100 },
    [41096] = { xp = 475 },
    [41097] = { xp = 575, reward = { { 61199, 2 } } },
    [41098] = { xp = 28 },
    [41099] = { xp = 28 },
    [41102] = { xp = 28 },
    [41103] = { xp = 28 },
    [41104] = { xp = 28 },
    [41105] = { xp = 28 },
    [41106] = { xp = 475 },
    [41107] = { xp = 330 },
    [41108] = { xp = 330 },
    [41109] = { xp = 330 },
    [41110] = { xp = 330 },
    [41111] = { xp = 25, reward = { 61792 } },
    [41112] = { xp = 4250 },
    [41113] = { xp = 4250 },
    [41114] = { xp = 4650, reward = { 92001 } },
    [41117] = { xp = 385, reward = { 92003 } },
    [41118] = { reward = { 61794 } },
    [41119] = { reward = { 61799 } },
    [41120] = { xp = 3850 },
    [41121] = { xp = 3850 },
    [41122] = { xp = 3850 },
    [41123] = { xp = 330 },
    [41127] = { xp = 225 },
    [41128] = { reward = { { 61198, 3 } } },
    [41129] = { reward = { 61803 } },
    [41130] = { xp = 50 },
    [41131] = { xp = 840 },
    [41132] = { xp = 840 },
    [41133] = { xp = 840 },
    [41134] = { xp = 420 },
    [41135] = { xp = 40 },
    [41136] = { xp = 3183 },
    [41137] = { xp = 3183 },
    [41138] = { xp = 6500 },
    [41139] = { xp = 6500, choice = { 60624, 60625, 60626 } },
    [41140] = { xp = 4400 },
    [41141] = { xp = 5600 },
    [41142] = { xp = 7933 },
    [41143] = { xp = 1200, reward = { 40080 } },
    [41144] = { xp = 4600 },
    [41145] = { xp = 670 },
    [41146] = { xp = 4600 },
    [41147] = { xp = 350 },
    [41148] = { xp = 350 },
    [41149] = { xp = 1350, reward = { 41011 } },
    [41150] = { xp = 1700, choice = { 41013, 41014 } },
    [41151] = { xp = 1700 },
    [41152] = { xp = 3400, choice = { 41016, 41017, 41018 } },
    [41153] = { xp = 2500, choice = { 41019, 41020, 41021 } },
    [41154] = { xp = 1700 },
    [41155] = { xp = 700 },
    [41156] = { xp = 700 },
    [41157] = { xp = 700 },
    [41158] = { xp = 3600, choice = { 41023, 41024, 41025, 41026 } },
    [41159] = { xp = 1800 },
    [41160] = { xp = 1800 },
    [41161] = { xp = 4700 },
    [41162] = { xp = 6300, choice = { { 1180, 2 }, { 955, 2 } } },
    [41163] = { xp = 4100 },
    [41164] = { xp = 4200 },
    [41165] = { xp = 1100 },
    [41166] = { xp = 2800 },
    [41167] = { xp = 4700, choice = { 41034, 41035 } },
    [41168] = { xp = 3700, reward = { 30819 } },
    [41169] = { xp = 1200 },
    [41170] = { xp = 1200 },
    [41171] = { xp = 4700 },
    [41172] = { xp = 5800 },
    [41173] = { xp = 7800, choice = { 41054, 41055, 41056 } },
    [41174] = { xp = 4800, reward = { { 118, 2 } } },
    [41175] = { xp = 4800 },
    [41176] = { xp = 4700, reward = { { 41059, 20 } } },
    [41177] = { xp = 840 },
    [41178] = { xp = 840 },
    [41179] = { xp = 840 },
    [41180] = { xp = 420 },
    [41181] = { xp = 8400 },
    [41182] = { xp = 8400, choice = { 7508, 9513 } },
    [41183] = { xp = 4700, reward = { 41070 } },
    [41184] = { xp = 5600 },
    [41185] = { xp = 5600 },
    [41186] = { xp = 7600, choice = { 41074, 41075 } },
    [41187] = { xp = 525 },
    [41188] = { xp = 2217, choice = { 41103, 41104 } },
    [41189] = { xp = 2917, choice = { 41105, 41106 } },
    [41190] = { xp = 4200, choice = { 41107, 41108 } },
    [41191] = { xp = 3208, reward = { 80221 } },
    [41192] = { xp = 5250, choice = { 41109, 41110, 41111 } },
    [41193] = { xp = 4550, choice = { 41112, 41113, 41114 } },
    [41194] = { xp = 6533 },
    [41195] = { xp = 817, reward = { 41115 } },
    [41196] = { xp = 4550, choice = { 41116, 41117 } },
    [41197] = { xp = 1517, choice = { { 2070, 5 }, { 159, 5 } } },
    [41198] = { xp = 6200 },
    [41199] = { xp = 6200 },
    [41200] = { xp = 7600, choice = { 41125, 41126, 41127, 41128 } },
    [41201] = { xp = 2100 },
    [41202] = { xp = 3900, choice = { 41134, 41135, 41136 } },
    [41203] = { xp = 400 },
    [41204] = { xp = 400 },
    [41205] = { xp = 400 },
    [41206] = { xp = 400 },
    [41207] = { xp = 400 },
    [41208] = { xp = 2400 },
    [41209] = { xp = 1650 },
    [41210] = { xp = 1750 },
    [41211] = { xp = 1750 },
    [41212] = { xp = 1850 },
    [41213] = { xp = 2150, choice = { 41148, 41149, 41150 } },
    [41214] = { xp = 7400, reward = { { 4604, 20 } } },
    [41215] = { xp = 10200, choice = { 41151, 41152 } },
    [41216] = { xp = 9100, choice = { 41153, 41154 } },
    [41217] = { xp = 6800, reward = { 41155 } },
    [41218] = { xp = 6300, choice = { { 118, 3 }, { 3382, 3 }, 6372 } },
    [41219] = { xp = 8200, choice = { 41156, 41157 } },
    [41220] = { xp = 9100 },
    [41221] = { xp = 3100 },
    [41222] = { xp = 3100, choice = { 41158, 41159 } },
    [41223] = { xp = 3100 },
    [41224] = { xp = 7000 },
    [41225] = { xp = 900 },
    [41226] = { xp = 400 },
    [41227] = { xp = 400 },
    [41228] = { xp = 400 },
    [41229] = { xp = 400 },
    [41230] = { xp = 400 },
    [41231] = { xp = 400 },
    [41232] = { xp = 7300 },
    [41233] = { xp = 9200, reward = { 41189 } },
    [41234] = { xp = 3100 },
    [41235] = { xp = 3500, reward = { 41195 } },
    [41236] = { xp = 1200 },
    [41237] = { xp = 8500 },
    [41238] = { xp = 3500 },
    [41239] = { xp = 900 },
    [41240] = { xp = 900 },
    [41241] = { xp = 5400 },
    [41242] = { xp = 1100 },
    [41243] = { xp = 3100, choice = { 41182, 41183 } },
    [41244] = { xp = 3100 },
    [41245] = { xp = 8100 },
    [41246] = { xp = 9200, reward = { 41184 } },
    [41247] = { xp = 4500, reward = { 41185 } },
    [41248] = { xp = 9800, reward = { { 5996, 3 } } },
    [41249] = { xp = 11500, choice = { 41186, 41187, 41188 } },
    [41250] = { xp = 1500 },
    [41251] = { xp = 7500, choice = { 41190, 41191 } },
    [41252] = { xp = 11000, choice = { 41192, 41193 } },
    [41253] = { xp = 9300 },
    [41254] = { xp = 8600, reward = { 41194 } },
    [41255] = { xp = 8600 },
    [41256] = { xp = 7900 },
    [41257] = { xp = 8400, choice = { 9514, 7507 } },
    [41258] = { xp = 875 },
    [41259] = { xp = 3250 },
    [41260] = { xp = 8400, reward = { 6984 } },
    [41261] = { xp = 900 },
    [41262] = { xp = 8400, reward = { 7298 } },
    [41263] = { xp = 3400, reward = { 16605 } },
    [41264] = { xp = 6800 },
    [41265] = { xp = 4800 },
    [41266] = { xp = 400 },
    [41267] = { xp = 1950, reward = { { 2455, 3 } }, choice = { { 1180, 2 }, { 955, 2 } } },
    [41268] = { xp = 250 },
    [41269] = { xp = 1950 },
    [41270] = { xp = 150 },
    [41271] = { xp = 250 },
    [41272] = { xp = 1950 },
    [41273] = { xp = 150 },
    [41274] = { xp = 4900, reward = { 41303 } },
    [41275] = { xp = 1900 },
    [41276] = { xp = 1900 },
    [41277] = { xp = 1900 },
    [41278] = { xp = 1900 },
    [41279] = { xp = 3600, reward = { 70156, 70157, 70158 } },
    [41280] = { xp = 3200 },
    [41281] = { xp = 5483 },
    [41282] = { xp = 3400 },
    [41283] = { xp = 3200, reward = { 70133 } },
    [41284] = { xp = 3200, reward = { 70132 } },
    [41285] = { xp = 4900, reward = { 70134 } },
    [41286] = { xp = 2600 },
    [41287] = { xp = 3200, reward = { 70133 } },
    [41288] = { xp = 3200, reward = { 70132 } },
    [41289] = { xp = 4900, reward = { 70134 } },
    [41290] = { xp = 2600 },
    [41291] = { xp = 3600 },
    [41292] = { xp = 4600 },
    [41293] = { xp = 3600, reward = { 70135 } },
    [41294] = { xp = 3600, reward = { 70136 } },
    [41295] = { xp = 3600, reward = { 70137 } },
    [41296] = { xp = 1900 },
    [41297] = { xp = 3900 },
    [41298] = { xp = 4300 },
    [41299] = { xp = 800, reward = { 70140 } },
    [41300] = { xp = 700 },
    [41301] = { xp = 2500 },
    [41302] = { xp = 800, reward = { 70139 } },
    [41303] = { xp = 1200 },
    [41304] = { xp = 2300 },
    [41305] = { xp = 4317, reward = { 70139 } },
    [41306] = { xp = 3850 },
    [41307] = { xp = 5017 },
    [41308] = { xp = 3750 },
    [41309] = { xp = 1300, reward = { 70181 } },
    [41310] = { xp = 2567 },
    [41311] = { xp = 7233 },
    [41312] = { xp = 7233, reward = { 41372 } },
    [41313] = { xp = 5200 },
    [41314] = { xp = 4600 },
    [41315] = { xp = 5000, reward = { 70182 } },
    [41316] = { xp = 3750 },
    [41317] = { xp = 9042 },
    [41318] = { xp = 5750, reward = { 70175 } },
    [41319] = { xp = 5750, reward = { 70223 } },
    [41320] = { xp = 2300 },
    [41321] = { xp = 5300 },
    [41322] = { xp = 5300 },
    [41323] = { xp = 7350 },
    [41324] = { xp = 2300 },
    [41325] = { xp = 6300 },
    [41326] = { xp = 9683, choice = { 55478, 55479, 55480, 55481 } },
    [41327] = { xp = 4300, reward = { 41385 } },
    [41328] = { reward = { 41385 } },
    [41333] = { xp = 3750, reward = { 70160 } },
    [41334] = { xp = 3750, reward = { 70166 } },
    [41335] = { xp = 3750 },
    [41336] = { xp = 6300, reward = { 70211 } },
    [41337] = { xp = 3750, reward = { 70177 } },
    [41338] = { xp = 1200 },
    [41339] = { xp = 3200 },
    [41340] = { xp = 6600 },
    [41341] = { xp = 9567 },
    [41342] = { xp = 7200, reward = { 51064 } },
    [41343] = { xp = 550 },
    [41344] = { xp = 4800, reward = { 92025 } },
    [41346] = { reward = { 56085 } },
    [41347] = { xp = 3200 },
    [41348] = { xp = 3200 },
    [41349] = { xp = 3200 },
    [41350] = { xp = 3200 },
    [41351] = { xp = 9567, reward = { 41396 } },
    [41352] = { xp = 3200, reward = { 41399 } },
    [41353] = { xp = 1200 },
    [41354] = { xp = 4400 },
    [41355] = { xp = 4100 },
    [41356] = { xp = 5800 },
    [41357] = { xp = 5600 },
    [41358] = { xp = 800 },
    [41359] = { xp = 600 },
    [41360] = { choice = { 55133, 55134, 55135 } },
    [41361] = { xp = 4375 },
    [41362] = { xp = 5542, reward = { 61818, 70209 } },
    [41363] = { xp = 2333, choice = { { 3827, 3 }, { 1710, 3 } } },
    [41364] = { xp = 200 },
    [41365] = { xp = 900 },
    [41366] = { xp = 2000, reward = { 70225 } },
    [41367] = { xp = 1800, reward = { 70224 } },
    [41368] = { xp = 1400, choice = { { 7964, 3 }, { 7965, 3 } } },
    [41369] = { xp = 7583, reward = { 41413 } },
    [41370] = { xp = 7583 },
    [41371] = { xp = 7583 },
    [41372] = { xp = 3500, reward = { 41415 } },
    [41374] = { reward = { 92045 } },
    [41376] = { reward = { 51070 } },
    [41377] = { xp = 3550 },
    [41378] = { xp = 9550 },
    [41379] = { xp = 3550 },
    [41380] = { xp = 3550 },
    [41381] = { xp = 9550 },
    [41382] = { xp = 3550 },
    [41383] = { xp = 9550 },
    [41384] = { xp = 9550 },
    [41386] = { xp = 9550 },
    [41387] = { xp = 3300 },
    [41388] = { xp = 2800 },
    [41389] = { xp = 900, reward = { 41427 } },
    [41390] = { xp = 200 },
    [41391] = { xp = 910 },
    [41392] = { xp = 1550, choice = { 70239, 70240 } },
    [41400] = { choice = { 47346, 47354 } },
    [41401] = { choice = { 47347, 47355 } },
    [41402] = { choice = { 47348, 47356 } },
    [41403] = { choice = { 47349, 47357 } },
    [41404] = { choice = { 47350, 47358 } },
    [41405] = { choice = { 47351, 47359 } },
    [41406] = { choice = { 47352, 47360 } },
    [41407] = { choice = { 47353, 47361 } },
    [41408] = { choice = { 47330, 47338 } },
    [41409] = { choice = { 47331, 47339 } },
    [41410] = { choice = { 47332, 47340 } },
    [41411] = { choice = { 47333, 47341 } },
    [41412] = { choice = { 47334, 47342 } },
    [41413] = { choice = { 47335, 47343 } },
    [41414] = { choice = { 47336, 47344 } },
    [41415] = { choice = { 47337, 47345 } },
    [41417] = { reward = { 47284 } },
    [41418] = { reward = { 47285 } },
    [41419] = { reward = { 47286 } },
    [41420] = { reward = { 47287 } },
    [41421] = { reward = { 47288 } },
    [41422] = { reward = { 47289 } },
    [41423] = { reward = { 47290 } },
    [41424] = { reward = { 47291 } },
    [41425] = { reward = { 47276 } },
    [41426] = { reward = { 47277 } },
    [41427] = { reward = { 47278 } },
    [41428] = { reward = { 47279 } },
    [41429] = { reward = { 47280 } },
    [41430] = { reward = { 47281 } },
    [41431] = { reward = { 47282 } },
    [41432] = { reward = { 47283 } },
    [41434] = { reward = { 47248 } },
    [41435] = { reward = { 47249 } },
    [41436] = { reward = { 47250 } },
    [41437] = { reward = { 47251 } },
    [41438] = { reward = { 47252 } },
    [41439] = { reward = { 47253 } },
    [41440] = { reward = { 47254 } },
    [41441] = { reward = { 47255 } },
    [41442] = { reward = { 47240 } },
    [41443] = { reward = { 47241 } },
    [41444] = { reward = { 47242 } },
    [41445] = { reward = { 47243 } },
    [41446] = { reward = { 47244 } },
    [41447] = { reward = { 47245 } },
    [41448] = { reward = { 47246 } },
    [41449] = { reward = { 47247 } },
    [41451] = { choice = { 47206, 33008 } },
    [41452] = { choice = { 47207, 33009 } },
    [41453] = { choice = { 47208, 33010 } },
    [41454] = { choice = { 47209, 33011 } },
    [41455] = { choice = { 47210, 33012 } },
    [41456] = { choice = { 47211, 33013 } },
    [41457] = { choice = { 47212, 33014 } },
    [41458] = { choice = { 47213, 33015 } },
    [41459] = { choice = { 47198, 33000 } },
    [41460] = { choice = { 47199, 33001 } },
    [41461] = { choice = { 47200, 33002 } },
    [41462] = { choice = { 47201, 33003 } },
    [41463] = { choice = { 47202, 33004 } },
    [41464] = { choice = { 47203, 33005 } },
    [41465] = { choice = { 47204, 33006 } },
    [41466] = { choice = { 47205, 33007 } },
    [41468] = { reward = { 47087 } },
    [41469] = { reward = { 47088 } },
    [41470] = { reward = { 47089 } },
    [41471] = { reward = { 47090 } },
    [41472] = { reward = { 47091 } },
    [41473] = { reward = { 47092 } },
    [41474] = { reward = { 47093 } },
    [41475] = { reward = { 47086 } },
    [41476] = { reward = { 47078 } },
    [41477] = { reward = { 47079 } },
    [41478] = { reward = { 47080 } },
    [41479] = { reward = { 47081 } },
    [41480] = { reward = { 47082 } },
    [41481] = { reward = { 47083 } },
    [41482] = { reward = { 47084 } },
    [41483] = { reward = { 47085 } },
    [41485] = { choice = { 47016, 47024 } },
    [41486] = { choice = { 47017, 47025 } },
    [41487] = { choice = { 47018, 47026 } },
    [41488] = { choice = { 47019, 47027 } },
    [41489] = { choice = { 47020, 47028 } },
    [41490] = { choice = { 47021, 47029 } },
    [41491] = { choice = { 47022, 47030 } },
    [41492] = { choice = { 47023, 47031 } },
    [41493] = { choice = { 47000, 47008 } },
    [41494] = { choice = { 47001, 47009 } },
    [41495] = { choice = { 47002, 47010 } },
    [41496] = { choice = { 47003, 47011 } },
    [41497] = { choice = { 47004, 47012 } },
    [41498] = { choice = { 47005, 47013 } },
    [41499] = { choice = { 47006, 47014 } },
    [41500] = { choice = { 47007, 47015 } },
    [41501] = { choice = { 47136, 47144 } },
    [41502] = { choice = { 47137, 47145 } },
    [41503] = { choice = { 47138, 47146 } },
    [41504] = { choice = { 47139, 47147 } },
    [41505] = { choice = { 47140, 47148 } },
    [41506] = { choice = { 47141, 47149 } },
    [41507] = { choice = { 47142, 47150 } },
    [41508] = { choice = { 47143, 47151 } },
    [41509] = { choice = { 47120, 47128 } },
    [41510] = { choice = { 47121, 47129 } },
    [41511] = { choice = { 47122, 47130 } },
    [41512] = { choice = { 47123, 47131 } },
    [41513] = { choice = { 47124, 47132 } },
    [41514] = { choice = { 47125, 47133 } },
    [41515] = { choice = { 47126, 47134 } },
    [41516] = { choice = { 47127, 47135 } },
    [41518] = { xp = 2200, reward = { 70232 } },
    [41519] = { xp = 1200 },
    [41520] = { xp = 4200 },
    [41521] = { xp = 2200, reward = { 70233 } },
    [41522] = { xp = 1200 },
    [41523] = { xp = 4200 },
    [41524] = { xp = 2200, reward = { 70238 } },
    [41525] = { xp = 1200 },
    [41526] = { xp = 4200 },
    [41527] = { xp = 2200, reward = { 70235 } },
    [41528] = { xp = 1200 },
    [41529] = { xp = 4200 },
    [41530] = { xp = 2200, reward = { 70234 } },
    [41531] = { xp = 1200 },
    [41532] = { xp = 4200 },
    [41533] = { xp = 2200, reward = { 70231 } },
    [41534] = { xp = 1200 },
    [41535] = { xp = 4200 },
    [41536] = { xp = 2200, reward = { 70228 } },
    [41537] = { xp = 1200 },
    [41538] = { xp = 4200 },
    [41539] = { xp = 2200, reward = { 70229 } },
    [41540] = { xp = 1200 },
    [41541] = { xp = 4200 },
    [41542] = { xp = 2200, reward = { 70227 } },
    [41543] = { xp = 1200 },
    [41544] = { xp = 4200 },
    [41545] = { xp = 2200, reward = { 70230 } },
    [41546] = { xp = 1200 },
    [41547] = { xp = 4200 },
    [41548] = { xp = 2200, reward = { 70236 } },
    [41549] = { xp = 1200 },
    [41550] = { xp = 4200 },
    [41634] = { xp = 2350, choice = { 58012, 58013 } },
    [41635] = { xp = 2350, reward = { 58020 } },
    [41636] = { xp = 2050 },
    [41637] = { xp = 1650, reward = { 58014 } },
    [41638] = { xp = 2900 },
    [41639] = { xp = 2750, choice = { { 3828, 2 }, { 3823, 2 }, { 9036, 2 } } },
    [41640] = { choice = { 58124, 58125, 58126 } },
    [41641] = { xp = 1050 },
    [41642] = { xp = 2150 },
    [41643] = { xp = 850 },
    [41644] = { xp = 2850 },
    [41645] = { xp = 2850 },
    [41646] = { xp = 2750, choice = { 58015, 58016 } },
    [41647] = { xp = 850 },
    [41648] = { xp = 3050 },
    [41656] = { xp = 2700, choice = { 41709, 41851 } },
    [41657] = { xp = 500 },
    [41658] = { xp = 3150, choice = { 41713, 41714, 41715 } },
    [41659] = { xp = 2650 },
    [41660] = { xp = 2300, choice = { 41717, 41718 } },
    [41661] = { xp = 2250, reward = { 58025 } },
    [41662] = { xp = 3250 },
    [41663] = { xp = 210 },
    [41664] = { xp = 1250 },
    [41665] = { xp = 440, choice = { 58034, 58035 } },
    [41666] = { xp = 1150, reward = { { 70241, 5 } } },
    [41667] = { xp = 1350, reward = { 58026 } },
    [41668] = { xp = 1950, reward = { 4536 } },
    [41669] = { xp = 440, reward = { 58027 } },
    [41670] = { xp = 2083 },
    [41671] = { reward = { 58028 } },
    [41672] = { xp = 2450 },
    [41673] = { xp = 2850 },
    [41674] = { xp = 2250, choice = { 58029, 58030 } },
    [41675] = { xp = 2150 },
    [41676] = { xp = 3350, choice = { 58037, 58036, 58038 } },
    [41677] = { xp = 2150, choice = { 58031, 58032 } },
    [41678] = { xp = 3333, reward = { 58033 } },
    [41679] = { xp = 2450 },
    [41680] = { xp = 700 },
    [41681] = { xp = 2850, reward = { 58029 } },
    [41682] = { xp = 2150, reward = { 58032, 10050 } },
    [41683] = { xp = 3350, choice = { 58036, 58037, 58038 } },
    [41684] = { xp = 2100 },
    [41685] = { xp = 300, choice = { 58022, 58023, 58024 } },
    [41686] = { xp = 300 },
    [41687] = { xp = 950, choice = { 58017, 58021 } },
    [41688] = { xp = 2650 },
    [41689] = { xp = 2650 },
    [41690] = { xp = 1250 },
    [41691] = { xp = 2850, reward = { 31829 } },
    [41692] = { xp = 1400 },
    [41693] = { xp = 1850 },
    [41694] = { xp = 3400, choice = { 58062, 58063 } },
    [41695] = { xp = 400 },
    [41696] = { xp = 2600 },
    [41697] = { xp = 2700, reward = { 58064 } },
    [41698] = { xp = 3000, reward = { { 6714, 10 } } },
    [41699] = { xp = 300 },
    [41700] = { xp = 2800, choice = { 58068, 58067 } },
    [41701] = { xp = 2600 },
    [41702] = { xp = 3200, choice = { 58069, 58070 } },
    [41703] = { xp = 3200, choice = { 58071, 58072 } },
    [41704] = { xp = 2600 },
    [41705] = { xp = 2400 },
    [41706] = { xp = 2600 },
    [41707] = { xp = 2800 },
    [41708] = { xp = 3017, choice = { 58074, 58075 } },
    [41709] = { xp = 2500 },
    [41710] = { xp = 3000 },
    [41711] = { xp = 3100, reward = { 58079 }, choice = { 58077, 58078 } },
    [41712] = { xp = 440, reward = { { 6533, 5 } } },
    [41716] = { xp = 40 },
    [41717] = { xp = 2550 },
    [41718] = { xp = 120 },
    [41719] = { xp = 3400 },
    [41720] = { xp = 2650 },
    [41721] = { xp = 3800, choice = { 41785, 41786, 41787 } },
    [41722] = { xp = 2450 },
    [41723] = { xp = 2250 },
    [41724] = { xp = 2850, choice = { 41789, 41790 } },
    [41725] = { xp = 2050 },
    [41726] = { xp = 2350, choice = { 41793, 41794 } },
    [41727] = { xp = 1850 },
    [41728] = { xp = 2250 },
    [41729] = { xp = 2400 },
    [41730] = { xp = 3450 },
    [41731] = { xp = 300, reward = { 41798 } },
    [41732] = { xp = 800 },
    [41733] = { xp = 3450, reward = { 41801 } },
    [41734] = { xp = 800 },
    [41735] = { xp = 40 },
    [41736] = { xp = 2150 },
    [41737] = { xp = 2150 },
    [41738] = { xp = 2600 },
    [41739] = { xp = 300 },
    [41740] = { xp = 2850 },
    [41741] = { xp = 200 },
    [41742] = { xp = 4150, choice = { 41815, 41816, 41817, 41818 } },
    [41746] = { xp = 7800, reward = { { 2455, 2 } } },
    [41747] = { xp = 400, choice = { 1180, 1181 } },
    [41748] = { xp = 1375, reward = { 41824 } },
    [41749] = { xp = 2400, choice = { 41826, 41827, 41828 } },
    [41750] = { xp = 2350, reward = { 41830 } },
    [41751] = { xp = 3100, choice = { 41831, 41832, 41833 } },
    [41752] = { xp = 2100 },
    [41753] = { xp = 2100, reward = { 41836 } },
    [41754] = { xp = 2100 },
    [41755] = { xp = 480, choice = { 41838, 41839, 41840 } },
    [41756] = { xp = 2217 },
    [41757] = { xp = 2917, choice = { 41842, 41843, 41844 } },
    [41758] = { xp = 3300, choice = { 41854, 41855 } },
    [41759] = { xp = 3300, choice = { 41854, 41855 } },
    [41760] = { xp = 4200, reward = { 58073 } },
    [41761] = { xp = 2900, choice = { 58065, 58066 } },
    [41762] = { xp = 3517 },
    [41763] = { xp = 3300 },
    [41764] = { xp = 3400, reward = { 58167 } },
    [41765] = { xp = 3400 },
    [41766] = { xp = 4200 },
    [41767] = { xp = 1200, choice = { 58168, 58169, 58170, 58171 } },
    [41768] = { xp = 2550, choice = { 58018, 58019 } },
    [41774] = { reward = { 41876 } },
    [41783] = { xp = 2400, reward = { 58076 } },
    [41785] = { xp = 2400, choice = { 58234, 58235, 58236 } },
    [41786] = { xp = 240 },
    [41787] = { xp = 4200, choice = { 58080, 58081, 58082, 58083 } },
    [41788] = { xp = 1900 },
    [41789] = { xp = 5750 },
    [41790] = { xp = 5250, choice = { 41898, 41899 } },
    [41791] = { xp = 420 },
    [41792] = { xp = 420 },
    [41793] = { xp = 420 },
    [41794] = { xp = 420 },
    [41795] = { xp = 420 },
    [41796] = { xp = 420 },
    [41797] = { xp = 420 },
    [41798] = { xp = 420 },
    [41799] = { xp = 420 },
    [41800] = { xp = 2950 },
    [41801] = { xp = 750 },
    [41802] = { xp = 3150 },
    [41803] = { xp = 750 },
    [41804] = { xp = 3350 },
    [41805] = { xp = 4520, reward = { { 3928, 3 } } },
    [41806] = { xp = 1250 },
    [41807] = { xp = 3550 },
    [41808] = { xp = 800 },
    [41809] = { xp = 4800, choice = { 41912, 41911, 41910 } },
    [41810] = { reward = { 41915 } },
    [41811] = { xp = 4150, choice = { 41916, 41917 } },
    [41812] = { xp = 2450, reward = { 41919 } },
    [41813] = { xp = 2583, reward = { { 41944, 5 } } },
    [41814] = { xp = 4083, choice = { 58261, 58262 } },
    [41815] = { xp = 2800 },
    [41816] = { xp = 2800 },
    [41817] = { xp = 3000 },
    [41818] = { xp = 3000, choice = { 58263, 58264, 58265 } },
    [41819] = { xp = 2800 },
    [41820] = { xp = 2500, reward = { 58266 } },
    [41821] = { xp = 4200 },
    [41822] = { xp = 2800, reward = { 58267 } },
    [41823] = { xp = 3200 },
    [41824] = { xp = 4200 },
    [41825] = { xp = 2000, choice = { 58268, 58269, 58270 } },
    [41826] = { xp = 2800 },
    [41827] = { xp = 1500 },
    [41828] = { xp = 2400, reward = { 58271 } },
    [41829] = { xp = 2800 },
    [41830] = { xp = 2400 },
    [41831] = { xp = 2800 },
    [41832] = { xp = 3400 },
    [41833] = { xp = 4900 },
    [41834] = { xp = 2500, choice = { 58272, 58273, 58274 } },
    [41835] = { xp = 2600 },
    [41836] = { xp = 2800 },
    [41837] = { xp = 2000, reward = { 41913 } },
    [41838] = { xp = 2800 },
    [41840] = { xp = 1400 },
    [41841] = { xp = 1400, choice = { 58277, 58278 } },
    [41842] = { xp = 3733, choice = { 58279, 58280 } },
    [41843] = { xp = 3617 },
    [41844] = { xp = 3267, reward = { 58281 } },
    [41845] = { xp = 3617 },
    [41846] = { xp = 450 },
    [41847] = { xp = 450 },
    [41848] = { xp = 2250 },
    [41849] = { xp = 3350, choice = { 41946, 41947 } },
    [41850] = { xp = 3200 },
    [41851] = { xp = 3200 },
    [41852] = { xp = 3200 },
    [41853] = { xp = 3250, choice = { 41952, 41953 } },
    [41854] = { xp = 1500, reward = { { 4623, 3 } } },
    [41855] = { xp = 3000 },
    [41856] = { xp = 3100, choice = { 41955, 41956 } },
    [41857] = { xp = 2560 },
    [41858] = { xp = 2730, choice = { 41958, 41959 } },
    [41859] = { xp = 1550 },
    [41862] = { xp = 450 },
    [41863] = { xp = 2660 },
    [41864] = { xp = 2600, reward = { 41964 } },
    [41865] = { xp = 2720 },
    [41866] = { xp = 2450 },
    [41867] = { xp = 2350 },
    [41868] = { xp = 2550, reward = { { 1710, 5 } } },
    [41869] = { xp = 2460 },
    [41870] = { xp = 2660, reward = { 41971 } },
    [41871] = { xp = 450 },
    [41872] = { xp = 2400 },
    [41873] = { xp = 900, reward = { 41975 } },
    [41874] = { xp = 2580 },
    [41875] = { xp = 2400 },
    [41876] = { xp = 450 },
    [41877] = { xp = 650 },
    [41878] = { xp = 650 },
    [41879] = { xp = 3500, reward = { 41980 } },
    [41880] = { xp = 3450 },
    [41881] = { xp = 2600 },
    [41882] = { xp = 850, choice = { 41966, 41967, 41968 } },
    [41883] = { xp = 500 },
    [41884] = { xp = 3150, choice = { 41713, 41714, 41715 } },
    [41885] = { xp = 3150 },
    [41886] = { xp = 3150 },
    [41888] = { reward = { 41986 } },
    [41889] = { reward = { 41990 } },
    [41890] = { reward = { 41986 } },
    [41891] = { reward = { 41986 } },
    [41892] = { reward = { 41990 } },
    [41893] = { xp = 500 },
    [41894] = { xp = 1850 },
    [41895] = { xp = 650 },
    [41897] = { reward = { 41986 } },
    [41898] = { xp = 4250, choice = { 41997, 41998, 41999 } },
    [41905] = { xp = 1320 },
    [41906] = { xp = 1320, choice = { { 929, 3 }, { 3385, 3 } } },
    [41907] = { choice = { 42074, 42075 } },
    [41910] = { xp = 250 },
    [41911] = { xp = 4250 },
    [41912] = { xp = 1850 },
    [41913] = { xp = 5950 },
    [41914] = { xp = 6650 },
    [41915] = { xp = 850 },
    [41916] = { xp = 7500, choice = { 33347, 33348, 33349, 33350 } },
    [41917] = { xp = 950, reward = { 33351 } },
    [41918] = { xp = 4800 },
    [41920] = { xp = 4900 },
    [41921] = { xp = 1200 },
    [41922] = { xp = 1200 },
    [41935] = { xp = 2300 },
    [41936] = { xp = 2300 },
    [41938] = { xp = 250 },
    [41939] = { xp = 2508, choice = { 58127, 58128, 58129 } },
    [41940] = { xp = 2833, choice = { { 3928, 3 }, { 6149, 3 } } },
    [41941] = { xp = 6300 },
    [41942] = { xp = 6500, choice = { 33860, 33861, 33862 } },
    [41943] = { xp = 6183, choice = { 33863, 33864, 33865 } },
    [41944] = { xp = 6300, reward = { 53038 } },
    [41945] = { xp = 6300, choice = { 33352, 33353, 33354 } },
    [41946] = { xp = 5800, reward = { { 42000, 10 }, 33355 } },
    [41947] = { xp = 7500, choice = { 33356, 33357, 33358 } },
    [41948] = { xp = 6300 },
    [41950] = { xp = 1200 },
    [41951] = { xp = 800 },
    [41952] = { xp = 6800 },
    [41953] = { xp = 8867, choice = { 33361, 33362, 33363, 33364 } },
    [41954] = { xp = 5800 },
    [41955] = { xp = 5800 },
    [41956] = { reward = { 58312 } },
    [41957] = { reward = { 58312 } },
    [41958] = { reward = { 58312 } },
    [41959] = { reward = { 58312 } },
    [41960] = { reward = { 58312 } },
    [41961] = { reward = { 58312 } },
    [41967] = { xp = 2000 },
    [41968] = { xp = 4850, choice = { 42247, 42248, 42249 } },
    [41969] = { xp = 3467, choice = { 42251, 42252 } },
    [41972] = { xp = 450 },
    [41973] = { xp = 400 },
    [41974] = { xp = 5000, choice = { 42259, 42260 } },
    [41975] = { xp = 1800 },
    [41976] = { xp = 2350 },
    [41977] = { xp = 2350, reward = { 42263 } },
    [41978] = { xp = 2200, choice = { 42264, 42265 } },
    [41979] = { xp = 410 },
    [41980] = { xp = 80 },
    [41981] = { xp = 80 },
    [41982] = { xp = 3400, choice = { 42268, 42269, 42270 } },
    [41983] = { xp = 4300, reward = { 42333 } },
    [41984] = { xp = 4300, reward = { 42332 } },
    [41985] = { xp = 4300, reward = { 42335 } },
    [41986] = { reward = { 42272 } },
    [41988] = { xp = 1200 },
    [41989] = { xp = 3900, choice = { 33866, 35999 } },
    [41990] = { xp = 6100, choice = { 33359, 33360 } },
    [41991] = { xp = 4100, choice = { 42254, 42255 } },
    [41992] = { xp = 6300 },
    [41993] = { xp = 6300, choice = { 42359, 42360, 42361 } },
    [41994] = { xp = 6500, reward = { 42362 } },
    [41995] = { xp = 6300 },
    [41996] = { xp = 6300, reward = { { 6533, 3 } } },
    [41997] = { xp = 7000 },
    [41998] = { xp = 6300 },
    [41999] = { xp = 6300, choice = { 42363, 42364 } },
    [42000] = { xp = 6300, reward = { 42365 } },
    [42001] = { xp = 6300 },
    [42006] = { xp = 1677 },
    [42007] = { xp = 1240, reward = { 136 } },
    [42008] = { xp = 1458, reward = { 158 } },
    [42010] = { xp = 6700 },
    [42011] = { xp = 6300 },
    [42012] = { xp = 3600, reward = { 42366 } },
    [42013] = { xp = 6300 },
    [42014] = { xp = 6500, choice = { 42367, 42368 } },
    [42015] = { xp = 6300, choice = { 42369, 42370 } },
    [42016] = { xp = 6300 },
    [42017] = { xp = 6500 },
    [42018] = { xp = 6300, reward = { 42371 } },
    [42019] = { xp = 6500, choice = { 42377, 42378 } },
    [42020] = { xp = 6300 },
    [42037] = { xp = 1113, choice = { 42321, 42322 } },
    [42038] = { xp = 1375 },
    [42039] = { xp = 1200, choice = { 42323, 42324, 42325 } },
    [42040] = { xp = 1489 },
    [42041] = { xp = 4800 },
    [42042] = { xp = 8100, choice = { 42338, 42339, 42340, 42341 } },
    [42043] = { xp = 7600 },
    [42044] = { xp = 1200 },
    [42046] = { xp = 6800 },
    [42047] = { xp = 6300 },
    [42048] = { xp = 6300 },
    [42049] = { xp = 3150 },
    [42050] = { xp = 3150 },
    [42051] = { choice = { 42372, 42373, 42374 } },
    [42052] = { xp = 9300 },
    [42053] = { xp = 9300, choice = { 42375, 42376 } },
    [42055] = { xp = 100 },
    [42056] = { xp = 250, reward = { 42358 } },
    [42061] = { xp = 760 },
    [42062] = { xp = 760 },
    [42063] = { xp = 760 },
    [42064] = { xp = 4900, choice = { 33870, 33871 } },
    [42065] = { xp = 4900 },
    [42066] = { xp = 4500 },
    [42067] = { xp = 4500 },
    [42068] = { xp = 450 },
    [42069] = { xp = 5100, choice = { 33867, 33868 } },
    [42070] = { xp = 500 },
    [42071] = { xp = 500 },
    [42072] = { xp = 500 },
    [42073] = { xp = 500 },
    [42074] = { xp = 4200 },
    [42075] = { xp = 8100 },
    [42076] = { xp = 8100 },
    [42077] = { xp = 9200, choice = { 42382, 42383, 42384 } },
    [42078] = { xp = 4200 },
    [42079] = { xp = 1800, reward = { 42386 } },
    [42080] = { xp = 4200 },
    [42081] = { xp = 300 },
    [42082] = { xp = 4500 },
    [42083] = { xp = 4800 },
    [42084] = { xp = 7250 },
    [42085] = { xp = 650, choice = { 42391, 42392, 42393 } },
    [42086] = { xp = 4500 },
    [42087] = { xp = 4900, reward = { 33878 } },
    [42088] = { xp = 4900, reward = { 33877 } },
    [42089] = { xp = 4900 },
    [42090] = { xp = 5100, choice = { 33872, 33874 } },
    [42091] = { xp = 5100, reward = { 33875 } },
    [42092] = { xp = 5100, reward = { 33876 } },
    [42093] = { xp = 4400 },
    [42094] = { xp = 4900, reward = { 33873 } },
    [42095] = { xp = 3200 },
    [42096] = { xp = 4900 },
    [42097] = { xp = 5100 },
    [42098] = { xp = 5900 },
    [42099] = { xp = 5900 },
    [42201] = { reward = { 98801 } },
    [42202] = { reward = { 98800 } },
    [42203] = { reward = { 98923 } },
    [50002] = { reward = { 50065 } },
    [50004] = { reward = { 50065 } },
    [50227] = { reward = { 50071 } },
    [50230] = { reward = { 6183 } },
    [50305] = { xp = 6830, reward = { 3678 } },
    [50310] = { xp = 833, reward = { 50522, 51002 } },
    [50311] = { xp = 833, reward = { 51004 } },
    [50312] = { xp = 833, reward = { 50523, 51003 } },
    [50313] = { xp = 833, reward = { 51005 } },
    [50315] = { xp = 833, reward = { 51006 } },
    [50316] = { reward = { 51009 } },
    [50318] = { reward = { 51060 } },
    [50319] = { xp = 2000, reward = { 51060 } },
    [50320] = { xp = 2000, reward = { 17712 } },
    [50321] = { xp = 2000, reward = { 51250, 51251 } },
    [50322] = { xp = 6667 },
    [50323] = { xp = 6667 },
    [50326] = { xp = 5833, reward = { 51253 } },
    [50328] = { xp = 1650, reward = { { 21519, 10 }, { 21721, 10 } } },
    [50330] = { xp = 6667 },
    [50331] = { xp = 6667 },
    [50332] = { xp = 6667 },
    [55000] = { xp = 4000 },
    [55001] = { xp = 4000 },
    [55002] = { xp = 1500 },
    [55003] = { xp = 3750, reward = { 81294 } },
    [55004] = { xp = 3750 },
    [55005] = { xp = 1350, choice = { 81316, 81317 } },
    [55006] = { xp = 2700, choice = { 81319, 81320 } },
    [55007] = { xp = 750 },
    [55008] = { xp = 750 },
    [55009] = { xp = 750 },
    [55010] = { xp = 4250, reward = { 81321 } },
    [55011] = { xp = 1227 },
    [55012] = { xp = 1391 },
    [55013] = { xp = 900 },
    [55014] = { xp = 3850 },
    [55015] = { xp = 3850 },
    [55016] = { xp = 5150, reward = { 81325 } },
    [55017] = { xp = 1250 },
    [55018] = { xp = 7250, choice = { 81328, 81329, 81330 } },
    [55019] = { xp = 720 },
    [55020] = { xp = 275 },
    [55021] = { xp = 2850 },
    [55022] = { xp = 250 },
    [55023] = { xp = 1150 },
    [55025] = { xp = 1250 },
    [55026] = { xp = 375 },
    [55027] = { xp = 2075 },
    [55028] = { xp = 150 },
    [55029] = { xp = 150 },
    [55030] = { xp = 850 },
    [55031] = { xp = 3250 },
    [55032] = { xp = 2175, reward = { 81340 } },
    [55035] = { xp = 1750, reward = { 81341 } },
    [55036] = { xp = 400 },
    [55037] = { xp = 2700 },
    [55038] = { xp = 650 },
    [55039] = { xp = 2675 },
    [55040] = { xp = 3150, reward = { 81342 } },
    [55041] = { xp = 2050 },
    [55042] = { xp = 1550 },
    [55043] = { xp = 1750, reward = { { 9260, 5 } } },
    [55044] = { xp = 950 },
    [55045] = { xp = 7950 },
    [55046] = { xp = 3795 },
    [55047] = { xp = 4495 },
    [55048] = { xp = 1119 },
    [55049] = { xp = 1695 },
    [55050] = { xp = 1750, reward = { 81349 } },
    [55051] = { xp = 3250, reward = { 81339 } },
    [55200] = { xp = 1750 },
    [55201] = { xp = 2175, reward = { 81402 } },
    [55202] = { xp = 500 },
    [55203] = { xp = 900 },
    [55204] = { xp = 475 },
    [55205] = { xp = 474 },
    [55206] = { xp = 2175 },
    [55207] = { xp = 575 },
    [55208] = { xp = 1025 },
    [55209] = { xp = 1375 },
    [55210] = { xp = 2575 },
    [55211] = { xp = 345, reward = { 81411 } },
    [55212] = { xp = 300 },
    [55213] = { xp = 900 },
    [55215] = { xp = 175 },
    [55216] = { xp = 275 },
    [55217] = { xp = 175 },
    [55218] = { xp = 272 },
    [55219] = { xp = 500 },
    [55220] = { xp = 1075 },
    [55221] = { xp = 2075 },
    [55222] = { xp = 475 },
    [55223] = { xp = 1000 },
    [55224] = { xp = 500 },
    [55225] = { xp = 3500, choice = { 81416, 81417, 81418 } },
    [55300] = { reward = { 83518 } },
    [60005] = { xp = 7750, reward = { 4241 } },
    [60007] = { xp = 14420, reward = { 51221 } },
    [60008] = { xp = 14420, reward = { 51224, 51219 } },
    [60010] = { xp = 3667, reward = { { 51267, 5 } } },
    [60011] = { xp = 1000 },
    [60012] = { xp = 1000 },
    [60013] = { reward = { 21044 } },
    [60020] = { xp = 2500, reward = { 51300, 51301 } },
    [60030] = { reward = { 51217 } },
    [60031] = { reward = { 51217 } },
    [60032] = { reward = { 51217 } },
    [60033] = { reward = { 51217 } },
    [60034] = { reward = { 51217 } },
    [60035] = { reward = { 51217 } },
    [60036] = { reward = { { 51217, 3 } } },
    [60040] = { xp = 8330, choice = { 51400, 51401 } },
    [60041] = { xp = 8330, reward = { 51330, 51332 } },
    [60042] = { xp = 9170, reward = { { 858, 3 } }, choice = { 51403, 51810 } },
    [60050] = { xp = 4670 },
    [60060] = { xp = 2750, reward = { 51705, 51719, { 11018, 20 } } },
    [60061] = { xp = 2750, reward = { 51705, 51719, { 11018, 20 } } },
    [60065] = { xp = 3667 },
    [60070] = { xp = 7500 },
    [60071] = { xp = 4200 },
    [60072] = { xp = 4400 },
    [60073] = { xp = 6100, reward = { 51755 } },
    [60074] = { xp = 6100, choice = { 51756, 51757 } },
    [60104] = { xp = 5830, reward = { 51310 } },
    [60107] = { xp = 7500 },
    [60108] = { xp = 3300, reward = { 51805 } },
    [60109] = { xp = 2000 },
    [60110] = { xp = 5000, reward = { 51816, 51817 } },
    [60111] = { xp = 9750, reward = { 51818, 51819 } },
    [60112] = { xp = 3920, reward = { 51820, 51821 } },
    [60113] = { xp = 5070 },
    [60114] = { xp = 5210, choice = { 51825, 51824 } },
    [60115] = { xp = 6700, reward = { 51829 }, choice = { 51827, 51828 } },
    [60116] = { xp = 2950, choice = { 51832, 51833, 51834 } },
    [60117] = { xp = 1200 },
    [60119] = { xp = 3500, choice = { 51842, 51843, 51844 } },
    [60120] = { xp = 7800 },
    [60121] = { xp = 2000 },
    [60122] = { xp = 4220 },
    [60124] = { xp = 2200, choice = { 51848, 51849 } },
    [60125] = { xp = 1700, choice = { 51850, 51851 } },
    [60130] = { xp = 6000, reward = { 51856 } },
    [60131] = { xp = 2373, reward = { 4950 } },
    [60132] = { xp = 2550 },
    [60133] = { xp = 925 },
    [60134] = { xp = 740, choice = { 51861, 51862 } },
    [60135] = { xp = 3333, choice = { 51864, 51865 } },
    [60137] = { xp = 3333, choice = { 51864, 51865 } },
    [60138] = { xp = 3960, reward = { 5081 } },
    [60139] = { xp = 4580, reward = { { 118, 5 } } },
    [60140] = { xp = 4580 },
    [60141] = { xp = 3670, reward = { 4238 } },
    [60142] = { xp = 2920, choice = { { 3239, 2 }, { 2862, 2 } } },
    [60143] = { xp = 7500, choice = { 2576, 2575, 2577, { 2589, 10 } } },
    [60145] = { xp = 3500, choice = { 51875, 51876, 51877 } },
    [60147] = { xp = 2500, choice = { 51880, 51881, 51882 } },
    [60148] = { xp = 3330, choice = { 51885, 51886 } },
    [60150] = { xp = 3330, choice = { 51887, 51888 } },
    [60152] = { xp = 3600 },
    [60153] = { xp = 6100, choice = { 51896, 51897 } },
    [60154] = { xp = 6300 },
    [60155] = { xp = 3000, choice = { 81014, 81015 } },
    [60160] = { xp = 8400 },
    [60161] = { xp = 8400 },
    [60162] = { xp = 8400 },
    [60163] = { xp = 4200 },
    [70000] = { xp = 1067 },
    [70001] = { xp = 1067, reward = { 83002 } },
    [70002] = { xp = 640 },
    [70003] = { xp = 640, reward = { 83003 } },
    [70020] = { xp = 360 },
    [70021] = { xp = 1750, reward = { 1970 } },
    [70022] = { xp = 1750, reward = { 70003 } },
    [70023] = { xp = 867 },
    [70024] = { xp = 2533, reward = { 933 } },
    [70025] = { xp = 3033, choice = { 70004, 70005, 70006 } },
    [70026] = { xp = 3267, reward = { 70008 } },
    [70027] = { xp = 600 },
    [70028] = { xp = 3267, choice = { 70010, 70011 } },
    [70029] = { xp = 2300 },
    [70030] = { xp = 750 },
    [70031] = { xp = 3250, reward = { 70009 } },
    [70032] = { xp = 600 },
    [70033] = { xp = 4400, choice = { 70012, 81290 } },
    [70034] = { xp = 2750, reward = { 70014 } },
    [70040] = { xp = 900, reward = { 83519 } },
    [70049] = { xp = 3450 },
    [70050] = { xp = 3450 },
    [70051] = { xp = 6300, reward = { 70032 } },
    [70052] = { xp = 419, reward = { 70033 } },
    [70053] = { xp = 1050, reward = { 70034 } },
    [70054] = { xp = 1000 },
    [70055] = { xp = 2000, choice = { 70036, 70037 } },
    [70056] = { xp = 2000 },
    [70057] = { xp = 2000, reward = { 70045 } },
    [70058] = { xp = 2500, choice = { 70046, 70047, 70048 } },
    [80100] = { xp = 1750, choice = { 80101, 80102 } },
    [80101] = { xp = 2500, reward = { { 80104, 5 } } },
    [80102] = { xp = 2000, choice = { 80105, 80106, 80107, 80113 } },
    [80103] = { xp = 2500, choice = { 80108, 80109, 80110, 80111 } },
    [80104] = { xp = 2000, choice = { 80115, 80116, 80117, 80118 } },
    [80105] = { xp = 3000, choice = { 80120, 80121 } },
    [80106] = { xp = 3000, choice = { 80122, 80123 } },
    [80107] = { xp = 4000, choice = { 80124, 80125 } },
    [80108] = { xp = 3000, choice = { 80126, 80127, 80128, 80129 } },
    [80109] = { xp = 3000, choice = { { 159, 5 }, { 7097, 5 } } },
    [80110] = { xp = 3000, choice = { 80131, 80132, 80133 } },
    [80115] = { xp = 400 },
    [80116] = { xp = 400 },
    [80117] = { xp = 400 },
    [80118] = { xp = 400 },
    [80119] = { xp = 400 },
    [80120] = { xp = 2000 },
    [80121] = { xp = 3550 },
    [80200] = { xp = 400 },
    [80201] = { xp = 900, choice = { 80202, 80203 } },
    [80203] = { xp = 3100, choice = { 80204, 80205 } },
    [80204] = { xp = 3430, choice = { 80206, 80207, 80208, 80211 } },
    [80205] = { xp = 3430, choice = { 80212, 80213, 80214, 80215 } },
    [80206] = { xp = 3430 },
    [80207] = { xp = 3730, choice = { 80217, 80218, 80219, 80220 } },
    [80208] = { xp = 3730, reward = { 80221 } },
    [80209] = { xp = 4230 },
    [80210] = { xp = 4400, choice = { { 118, 5 }, { 2455, 5 } } },
    [80211] = { xp = 400 },
    [80212] = { xp = 400 },
    [80213] = { xp = 400 },
    [80214] = { xp = 400 },
    [80215] = { xp = 400 },
    [80216] = { xp = 400 },
    [80217] = { xp = 3080, reward = { 80234 } },
    [80219] = { xp = 645 },
    [80220] = { xp = 1670 },
    [80250] = { xp = 10830 },
    [80251] = { xp = 10830 },
    [80256] = { xp = 10000 },
    [80260] = { xp = 650, reward = { 80410 } },
    [80261] = { xp = 650 },
    [80262] = { xp = 650 },
    [80263] = { xp = 650 },
    [80264] = { xp = 650 },
    [80265] = { xp = 650 },
    [80289] = { xp = 475 },
    [80290] = { xp = 2475 },
    [80291] = { xp = 3575 },
    [80292] = { xp = 575 },
    [80300] = { xp = 10830 },
    [80302] = { xp = 10830 },
    [80305] = { xp = 25500, reward = { 19222 } },
    [80306] = { xp = 10830 },
    [80307] = { xp = 1773 },
    [80308] = { xp = 2319, reward = { 80400 } },
    [80309] = { xp = 1354 },
    [80310] = { xp = 1354, reward = { { 21114, 10 } } },
    [80311] = { xp = 1607 },
    [80312] = { xp = 3367, choice = { 80860, 80861 } },
    [80313] = { xp = 10830 },
    [80314] = { xp = 10830 },
    [80315] = { xp = 10830, reward = { { 80866, 5 } } },
    [80320] = { xp = 2418 },
    [80321] = { xp = 1269 },
    [80322] = { xp = 1483 },
    [80323] = { xp = 2183 },
    [80330] = { xp = 850 },
    [80331] = { xp = 8400 },
    [80332] = { xp = 8400 },
    [80333] = { xp = 8400 },
    [80334] = { xp = 4200 },
    [80339] = { xp = 850 },
    [80340] = { xp = 8400 },
    [80341] = { xp = 8400 },
    [80342] = { xp = 8400 },
    [80343] = { xp = 4200 },
    [80350] = { xp = 400 },
    [80352] = { xp = 1517 },
    [80353] = { xp = 1517 },
    [80366] = { xp = 850 },
    [80369] = { xp = 1067, reward = { { 15723, 10 } } },
    [80370] = { xp = 650 },
    [80371] = { xp = 1650 },
    [80372] = { xp = 3300 },
    [80373] = { xp = 6600 },
    [80375] = { xp = 650 },
    [80376] = { xp = 1650 },
    [80377] = { xp = 3300 },
    [80378] = { xp = 6600 },
    [80380] = { xp = 1417, reward = { 81116 } },
    [80381] = { xp = 1417, reward = { 81118 }, choice = { 81111, 81112 } },
    [80382] = { xp = 1417, reward = { 81110 } },
    [80383] = { xp = 1417, reward = { 21168 }, choice = { 81113, 81114 } },
    [80384] = { xp = 7750, reward = { 81159 } },
    [80386] = { xp = 775 },
    [80390] = { xp = 3108 },
    [80391] = { xp = 1450, reward = { { 2683, 5 } } },
    [80392] = { xp = 3500 },
    [80393] = { xp = 4833, choice = { 51766, 51767, 51768 } },
    [80395] = { xp = 1910 },
    [80396] = { xp = 2673, reward = { 51792 } },
    [80397] = { xp = 1200, reward = { { 2459, 5 } } },
    [80398] = { xp = 1633 },
    [80399] = { xp = 8500, choice = { 59993, 59994 } },
    [80400] = { xp = 4967 },
    [80401] = { choice = { 81253, 81252, 81251, 81250 } },
    [80403] = { xp = 1350 },
    [80404] = { xp = 1633 },
    [80405] = { xp = 3300 },
    [80407] = { xp = 1517 },
    [80408] = { xp = 4850 },
    [80409] = { xp = 1517, choice = { 51793, 51794 } },
    [80410] = { xp = 1067 },
    [80411] = { xp = 1067, reward = { 81288 } },
    [80604] = { xp = 1067 },
    [80605] = { xp = 1067, choice = { 82950, 82951, 82952, 82953 } },
    [80606] = { xp = 2000, reward = { 84039 } },
    [80700] = { reward = { 53000 } },
    [80702] = { xp = 1067 },
    [80703] = { xp = 1067 },
    [80704] = { xp = 1067 },
    [80705] = { xp = 1067 },
    [80706] = { xp = 1067 },
    [80707] = { xp = 1067 },
    [80708] = { xp = 1067 },
    [80709] = { xp = 1067 },
    [80710] = { xp = 1067 },
    [80711] = { xp = 1067, reward = { 53005 } },
    [80721] = { xp = 1067 },
    [80722] = { xp = 1067 },
    [80723] = { xp = 1067 },
    [80724] = { xp = 1067 },
    [80725] = { xp = 1067 },
    [80726] = { xp = 1067 },
    [80727] = { xp = 1067 },
    [80728] = { xp = 1067 },
    [80729] = { xp = 1067 },
    [80730] = { xp = 1067 },
    [80738] = { reward = { 53016 } },
    [80739] = { reward = { 53017 } },
    [80740] = { xp = 245, reward = { 91792 } },
    [80755] = { xp = 4200 },
    [140821] = { xp = 440, reward = { 50246 } },
    [1140820] = { xp = 440, reward = { 50245 } },
}
```

## modules/ShowLoots/browser.lua
```lua
local compat = pfExtendCompat;
local tooltip_limit = 5;
local currentSortBy = "chance"; -- 当前排序方式: chance, id, quality
local currentSortOrder = "desc"; -- 当前排序顺序: asc(升序), desc(降序)

-- The rows the window is currently showing. Captured when the window opens so
-- the display survives the cursor leaving the mob: PFEXShowLoots.LootListShown
-- is rebuilt from the live mouseover and is emptied the moment you look away.
-- Assignment there replaces the table rather than clearing it, so holding this
-- reference is enough to keep the snapshot intact.
local shownLootList = {}

-- Forward declaration: the sort buttons are created before this is defined.
local PopulateLootList


-- add database shortcuts
local items = pfDB["items"]["data"]
local units = pfDB["units"]["data"]
local objects = pfDB["objects"]["data"]
local refloot = pfDB["refloot"]["data"]
local quests = pfDB["quests"]["data"]
local zones = pfDB["zones"]["loc"]
local openTime = nil;
local windowWidthWithoutID = 400;
local windowWidth = 0;
if PfExtend_Global.ReadSetting("ShowLoots","showIds") then windowWidth = windowWidthWithoutID+60 else windowWidth = windowWidthWithoutID end
    


local function ResultButtonEnter()
    this.tex:SetTexture(1, 1, 1, .1)

    GameTooltip:SetOwner(this, "ANCHOR_LEFT", -10, -5)
    GameTooltip:SetHyperlink("item:" .. this.id .. compat.itemsuffix)
    GameTooltip:Show()
end

local function ResultButtonUpdate()
    this.refreshCount = this.refreshCount + 1

    if not this.itemColor then
        GameTooltip:SetHyperlink("item:" .. this.id .. compat.itemsuffix)
        GameTooltip:Hide()

        local _, _, itemQuality = GetItemInfo(this.id)
        if itemQuality then
            PfExtend_Database["ShowLoots"]["itemQualityData"][this.id] = itemQuality
            local r = ceil(ITEM_QUALITY_COLORS[itemQuality].r * 255)
            local g = ceil(ITEM_QUALITY_COLORS[itemQuality].g * 255)
            local b = ceil(ITEM_QUALITY_COLORS[itemQuality].b * 255)
            this.itemColor = "|c" .. string.format("ff%02x%02x%02x", r, g, b)
        end
    end

    if this.itemColor then
        local custom = pfQuest_server["items"][this.id] and " [|cff33ffcc!|r]" or ""
        this.text:SetText(this.itemColor ..
            "|Hitem:" .. this.id .. compat.itemsuffix .. "|h[" .. this.name .. "]|h|r" .. custom)
        this.text:SetWidth(this.text:GetStringWidth())
    end

    if this.refreshCount > 10 or this.itemColor then
        this:SetScript("OnUpdate", nil)
    end
end

local function ResultButtonClick()
    local link = "item:" .. this.id .. compat.itemsuffix
    local text = (this.itemColor or "|cffffffff") .. "|H" .. link .. "|h[" .. this.name .. "]|h|r"
    SetItemRef(link, text, arg1)
end

local function ResultButtonClickFav()
    local parent = this:GetParent()
    if pfBrowser_fav["items"][parent.id] then
        pfBrowser_fav["items"][parent.id] = nil
        this.icon:SetVertexColor(1, 1, 1, .1)
    else
        pfBrowser_fav["items"][parent.id] = parent.name
        this.icon:SetVertexColor(1, 1, 1, 1)
    end
end

local function ResultButtonLeave()
    if PFEXShowLoots.Browser.selectState then
        PFEXShowLoots.Browser.selectState = "clean"
    end

    if compat.mod(this:GetID(), 2) == 1 then
        this.tex:SetTexture(1, 1, 1, .02)
    else
        this.tex:SetTexture(1, 1, 1, .04)
    end
    GameTooltip:Hide()
end

local function ResultButtonClickSpecial()
    local param = this:GetParent()[this.parameter]
    local meta = { ["addon"] = "PFDB" }
    local maps = {}
    if this.buttonType == "O" or this.buttonType == "U" then
        if this.selectState then
            maps = pfDatabase:SearchItem(this:GetParent().name, meta)
        else
            maps = pfDatabase:SearchItemID(param, meta, nil, { [this.buttonType] = true })
        end
    elseif this.buttonType == "V" then
        maps = pfDatabase:SearchVendor(param, meta)
    end
    pfMap:UpdateNodes()
    pfMap:ShowMapID(pfDatabase:GetBestMap(maps))
end

local function ResultButtonEnterSpecial()
    local id = this:GetParent().id
    local count = 0
    local skip = false

    GameTooltip:SetOwner(PFEXShowLoots.Browser, "ANCHOR_CURSOR")

    -- unit
    if this.buttonType == "U" then
        if items[id]["U"] then
            GameTooltip:SetText(pfExtend_Loc["Looted from"], .3, 1, .8)
            for unitID, chance in pairs(items[id]["U"]) do
                count = count + 1
                if count > tooltip_limit then
                    skip = true
                end
                if units[unitID] and not skip then
                    local name = pfDB.units.loc[unitID]
                    local zone = nil
                    if units[unitID].coords and units[unitID].coords[1] then
                        zone = units[unitID].coords[1][3]
                    end
                    GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                end
            end

            -- reference tables
            if items[id]["R"] then
                for ref, chance in pairs(items[id]["R"]) do
                    if refloot[ref] and refloot[ref]["U"] then
                        for unit in pairs(refloot[ref]["U"]) do
                            count = count + 1
                            if count > tooltip_limit then
                                skip = true
                            end
                            if units[unit] and not skip then
                                local name = pfDB.units.loc[unit]
                                local zone = nil
                                if units[unit].coords and units[unit].coords[1] then
                                    zone = units[unit].coords[1][3]
                                end
                                GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1,
                                    .5, .5, .5)
                            end
                        end
                    end
                end
            end
        end

        -- object
    elseif this.buttonType == "O" then
        if items[id]["O"] then
            GameTooltip:SetText(pfExtend_Loc["Looted from"], .3, 1, .8)
            for objectID, chance in pairs(items[id]["O"]) do
                count = count + 1
                if count > tooltip_limit then
                    skip = true
                end
                if objects[objectID] and not skip then
                    local name = pfDB.objects.loc[objectID] or objectID
                    local zone = nil
                    if objects[objectID].coords and objects[objectID].coords[1] then
                        zone = objects[objectID].coords[1][3]
                    end
                    GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                end
            end

            -- reference tables
            if items[id]["R"] then
                for ref, chance in pairs(items[id]["R"]) do
                    if refloot[ref] and refloot[ref]["O"] then
                        for unit in pairs(refloot[ref]["O"]) do
                            count = count + 1
                            if count > tooltip_limit then
                                skip = true
                            end
                            if objects[unit] and not skip then
                                local name = pfDB.objects.loc[unit]
                                local zone = nil
                                if objects[unit].coords and objects[unit].coords[1] then
                                    zone = objects[unit].coords[1][3]
                                end
                                GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1,
                                    .5, .5, .5)
                            end
                        end
                    end
                end
            end
        end

        -- vendor
    elseif this.buttonType == "V" then
        if items[id]["V"] then
            GameTooltip:SetText(pfExtend_Loc["Sold by"], .3, 1, .8)
            for unitID, sellcount in pairs(items[id]["V"]) do
                count = count + 1
                if count > tooltip_limit then
                    skip = true
                end
                if units[unitID] and not skip then
                    local name = pfDB.units.loc[unitID]
                    if sellcount ~= 0 then name = name .. " (" .. sellcount .. ")" end
                    local zone = units[unitID].coords and units[unitID].coords[1] and units[unitID].coords[1][3]
                    GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                end
            end
        end
    end

    if count > tooltip_limit then
        GameTooltip:AddLine("\n" .. pfExtend_Loc["ToolTips_and"] .. " " .. (count - tooltip_limit) .. " " .. pfExtend_Loc["ToolTips_others"],
            .8, .8, .8)
    end
    GameTooltip:Show()
end

local function ResultButtonLeaveSpecial()
    GameTooltip:Hide()
end


local function ResultButtonReload(self)
    self.btype = "items";
    self.idText:SetText("ID: " .. self.id)
    local chanceColor = "|c" .. string.format("%02x%02x%02x%02x", 255,
        self.chanceR * 255,
        self.chanceG * 255,
        self.chanceB * 255)
    self.chanceText:SetText(" |cff555555[" .. chanceColor .. string.format("%.2f", self.chance) .. "%|cff555555]")
    if PfExtend_Global.ReadSetting("ShowLoots","showIds")then
        self.idText:Show()
    else
        self.idText:Hide()
    end

    self.itemColor = nil


    -- activate fav buttons if needed
    if pfBrowser_fav and pfBrowser_fav[self.btype] and pfBrowser_fav[self.btype][self.id] then
        self.fav.icon:SetVertexColor(1, 1, 1, 1)
    else
        self.fav.icon:SetVertexColor(1, 1, 1, .1)
    end


    for _, key in ipairs({ "U", "O", "V" }) do
        if items[self.id] and items[self.id][key] then
            self[key]:Show()
        else
            self[key]:Hide()
        end
    end

    self.text:SetText("|cffff5555[?] |cffffffff" .. self.name)

    self.refreshCount = 0
    self:SetScript("OnUpdate", ResultButtonUpdate)


    self.text:SetWidth(self.text:GetStringWidth())
    self:Show()
end



local function RefreshView(i)
    PFEXShowLoots.Browser.scroll.list:Hide()
    PFEXShowLoots.Browser.scroll.list:SetHeight(i * 30)
    PFEXShowLoots.Browser.scroll.list:Show()
    PFEXShowLoots.Browser.scroll.list:GetParent():SetScrollChild(PFEXShowLoots.Browser.scroll.list)
    PFEXShowLoots.Browser.scroll.list:GetParent():SetVerticalScroll(0)

    for j = i + 1, table.getn(PFEXShowLoots.Browser.scroll.buttons) do
        if PFEXShowLoots.Browser.scroll.buttons[j] then
            PFEXShowLoots.Browser.scroll.buttons[j]:Hide()
            PFEXShowLoots.Browser.scroll.buttons[j].id = nil
            PFEXShowLoots.Browser.scroll.buttons[j].name = nil
        end
    end
end

local function ResultButtonCreate(i)
    local f = CreateFrame("Button", nil, PFEXShowLoots.Browser.scroll.list)
    f:SetPoint("TOPLEFT", PFEXShowLoots.Browser.scroll.list, "TOPLEFT", 10, -i * 30 + 5)
    f:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.scroll.list, "TOPRIGHT", 10, -i * 30 - 15)
    f:Hide()
    f:SetID(i)

    f.btype = "items"
    f.pfResultButton = true

    f.tex = f:CreateTexture("BACKGROUND")
    f.tex:SetAllPoints(f)
    f.tex:SetTexture(1, 1, 1, (compat.mod(i, 2) == 1 and .02 or .04))

    -- text properties
    

    

    -- favourite button
    f.fav = CreateFrame("Button", nil, f)
    f.fav:SetHitRectInsets(-3, -3, -3, -3)
    f.fav:SetPoint("LEFT", 0, 0)
    f.fav:SetWidth(16)
    f.fav:SetHeight(16)
    f.fav.icon = f.fav:CreateTexture("OVERLAY")
    f.fav.icon:SetTexture(pfExtend_Path .. "\\compat\\fav")
    f.fav.icon:SetAllPoints(f.fav)

    f.idText = f:CreateFontString("ID", "LOW", "GameFontDisable")
    f.idText:SetPoint("LEFT", f.fav, "RIGHT", 14, 0)

    f.text = f:CreateFontString("Caption", "LOW", "GameFontWhite")
    f.text:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
    --f.text:SetAllPoints(f)
    if PfExtend_Global.ReadSetting("ShowLoots","showIds") then
        f.text:SetPoint("LEFT", f.fav, "RIGHT", 74, 0)
    else
        f.text:SetPoint("LEFT", f.fav, "RIGHT", 14, 0)
    end
    
    f.chanceText = f:CreateFontString("Chance", "LOW", "GameFontWhite")
    f.chanceText:SetPoint("RIGHT", f, "RIGHT", -62, 0)
    local buttons = {
        ["U"] = { ["offset"] = -5, ["icon"] = "icon_npc", ["parameter"] = "id", },
        ["O"] = { ["offset"] = -24, ["icon"] = "icon_object", ["parameter"] = "id", },
        ["V"] = { ["offset"] = -43, ["icon"] = "icon_vendor", ["parameter"] = "name", },
    }

    for button, settings in pairs(buttons) do
        f[button] = CreateFrame("Button", nil, f)
        f[button]:SetHitRectInsets(-3, -3, -3, -3)
        f[button]:SetPoint("RIGHT", settings.offset, 0)
        f[button]:SetWidth(16)
        f[button]:SetHeight(16)

        f[button].buttonType = button
        f[button].parameter = settings.parameter

        f[button].icon = f[button]:CreateTexture("OVERLAY")
        f[button].icon:SetAllPoints(f[button])
        f[button].icon:SetTexture(pfExtend_Path .. "\\compat\\" .. settings.icon)

        f[button]:SetScript("OnEnter", ResultButtonEnterSpecial)
        f[button]:SetScript("OnLeave", ResultButtonLeaveSpecial)
        f[button]:SetScript("OnClick", ResultButtonClickSpecial)
    end
    

    -- bind functions
    f.Reload = ResultButtonReload
    f:SetScript("OnLeave", ResultButtonLeave)
    f:SetScript("OnEnter", ResultButtonEnter)
    f:SetScript("OnClick", ResultButtonClick)
    f.fav:SetScript("OnClick", ResultButtonClickFav)

    return f
end




PFEXShowLoots.Browser = CreateFrame("Frame", "showLootsBrowser", UIParent)
PFEXShowLoots.Browser:Hide()
PFEXShowLoots.Browser:SetWidth(windowWidth)
PFEXShowLoots.Browser:SetHeight(480)
PFEXShowLoots.Browser:SetPoint("CENTER", 0, 0)
PFEXShowLoots.Browser:SetFrameStrata("FULLSCREEN_DIALOG")
PFEXShowLoots.Browser:SetMovable(true)
PFEXShowLoots.Browser:EnableMouse(true)
PFEXShowLoots.Browser:RegisterEvent("PLAYER_ENTERING_WORLD")


PFEXShowLoots.Browser:SetScript("OnHide", function()
    PFEXShowLoots.isBrowse = false;
    PFEXShowLoots.closeTime = GetTime();
end)
PFEXShowLoots.Browser:SetScript("OnMouseDown", function()
    this:StartMoving()

end)

PFEXShowLoots.Browser:SetScript("OnMouseUp", function()
    this:StopMovingOrSizing()
end)

PFEXShowLoots.Browser:SetScript("OnUpdate", function()
    PFEXShowLoots.Browser.altPressed = false;
    if not PFEXShowLoots.isBrowse then return end
    if (this.throttle or .05) > GetTime() then return else this.throttle = GetTime() + .05 end
    if GetTime() - openTime > .2 then
        PFEXShowLoots.Browser.altPressed = IsAltKeyDown() and IsControlKeyDown()
    end
    if PFEXShowLoots.Browser.altPressed then this:Hide() end
end)

pfUI.api.CreateBackdrop(PFEXShowLoots.Browser, nil, true, 0.75)

PFEXShowLoots.Browser.title = PFEXShowLoots.Browser:CreateFontString("Status", "LOW", "GameFontNormal")
PFEXShowLoots.Browser.title:SetFontObject(GameFontWhite)
PFEXShowLoots.Browser.title:SetPoint("TOP", PFEXShowLoots.Browser, "TOP", 0, -8)
PFEXShowLoots.Browser.title:SetJustifyH("LEFT")
PFEXShowLoots.Browser.title:SetFont(pfUI.font_default, 14)
PFEXShowLoots.Browser.title:SetText("|cff33ffccpf|rExtend-"..pfExtend_Loc["windowTitle_ShowLoots"])

PFEXShowLoots.Browser.MobName = PFEXShowLoots.Browser:CreateFontString("Status", "LOW", "GameFontNormal")
PFEXShowLoots.Browser.MobName:SetFontObject(GameFontWhite)
PFEXShowLoots.Browser.MobName:SetPoint("TOP", PFEXShowLoots.Browser, "TOP", 0, -32)
PFEXShowLoots.Browser.MobName:SetJustifyH("CENTER")
PFEXShowLoots.Browser.MobName:SetFont(pfUI.font_default, 18)

PFEXShowLoots.Browser.close = CreateFrame("Button", "showLootsBrowserClose", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.close:SetPoint("TOPRIGHT", -5, -5)
PFEXShowLoots.Browser.close:SetHeight(20)
PFEXShowLoots.Browser.close:SetWidth(20)
PFEXShowLoots.Browser.close.texture = PFEXShowLoots.Browser.close:CreateTexture("pfQuestionDialogCloseTex")
PFEXShowLoots.Browser.close.texture:SetTexture(pfExtend_Path .. "\\compat\\close")
PFEXShowLoots.Browser.close.texture:ClearAllPoints()
PFEXShowLoots.Browser.close.texture:SetVertexColor(1, .25, .25, 1)
PFEXShowLoots.Browser.close.texture:SetPoint("TOPLEFT", PFEXShowLoots.Browser.close, "TOPLEFT", 4, -4)
PFEXShowLoots.Browser.close.texture:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.close, "BOTTOMRIGHT", -4, 4)
PFEXShowLoots.Browser.close:SetScript("OnClick", function()
    this:GetParent():Hide()
end)
EnableTooltips(PFEXShowLoots.Browser.close, {
    pfExtend_Loc["Close"],
    pfExtend_Loc["Hide browser window"],
})
pfUI.api.SkinButton(PFEXShowLoots.Browser.close, 1, .5, .5)

PFEXShowLoots.Browser.search = CreateFrame("Button", "showLootsSearchOpen", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.search:SetPoint("TOPRIGHT", -30, -5)
PFEXShowLoots.Browser.search:SetHeight(20)
PFEXShowLoots.Browser.search:SetWidth(20)
PFEXShowLoots.Browser.search.texture = PFEXShowLoots.Browser.search:CreateTexture("showLootsSearchOpenTex")
PFEXShowLoots.Browser.search.texture:SetTexture(pfExtend_Path .. "\\compat\\tracker_search")
PFEXShowLoots.Browser.search.texture:ClearAllPoints()
PFEXShowLoots.Browser.search.texture:SetPoint("TOPLEFT", PFEXShowLoots.Browser.search, "TOPLEFT", 2, -2)
PFEXShowLoots.Browser.search.texture:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.search, "BOTTOMRIGHT", -2, 2)
PFEXShowLoots.Browser.search:SetScript("OnClick", function()
    PFEXShowLoots.Browser:Hide()
    pfBrowser:Show()
end)
EnableTooltips(PFEXShowLoots.Browser.search, {
    pfExtend_Loc["Search"],
    pfExtend_Loc["Show pfQuest Browser"],
})
pfUI.api.SkinButton(PFEXShowLoots.Browser.search)

PFEXShowLoots.Browser.setting = CreateFrame("Button", "showLootsSettingOpen", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.setting:SetPoint("TOPRIGHT", -55, -5)
PFEXShowLoots.Browser.setting:SetHeight(20)
PFEXShowLoots.Browser.setting:SetWidth(20)
PFEXShowLoots.Browser.setting.texture = PFEXShowLoots.Browser.setting:CreateTexture("showLootsSettingOpenTex")
PFEXShowLoots.Browser.setting.texture:SetTexture(pfExtend_Path .. "\\compat\\tracker_settings")
PFEXShowLoots.Browser.setting.texture:ClearAllPoints()
PFEXShowLoots.Browser.setting.texture:SetPoint("TOPLEFT", PFEXShowLoots.Browser.setting, "TOPLEFT", 2, -2)
PFEXShowLoots.Browser.setting.texture:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.setting, "BOTTOMRIGHT", -2, 2)
PFEXShowLoots.Browser.setting:SetScript("OnClick", function()
    PFEXShowLoots.Browser:Hide()
    pfExtendConfig:Show()
    CaptionClick("ShowLoots")
end)
EnableTooltips(PFEXShowLoots.Browser.setting, {
    pfExtend_Loc["Setting"],
    pfExtend_Loc["Open Config Window"],
})
pfUI.api.SkinButton(PFEXShowLoots.Browser.setting)

PFEXShowLoots.Browser.scroll = pfUI.api.CreateScrollFrame("showLootsBrowserScroll", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.scroll:SetPoint("TOPLEFT", PFEXShowLoots.Browser, "TOPLEFT", 10, -65)
PFEXShowLoots.Browser.scroll:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser, "BOTTOMRIGHT", -10, 10)
PFEXShowLoots.Browser.scroll:Show()
PFEXShowLoots.Browser.scroll.buttons = {}
PFEXShowLoots.Browser.scroll.backdrop = CreateFrame("Frame", "showLootsBrowserScrollBackdrop", PFEXShowLoots.Browser.scroll)
PFEXShowLoots.Browser.scroll.backdrop:SetFrameLevel(1)
PFEXShowLoots.Browser.scroll.backdrop:SetPoint("TOPLEFT", PFEXShowLoots.Browser.scroll, "TOPLEFT", -5, 5)
PFEXShowLoots.Browser.scroll.backdrop:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.scroll, "BOTTOMRIGHT", 5, -5)
pfUI.api.CreateBackdrop(PFEXShowLoots.Browser.scroll.backdrop, nil, true)
PFEXShowLoots.Browser.scroll.list = pfUI.api.CreateScrollChild("showLootsBrowserScrollScroll", PFEXShowLoots.Browser.scroll)
PFEXShowLoots.Browser.scroll.list:SetWidth(PFEXShowLoots.Browser:GetWidth()-40)

-- 更新排序按钮的文本和状态
local function UpdateSortButtonText(btn)
    local baseText = pfExtend_Loc["Sort_" .. btn.sortByKey]
    if btn.sortBy == currentSortBy then
        -- 当前选中的按钮显示排序方向箭头
        local arrow = currentSortOrder == "asc" and "↑" or "↓"
        btn.text:SetText(baseText .. " " .. arrow)
    else
        btn.text:SetText(baseText)
    end
end

-- 创建排序按钮
local function CreateSortButton(name, textKey, sortBy, xOffset)
    local btn = CreateFrame("Button", nil, PFEXShowLoots.Browser)
    btn:SetPoint("TOPLEFT", PFEXShowLoots.Browser, "TOPLEFT", 15 + xOffset, -55)
    btn:SetHeight(20)
    btn:SetWidth(65)
    
    btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    btn.text:SetFont(pfUI.font_default, 12, "OUTLINE")
    btn.text:SetPoint("CENTER", btn, "CENTER", 0, 0)
    
    btn.sortBy = sortBy
    btn.sortByKey = textKey
    
    -- 高亮背景
    btn.tex = btn:CreateTexture("BACKGROUND")
    btn.tex:SetAllPoints(btn)
    btn.tex:SetTexture(1, 1, 1, 0.1)
    
    pfUI.api.SkinButton(btn)
    
    btn:SetScript("OnClick", function()
        if currentSortBy == sortBy then
            -- 如果点击的是当前排序方式，则切换排序顺序
            currentSortOrder = (currentSortOrder == "desc") and "asc" or "desc"
        else
            -- 切换到新的排序方式，默认掉率降序，ID升序，品质降序
            currentSortBy = sortBy
            if sortBy == "chance" or sortBy == "quality" then
                currentSortOrder = "desc"
            else
                currentSortOrder = "asc"
            end
        end
        
        -- 刷新所有按钮的显示状态和文本
        for _, button in ipairs({"sortByChance", "sortById", "sortByQuality"}) do
            local b = PFEXShowLoots.Browser[button]
            if b then
                b.tex:SetTexture(1, 1, 1, b.sortBy == currentSortBy and 0.3 or 0.1)
                UpdateSortButtonText(b)
            end
        end
        
        -- 重新显示当前掉落列表
        -- Repopulate in place. This used to Hide() then Show() to re-trigger
        -- OnShow, which also re-read the live mouseover list -- by then empty.
        PopulateLootList()
    end)
    
    return btn
end

-- 创建三个排序按钮
PFEXShowLoots.Browser.sortByChance = CreateSortButton("sortByChance", "Chance", "chance", 0)
PFEXShowLoots.Browser.sortById = CreateSortButton("sortById", "ID", "id", 70)
PFEXShowLoots.Browser.sortByQuality = CreateSortButton("sortByQuality", "Quality", "quality", 140)

-- 排序函数
local function SortLootList(lootList)
    -- 首先分离star物品和非star物品
    local starred = {}
    local normal = {}

    if not lootList then return {} end

    for _, l in ipairs(lootList) do
        local id = l[1]
        if pfBrowser_fav and pfBrowser_fav["items"] and pfBrowser_fav["items"][id] then
            table.insert(starred, l)
        else
            table.insert(normal, l)
        end
    end
    
    -- 根据当前排序方式排序普通物品
    local sortFunc
    if currentSortBy == "chance" then
        if currentSortOrder == "desc" then
            -- 按掉率降序
            sortFunc = function(a, b)
                return a[2] > b[2]
            end
        else
            -- 按掉率升序
            sortFunc = function(a, b)
                return a[2] < b[2]
            end
        end
    elseif currentSortBy == "id" then
        if currentSortOrder == "asc" then
            -- 按ID升序
            sortFunc = function(a, b)
                return a[1] < b[1]
            end
        else
            -- 按ID降序
            sortFunc = function(a, b)
                return a[1] > b[1]
            end
        end
    elseif currentSortBy == "quality" then
        -- 按品质排序
        sortFunc = function(a, b)
            local _, _, qualityA = GetItemInfo(a[1])
            local _, _, qualityB = GetItemInfo(b[1])
            -- 如果缓存中没有，尝试从数据库获取
            if qualityA == nil then
                qualityA = PfExtend_Database["ShowLoots"]["itemQualityData"][a[1]]
            end
            if qualityB == nil then
                qualityB = PfExtend_Database["ShowLoots"]["itemQualityData"][b[1]]
            end
            -- 如果都没有，默认为0（灰色）
            qualityA = qualityA or 0
            qualityB = qualityB or 0
            
            if currentSortOrder == "desc" then
                return qualityA > qualityB
            else
                return qualityA < qualityB
            end
        end
    end
    
    -- 排序star物品（使用相同的排序方式）
    table.sort(starred, sortFunc)
    table.sort(normal, sortFunc)
    
    -- 合并结果：star物品在前，普通物品在后
    local result = {}
    for _, l in ipairs(starred) do
        table.insert(result, l)
    end
    for _, l in ipairs(normal) do
        table.insert(result, l)
    end
    
    return result
end

-- Sort and draw the snapshot. Called on open and again after every sort click;
-- deliberately does not touch PFEXShowLoots.LootListShown, which by then
-- reflects wherever the cursor happens to be rather than the mob on display.
PopulateLootList = function()
    -- 更新排序按钮高亮状态和文本
    for _, button in ipairs({"sortByChance", "sortById", "sortByQuality"}) do
        local b = PFEXShowLoots.Browser[button]
        if b then
            b.tex:SetTexture(1, 1, 1, b.sortBy == currentSortBy and 0.3 or 0.1)
            UpdateSortButtonText(b)
        end
    end

    -- 排序掉落列表
    local sortedLootList = SortLootList(shownLootList)

    local i = 0
    for _, l in ipairs(sortedLootList) do
        local id, chance, r, g, b = unpack(l)
        i = i + 1
        PFEXShowLoots.Browser.scroll.buttons[i] = PFEXShowLoots.Browser.scroll.buttons[i] or ResultButtonCreate(i)
        PFEXShowLoots.Browser.scroll.buttons[i].id = id
        PFEXShowLoots.Browser.scroll.buttons[i].name = pfDB.items.loc[id]
        PFEXShowLoots.Browser.scroll.buttons[i].chance = chance
        PFEXShowLoots.Browser.scroll.buttons[i].chanceR = r
        PFEXShowLoots.Browser.scroll.buttons[i].chanceG = g
        PFEXShowLoots.Browser.scroll.buttons[i].chanceB = b
        PFEXShowLoots.Browser.scroll.buttons[i]:Reload()
    end
    RefreshView(i)
end

PFEXShowLoots.Browser:SetScript("OnShow", function()
    PFEXShowLoots.isBrowse = true;
    openTime = GetTime();
    PFEXShowLoots.Browser.MobName:SetText(PFEXShowLoots.focus_name)

    -- Take the snapshot here, while the mouseover that produced the list is
    -- still the one under the cursor.
    shownLootList = PFEXShowLoots.LootListShown or {}

    PopulateLootList()
end)
```

## modules/ShowLoots/config.lua
```lua
ItemQuality={
    ["Poor"]=0,
    ["Common"]=1,
    ["Uncommon"]=2,
    ["Rare"]=3,
    ["Epic"]=4,
    ["Legendary"]=5,
    ["Artifact"]=6,
    ["Heirloom"]=7,
    ["WowToken"]=8
}
PfExtend_Config["ShowLoots"]={}
PfExtend_Config_Index["ShowLoots"]={"enable","showNum","itemQualityFilter","showIds","updateData"}
PfExtend_Config_Template["ShowLoots"] = {
    ["enable"] = true,
    ["showNum"] = 5,
    ["showIds"] = true,
    ["itemQualityFilter"] = {
        ["selectTable"] = {
            ItemQuality.Poor,
            ItemQuality.Common,
            ItemQuality.Uncommon,
            ItemQuality.Rare,
            ItemQuality.Epic,
            ItemQuality.Legendary },
        ["select"] = ItemQuality.Poor
    },
    ["updateData"] = function()
        return {
            text = pfExtend_Loc["Btn_updateData"],
            func = function()
                if PFEXShowLoots.UpdateDatabase() then
                    return pfExtend_Loc["Btn_updateSuccess"]
                else
                    return pfExtend_Loc["Btn_updateFailed"]
                end
            end
        }
    end
}
```

## modules/ShowLoots/main.lua
```lua
PfExtend_Database["ShowLoots"] = {
    ["LootData"] = {},
    ["itemQualityData"] = {},
    ["updated"] = false,
    ["version"] = nil
};

PFEXShowLoots = {
    LootListShown = {},
    focus_name = nil,
    isBrowse = false,
    closeTime = 0
}


local isShown = false;
local compat = pfExtendCompat;




PFEXShowLoots.UpdateDatabase = function()
    if pfDB == nil or pfDB["items"]["data"] == nil then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080"..pfExtend_Loc["Update_Error_Hint"]);
        return false;
    end
    local db = { U = {}, O = {} }
    for itemId, itemData in pairs(pfDB["items"]["data"]) do
        for lootType, LootData in pairs(itemData) do
            for from, probability in pairs(LootData) do
                if probability > 0 then
                    if lootType == "U" or lootType == "O" then
                        if db[lootType] == nil then
                            db[lootType] = {};
                        end
                        if db[lootType][from] == nil then
                            db[lootType][from] = {};
                        end

                        db[lootType][from][itemId] = probability;
                    elseif lootType == "R" then
                        if pfDB["refloot"]["data"][from] then
                            for refLootType, refLootData in pairs(pfDB["refloot"]["data"][from]) do
                                for refFrom, refProbability in pairs(refLootData) do
                                    if db[refLootType] == nil then
                                        db[refLootType] = {};
                                    end
                                    if db[refLootType][refFrom] == nil then
                                        db[refLootType][refFrom] = {};
                                    end
                                    db[refLootType][refFrom][itemId] = probability;
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    PfExtend_Database["ShowLoots"]["LootData"] = db;
    PfExtend_Database["ShowLoots"]["updated"] = true;
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080"..pfExtend_Loc["Update_Success_Hint"])
    return true;
end




PFEXShowLoots.ModifyTooltip = function()
    local focus = GetMouseFocus();
    local ret = {};
    local db = PfExtend_Database["ShowLoots"]["LootData"]
    if focus and focus.title then return end
    if focus and focus.GetName and strsub((focus:GetName() or ""), 0, 10) == "QuestTimer" then return end
    PFEXShowLoots.focus_name = getglobal("GameTooltipTextLeft1") and getglobal("GameTooltipTextLeft1"):GetText() or
        "__NONE__"
    local focus_zone = pfMap:GetMapID(GetCurrentMapContinent(), GetCurrentMapZone())
    PFEXShowLoots.focus_name = string.gsub(PFEXShowLoots.focus_name, "|c%x%x%x%x%x%x%x%x", "");
    PFEXShowLoots.focus_name = string.gsub(PFEXShowLoots.focus_name, "|r", "");
    for id in pairs(pfDatabase:GetIDByName(PFEXShowLoots.focus_name, "units")) do
        for _, data in pairs(pfDB["units"]["data"][id]["coords"]) do
            local x, y, zone, respawn = unpack(data)
            if zone == focus_zone and db["U"] and type(db["U"][id]) == "table" then
                local lootList = db["U"][id]
                local sortLootList = table.shallowCopy(lootList)
                for itemid, chance in pairs(sortLootList) do
                    if pfBrowser_fav and pfBrowser_fav["items"] and pfBrowser_fav["items"][itemid] then
                        sortLootList[itemid] = chance + 100;
                    end
                end

                for _, v in ipairs(PfExtend_Global.sortKeyValueTable(sortLootList, "value", true)) do
                    if v.value > 100 then
                        v.value = v.value - 100;
                    end
                    local r, g, b = pfMap.tooltip:GetColor(tonumber(v.value), 100)
                    table.insert(ret, { v.key, v.value, r, g, b })
                    --GameTooltip:AddLine(itemLink ..  " |cff555555[|r" .. v.value .. "%|cff555555]", r,g,b)
                end
                break
            end
        end
    end
    return ret;
end





local altKey = CreateFrame("Frame", "pfQuestShowLootsAltKey", UIParent)
altKey:SetScript("OnUpdate", function()
    altKey.pressed = false;
    if not isShown then return end
    if PFEXShowLoots.isBrowse then return end
    if (this.throttle or .05) > GetTime() then return else this.throttle = GetTime() + .05 end
    if GameTooltip:IsShown() and GetTime() - PFEXShowLoots.closeTime > .2 then
        altKey.pressed = IsAltKeyDown() and IsControlKeyDown()
    end
end)

pfMap.tooltip:SetScript("OnUpdate", function()
    if not PfExtend_Global.ReadSetting("ShowLoots", "enable") then return end
    local num = table.getn(PFEXShowLoots.LootListShown);
    if not isShown then
        local i = 0;
        local j = 0;
        local miniq = PfExtend_Global.ReadSetting("ShowLoots", "itemQualityFilter")
        local showlines = {}
        for _, l in ipairs(PFEXShowLoots.LootListShown) do
            local id, chance, r, g, b = unpack(l)


            local itemQuality = PfExtend_Database["ShowLoots"]["itemQualityData"][id];
            if itemQuality == nil then
                local _, _, iq = GetItemInfo(id);
                itemQuality = iq;
            end
            local itemLink;
            if type(itemQuality) == "number" then
                PfExtend_Database["ShowLoots"]["itemQualityData"][id] = itemQuality;
                local itemColor                                       = "|c" .. string.format("%02x%02x%02x%02x", 255,
                    ITEM_QUALITY_COLORS[itemQuality].r * 255,
                    ITEM_QUALITY_COLORS[itemQuality].g * 255,
                    ITEM_QUALITY_COLORS[itemQuality].b * 255)
                itemLink                                              = itemColor ..
                    "|Hitem:" .. id .. compat.itemsuffix .. "|h[" .. pfDB.items.loc[id] .. "]|h|r"
            end
            if type(itemQuality) ~= "number" or itemQuality >= miniq then
                if i < tonumber(PfExtend_Global.ReadSetting("ShowLoots", "showNum")) then
                    itemLink = itemLink or "[" .. pfDB.items.loc[id] .. "]"
                    table.insert(showlines,
                        { ["itemLink"] = itemLink, ["chance"] = chance, ["r"] = r, ["g"] = g, ["b"] = b })
                    i = i + 1;
                end
                j = j + 1;
            end
        end
        if num == 0 then
            GameTooltip:AddLine(pfExtend_Loc["No loots"], 0.55, 0.55, 0.55);
        elseif miniq > 0 and i == 0 then
            GameTooltip:AddLine(
                string.format(pfExtend_Loc["No %s or better loots"],
                    pfExtend_Loc["Config_ShowLoots_itemQualityFilter_" .. miniq] .. "|r"), 0.55, 0.55, 0.55);
        elseif miniq > 0 and i > 0 then
            GameTooltip:AddLine(
                string.format(pfExtend_Loc["%d %s or better loots(of %d)"], j,
                    pfExtend_Loc["Config_ShowLoots_itemQualityFilter_" .. miniq] .. "|r", num), 0.55, 0.55, 0.55);
        elseif miniq == 0 then
            GameTooltip:AddLine(string.format(pfExtend_Loc["All %d loots"], num), 0.55, 0.55, 0.55);
        end
        GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        for _, line in pairs(showlines) do
            GameTooltip:AddLine(
                line.itemLink .. " |cff555555[|r" .. string.format("%.2f", line.chance) .. "%|cff555555]", line.r, line
                .g,
                line.b)
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        end
        if num - i > 0 then
            GameTooltip:AddLine(string.format(pfExtend_Loc["... %d loots hidden ..."], num - i), 0.55, 0.55, 0.55)
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        end
        if num > 0 then
            GameTooltip:AddLine(pfExtend_Loc["Press <Alt> for details"], 0.55, 0.55, 0.55);
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        end
        local width = 0
        for line = 1, GameTooltip:NumLines() do
            width = math.max(width, getglobal(GameTooltip:GetName() .. "TextLeft" .. line):GetWidth())
        end
        GameTooltip:SetWidth(20 + width);

        isShown = true;
    end
    if altKey.pressed and isShown and not PFEXShowLoots.isBrowse and num > 0 then
        if PFEXShowLoots.Browser then PFEXShowLoots.Browser:Show() end
    end
end)

function PFEXShowLoots.OnLoad()

end

function PFEXShowLoots.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    if not PfExtend_Global.ReadSetting("ShowLoots", "enable") then return end
    if (event == "PLAYER_ENTERING_WORLD") then
        -- .text, not the table. Version() builds a fresh {text=...} every call,
        -- so comparing the table itself was never equal to the stored one and
        -- UpdateDatabase() -- a walk over every item in the pfQuest database
        -- with refloot expansion, written straight into SavedVariables -- ran on
        -- every single login instead of only when the version changed.
        local version = PfExtend_Config_Template["About"].Version().text
        -- Key the cache to the database pack too: the loot DB is BUILT from
        -- pack data, so a pack update must invalidate it. Before this, a data
        -- correction in pfQuest-octo left every existing install showing the
        -- old loot until pfExtend itself changed version.
        version = version .. "|" .. tostring(GetAddOnMetadata("pfQuest-octo", "Version") or "nopack")
        if not PfExtend_Database["ShowLoots"]["updated"] or PfExtend_Database["ShowLoots"]["version"] ~= version then
            PFEXShowLoots.UpdateDatabase();
            PfExtend_Database["ShowLoots"]["version"] = version
        end
    elseif (event == "UPDATE_MOUSEOVER_UNIT") then
        -- Leaving a unit fires this too, with no mouseover unit. Rebuilding on
        -- that emptied LootListShown -- and moving the cursor off the mob is
        -- exactly what you do to reach the browser window, so by the time you
        -- clicked a sort button the list it re-reads was already gone and every
        -- row vanished. Leave the list alone while the window is open.
        if PFEXShowLoots.isBrowse then return end

        -- The loss-fire used to fall through to the rebuild below: it flagged
        -- isShown false with an empty list while the old unit's tooltip was
        -- still on screen fading out, so the ticker stamped "No loots" right
        -- under the loot lines it had just written. Both stacks now fire this
        -- event on losing the unit as well (ClassicAPI always did; SuperAPI
        -- gained it recently). Nothing under the cursor, nothing to describe --
        -- and keeping the last list is what the browser flow above wants.
        if not UnitExists("mouseover") then return end

        PFEXShowLoots.LootListShown = {}
        isShown = false;
        if (not UnitPlayerControlled("mouseover")) then
            -- ModifyTooltip returns nil for a focus it refuses to describe, and
            -- nil here makes the next ipairs() over the list an error.
            PFEXShowLoots.LootListShown = PFEXShowLoots.ModifyTooltip() or {};
        end
    end
end
```

## pfExtend.lua
```lua
local function pfExtend_ChatCommandHandler(msg)
    pfExtendConfig:Show()
end


function pfExtend_OnLoad()
    this:RegisterEvent("PLAYER_ENTERING_WORLD");
    this:RegisterEvent("UPDATE_MOUSEOVER_UNIT");
    this:RegisterEvent("WORLD_MAP_UPDATE");
    this:RegisterEvent("SKILL_LINES_CHANGED");
    this:RegisterEvent("CHAT_MSG_SKILL");
    SLASH_pfExtendCmd1 = "/pfex";
    SlashCmdList["pfExtendCmd"] = function(msg)
        pfExtend_ChatCommandHandler(msg);
    end


    PFEXShowLoots.OnLoad()
    PFEXQuestHelper.OnLoad()
end

function pfExtend_OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    PFEXShowLoots.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    PFEXQuestHelper.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
end




-- function Showloots_ChatCommandHandler(msg)
--     local commandlist = {}
--     local command
--     for command in string.gmatch(msg, "[^ ]+") do
--         table.insert(commandlist, command)
--     end
--     local arg1, arg2 = commandlist[1], ""
--     for i in pairs(commandlist) do
--         if (i ~= 1) then
--             arg2 = arg2 .. commandlist[i]
--             if (commandlist[i + 1] ~= nil) then
--                 arg2 = arg2 .. " "
--             end
--         end
--     end
--     if arg1 == "u" or arg1 == "update" then
--         DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080正在从pfQuest更新数据库...|r");
--         Showloots_UpdateDatabase()
--     elseif arg1 == "l" or arg1 == "limit" then
--         if tonumber(arg2) then
--             arg2 = math.min(math.max(math.floor(tonumber(arg2)), 3), 30)
--             PfQuest_Showloots_Config.showNum = arg2
--             DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080已将显示条数更改为|r" .. arg2 .. "|cFFFF8080！");
--         else
--             DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080参数错误！");
--         end
--     else
--         DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080命令：|r -u(pdate)    --从pfQuest更新数据库");
--         DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080命令：|r -l(imit) %d  --更改显示条数为%d（范围3~30）");
--     end
-- end
```

## pfExtend.toc
```toc
## Interface: 11200
## Title: |cff33ffccpf|cffffffffExtend
## Author: Cliencer
## Version: 1.1.1
## Notes: Display all monster drops, query the task chain. This module is based on pfQuest. Command: /pfex
## Title-zhCN:|CFF33AAFF[辅助]|RpfQuest扩展
## Notes-zhCN: 显示怪物全部掉落，任务链查询|N命令：/pfex
## Dependencies: pfQuest
## OptionalDeps: pfUI
## SavedVariables: PfExtend_Database, PfExtend_Config
dbOverwrite.lua
init\compat.xml
init\locales.xml
init\modules.xml
init\main.xml
```

## pfExtend.xml
```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.blizzard.com/wow/ui/
..\FrameXML\UI.xsd">
	<Frame name="PfExtendFrame">
		<Scripts>
			<OnLoad>  
				pfExtend_OnLoad();
			</OnLoad>
			<OnEvent>
				pfExtend_OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9);
			</OnEvent>
		</Scripts>
	</Frame>
</Ui>
```

## questGaindb/cookies.txt
```txt
# Netscape HTTP Cookie File
# https://curl.se/docs/http-cookies.html
# This file was generated by libcurl! Edit at your own risk.

#HttpOnly_octowow.st	FALSE	/	TRUE	1790508422	__bf_clearance_v2	a3db429050975597c1e57f8e9046eac14dcd8cfeadc746daaf9e8bfab3d83644
```

## questGaindb/README.md
```md
# questGaindb — 任务奖励数据抓取工作目录

从 [OctoWow Database](https://octowow.st/db/) 批量抓取任务奖励数据（固定奖励物品、
自选奖励物品、经验值），生成 pfExtend 插件的数据文件 `rewards_data.lua`。

## 使用方法

```bash
# 完整流程（约 110 次请求，几分钟完成）
python scrape.py all

# 或分步执行
python scrape.py catalog   # 阶段A: 分类菜单 + 分类列表页 -> catalog.json
python scrape.py build     # 汇总 -> rewards_data.lua

# 可选: 逐任务抓详情页，补充满级折算金钱(mml)字段 —— 非必需，约7000次请求
python scrape.py rewards              # 断点续传，可反复运行直到完成
python scrape.py rewards --limit 50   # 调试用，本轮只抓50个
python scrape.py rewards --ids 41677,41983
```

依赖: Python 3.8+（仅标准库）与 `curl`（Windows 10+ 自带 `curl.exe`，Git Bash 自带）。

> 为什么用 curl 而不是 requests：站点的 BlazingFast 防护按 TLS 指纹识别客户端，
> Python requests 的每次请求都会被重新挑战（实测），curl 通过挑战后按 IP+Cookie 放行。

## 数据来源与原理

站点使用 aowow 结构。任务分类列表页 `?quests=<父分类>.<子分类>` 一次返回该分类
全部任务的内嵌 Listview 数据，字段包括 `id, name, level, reqlevel, side, xp,
category, itemrewards, itemchoices` —— 奖励与经验无需逐任务抓取。

- 分类树来自 `templates/wowhead/js/locale_enus.js` 的 `mn_quests` 变量；
- `?quests=-44` 为乌龟服自定义任务全集；
- 经验值采用列表 `xp` 字段（与详情页 Gains 展示值一致；详情页 Quick Facts 的
  `RewXP` 字段与展示值有偏差，不采用）；
- 站点前置 BlazingFast DDoS 挑战（算术题），脚本自动完成并维持 7 天有效的
  通行 Cookie（`cookies.txt`），过期自动重新挑战。

## 目录结构

```
scrape.py            抓取脚本
cookies.txt          BlazingFast 通行 Cookie（自动生成）
catalog.json         全部任务目录（ID/名称/等级/阵营/经验/奖励物品）
cache/categories/    每个分类列表页的解析结果（删了会重抓）
cache/quests/        阶段B任务详情页解析结果（可选）
cache/html/          阶段B任务详情页原始HTML（可选，便于离线重解析）
rewards_data.lua     最终产物：pfExtend 任务奖励数据文件
```

## 输出格式（rewards_data.lua）

```lua
PfExtend_QuestRewards = {
    [451] = { xp = 210, reward = { 2458, 2459 }, choice = { 3451, 3582 } },
    [60142] = { xp = 2920, choice = { { 3239, 2 }, { 2862, 2 } } },  -- {ID, 数量}
}
```

物品数量为 1 时写裸 ID，大于 1 时写 `{ ID, 数量 }`。

## 维护

Turtle WoW 更新导致任务数据变化后，重新运行 `python scrape.py all` 即可；
分类缓存可加 `--force` 强制重抓。个别错误条目可在插件的 `dbOverwrite.lua`
中手工修正，无需重新全量抓取。
```

## questGaindb/rewards_data.lua
```lua
-- pfExtend 任务奖励数据 (物品奖励/经验)
-- 数据来源: https://octowow.st/db/ (分类列表页批量抓取)
-- 生成时间: 2026-09-20 19:32:26
-- 任务数: 5891 (含固定奖励 1644, 含自选奖励 898, 含经验 5239)
-- 物品格式: 单数量写裸ID, 多数量写 { ID, 数量 }
PfExtend_QuestRewards = {
    [2] = { xp = 250 },
    [5] = { xp = 40 },
    [9] = { xp = 110, choice = { 3578, 1561 } },
    [10] = { xp = 440 },
    [11] = { xp = 850, choice = { 2249, 2238 } },
    [12] = { xp = 225 },
    [13] = { xp = 125 },
    [14] = { xp = 160, choice = { 1566, 1480, 12296 } },
    [16] = { reward = { 4536 } },
    [19] = { xp = 260, choice = { 1276, 6093 } },
    [20] = { xp = 170 },
    [22] = { xp = 225, reward = { { 724, 3 }, 2697 } },
    [23] = { xp = 200 },
    [24] = { xp = 220 },
    [25] = { xp = 200 },
    [26] = { xp = 10 },
    [27] = { xp = 10 },
    [28] = { xp = 90 },
    [29] = { xp = 90 },
    [30] = { xp = 90 },
    [31] = { xp = 120, reward = { 16608 } },
    [32] = { xp = 550 },
    [34] = { xp = 200, reward = { 2562 } },
    [35] = { xp = 400 },
    [36] = { xp = 400 },
    [37] = { xp = 200 },
    [38] = { xp = 147, reward = { { 733, 3 }, 728, 1479, 2225 } },
    [39] = { xp = 1100 },
    [40] = { xp = 100 },
    [45] = { xp = 400 },
    [46] = { xp = 850, choice = { 4840, 1158, 1008 } },
    [47] = { xp = 650, reward = { 1191 } },
    [48] = { xp = 380 },
    [49] = { xp = 470 },
    [50] = { xp = 470 },
    [51] = { xp = 470 },
    [52] = { xp = 650, reward = { { 858, 2 } } },
    [53] = { xp = 550, reward = { 744 } },
    [55] = { xp = 390, reward = { 7344 }, choice = { 2954, 2953, 1282 } },
    [56] = { xp = 150 },
    [57] = { xp = 210 },
    [58] = { xp = 250, choice = { 3604, 3605, 1729 } },
    [59] = { xp = 200, choice = { 1171, 2237 } },
    [60] = { xp = 450, reward = { { 1434, 5 } } },
    [61] = { xp = 800, choice = { { 1178, 15 }, { 1177, 5 }, { 2454, 2 } } },
    [62] = { xp = 450 },
    [63] = { xp = 140 },
    [64] = { xp = 225, reward = { { 4541, 10 }, { 1179, 10 } } },
    [65] = { xp = 140 },
    [66] = { xp = 25 },
    [67] = { xp = 120 },
    [68] = { xp = 170 },
    [69] = { xp = 55 },
    [70] = { xp = 170 },
    [71] = { xp = 200 },
    [72] = { xp = 25 },
    [74] = { xp = 120 },
    [75] = { xp = 120 },
    [76] = { xp = 850 },
    [77] = { xp = 440 },
    [78] = { xp = 55 },
    [79] = { xp = 25, reward = { 939 } },
    [80] = { xp = 25 },
    [81] = { xp = 440 },
    [82] = { xp = 320 },
    [83] = { xp = 800, reward = { 2575, 983 } },
    [84] = { xp = 150 },
    [85] = { xp = 150 },
    [86] = { xp = 400 },
    [87] = { xp = 900, reward = { 1359 } },
    [88] = { xp = 800, choice = { 1173, 1182, 11191 } },
    [89] = { xp = 160, choice = { 1310, 1303, 1304 } },
    [90] = { xp = 200, reward = { { 1017, 4 }, 2701 } },
    [91] = { xp = 190 },
    [92] = { xp = 140, reward = { { 1082, 5 }, 2699 } },
    [93] = { xp = 80, reward = { 3683 } },
    [94] = { xp = 130 },
    [95] = { xp = 100 },
    [96] = { xp = 280, reward = { 5177 } },
    [97] = { xp = 25 },
    [98] = { xp = 410, choice = { 2044, 2043 } },
    [99] = { xp = 140, choice = { 3586, 3570, 5242 } },
    [101] = { xp = 260, reward = { 1131 } },
    [102] = { xp = 125, choice = { 1154, 710 } },
    [103] = { xp = 120, reward = { 955, 1180 }, choice = { { 2455, 3 }, { 118, 3 } } },
    [104] = { xp = 160, choice = { 1172, 1557, 5240 } },
    [105] = { xp = 8300, reward = { 17759 } },
    [106] = { xp = 150 },
    [107] = { xp = 150 },
    [109] = { xp = 650 },
    [110] = { xp = 45 },
    [111] = { xp = 150 },
    [112] = { xp = 300 },
    [113] = { xp = 45 },
    [114] = { xp = 800, reward = { { 118, 5 } } },
    [115] = { xp = 230 },
    [116] = { xp = 110, reward = { 1270, 10456 } },
    [117] = { reward = { 1262 } },
    [118] = { xp = 35 },
    [119] = { xp = 70 },
    [120] = { xp = 63 },
    [121] = { xp = 31 },
    [122] = { xp = 170, choice = { 6092, 1302 } },
    [123] = { xp = 200 },
    [124] = { xp = 120 },
    [125] = { xp = 90, reward = { { 2313, 2 } } },
    [126] = { xp = 200, choice = { 1319, 2910 } },
    [127] = { xp = 130, reward = { 3663, 3680, { 1322, 5 } } },
    [128] = { xp = 200 },
    [129] = { xp = 55 },
    [130] = { xp = 25 },
    [131] = { xp = 25, reward = { { 1326, 10 } } },
    [132] = { xp = 70 },
    [133] = { xp = 170 },
    [134] = { xp = 120 },
    [135] = { xp = 70 },
    [136] = { xp = 60 },
    [138] = { xp = 60 },
    [139] = { xp = 60 },
    [140] = { xp = 120, reward = { 2842, 3342, 3344, 3343 } },
    [141] = { xp = 35 },
    [142] = { xp = 140 },
    [143] = { xp = 63 },
    [144] = { xp = 31 },
    [145] = { xp = 100 },
    [146] = { xp = 35 },
    [147] = { xp = 850, choice = { 1360, 1183 } },
    [148] = { xp = 50 },
    [149] = { xp = 50 },
    [150] = { xp = 160, reward = { 3567 } },
    [151] = { xp = 163, reward = { 2165, 1537 } },
    [152] = { xp = 150 },
    [153] = { xp = 110, choice = { 3511, 5944, 12295 } },
    [154] = { xp = 20 },
    [155] = { xp = 170 },
    [156] = { xp = 95 },
    [157] = { xp = 150 },
    [158] = { xp = 50 },
    [159] = { xp = 95 },
    [160] = { xp = 60 },
    [161] = { xp = 140 },
    [162] = { xp = 575 },
    [163] = { xp = 40 },
    [164] = { xp = 90 },
    [165] = { xp = 100 },
    [166] = { xp = 260, choice = { 6087, 2041, 2042 } },
    [167] = { xp = 160, reward = { 1893 } },
    [168] = { xp = 140, choice = { 2037, 2036 } },
    [169] = { xp = 270 },
    [173] = { xp = 120 },
    [174] = { xp = 200 },
    [175] = { xp = 100 },
    [176] = { xp = 450, choice = { 6085, 6084, 6215 } },
    [177] = { xp = 150 },
    [178] = { xp = 140, reward = { { 1970, 3 } } },
    [180] = { xp = 270 },
    [181] = { xp = 250, choice = { 7106, 7107 } },
    [184] = { xp = 600, reward = { { 5057, 5 }, { 4656, 5 } } },
    [185] = { xp = 130 },
    [186] = { xp = 130 },
    [187] = { xp = 210 },
    [188] = { xp = 290, reward = { 4107 } },
    [189] = { xp = 210, reward = { { 4598, 8 } } },
    [190] = { xp = 130 },
    [191] = { xp = 130 },
    [192] = { xp = 220 },
    [193] = { xp = 320, reward = { 4108 } },
    [194] = { xp = 140 },
    [195] = { xp = 140 },
    [196] = { xp = 250 },
    [197] = { xp = 360, reward = { 4119 } },
    [198] = { xp = 65 },
    [199] = { xp = 140 },
    [200] = { xp = 140 },
    [201] = { xp = 25 },
    [202] = { xp = 320, reward = { 4127 } },
    [203] = { xp = 200 },
    [204] = { xp = 270, choice = { 4140, 4126 } },
    [205] = { xp = 320 },
    [206] = { xp = 500, reward = { 4125 } },
    [207] = { xp = 360 },
    [208] = { xp = 525, choice = { 17686, 17687 } },
    [209] = { xp = 350 },
    [210] = { xp = 140 },
    [211] = { xp = 8300, reward = { 17759 } },
    [212] = { xp = 470 },
    [213] = { xp = 280, reward = { 4121 } },
    [214] = { xp = 130, choice = { 2074, 2089, 6094 } },
    [215] = { xp = 130 },
    [216] = { xp = 200 },
    [217] = { xp = 160, choice = { 1436, 6187, 1832 } },
    [219] = { xp = 260, choice = { 3555, 1275, 3431 } },
    [220] = { xp = 45, reward = { 6637 } },
    [221] = { xp = 180 },
    [222] = { xp = 190 },
    [223] = { xp = 320, reward = { 5244 }, choice = { 2902, 1547 } },
    [224] = { xp = 225, reward = { { 414, 5 } } },
    [225] = { xp = 70 },
    [226] = { xp = 130, reward = { { 1127, 5 } } },
    [227] = { xp = 25, reward = { 2154 } },
    [228] = { xp = 210 },
    [229] = { xp = 25 },
    [230] = { xp = 100 },
    [231] = { xp = 140, reward = { 2000 } },
    [232] = { xp = 40 },
    [235] = { xp = 15 },
    [236] = { xp = 388 },
    [237] = { xp = 110, reward = { { 858, 3 } } },
    [238] = { xp = 40 },
    [239] = { xp = 200 },
    [240] = { xp = 80 },
    [243] = { xp = 200 },
    [244] = { xp = 30 },
    [245] = { xp = 130, reward = { 3559 } },
    [246] = { xp = 95 },
    [247] = { xp = 310, reward = { 16658 } },
    [248] = { xp = 130 },
    [249] = { xp = 280, reward = { 5274 } },
    [250] = { xp = 70 },
    [251] = { xp = 25 },
    [252] = { xp = 25, reward = { 3248 } },
    [253] = { xp = 370, reward = { 3560, 6223 } },
    [255] = { xp = 180 },
    [256] = { xp = 180, reward = { 1449 }, choice = { 6189, 6191 } },
    [257] = { xp = 90, choice = { 2903, 2904 } },
    [258] = { xp = 95, reward = { 859, 3572 } },
    [261] = { xp = 300 },
    [262] = { xp = 50 },
    [263] = { xp = 110, reward = { { 2863, 3 } } },
    [264] = { xp = 55 },
    [265] = { xp = 20 },
    [266] = { xp = 20 },
    [267] = { xp = 225 },
    [268] = { xp = 50 },
    [269] = { xp = 60 },
    [270] = { xp = 120 },
    [271] = { xp = 80 },
    [272] = { xp = 90 },
    [273] = { xp = 25 },
    [274] = { xp = 35 },
    [275] = { xp = 270, choice = { 3558, 1273, 2263 } },
    [276] = { xp = 130 },
    [277] = { xp = 190, reward = { { 4606, 10 } } },
    [278] = { xp = 140 },
    [279] = { xp = 180 },
    [280] = { xp = 70 },
    [281] = { xp = 50, reward = { { 929, 5 } } },
    [283] = { xp = 200, choice = { 2907, 2908 } },
    [284] = { xp = 50, reward = { { 422, 10 } } },
    [285] = { xp = 100 },
    [286] = { xp = 150, choice = { 2950, 2949 } },
    [287] = { xp = 600, choice = { 3216, 2900 } },
    [288] = { xp = 20 },
    [289] = { xp = 180 },
    [290] = { xp = 120 },
    [291] = { xp = 400 },
    [292] = { xp = 120 },
    [293] = { xp = 250, reward = { 2943 } },
    [294] = { xp = 200 },
    [295] = { xp = 220 },
    [296] = { xp = 300, reward = { 3682 }, choice = { 3493, 3566, 5246 } },
    [297] = { xp = 140, choice = { 5241, 6186, 3154 } },
    [298] = { xp = 25 },
    [299] = { xp = 230, reward = { 2913 } },
    [301] = { xp = 55 },
    [302] = { xp = 25 },
    [303] = { xp = 250 },
    [304] = { xp = 340, choice = { 2916, 2917 } },
    [305] = { xp = 95 },
    [306] = { xp = 50 },
    [307] = { xp = 140, choice = { 3166, 3161, 3160 } },
    [309] = { xp = 110, choice = { 3217, 6188 } },
    [310] = { xp = 150 },
    [311] = { xp = 650 },
    [312] = { xp = 225, choice = { 6177, 10550 } },
    [313] = { xp = 650 },
    [314] = { xp = 225, choice = { 10549, 2817, 3103 } },
    [315] = { xp = 800, choice = { 2905, 2326 } },
    [317] = { xp = 700 },
    [318] = { xp = 150 },
    [319] = { xp = 550 },
    [320] = { xp = 900, choice = { 1011, 1010, 10547 } },
    [321] = { xp = 60, reward = { 2702 } },
    [322] = { xp = 120 },
    [323] = { xp = 230 },
    [324] = { xp = 180 },
    [325] = { xp = 60 },
    [328] = { xp = 140, reward = { 4122 } },
    [329] = { xp = 140 },
    [330] = { xp = 30 },
    [331] = { xp = 290, choice = { 4139, 4123 } },
    [332] = { xp = 150, reward = { 2723 } },
    [333] = { xp = 100 },
    [334] = { xp = 150 },
    [335] = { xp = 250 },
    [336] = { xp = 250 },
    [337] = { xp = 150 },
    [338] = { xp = 470, reward = { 17688, { 8173, 2 }, { 3928, 3 } } },
    [339] = { xp = 80, reward = { 2756 } },
    [340] = { xp = 80, reward = { 2757 } },
    [341] = { xp = 80, reward = { 2758 } },
    [342] = { xp = 80, reward = { 2759 } },
    [343] = { xp = 20 },
    [344] = { xp = 50 },
    [345] = { xp = 50 },
    [346] = { xp = 200, reward = { 6095 } },
    [347] = { xp = 95 },
    [348] = { xp = 575, reward = { 4113 } },
    [350] = { xp = 25 },
    [351] = { xp = 440 },
    [353] = { xp = 110 },
    [354] = { xp = 450 },
    [355] = { xp = 100 },
    [356] = { xp = 325 },
    [357] = { xp = 550 },
    [358] = { xp = 700, choice = { 6063, 3439 } },
    [359] = { xp = 200 },
    [360] = { xp = 400 },
    [361] = { xp = 450 },
    [362] = { xp = 400 },
    [365] = { xp = 650 },
    [366] = { xp = 350 },
    [367] = { xp = 550, reward = { { 3382, 3 } } },
    [368] = { xp = 800, reward = { { 3434, 5 } } },
    [369] = { xp = 100, reward = { 3442 } },
    [370] = { xp = 800 },
    [371] = { xp = 850 },
    [372] = { xp = 225, choice = { 3445, 3071 } },
    [373] = { xp = 85 },
    [374] = { xp = 650, choice = { 3435, 3437, 12299 } },
    [375] = { xp = 700, choice = { 3833, 5939 } },
    [377] = { xp = 210, choice = { 2033, 2906 } },
    [378] = { xp = 280, choice = { 3562, 1264 } },
    [379] = { xp = 310, reward = { 8524 } },
    [384] = { xp = 650, reward = { { 2888, 5 }, 2889 } },
    [385] = { xp = 110, reward = { 3678, 2240 } },
    [386] = { xp = 200, choice = { 3400, 1317 } },
    [387] = { xp = 270 },
    [388] = { xp = 270 },
    [389] = { xp = 45 },
    [391] = { xp = 240 },
    [392] = { xp = 60 },
    [393] = { xp = 60 },
    [394] = { xp = 25 },
    [395] = { xp = 65 },
    [396] = { xp = 380, reward = { 2933 } },
    [397] = { xp = 25, reward = { 3556 } },
    [398] = { xp = 850, choice = { 5941, 3444 } },
    [399] = { xp = 110 },
    [400] = { xp = 100 },
    [401] = { xp = 190 },
    [404] = { xp = 400 },
    [405] = { xp = 150 },
    [407] = { xp = 150 },
    [408] = { xp = 147, choice = { 3446, 3440 } },
    [409] = { xp = 175 },
    [411] = { xp = 225, reward = { 5940 } },
    [412] = { xp = 850, choice = { 3152, 3153 } },
    [413] = { xp = 400 },
    [414] = { xp = 650 },
    [415] = { xp = 100, reward = { 3087 } },
    [416] = { xp = 450, choice = { 3158, 860 } },
    [417] = { xp = 325, choice = { 2218, 1009 } },
    [418] = { xp = 450, reward = { { 3220, 5 }, 3679 } },
    [419] = { xp = 400, reward = { 3151 } },
    [421] = { xp = 850 },
    [422] = { xp = 450 },
    [423] = { xp = 125 },
    [424] = { xp = 110 },
    [425] = { xp = 175, choice = { 3453, 3583 } },
    [426] = { xp = 900, choice = { 3447, 3834 } },
    [427] = { xp = 700 },
    [428] = { xp = 50 },
    [429] = { xp = 225, reward = { 4597, 4596 } },
    [430] = { xp = 325 },
    [431] = { reward = { 3080 } },
    [432] = { xp = 600 },
    [433] = { xp = 325 },
    [434] = { xp = 190 },
    [435] = { xp = 450, reward = { 3455 } },
    [436] = { xp = 35 },
    [437] = { xp = 125, reward = { 3454 } },
    [438] = { xp = 90 },
    [439] = { xp = 30 },
    [440] = { xp = 60 },
    [441] = { xp = 60 },
    [442] = { xp = 200, choice = { 3461, 3462 } },
    [443] = { xp = 130 },
    [444] = { xp = 30 },
    [445] = { xp = 650 },
    [446] = { xp = 30, reward = { 3251 } },
    [447] = { xp = 225, reward = { { 3448, 20 } } },
    [448] = { xp = 60, reward = { 2313 }, choice = { { 3240, 5 }, { 2863, 5 } } },
    [449] = { xp = 225 },
    [450] = { xp = 140 },
    [451] = { xp = 210, reward = { 2458, 2459 }, choice = { 3451, 3582 } },
    [452] = { xp = 140, choice = { 3450, 2818, 3449 } },
    [453] = { xp = 100 },
    [454] = { xp = 10 },
    [455] = { xp = 130 },
    [460] = { xp = 65 },
    [461] = { xp = 70 },
    [463] = { xp = 85 },
    [464] = { xp = 230 },
    [465] = { xp = 190 },
    [466] = { xp = 180, reward = { 3565 } },
    [467] = { xp = 45 },
    [468] = { xp = 15 },
    [469] = { xp = 85 },
    [470] = { xp = 240, reward = { 3352 } },
    [471] = { xp = 210, reward = { 3681 }, choice = { 2545, 3561 } },
    [472] = { xp = 100 },
    [473] = { xp = 25 },
    [474] = { xp = 260, choice = { 3209, 6194 } },
    [475] = { xp = 250 },
    [476] = { xp = 550 },
    [477] = { xp = 125 },
    [478] = { xp = 94 },
    [479] = { xp = 120 },
    [480] = { xp = 180, choice = { 3452, 3585 } },
    [481] = { xp = 13 },
    [482] = { xp = 13 },
    [483] = { xp = 800, choice = { 9599, 9603 } },
    [484] = { xp = 180 },
    [485] = { xp = 440 },
    [486] = { xp = 300, choice = { 5459, 5587 } },
    [487] = { xp = 700 },
    [488] = { xp = 450, reward = { { 5457, 5 } } },
    [489] = { xp = 650 },
    [491] = { xp = 170, choice = { 3457, 3458, 3581 } },
    [492] = { xp = 450 },
    [493] = { xp = 120 },
    [494] = { xp = 80 },
    [495] = { xp = 30 },
    [496] = { xp = 15 },
    [498] = { xp = 220, reward = { 3734 }, choice = { 3752, 3733 } },
    [499] = { xp = 180 },
    [500] = { xp = 350 },
    [501] = { xp = 200, reward = { 3735 }, choice = { 2230, 3741, 6482 } },
    [502] = { xp = 150 },
    [503] = { xp = 280 },
    [504] = { xp = 470, choice = { 5249, 3763 } },
    [505] = { xp = 200, choice = { 3758, 3759 } },
    [506] = { xp = 210 },
    [507] = { xp = 430 },
    [508] = { xp = 390, choice = { 3764, 3765 } },
    [509] = { xp = 230, reward = { { 2459, 3 }, { 929, 5 } } },
    [510] = { xp = 140 },
    [511] = { xp = 140 },
    [512] = { xp = 280 },
    [513] = { xp = 120 },
    [514] = { xp = 140 },
    [515] = { xp = 310, choice = { 3749, 3747 } },
    [516] = { xp = 130, reward = { 5252 } },
    [517] = { xp = 120 },
    [518] = { xp = 230 },
    [519] = { xp = 330 },
    [520] = { xp = 450 },
    [521] = { xp = 360, reward = { 4430 } },
    [522] = { xp = 70 },
    [523] = { xp = 390 },
    [524] = { xp = 370 },
    [525] = { xp = 140 },
    [526] = { xp = 180 },
    [527] = { xp = 200 },
    [528] = { xp = 200 },
    [529] = { xp = 210 },
    [530] = { xp = 160, reward = { 3235 } },
    [531] = { xp = 160, choice = { 3574, 3573 } },
    [532] = { xp = 210 },
    [533] = { xp = 270 },
    [535] = { xp = 25, reward = { 3601 } },
    [536] = { xp = 190 },
    [537] = { xp = 320 },
    [538] = { xp = 70 },
    [539] = { xp = 230 },
    [540] = { xp = 360 },
    [541] = { xp = 250 },
    [542] = { xp = 360 },
    [543] = { xp = 470 },
    [544] = { xp = 340 },
    [545] = { xp = 210 },
    [546] = { xp = 260, reward = { 3739 } },
    [547] = { xp = 310, choice = { 3750, 3751 } },
    [549] = { xp = 180 },
    [550] = { xp = 260, reward = { 3760 }, choice = { 6282, 3761, 3822 } },
    [551] = { xp = 80 },
    [552] = { xp = 270 },
    [553] = { xp = 330 },
    [554] = { xp = 160 },
    [555] = { xp = 250, reward = { 3737, { 3729, 3 } } },
    [556] = { xp = 260 },
    [557] = { xp = 270 },
    [559] = { xp = 260 },
    [560] = { xp = 25 },
    [561] = { xp = 25 },
    [562] = { xp = 200, reward = { 3755 } },
    [563] = { xp = 320 },
    [564] = { xp = 270, reward = { 3736, { 3728, 5 } }, choice = { 3753, 3754 } },
    [565] = { xp = 270, reward = { 2805 } },
    [566] = { xp = 320, reward = { 2231 } },
    [567] = { xp = 230, reward = { 3732 }, choice = { 3742, 3743, 5250 } },
    [568] = { xp = 280 },
    [569] = { xp = 290, reward = { 4115 } },
    [570] = { xp = 220 },
    [571] = { xp = 250 },
    [572] = { xp = 250 },
    [573] = { xp = 470, reward = { 4112 } },
    [574] = { xp = 290 },
    [575] = { xp = 130 },
    [576] = { xp = 260, reward = { 4114 } },
    [577] = { xp = 140 },
    [578] = { xp = 290 },
    [579] = { choice = { 2154, 3899 } },
    [580] = { xp = 470, reward = { { 17048, 5 } } },
    [581] = { xp = 200 },
    [582] = { xp = 210, choice = { 4133, 4132 } },
    [583] = { xp = 25 },
    [584] = { xp = 330 },
    [585] = { xp = 240 },
    [586] = { xp = 410 },
    [587] = { xp = 170 },
    [588] = { xp = 40 },
    [589] = { xp = 390 },
    [591] = { xp = 500 },
    [592] = { xp = 500, choice = { 4134, 6723 } },
    [593] = { reward = { 3913 } },
    [594] = { xp = 290 },
    [595] = { xp = 250 },
    [596] = { xp = 210, reward = { 4135 } },
    [597] = { xp = 250 },
    [598] = { xp = 350, choice = { 4137, 4136 } },
    [599] = { xp = 80 },
    [600] = { xp = 330, choice = { 5253, 4128 } },
    [601] = { xp = 290 },
    [602] = { xp = 140 },
    [603] = { xp = 140 },
    [604] = { xp = 360 },
    [605] = { xp = 280 },
    [606] = { xp = 80 },
    [607] = { xp = 250 },
    [608] = { xp = 490, reward = { 4138 } },
    [609] = { xp = 380 },
    [610] = { xp = 230 },
    [611] = { xp = 320, reward = { 4120 } },
    [613] = { xp = 470, reward = { 4129 } },
    [614] = { xp = 320, reward = { 11469 } },
    [615] = { xp = 47 },
    [616] = { xp = 30 },
    [617] = { xp = 360, reward = { 4117 } },
    [618] = { xp = 700, reward = { 4130 } },
    [621] = { xp = 380, reward = { 4131 } },
    [622] = { xp = 290, reward = { 4124 } },
    [623] = { xp = 270 },
    [624] = { xp = 360 },
    [625] = { xp = 360 },
    [626] = { xp = 1200, reward = { 11324 } },
    [627] = { xp = 210 },
    [628] = { xp = 290, reward = { 4109 } },
    [629] = { xp = 290 },
    [630] = { xp = 1450, reward = { 4118 } },
    [631] = { xp = 250 },
    [632] = { xp = 250 },
    [633] = { xp = 250, choice = { 4504, 4505 } },
    [634] = { xp = 130 },
    [635] = { xp = 25 },
    [636] = { xp = 25 },
    [637] = { xp = 250 },
    [638] = { xp = 70 },
    [639] = { xp = 290 },
    [640] = { xp = 320 },
    [641] = { xp = 30 },
    [642] = { xp = 290 },
    [643] = { xp = 330 },
    [644] = { xp = 350 },
    [645] = { xp = 85 },
    [646] = { xp = 430, choice = { 4508, 4507 } },
    [647] = { xp = 310 },
    [648] = { xp = 550, choice = { 9643, 9644 } },
    [649] = { xp = 45 },
    [650] = { xp = 440 },
    [651] = { xp = 290 },
    [652] = { xp = 350 },
    [653] = { xp = 240 },
    [654] = { xp = 410 },
    [655] = { xp = 25 },
    [656] = { xp = 700, reward = { 4743 } },
    [658] = { xp = 280 },
    [659] = { xp = 130 },
    [660] = { xp = 290 },
    [661] = { xp = 360, choice = { 15455, 15456 } },
    [662] = { xp = 320, reward = { 4511 } },
    [663] = { xp = 70 },
    [664] = { xp = 320, reward = { 4509 } },
    [665] = { xp = 320 },
    [666] = { xp = 390, choice = { 4547, 4548 } },
    [667] = { xp = 470, choice = { 4550, 4549 } },
    [668] = { xp = 160 },
    [669] = { xp = 320 },
    [670] = { xp = 320 },
    [671] = { xp = 270 },
    [672] = { xp = 270 },
    [673] = { xp = 320, choice = { 4543, 4545 } },
    [674] = { xp = 25 },
    [675] = { xp = 25 },
    [676] = { xp = 260 },
    [677] = { xp = 260 },
    [678] = { xp = 290 },
    [679] = { xp = 320, choice = { 9520, 9521 } },
    [680] = { xp = 390, choice = { 4976, 4977 } },
    [681] = { xp = 250 },
    [682] = { xp = 360, reward = { 4741 } },
    [683] = { xp = 120 },
    [684] = { xp = 380, reward = { 4744 } },
    [685] = { xp = 390, choice = { 5247, 4745 } },
    [686] = { xp = 120 },
    [687] = { xp = 160 },
    [688] = { xp = 240 },
    [689] = { xp = 250 },
    [690] = { xp = 200 },
    [691] = { xp = 350 },
    [692] = { xp = 330 },
    [693] = { xp = 300 },
    [694] = { xp = 300 },
    [695] = { xp = 30 },
    [696] = { xp = 300 },
    [697] = { xp = 380, choice = { 4975, 15104 } },
    [698] = { xp = 320 },
    [699] = { xp = 350 },
    [700] = { xp = 250, reward = { 4535 } },
    [701] = { xp = 290 },
    [702] = { xp = 30 },
    [703] = { xp = 240, reward = { { 4457, 2 }, 4609 } },
    [705] = { xp = 360, reward = { 4852 }, choice = { 4086, 5248 } },
    [706] = { xp = 390, reward = { 5421 } },
    [707] = { xp = 70 },
    [708] = { xp = 235 },
    [710] = { xp = 290 },
    [711] = { xp = 300 },
    [712] = { xp = 350 },
    [713] = { xp = 290 },
    [714] = { xp = 290 },
    [715] = { xp = 210, reward = { 4624, { 4623, 2 } } },
    [716] = { xp = 260, reward = { 4979 } },
    [717] = { xp = 600, choice = { 11193, 11194, 11195, 11196 } },
    [718] = { xp = 220 },
    [719] = { xp = 280, reward = { 4978 } },
    [720] = { xp = 140 },
    [723] = { xp = 240 },
    [724] = { xp = 320 },
    [725] = { xp = 160 },
    [726] = { xp = 240 },
    [727] = { xp = 80 },
    [728] = { xp = 80 },
    [729] = { xp = 120 },
    [730] = { xp = 63 },
    [731] = { xp = 200 },
    [732] = { xp = 360 },
    [733] = { xp = 320, choice = { 4652, 4653 } },
    [735] = { xp = 550 },
    [736] = { xp = 550 },
    [737] = { xp = 240, reward = { 4984 } },
    [738] = { xp = 150, reward = { 4982, 1529, { 2776, 2 } } },
    [739] = { xp = 350, reward = { 4983 } },
    [741] = { xp = 120, choice = { 5629, 5630, 11936 } },
    [742] = { xp = 15 },
    [743] = { xp = 700 },
    [744] = { xp = 450, choice = { 4968, 4967 } },
    [745] = { xp = 550, reward = { { 4960, 25 } } },
    [746] = { xp = 700, choice = { 4969, 4970 } },
    [748] = { xp = 450 },
    [749] = { xp = 550 },
    [751] = { xp = 550 },
    [754] = { xp = 550 },
    [756] = { xp = 650 },
    [758] = { xp = 700, reward = { 4963 } },
    [759] = { xp = 850 },
    [760] = { xp = 1100, choice = { 3443, 4961 } },
    [761] = { xp = 700 },
    [762] = { xp = 470, reward = { 4987 } },
    [764] = { xp = 650 },
    [765] = { xp = 225, choice = { 4974, 4964 } },
    [766] = { xp = 700, choice = { 4972, 4973 } },
    [767] = { xp = 50 },
    [768] = { xp = 900, choice = { 5936, 4962 } },
    [769] = { xp = 400, reward = { 5083 } },
    [770] = { xp = 225, choice = { 4971, 3079 } },
    [771] = { xp = 650 },
    [772] = { xp = 450, choice = { 4906, 4958 } },
    [773] = { xp = 850 },
    [775] = { xp = 400 },
    [776] = { xp = 163, reward = { 4909 } },
    [778] = { xp = 490, reward = { 2820 } },
    [782] = { xp = 360 },
    [784] = { xp = 650 },
    [786] = { xp = 700, choice = { 4933, 6062 } },
    [791] = { xp = 650, reward = { 11845 } },
    [793] = { xp = 600, choice = { 11193, 11194, 11195, 11196 } },
    [806] = { xp = 225, reward = { 4942 } },
    [807] = { xp = 1833 },
    [808] = { xp = 800, reward = { 4945 } },
    [809] = { xp = 74 },
    [810] = { xp = 750 },
    [811] = { xp = 750, reward = { 6452 } },
    [812] = { xp = 1000, choice = { 4937, 4929 } },
    [813] = { reward = { 4904 } },
    [814] = { xp = 900, reward = { { 2888, 10 } } },
    [815] = { xp = 700, reward = { { 4540, 5 }, { 117, 5 } } },
    [816] = { xp = 450, reward = { 4944 } },
    [817] = { xp = 700 },
    [818] = { xp = 650, reward = { { 4941, 10 } } },
    [819] = { xp = 110 },
    [820] = { xp = 1300 },
    [821] = { xp = 140, reward = { { 4952, 5 } } },
    [822] = { reward = { { 4953, 5 } } },
    [823] = { xp = 300 },
    [824] = { xp = 220, choice = { 16659, 16660, 16661 } },
    [825] = { xp = 700, choice = { 4936, 4928, 4935 } },
    [826] = { xp = 850, choice = { 4946, 4940 } },
    [827] = { xp = 225, choice = { 4947, 4939, 4948 } },
    [828] = { xp = 25 },
    [829] = { xp = 113 },
    [830] = { xp = 650 },
    [831] = { xp = 650 },
    [832] = { xp = 175 },
    [833] = { xp = 650 },
    [834] = { xp = 800 },
    [835] = { xp = 450, choice = { 4932, 4931, 4938 } },
    [836] = { xp = 550, choice = { 9645, 9646 } },
    [837] = { xp = 650 },
    [838] = { xp = 550 },
    [840] = { xp = 113 },
    [841] = { reward = { 8524 } },
    [842] = { xp = 225 },
    [843] = { xp = 190 },
    [844] = { xp = 225 },
    [845] = { xp = 147 },
    [846] = { xp = 210 },
    [847] = { xp = 290, reward = { 4546 } },
    [848] = { xp = 110 },
    [849] = { xp = 210, reward = { 5313 } },
    [850] = { xp = 90 },
    [851] = { xp = 100 },
    [852] = { xp = 110, reward = { 5351 } },
    [853] = { xp = 80, reward = { 5340 }, choice = { { 2458, 4 }, { 2457, 4 }, { 2456, 3 }, { 2459, 2 } } },
    [854] = { xp = 50 },
    [855] = { xp = 163, choice = { 5346, 5344, 5345 } },
    [857] = { xp = 250 },
    [858] = { xp = 140 },
    [860] = { xp = 100 },
    [861] = { xp = 850 },
    [862] = { xp = 190, reward = { 5487, { 5478, 5 }, 10919 } },
    [863] = { xp = 170, choice = { 5326, 5327 } },
    [864] = { xp = 500, choice = { 9634, 9635, 11502 } },
    [865] = { xp = 140, reward = { { 5342, 5 }, 5343 } },
    [866] = { xp = 120, reward = { 5341 } },
    [867] = { xp = 110 },
    [868] = { xp = 180, choice = { 6503, 6502 } },
    [869] = { xp = 147 },
    [870] = { xp = 115 },
    [871] = { xp = 225 },
    [872] = { xp = 110, choice = { 5275, 5328 } },
    [873] = { xp = 280, reward = { 5355 }, choice = { 5356, 5357 } },
    [874] = { xp = 55 },
    [875] = { xp = 120 },
    [876] = { xp = 200, choice = { 5321, 5279, 5318 } },
    [877] = { xp = 120 },
    [878] = { xp = 170 },
    [879] = { xp = 150 },
    [880] = { xp = 120 },
    [881] = { xp = 150 },
    [882] = { xp = 180 },
    [883] = { xp = 130 },
    [884] = { xp = 150 },
    [885] = { xp = 150 },
    [886] = { xp = 100 },
    [887] = { xp = 94 },
    [888] = { xp = 120, choice = { 5337, 5320 } },
    [890] = { xp = 13 },
    [891] = { xp = 160, choice = { 5309, 5310 } },
    [892] = { xp = 13 },
    [893] = { xp = 200, choice = { 5322, 5323 } },
    [894] = { xp = 94 },
    [895] = { xp = 120 },
    [896] = { xp = 170, reward = { 5335 } },
    [897] = { xp = 240 },
    [898] = { xp = 200, choice = { 5311, 5312 } },
    [899] = { xp = 200, choice = { 5314, 6477 } },
    [900] = { xp = 63 },
    [901] = { xp = 94 },
    [902] = { xp = 120, choice = { 5324, 5325 } },
    [903] = { xp = 110 },
    [905] = { xp = 130 },
    [906] = { xp = 310, choice = { 5316, 5317 } },
    [907] = { xp = 170 },
    [908] = { xp = 280 },
    [909] = { xp = 310, choice = { 16886, 16887 } },
    [913] = { xp = 200, reward = { 5299 }, choice = { 5302, 5306 } },
    [914] = { xp = 220, choice = { 6505, 6504 } },
    [918] = { xp = 650, reward = { { 4604, 10 } } },
    [919] = { xp = 800, choice = { 5606, 6061 } },
    [922] = { xp = 300 },
    [923] = { xp = 1000, reward = { 5605 } },
    [924] = { xp = 163, reward = { 5420 } },
    [926] = { reward = { 4986 } },
    [927] = { xp = 113 },
    [929] = { xp = 350 },
    [930] = { xp = 850 },
    [931] = { xp = 850 },
    [932] = { xp = 650, choice = { 5419, 2571 } },
    [933] = { xp = 800 },
    [934] = { xp = 388 },
    [935] = { xp = 550, choice = { 5596, 5595 } },
    [936] = { xp = 45 },
    [937] = { xp = 225, choice = { 5592, 5591 } },
    [938] = { xp = 225, choice = { 5590, 5593, 5618 } },
    [939] = { xp = 4350 },
    [940] = { xp = 225 },
    [941] = { xp = 225, reward = { 5218 } },
    [942] = { xp = 160 },
    [943] = { xp = 240, choice = { 5627, 5626 } },
    [944] = { xp = 65 },
    [945] = { xp = 140 },
    [947] = { xp = 130, reward = { 5610, { 4605, 10 } } },
    [948] = { xp = 65 },
    [949] = { xp = 130 },
    [950] = { xp = 95 },
    [951] = { xp = 200, choice = { 5757, 5615 } },
    [952] = { xp = 450 },
    [953] = { xp = 225 },
    [954] = { xp = 175 },
    [955] = { xp = 225 },
    [956] = { xp = 147 },
    [957] = { xp = 115, choice = { 7229, 5617, 5604 } },
    [958] = { xp = 225, reward = { 5612 } },
    [959] = { xp = 140 },
    [960] = { reward = { 5251 } },
    [961] = { reward = { 5251 } },
    [962] = { xp = 170, reward = { 10919 } },
    [963] = { xp = 90, reward = { 5611 } },
    [964] = { xp = 4500 },
    [965] = { xp = 70 },
    [966] = { xp = 140 },
    [967] = { xp = 100 },
    [968] = { xp = 200 },
    [969] = { xp = 6600 },
    [970] = { xp = 170 },
    [971] = { xp = 280, reward = { 6743 } },
    [972] = { reward = { 6637 } },
    [973] = { xp = 200, choice = { 5622, 5613 } },
    [974] = { xp = 5650 },
    [975] = { reward = { 12384 } },
    [976] = { xp = 290, choice = { 5323, 6721 } },
    [977] = { xp = 4650 },
    [980] = { xp = 2800 },
    [981] = { xp = 250, choice = { 10043, 5614 } },
    [982] = { xp = 130, choice = { 15401, 15402 } },
    [983] = { xp = 850 },
    [984] = { xp = 94 },
    [985] = { xp = 125 },
    [986] = { xp = 160 },
    [990] = { xp = 35 },
    [991] = { xp = 150 },
    [992] = { xp = 310 },
    [993] = { xp = 80 },
    [994] = { xp = 180, reward = { 5609 } },
    [995] = { xp = 80, reward = { 6659 } },
    [997] = { xp = 200 },
    [1000] = { xp = 550 },
    [1001] = { xp = 300 },
    [1002] = { xp = 125 },
    [1003] = { xp = 120, reward = { 2082, { 11846, 5 } } },
    [1004] = { xp = 550 },
    [1007] = { xp = 120 },
    [1008] = { xp = 150 },
    [1009] = { xp = 260, reward = { 5812 } },
    [1010] = { xp = 80 },
    [1011] = { xp = 240 },
    [1012] = { xp = 320, reward = { 5813 } },
    [1013] = { xp = 210, choice = { 6335, 4534 } },
    [1014] = { xp = 330, reward = { 6414 } },
    [1015] = { xp = 550 },
    [1016] = { xp = 200 },
    [1017] = { xp = 260, reward = { 5816 } },
    [1018] = { xp = 550 },
    [1019] = { xp = 550 },
    [1020] = { xp = 200 },
    [1021] = { xp = 260 },
    [1022] = { xp = 250 },
    [1023] = { xp = 130 },
    [1024] = { xp = 85 },
    [1025] = { xp = 200, reward = { { 4542, 10 }, { 1205, 10 } } },
    [1026] = { xp = 220 },
    [1027] = { xp = 230 },
    [1028] = { xp = 170, reward = { 5462 } },
    [1029] = { xp = 25 },
    [1030] = { xp = 170 },
    [1031] = { xp = 260, choice = { 5820, 11229 } },
    [1032] = { xp = 260 },
    [1033] = { xp = 180 },
    [1034] = { xp = 190 },
    [1035] = { xp = 310, choice = { 5814, 6722, 17047 } },
    [1036] = { xp = 65 },
    [1037] = { xp = 60 },
    [1038] = { xp = 60 },
    [1039] = { xp = 120 },
    [1040] = { xp = 60 },
    [1041] = { xp = 120 },
    [1042] = { xp = 25 },
    [1043] = { xp = 250 },
    [1044] = { xp = 310, choice = { 5817, 5818 } },
    [1045] = { xp = 250 },
    [1046] = { xp = 310, reward = { 1116 }, choice = { 5815, 17046 } },
    [1047] = { xp = 550 },
    [1048] = { xp = 525, choice = { 6802, 6803, 10711 } },
    [1049] = { xp = 360, choice = { 7747, 17508, 7749 } },
    [1050] = { xp = 360, reward = { 7746 } },
    [1051] = { xp = 330, reward = { 7751 }, choice = { 7750, 4643 } },
    [1052] = { xp = 160 },
    [1053] = { xp = 470, choice = { 6829, 6830, 6831, 11262 } },
    [1054] = { xp = 200, reward = { { 1970, 2 } } },
    [1055] = { xp = 25 },
    [1056] = { xp = 70 },
    [1057] = { xp = 220 },
    [1058] = { xp = 210, choice = { 6664, 6665 } },
    [1059] = { xp = 220, choice = { 6675, 6676 } },
    [1060] = { xp = 160 },
    [1061] = { xp = 30 },
    [1062] = { xp = 150 },
    [1063] = { xp = 70 },
    [1064] = { xp = 35 },
    [1065] = { xp = 140 },
    [1066] = { xp = 190 },
    [1067] = { xp = 140 },
    [1068] = { xp = 190 },
    [1069] = { xp = 200 },
    [1070] = { xp = 85 },
    [1071] = { xp = 170 },
    [1072] = { xp = 85 },
    [1073] = { xp = 170 },
    [1074] = { xp = 85 },
    [1075] = { xp = 85 },
    [1076] = { xp = 170 },
    [1077] = { xp = 85 },
    [1078] = { xp = 210, reward = { 6677 } },
    [1079] = { xp = 220 },
    [1080] = { xp = 220 },
    [1081] = { xp = 340, reward = { 6678 }, choice = { 7334, 7335, 7336 } },
    [1082] = { xp = 85 },
    [1083] = { xp = 210 },
    [1084] = { xp = 230 },
    [1085] = { xp = 15 },
    [1086] = { xp = 230 },
    [1087] = { xp = 150 },
    [1088] = { xp = 240 },
    [1089] = { xp = 300, reward = { 6669, 6670, 6671 } },
    [1090] = { xp = 220 },
    [1091] = { xp = 15 },
    [1092] = { xp = 130, reward = { 6666 } },
    [1093] = { xp = 170 },
    [1094] = { xp = 85 },
    [1095] = { xp = 110 },
    [1096] = { xp = 220, choice = { 6667, 6668 } },
    [1097] = { xp = 10 },
    [1098] = { xp = 200, reward = { 3324 } },
    [1100] = { xp = 140 },
    [1104] = { xp = 190 },
    [1105] = { xp = 250 },
    [1106] = { xp = 140 },
    [1107] = { xp = 350 },
    [1108] = { xp = 300 },
    [1110] = { xp = 250 },
    [1111] = { xp = 140 },
    [1112] = { xp = 140 },
    [1113] = { xp = 330 },
    [1114] = { xp = 70 },
    [1115] = { xp = 140 },
    [1116] = { xp = 350 },
    [1117] = { xp = 350 },
    [1118] = { xp = 90 },
    [1119] = { xp = 380 },
    [1120] = { xp = 35 },
    [1121] = { xp = 35 },
    [1122] = { xp = 190 },
    [1123] = { xp = 1400 },
    [1124] = { xp = 2800 },
    [1125] = { xp = 5650 },
    [1126] = { xp = 6000 },
    [1127] = { reward = { 5806 } },
    [1131] = { xp = 250 },
    [1132] = { xp = 80 },
    [1133] = { xp = 80 },
    [1134] = { xp = 170 },
    [1135] = { xp = 370, reward = { 6719 } },
    [1136] = { xp = 430, reward = { 6720 } },
    [1137] = { xp = 150, choice = { 6729, 6732 } },
    [1138] = { xp = 130, choice = { 15405, 15406 } },
    [1140] = { xp = 230 },
    [1141] = { xp = 125, reward = { 12225 } },
    [1143] = { xp = 250 },
    [1145] = { xp = 130 },
    [1146] = { xp = 200 },
    [1147] = { xp = 280 },
    [1148] = { xp = 280 },
    [1149] = { xp = 110 },
    [1150] = { xp = 250 },
    [1151] = { xp = 310 },
    [1152] = { xp = 120 },
    [1153] = { xp = 240, reward = { 6741 } },
    [1154] = { xp = 190 },
    [1159] = { xp = 120 },
    [1160] = { xp = 210 },
    [1164] = { xp = 280, choice = { 4443, 2032 } },
    [1166] = { xp = 450, reward = { 10702 } },
    [1167] = { xp = 55 },
    [1168] = { xp = 360, choice = { 9705, 9706 } },
    [1169] = { xp = 525, choice = { 9703, 9704 } },
    [1170] = { xp = 35 },
    [1171] = { xp = 35 },
    [1172] = { xp = 490, choice = { 10700, 10701 } },
    [1173] = { xp = 490, choice = { 10703, 10704 } },
    [1175] = { xp = 270 },
    [1176] = { xp = 190 },
    [1177] = { xp = 280, choice = { 9518, 9519 } },
    [1178] = { xp = 70 },
    [1179] = { xp = 250 },
    [1180] = { xp = 70 },
    [1181] = { xp = 30 },
    [1182] = { xp = 290 },
    [1183] = { xp = 70 },
    [1184] = { xp = 140, choice = { 6737, 6738 } },
    [1185] = { xp = 3000 },
    [1186] = { xp = 30 },
    [1187] = { xp = 330 },
    [1188] = { xp = 80 },
    [1189] = { xp = 80, choice = { 6726, 6727 } },
    [1190] = { xp = 170 },
    [1194] = { xp = 170 },
    [1195] = { xp = 260 },
    [1196] = { xp = 60 },
    [1197] = { xp = 240, choice = { 6739, 6740 } },
    [1198] = { xp = 240 },
    [1199] = { xp = 260, reward = { 6998, 7000 } },
    [1200] = { xp = 330, choice = { 7001, 7002 } },
    [1201] = { xp = 280 },
    [1202] = { xp = 280 },
    [1203] = { xp = 350, reward = { 9622, 5016 } },
    [1204] = { xp = 290 },
    [1205] = { xp = 390 },
    [1206] = { xp = 280 },
    [1218] = { xp = 140, reward = { { 6807, 20 } } },
    [1219] = { xp = 70 },
    [1220] = { xp = 280 },
    [1222] = { xp = 290, reward = { 3825 } },
    [1238] = { xp = 210 },
    [1239] = { xp = 210 },
    [1240] = { xp = 280 },
    [1241] = { xp = 25 },
    [1242] = { xp = 25 },
    [1243] = { xp = 25 },
    [1244] = { xp = 250 },
    [1245] = { xp = 25 },
    [1246] = { xp = 25 },
    [1247] = { xp = 25 },
    [1248] = { xp = 65 },
    [1249] = { xp = 130 },
    [1250] = { xp = 25 },
    [1251] = { xp = 70 },
    [1252] = { xp = 80 },
    [1253] = { xp = 70 },
    [1258] = { xp = 320, reward = { 6801 } },
    [1259] = { xp = 30 },
    [1260] = { xp = 70 },
    [1261] = { xp = 320 },
    [1262] = { xp = 320 },
    [1264] = { xp = 130 },
    [1265] = { xp = 25 },
    [1266] = { xp = 70 },
    [1267] = { xp = 430, reward = { 6757 } },
    [1268] = { xp = 140 },
    [1269] = { xp = 70 },
    [1270] = { xp = 290, reward = { 3825 } },
    [1271] = { reward = { 5951 } },
    [1273] = { xp = 360, choice = { 6797, 6798 } },
    [1274] = { xp = 25 },
    [1275] = { xp = 240, choice = { 7003, 7004 } },
    [1276] = { xp = 140 },
    [1282] = { xp = 25 },
    [1284] = { xp = 140 },
    [1285] = { xp = 30 },
    [1286] = { xp = 290 },
    [1287] = { xp = 290 },
    [1288] = { xp = 30 },
    [1289] = { xp = 29 },
    [1301] = { xp = 70 },
    [1302] = { xp = 70 },
    [1318] = { xp = 825, choice = { 18366, 18367, 18368, 18369 } },
    [1319] = { xp = 25 },
    [1320] = { xp = 140 },
    [1321] = { xp = 25 },
    [1322] = { xp = 290 },
    [1323] = { xp = 140 },
    [1324] = { xp = 220 },
    [1338] = { xp = 125 },
    [1339] = { xp = 55 },
    [1358] = { xp = 110, choice = { 10637, 10638 } },
    [1359] = { xp = 10 },
    [1361] = { xp = 65 },
    [1362] = { xp = 65 },
    [1363] = { xp = 35 },
    [1364] = { xp = 330, choice = { 10747, 10748 } },
    [1365] = { xp = 350 },
    [1366] = { xp = 375, choice = { 6780, 6784 } },
    [1367] = { xp = 65 },
    [1368] = { xp = 65 },
    [1369] = { xp = 270 },
    [1370] = { xp = 140, choice = { 3463, { 3464, 200 }, { 3465, 200 } } },
    [1371] = { xp = 210 },
    [1372] = { xp = 35 },
    [1373] = { xp = 290 },
    [1374] = { xp = 290 },
    [1375] = { xp = 290 },
    [1380] = { xp = 430, choice = { 6773, 6774 } },
    [1381] = { xp = 430, choice = { 6788, 6789 } },
    [1382] = { xp = 210 },
    [1383] = { xp = 430, choice = { 6832, 11265 } },
    [1384] = { xp = 260 },
    [1385] = { xp = 210 },
    [1386] = { xp = 260 },
    [1387] = { xp = 380, reward = { 6790 } },
    [1388] = { xp = 35 },
    [1389] = { xp = 280 },
    [1390] = { xp = 10 },
    [1391] = { xp = 260 },
    [1392] = { xp = 230 },
    [1393] = { xp = 290, reward = { 6828 } },
    [1394] = { xp = 420, choice = { 6804, 6806 } },
    [1395] = { xp = 290 },
    [1396] = { xp = 290 },
    [1398] = { xp = 350 },
    [1418] = { xp = 140 },
    [1419] = { xp = 320 },
    [1420] = { xp = 240 },
    [1421] = { xp = 280 },
    [1423] = { reward = { 6827 } },
    [1424] = { xp = 450 },
    [1425] = { xp = 260 },
    [1426] = { xp = 450 },
    [1427] = { xp = 360, choice = { 9680, 9678, 9679 } },
    [1428] = { xp = 390 },
    [1429] = { xp = 380 },
    [1430] = { xp = 380, reward = { { 9681, 10 }, 9682 } },
    [1431] = { xp = 60 },
    [1432] = { xp = 120 },
    [1433] = { xp = 25 },
    [1434] = { xp = 270 },
    [1435] = { xp = 270 },
    [1436] = { xp = 270, choice = { 6744, 6745 } },
    [1437] = { xp = 200 },
    [1438] = { xp = 270 },
    [1439] = { xp = 270 },
    [1440] = { xp = 330, choice = { 9687, 9698, 9699, 11884 } },
    [1442] = { reward = { 7083 } },
    [1444] = { xp = 380 },
    [1447] = { xp = 130 },
    [1448] = { xp = 360 },
    [1449] = { xp = 180 },
    [1450] = { xp = 90 },
    [1451] = { xp = 180 },
    [1452] = { xp = 360 },
    [1453] = { xp = 130 },
    [1454] = { xp = 300 },
    [1455] = { xp = 150 },
    [1456] = { xp = 300 },
    [1457] = { xp = 230, choice = { 6791, 6792 } },
    [1458] = { xp = 270 },
    [1459] = { xp = 280 },
    [1462] = { reward = { 6635 } },
    [1463] = { reward = { 6635 } },
    [1464] = { reward = { 6636 } },
    [1465] = { xp = 200 },
    [1466] = { xp = 320 },
    [1467] = { xp = 320, choice = { 6793, 6794 } },
    [1469] = { xp = 270 },
    [1470] = { xp = 190 },
    [1471] = { xp = 650 },
    [1472] = { xp = 15 },
    [1473] = { xp = 650 },
    [1474] = { xp = 160, reward = { 22243 } },
    [1476] = { xp = 160 },
    [1477] = { xp = 95 },
    [1478] = { xp = 200 },
    [1480] = { xp = 130 },
    [1481] = { xp = 270 },
    [1482] = { xp = 280 },
    [1483] = { xp = 40 },
    [1484] = { xp = 25 },
    [1485] = { xp = 350 },
    [1486] = { xp = 160, choice = { 6480, 918 } },
    [1487] = { xp = 210, choice = { 6476, 8071, 6481 } },
    [1488] = { xp = 390, choice = { 6746, 6747 } },
    [1489] = { xp = 30 },
    [1490] = { xp = 10 },
    [1491] = { xp = 140 },
    [1492] = { xp = 225 },
    [1498] = { xp = 650 },
    [1499] = { xp = 50, choice = { 4925, 5778 } },
    [1501] = { xp = 450 },
    [1502] = { xp = 200 },
    [1503] = { xp = 850, choice = { 7326, 7328, 7327, 7329 } },
    [1504] = { xp = 325 },
    [1505] = { xp = 100 },
    [1506] = { xp = 200 },
    [1507] = { xp = 15 },
    [1508] = { xp = 40 },
    [1509] = { xp = 40 },
    [1510] = { xp = 80 },
    [1511] = { xp = 160 },
    [1512] = { xp = 40 },
    [1513] = { xp = 120, reward = { 22243 } },
    [1515] = { xp = 120 },
    [1516] = { xp = 250 },
    [1517] = { xp = 250 },
    [1518] = { xp = 450, reward = { 5175 } },
    [1519] = { xp = 250 },
    [1520] = { xp = 200 },
    [1521] = { xp = 450, reward = { 5175 } },
    [1522] = { xp = 400 },
    [1523] = { xp = 400 },
    [1524] = { xp = 325 },
    [1525] = { xp = 225, reward = { 6636 } },
    [1526] = { xp = 196, reward = { 6654 } },
    [1527] = { xp = 196, reward = { 5176 } },
    [1528] = { xp = 80 },
    [1529] = { xp = 80 },
    [1530] = { xp = 45 },
    [1531] = { xp = 250, reward = { 5178 } },
    [1532] = { xp = 250, reward = { 5178 } },
    [1534] = { xp = 140 },
    [1535] = { xp = 85 },
    [1536] = { xp = 130 },
    [1559] = { reward = { 6672 } },
    [1560] = { xp = 600, choice = { 9638, 9642 } },
    [1578] = { xp = 225, reward = { 3609 } },
    [1579] = { xp = 113 },
    [1580] = { xp = 225, reward = { { 6811, 20 } } },
    [1581] = { xp = 700, reward = { { 2449, 6 }, { 785, 6 } } },
    [1582] = { xp = 140, reward = { 6710 } },
    [1598] = { xp = 350 },
    [1599] = { xp = 350 },
    [1618] = { xp = 120, reward = { 6735 } },
    [1638] = { xp = 100 },
    [1639] = { xp = 100 },
    [1640] = { xp = 200 },
    [1641] = { reward = { 6775 } },
    [1642] = { xp = 25 },
    [1643] = { xp = 113 },
    [1644] = { xp = 147 },
    [1645] = { reward = { 6916 } },
    [1646] = { xp = 25 },
    [1647] = { xp = 113 },
    [1648] = { xp = 147 },
    [1649] = { xp = 40 },
    [1650] = { xp = 190 },
    [1651] = { xp = 100 },
    [1652] = { xp = 260, reward = { 9607 } },
    [1653] = { xp = 85 },
    [1654] = { xp = 85 },
    [1655] = { reward = { 6993 } },
    [1665] = { xp = 400 },
    [1666] = { xp = 400 },
    [1667] = { xp = 850, choice = { 6979, 6983, 6980, 6985 } },
    [1678] = { xp = 550 },
    [1679] = { xp = 100 },
    [1680] = { xp = 50 },
    [1681] = { xp = 325 },
    [1682] = { xp = 650, choice = { 6978, 6982, 6981, 6984 } },
    [1683] = { xp = 850 },
    [1684] = { xp = 100 },
    [1685] = { xp = 400 },
    [1686] = { xp = 850 },
    [1688] = { xp = 650 },
    [1689] = { xp = 650 },
    [1690] = { xp = 360 },
    [1691] = { xp = 380 },
    [1692] = { xp = 400 },
    [1693] = { xp = 650, choice = { 6966, 6968, 6969, 6967 } },
    [1698] = { xp = 15 },
    [1699] = { xp = 130 },
    [1700] = { xp = 55 },
    [1701] = { xp = 230 },
    [1702] = { xp = 45, reward = { 6970 } },
    [1703] = { xp = 120 },
    [1704] = { xp = 55 },
    [1705] = { xp = 230 },
    [1706] = { xp = 310, reward = { 6971 } },
    [1707] = { xp = 280, reward = { 8484 } },
    [1708] = { xp = 180 },
    [1709] = { xp = 310, reward = { 6974 } },
    [1710] = { xp = 190 },
    [1711] = { xp = 310, reward = { 6973 } },
    [1712] = { xp = 240 },
    [1713] = { xp = 240 },
    [1714] = { reward = { 6851 } },
    [1715] = { xp = 400 },
    [1716] = { xp = 80 },
    [1717] = { xp = 40 },
    [1718] = { xp = 60 },
    [1719] = { xp = 250 },
    [1738] = { xp = 160 },
    [1739] = { xp = 120, reward = { 22243 } },
    [1740] = { xp = 260, choice = { 6898, 15109 } },
    [1758] = { xp = 60 },
    [1778] = { xp = 41 },
    [1780] = { xp = 41 },
    [1782] = { xp = 340, reward = { 6972 } },
    [1783] = { xp = 115 },
    [1784] = { xp = 115 },
    [1785] = { xp = 196 },
    [1786] = { xp = 115 },
    [1787] = { xp = 115 },
    [1788] = { xp = 196 },
    [1789] = { reward = { 6866 } },
    [1790] = { reward = { 6866 } },
    [1791] = { xp = 25 },
    [1792] = { xp = 390, choice = { 6975, 6977, 6976 } },
    [1793] = { reward = { 6776 } },
    [1794] = { reward = { 6776 } },
    [1795] = { xp = 250, reward = { 22244 } },
    [1796] = { xp = 250 },
    [1798] = { xp = 60 },
    [1799] = { xp = 320 },
    [1801] = { xp = 60 },
    [1802] = { xp = 250 },
    [1803] = { xp = 60 },
    [1804] = { xp = 250 },
    [1805] = { xp = 250 },
    [1806] = { xp = 220, reward = { 6953 } },
    [1818] = { xp = 100 },
    [1819] = { xp = 850 },
    [1820] = { xp = 200 },
    [1821] = { xp = 325 },
    [1822] = { xp = 450, choice = { 7115, 7117, 7116, 7118 } },
    [1823] = { xp = 15 },
    [1824] = { xp = 160, reward = { 7120 } },
    [1825] = { xp = 80 },
    [1838] = { xp = 370 },
    [1839] = { xp = 120 },
    [1840] = { xp = 120 },
    [1841] = { xp = 120 },
    [1842] = { xp = 120 },
    [1843] = { xp = 190, reward = { 7129 } },
    [1844] = { xp = 120 },
    [1845] = { xp = 190, reward = { 7130 } },
    [1846] = { xp = 120 },
    [1847] = { xp = 190, reward = { 7132 } },
    [1848] = { xp = 310, reward = { 7133 } },
    [1858] = { xp = 74, reward = { 7298 } },
    [1859] = { xp = 200 },
    [1860] = { xp = 400 },
    [1861] = { xp = 850, choice = { 7508, 9513 } },
    [1878] = { reward = { 8484 } },
    [1879] = { xp = 100 },
    [1880] = { xp = 850, choice = { 7507, 9514 } },
    [1881] = { xp = 100 },
    [1882] = { xp = 850, choice = { 7507, 9514 } },
    [1883] = { xp = 100 },
    [1884] = { xp = 850, choice = { 7508, 9513 } },
    [1885] = { xp = 200 },
    [1886] = { xp = 115 },
    [1898] = { xp = 41 },
    [1899] = { xp = 41 },
    [1918] = { xp = 55 },
    [1919] = { xp = 10 },
    [1920] = { xp = 120 },
    [1921] = { xp = 80 },
    [1938] = { xp = 230 },
    [1939] = { xp = 110 },
    [1940] = { xp = 160 },
    [1941] = { xp = 110, reward = { 7509 } },
    [1942] = { xp = 210, choice = { 7511, 9516 } },
    [1943] = { xp = 20 },
    [1944] = { xp = 210 },
    [1945] = { xp = 160 },
    [1946] = { xp = 210, choice = { 7512, 9515 } },
    [1947] = { xp = 30 },
    [1948] = { xp = 320 },
    [1949] = { xp = 150 },
    [1950] = { xp = 190 },
    [1951] = { xp = 320 },
    [1952] = { xp = 320, choice = { 7514, 11263, 7513 } },
    [1953] = { xp = 30 },
    [1954] = { xp = 240 },
    [1955] = { xp = 240 },
    [1956] = { xp = 390 },
    [1957] = { xp = 240 },
    [1958] = { xp = 320, choice = { 7515, 9517 } },
    [1959] = { xp = 10 },
    [1960] = { xp = 120 },
    [1961] = { xp = 80 },
    [1962] = { xp = 110, reward = { 7510 } },
    [1963] = { xp = 115 },
    [1978] = { xp = 147, reward = { 7298 } },
    [1998] = { xp = 90 },
    [1999] = { xp = 160 },
    [2038] = { xp = 110, reward = { 12522 } },
    [2039] = { xp = 25 },
    [2040] = { xp = 160, choice = { 7606, 7607 } },
    [2041] = { xp = 25 },
    [2078] = { xp = 120, reward = { { 5996, 5 } } },
    [2098] = { xp = 160 },
    [2118] = { xp = 125 },
    [2138] = { xp = 120 },
    [2139] = { xp = 140, choice = { 7738, 7739 } },
    [2158] = { xp = 100, choice = { { 4656, 5 }, { 159, 5 } } },
    [2159] = { xp = 100, choice = { { 2070, 5 }, { 159, 5 } } },
    [2160] = { xp = 100, choice = { { 117, 5 }, { 159, 5 } } },
    [2161] = { xp = 100, choice = { { 4540, 5 }, { 159, 5 } } },
    [2178] = { xp = 225, reward = { 5486, { 5477, 5 } } },
    [2203] = { xp = 380 },
    [2205] = { xp = 200 },
    [2206] = { xp = 850, reward = { 7298 } },
    [2218] = { xp = 400 },
    [2238] = { xp = 850 },
    [2239] = { xp = 850, reward = { 7298 } },
    [2241] = { xp = 400 },
    [2242] = { xp = 850, reward = { 7298 } },
    [2258] = { xp = 300 },
    [2259] = { xp = 10 },
    [2260] = { xp = 60 },
    [2281] = { xp = 10 },
    [2282] = { xp = 160, reward = { 7907 } },
    [2298] = { xp = 10 },
    [2299] = { xp = 10 },
    [2300] = { xp = 10 },
    [2358] = { xp = 180, reward = { { 7676, 10 } } },
    [2359] = { xp = 200, reward = { 18160 } },
    [2360] = { xp = 40 },
    [2378] = { xp = 10 },
    [2380] = { xp = 10 },
    [2381] = { xp = 140, reward = { { 7676, 10 } } },
    [2382] = { xp = 10 },
    [2383] = { xp = 50 },
    [2399] = { xp = 100, reward = { { 5205, 5 } } },
    [2438] = { xp = 400 },
    [2439] = { xp = 40, reward = { 9587 }, choice = { { 3928, 5 }, { 6149, 5 } } },
    [2440] = { xp = 40, reward = { 9587 }, choice = { { 3928, 5 }, { 6149, 5 } } },
    [2458] = { xp = 120, reward = { 8066 } },
    [2459] = { xp = 900 },
    [2460] = { xp = 15 },
    [2478] = { xp = 200, reward = { 18160 } },
    [2479] = { xp = 110 },
    [2480] = { xp = 15, reward = { 8095 } },
    [2498] = { xp = 100 },
    [2499] = { xp = 1000, choice = { 5458, 5589 } },
    [2500] = { xp = 300 },
    [2501] = { xp = 380 },
    [2518] = { xp = 300 },
    [2519] = { xp = 100 },
    [2520] = { xp = 225, choice = { 9600, 9601 } },
    [2521] = { xp = 8450, reward = { 10752 } },
    [2522] = { reward = { 10752 } },
    [2541] = { xp = 700 },
    [2561] = { xp = 1100, choice = { 9598, 18957 } },
    [2581] = { xp = 470, reward = { 8410 } },
    [2582] = { reward = { 8410 } },
    [2583] = { xp = 470, reward = { 8411 } },
    [2584] = { reward = { 8411 } },
    [2585] = { xp = 470, reward = { 8412 } },
    [2586] = { reward = { 8412 } },
    [2601] = { xp = 470, reward = { 8423 } },
    [2602] = { reward = { 8423 } },
    [2603] = { xp = 470, reward = { 8424 } },
    [2604] = { reward = { 8424 } },
    [2605] = { xp = 460 },
    [2606] = { xp = 45 },
    [2608] = { xp = 15 },
    [2609] = { xp = 120, reward = { 8432 } },
    [2621] = { xp = 120 },
    [2622] = { xp = 120 },
    [2623] = { xp = 5650 },
    [2641] = { xp = 460 },
    [2661] = { xp = 45 },
    [2662] = { reward = { { 8529, 5 } } },
    [2681] = { xp = 7550 },
    [2701] = { xp = 6000, reward = { 10659 } },
    [2702] = { xp = 3000 },
    [2721] = { xp = 6200 },
    [2741] = { xp = 420, reward = { 8647 } },
    [2742] = { xp = 420 },
    [2743] = { xp = 3300 },
    [2744] = { xp = 6600 },
    [2745] = { xp = 25 },
    [2746] = { xp = 65 },
    [2747] = { reward = { 9541 } },
    [2748] = { reward = { 9540 } },
    [2749] = { reward = { 9539 } },
    [2751] = { xp = 260, reward = { 7979 } },
    [2752] = { xp = 260, reward = { 7978 } },
    [2753] = { xp = 280, reward = { 7981 } },
    [2754] = { xp = 280, reward = { 7980 } },
    [2755] = { xp = 30, reward = { 7982 } },
    [2756] = { xp = 320, reward = { 7994 } },
    [2757] = { xp = 160 },
    [2758] = { xp = 320, reward = { 9367 } },
    [2759] = { xp = 160 },
    [2760] = { xp = 320 },
    [2761] = { xp = 390, reward = { 7983 } },
    [2762] = { xp = 390, reward = { 7984 } },
    [2763] = { xp = 390, reward = { 7985 } },
    [2764] = { xp = 290 },
    [2765] = { xp = 390, reward = { 8703 } },
    [2766] = { xp = 390 },
    [2767] = { xp = 490, choice = { 9647, 9648 } },
    [2768] = { xp = 625, choice = { 9533, 9534 } },
    [2769] = { xp = 40 },
    [2770] = { xp = 700, reward = { 11122 } },
    [2771] = { xp = 390 },
    [2772] = { xp = 390 },
    [2773] = { xp = 390 },
    [2781] = { xp = 500 },
    [2782] = { xp = 210 },
    [2783] = { xp = 4500 },
    [2784] = { xp = 45 },
    [2801] = { xp = 600 },
    [2821] = { xp = 410, choice = { 9630, 9631 } },
    [2822] = { xp = 410, choice = { 9633, 9632 } },
    [2841] = { xp = 280, choice = { 9623, 9624, 9625 } },
    [2842] = { xp = 25 },
    [2843] = { reward = { 9173 } },
    [2844] = { xp = 340 },
    [2845] = { xp = 460, choice = { 9656, 9657 } },
    [2846] = { xp = 600, reward = { 9527, 9531 } },
    [2847] = { xp = 200 },
    [2848] = { xp = 290, reward = { 8403 } },
    [2849] = { xp = 290, reward = { 8404 } },
    [2850] = { xp = 290, reward = { 8405 } },
    [2851] = { xp = 290, reward = { 8406 } },
    [2852] = { xp = 290, reward = { 8407 } },
    [2853] = { xp = 390, reward = { 8408 } },
    [2854] = { xp = 200 },
    [2855] = { xp = 290, reward = { 8403 } },
    [2856] = { xp = 290, reward = { 8404 } },
    [2857] = { xp = 290, reward = { 8405 } },
    [2858] = { xp = 290, reward = { 8406 } },
    [2859] = { xp = 290, reward = { 8407 } },
    [2860] = { xp = 390, reward = { 8408 } },
    [2861] = { xp = 40 },
    [2862] = { xp = 260 },
    [2863] = { xp = 270 },
    [2864] = { xp = 40 },
    [2865] = { xp = 390 },
    [2866] = { xp = 270 },
    [2867] = { xp = 180 },
    [2869] = { xp = 270 },
    [2870] = { xp = 290 },
    [2871] = { xp = 390, choice = { 9663, 9664 } },
    [2872] = { xp = 40 },
    [2873] = { xp = 390 },
    [2874] = { xp = 390, choice = { 9636, 9637 } },
    [2875] = { xp = 390 },
    [2876] = { xp = 490 },
    [2877] = { xp = 440 },
    [2879] = { xp = 470, reward = { 9307 } },
    [2880] = { xp = 390 },
    [2902] = { xp = 180 },
    [2903] = { xp = 360, choice = { 9661, 9662 } },
    [2904] = { xp = 250, choice = { 9535, 9536 } },
    [2922] = { xp = 270 },
    [2923] = { xp = 20 },
    [2924] = { xp = 310 },
    [2925] = { xp = 25 },
    [2926] = { xp = 220 },
    [2927] = { xp = 20 },
    [2928] = { xp = 250, choice = { 9608, 9609 } },
    [2929] = { xp = 280, choice = { 9623, 9624, 9625 } },
    [2930] = { xp = 370, reward = { 9605, 9604 } },
    [2931] = { xp = 25 },
    [2932] = { xp = 350 },
    [2933] = { xp = 360 },
    [2934] = { xp = 390 },
    [2935] = { xp = 290 },
    [2936] = { xp = 490 },
    [2937] = { xp = 8450 },
    [2938] = { xp = 8450, choice = { 9649, 9650, 10686 } },
    [2939] = { xp = 40 },
    [2940] = { xp = 40 },
    [2941] = { xp = 110 },
    [2942] = { xp = 470, choice = { 9654, 9655 } },
    [2943] = { xp = 330 },
    [2944] = { xp = 440 },
    [2946] = { xp = 470 },
    [2947] = { xp = 270 },
    [2948] = { xp = 275, reward = { 9538 } },
    [2949] = { xp = 270 },
    [2950] = { xp = 275, reward = { 9588 } },
    [2952] = { xp = 250, reward = { 9363 } },
    [2953] = { reward = { 9363 } },
    [2954] = { xp = 470 },
    [2962] = { xp = 250 },
    [2963] = { xp = 45 },
    [2964] = { xp = 470 },
    [2965] = { xp = 45 },
    [2966] = { xp = 470 },
    [2967] = { xp = 45 },
    [2968] = { xp = 470 },
    [2969] = { xp = 320 },
    [2970] = { xp = 320 },
    [2972] = { xp = 525, choice = { 10705, 10706 } },
    [2973] = { xp = 390 },
    [2974] = { xp = 390 },
    [2975] = { xp = 270 },
    [2976] = { xp = 490, choice = { 11858, 11859 } },
    [2977] = { xp = 45 },
    [2978] = { xp = 180 },
    [2979] = { xp = 410 },
    [2980] = { xp = 380 },
    [2981] = { xp = 90 },
    [2982] = { xp = 380 },
    [2983] = { xp = 400 },
    [2984] = { xp = 400 },
    [2985] = { xp = 80 },
    [2986] = { xp = 80 },
    [2987] = { xp = 360, choice = { 9658, 9660 } },
    [2988] = { xp = 390 },
    [2989] = { xp = 440 },
    [2990] = { xp = 210 },
    [2991] = { xp = 525 },
    [2992] = { xp = 110 },
    [2993] = { xp = 210 },
    [2994] = { xp = 1450, choice = { 9651, 9652 } },
    [2995] = { xp = 320 },
    [2996] = { xp = 60 },
    [2997] = { xp = 25 },
    [2998] = { xp = 50 },
    [2999] = { xp = 25 },
    [3000] = { xp = 50 },
    [3001] = { xp = 60 },
    [3002] = { xp = 210 },
    [3022] = { xp = 210 },
    [3042] = { xp = 390 },
    [3062] = { xp = 600, choice = { 9665, 9666 } },
    [3063] = { xp = 360 },
    [3065] = { xp = 50 },
    [3082] = { xp = 50 },
    [3083] = { xp = 50 },
    [3084] = { xp = 50 },
    [3085] = { xp = 50 },
    [3086] = { xp = 50 },
    [3087] = { xp = 50 },
    [3088] = { xp = 50 },
    [3089] = { xp = 50 },
    [3090] = { xp = 50 },
    [3091] = { xp = 50 },
    [3092] = { xp = 50 },
    [3093] = { xp = 50 },
    [3094] = { xp = 50 },
    [3095] = { xp = 50 },
    [3096] = { xp = 50 },
    [3097] = { xp = 50 },
    [3098] = { xp = 50 },
    [3099] = { xp = 50 },
    [3100] = { xp = 50 },
    [3101] = { xp = 50 },
    [3102] = { xp = 50 },
    [3103] = { xp = 50 },
    [3104] = { xp = 50 },
    [3105] = { xp = 50 },
    [3106] = { xp = 50 },
    [3107] = { xp = 50 },
    [3108] = { xp = 50 },
    [3109] = { xp = 50 },
    [3110] = { xp = 50 },
    [3111] = { xp = 50 },
    [3112] = { xp = 50 },
    [3113] = { xp = 50 },
    [3114] = { xp = 50 },
    [3115] = { xp = 50 },
    [3116] = { xp = 50 },
    [3117] = { xp = 50 },
    [3118] = { xp = 50 },
    [3119] = { xp = 50 },
    [3120] = { xp = 50 },
    [3121] = { xp = 200 },
    [3122] = { xp = 95 },
    [3123] = { xp = 420 },
    [3124] = { xp = 420 },
    [3125] = { xp = 390 },
    [3126] = { xp = 470 },
    [3127] = { xp = 470 },
    [3128] = { xp = 470 },
    [3129] = { xp = 470, choice = { 9684, 9686, 9683, 10652 } },
    [3130] = { xp = 35 },
    [3141] = { xp = 600 },
    [3161] = { xp = 440, choice = { 10827, 10826 } },
    [3181] = { xp = 550 },
    [3182] = { xp = 440 },
    [3201] = { xp = 440, reward = { 5396 } },
    [3221] = { xp = 25 },
    [3261] = { xp = 15 },
    [3281] = { xp = 140, choice = { 11853, 2694 } },
    [3301] = { xp = 110, choice = { 10820, 10821 } },
    [3321] = { xp = 700, reward = { 10418 } },
    [3341] = { xp = 430, reward = { 10823, 10824 } },
    [3362] = { xp = 470 },
    [3366] = { xp = 260 },
    [3367] = { xp = 440 },
    [3368] = { xp = 440 },
    [3369] = { xp = 200, choice = { 10657, 10658 } },
    [3370] = { xp = 200, choice = { 10657, 10658 } },
    [3371] = { xp = 5650 },
    [3372] = { xp = 2050 },
    [3374] = { xp = 550 },
    [3377] = { xp = 45 },
    [3378] = { xp = 600, choice = { 10745, 10746 } },
    [3379] = { xp = 470, reward = { 10461 } },
    [3381] = { xp = 220 },
    [3385] = { xp = 470, reward = { 10462, 10479 } },
    [3402] = { xp = 470, reward = { 10463 } },
    [3441] = { xp = 45 },
    [3442] = { xp = 440 },
    [3443] = { xp = 440 },
    [3444] = { xp = 975 },
    [3445] = { xp = 725 },
    [3448] = { xp = 200 },
    [3449] = { xp = 1000 },
    [3450] = { xp = 200 },
    [3451] = { xp = 200, reward = { 10444 } },
    [3452] = { xp = 470 },
    [3453] = { xp = 45 },
    [3454] = { xp = 470, reward = { 10515 } },
    [3461] = { xp = 3050, choice = { 10707, 10708 } },
    [3462] = { xp = 45 },
    [3463] = { xp = 3050, choice = { 10742, 10743, 10744 } },
    [3481] = { xp = 45, reward = { 10569 } },
    [3482] = { xp = 25 },
    [3483] = { reward = { 10444 } },
    [3501] = { xp = 5650, reward = { 12122 } },
    [3502] = { reward = { 12122 } },
    [3504] = { xp = 1600 },
    [3505] = { xp = 2350 },
    [3506] = { xp = 4350 },
    [3507] = { xp = 7300, choice = { 10709, 11120 } },
    [3508] = { xp = 3100 },
    [3509] = { xp = 6200 },
    [3510] = { xp = 6200 },
    [3511] = { xp = 3100 },
    [3512] = { xp = 4200 },
    [3513] = { xp = 260 },
    [3514] = { xp = 300, choice = { 10653, 10654 } },
    [3517] = { xp = 2050 },
    [3518] = { xp = 1000 },
    [3520] = { xp = 380 },
    [3523] = { xp = 30 },
    [3524] = { xp = 115 },
    [3525] = { xp = 430, reward = { 10710 } },
    [3526] = { xp = 40 },
    [3527] = { xp = 525 },
    [3541] = { xp = 1000 },
    [3542] = { xp = 1000 },
    [3561] = { xp = 1000 },
    [3562] = { xp = 1500 },
    [3563] = { xp = 1500 },
    [3564] = { xp = 1500 },
    [3565] = { xp = 1500 },
    [3566] = { xp = 3050, choice = { 10740, 10741, 10739 } },
    [3568] = { xp = 1000 },
    [3569] = { xp = 200 },
    [3570] = { xp = 2050 },
    [3601] = { xp = 3950, reward = { { 10830, 3 } } },
    [3602] = { xp = 7750 },
    [3621] = { xp = 4650 },
    [3625] = { xp = 625, choice = { 10697, 10698, 10696 } },
    [3626] = { xp = 1550 },
    [3627] = { xp = 8300 },
    [3628] = { xp = 9950, reward = { 10778, 10779, 10959 } },
    [3629] = { xp = 40 },
    [3630] = { xp = 40 },
    [3631] = { xp = 30 },
    [3632] = { xp = 40 },
    [3633] = { xp = 40 },
    [3634] = { xp = 40 },
    [3635] = { xp = 40 },
    [3636] = { xp = 430, reward = { 10823, 10824 } },
    [3637] = { xp = 40 },
    [3638] = { xp = 40 },
    [3639] = { xp = 320, reward = { 10791 } },
    [3640] = { xp = 40 },
    [3641] = { xp = 320, reward = { 10790 } },
    [3642] = { xp = 40 },
    [3643] = { xp = 320, reward = { 10790 } },
    [3644] = { reward = { 10791 } },
    [3645] = { reward = { 10790 } },
    [3646] = { reward = { 10791 } },
    [3647] = { reward = { 10790 } },
    [3681] = { xp = 50 },
    [3701] = { xp = 4350, reward = { 12102 } },
    [3702] = { xp = 430 },
    [3741] = { xp = 140 },
    [3761] = { xp = 470 },
    [3762] = { xp = 45 },
    [3763] = { xp = 45 },
    [3764] = { xp = 470 },
    [3765] = { xp = 150 },
    [3781] = { xp = 45, reward = { { 11022, 20 } } },
    [3782] = { xp = 45, reward = { { 11022, 20 } } },
    [3783] = { xp = 4350 },
    [3784] = { xp = 45 },
    [3785] = { xp = 470, reward = { 11887 } },
    [3786] = { xp = 470, reward = { 11887 } },
    [3787] = { xp = 120 },
    [3789] = { xp = 45 },
    [3790] = { xp = 45 },
    [3801] = { xp = 200 },
    [3802] = { xp = 2050, reward = { 11000 } },
    [3803] = { reward = { 11887 } },
    [3804] = { reward = { 11887 } },
    [3821] = { xp = 2050 },
    [3822] = { xp = 3150, reward = { 11869 } },
    [3823] = { xp = 2050 },
    [3824] = { xp = 3150 },
    [3825] = { xp = 3150, choice = { 11867, 11868 } },
    [3841] = { xp = 110 },
    [3842] = { xp = 210 },
    [3843] = { xp = 420 },
    [3844] = { xp = 500 },
    [3845] = { xp = 2050 },
    [3881] = { xp = 3150 },
    [3882] = { xp = 975, choice = { 11908, 11909 } },
    [3883] = { xp = 2050 },
    [3884] = { xp = 360 },
    [3906] = { xp = 2050 },
    [3907] = { xp = 7300, choice = { 12113, 12114, 12112, 12115 } },
    [3908] = { xp = 2050 },
    [3909] = { xp = 2050 },
    [3912] = { xp = 2050 },
    [3913] = { xp = 1000 },
    [3914] = { xp = 2050 },
    [3921] = { xp = 63 },
    [3922] = { xp = 110 },
    [3923] = { xp = 35 },
    [3924] = { xp = 180, choice = { 11855, 11854 } },
    [3941] = { xp = 500 },
    [3942] = { xp = 4350 },
    [3961] = { xp = 2150 },
    [3962] = { xp = 7300, reward = { 11905 }, choice = { 11902, 11904 } },
    [3981] = { xp = 2050 },
    [3982] = { xp = 4350 },
    [4001] = { xp = 5450 },
    [4002] = { xp = 430 },
    [4003] = { xp = 8050 },
    [4004] = { xp = 9950, choice = { 12544, 12545 } },
    [4005] = { xp = 4350 },
    [4021] = { xp = 200 },
    [4022] = { xp = 4350 },
    [4023] = { xp = 4350 },
    [4024] = { xp = 6200, choice = { 12066, 12082, 12083 } },
    [4041] = { reward = { { 11243, 3 } } },
    [4061] = { xp = 4350 },
    [4062] = { xp = 1100 },
    [4063] = { xp = 6200, choice = { 12109, 12110, 12108, 12111 } },
    [4081] = { xp = 2050 },
    [4082] = { xp = 4350 },
    [4083] = { xp = 5650 },
    [4084] = { xp = 4350 },
    [4101] = { xp = 5650 },
    [4102] = { xp = 5650 },
    [4103] = { reward = { { 11516, 2 } } },
    [4104] = { reward = { { 11516, 2 } } },
    [4105] = { reward = { { 11516, 2 } } },
    [4106] = { reward = { { 11516, 2 } } },
    [4107] = { reward = { { 11516, 2 } } },
    [4108] = { reward = { { 11516, 2 } } },
    [4109] = { reward = { { 11516, 2 } } },
    [4110] = { reward = { { 11516, 2 } } },
    [4111] = { reward = { { 11516, 2 } } },
    [4112] = { reward = { { 11516, 2 } } },
    [4120] = { xp = 2050 },
    [4121] = { xp = 7750 },
    [4122] = { xp = 6200 },
    [4123] = { xp = 5650 },
    [4124] = { xp = 35 },
    [4125] = { xp = 270 },
    [4126] = { xp = 7050, reward = { { 12003, 10 } }, choice = { 11964, 12000 } },
    [4127] = { xp = 35 },
    [4128] = { xp = 550 },
    [4129] = { xp = 35 },
    [4130] = { xp = 35 },
    [4131] = { xp = 280 },
    [4132] = { xp = 7750, reward = { 12059 } },
    [4133] = { xp = 550 },
    [4134] = { xp = 5650, reward = { { 3928, 5 }, { 6149, 5 } }, choice = { 11964, 12000 } },
    [4135] = { xp = 310 },
    [4136] = { xp = 1600, choice = { 11865, 11963, 12049 } },
    [4141] = { xp = 2050 },
    [4142] = { xp = 1500 },
    [4144] = { xp = 2350 },
    [4145] = { xp = 2050 },
    [4146] = { xp = 2050 },
    [4147] = { xp = 1000 },
    [4148] = { xp = 2350, reward = { 11320 } },
    [4161] = { xp = 650, reward = { 5482, { 5472, 3 } } },
    [4181] = { xp = 40 },
    [4182] = { xp = 4350 },
    [4183] = { xp = 3300 },
    [4184] = { xp = 3300 },
    [4185] = { xp = 430 },
    [4186] = { xp = 4350 },
    [4201] = { xp = 4350, choice = { 11962, 11866 } },
    [4223] = { xp = 430 },
    [4224] = { xp = 430 },
    [4241] = { xp = 4350 },
    [4242] = { xp = 4350, choice = { 12018, 12021, 12041 } },
    [4243] = { xp = 1600 },
    [4244] = { xp = 2350 },
    [4245] = { xp = 3950 },
    [4261] = { xp = 7300, choice = { 11873, 11874 } },
    [4262] = { xp = 2050 },
    [4263] = { xp = 5800, choice = { 12113, 12114, 12112, 12115 } },
    [4264] = { xp = 6200 },
    [4265] = { xp = 410 },
    [4266] = { xp = 600, choice = { 11856, 11857 } },
    [4267] = { xp = 40 },
    [4281] = { xp = 280 },
    [4282] = { xp = 6200 },
    [4283] = { xp = 5800 },
    [4284] = { xp = 3150 },
    [4285] = { xp = 2350 },
    [4286] = { xp = 5800, reward = { 11883 } },
    [4287] = { xp = 2350 },
    [4288] = { xp = 2350 },
    [4289] = { xp = 5650 },
    [4290] = { xp = 3150 },
    [4291] = { xp = 3150 },
    [4292] = { xp = 7300, choice = { 11876, 11882 } },
    [4293] = { xp = 2050 },
    [4294] = { xp = 5800 },
    [4296] = { xp = 240 },
    [4297] = { xp = 420 },
    [4298] = { xp = 45, reward = { 11474 } },
    [4300] = { xp = 2050, choice = { 11862, 11863, 11864 } },
    [4301] = { xp = 5650, choice = { 11906, 11907 } },
    [4321] = { xp = 320, reward = { 11482 } },
    [4322] = { xp = 7750, reward = { 12065 }, choice = { 12061, 12062 } },
    [4341] = { xp = 6400 },
    [4342] = { xp = 1600 },
    [4361] = { xp = 6400 },
    [4362] = { xp = 8050 },
    [4363] = { xp = 9650, choice = { 12548, 12543 } },
    [4381] = { reward = { { 11562, 6 } } },
    [4382] = { reward = { { 11563, 6 } } },
    [4383] = { reward = { { 11564, 6 } } },
    [4384] = { reward = { { 11565, 6 } } },
    [4385] = { reward = { { 11566, 6 } } },
    [4386] = { reward = { { 11567, 6 } } },
    [4421] = { xp = 4350 },
    [4441] = { xp = 4350 },
    [4442] = { xp = 4350, reward = { 11445 } },
    [4449] = { xp = 390 },
    [4450] = { xp = 500, choice = { 11860, 11861 } },
    [4451] = { xp = 525 },
    [4463] = { reward = { 11622 } },
    [4481] = { reward = { 11642 } },
    [4482] = { reward = { 11643 } },
    [4483] = { reward = { 11644 } },
    [4484] = { choice = { 11647, 11648, 11649, 11645, 11646 } },
    [4485] = { xp = 30 },
    [4486] = { xp = 30 },
    [4487] = { xp = 30 },
    [4488] = { xp = 30 },
    [4489] = { xp = 30 },
    [4490] = { xp = 30 },
    [4491] = { xp = 5650, choice = { 11910, 11911, 11913 } },
    [4492] = { xp = 2800 },
    [4493] = { xp = 320 },
    [4494] = { xp = 320 },
    [4496] = { xp = 3150 },
    [4501] = { xp = 5650, choice = { 11918, 11919 } },
    [4502] = { xp = 5650 },
    [4503] = { xp = 975, choice = { 11915, 11916, 11917 } },
    [4504] = { xp = 4350 },
    [4505] = { xp = 4350 },
    [4506] = { xp = 4350 },
    [4507] = { xp = 4350 },
    [4508] = { xp = 430 },
    [4509] = { xp = 430 },
    [4510] = { xp = 6500, choice = { 11870, 11871, 11872 } },
    [4511] = { xp = 6500, choice = { 11870, 11871, 11872 } },
    [4512] = { xp = 2550 },
    [4513] = { xp = 5450, choice = { 12050, 12051 } },
    [4521] = { xp = 5800 },
    [4542] = { xp = 50 },
    [4561] = { reward = { 15102 } },
    [4581] = { xp = 60 },
    [4603] = { reward = { 9363 } },
    [4604] = { reward = { 9363 } },
    [4605] = { xp = 250, reward = { 9363 } },
    [4606] = { xp = 250, reward = { 9363 } },
    [4621] = { xp = 995, reward = { 12185 } },
    [4642] = { xp = 7050, choice = { 15702, 15703 } },
    [4661] = { reward = { 15103 } },
    [4681] = { xp = 125, choice = { 15398, 15399, 15400 } },
    [4701] = { xp = 6400, choice = { 15824, 15825, 15827 } },
    [4721] = { xp = 6400 },
    [4722] = { xp = 74 },
    [4723] = { xp = 74 },
    [4724] = { xp = 6400, choice = { 15824, 15825, 15827 } },
    [4725] = { xp = 55 },
    [4726] = { xp = 2050 },
    [4727] = { xp = 55 },
    [4728] = { xp = 63 },
    [4729] = { xp = 6400, reward = { 12264 } },
    [4730] = { xp = 60 },
    [4731] = { xp = 75 },
    [4732] = { xp = 75 },
    [4733] = { xp = 75 },
    [4734] = { xp = 8300, reward = { 12144 } },
    [4735] = { xp = 9950 },
    [4736] = { xp = 65 },
    [4737] = { xp = 65 },
    [4738] = { xp = 65 },
    [4739] = { xp = 65 },
    [4740] = { xp = 170, choice = { 5315, 15403, 15404 } },
    [4741] = { xp = 6200 },
    [4742] = { xp = 8300 },
    [4743] = { xp = 9950, reward = { 12344 } },
    [4761] = { xp = 10 },
    [4762] = { xp = 80 },
    [4763] = { xp = 170, choice = { 15204, 15202, 15203 } },
    [4764] = { xp = 1650 },
    [4765] = { xp = 6600, choice = { 15861, 15860 } },
    [4766] = { xp = 650 },
    [4767] = { xp = 180, reward = { { 4265, 2 } } },
    [4768] = { xp = 8300, choice = { 15861, 15860 } },
    [4769] = { xp = 650 },
    [4770] = { xp = 240 },
    [4771] = { xp = 9950, choice = { 15853, 15854 } },
    [4781] = { xp = 200 },
    [4782] = { xp = 140 },
    [4783] = { xp = 290 },
    [4784] = { xp = 210 },
    [4785] = { reward = { 12293 } },
    [4786] = { xp = 360, reward = { 6900 } },
    [4787] = { xp = 600 },
    [4788] = { xp = 7750 },
    [4801] = { reward = { { 12450, 3 } } },
    [4802] = { reward = { { 12451, 3 } } },
    [4803] = { reward = { { 12455, 3 } } },
    [4804] = { reward = { { 12457, 3 } } },
    [4805] = { reward = { { 12459, 3 } } },
    [4806] = { reward = { { 12460, 3 } } },
    [4807] = { reward = { { 12458, 3 } } },
    [4808] = { xp = 2150 },
    [4809] = { xp = 4350 },
    [4810] = { xp = 2150, choice = { 15862, 15863 } },
    [4811] = { xp = 63 },
    [4812] = { xp = 63 },
    [4813] = { xp = 125, choice = { 15335, 15396, 15397 } },
    [4821] = { xp = 210 },
    [4841] = { xp = 200 },
    [4842] = { xp = 5800, reward = { 15789 } },
    [4861] = { xp = 3200 },
    [4862] = { xp = 6400, reward = { 12529 } },
    [4863] = { xp = 3200 },
    [4864] = { xp = 6400 },
    [4865] = { xp = 110 },
    [4866] = { xp = 9950, reward = { 15873 } },
    [4867] = { xp = 9950, reward = { 15867 } },
    [4881] = { xp = 230 },
    [4882] = { xp = 3200 },
    [4883] = { xp = 6400, choice = { 15796, 15797 } },
    [4901] = { xp = 4800 },
    [4902] = { xp = 6000, choice = { 16622, 16623 } },
    [4903] = { xp = 8300, choice = { 13958, 13959, 13961, 13962, 13963 } },
    [4904] = { xp = 240, choice = { 15469, 15468 } },
    [4906] = { xp = 4350, reward = { 11875 } },
    [4907] = { xp = 650 },
    [4921] = { xp = 120 },
    [4941] = { xp = 6600 },
    [4961] = { xp = 240, reward = { 12642 } },
    [4962] = { xp = 240 },
    [4963] = { xp = 240 },
    [4964] = { xp = 390, choice = { 15108, 15106 } },
    [4965] = { xp = 140 },
    [4966] = { xp = 230, choice = { 15461, 15462, 15463 } },
    [4967] = { xp = 140 },
    [4968] = { xp = 140 },
    [4969] = { xp = 140 },
    [4971] = { xp = 5800, choice = { 15812, 15813 } },
    [4972] = { xp = 5800, reward = { 12650 } },
    [4973] = { reward = { 12650 } },
    [4974] = { xp = 9950, choice = { 13966, 13968, 13965 } },
    [4975] = { xp = 390, choice = { 15107, 15105 } },
    [4976] = { xp = 160 },
    [4981] = { xp = 6400 },
    [4982] = { xp = 6400 },
    [4983] = { xp = 6400, choice = { 15858, 15859 } },
    [4984] = { xp = 3300 },
    [4985] = { xp = 4350 },
    [4986] = { xp = 5800, reward = { 15804 } },
    [4987] = { xp = 5800, reward = { 15804 } },
    [5001] = { xp = 6400 },
    [5002] = { xp = 6400 },
    [5021] = { xp = 1000 },
    [5022] = { xp = 1000 },
    [5023] = { xp = 1000 },
    [5041] = { xp = 125 },
    [5047] = { xp = 6600 },
    [5048] = { xp = 2050 },
    [5049] = { xp = 2050 },
    [5050] = { xp = 1000 },
    [5051] = { xp = 4350, reward = { 13473 } },
    [5052] = { xp = 130 },
    [5054] = { xp = 5800 },
    [5055] = { xp = 6200 },
    [5056] = { xp = 8300, choice = { 15783, 15782 } },
    [5057] = { xp = 3300, reward = { 15704 } },
    [5060] = { xp = 7050, reward = { 13474, 13475 } },
    [5061] = { xp = 120, reward = { 16608 } },
    [5062] = { xp = 220 },
    [5063] = { reward = { 12752 } },
    [5064] = { xp = 230, choice = { 15457, 15458, 15459 } },
    [5065] = { xp = 7750 },
    [5066] = { xp = 45 },
    [5067] = { reward = { 12756 } },
    [5068] = { reward = { 12757 } },
    [5081] = { xp = 8300, choice = { 13958, 13959, 13961, 13962, 13963 } },
    [5082] = { xp = 5800 },
    [5083] = { xp = 2900 },
    [5084] = { xp = 4350 },
    [5085] = { xp = 4350 },
    [5086] = { xp = 5800 },
    [5087] = { xp = 6000 },
    [5088] = { xp = 230, choice = { 15464, 15465, 15466 } },
    [5089] = { xp = 6600 },
    [5090] = { xp = 45 },
    [5091] = { xp = 45 },
    [5092] = { xp = 2050 },
    [5093] = { xp = 45 },
    [5094] = { xp = 45 },
    [5095] = { xp = 45 },
    [5096] = { xp = 3150 },
    [5097] = { xp = 5800 },
    [5098] = { xp = 5800 },
    [5102] = { xp = 9950, choice = { 13966, 13968, 13965 } },
    [5103] = { xp = 6600 },
    [5121] = { xp = 6400, choice = { 15784, 15786, 15787 } },
    [5123] = { xp = 3200 },
    [5124] = { xp = 8300, reward = { 12699, 12631 } },
    [5125] = { xp = 9950, choice = { 17044, 17045 } },
    [5126] = { xp = 650 },
    [5127] = { xp = 8300, reward = { 12696, { 9224, 5 }, 12849 } },
    [5128] = { xp = 6400 },
    [5141] = { xp = 4200 },
    [5142] = { xp = 2800 },
    [5143] = { xp = 4200 },
    [5144] = { xp = 4200 },
    [5145] = { xp = 4200 },
    [5146] = { xp = 4200 },
    [5147] = { xp = 240, choice = { 15471, 15470 } },
    [5148] = { xp = 4200 },
    [5149] = { xp = 2800 },
    [5150] = { reward = { 15699 } },
    [5151] = { xp = 310, reward = { 15467 } },
    [5152] = { xp = 2900 },
    [5153] = { xp = 4350 },
    [5154] = { xp = 5800 },
    [5155] = { xp = 975 },
    [5156] = { xp = 5450 },
    [5157] = { xp = 1500 },
    [5158] = { xp = 1000 },
    [5159] = { xp = 2150 },
    [5160] = { xp = 6600 },
    [5161] = { xp = 650 },
    [5162] = { xp = 6600 },
    [5163] = { xp = 7750, reward = { 15778 } },
    [5164] = { xp = 650 },
    [5165] = { xp = 5650 },
    [5166] = { xp = 9950, choice = { 12895, 83416 } },
    [5167] = { xp = 9950, choice = { 12903, 12945 } },
    [5168] = { xp = 5800 },
    [5181] = { xp = 6000 },
    [5202] = { xp = 5650 },
    [5203] = { xp = 5650 },
    [5204] = { xp = 4500, reward = { 13562 } },
    [5206] = { xp = 6600 },
    [5210] = { xp = 2900 },
    [5211] = { xp = 5650 },
    [5212] = { xp = 6600 },
    [5213] = { xp = 6600, choice = { 13209, 19812 } },
    [5214] = { xp = 8300, reward = { 13171 } },
    [5215] = { xp = 320 },
    [5216] = { xp = 3150 },
    [5217] = { xp = 1600 },
    [5219] = { xp = 5650 },
    [5220] = { xp = 2800 },
    [5222] = { xp = 5650 },
    [5223] = { xp = 2800 },
    [5225] = { xp = 6200 },
    [5226] = { xp = 3100 },
    [5228] = { xp = 320 },
    [5229] = { xp = 3150 },
    [5230] = { xp = 1600 },
    [5231] = { xp = 5650 },
    [5232] = { xp = 2800 },
    [5233] = { xp = 5650 },
    [5234] = { xp = 2800 },
    [5235] = { xp = 6200 },
    [5236] = { xp = 3100 },
    [5237] = { xp = 9300, reward = { 15799 }, choice = { 15801, 15800 } },
    [5238] = { xp = 9300, reward = { 15799 }, choice = { 15801, 15800 } },
    [5241] = { xp = 2900 },
    [5242] = { xp = 9300, choice = { 15707, 15708, 15709 } },
    [5243] = { xp = 6600, reward = { { 3928, 5 }, { 6149, 5 } }, choice = { 13216, 13217 } },
    [5244] = { xp = 575 },
    [5245] = { xp = 5800 },
    [5246] = { xp = 5800 },
    [5247] = { xp = 6000 },
    [5248] = { xp = 4650 },
    [5249] = { xp = 575 },
    [5251] = { xp = 8300 },
    [5252] = { xp = 4650 },
    [5253] = { xp = 6200, choice = { 15791, 15792, 15795 } },
    [5262] = { xp = 8300 },
    [5263] = { xp = 8300 },
    [5264] = { xp = 6600 },
    [5265] = { xp = 9950, choice = { 13246, 13243, 13249 } },
    [5281] = { xp = 6600 },
    [5282] = { xp = 8300, reward = { 13315 } },
    [5283] = { xp = 320 },
    [5284] = { xp = 320 },
    [5301] = { xp = 320 },
    [5302] = { xp = 320 },
    [5305] = { xp = 8300, reward = { 12824 } },
    [5306] = { xp = 8300, reward = { 12821 } },
    [5307] = { xp = 8300, reward = { 12825 } },
    [5321] = { xp = 160, choice = { 15205, 15206, 15207 } },
    [5341] = { xp = 6600 },
    [5342] = { xp = 8300, reward = { 14022 } },
    [5343] = { xp = 6600 },
    [5344] = { xp = 8300, reward = { 14023 } },
    [5361] = { xp = 210 },
    [5381] = { xp = 290 },
    [5382] = { xp = 6600 },
    [5384] = { xp = 8300, reward = { 13544 }, choice = { 15805, 15806 } },
    [5385] = { xp = 7550, choice = { 15706, 15705 } },
    [5386] = { xp = 210, choice = { { 3858, 3 }, { 4304, 5 }, { 4338, 5 } } },
    [5401] = { xp = 550, reward = { 12846 } },
    [5402] = { reward = { 12844 } },
    [5403] = { reward = { 12844 } },
    [5404] = { reward = { 12844 } },
    [5405] = { xp = 550, reward = { 12846 } },
    [5406] = { reward = { 12844 } },
    [5407] = { reward = { 12844 } },
    [5408] = { reward = { 12844 } },
    [5421] = { reward = { 13546 } },
    [5461] = { xp = 6600 },
    [5462] = { xp = 4950 },
    [5463] = { xp = 6600 },
    [5464] = { xp = 8300 },
    [5465] = { xp = 4950 },
    [5466] = { xp = 9950, reward = { 14002 }, choice = { 13982, 13986, 13984 } },
    [5481] = { xp = 200 },
    [5482] = { xp = 550 },
    [5501] = { xp = 230, reward = { 15690 } },
    [5503] = { xp = 550, reward = { 12846 } },
    [5504] = { xp = 6600 },
    [5505] = { xp = 9950, reward = { 13704 } },
    [5507] = { xp = 6600 },
    [5508] = { reward = { 12844 } },
    [5509] = { reward = { 12844 } },
    [5510] = { reward = { 12844 } },
    [5511] = { xp = 9950, reward = { 13704 } },
    [5513] = { xp = 6600 },
    [5515] = { xp = 6600 },
    [5517] = { xp = 830, reward = { 18182 } },
    [5518] = { xp = 660, reward = { 18258 } },
    [5519] = { reward = { 18258 } },
    [5521] = { xp = 830, reward = { 18182 } },
    [5522] = { xp = 4950 },
    [5524] = { xp = 830, reward = { 18182 } },
    [5525] = { xp = 660 },
    [5526] = { xp = 8300, choice = { 18535, 18536 } },
    [5527] = { xp = 6600 },
    [5528] = { reward = { { 18269, 5 }, { 18284, 5 } } },
    [5529] = { xp = 6200 },
    [5531] = { xp = 1650 },
    [5533] = { xp = 550 },
    [5534] = { xp = 3950 },
    [5535] = { xp = 420 },
    [5536] = { xp = 420 },
    [5537] = { xp = 4500 },
    [5541] = { xp = 550 },
    [5542] = { xp = 5800 },
    [5543] = { xp = 5800 },
    [5544] = { xp = 5800 },
    [5545] = { xp = 800 },
    [5561] = { xp = 200, choice = { 15697, 15698 } },
    [5581] = { xp = 360, choice = { 16794, 16873 } },
    [5601] = { xp = 550 },
    [5621] = { xp = 250, reward = { 16604 } },
    [5622] = { xp = 100 },
    [5623] = { xp = 100 },
    [5624] = { xp = 250, reward = { 16605 } },
    [5625] = { xp = 250, reward = { 16605 } },
    [5626] = { xp = 100 },
    [5628] = { xp = 200 },
    [5629] = { xp = 200 },
    [5630] = { xp = 200 },
    [5631] = { xp = 200 },
    [5632] = { xp = 210 },
    [5633] = { xp = 200 },
    [5635] = { xp = 200 },
    [5636] = { xp = 200 },
    [5637] = { xp = 200 },
    [5638] = { xp = 200 },
    [5640] = { xp = 200 },
    [5642] = { xp = 40 },
    [5643] = { xp = 40 },
    [5644] = { xp = 40 },
    [5645] = { xp = 40 },
    [5646] = { xp = 40 },
    [5647] = { xp = 40 },
    [5648] = { xp = 250, reward = { 16606 } },
    [5649] = { xp = 100 },
    [5650] = { xp = 250, reward = { 16607 } },
    [5651] = { xp = 100 },
    [5654] = { xp = 200 },
    [5655] = { xp = 210 },
    [5656] = { xp = 210 },
    [5657] = { xp = 200 },
    [5659] = { xp = 200 },
    [5660] = { xp = 200 },
    [5661] = { xp = 200 },
    [5662] = { xp = 200 },
    [5663] = { xp = 200 },
    [5673] = { xp = 40 },
    [5674] = { xp = 39 },
    [5675] = { xp = 40 },
    [5677] = { xp = 40 },
    [5678] = { xp = 40 },
    [5713] = { xp = 110 },
    [5721] = { xp = 8300, reward = { 15723 } },
    [5722] = { xp = 90 },
    [5723] = { xp = 110 },
    [5724] = { xp = 150, choice = { 15452, 15453 } },
    [5725] = { xp = 150, choice = { 15449, 15450, 15451 } },
    [5726] = { xp = 225 },
    [5727] = { xp = 113 },
    [5728] = { xp = 120 },
    [5729] = { xp = 10 },
    [5730] = { xp = 150, choice = { 15443, 15445, 15424, 15444 } },
    [5741] = { xp = 270 },
    [5742] = { xp = 575 },
    [5761] = { xp = 120 },
    [5762] = { xp = 130 },
    [5763] = { xp = 130 },
    [5781] = { xp = 6000 },
    [5801] = { xp = 4500 },
    [5802] = { xp = 4500 },
    [5803] = { xp = 4950 },
    [5804] = { xp = 4950 },
    [5821] = { xp = 280, reward = { 15689 } },
    [5845] = { xp = 6200 },
    [5846] = { xp = 6200 },
    [5848] = { xp = 6600 },
    [5861] = { xp = 4950 },
    [5862] = { xp = 6600 },
    [5863] = { xp = 460, choice = { 16738, 16739 } },
    [5881] = { xp = 120 },
    [5882] = { xp = 4200, reward = { { 11516, 2 } } },
    [5883] = { xp = 4200, reward = { { 11516, 2 } } },
    [5884] = { xp = 4200, reward = { { 11516, 2 } } },
    [5885] = { xp = 4200, reward = { { 11516, 2 } } },
    [5886] = { xp = 4200, reward = { { 11516, 2 } } },
    [5887] = { reward = { { 11516, 2 } } },
    [5888] = { reward = { { 11516, 2 } } },
    [5889] = { reward = { { 11516, 2 } } },
    [5890] = { reward = { { 11516, 2 } } },
    [5891] = { reward = { { 11516, 2 } } },
    [5901] = { xp = 5650 },
    [5902] = { xp = 2800 },
    [5903] = { xp = 5650 },
    [5904] = { xp = 2800 },
    [5921] = { xp = 200 },
    [5922] = { xp = 200 },
    [5923] = { xp = 100 },
    [5924] = { xp = 100 },
    [5925] = { xp = 100 },
    [5926] = { xp = 100 },
    [5927] = { xp = 100 },
    [5928] = { xp = 100 },
    [5929] = { xp = 400 },
    [5930] = { xp = 400 },
    [5931] = { xp = 100 },
    [5932] = { xp = 100 },
    [5941] = { xp = 3300 },
    [5942] = { xp = 9950, reward = { 15855, 15856, 15857 } },
    [5943] = { xp = 290, choice = { 15691, 15692, 15695 } },
    [5944] = { xp = 9950, choice = { 15411, 15413, 15418, 15421, 16058 } },
    [5961] = { xp = 1450 },
    [6001] = { xp = 850 },
    [6002] = { xp = 850 },
    [6004] = { xp = 5800 },
    [6021] = { xp = 4200 },
    [6022] = { xp = 6200 },
    [6023] = { xp = 6000 },
    [6024] = { xp = 6600, reward = { 15814, 15815 } },
    [6025] = { xp = 6200 },
    [6026] = { xp = 6200 },
    [6027] = { xp = 360, choice = { 16791, 16793 } },
    [6028] = { xp = 1000 },
    [6029] = { xp = 1000 },
    [6030] = { xp = 1000 },
    [6031] = { xp = 5650, choice = { 15822, 15823 } },
    [6032] = { xp = 5650 },
    [6041] = { xp = 6200, reward = { { 5951, 10 }, 17523 }, choice = { 16992, 16993 } },
    [6042] = { xp = 6200 },
    [6061] = { xp = 850 },
    [6062] = { xp = 850 },
    [6063] = { xp = 850 },
    [6064] = { xp = 850 },
    [6065] = { xp = 100 },
    [6066] = { xp = 85 },
    [6067] = { xp = 100 },
    [6068] = { xp = 100 },
    [6069] = { xp = 100 },
    [6070] = { xp = 100 },
    [6071] = { xp = 100 },
    [6072] = { xp = 100 },
    [6073] = { xp = 100 },
    [6074] = { xp = 100 },
    [6075] = { xp = 100 },
    [6076] = { xp = 100 },
    [6081] = { xp = 400 },
    [6082] = { xp = 850 },
    [6083] = { xp = 850 },
    [6084] = { xp = 850 },
    [6085] = { xp = 850 },
    [6086] = { xp = 400 },
    [6087] = { xp = 850 },
    [6088] = { xp = 850 },
    [6089] = { xp = 400 },
    [6101] = { xp = 850 },
    [6102] = { xp = 850 },
    [6103] = { xp = 400 },
    [6121] = { xp = 13 },
    [6122] = { xp = 94 },
    [6123] = { xp = 94 },
    [6124] = { xp = 94, reward = { 15866 } },
    [6125] = { xp = 125 },
    [6126] = { xp = 13 },
    [6127] = { xp = 94 },
    [6128] = { xp = 94 },
    [6129] = { xp = 94, reward = { 15866 } },
    [6130] = { xp = 125 },
    [6131] = { xp = 440, choice = { 21311, 21312 } },
    [6132] = { xp = 230 },
    [6133] = { xp = 6600 },
    [6134] = { xp = 230, choice = { 15864, 15865 } },
    [6135] = { xp = 6600, choice = { 16994, 16995 } },
    [6136] = { xp = 6600, choice = { 17002, 17003, 17004 } },
    [6141] = { xp = 30 },
    [6142] = { xp = 280, choice = { 15585, 15587, 15588 } },
    [6143] = { xp = 280 },
    [6144] = { xp = 650 },
    [6145] = { xp = 6600 },
    [6146] = { xp = 6600 },
    [6147] = { xp = 3300 },
    [6148] = { xp = 8300, choice = { 16996, 16997, 16998 } },
    [6161] = { xp = 280, reward = { 16788, 16789 } },
    [6162] = { xp = 975 },
    [6163] = { xp = 6600, choice = { 18022, 17001 } },
    [6164] = { xp = 1400 },
    [6181] = { xp = 200 },
    [6182] = { xp = 650 },
    [6183] = { xp = 650 },
    [6184] = { xp = 4950 },
    [6185] = { xp = 8300 },
    [6186] = { xp = 6600 },
    [6187] = { xp = 9950, choice = { 16996, 16997, 16998 } },
    [6261] = { xp = 200 },
    [6281] = { xp = 400 },
    [6282] = { xp = 210 },
    [6283] = { xp = 210, choice = { 16990, 16987 } },
    [6284] = { xp = 170, choice = { 16891, 16894 } },
    [6285] = { xp = 1100 },
    [6301] = { xp = 140 },
    [6321] = { xp = 200 },
    [6322] = { xp = 200 },
    [6323] = { xp = 400 },
    [6324] = { xp = 1100 },
    [6341] = { xp = 200 },
    [6342] = { xp = 400 },
    [6343] = { xp = 1100 },
    [6344] = { xp = 200 },
    [6361] = { xp = 200 },
    [6362] = { xp = 400 },
    [6363] = { xp = 200 },
    [6364] = { xp = 1100 },
    [6365] = { xp = 200 },
    [6381] = { xp = 200, choice = { 16985, 16986 } },
    [6382] = { xp = 40 },
    [6384] = { xp = 400 },
    [6385] = { xp = 200 },
    [6386] = { xp = 1100 },
    [6387] = { xp = 200 },
    [6388] = { xp = 200 },
    [6389] = { xp = 5650 },
    [6390] = { xp = 5650 },
    [6391] = { xp = 400 },
    [6392] = { xp = 1100 },
    [6393] = { xp = 200 },
    [6401] = { xp = 100 },
    [6402] = { xp = 650 },
    [6403] = { xp = 9950 },
    [6421] = { xp = 140 },
    [6441] = { xp = 210 },
    [6442] = { xp = 150 },
    [6461] = { xp = 150 },
    [6462] = { xp = 200 },
    [6481] = { xp = 160, choice = { 16981, 1306 } },
    [6482] = { xp = 240 },
    [6501] = { xp = 6600 },
    [6502] = { xp = 8300, reward = { 16309 } },
    [6503] = { xp = 200 },
    [6504] = { xp = 370, choice = { 16740, 16741 } },
    [6521] = { xp = 350, choice = { 17039, 17042, 17043 } },
    [6522] = { xp = 280 },
    [6523] = { xp = 140 },
    [6541] = { xp = 15 },
    [6542] = { xp = 15 },
    [6543] = { xp = 180 },
    [6544] = { xp = 240, choice = { 16889, 16890 } },
    [6545] = { reward = { 16763 } },
    [6546] = { reward = { 16765 } },
    [6547] = { reward = { 16764 } },
    [6548] = { xp = 140 },
    [6561] = { xp = 330, choice = { 7001, 7002 } },
    [6562] = { xp = 45 },
    [6563] = { xp = 180 },
    [6564] = { xp = 130 },
    [6565] = { xp = 270, choice = { 17694, 17695 } },
    [6566] = { xp = 650 },
    [6567] = { xp = 3300 },
    [6568] = { xp = 4950 },
    [6569] = { xp = 6600 },
    [6570] = { xp = 4950 },
    [6571] = { xp = 280, choice = { 16975, 16977, 16978 } },
    [6581] = { reward = { 16742 } },
    [6582] = { xp = 6600 },
    [6583] = { xp = 6600 },
    [6584] = { xp = 6600 },
    [6585] = { xp = 6600 },
    [6601] = { xp = 4950 },
    [6602] = { xp = 9950, reward = { 16309 } },
    [6603] = { xp = 575 },
    [6604] = { xp = 650 },
    [6605] = { xp = 430 },
    [6606] = { xp = 650 },
    [6607] = { xp = 390 },
    [6608] = { xp = 95 },
    [6609] = { xp = 95 },
    [6610] = { xp = 390, reward = { { 16971, 20 } } },
    [6611] = { xp = 95 },
    [6612] = { xp = 95 },
    [6621] = { xp = 270, choice = { 17005, 17006 } },
    [6622] = { xp = 390 },
    [6623] = { xp = 95 },
    [6624] = { xp = 390 },
    [6625] = { xp = 95 },
    [6626] = { xp = 350 },
    [6627] = { xp = 25 },
    [6628] = { xp = 25 },
    [6629] = { xp = 140 },
    [6641] = { xp = 230, reward = { 17692 } },
    [6661] = { xp = 225 },
    [6662] = { xp = 25, reward = { { 17119, 10 } } },
    [6681] = { xp = 200 },
    [6721] = { xp = 100 },
    [6761] = { xp = 550 },
    [6762] = { xp = 1400 },
    [6804] = { xp = 4350 },
    [6805] = { xp = 6000 },
    [6821] = { xp = 8300 },
    [6822] = { xp = 9950 },
    [6823] = { xp = 9950 },
    [6824] = { xp = 9950 },
    [6844] = { xp = 3000 },
    [6845] = { xp = 7550, choice = { 18400, 18402 } },
    [6861] = { reward = { 17384 } },
    [6862] = { reward = { 17410 } },
    [6921] = { xp = 280 },
    [6922] = { xp = 310, choice = { 16886, 16887 } },
    [6981] = { xp = 270 },
    [7001] = { xp = 165 },
    [7002] = { xp = 330 },
    [7003] = { xp = 440, reward = { 19040 } },
    [7026] = { xp = 330 },
    [7027] = { xp = 165 },
    [7028] = { xp = 525, choice = { 17775, 17776, 17777, 17779 } },
    [7029] = { xp = 525, choice = { 17768, 17778, 17770 } },
    [7041] = { xp = 525, choice = { 17768, 17778, 17770 } },
    [7044] = { xp = 340 },
    [7046] = { xp = 575, reward = { 17191 } },
    [7064] = { xp = 1200, choice = { 17705, 17743, 17753 } },
    [7065] = { xp = 1200, choice = { 17705, 17743, 17753 } },
    [7066] = { xp = 1200 },
    [7067] = { xp = 550, reward = { 17774 } },
    [7068] = { xp = 350, choice = { 17772, 17773 } },
    [7070] = { xp = 350, choice = { 17772, 17773 } },
    [7081] = { xp = 660 },
    [7082] = { xp = 660 },
    [7101] = { xp = 660 },
    [7102] = { xp = 660 },
    [7121] = { xp = 65 },
    [7122] = { xp = 660 },
    [7123] = { xp = 65 },
    [7124] = { xp = 660 },
    [7141] = { xp = 995 },
    [7142] = { xp = 995 },
    [7161] = { xp = 660, reward = { 17690, 19483 } },
    [7162] = { xp = 660, reward = { 17691, 19484 } },
    [7163] = { xp = 660, reward = { 17905 } },
    [7164] = { xp = 660, reward = { 17906 } },
    [7165] = { xp = 830, reward = { 17907 } },
    [7166] = { xp = 995, reward = { 17908 } },
    [7167] = { xp = 995, reward = { 17909 } },
    [7168] = { xp = 660, reward = { 17900 } },
    [7169] = { xp = 660, reward = { 17901 } },
    [7170] = { xp = 830, reward = { 17902 } },
    [7171] = { xp = 995, reward = { 17903 } },
    [7172] = { xp = 995, reward = { 17904 } },
    [7181] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [7201] = { xp = 4350, reward = { 12038 } },
    [7202] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [7223] = { xp = 660 },
    [7224] = { xp = 660 },
    [7241] = { xp = 660 },
    [7261] = { xp = 660 },
    [7281] = { xp = 660 },
    [7282] = { xp = 660 },
    [7301] = { xp = 660 },
    [7302] = { xp = 660 },
    [7321] = { xp = 250, reward = { 3737, { 3729, 3 } } },
    [7341] = { reward = { { 18042, 200 } } },
    [7342] = { reward = { { 18042, 200 } } },
    [7361] = { xp = 660 },
    [7362] = { xp = 660 },
    [7363] = { xp = 660 },
    [7364] = { xp = 660 },
    [7365] = { xp = 660 },
    [7366] = { xp = 660 },
    [7367] = { xp = 660 },
    [7368] = { xp = 660 },
    [7381] = { reward = { 50743 } },
    [7382] = { reward = { 50743 } },
    [7383] = { xp = 325 },
    [7401] = { xp = 660 },
    [7402] = { xp = 660 },
    [7421] = { xp = 190 },
    [7422] = { xp = 190 },
    [7423] = { xp = 190 },
    [7424] = { xp = 190 },
    [7425] = { xp = 190 },
    [7426] = { xp = 190 },
    [7427] = { xp = 190 },
    [7428] = { xp = 190 },
    [7441] = { xp = 775, choice = { 18411, 18410 } },
    [7461] = { xp = 1025 },
    [7462] = { xp = 65, choice = { 18420, 18421, 18424 } },
    [7463] = { xp = 660 },
    [7478] = { reward = { 18329 } },
    [7479] = { reward = { 18330 } },
    [7480] = { reward = { 18331 } },
    [7481] = { xp = 830 },
    [7482] = { xp = 830 },
    [7483] = { xp = 165, reward = { 18329 } },
    [7484] = { xp = 165, reward = { 18330 } },
    [7485] = { xp = 165, reward = { 18331 } },
    [7486] = { xp = 9950, choice = { 18399, 18398 } },
    [7487] = { xp = 660 },
    [7488] = { xp = 755, reward = { 18491 } },
    [7489] = { xp = 755, reward = { 18491 } },
    [7490] = { xp = 9950 },
    [7491] = { xp = 9950, choice = { 18406, 18403, 18404 } },
    [7492] = { xp = 150 },
    [7494] = { xp = 150 },
    [7495] = { xp = 9950 },
    [7496] = { xp = 9950, choice = { 18406, 18403, 18404 } },
    [7498] = { xp = 705, reward = { 18465 } },
    [7499] = { xp = 705, reward = { 18466 } },
    [7500] = { xp = 705, reward = { 18468 } },
    [7501] = { xp = 705, reward = { 18472 } },
    [7502] = { xp = 705, reward = { 18467 } },
    [7503] = { xp = 705, reward = { 18473 } },
    [7504] = { xp = 705, reward = { 18469 } },
    [7505] = { xp = 705, reward = { 18471 } },
    [7506] = { xp = 705, reward = { 18470 } },
    [7507] = { xp = 995 },
    [7509] = { xp = 995, reward = { 18348 } },
    [7521] = { xp = 10 },
    [7541] = { xp = 160, choice = { 18585, 18586 } },
    [7562] = { xp = 63 },
    [7563] = { xp = 775 },
    [7564] = { xp = 310 },
    [7581] = { xp = 6600 },
    [7582] = { xp = 6600 },
    [7583] = { xp = 660, reward = { 18602 } },
    [7602] = { xp = 5650 },
    [7603] = { xp = 7050, reward = { 18762 } },
    [7604] = { xp = 6600, reward = { 18592 } },
    [7622] = { xp = 9950, reward = { 18659 } },
    [7623] = { xp = 620 },
    [7624] = { xp = 620 },
    [7625] = { xp = 660 },
    [7626] = { xp = 660 },
    [7627] = { xp = 660 },
    [7628] = { xp = 660 },
    [7629] = { xp = 660 },
    [7630] = { xp = 660 },
    [7631] = { xp = 705 },
    [7632] = { xp = 9950 },
    [7634] = { xp = 9950, reward = { 18714 } },
    [7635] = { xp = 9950, reward = { 18724 } },
    [7636] = { xp = 9950, reward = { 18707 } },
    [7637] = { xp = 65 },
    [7638] = { xp = 65 },
    [7639] = { xp = 65 },
    [7640] = { xp = 660 },
    [7641] = { xp = 65 },
    [7642] = { xp = 165 },
    [7643] = { xp = 495 },
    [7645] = { xp = 65, reward = { 18775 } },
    [7646] = { xp = 330 },
    [7647] = { xp = 995 },
    [7648] = { xp = 660 },
    [7649] = { xp = 660, reward = { 12727 } },
    [7650] = { xp = 6600, reward = { 12726 } },
    [7651] = { xp = 6600, reward = { 12725 } },
    [7653] = { reward = { 12688 } },
    [7654] = { reward = { 12700 } },
    [7655] = { reward = { 12690 } },
    [7656] = { reward = { 12705 } },
    [7657] = { reward = { 12701 } },
    [7658] = { reward = { 12715 } },
    [7659] = { reward = { 12687 } },
    [7666] = { reward = { 18746 } },
    [7667] = { xp = 495 },
    [7668] = { xp = 995, reward = { 18807 } },
    [7701] = { xp = 470, choice = { 19128, 19127 } },
    [7703] = { xp = 830, choice = { 18366, 18367, 18368, 18369 } },
    [7721] = { xp = 440, reward = { 19039 } },
    [7722] = { xp = 470 },
    [7723] = { xp = 460, reward = { 19126 } },
    [7724] = { xp = 460, reward = { 19125 } },
    [7727] = { xp = 460, reward = { 19141 } },
    [7728] = { xp = 440, choice = { 19124, 19123 } },
    [7729] = { xp = 440 },
    [7730] = { xp = 390 },
    [7731] = { xp = 420 },
    [7732] = { xp = 440, choice = { 19038, 19037 } },
    [7733] = { xp = 440, reward = { 19041 } },
    [7734] = { xp = 440, reward = { 19042 } },
    [7761] = { xp = 6600 },
    [7781] = { xp = 995 },
    [7782] = { xp = 995, choice = { 19383, 19366, 19384 } },
    [7783] = { xp = 9950 },
    [7784] = { xp = 995, choice = { 19383, 19366, 19384 } },
    [7786] = { xp = 9950 },
    [7787] = { xp = 1090, reward = { 19019 } },
    [7788] = { xp = 200 },
    [7789] = { xp = 200 },
    [7791] = { xp = 65 },
    [7792] = { xp = 65 },
    [7793] = { xp = 165 },
    [7794] = { xp = 330 },
    [7795] = { xp = 6600 },
    [7798] = { xp = 165 },
    [7799] = { xp = 330 },
    [7800] = { xp = 6600 },
    [7802] = { xp = 65 },
    [7803] = { xp = 165 },
    [7804] = { xp = 330 },
    [7805] = { xp = 6600 },
    [7807] = { xp = 65 },
    [7808] = { xp = 165 },
    [7809] = { xp = 330 },
    [7810] = { xp = 550 },
    [7811] = { xp = 6600 },
    [7813] = { xp = 65 },
    [7814] = { xp = 165 },
    [7815] = { xp = 470, reward = { 19022 } },
    [7816] = { xp = 440 },
    [7817] = { xp = 330 },
    [7818] = { xp = 6600 },
    [7820] = { xp = 65 },
    [7821] = { xp = 165 },
    [7822] = { xp = 330 },
    [7823] = { xp = 6600 },
    [7824] = { xp = 6600 },
    [7826] = { xp = 65 },
    [7827] = { xp = 165 },
    [7828] = { xp = 440 },
    [7829] = { xp = 440 },
    [7830] = { xp = 440 },
    [7831] = { xp = 330 },
    [7833] = { xp = 65 },
    [7834] = { xp = 165 },
    [7835] = { xp = 330 },
    [7836] = { xp = 6600 },
    [7838] = { reward = { 19024 } },
    [7839] = { xp = 440 },
    [7840] = { xp = 460, reward = { 19035 } },
    [7841] = { xp = 440 },
    [7842] = { xp = 550 },
    [7843] = { xp = 600, reward = { 19119 } },
    [7844] = { xp = 440 },
    [7845] = { xp = 975 },
    [7846] = { xp = 1200 },
    [7847] = { xp = 975, choice = { 19114, 19115 } },
    [7848] = { xp = 6600 },
    [7849] = { xp = 600, choice = { 19117, 19116 } },
    [7850] = { xp = 600, reward = { 19118 } },
    [7861] = { xp = 1200, choice = { 19159, 19121 } },
    [7862] = { xp = 1200, reward = { 19120 } },
    [7863] = { xp = 27, reward = { 19150 } },
    [7864] = { xp = 38, reward = { 19151 } },
    [7865] = { xp = 65, reward = { 19152 } },
    [7866] = { xp = 27, reward = { 19154 } },
    [7867] = { xp = 38, reward = { 19155 } },
    [7868] = { xp = 65, reward = { 19153 } },
    [7871] = { xp = 280 },
    [7872] = { xp = 390 },
    [7873] = { xp = 565 },
    [7874] = { xp = 280 },
    [7875] = { xp = 390 },
    [7876] = { xp = 565 },
    [7877] = { xp = 68, choice = { 18420, 18421, 18424 } },
    [7881] = { reward = { 19182 } },
    [7882] = { reward = { { 19182, 4 } } },
    [7883] = { reward = { { 19182, 8 } } },
    [7884] = { reward = { { 19182, 12 } } },
    [7885] = { reward = { { 19182, 20 } } },
    [7889] = { reward = { 19182 } },
    [7890] = { reward = { { 19182, 4 } } },
    [7891] = { reward = { { 19182, 8 } } },
    [7892] = { reward = { { 19182, 12 } } },
    [7893] = { reward = { { 19182, 20 } } },
    [7894] = { reward = { 19182 } },
    [7895] = { reward = { { 19182, 4 } } },
    [7896] = { reward = { { 19182, 8 } } },
    [7897] = { reward = { { 19182, 12 } } },
    [7898] = { reward = { { 19182, 20 } } },
    [7899] = { reward = { 19182 } },
    [7900] = { reward = { { 19182, 4 } } },
    [7901] = { reward = { { 19182, 8 } } },
    [7902] = { reward = { { 19182, 12 } } },
    [7903] = { reward = { { 19182, 20 } } },
    [7905] = { xp = 650, reward = { { 19182, 5 } } },
    [7907] = { reward = { 19288 } },
    [7926] = { xp = 650, reward = { { 19182, 5 } } },
    [7927] = { reward = { 19290 } },
    [7928] = { reward = { 19287 } },
    [7929] = { reward = { 19289 } },
    [7930] = { reward = { 19295 } },
    [7931] = { reward = { 19298 } },
    [7932] = { reward = { 19297 } },
    [7933] = { reward = { 19296 } },
    [7934] = { reward = { 19291 } },
    [7935] = { reward = { 19292 } },
    [7936] = { reward = { 19293 } },
    [7937] = { reward = { 19425 } },
    [7938] = { reward = { 19425 } },
    [7939] = { reward = { { 19182, 20 } } },
    [7940] = { reward = { 19426 } },
    [7941] = { reward = { { 19182, 20 } } },
    [7942] = { reward = { { 19182, 20 } } },
    [7943] = { reward = { { 19182, 20 } } },
    [7944] = { reward = { 19425 } },
    [7945] = { reward = { 19425 } },
    [7946] = { reward = { 19462 } },
    [7981] = { reward = { 19491 } },
    [8053] = { xp = 660, reward = { 19827 } },
    [8054] = { xp = 660, reward = { 19826 } },
    [8055] = { xp = 660, reward = { 19825 } },
    [8056] = { xp = 660, reward = { 19830 } },
    [8057] = { xp = 660, reward = { 19840 } },
    [8058] = { xp = 660, reward = { 19824 } },
    [8059] = { xp = 660, reward = { 19848 } },
    [8060] = { xp = 660, reward = { 19846 } },
    [8061] = { xp = 660, reward = { 19843 } },
    [8062] = { xp = 660, reward = { 19833 } },
    [8063] = { xp = 660, reward = { 19836 } },
    [8064] = { xp = 660, reward = { 19839 } },
    [8065] = { xp = 660, reward = { 19838 } },
    [8066] = { xp = 660, reward = { 19832 } },
    [8067] = { xp = 660, reward = { 19831 } },
    [8068] = { xp = 660, reward = { 19845 } },
    [8069] = { xp = 660, reward = { 20034 } },
    [8070] = { xp = 660, reward = { 19842 } },
    [8071] = { xp = 660, reward = { 19841 } },
    [8072] = { xp = 660, reward = { 19835 } },
    [8073] = { xp = 660, reward = { 19834 } },
    [8074] = { xp = 660, reward = { 19829 } },
    [8075] = { xp = 660, reward = { 19828 } },
    [8076] = { xp = 660, reward = { 19849 } },
    [8077] = { xp = 660, reward = { 20033 } },
    [8078] = { xp = 660, reward = { 19823 } },
    [8079] = { xp = 660, reward = { 19822 } },
    [8080] = { xp = 565 },
    [8105] = { xp = 565 },
    [8114] = { xp = 995 },
    [8115] = { xp = 995, reward = { 20132 } },
    [8120] = { xp = 565 },
    [8121] = { xp = 995 },
    [8122] = { xp = 995, reward = { 20131 } },
    [8123] = { xp = 565 },
    [8151] = { xp = 50 },
    [8153] = { xp = 510 },
    [8154] = { xp = 390 },
    [8155] = { xp = 200 },
    [8156] = { xp = 280 },
    [8160] = { xp = 390 },
    [8161] = { xp = 280 },
    [8162] = { xp = 200 },
    [8166] = { xp = 390 },
    [8167] = { xp = 275 },
    [8168] = { xp = 200 },
    [8169] = { xp = 390 },
    [8170] = { xp = 275 },
    [8171] = { xp = 200 },
    [8181] = { xp = 6200, choice = { 20218, 20219 } },
    [8182] = { xp = 9300 },
    [8183] = { xp = 995, choice = { 19948, 19950, 19949 } },
    [8193] = { choice = { 19970, 19979 } },
    [8195] = { reward = { 19858 } },
    [8196] = { reward = { { 20031, 10 } } },
    [8201] = { xp = 995, choice = { 20213, 20215, 20216, 20217 } },
    [8221] = { reward = { 19972 } },
    [8222] = { reward = { { 19182, 20 } } },
    [8223] = { reward = { { 19182, 20 } } },
    [8224] = { reward = { 19971 } },
    [8225] = { reward = { 19969 } },
    [8227] = { xp = 65 },
    [8228] = { reward = { 19978 } },
    [8229] = { reward = { 19978 } },
    [8231] = { xp = 510 },
    [8232] = { xp = 635, choice = { 20083, 19991, 19992 } },
    [8233] = { xp = 50 },
    [8234] = { xp = 510 },
    [8235] = { xp = 510 },
    [8236] = { xp = 635, choice = { 19984, 20255, 19982 } },
    [8238] = { reward = { 19858 } },
    [8239] = { reward = { 19858 } },
    [8240] = { xp = 660, reward = { 19858 } },
    [8243] = { choice = { 20080, 20079, 20081 } },
    [8246] = { choice = { 20077, 20076, 20078, 65033 } },
    [8250] = { xp = 50 },
    [8251] = { xp = 510 },
    [8252] = { xp = 510 },
    [8253] = { xp = 635, choice = { 20035, 20037, 20036 } },
    [8254] = { xp = 50 },
    [8255] = { xp = 510 },
    [8256] = { xp = 510 },
    [8257] = { xp = 635, choice = { 19990, 20082, 20006 } },
    [8258] = { xp = 995, reward = { 20134, 18807 } },
    [8260] = { xp = 27, reward = { 20233 } },
    [8261] = { xp = 38, reward = { 20236 } },
    [8262] = { xp = 65, reward = { 20231 } },
    [8263] = { xp = 27, reward = { 20229 } },
    [8264] = { xp = 38, reward = { 20230 } },
    [8265] = { xp = 65, reward = { 20228 } },
    [8266] = { xp = 650 },
    [8268] = { xp = 650 },
    [8271] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [8272] = { xp = 995, reward = { 50743 }, choice = { 19107, 19106, 19108, 20648 } },
    [8273] = { xp = 420, choice = { 20643, 20642 } },
    [8275] = { xp = 2800 },
    [8276] = { xp = 2800 },
    [8277] = { xp = 5650 },
    [8278] = { xp = 600, choice = { { 13446, 2 }, 13444 } },
    [8279] = { xp = 830 },
    [8280] = { xp = 5650 },
    [8281] = { xp = 600 },
    [8282] = { xp = 620, choice = { { 13452, 2 }, { 13447, 2 } } },
    [8283] = { xp = 8050, choice = { 20646, 20647 } },
    [8284] = { xp = 6200 },
    [8285] = { xp = 480 },
    [8286] = { xp = 660 },
    [8287] = { xp = 660 },
    [8288] = { xp = 660 },
    [8290] = { xp = 200 },
    [8291] = { xp = 660 },
    [8294] = { xp = 660 },
    [8295] = { xp = 200 },
    [8297] = { xp = 660 },
    [8299] = { xp = 660 },
    [8301] = { xp = 660, reward = { 20403 } },
    [8302] = { xp = 65, reward = { 20403 } },
    [8304] = { xp = 660 },
    [8305] = { xp = 660 },
    [8306] = { xp = 995, reward = { 20724 } },
    [8307] = { xp = 300 },
    [8308] = { xp = 8300, reward = { 20723 } },
    [8309] = { xp = 880 },
    [8310] = { xp = 830 },
    [8313] = { xp = 600 },
    [8314] = { xp = 530 },
    [8315] = { xp = 995 },
    [8316] = { xp = 660, reward = { 20699, 20710 } },
    [8317] = { xp = 300 },
    [8318] = { xp = 6600 },
    [8320] = { xp = 660 },
    [8321] = { xp = 660, choice = { 20650, 20649 } },
    [8323] = { xp = 640 },
    [8331] = { xp = 65 },
    [8332] = { xp = 660, reward = { 20422 } },
    [8333] = { xp = 660, reward = { 20422 } },
    [8341] = { xp = 660, reward = { 20451 } },
    [8342] = { reward = { 20451 } },
    [8343] = { xp = 65 },
    [8348] = { xp = 880, reward = { 20601 } },
    [8349] = { xp = 65 },
    [8351] = { xp = 65 },
    [8352] = { xp = 1055, reward = { 20602 } },
    [8361] = { xp = 660, reward = { 20603 } },
    [8362] = { reward = { 20603 } },
    [8363] = { reward = { 20601 } },
    [8364] = { xp = 350, reward = { 20602 } },
    [8365] = { xp = 390 },
    [8366] = { xp = 390, choice = { 20640, 20641 } },
    [8367] = { xp = 830 },
    [8368] = { xp = 145, reward = { 50173 } },
    [8369] = { xp = 830 },
    [8370] = { xp = 235, reward = { 50182 } },
    [8371] = { xp = 830 },
    [8372] = { xp = 145, reward = { 50172 } },
    [8374] = { xp = 235, reward = { 50182 } },
    [8376] = { xp = 660, reward = { 20700, 20711 } },
    [8377] = { xp = 660, reward = { 20702, 20713 } },
    [8378] = { xp = 660, reward = { 20703, 20715 } },
    [8379] = { xp = 660, reward = { 20707, 20717 } },
    [8380] = { xp = 660, reward = { 20701, 20712 } },
    [8381] = { xp = 660, reward = { 20705, 20716 } },
    [8382] = { xp = 660, reward = { 20704, 20714 } },
    [8384] = { xp = 120, reward = { 50182 } },
    [8385] = { xp = 660 },
    [8386] = { xp = 73, reward = { 50172 } },
    [8388] = { xp = 660 },
    [8389] = { xp = 73, reward = { 50173 } },
    [8390] = { xp = 120, reward = { 50182 } },
    [8391] = { xp = 150, reward = { 50183 } },
    [8392] = { xp = 225, reward = { 50184 } },
    [8393] = { xp = 300, reward = { 50183 } },
    [8394] = { xp = 455, reward = { 50184 } },
    [8395] = { xp = 640, reward = { 50185 } },
    [8396] = { xp = 660 },
    [8397] = { xp = 320, reward = { 50185 } },
    [8398] = { xp = 330 },
    [8399] = { xp = 235, reward = { 50174 } },
    [8400] = { xp = 300, reward = { 50176 } },
    [8401] = { xp = 455, reward = { 50178 } },
    [8402] = { xp = 640, reward = { 50180 } },
    [8403] = { xp = 660 },
    [8404] = { xp = 120, reward = { 50174 } },
    [8405] = { xp = 150, reward = { 50176 } },
    [8406] = { xp = 225, reward = { 50178 } },
    [8407] = { xp = 320, reward = { 50180 } },
    [8408] = { xp = 330 },
    [8410] = { xp = 380 },
    [8411] = { xp = 380 },
    [8412] = { xp = 510 },
    [8413] = { xp = 635, choice = { 20369, 20503, 20556 } },
    [8414] = { xp = 510 },
    [8415] = { xp = 50 },
    [8416] = { xp = 255 },
    [8417] = { xp = 50 },
    [8418] = { xp = 635, reward = { 20620 }, choice = { 20504, 20512, 20505 } },
    [8419] = { xp = 380 },
    [8420] = { xp = 380 },
    [8421] = { xp = 510 },
    [8422] = { xp = 635, choice = { 20536, 20534, 20530 } },
    [8423] = { xp = 510 },
    [8424] = { xp = 315 },
    [8425] = { xp = 635, choice = { 20521, 20130, 20517 } },
    [8426] = { xp = 235, reward = { 50175 } },
    [8427] = { xp = 300, reward = { 50177 } },
    [8428] = { xp = 455, reward = { 50179 } },
    [8429] = { xp = 640, reward = { 50181 } },
    [8430] = { xp = 660 },
    [8431] = { xp = 120, reward = { 50175 } },
    [8432] = { xp = 150, reward = { 50177 } },
    [8433] = { xp = 225, reward = { 50179 } },
    [8434] = { xp = 320, reward = { 50181 } },
    [8435] = { xp = 330 },
    [8436] = { xp = 300, reward = { 50183 } },
    [8437] = { xp = 455, reward = { 50184 } },
    [8438] = { xp = 640, reward = { 50185 } },
    [8439] = { xp = 660 },
    [8440] = { xp = 150, reward = { 50183 } },
    [8441] = { xp = 225, reward = { 50184 } },
    [8442] = { xp = 320, reward = { 50185 } },
    [8443] = { xp = 330 },
    [8446] = { xp = 995 },
    [8447] = { reward = { 20600 } },
    [8460] = { xp = 440, choice = { 21311, 21312 } },
    [8462] = { xp = 550 },
    [8465] = { xp = 550 },
    [8470] = { xp = 5650, reward = { { 13446, 2 }, { 13444, 2 } } },
    [8471] = { xp = 5800, reward = { { 13446, 3 }, { 13444, 3 } } },
    [8492] = { reward = { { 21436, 10 }, 21509 } },
    [8493] = { reward = { 21436, 21509 } },
    [8494] = { reward = { { 21436, 10 }, 21511 } },
    [8495] = { reward = { { 21436, 5 }, 21511 } },
    [8496] = { xp = 65, reward = { 20800, 20805 } },
    [8497] = { xp = 65, reward = { 20800, 21132 } },
    [8498] = { xp = 65, reward = { 20801, 20809 } },
    [8499] = { reward = { { 21436, 10 }, 21513 } },
    [8500] = { reward = { { 21436, 10 }, 21513 } },
    [8501] = { xp = 65, reward = { 20802 } },
    [8502] = { xp = 65, reward = { 20802 } },
    [8503] = { reward = { { 21436, 10 }, 21510 } },
    [8504] = { reward = { { 21436, 3 }, 21510 } },
    [8505] = { reward = { { 21436, 10 }, 21512 } },
    [8506] = { reward = { { 21436, 7 }, 21512 } },
    [8507] = { choice = { 20808, 21132, 20809 } },
    [8508] = { reward = { 20810 } },
    [8509] = { reward = { { 21436, 10 }, 21513 } },
    [8510] = { reward = { { 21436, 10 }, 21513 } },
    [8511] = { reward = { { 21436, 10 }, 21509 } },
    [8512] = { reward = { 21436, 21509 } },
    [8513] = { reward = { { 21436, 10 }, 21510 } },
    [8514] = { reward = { { 21436, 3 }, 21510 } },
    [8515] = { reward = { { 21436, 10 }, 21512 } },
    [8516] = { reward = { { 21436, 7 }, 21512 } },
    [8517] = { reward = { { 21436, 10 }, 21509 } },
    [8518] = { reward = { 21436, 21509 } },
    [8519] = { xp = 660 },
    [8520] = { reward = { { 21436, 10 }, 21511 } },
    [8521] = { reward = { { 21436, 5 }, 21511 } },
    [8522] = { reward = { { 21436, 10 }, 21513 } },
    [8523] = { reward = { { 21436, 10 }, 21513 } },
    [8524] = { reward = { { 21436, 10 }, 21509 } },
    [8525] = { reward = { { 21436, 3 }, 21509 } },
    [8526] = { reward = { { 21436, 10 }, 21511 } },
    [8527] = { reward = { { 21436, 5 }, 21511 } },
    [8528] = { reward = { { 21436, 10 }, 21512 } },
    [8529] = { reward = { { 21436, 7 }, 21512 } },
    [8532] = { reward = { { 21438, 10 }, 21509 } },
    [8533] = { reward = { 21438, 21509 } },
    [8534] = { xp = 65, reward = { 20801, 21133 } },
    [8535] = { xp = 65, reward = { 20801, 20809 } },
    [8536] = { xp = 65, reward = { 20801, 21133 } },
    [8537] = { xp = 65, reward = { 20801, 20809 } },
    [8538] = { xp = 65, reward = { 21508 } },
    [8539] = { xp = 65, reward = { 20802 } },
    [8540] = { xp = 65, reward = { 20800, 21132 } },
    [8541] = { xp = 65, reward = { 20800, 21132 } },
    [8542] = { reward = { { 21438, 10 }, 21510 } },
    [8543] = { reward = { { 21438, 3 }, 21510 } },
    [8544] = { xp = 995, reward = { 21330 } },
    [8545] = { reward = { { 21438, 10 }, 21512 } },
    [8546] = { reward = { { 21438, 7 }, 21512 } },
    [8548] = { xp = 330, choice = { 21178, 21179, 21187 } },
    [8549] = { reward = { { 21438, 10 }, 21509 } },
    [8550] = { reward = { 21438, 21509 } },
    [8551] = { xp = 320, reward = { 11469 } },
    [8552] = { xp = 240 },
    [8553] = { xp = 45 },
    [8554] = { xp = 700, reward = { 4130 } },
    [8555] = { xp = 65 },
    [8556] = { xp = 660, reward = { 21393 } },
    [8557] = { xp = 660, reward = { 21394 } },
    [8558] = { xp = 660, reward = { 21392 } },
    [8559] = { xp = 995, reward = { 21333 } },
    [8560] = { xp = 995, reward = { 21332 } },
    [8561] = { xp = 995, reward = { 21329 } },
    [8562] = { xp = 995, reward = { 21331 } },
    [8572] = { xp = 330, choice = { 21181, 21182, 21183 } },
    [8573] = { choice = { 21188, 21190, 21180 } },
    [8574] = { xp = 330, choice = { 21184, 21185, 21186, 21189 } },
    [8575] = { xp = 660 },
    [8576] = { xp = 65 },
    [8577] = { xp = 660 },
    [8578] = { xp = 830, reward = { { 18253, 3 } } },
    [8579] = { xp = 650 },
    [8580] = { reward = { { 21438, 10 }, 21511 } },
    [8581] = { reward = { { 21438, 5 }, 21511 } },
    [8582] = { reward = { { 21438, 10 }, 21512 } },
    [8583] = { reward = { { 21438, 7 }, 21512 } },
    [8584] = { xp = 65 },
    [8585] = { xp = 660 },
    [8586] = { xp = 660, reward = { 21025, { 21023, 20 } } },
    [8587] = { xp = 660 },
    [8588] = { reward = { { 21438, 10 }, 21511 } },
    [8589] = { reward = { { 21438, 5 }, 21511 } },
    [8590] = { reward = { { 21438, 10 }, 21512 } },
    [8591] = { reward = { { 21438, 7 }, 21512 } },
    [8592] = { xp = 995, choice = { 21348 } },
    [8593] = { xp = 995, choice = { 21352 } },
    [8594] = { xp = 995, choice = { 21350 } },
    [8596] = { xp = 995, choice = { 21349 } },
    [8597] = { xp = 660 },
    [8598] = { xp = 330 },
    [8599] = { xp = 330 },
    [8600] = { reward = { { 21438, 10 }, 21513 } },
    [8601] = { reward = { { 21438, 10 }, 21513 } },
    [8602] = { xp = 995, choice = { 21376 } },
    [8603] = { xp = 995, choice = { 21351 } },
    [8604] = { reward = { { 21438, 10 }, 21510 } },
    [8605] = { reward = { { 21438, 3 }, 21510 } },
    [8606] = { xp = 660 },
    [8607] = { reward = { { 21438, 10 }, 21512 } },
    [8608] = { reward = { { 21438, 7 }, 21512 } },
    [8609] = { reward = { { 21438, 10 }, 21513 } },
    [8610] = { reward = { { 21438, 10 }, 21513 } },
    [8611] = { reward = { { 21438, 10 }, 21510 } },
    [8612] = { reward = { 21438, 21510 } },
    [8613] = { reward = { { 21438, 10 }, 21512 } },
    [8614] = { reward = { { 21438, 7 }, 21512 } },
    [8615] = { reward = { { 21438, 10 }, 21513 } },
    [8616] = { reward = { { 21438, 10 }, 21513 } },
    [8619] = { reward = { 21100 } },
    [8620] = { xp = 660, reward = { 21517 } },
    [8621] = { xp = 995, choice = { 21373 } },
    [8622] = { xp = 995, choice = { 21374 } },
    [8623] = { xp = 995, choice = { 21372 } },
    [8624] = { xp = 995, choice = { 21375 } },
    [8625] = { xp = 995, choice = { 21345 } },
    [8626] = { xp = 995, reward = { 21365 } },
    [8627] = { xp = 995, choice = { 21389 } },
    [8628] = { xp = 995, choice = { 21387 } },
    [8629] = { xp = 995, choice = { 21390 } },
    [8630] = { xp = 995, choice = { 21391 } },
    [8631] = { xp = 995, choice = { 21346 } },
    [8632] = { xp = 995, choice = { 21347 } },
    [8633] = { xp = 995, choice = { 21343 } },
    [8634] = { xp = 995, choice = { 21344 } },
    [8635] = { reward = { 21100 } },
    [8636] = { reward = { 21100 } },
    [8637] = { xp = 995, reward = { 21359 } },
    [8638] = { xp = 995, reward = { 21364 } },
    [8639] = { xp = 995, reward = { 21360 } },
    [8640] = { xp = 995, reward = { 21362 } },
    [8641] = { xp = 995, reward = { 21361 } },
    [8642] = { reward = { 21100 } },
    [8643] = { reward = { 21100 } },
    [8644] = { reward = { 21100 } },
    [8645] = { reward = { 21100 } },
    [8646] = { reward = { 21100 } },
    [8647] = { reward = { 21100 } },
    [8648] = { reward = { 21100 } },
    [8649] = { reward = { 21100 } },
    [8650] = { reward = { 21100 } },
    [8651] = { reward = { 21100 } },
    [8652] = { reward = { 21100 } },
    [8653] = { reward = { 21100 } },
    [8654] = { reward = { 21100 } },
    [8655] = { xp = 995, choice = { 21388 } },
    [8656] = { xp = 995, reward = { 21370 } },
    [8657] = { xp = 995, reward = { 21366 } },
    [8658] = { xp = 995, reward = { 21368 } },
    [8659] = { xp = 995, reward = { 21367 } },
    [8660] = { xp = 995, choice = { 21338 } },
    [8661] = { xp = 995, choice = { 21334 } },
    [8662] = { xp = 995, choice = { 21337 } },
    [8663] = { xp = 995, choice = { 21336 } },
    [8664] = { xp = 995, choice = { 21335 } },
    [8665] = { xp = 995, choice = { 21355 } },
    [8666] = { xp = 995, choice = { 21357 } },
    [8667] = { xp = 995, choice = { 21353 } },
    [8668] = { xp = 995, choice = { 21356 } },
    [8669] = { xp = 995, choice = { 21354 } },
    [8670] = { reward = { 21100 } },
    [8671] = { reward = { 21100 } },
    [8672] = { reward = { 21100 } },
    [8673] = { reward = { 21100 } },
    [8674] = { reward = { 21100 } },
    [8675] = { reward = { 21100 } },
    [8676] = { reward = { 21100 } },
    [8677] = { reward = { 21100 } },
    [8678] = { reward = { 21100 } },
    [8679] = { reward = { 21100 } },
    [8680] = { reward = { 21100 } },
    [8681] = { reward = { 21100 } },
    [8682] = { reward = { 21100 } },
    [8683] = { reward = { 21100 } },
    [8684] = { reward = { 21100 } },
    [8685] = { reward = { 21100 } },
    [8686] = { reward = { 21100 } },
    [8687] = { xp = 65, reward = { 20802 } },
    [8688] = { reward = { 21100 } },
    [8689] = { xp = 660, reward = { 21412 } },
    [8690] = { xp = 660, reward = { 21400 } },
    [8691] = { xp = 660, reward = { 21415 } },
    [8692] = { xp = 660, reward = { 21409 } },
    [8693] = { xp = 660, reward = { 21406 } },
    [8694] = { xp = 660, reward = { 21418 } },
    [8695] = { xp = 660, reward = { 21397 } },
    [8696] = { xp = 660, reward = { 21403 } },
    [8697] = { xp = 660, reward = { 21411 } },
    [8698] = { xp = 660, reward = { 21399 } },
    [8699] = { xp = 660, reward = { 21414 } },
    [8700] = { xp = 660, reward = { 21408 } },
    [8701] = { xp = 660, reward = { 21405 } },
    [8702] = { xp = 660, reward = { 21417 } },
    [8703] = { xp = 660, reward = { 21396 } },
    [8704] = { xp = 660, reward = { 21402 } },
    [8705] = { xp = 660, reward = { 21410 } },
    [8706] = { xp = 660, reward = { 21398 } },
    [8707] = { xp = 660, reward = { 21413 } },
    [8708] = { xp = 660, reward = { 21407 } },
    [8709] = { xp = 660, reward = { 21404 } },
    [8710] = { xp = 660, reward = { 21416 } },
    [8711] = { xp = 660, reward = { 21395 } },
    [8712] = { xp = 660, reward = { 21401 } },
    [8713] = { reward = { 21100 } },
    [8714] = { reward = { 21100 } },
    [8715] = { reward = { 21100 } },
    [8716] = { reward = { 21100 } },
    [8717] = { reward = { 21100 } },
    [8718] = { reward = { 21100 } },
    [8719] = { reward = { 21100 } },
    [8720] = { reward = { 21100 } },
    [8721] = { reward = { 21100 } },
    [8722] = { reward = { 21100 } },
    [8723] = { reward = { 21100 } },
    [8724] = { reward = { 21100 } },
    [8725] = { reward = { 21100 } },
    [8726] = { reward = { 21100 } },
    [8727] = { reward = { 21100 } },
    [8728] = { xp = 660 },
    [8729] = { xp = 995, choice = { 21526, 21527 } },
    [8730] = { xp = 995, choice = { 21530, 21529 } },
    [8731] = { choice = { 20808, 21266, 20809 } },
    [8732] = { reward = { 20810 } },
    [8734] = { xp = 165 },
    [8735] = { xp = 660 },
    [8736] = { xp = 995, choice = { 21531, 21532 } },
    [8737] = { xp = 65, reward = { 20801, 21133 } },
    [8738] = { xp = 65, reward = { 20801, 21133 } },
    [8739] = { xp = 65, reward = { 20801, 20809 } },
    [8740] = { xp = 65, reward = { 20801, 21133 } },
    [8741] = { xp = 660 },
    [8742] = { xp = 995, reward = { 21175 } },
    [8743] = { reward = { 21176 } },
    [8745] = { xp = 660, choice = { 21523, 21522, 21521, 21520 } },
    [8747] = { xp = 660, reward = { 21196 } },
    [8748] = { xp = 660, reward = { 21197 } },
    [8749] = { xp = 660, reward = { 21198 } },
    [8750] = { xp = 660, reward = { 21199 } },
    [8751] = { xp = 995, reward = { 21200 } },
    [8752] = { xp = 660, reward = { 21201 } },
    [8753] = { xp = 660, reward = { 21202 } },
    [8754] = { xp = 660, reward = { 21203 } },
    [8755] = { xp = 660, reward = { 21204 } },
    [8756] = { xp = 995, reward = { 21205 } },
    [8757] = { xp = 660, reward = { 21206 } },
    [8758] = { xp = 660, reward = { 21207 } },
    [8759] = { xp = 660, reward = { 21208 } },
    [8760] = { xp = 660, reward = { 21209 } },
    [8761] = { xp = 995, reward = { 21210 } },
    [8764] = { choice = { 21210, 21205 } },
    [8765] = { choice = { 21200, 21205 } },
    [8766] = { choice = { 21200, 21210 } },
    [8770] = { xp = 65, reward = { 20802 } },
    [8771] = { xp = 65, reward = { 20802 } },
    [8772] = { xp = 65, reward = { 20802 } },
    [8773] = { xp = 65, reward = { 20802 } },
    [8774] = { xp = 65, reward = { 20802 } },
    [8775] = { xp = 65, reward = { 20802 } },
    [8776] = { xp = 65, reward = { 20802 } },
    [8777] = { xp = 65, reward = { 20802 } },
    [8778] = { xp = 65, reward = { 20800, 20805 } },
    [8779] = { xp = 65, reward = { 20800, 20805 } },
    [8780] = { xp = 65, reward = { 20800, 20805 } },
    [8781] = { xp = 65, reward = { 20800, 20805 } },
    [8782] = { xp = 65, reward = { 20800, 21132 } },
    [8783] = { xp = 65, reward = { 20800, 21132 } },
    [8785] = { xp = 65, reward = { 20800, 21386 } },
    [8786] = { xp = 65, reward = { 20800, 21386 } },
    [8787] = { xp = 65, reward = { 20800, 21386 } },
    [8789] = { choice = { 21242, 21272, 21244, 21269 } },
    [8790] = { choice = { 21273, 21275, 21268 } },
    [8791] = { xp = 995, choice = { 21504, 21507, 21505, 21506 } },
    [8792] = { xp = 650 },
    [8793] = { xp = 650 },
    [8794] = { xp = 650 },
    [8795] = { xp = 650 },
    [8796] = { xp = 650 },
    [8797] = { xp = 650 },
    [8801] = { xp = 995 },
    [8802] = { xp = 995, choice = { 21712, 21710, 21709 } },
    [8804] = { xp = 65, reward = { 20800, 21266 } },
    [8805] = { xp = 65, reward = { 20800, 21266 } },
    [8806] = { xp = 65, reward = { 20800, 21266 } },
    [8807] = { xp = 65, reward = { 20800, 21386 } },
    [8808] = { xp = 65, reward = { 20800, 21266 } },
    [8809] = { xp = 65, reward = { 20800, 21266 } },
    [8810] = { xp = 65, reward = { 20800, 21386 } },
    [8829] = { xp = 65, reward = { 21515 } },
    [8846] = { reward = { 21509 } },
    [8847] = { reward = { 21510 } },
    [8848] = { reward = { 21511 } },
    [8849] = { reward = { 21512 } },
    [8850] = { reward = { 21513 } },
    [8851] = { reward = { 21509 } },
    [8852] = { reward = { 21510 } },
    [8853] = { reward = { 21511 } },
    [8854] = { reward = { 21512 } },
    [8855] = { reward = { 21513 } },
    [8857] = { xp = 995, reward = { 21528 } },
    [8858] = { xp = 995, reward = { 21528 } },
    [8859] = { xp = 995, reward = { 21528 } },
    [8862] = { reward = { 21713, 21640 } },
    [8863] = { reward = { { 21537, 8 } } },
    [8864] = { reward = { 21640 }, choice = { 21157, 21538, 21539 } },
    [8865] = { reward = { 21640 }, choice = { 21541, 21544, 21543 } },
    [8866] = { reward = { 21100 } },
    [8867] = { reward = { 21711 } },
    [8868] = { xp = 660 },
    [8876] = { reward = { 21740, 21640 } },
    [8877] = { reward = { 21738, 21640 } },
    [8878] = { reward = { 21640 }, choice = { 21722, 21723 } },
    [8879] = { reward = { 21742, 21640 } },
    [8880] = { reward = { 21741, 21640 } },
    [8881] = { reward = { 21743, 21640 } },
    [8882] = { reward = { 21737, 21640 } },
    [8883] = { xp = 65 },
    [8893] = { reward = { 8647 } },
    [8905] = { xp = 660, reward = { 22108 } },
    [8906] = { xp = 660, reward = { 22011 } },
    [8907] = { xp = 660, reward = { 22063 } },
    [8908] = { xp = 660, reward = { 22088 } },
    [8909] = { xp = 660, reward = { 22079 } },
    [8910] = { xp = 660, reward = { 22004 } },
    [8911] = { xp = 660, reward = { 22071 } },
    [8912] = { xp = 660, reward = { 21996 } },
    [8913] = { xp = 660, reward = { 22108 } },
    [8914] = { xp = 660, reward = { 22011 } },
    [8915] = { xp = 660, reward = { 22063 } },
    [8916] = { xp = 660, reward = { 22079 } },
    [8917] = { reward = { 22004 } },
    [8918] = { xp = 660, reward = { 22095 } },
    [8919] = { xp = 660, reward = { 22071 } },
    [8920] = { xp = 660, reward = { 21996 } },
    [8921] = { xp = 660, reward = { 22320 } },
    [8922] = { xp = 660 },
    [8923] = { xp = 660 },
    [8924] = { xp = 660 },
    [8925] = { xp = 660 },
    [8926] = { xp = 995, reward = { 22106, 22110 } },
    [8927] = { xp = 995, reward = { 22106, 22110 } },
    [8928] = { xp = 330 },
    [8929] = { xp = 660 },
    [8930] = { xp = 660 },
    [8931] = { xp = 995, reward = { 22010, 22015 } },
    [8932] = { xp = 995, reward = { 22062, 22066 } },
    [8933] = { xp = 995, reward = { 22086, 22090 } },
    [8934] = { xp = 995, reward = { 22078, 22081 } },
    [8935] = { xp = 995, reward = { 22002, 22006 } },
    [8936] = { xp = 995, reward = { 22070, 22077 } },
    [8937] = { xp = 995, reward = { 21994, 21998 } },
    [8938] = { xp = 995, reward = { 22010, 22015 } },
    [8939] = { xp = 995, reward = { 22062, 22066 } },
    [8940] = { xp = 995, reward = { 22078, 22081 } },
    [8941] = { xp = 995, reward = { 22006, 22002 } },
    [8942] = { xp = 995, reward = { 22098, 22099 } },
    [8943] = { xp = 995, reward = { 22070, 22077 } },
    [8944] = { xp = 995, reward = { 21994, 21998 } },
    [8945] = { xp = 830, reward = { 22137 } },
    [8946] = { xp = 660 },
    [8947] = { xp = 660 },
    [8948] = { xp = 660 },
    [8949] = { xp = 660, choice = { 22150, 22149 } },
    [8950] = { xp = 660 },
    [8951] = { xp = 995, reward = { 22107, 22111, 22112 } },
    [8952] = { xp = 995, reward = { 22061, 22017, 22016 } },
    [8953] = { xp = 995, reward = { 22064, 22067, 22068 } },
    [8954] = { xp = 995, reward = { 22087, 22092, 22093 } },
    [8955] = { xp = 995, reward = { 22084, 22085, 22082 } },
    [8956] = { xp = 995, reward = { 22003, 22007, 22008 } },
    [8957] = { xp = 995, reward = { 22096, 22100, 22101 } },
    [8958] = { xp = 995, reward = { 22076, 22072, 22073 } },
    [8959] = { xp = 995, reward = { 21995, 22000, 22001 } },
    [8960] = { xp = 165 },
    [8961] = { xp = 660 },
    [8962] = { xp = 660 },
    [8963] = { xp = 660 },
    [8964] = { xp = 660 },
    [8965] = { xp = 660 },
    [8966] = { xp = 830 },
    [8967] = { xp = 830 },
    [8968] = { xp = 830 },
    [8969] = { xp = 830 },
    [8977] = { xp = 660 },
    [8978] = { xp = 660 },
    [8985] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8986] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8987] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8988] = { xp = 660, choice = { { 22192, 3 }, { 22193, 3 } } },
    [8989] = { xp = 830 },
    [8990] = { xp = 830 },
    [8991] = { xp = 830 },
    [8992] = { xp = 830 },
    [8994] = { xp = 660 },
    [8995] = { xp = 995 },
    [8996] = { xp = 65, reward = { 22057, 22344 } },
    [8997] = { xp = 65 },
    [8998] = { xp = 65 },
    [8999] = { xp = 165, reward = { 22109, 22113 } },
    [9000] = { xp = 165, reward = { 22013, 22060 } },
    [9001] = { xp = 165, reward = { 22065, 22069 } },
    [9002] = { xp = 165, reward = { 22091, 22089 } },
    [9003] = { xp = 165, reward = { 22080, 22083 } },
    [9004] = { xp = 165, reward = { 22005, 22009 } },
    [9005] = { xp = 165, reward = { 22074, 22075 } },
    [9006] = { xp = 165, reward = { 21999, 21997 } },
    [9007] = { xp = 165, reward = { 22109, 22113 } },
    [9008] = { xp = 165, reward = { 22013, 22060 } },
    [9009] = { xp = 165, reward = { 22080, 22083 } },
    [9010] = { xp = 165, reward = { 22005, 22009 } },
    [9011] = { xp = 165, reward = { 22097, 22102 } },
    [9012] = { xp = 165, reward = { 22074, 22075 } },
    [9013] = { xp = 165, reward = { 21999, 21997 } },
    [9014] = { xp = 165, reward = { 22065, 22069 } },
    [9015] = { xp = 660 },
    [9016] = { xp = 995, reward = { 22107, 22111, 22112 } },
    [9017] = { xp = 995, reward = { 22061, 22017, 22016 } },
    [9018] = { xp = 995, reward = { 22064, 22067, 22068 } },
    [9019] = { xp = 995, reward = { 22084, 22085, 22082 } },
    [9020] = { xp = 995, reward = { 22003, 22007, 22008 } },
    [9021] = { xp = 995, reward = { 22076, 22072, 22073 } },
    [9022] = { xp = 995, reward = { 21995, 22000, 22001 } },
    [9023] = { xp = 660, choice = { 22378, 22379, 22377, 22348, 22347, 22380 } },
    [9032] = { xp = 165 },
    [9033] = { xp = 660 },
    [9034] = { choice = { 22416 } },
    [9036] = { choice = { 22417 } },
    [9037] = { choice = { 22418 } },
    [9038] = { choice = { 22419 } },
    [9039] = { choice = { 22420 } },
    [9040] = { choice = { 22421 } },
    [9041] = { choice = { 22422 } },
    [9042] = { choice = { 22423 } },
    [9043] = { choice = { 22425 } },
    [9044] = { choice = { 22427 } },
    [9045] = { choice = { 22428 } },
    [9046] = { choice = { 22429 } },
    [9047] = { choice = { 22430 } },
    [9048] = { choice = { 22426 } },
    [9049] = { choice = { 22431 } },
    [9050] = { choice = { 22424 } },
    [9051] = { xp = 510 },
    [9052] = { xp = 510, reward = { { 13446, 2 } } },
    [9053] = { xp = 635, choice = { 22274, 22272, 22458 } },
    [9054] = { reward = { 22436 } },
    [9055] = { reward = { 22437 } },
    [9056] = { reward = { 22438 } },
    [9057] = { reward = { 22439 } },
    [9058] = { reward = { 22440 } },
    [9059] = { reward = { 22441 } },
    [9060] = { reward = { 22442 } },
    [9061] = { reward = { 22443 } },
    [9063] = { xp = 50 },
    [9068] = { choice = { 22464 } },
    [9069] = { choice = { 22465 } },
    [9070] = { choice = { 22466 } },
    [9071] = { choice = { 22467 } },
    [9072] = { choice = { 22468 } },
    [9073] = { choice = { 22469 } },
    [9074] = { choice = { 22470 } },
    [9075] = { choice = { 22471 } },
    [9077] = { reward = { 22476 } },
    [9078] = { reward = { 22477 } },
    [9079] = { reward = { 22478 } },
    [9080] = { reward = { 22479 } },
    [9081] = { reward = { 22480 } },
    [9082] = { reward = { 22481 } },
    [9083] = { reward = { 22482 } },
    [9084] = { reward = { 22483 } },
    [9086] = { choice = { 22488 } },
    [9087] = { choice = { 22489 } },
    [9088] = { choice = { 22490 } },
    [9089] = { choice = { 22491 } },
    [9090] = { choice = { 22492 } },
    [9091] = { choice = { 22493 } },
    [9092] = { choice = { 22494 } },
    [9093] = { choice = { 22495 } },
    [9095] = { choice = { 22496 } },
    [9096] = { choice = { 22497 } },
    [9097] = { choice = { 22498 } },
    [9098] = { choice = { 22499 } },
    [9099] = { choice = { 22500 } },
    [9100] = { choice = { 22501 } },
    [9101] = { choice = { 22502 } },
    [9102] = { choice = { 22503 } },
    [9103] = { choice = { 22504 } },
    [9104] = { choice = { 22505 } },
    [9105] = { choice = { 22506 } },
    [9106] = { choice = { 22507 } },
    [9107] = { choice = { 22508 } },
    [9108] = { choice = { 22509 } },
    [9109] = { choice = { 22510 } },
    [9110] = { choice = { 22511 } },
    [9111] = { choice = { 22512 } },
    [9112] = { choice = { 22513 } },
    [9113] = { choice = { 22514 } },
    [9114] = { choice = { 22515 } },
    [9115] = { choice = { 22516 } },
    [9116] = { choice = { 22517 } },
    [9117] = { choice = { 22518 } },
    [9118] = { choice = { 22519 } },
    [9120] = { xp = 995, choice = { 23206, 23207 } },
    [9124] = { xp = 6600, reward = { 22524 } },
    [9125] = { reward = { 22524 } },
    [9126] = { xp = 6600, reward = { 22524 } },
    [9127] = { reward = { 22524 } },
    [9128] = { xp = 6600, reward = { 22523 } },
    [9129] = { reward = { 22523 } },
    [9131] = { xp = 6600, reward = { 22523 } },
    [9132] = { reward = { 22523 } },
    [9136] = { xp = 6600, choice = { 22524, 22523 } },
    [9137] = { choice = { 22523, 22524 } },
    [9141] = { xp = 3300, reward = { 22568 } },
    [9142] = { reward = { 22568 } },
    [9165] = { choice = { 22523, 22524 } },
    [9178] = { choice = { 22524, 22523 } },
    [9179] = { choice = { 22524, 22523 } },
    [9181] = { choice = { 22524, 22523 } },
    [9182] = { choice = { 22524, 22523 } },
    [9183] = { choice = { 22524, 22523 } },
    [9184] = { choice = { 22524, 22523 } },
    [9185] = { choice = { 22524, 22523 } },
    [9186] = { choice = { 22524, 22523 } },
    [9187] = { choice = { 22524, 22523 } },
    [9188] = { choice = { 22524, 22523 } },
    [9190] = { choice = { 22524, 22523 } },
    [9191] = { choice = { 22524, 22523 } },
    [9194] = { choice = { 22524, 22523 } },
    [9195] = { choice = { 22524, 22523 } },
    [9196] = { choice = { 22524, 22523 } },
    [9197] = { choice = { 22524, 22523 } },
    [9198] = { choice = { 22524, 22523 } },
    [9200] = { choice = { 22524, 22523 } },
    [9201] = { choice = { 22524, 22523 } },
    [9202] = { choice = { 22524, 22523 } },
    [9203] = { choice = { 22524, 22523 } },
    [9204] = { choice = { 22524, 22523 } },
    [9205] = { choice = { 22524, 22523 } },
    [9206] = { choice = { 22524, 22523 } },
    [9211] = { reward = { 22636 } },
    [9213] = { reward = { 22638 } },
    [9221] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9222] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9223] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9224] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9225] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9226] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9227] = { choice = { 22681, 22680, 22688, 22679, 22690, 22689 } },
    [9228] = { choice = { 22657, 22667, 22668, 22659, 22678, 22656 } },
    [9230] = { reward = { 22707 } },
    [9232] = { choice = { 22700, 22699, 22702, 22701 } },
    [9234] = { reward = { 22670 } },
    [9235] = { reward = { 22671 } },
    [9236] = { reward = { 22669 } },
    [9237] = { reward = { 22658 } },
    [9238] = { reward = { 22655 } },
    [9239] = { reward = { 22654 } },
    [9240] = { reward = { 22652 } },
    [9241] = { reward = { 22663 } },
    [9242] = { reward = { 22662 } },
    [9243] = { reward = { 22661 } },
    [9244] = { reward = { 22665 } },
    [9245] = { reward = { 22666 } },
    [9246] = { reward = { 22664 } },
    [9248] = { reward = { 22725 } },
    [9250] = { xp = 660 },
    [9251] = { xp = 660 },
    [9257] = { xp = 1430, reward = { 22631 } },
    [9269] = { xp = 995, reward = { 22632 } },
    [9270] = { xp = 995, reward = { 22589 } },
    [9271] = { xp = 995, reward = { 22630 } },
    [9272] = { reward = { 22746 } },
    [9319] = { xp = 495, reward = { 23083, { 23247, 10 } } },
    [9322] = { xp = 3300, reward = { 23379, { 23247, 10 } } },
    [9323] = { xp = 3300, reward = { 23324, { 23247, 10 } } },
    [9324] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9325] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9326] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9330] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9331] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9332] = { xp = 4950, reward = { { 23247, 25 } }, choice = { { 23435, 5 }, { 23327, 5 }, { 23326, 5 }, { 23211, 5 } } },
    [9339] = { xp = 4950, reward = { 23323 } },
    [9362] = { xp = 6600 },
    [9364] = { xp = 6600 },
    [9365] = { xp = 4950, reward = { 23323 } },
    [9367] = { xp = 650, reward = { { 23247, 10 }, { 23246, 10 } } },
    [9368] = { xp = 650, reward = { { 23247, 10 }, { 23246, 10 } } },
    [9386] = { reward = { { 23247, 10 } } },
    [9388] = { xp = 1500, choice = { { 23435, 5 }, { 23327, 4 }, { 23326, 5 }, { 23211, 5 } } },
    [9389] = { xp = 1500, choice = { { 23435, 5 }, { 23327, 4 }, { 23326, 5 }, { 23211, 5 } } },
    [9419] = { xp = 6600, choice = { { 13446, 2 }, { 13444, 2 } } },
    [9422] = { xp = 6600, choice = { { 13446, 2 }, { 13444, 2 } } },
    [9664] = { xp = 660 },
    [9665] = { xp = 660 },
    [39000] = { xp = 1040, reward = { 51715 } },
    [39001] = { xp = 2375 },
    [39982] = { xp = 50 },
    [39983] = { xp = 50 },
    [39984] = { xp = 50, reward = { 41059 } },
    [39986] = { xp = 50 },
    [39987] = { xp = 50 },
    [39988] = { xp = 50 },
    [39989] = { xp = 50, reward = { 41059 } },
    [39991] = { xp = 420 },
    [39992] = { xp = 420 },
    [39994] = { xp = 10 },
    [39995] = { xp = 200 },
    [39996] = { xp = 200 },
    [39997] = { xp = 10 },
    [39998] = { xp = 200 },
    [39999] = { xp = 400, reward = { 40065 } },
    [40001] = { xp = 9100 },
    [40002] = { xp = 8400 },
    [40003] = { xp = 9100 },
    [40005] = { xp = 6000, reward = { { 50741, 20 } } },
    [40006] = { xp = 6000, reward = { { 50739, 20 } } },
    [40014] = { xp = 1950 },
    [40015] = { xp = 2350, reward = { 60525 } },
    [40016] = { xp = 2100 },
    [40017] = { xp = 2000 },
    [40018] = { xp = 2475 },
    [40019] = { xp = 2100 },
    [40020] = { xp = 1950 },
    [40021] = { xp = 2000 },
    [40022] = { xp = 2500, reward = { 60124 } },
    [40023] = { xp = 175 },
    [40024] = { xp = 1950 },
    [40025] = { xp = 2250 },
    [40026] = { xp = 850, reward = { 60126 } },
    [40027] = { xp = 2250 },
    [40028] = { xp = 2800, reward = { 60129 } },
    [40029] = { xp = 2700 },
    [40030] = { xp = 2475, choice = { 60131, 60132 } },
    [40031] = { xp = 2350 },
    [40032] = { xp = 2350 },
    [40033] = { xp = 5000 },
    [40034] = { xp = 750 },
    [40035] = { xp = 6000 },
    [40036] = { xp = 5600, reward = { 60138 } },
    [40037] = { xp = 5700 },
    [40038] = { xp = 5700 },
    [40039] = { xp = 6000 },
    [40040] = { xp = 250 },
    [40041] = { xp = 5450 },
    [40042] = { xp = 1000 },
    [40043] = { xp = 250 },
    [40044] = { xp = 5650 },
    [40045] = { xp = 450 },
    [40046] = { xp = 5650 },
    [40047] = { xp = 3250 },
    [40048] = { xp = 1250 },
    [40051] = { xp = 500 },
    [40052] = { xp = 500 },
    [40053] = { xp = 500 },
    [40054] = { xp = 500 },
    [40055] = { xp = 500 },
    [40056] = { xp = 5000 },
    [40057] = { xp = 6250, reward = { 60152, 60153 } },
    [40061] = { xp = 6600, reward = { 40061 } },
    [40062] = { xp = 6500 },
    [40063] = { xp = 5650 },
    [40064] = { xp = 6000, reward = { 60161 } },
    [40065] = { xp = 5500 },
    [40066] = { xp = 5500 },
    [40067] = { xp = 400 },
    [40068] = { xp = 1000, choice = { 60164, 60165 } },
    [40071] = { xp = 600 },
    [40072] = { xp = 2750 },
    [40073] = { xp = 2500 },
    [40074] = { xp = 450 },
    [40075] = { xp = 1850, reward = { 60169 } },
    [40076] = { xp = 2650 },
    [40077] = { xp = 2750 },
    [40078] = { xp = 2750 },
    [40079] = { xp = 2750 },
    [40080] = { xp = 200 },
    [40081] = { xp = 1150 },
    [40082] = { xp = 1450 },
    [40083] = { xp = 950 },
    [40084] = { xp = 1450, reward = { { 3385, 3 } }, choice = { 60379, 60380 } },
    [40085] = { xp = 1050 },
    [40086] = { xp = 200 },
    [40087] = { xp = 980 },
    [40088] = { xp = 1250 },
    [40089] = { xp = 2750 },
    [40090] = { xp = 2750, reward = { 60179 } },
    [40091] = { xp = 3450, choice = { 60180, 60181, 60182, 60183 } },
    [40092] = { xp = 4450 },
    [40093] = { xp = 4450 },
    [40094] = { xp = 4850, reward = { 60187 } },
    [40095] = { xp = 2950 },
    [40096] = { xp = 1150 },
    [40097] = { xp = 1150 },
    [40098] = { xp = 400 },
    [40099] = { xp = 1500 },
    [40100] = { xp = 660 },
    [40101] = { xp = 6600 },
    [40102] = { xp = 660 },
    [40103] = { xp = 6600 },
    [40104] = { xp = 660 },
    [40105] = { xp = 6600 },
    [40106] = { xp = 660 },
    [40107] = { xp = 9950 },
    [40108] = { xp = 660 },
    [40109] = { xp = 6600 },
    [40110] = { xp = 660 },
    [40111] = { xp = 6600 },
    [40112] = { xp = 660 },
    [40113] = { xp = 6600 },
    [40114] = { xp = 660 },
    [40115] = { xp = 9950 },
    [40120] = { xp = 1350 },
    [40121] = { xp = 1650, reward = { 60112 } },
    [40122] = { xp = 2175 },
    [40123] = { xp = 5100 },
    [40124] = { xp = 6000 },
    [40125] = { xp = 2150 },
    [40126] = { xp = 2150 },
    [40127] = { xp = 7150, choice = { 60116, 60117, 60118 } },
    [40128] = { xp = 1075 },
    [40129] = { xp = 4075 },
    [40130] = { xp = 1075 },
    [40131] = { xp = 4075 },
    [40132] = { xp = 8075, reward = { 60518 } },
    [40133] = { xp = 8075, reward = { 60518 } },
    [40136] = { xp = 950 },
    [40137] = { xp = 1100 },
    [40138] = { xp = 1900 },
    [40139] = { xp = 1500 },
    [40140] = { xp = 1900 },
    [40141] = { xp = 4650 },
    [40142] = { xp = 4850 },
    [40143] = { xp = 4850 },
    [40144] = { xp = 6350, choice = { 60209, 60210, 60211 } },
    [40145] = { xp = 400 },
    [40146] = { xp = 400 },
    [40147] = { xp = 3650, choice = { 60213, 60214, 60215, 60216 } },
    [40148] = { xp = 4800 },
    [40149] = { xp = 4800 },
    [40150] = { xp = 5000, choice = { 60220, 60221 } },
    [40151] = { xp = 5200, choice = { 60223, 60224 } },
    [40152] = { xp = 4900 },
    [40153] = { xp = 4650 },
    [40155] = { xp = 4900 },
    [40156] = { xp = 5300, choice = { 60228, 60229 } },
    [40157] = { xp = 6000 },
    [40158] = { xp = 4800 },
    [40159] = { xp = 5600, choice = { 60233, 60234 } },
    [40160] = { xp = 4750 },
    [40161] = { xp = 4800, reward = { 60237 } },
    [40162] = { xp = 4650, reward = { 60239 } },
    [40163] = { xp = 300 },
    [40164] = { xp = 300 },
    [40165] = { xp = 4750 },
    [40166] = { xp = 400 },
    [40167] = { xp = 400 },
    [40168] = { xp = 400 },
    [40169] = { xp = 450 },
    [40170] = { xp = 4750 },
    [40171] = { xp = 450 },
    [40172] = { xp = 300 },
    [40173] = { xp = 750 },
    [40174] = { xp = 750 },
    [40175] = { xp = 2850 },
    [40176] = { xp = 4650 },
    [40177] = { xp = 4700 },
    [40178] = { xp = 750 },
    [40179] = { xp = 1250 },
    [40180] = { xp = 1250 },
    [40183] = { xp = 1000 },
    [40184] = { xp = 500 },
    [40185] = { xp = 1250 },
    [40186] = { xp = 1250 },
    [40187] = { xp = 750 },
    [40188] = { xp = 3700 },
    [40189] = { xp = 4750 },
    [40190] = { xp = 4700 },
    [40191] = { xp = 4650 },
    [40192] = { xp = 1030 },
    [40193] = { xp = 1300 },
    [40194] = { xp = 4900 },
    [40195] = { xp = 6100, choice = { 60268, 60269 } },
    [40196] = { xp = 6100, reward = { 51892 } },
    [40197] = { xp = 1300 },
    [40198] = { xp = 3350, reward = { 60272 } },
    [40199] = { xp = 4750 },
    [40200] = { xp = 6150, choice = { 60274, 60275 } },
    [40201] = { xp = 500 },
    [40202] = { xp = 500 },
    [40203] = { xp = 4500, choice = { 60277, 60278 } },
    [40204] = { xp = 500 },
    [40205] = { xp = 4500, reward = { 60279 } },
    [40206] = { xp = 2250 },
    [40207] = { xp = 2250 },
    [40208] = { xp = 3250 },
    [40209] = { xp = 3250, choice = { 60283, 60284, 60285, 60286 } },
    [40210] = { xp = 400 },
    [40211] = { xp = 4150 },
    [40212] = { xp = 2100 },
    [40213] = { xp = 6250 },
    [40214] = { xp = 6550, choice = { 83513, 83514, 83515 } },
    [40216] = { xp = 950 },
    [40217] = { xp = 800 },
    [40218] = { xp = 4750 },
    [40219] = { xp = 4950, reward = { 60300 } },
    [40220] = { xp = 400 },
    [40221] = { choice = { 23122, 23123 } },
    [40222] = { xp = 1350 },
    [40223] = { xp = 2850 },
    [40224] = { xp = 1050 },
    [40225] = { xp = 1050 },
    [40226] = { xp = 3450, choice = { 60307, 60308, 60309 } },
    [40227] = { xp = 1850 },
    [40228] = { xp = 2750 },
    [40229] = { xp = 2750 },
    [40230] = { xp = 1300 },
    [40231] = { xp = 450 },
    [40232] = { xp = 450 },
    [40233] = { xp = 3550, choice = { 60316, 60317, 60318 } },
    [40234] = { xp = 800 },
    [40235] = { xp = 5850 },
    [40236] = { xp = 450 },
    [40237] = { xp = 7000 },
    [40238] = { xp = 6250 },
    [40239] = { xp = 8250 },
    [40240] = { xp = 300 },
    [40241] = { xp = 8500 },
    [40242] = { xp = 5650 },
    [40243] = { xp = 5800 },
    [40244] = { xp = 5000 },
    [40245] = { xp = 5450 },
    [40246] = { xp = 5650 },
    [40247] = { xp = 370 },
    [40248] = { xp = 8400 },
    [40249] = { xp = 8400 },
    [40250] = { xp = 4200 },
    [40251] = { xp = 2150 },
    [40252] = { xp = 3700 },
    [40253] = { xp = 6500 },
    [40254] = { xp = 7200, choice = { 60333, 60334 } },
    [40255] = { xp = 600 },
    [40256] = { xp = 5800 },
    [40257] = { xp = 5800 },
    [40258] = { xp = 5400 },
    [40259] = { xp = 8500, reward = { 81060 } },
    [40260] = { xp = 1000 },
    [40261] = { xp = 850 },
    [40262] = { xp = 4200 },
    [40263] = { xp = 10000, choice = { 60338, 60339 } },
    [40264] = { xp = 450 },
    [40265] = { xp = 4800 },
    [40266] = { xp = 4800 },
    [40267] = { xp = 3050 },
    [40268] = { xp = 4750 },
    [40269] = { xp = 4850 },
    [40270] = { xp = 6250 },
    [40271] = { xp = 850 },
    [40272] = { xp = 6150, choice = { 60346, 60347, 60348 } },
    [40274] = { xp = 4400, reward = { 6256 } },
    [40275] = { xp = 4700 },
    [40276] = { xp = 5100, choice = { 60220, 60221 } },
    [40277] = { xp = 1750, choice = { 60173, 60175 } },
    [40278] = { xp = 110 },
    [40279] = { xp = 110 },
    [40280] = { xp = 270 },
    [40281] = { xp = 970 },
    [40282] = { xp = 970, choice = { 60392, 60393 } },
    [40283] = { xp = 4950, choice = { 60394, 60395 } },
    [40284] = { xp = 4850 },
    [40285] = { xp = 4600 },
    [40286] = { xp = 5150 },
    [40287] = { xp = 5600 },
    [40288] = { xp = 5250 },
    [40289] = { xp = 1500, reward = { 60400 } },
    [40290] = { xp = 4750 },
    [40291] = { xp = 4850 },
    [40292] = { xp = 4650 },
    [40293] = { xp = 1000 },
    [40294] = { xp = 300 },
    [40295] = { xp = 5100 },
    [40296] = { xp = 750 },
    [40297] = { xp = 6800, choice = { 60405, 60406, 60407 } },
    [40298] = { xp = 7500 },
    [40299] = { reward = { 83417 } },
    [40300] = { xp = 750 },
    [40301] = { xp = 1500 },
    [40302] = { xp = 2000, reward = { 23720 } },
    [40303] = { xp = 5750, choice = { 60451, 60452, 60453 } },
    [40304] = { xp = 6250 },
    [40305] = { xp = 6250 },
    [40306] = { xp = 3150 },
    [40307] = { xp = 3150 },
    [40308] = { xp = 6150 },
    [40309] = { xp = 6150, reward = { 51356 } },
    [40310] = { xp = 6150, choice = { 60459, 60460, 60461 } },
    [40311] = { xp = 6250 },
    [40312] = { xp = 6250 },
    [40313] = { xp = 3150 },
    [40314] = { xp = 3150 },
    [40315] = { xp = 6250 },
    [40316] = { xp = 1250, reward = { 51356 } },
    [40317] = { xp = 7250, choice = { 60463, 60464, 60465 } },
    [40318] = { xp = 1150 },
    [40319] = { xp = 1150 },
    [40320] = { xp = 1350 },
    [40321] = { xp = 1350 },
    [40322] = { xp = 1350 },
    [40323] = { xp = 3850 },
    [40324] = { xp = 4050, reward = { 60470 } },
    [40325] = { xp = 3850 },
    [40326] = { xp = 2450 },
    [40327] = { xp = 3100 },
    [40328] = { xp = 3250, reward = { 60475 } },
    [40329] = { xp = 3450 },
    [40330] = { xp = 1350 },
    [40331] = { xp = 3350 },
    [40332] = { xp = 450 },
    [40333] = { xp = 3250 },
    [40334] = { xp = 850, choice = { 60480, 60481 } },
    [40335] = { xp = 1250 },
    [40336] = { xp = 1250 },
    [40337] = { xp = 1250, reward = { 21114 } },
    [40338] = { xp = 250 },
    [40339] = { xp = 2100, reward = { 60495 } },
    [40342] = { choice = { 60497, 60498, 60499 } },
    [40343] = { xp = 250 },
    [40344] = { xp = 250 },
    [40345] = { xp = 3350 },
    [40346] = { xp = 350 },
    [40347] = { xp = 850 },
    [40348] = { xp = 3850 },
    [40349] = { xp = 250 },
    [40350] = { xp = 3550 },
    [40351] = { xp = 350 },
    [40352] = { xp = 1650 },
    [40353] = { xp = 3650 },
    [40354] = { xp = 1250 },
    [40355] = { xp = 1250 },
    [40356] = { xp = 1250 },
    [40357] = { xp = 1250 },
    [40358] = { xp = 1250 },
    [40359] = { xp = 1250 },
    [40360] = { xp = 1250 },
    [40361] = { xp = 1750 },
    [40362] = { xp = 1250 },
    [40363] = { xp = 8400 },
    [40364] = { xp = 875 },
    [40365] = { xp = 4200 },
    [40366] = { xp = 4200 },
    [40367] = { xp = 1175 },
    [40368] = { xp = 950 },
    [40369] = { xp = 13500, reward = { 81159 } },
    [40370] = { xp = 6784 },
    [40371] = { reward = { 65018 } },
    [40372] = { reward = { 83016 } },
    [40373] = { reward = { 83017 } },
    [40374] = { reward = { 83019 } },
    [40375] = { reward = { 83018 } },
    [40385] = { xp = 1067 },
    [40386] = { xp = 1067 },
    [40387] = { xp = 1067 },
    [40388] = { xp = 6300 },
    [40389] = { xp = 6800 },
    [40390] = { xp = 8800, choice = { 60522, 60523, 60524 } },
    [40391] = { xp = 2100 },
    [40392] = { xp = 175 },
    [40393] = { xp = 1875 },
    [40394] = { xp = 1067 },
    [40395] = { xp = 900 },
    [40396] = { xp = 1950, reward = { 70070 } },
    [40397] = { xp = 6125 },
    [40398] = { xp = 5850 },
    [40399] = { xp = 5950 },
    [40400] = { xp = 6350 },
    [40401] = { xp = 6350, reward = { 60536 } },
    [40402] = { xp = 2750 },
    [40403] = { xp = 1500, reward = { { 60585, 5 } } },
    [40404] = { xp = 2750, reward = { 60587 } },
    [40405] = { xp = 2750, reward = { { 17222, 10 } } },
    [40406] = { xp = 2750, reward = { 3823 } },
    [40407] = { xp = 2650, choice = { 60590, 60591 } },
    [40408] = { xp = 2500, reward = { { 60593, 5 } } },
    [40409] = { xp = 2450 },
    [40410] = { xp = 2650, reward = { 60596 } },
    [40411] = { xp = 1650 },
    [40412] = { xp = 850 },
    [40413] = { xp = 450 },
    [40414] = { xp = 2650, reward = { 60601 } },
    [40415] = { xp = 850 },
    [40416] = { xp = 700 },
    [40417] = { xp = 1250 },
    [40418] = { xp = 2400 },
    [40419] = { xp = 1200 },
    [40420] = { xp = 3500 },
    [40421] = { xp = 4200 },
    [40422] = { xp = 4700 },
    [40423] = { xp = 4200 },
    [40424] = { xp = 4000, choice = { 60608, 60609, 60610 } },
    [40425] = { xp = 6500, reward = { 60622 } },
    [40426] = { xp = 6500 },
    [40427] = { xp = 6500, choice = { 60624, 60625, 60626 } },
    [40428] = { xp = 4850 },
    [40429] = { xp = 4850 },
    [40430] = { xp = 4800, reward = { 60629 } },
    [40431] = { xp = 4650, choice = { 60631, 60632 } },
    [40432] = { xp = 5200 },
    [40433] = { xp = 850 },
    [40434] = { xp = 4750, reward = { { 13446, 2 }, 60636 } },
    [40435] = { xp = 4650 },
    [40436] = { xp = 2150 },
    [40437] = { xp = 3950, reward = { 60639 } },
    [40438] = { xp = 650 },
    [40439] = { xp = 2650 },
    [40440] = { xp = 2650 },
    [40441] = { xp = 4650 },
    [40442] = { xp = 2650 },
    [40443] = { xp = 6450 },
    [40444] = { xp = 7850, choice = { 60646, 60647, 60648, 60649 } },
    [40445] = { xp = 7400, reward = { 60650 } },
    [40446] = { xp = 1700 },
    [40447] = { xp = 1700, reward = { 60654 } },
    [40448] = { xp = 750 },
    [40449] = { xp = 2400, reward = { 60656 } },
    [40450] = { xp = 2250 },
    [40451] = { xp = 2275 },
    [40452] = { xp = 2275, reward = { 60657 } },
    [40453] = { xp = 2350, reward = { 60659 } },
    [40454] = { xp = 450 },
    [40455] = { xp = 450 },
    [40456] = { xp = 1000, reward = { 60661 } },
    [40457] = { xp = 1000, reward = { 60661 } },
    [40458] = { xp = 5600 },
    [40459] = { xp = 5100 },
    [40460] = { xp = 950 },
    [40461] = { xp = 350 },
    [40462] = { xp = 6150 },
    [40463] = { xp = 6150, choice = { 60665, 60666, 60667 } },
    [40464] = { xp = 6550, reward = { 60668 } },
    [40465] = { xp = 5100 },
    [40466] = { xp = 1500 },
    [40467] = { xp = 6200, reward = { 60672 } },
    [40468] = { xp = 6350, reward = { 60673 } },
    [40469] = { xp = 6150, reward = { 60675 } },
    [40470] = { xp = 6800 },
    [40471] = { xp = 1688, choice = { 60678, 60679 } },
    [40472] = { xp = 438 },
    [40473] = { xp = 438 },
    [40474] = { xp = 350 },
    [40475] = { xp = 800 },
    [40476] = { xp = 1350 },
    [40477] = { xp = 1400 },
    [40478] = { xp = 1550, choice = { 60684, 60685, 60686 } },
    [40479] = { xp = 300 },
    [40480] = { xp = 400 },
    [40481] = { xp = 1350 },
    [40482] = { xp = 1300 },
    [40483] = { xp = 350 },
    [40484] = { xp = 450 },
    [40485] = { xp = 2750, choice = { 60690, 60691, 60692 } },
    [40486] = { xp = 2250 },
    [40487] = { xp = 850 },
    [40488] = { xp = 850 },
    [40489] = { xp = 8850, choice = { 60694, 60695, 60696 } },
    [40490] = { xp = 6450, reward = { { 2686, 10 }, 60699 } },
    [40491] = { xp = 5025, choice = { 60700, 60701 } },
    [40492] = { xp = 5300 },
    [40493] = { xp = 5650, choice = { 60742, 60743 } },
    [40494] = { xp = 5100 },
    [40495] = { xp = 6400, reward = { 60715 } },
    [40496] = { xp = 5800 },
    [40497] = { xp = 4800 },
    [40498] = { xp = 6600, choice = { 60717, 60718, 60719 } },
    [40499] = { xp = 5450 },
    [40500] = { xp = 4650 },
    [40501] = { xp = 500 },
    [40502] = { xp = 500 },
    [40503] = { xp = 1000 },
    [40504] = { xp = 4650, choice = { 60734, 60735, 60736 } },
    [40505] = { xp = 5200 },
    [40506] = { xp = 400 },
    [40507] = { xp = 6100 },
    [40508] = { xp = 6100 },
    [40509] = { xp = 6500, reward = { 60739 } },
    [40510] = { xp = 5300 },
    [40511] = { xp = 2750 },
    [40512] = { xp = 3000 },
    [40513] = { xp = 4000, reward = { 60745 } },
    [40514] = { xp = 4500 },
    [40515] = { xp = 2500 },
    [40516] = { xp = 8200 },
    [40517] = { xp = 3500, reward = { 60755 } },
    [40518] = { xp = 2125, reward = { 60757 } },
    [40519] = { xp = 3850, reward = { 60759 } },
    [40520] = { xp = 4100 },
    [40521] = { xp = 3500 },
    [40522] = { xp = 500 },
    [40523] = { xp = 500 },
    [40524] = { xp = 850 },
    [40525] = { xp = 500 },
    [40526] = { xp = 4150 },
    [40527] = { xp = 6250, choice = { 60764, 60765 } },
    [40528] = { xp = 3000 },
    [40529] = { xp = 1000 },
    [40530] = { xp = 250 },
    [40531] = { xp = 3150 },
    [40532] = { xp = 3150 },
    [40533] = { xp = 3150 },
    [40534] = { xp = 4150 },
    [40535] = { xp = 5250 },
    [40536] = { xp = 7300 },
    [40537] = { xp = 7500, reward = { 60770 } },
    [40538] = { xp = 5100 },
    [40539] = { xp = 5900, choice = { 60771, 60772, 60773, 60774 } },
    [40540] = { xp = 1500 },
    [40541] = { xp = 2000 },
    [40542] = { xp = 1500 },
    [40543] = { xp = 1500 },
    [40544] = { xp = 1500 },
    [40545] = { xp = 1500 },
    [40546] = { xp = 2500, reward = { 22114 } },
    [40547] = { xp = 2500, reward = { 22114 } },
    [40548] = { xp = 450 },
    [40549] = { xp = 2750 },
    [40550] = { xp = 600 },
    [40551] = { xp = 2800 },
    [40552] = { xp = 500 },
    [40553] = { xp = 500 },
    [40554] = { xp = 950 },
    [40555] = { xp = 850 },
    [40556] = { xp = 450 },
    [40557] = { xp = 450 },
    [40558] = { xp = 1050 },
    [40559] = { xp = 850 },
    [40560] = { xp = 350 },
    [40561] = { xp = 2750 },
    [40562] = { xp = 2850 },
    [40563] = { xp = 800 },
    [40564] = { xp = 750 },
    [40565] = { xp = 3950, choice = { 60818, 60819, 60820, 60821 } },
    [40566] = { xp = 1500 },
    [40567] = { xp = 450 },
    [40568] = { xp = 500 },
    [40569] = { xp = 1750, reward = { 9197 } },
    [40570] = { xp = 500 },
    [40571] = { xp = 2500, choice = { 60826, 60827, 60828 } },
    [40572] = { xp = 450 },
    [40573] = { xp = 2650 },
    [40574] = { xp = 600 },
    [40575] = { xp = 2800 },
    [40576] = { xp = 450 },
    [40577] = { xp = 800 },
    [40578] = { xp = 450 },
    [40579] = { xp = 450 },
    [40580] = { xp = 400 },
    [40581] = { xp = 500 },
    [40582] = { xp = 800 },
    [40583] = { xp = 1750 },
    [40584] = { xp = 1750 },
    [40585] = { xp = 1750 },
    [40586] = { xp = 7800 },
    [40587] = { xp = 2750 },
    [40588] = { xp = 9000 },
    [40589] = { xp = 4950 },
    [40590] = { xp = 4550 },
    [40591] = { xp = 6150, choice = { 60835, 60847 } },
    [40592] = { xp = 5850, reward = { 60837 } },
    [40593] = { xp = 246 },
    [40594] = { xp = 250 },
    [40595] = { xp = 188 },
    [40596] = { xp = 188 },
    [40597] = { xp = 438 },
    [40598] = { xp = 250 },
    [40599] = { xp = 210 },
    [40600] = { xp = 1300 },
    [40601] = { xp = 400 },
    [40602] = { xp = 1600, choice = { 60843, 60844, 60845 } },
    [40603] = { xp = 350 },
    [40604] = { xp = 2850 },
    [40605] = { xp = 2250 },
    [40606] = { xp = 1150 },
    [40607] = { xp = 4850, reward = { { 4600, 4 } } },
    [40608] = { xp = 1650 },
    [40609] = { xp = 2650 },
    [40610] = { xp = 2750 },
    [40611] = { xp = 2500 },
    [40612] = { xp = 1000 },
    [40613] = { xp = 2950 },
    [40614] = { xp = 3600 },
    [40615] = { xp = 4000 },
    [40616] = { xp = 4000, choice = { 60853, 60854, 60855 } },
    [40620] = { xp = 2650 },
    [40621] = { xp = 350 },
    [40622] = { xp = 2500 },
    [40623] = { xp = 2750 },
    [40624] = { xp = 2800 },
    [40625] = { xp = 1000 },
    [40626] = { xp = 2950 },
    [40627] = { xp = 3600 },
    [40628] = { xp = 4000 },
    [40629] = { xp = 4000, choice = { 60854, 60859, 60860 } },
    [40633] = { xp = 350 },
    [40634] = { xp = 2100 },
    [40635] = { xp = 1900 },
    [40636] = { xp = 1650, choice = { 60863, 60864 } },
    [40637] = { xp = 1750, reward = { 60865 } },
    [40638] = { xp = 500 },
    [40639] = { xp = 1700 },
    [40640] = { xp = 1800 },
    [40641] = { xp = 2150, choice = { 60872, 60873 } },
    [40642] = { xp = 2500 },
    [40643] = { xp = 2250, reward = { 6049, 60876 } },
    [40644] = { xp = 1750 },
    [40645] = { xp = 75 },
    [40646] = { xp = 100 },
    [40647] = { xp = 2100 },
    [40648] = { xp = 3150, choice = { 60887, 60888, 60889 } },
    [40649] = { xp = 2800 },
    [40650] = { xp = 2800 },
    [40651] = { xp = 2800 },
    [40652] = { xp = 3000 },
    [40653] = { xp = 3400, reward = { { 21151, 5 } } },
    [40654] = { xp = 1800 },
    [40655] = { xp = 3600 },
    [40656] = { xp = 4400 },
    [40657] = { xp = 3600 },
    [40658] = { xp = 4400 },
    [40659] = { xp = 1800, reward = { 60896 } },
    [40660] = { xp = 1138 },
    [40661] = { xp = 3100 },
    [40662] = { xp = 1100 },
    [40663] = { xp = 2100 },
    [40664] = { xp = 4550 },
    [40665] = { xp = 9000 },
    [40666] = { xp = 2250 },
    [40667] = { xp = 1500 },
    [40668] = { xp = 275 },
    [40669] = { xp = 1150 },
    [40670] = { xp = 463 },
    [40671] = { xp = 210 },
    [40672] = { xp = 1500 },
    [40673] = { xp = 1650 },
    [40674] = { xp = 2450 },
    [40675] = { xp = 450, choice = { 60915, 60916, 60917 } },
    [40676] = { xp = 2800 },
    [40677] = { xp = 2800, choice = { 60920, 60921, 91765 } },
    [40678] = { xp = 2400 },
    [40679] = { xp = 1800 },
    [40680] = { xp = 1800 },
    [40681] = { xp = 2200 },
    [40682] = { xp = 1850 },
    [40683] = { xp = 1550, reward = { { 1710, 2 } } },
    [40684] = { xp = 120 },
    [40685] = { xp = 120 },
    [40686] = { xp = 820, reward = { 60925 } },
    [40687] = { xp = 3450 },
    [40688] = { xp = 2950, reward = { 60927 } },
    [40689] = { xp = 3450 },
    [40690] = { xp = 2950, choice = { 60928, 60929 } },
    [40691] = { xp = 450 },
    [40692] = { xp = 1850, reward = { 60931 } },
    [40693] = { xp = 2000, reward = { 60933, 60934 } },
    [40694] = { xp = 1350, reward = { { 2594, 2 } } },
    [40695] = { xp = 250 },
    [40696] = { xp = 275 },
    [40697] = { xp = 1650 },
    [40698] = { xp = 1450 },
    [40699] = { xp = 1850, reward = { 60938 } },
    [40700] = { xp = 1350 },
    [40701] = { xp = 1850 },
    [40702] = { xp = 1450 },
    [40703] = { xp = 2850 },
    [40704] = { xp = 1350 },
    [40705] = { xp = 1350 },
    [40706] = { xp = 2100 },
    [40707] = { xp = 1850 },
    [40708] = { xp = 8450 },
    [40712] = { xp = 2550 },
    [40713] = { xp = 2850 },
    [40714] = { xp = 800 },
    [40715] = { xp = 1450 },
    [40716] = { xp = 250 },
    [40717] = { xp = 3550, reward = { 60946, 60947 } },
    [40718] = { xp = 750 },
    [40719] = { xp = 3150 },
    [40720] = { xp = 300 },
    [40721] = { xp = 500 },
    [40722] = { xp = 3950, choice = { 60950, 60951, 60952, 60953 } },
    [40723] = { xp = 750 },
    [40724] = { xp = 5250, reward = { 60970 } },
    [40725] = { xp = 5000 },
    [40726] = { xp = 2500 },
    [40727] = { xp = 5100, reward = { 60960 } },
    [40728] = { xp = 5750, choice = { { 13446, 2 }, { 13444, 2 } } },
    [40729] = { xp = 4800 },
    [40730] = { xp = 1850 },
    [40731] = { xp = 1050 },
    [40732] = { xp = 5100 },
    [40733] = { xp = 500 },
    [40734] = { xp = 5550 },
    [40735] = { xp = 3550 },
    [40736] = { xp = 2550 },
    [40737] = { xp = 2150, reward = { 60955 } },
    [40738] = { xp = 2150 },
    [40739] = { reward = { { 60955, 3 } } },
    [40740] = { reward = { { 60955, 15 } } },
    [40741] = { xp = 5000 },
    [40742] = { xp = 5000, choice = { 60972, 60973, 60974, 60975 } },
    [40743] = { xp = 1250, reward = { { 60984, 10 } } },
    [40744] = { xp = 7500, reward = { 60985 } },
    [40745] = { xp = 8500, reward = { { 17402, 2 } } },
    [40746] = { xp = 8000, reward = { 51060 } },
    [40747] = { xp = 1500, reward = { 60982 } },
    [40748] = { xp = 5600, reward = { { 60983, 5 }, 51255 } },
    [40749] = { xp = 1875 },
    [40752] = { xp = 3500, reward = { 60976, 60979 } },
    [40753] = { xp = 3500, reward = { 60977, 60980 } },
    [40754] = { xp = 3500, reward = { 60978, 60981 } },
    [40755] = { xp = 3500 },
    [40756] = { xp = 300 },
    [40757] = { xp = 5300 },
    [40758] = { xp = 5450 },
    [40759] = { xp = 450 },
    [40760] = { xp = 1250, choice = { 60996, 60997 } },
    [40761] = { xp = 650 },
    [40762] = { xp = 500, reward = { 61068 } },
    [40763] = { xp = 4875 },
    [40764] = { xp = 4500 },
    [40765] = { xp = 650 },
    [40766] = { xp = 1400 },
    [40767] = { xp = 5200, reward = { 61074 } },
    [40768] = { xp = 5400, choice = { 61076, 61077 } },
    [40769] = { xp = 5250, reward = { 61079 } },
    [40770] = { xp = 5850, reward = { { 60954, 5 } } },
    [40771] = { xp = 5850, reward = { 61080 } },
    [40772] = { xp = 5000, reward = { 61082 } },
    [40773] = { xp = 5250 },
    [40774] = { xp = 5350 },
    [40775] = { xp = 5350 },
    [40776] = { xp = 5350 },
    [40777] = { xp = 250 },
    [40778] = { xp = 500, reward = { { 21254, 10 }, { 21241, 10 } } },
    [40779] = { xp = 6000, reward = { 84038 }, choice = { 61086, 61087, 61088 } },
    [40780] = { xp = 175 },
    [40781] = { xp = 175 },
    [40782] = { xp = 250 },
    [40783] = { xp = 250 },
    [40784] = { xp = 1850, reward = { 21044 } },
    [40785] = { xp = 6500, reward = { 61091, 61092 } },
    [40786] = { xp = 5650 },
    [40787] = { xp = 6250, reward = { 61095 } },
    [40788] = { xp = 5450, choice = { { 8952, 10 }, { 8766, 10 } } },
    [40789] = { xp = 850 },
    [40790] = { xp = 1200 },
    [40791] = { xp = 1250, reward = { 61100 } },
    [40792] = { xp = 1850 },
    [40793] = { xp = 2000 },
    [40794] = { xp = 1200 },
    [40796] = { xp = 2150 },
    [40797] = { xp = 1800, choice = { 61154, 61155, 61156 } },
    [40798] = { xp = 2300 },
    [40799] = { xp = 850 },
    [40800] = { xp = 1200, reward = { 23713 } },
    [40801] = { xp = 500 },
    [40802] = { xp = 1000 },
    [40803] = { xp = 2900 },
    [40804] = { xp = 600 },
    [40805] = { xp = 600 },
    [40806] = { xp = 1000, choice = { 61163, 61164, 61165, 61166 } },
    [40807] = { xp = 600 },
    [40808] = { xp = 2000 },
    [40809] = { xp = 2900 },
    [40810] = { xp = 600 },
    [40811] = { xp = 600 },
    [40812] = { xp = 1000, choice = { 61163, 61164, 61165, 61166 } },
    [40813] = { reward = { 61199 } },
    [40814] = { xp = 45, reward = { { 61199, 2 } } },
    [40815] = { xp = 45, reward = { { 61199, 2 } } },
    [40816] = { xp = 45, reward = { { 61199, 2 } } },
    [40817] = { xp = 3183 },
    [40818] = { xp = 3183 },
    [40819] = { xp = 3183 },
    [40820] = { xp = 3183 },
    [40821] = { xp = 3183 },
    [40822] = { xp = 3183 },
    [40823] = { xp = 3183 },
    [40824] = { xp = 3183 },
    [40825] = { xp = 3183 },
    [40826] = { xp = 6483 },
    [40827] = { xp = 9150 },
    [40828] = { xp = 12170 },
    [40829] = { xp = 3183, reward = { 61234 } },
    [40830] = { xp = 3300, reward = { 61259 } },
    [40841] = { xp = 3900, choice = { 61348, 61349 } },
    [40842] = { xp = 2000 },
    [40843] = { xp = 2300, reward = { { 1710, 5 } } },
    [40844] = { xp = 8 },
    [40845] = { xp = 3375 },
    [40846] = { xp = 8 },
    [40847] = { xp = 1275 },
    [40848] = { xp = 3175 },
    [40849] = { xp = 6200, choice = { 61353, 61354, 61355 } },
    [40850] = { xp = 38 },
    [40851] = { xp = 8 },
    [40852] = { xp = 3300 },
    [40853] = { xp = 3800 },
    [40854] = { xp = 3300 },
    [40855] = { xp = 3800 },
    [40856] = { xp = 335, choice = { 61383, 61384, 61385 } },
    [40857] = { xp = 1473, reward = { 61386 } },
    [40858] = { xp = 90 },
    [40859] = { xp = 800, reward = { 61389 } },
    [40860] = { xp = 440, reward = { 61391 } },
    [40861] = { xp = 305, reward = { 61393 } },
    [40862] = { xp = 6000 },
    [40863] = { xp = 1700, reward = { 61396 } },
    [40864] = { xp = 1700 },
    [40865] = { xp = 900, choice = { 61398, 61399 } },
    [40866] = { xp = 6200 },
    [40867] = { xp = 6500 },
    [40868] = { xp = 6800 },
    [40869] = { xp = 1025, choice = { 61404, 61405 } },
    [40870] = { xp = 6200, reward = { 61199, 61410 } },
    [40871] = { xp = 25, reward = { 61199 } },
    [40872] = { xp = 25, reward = { 51433 } },
    [40873] = { xp = 25, reward = { 61222 } },
    [40874] = { xp = 25, reward = { 61223 } },
    [40875] = { xp = 25, reward = { 61179 } },
    [40876] = { xp = 7100, reward = { 61199, 61411 } },
    [40877] = { xp = 650 },
    [40878] = { xp = 3750 },
    [40879] = { xp = 3750 },
    [40880] = { xp = 4083, reward = { 61419, 61420 } },
    [40881] = { xp = 3750 },
    [40882] = { xp = 95, reward = { 61422 } },
    [40883] = { xp = 25, reward = { 61220 } },
    [40884] = { xp = 25, reward = { 61221 } },
    [40885] = { xp = 25, reward = { 61423 } },
    [40886] = { xp = 25, reward = { 61226 } },
    [40888] = { xp = 25, reward = { 61425 } },
    [40889] = { xp = 25, reward = { 61426 } },
    [40890] = { xp = 25, reward = { 61427 } },
    [40891] = { xp = 7200, reward = { 61199, 61199 }, choice = { 61439, 61440 } },
    [40892] = { xp = 7200, reward = { 61199 } },
    [40893] = { xp = 6600, reward = { 61199 } },
    [40894] = { xp = 25, reward = { 61199 } },
    [40895] = { xp = 25, reward = { 61228 } },
    [40897] = { xp = 25, reward = { 61429 } },
    [40898] = { xp = 25, reward = { 61430 } },
    [40899] = { xp = 25, reward = { 61431 } },
    [40900] = { xp = 25, reward = { 61227 } },
    [40902] = { xp = 25, reward = { 61433 } },
    [40903] = { xp = 25, reward = { 61434 } },
    [40904] = { xp = 25, reward = { 61435 } },
    [40905] = { xp = 50 },
    [40906] = { xp = 50, reward = { 61445 } },
    [40907] = { xp = 180 },
    [40908] = { xp = 350, reward = { 61447 } },
    [40909] = { xp = 7200, reward = { 61456, 61199 } },
    [40910] = { xp = 25, reward = { 61437 } },
    [40911] = { xp = 25, reward = { 61436 } },
    [40912] = { xp = 25, reward = { 61438 } },
    [40913] = { xp = 25, reward = { 81160 } },
    [40923] = { xp = 1500, reward = { 61465 } },
    [40924] = { xp = 3700, choice = { 61467, 61468 } },
    [40925] = { xp = 3350 },
    [40926] = { xp = 3350 },
    [40927] = { xp = 3700, choice = { 61471, 61472 } },
    [40928] = { xp = 3300 },
    [40929] = { xp = 550 },
    [40930] = { xp = 3750 },
    [40931] = { xp = 3750, choice = { 61475, 61476 } },
    [40932] = { xp = 2800 },
    [40933] = { xp = 550 },
    [40934] = { xp = 3300 },
    [40935] = { xp = 3800, reward = { 61478 } },
    [40936] = { xp = 3250 },
    [40937] = { xp = 3250 },
    [40938] = { xp = 3650, reward = { 61481 } },
    [40939] = { xp = 2950, reward = { 61483 } },
    [40940] = { xp = 2800 },
    [40941] = { xp = 2800 },
    [40942] = { xp = 4100 },
    [40943] = { xp = 4700, choice = { 61486, 61487 } },
    [40944] = { xp = 350 },
    [40945] = { xp = 4100, reward = { 61489, 61490 } },
    [40946] = { xp = 3150 },
    [40947] = { xp = 3850, reward = { 61492, 61493 } },
    [40948] = { xp = 1100 },
    [40949] = { xp = 3750 },
    [40950] = { xp = 1150 },
    [40951] = { xp = 650 },
    [40952] = { xp = 67 },
    [40953] = { xp = 3950 },
    [40954] = { xp = 350 },
    [40955] = { xp = 3850 },
    [40956] = { xp = 7400, reward = { 61369 }, choice = { 61497, 61498, 61499 } },
    [40957] = { xp = 650 },
    [40958] = { xp = 6500 },
    [40959] = { xp = 9500 },
    [40960] = { xp = 3500 },
    [40961] = { xp = 3500 },
    [40962] = { xp = 6500, reward = { 50545 } },
    [40963] = { xp = 9500, choice = { 61195, 61194, 61193 } },
    [40964] = { xp = 450 },
    [40965] = { xp = 3800 },
    [40966] = { xp = 5500, choice = { 61601, 61602, 61603, 61604 } },
    [40967] = { xp = 4800, reward = { 61605 } },
    [40968] = { xp = 900 },
    [40969] = { xp = 450 },
    [40970] = { xp = 4000 },
    [40971] = { xp = 2000, choice = { 61608, 61609 } },
    [40972] = { xp = 450 },
    [40973] = { reward = { { 61199, 5 } } },
    [40974] = { xp = 4100, choice = { 61490, 61619 } },
    [40975] = { xp = 4850, choice = { 61620, 61621, 61622 } },
    [40976] = { xp = 3450, reward = { 61623 } },
    [40977] = { xp = 3100 },
    [40978] = { xp = 3100 },
    [40979] = { xp = 5200, choice = { 61627, 61628, 61629, 61630 } },
    [40980] = { xp = 4950 },
    [40981] = { xp = 5000 },
    [40982] = { xp = 450, choice = { 61633, 61634 } },
    [40983] = { xp = 35 },
    [40984] = { xp = 6500 },
    [40985] = { xp = 50 },
    [40986] = { xp = 6800 },
    [40987] = { xp = 6500 },
    [40988] = { xp = 6500 },
    [40989] = { xp = 50 },
    [40990] = { xp = 7800, reward = { { 61199, 5 } }, choice = { 61645, 61646, 61647 } },
    [40991] = { xp = 3450 },
    [40992] = { xp = 3450, reward = { { 6048, 3 } } },
    [40993] = { xp = 3750 },
    [40994] = { xp = 4350 },
    [40995] = { xp = 4850 },
    [40996] = { xp = 5100 },
    [40997] = { xp = 95, choice = { 61660, 61661, 61662 } },
    [40998] = { xp = 1550 },
    [40999] = { xp = 5150 },
    [41000] = { xp = 5320 },
    [41001] = { xp = 1550 },
    [41002] = { xp = 1550 },
    [41003] = { xp = 2680 },
    [41004] = { xp = 3150, reward = { 61666 } },
    [41005] = { xp = 25, reward = { { 61675, 5 } } },
    [41006] = { xp = 25, reward = { 51210 } },
    [41007] = { xp = 25, reward = { { 61198, 15 } } },
    [41008] = { xp = 25, reward = { 50535 } },
    [41009] = { xp = 25, reward = { 51362 } },
    [41010] = { xp = 25, reward = { 51360 } },
    [41011] = { xp = 6800 },
    [41012] = { xp = 6500 },
    [41013] = { xp = 7200 },
    [41014] = { reward = { 61696 } },
    [41015] = { xp = 7800, reward = { 61731 } },
    [41016] = { xp = 7800, reward = { 61199, 61703 } },
    [41017] = { xp = 7100, reward = { 61199, 61705 } },
    [41018] = { reward = { 61199 } },
    [41019] = { reward = { 61199 } },
    [41020] = { xp = 8100, reward = { { 61199, 2 } }, choice = { 61708, 61709, 61710 } },
    [41021] = { reward = { 61199 } },
    [41022] = { xp = 6600, reward = { 61199 } },
    [41023] = { xp = 60 },
    [41024] = { xp = 60 },
    [41025] = { xp = 6800 },
    [41026] = { xp = 2500, reward = { 61199, 61717 } },
    [41027] = { xp = 7200 },
    [41028] = { xp = 4000 },
    [41029] = { xp = 7200 },
    [41030] = { xp = 1200, reward = { 61081 } },
    [41031] = { reward = { 61081 } },
    [41032] = { xp = 3550 },
    [41033] = { xp = 3550 },
    [41034] = { xp = 345, reward = { 61723 } },
    [41035] = { xp = 345, reward = { { 2450, 5 }, { 1710, 2 } } },
    [41036] = { xp = 400, choice = { 61725, 61726, 61727 } },
    [41037] = { xp = 350, choice = { 61729, 61730 } },
    [41038] = { choice = { 61650, 61651, 61740 } },
    [41039] = { xp = 3300 },
    [41040] = { xp = 3650 },
    [41041] = { xp = 2900 },
    [41042] = { xp = 800, reward = { 61514 } },
    [41043] = { xp = 3850, reward = { 61513 } },
    [41044] = { xp = 400 },
    [41045] = { xp = 3650, reward = { { 3928, 5 } } },
    [41046] = { xp = 1200 },
    [41047] = { xp = 500 },
    [41048] = { xp = 4050, reward = { 61512 } },
    [41049] = { xp = 700 },
    [41050] = { xp = 3850 },
    [41051] = { xp = 3950 },
    [41052] = { xp = 5120, reward = { 61517 } },
    [41053] = { xp = 1250 },
    [41054] = { xp = 225 },
    [41055] = { reward = { { 61199, 2 } } },
    [41056] = { xp = 25, reward = { 61753 } },
    [41057] = { xp = 25, reward = { 61754 } },
    [41058] = { xp = 25, reward = { 61755 } },
    [41059] = { xp = 25, reward = { 61756 } },
    [41060] = { xp = 25, reward = { 61757 } },
    [41061] = { xp = 25, reward = { 61758 } },
    [41062] = { xp = 6550 },
    [41063] = { xp = 3550 },
    [41064] = { xp = 3550 },
    [41065] = { xp = 6550 },
    [41066] = { xp = 3550 },
    [41067] = { xp = 9550 },
    [41068] = { reward = { { 61199, 2 } } },
    [41069] = { reward = { { 61199, 2 } } },
    [41070] = { xp = 520, reward = { 61762 } },
    [41071] = { xp = 525 },
    [41072] = { xp = 45 },
    [41073] = { xp = 95 },
    [41074] = { xp = 480, reward = { 61765 } },
    [41075] = { xp = 125 },
    [41076] = { xp = 495 },
    [41077] = { xp = 85, reward = { 61767 } },
    [41078] = { xp = 7200 },
    [41079] = { reward = { 92005 } },
    [41080] = { reward = { 92006 } },
    [41081] = { reward = { 92007 } },
    [41082] = { reward = { 92008 } },
    [41087] = { reward = { 9550 } },
    [41088] = { xp = 6450 },
    [41090] = { xp = 5875 },
    [41091] = { xp = 475 },
    [41092] = { xp = 488 },
    [41093] = { xp = 875 },
    [41094] = { xp = 8300 },
    [41095] = { xp = 7100 },
    [41096] = { xp = 475 },
    [41097] = { xp = 575, reward = { { 61199, 2 } } },
    [41098] = { xp = 28 },
    [41099] = { xp = 28 },
    [41102] = { xp = 28 },
    [41103] = { xp = 28 },
    [41104] = { xp = 28 },
    [41105] = { xp = 28 },
    [41106] = { xp = 475 },
    [41107] = { xp = 330 },
    [41108] = { xp = 330 },
    [41109] = { xp = 330 },
    [41110] = { xp = 330 },
    [41111] = { xp = 25, reward = { 61792 } },
    [41112] = { xp = 4250 },
    [41113] = { xp = 4250 },
    [41114] = { xp = 4650, reward = { 92001 } },
    [41117] = { xp = 385, reward = { 92003 } },
    [41118] = { reward = { 61794 } },
    [41119] = { reward = { 61799 } },
    [41120] = { xp = 3850 },
    [41121] = { xp = 3850 },
    [41122] = { xp = 3850 },
    [41123] = { xp = 330 },
    [41127] = { xp = 225 },
    [41128] = { reward = { { 61198, 3 } } },
    [41129] = { reward = { 61803 } },
    [41130] = { xp = 50 },
    [41131] = { xp = 840 },
    [41132] = { xp = 840 },
    [41133] = { xp = 840 },
    [41134] = { xp = 420 },
    [41135] = { xp = 40 },
    [41136] = { xp = 3183 },
    [41137] = { xp = 3183 },
    [41138] = { xp = 6500 },
    [41139] = { xp = 6500, choice = { 60624, 60625, 60626 } },
    [41140] = { xp = 4400 },
    [41141] = { xp = 5600 },
    [41142] = { xp = 7933 },
    [41143] = { xp = 1200, reward = { 40080 } },
    [41144] = { xp = 4600 },
    [41145] = { xp = 670 },
    [41146] = { xp = 4600 },
    [41147] = { xp = 350 },
    [41148] = { xp = 350 },
    [41149] = { xp = 1350, reward = { 41011 } },
    [41150] = { xp = 1700, choice = { 41013, 41014 } },
    [41151] = { xp = 1700 },
    [41152] = { xp = 3400, choice = { 41016, 41017, 41018 } },
    [41153] = { xp = 2500, choice = { 41019, 41020, 41021 } },
    [41154] = { xp = 1700 },
    [41155] = { xp = 700 },
    [41156] = { xp = 700 },
    [41157] = { xp = 700 },
    [41158] = { xp = 3600, choice = { 41023, 41024, 41025, 41026 } },
    [41159] = { xp = 1800 },
    [41160] = { xp = 1800 },
    [41161] = { xp = 4700 },
    [41162] = { xp = 6300, choice = { { 1180, 2 }, { 955, 2 } } },
    [41163] = { xp = 4100 },
    [41164] = { xp = 4200 },
    [41165] = { xp = 1100 },
    [41166] = { xp = 2800 },
    [41167] = { xp = 4700, choice = { 41034, 41035 } },
    [41168] = { xp = 3700, reward = { 30819 } },
    [41169] = { xp = 1200 },
    [41170] = { xp = 1200 },
    [41171] = { xp = 4700 },
    [41172] = { xp = 5800 },
    [41173] = { xp = 7800, choice = { 41054, 41055, 41056 } },
    [41174] = { xp = 4800, reward = { { 118, 2 } } },
    [41175] = { xp = 4800 },
    [41176] = { xp = 4700, reward = { { 41059, 20 } } },
    [41177] = { xp = 840 },
    [41178] = { xp = 840 },
    [41179] = { xp = 840 },
    [41180] = { xp = 420 },
    [41181] = { xp = 8400 },
    [41182] = { xp = 8400, choice = { 7508, 9513 } },
    [41183] = { xp = 4700, reward = { 41070 } },
    [41184] = { xp = 5600 },
    [41185] = { xp = 5600 },
    [41186] = { xp = 7600, choice = { 41074, 41075 } },
    [41187] = { xp = 525 },
    [41188] = { xp = 2217, choice = { 41103, 41104 } },
    [41189] = { xp = 2917, choice = { 41105, 41106 } },
    [41190] = { xp = 4200, choice = { 41107, 41108 } },
    [41191] = { xp = 3208, reward = { 80221 } },
    [41192] = { xp = 5250, choice = { 41109, 41110, 41111 } },
    [41193] = { xp = 4550, choice = { 41112, 41113, 41114 } },
    [41194] = { xp = 6533 },
    [41195] = { xp = 817, reward = { 41115 } },
    [41196] = { xp = 4550, choice = { 41116, 41117 } },
    [41197] = { xp = 1517, choice = { { 2070, 5 }, { 159, 5 } } },
    [41198] = { xp = 6200 },
    [41199] = { xp = 6200 },
    [41200] = { xp = 7600, choice = { 41125, 41126, 41127, 41128 } },
    [41201] = { xp = 2100 },
    [41202] = { xp = 3900, choice = { 41134, 41135, 41136 } },
    [41203] = { xp = 400 },
    [41204] = { xp = 400 },
    [41205] = { xp = 400 },
    [41206] = { xp = 400 },
    [41207] = { xp = 400 },
    [41208] = { xp = 2400 },
    [41209] = { xp = 1650 },
    [41210] = { xp = 1750 },
    [41211] = { xp = 1750 },
    [41212] = { xp = 1850 },
    [41213] = { xp = 2150, choice = { 41148, 41149, 41150 } },
    [41214] = { xp = 7400, reward = { { 4604, 20 } } },
    [41215] = { xp = 10200, choice = { 41151, 41152 } },
    [41216] = { xp = 9100, choice = { 41153, 41154 } },
    [41217] = { xp = 6800, reward = { 41155 } },
    [41218] = { xp = 6300, choice = { { 118, 3 }, { 3382, 3 }, 6372 } },
    [41219] = { xp = 8200, choice = { 41156, 41157 } },
    [41220] = { xp = 9100 },
    [41221] = { xp = 3100 },
    [41222] = { xp = 3100, choice = { 41158, 41159 } },
    [41223] = { xp = 3100 },
    [41224] = { xp = 7000 },
    [41225] = { xp = 900 },
    [41226] = { xp = 400 },
    [41227] = { xp = 400 },
    [41228] = { xp = 400 },
    [41229] = { xp = 400 },
    [41230] = { xp = 400 },
    [41231] = { xp = 400 },
    [41232] = { xp = 7300 },
    [41233] = { xp = 9200, reward = { 41189 } },
    [41234] = { xp = 3100 },
    [41235] = { xp = 3500, reward = { 41195 } },
    [41236] = { xp = 1200 },
    [41237] = { xp = 8500 },
    [41238] = { xp = 3500 },
    [41239] = { xp = 900 },
    [41240] = { xp = 900 },
    [41241] = { xp = 5400 },
    [41242] = { xp = 1100 },
    [41243] = { xp = 3100, choice = { 41182, 41183 } },
    [41244] = { xp = 3100 },
    [41245] = { xp = 8100 },
    [41246] = { xp = 9200, reward = { 41184 } },
    [41247] = { xp = 4500, reward = { 41185 } },
    [41248] = { xp = 9800, reward = { { 5996, 3 } } },
    [41249] = { xp = 11500, choice = { 41186, 41187, 41188 } },
    [41250] = { xp = 1500 },
    [41251] = { xp = 7500, choice = { 41190, 41191 } },
    [41252] = { xp = 11000, choice = { 41192, 41193 } },
    [41253] = { xp = 9300 },
    [41254] = { xp = 8600, reward = { 41194 } },
    [41255] = { xp = 8600 },
    [41256] = { xp = 7900 },
    [41257] = { xp = 8400, choice = { 9514, 7507 } },
    [41258] = { xp = 875 },
    [41259] = { xp = 3250 },
    [41260] = { xp = 8400, reward = { 6984 } },
    [41261] = { xp = 900 },
    [41262] = { xp = 8400, reward = { 7298 } },
    [41263] = { xp = 3400, reward = { 16605 } },
    [41264] = { xp = 6800 },
    [41265] = { xp = 4800 },
    [41266] = { xp = 400 },
    [41267] = { xp = 1950, reward = { { 2455, 3 } }, choice = { { 1180, 2 }, { 955, 2 } } },
    [41268] = { xp = 250 },
    [41269] = { xp = 1950 },
    [41270] = { xp = 150 },
    [41271] = { xp = 250 },
    [41272] = { xp = 1950 },
    [41273] = { xp = 150 },
    [41274] = { xp = 4900, reward = { 41303 } },
    [41275] = { xp = 1900 },
    [41276] = { xp = 1900 },
    [41277] = { xp = 1900 },
    [41278] = { xp = 1900 },
    [41279] = { xp = 3600, reward = { 70156, 70157, 70158 } },
    [41280] = { xp = 3200 },
    [41281] = { xp = 5483 },
    [41282] = { xp = 3400 },
    [41283] = { xp = 3200, reward = { 70133 } },
    [41284] = { xp = 3200, reward = { 70132 } },
    [41285] = { xp = 4900, reward = { 70134 } },
    [41286] = { xp = 2600 },
    [41287] = { xp = 3200, reward = { 70133 } },
    [41288] = { xp = 3200, reward = { 70132 } },
    [41289] = { xp = 4900, reward = { 70134 } },
    [41290] = { xp = 2600 },
    [41291] = { xp = 3600 },
    [41292] = { xp = 4600 },
    [41293] = { xp = 3600, reward = { 70135 } },
    [41294] = { xp = 3600, reward = { 70136 } },
    [41295] = { xp = 3600, reward = { 70137 } },
    [41296] = { xp = 1900 },
    [41297] = { xp = 3900 },
    [41298] = { xp = 4300 },
    [41299] = { xp = 800, reward = { 70140 } },
    [41300] = { xp = 700 },
    [41301] = { xp = 2500 },
    [41302] = { xp = 800, reward = { 70139 } },
    [41303] = { xp = 1200 },
    [41304] = { xp = 2300 },
    [41305] = { xp = 4317, reward = { 70139 } },
    [41306] = { xp = 3850 },
    [41307] = { xp = 5017 },
    [41308] = { xp = 3750 },
    [41309] = { xp = 1300, reward = { 70181 } },
    [41310] = { xp = 2567 },
    [41311] = { xp = 7233 },
    [41312] = { xp = 7233, reward = { 41372 } },
    [41313] = { xp = 5200 },
    [41314] = { xp = 4600 },
    [41315] = { xp = 5000, reward = { 70182 } },
    [41316] = { xp = 3750 },
    [41317] = { xp = 9042 },
    [41318] = { xp = 5750, reward = { 70175 } },
    [41319] = { xp = 5750, reward = { 70223 } },
    [41320] = { xp = 2300 },
    [41321] = { xp = 5300 },
    [41322] = { xp = 5300 },
    [41323] = { xp = 7350 },
    [41324] = { xp = 2300 },
    [41325] = { xp = 6300 },
    [41326] = { xp = 9683, choice = { 55478, 55479, 55480, 55481 } },
    [41327] = { xp = 4300, reward = { 41385 } },
    [41328] = { reward = { 41385 } },
    [41333] = { xp = 3750, reward = { 70160 } },
    [41334] = { xp = 3750, reward = { 70166 } },
    [41335] = { xp = 3750 },
    [41336] = { xp = 6300, reward = { 70211 } },
    [41337] = { xp = 3750, reward = { 70177 } },
    [41338] = { xp = 1200 },
    [41339] = { xp = 3200 },
    [41340] = { xp = 6600 },
    [41341] = { xp = 9567 },
    [41342] = { xp = 7200, reward = { 51064 } },
    [41343] = { xp = 550 },
    [41344] = { xp = 4800, reward = { 92025 } },
    [41346] = { reward = { 56085 } },
    [41347] = { xp = 3200 },
    [41348] = { xp = 3200 },
    [41349] = { xp = 3200 },
    [41350] = { xp = 3200 },
    [41351] = { xp = 9567, reward = { 41396 } },
    [41352] = { xp = 3200, reward = { 41399 } },
    [41353] = { xp = 1200 },
    [41354] = { xp = 4400 },
    [41355] = { xp = 4100 },
    [41356] = { xp = 5800 },
    [41357] = { xp = 5600 },
    [41358] = { xp = 800 },
    [41359] = { xp = 600 },
    [41360] = { choice = { 55133, 55134, 55135 } },
    [41361] = { xp = 4375 },
    [41362] = { xp = 5542, reward = { 61818, 70209 } },
    [41363] = { xp = 2333, choice = { { 3827, 3 }, { 1710, 3 } } },
    [41364] = { xp = 200 },
    [41365] = { xp = 900 },
    [41366] = { xp = 2000, reward = { 70225 } },
    [41367] = { xp = 1800, reward = { 70224 } },
    [41368] = { xp = 1400, choice = { { 7964, 3 }, { 7965, 3 } } },
    [41369] = { xp = 7583, reward = { 41413 } },
    [41370] = { xp = 7583 },
    [41371] = { xp = 7583 },
    [41372] = { xp = 3500, reward = { 41415 } },
    [41374] = { reward = { 92045 } },
    [41376] = { reward = { 51070 } },
    [41377] = { xp = 3550 },
    [41378] = { xp = 9550 },
    [41379] = { xp = 3550 },
    [41380] = { xp = 3550 },
    [41381] = { xp = 9550 },
    [41382] = { xp = 3550 },
    [41383] = { xp = 9550 },
    [41384] = { xp = 9550 },
    [41386] = { xp = 9550 },
    [41387] = { xp = 3300 },
    [41388] = { xp = 2800 },
    [41389] = { xp = 900, reward = { 41427 } },
    [41390] = { xp = 200 },
    [41391] = { xp = 910 },
    [41392] = { xp = 1550, choice = { 70239, 70240 } },
    [41400] = { choice = { 47346, 47354 } },
    [41401] = { choice = { 47347, 47355 } },
    [41402] = { choice = { 47348, 47356 } },
    [41403] = { choice = { 47349, 47357 } },
    [41404] = { choice = { 47350, 47358 } },
    [41405] = { choice = { 47351, 47359 } },
    [41406] = { choice = { 47352, 47360 } },
    [41407] = { choice = { 47353, 47361 } },
    [41408] = { choice = { 47330, 47338 } },
    [41409] = { choice = { 47331, 47339 } },
    [41410] = { choice = { 47332, 47340 } },
    [41411] = { choice = { 47333, 47341 } },
    [41412] = { choice = { 47334, 47342 } },
    [41413] = { choice = { 47335, 47343 } },
    [41414] = { choice = { 47336, 47344 } },
    [41415] = { choice = { 47337, 47345 } },
    [41417] = { reward = { 47284 } },
    [41418] = { reward = { 47285 } },
    [41419] = { reward = { 47286 } },
    [41420] = { reward = { 47287 } },
    [41421] = { reward = { 47288 } },
    [41422] = { reward = { 47289 } },
    [41423] = { reward = { 47290 } },
    [41424] = { reward = { 47291 } },
    [41425] = { reward = { 47276 } },
    [41426] = { reward = { 47277 } },
    [41427] = { reward = { 47278 } },
    [41428] = { reward = { 47279 } },
    [41429] = { reward = { 47280 } },
    [41430] = { reward = { 47281 } },
    [41431] = { reward = { 47282 } },
    [41432] = { reward = { 47283 } },
    [41434] = { reward = { 47248 } },
    [41435] = { reward = { 47249 } },
    [41436] = { reward = { 47250 } },
    [41437] = { reward = { 47251 } },
    [41438] = { reward = { 47252 } },
    [41439] = { reward = { 47253 } },
    [41440] = { reward = { 47254 } },
    [41441] = { reward = { 47255 } },
    [41442] = { reward = { 47240 } },
    [41443] = { reward = { 47241 } },
    [41444] = { reward = { 47242 } },
    [41445] = { reward = { 47243 } },
    [41446] = { reward = { 47244 } },
    [41447] = { reward = { 47245 } },
    [41448] = { reward = { 47246 } },
    [41449] = { reward = { 47247 } },
    [41451] = { choice = { 47206, 33008 } },
    [41452] = { choice = { 47207, 33009 } },
    [41453] = { choice = { 47208, 33010 } },
    [41454] = { choice = { 47209, 33011 } },
    [41455] = { choice = { 47210, 33012 } },
    [41456] = { choice = { 47211, 33013 } },
    [41457] = { choice = { 47212, 33014 } },
    [41458] = { choice = { 47213, 33015 } },
    [41459] = { choice = { 47198, 33000 } },
    [41460] = { choice = { 47199, 33001 } },
    [41461] = { choice = { 47200, 33002 } },
    [41462] = { choice = { 47201, 33003 } },
    [41463] = { choice = { 47202, 33004 } },
    [41464] = { choice = { 47203, 33005 } },
    [41465] = { choice = { 47204, 33006 } },
    [41466] = { choice = { 47205, 33007 } },
    [41468] = { reward = { 47087 } },
    [41469] = { reward = { 47088 } },
    [41470] = { reward = { 47089 } },
    [41471] = { reward = { 47090 } },
    [41472] = { reward = { 47091 } },
    [41473] = { reward = { 47092 } },
    [41474] = { reward = { 47093 } },
    [41475] = { reward = { 47086 } },
    [41476] = { reward = { 47078 } },
    [41477] = { reward = { 47079 } },
    [41478] = { reward = { 47080 } },
    [41479] = { reward = { 47081 } },
    [41480] = { reward = { 47082 } },
    [41481] = { reward = { 47083 } },
    [41482] = { reward = { 47084 } },
    [41483] = { reward = { 47085 } },
    [41485] = { choice = { 47016, 47024 } },
    [41486] = { choice = { 47017, 47025 } },
    [41487] = { choice = { 47018, 47026 } },
    [41488] = { choice = { 47019, 47027 } },
    [41489] = { choice = { 47020, 47028 } },
    [41490] = { choice = { 47021, 47029 } },
    [41491] = { choice = { 47022, 47030 } },
    [41492] = { choice = { 47023, 47031 } },
    [41493] = { choice = { 47000, 47008 } },
    [41494] = { choice = { 47001, 47009 } },
    [41495] = { choice = { 47002, 47010 } },
    [41496] = { choice = { 47003, 47011 } },
    [41497] = { choice = { 47004, 47012 } },
    [41498] = { choice = { 47005, 47013 } },
    [41499] = { choice = { 47006, 47014 } },
    [41500] = { choice = { 47007, 47015 } },
    [41501] = { choice = { 47136, 47144 } },
    [41502] = { choice = { 47137, 47145 } },
    [41503] = { choice = { 47138, 47146 } },
    [41504] = { choice = { 47139, 47147 } },
    [41505] = { choice = { 47140, 47148 } },
    [41506] = { choice = { 47141, 47149 } },
    [41507] = { choice = { 47142, 47150 } },
    [41508] = { choice = { 47143, 47151 } },
    [41509] = { choice = { 47120, 47128 } },
    [41510] = { choice = { 47121, 47129 } },
    [41511] = { choice = { 47122, 47130 } },
    [41512] = { choice = { 47123, 47131 } },
    [41513] = { choice = { 47124, 47132 } },
    [41514] = { choice = { 47125, 47133 } },
    [41515] = { choice = { 47126, 47134 } },
    [41516] = { choice = { 47127, 47135 } },
    [41518] = { xp = 2200, reward = { 70232 } },
    [41519] = { xp = 1200 },
    [41520] = { xp = 4200 },
    [41521] = { xp = 2200, reward = { 70233 } },
    [41522] = { xp = 1200 },
    [41523] = { xp = 4200 },
    [41524] = { xp = 2200, reward = { 70238 } },
    [41525] = { xp = 1200 },
    [41526] = { xp = 4200 },
    [41527] = { xp = 2200, reward = { 70235 } },
    [41528] = { xp = 1200 },
    [41529] = { xp = 4200 },
    [41530] = { xp = 2200, reward = { 70234 } },
    [41531] = { xp = 1200 },
    [41532] = { xp = 4200 },
    [41533] = { xp = 2200, reward = { 70231 } },
    [41534] = { xp = 1200 },
    [41535] = { xp = 4200 },
    [41536] = { xp = 2200, reward = { 70228 } },
    [41537] = { xp = 1200 },
    [41538] = { xp = 4200 },
    [41539] = { xp = 2200, reward = { 70229 } },
    [41540] = { xp = 1200 },
    [41541] = { xp = 4200 },
    [41542] = { xp = 2200, reward = { 70227 } },
    [41543] = { xp = 1200 },
    [41544] = { xp = 4200 },
    [41545] = { xp = 2200, reward = { 70230 } },
    [41546] = { xp = 1200 },
    [41547] = { xp = 4200 },
    [41548] = { xp = 2200, reward = { 70236 } },
    [41549] = { xp = 1200 },
    [41550] = { xp = 4200 },
    [41634] = { xp = 2350, choice = { 58012, 58013 } },
    [41635] = { xp = 2350, reward = { 58020 } },
    [41636] = { xp = 2050 },
    [41637] = { xp = 1650, reward = { 58014 } },
    [41638] = { xp = 2900 },
    [41639] = { xp = 2750, choice = { { 3828, 2 }, { 3823, 2 }, { 9036, 2 } } },
    [41640] = { choice = { 58124, 58125, 58126 } },
    [41641] = { xp = 1050 },
    [41642] = { xp = 2150 },
    [41643] = { xp = 850 },
    [41644] = { xp = 2850 },
    [41645] = { xp = 2850 },
    [41646] = { xp = 2750, choice = { 58015, 58016 } },
    [41647] = { xp = 850 },
    [41648] = { xp = 3050 },
    [41656] = { xp = 2700, choice = { 41709, 41851 } },
    [41657] = { xp = 500 },
    [41658] = { xp = 3150, choice = { 41713, 41714, 41715 } },
    [41659] = { xp = 2650 },
    [41660] = { xp = 2300, choice = { 41717, 41718 } },
    [41661] = { xp = 2250, reward = { 58025 } },
    [41662] = { xp = 3250 },
    [41663] = { xp = 210 },
    [41664] = { xp = 1250 },
    [41665] = { xp = 440, choice = { 58034, 58035 } },
    [41666] = { xp = 1150, reward = { { 70241, 5 } } },
    [41667] = { xp = 1350, reward = { 58026 } },
    [41668] = { xp = 1950, reward = { 4536 } },
    [41669] = { xp = 440, reward = { 58027 } },
    [41670] = { xp = 2083 },
    [41671] = { reward = { 58028 } },
    [41672] = { xp = 2450 },
    [41673] = { xp = 2850 },
    [41674] = { xp = 2250, choice = { 58029, 58030 } },
    [41675] = { xp = 2150 },
    [41676] = { xp = 3350, choice = { 58037, 58036, 58038 } },
    [41677] = { xp = 2150, choice = { 58031, 58032 } },
    [41678] = { xp = 3333, reward = { 58033 } },
    [41679] = { xp = 2450 },
    [41680] = { xp = 700 },
    [41681] = { xp = 2850, reward = { 58029 } },
    [41682] = { xp = 2150, reward = { 58032, 10050 } },
    [41683] = { xp = 3350, choice = { 58036, 58037, 58038 } },
    [41684] = { xp = 2100 },
    [41685] = { xp = 300, choice = { 58022, 58023, 58024 } },
    [41686] = { xp = 300 },
    [41687] = { xp = 950, choice = { 58017, 58021 } },
    [41688] = { xp = 2650 },
    [41689] = { xp = 2650 },
    [41690] = { xp = 1250 },
    [41691] = { xp = 2850, reward = { 31829 } },
    [41692] = { xp = 1400 },
    [41693] = { xp = 1850 },
    [41694] = { xp = 3400, choice = { 58062, 58063 } },
    [41695] = { xp = 400 },
    [41696] = { xp = 2600 },
    [41697] = { xp = 2700, reward = { 58064 } },
    [41698] = { xp = 3000, reward = { { 6714, 10 } } },
    [41699] = { xp = 300 },
    [41700] = { xp = 2800, choice = { 58068, 58067 } },
    [41701] = { xp = 2600 },
    [41702] = { xp = 3200, choice = { 58069, 58070 } },
    [41703] = { xp = 3200, choice = { 58071, 58072 } },
    [41704] = { xp = 2600 },
    [41705] = { xp = 2400 },
    [41706] = { xp = 2600 },
    [41707] = { xp = 2800 },
    [41708] = { xp = 3017, choice = { 58074, 58075 } },
    [41709] = { xp = 2500 },
    [41710] = { xp = 3000 },
    [41711] = { xp = 3100, reward = { 58079 }, choice = { 58077, 58078 } },
    [41712] = { xp = 440, reward = { { 6533, 5 } } },
    [41716] = { xp = 40 },
    [41717] = { xp = 2550 },
    [41718] = { xp = 120 },
    [41719] = { xp = 3400 },
    [41720] = { xp = 2650 },
    [41721] = { xp = 3800, choice = { 41785, 41786, 41787 } },
    [41722] = { xp = 2450 },
    [41723] = { xp = 2250 },
    [41724] = { xp = 2850, choice = { 41789, 41790 } },
    [41725] = { xp = 2050 },
    [41726] = { xp = 2350, choice = { 41793, 41794 } },
    [41727] = { xp = 1850 },
    [41728] = { xp = 2250 },
    [41729] = { xp = 2400 },
    [41730] = { xp = 3450 },
    [41731] = { xp = 300, reward = { 41798 } },
    [41732] = { xp = 800 },
    [41733] = { xp = 3450, reward = { 41801 } },
    [41734] = { xp = 800 },
    [41735] = { xp = 40 },
    [41736] = { xp = 2150 },
    [41737] = { xp = 2150 },
    [41738] = { xp = 2600 },
    [41739] = { xp = 300 },
    [41740] = { xp = 2850 },
    [41741] = { xp = 200 },
    [41742] = { xp = 4150, choice = { 41815, 41816, 41817, 41818 } },
    [41746] = { xp = 7800, reward = { { 2455, 2 } } },
    [41747] = { xp = 400, choice = { 1180, 1181 } },
    [41748] = { xp = 1375, reward = { 41824 } },
    [41749] = { xp = 2400, choice = { 41826, 41827, 41828 } },
    [41750] = { xp = 2350, reward = { 41830 } },
    [41751] = { xp = 3100, choice = { 41831, 41832, 41833 } },
    [41752] = { xp = 2100 },
    [41753] = { xp = 2100, reward = { 41836 } },
    [41754] = { xp = 2100 },
    [41755] = { xp = 480, choice = { 41838, 41839, 41840 } },
    [41756] = { xp = 2217 },
    [41757] = { xp = 2917, choice = { 41842, 41843, 41844 } },
    [41758] = { xp = 3300, choice = { 41854, 41855 } },
    [41759] = { xp = 3300, choice = { 41854, 41855 } },
    [41760] = { xp = 4200, reward = { 58073 } },
    [41761] = { xp = 2900, choice = { 58065, 58066 } },
    [41762] = { xp = 3517 },
    [41763] = { xp = 3300 },
    [41764] = { xp = 3400, reward = { 58167 } },
    [41765] = { xp = 3400 },
    [41766] = { xp = 4200 },
    [41767] = { xp = 1200, choice = { 58168, 58169, 58170, 58171 } },
    [41768] = { xp = 2550, choice = { 58018, 58019 } },
    [41774] = { reward = { 41876 } },
    [41783] = { xp = 2400, reward = { 58076 } },
    [41785] = { xp = 2400, choice = { 58234, 58235, 58236 } },
    [41786] = { xp = 240 },
    [41787] = { xp = 4200, choice = { 58080, 58081, 58082, 58083 } },
    [41788] = { xp = 1900 },
    [41789] = { xp = 5750 },
    [41790] = { xp = 5250, choice = { 41898, 41899 } },
    [41791] = { xp = 420 },
    [41792] = { xp = 420 },
    [41793] = { xp = 420 },
    [41794] = { xp = 420 },
    [41795] = { xp = 420 },
    [41796] = { xp = 420 },
    [41797] = { xp = 420 },
    [41798] = { xp = 420 },
    [41799] = { xp = 420 },
    [41800] = { xp = 2950 },
    [41801] = { xp = 750 },
    [41802] = { xp = 3150 },
    [41803] = { xp = 750 },
    [41804] = { xp = 3350 },
    [41805] = { xp = 4520, reward = { { 3928, 3 } } },
    [41806] = { xp = 1250 },
    [41807] = { xp = 3550 },
    [41808] = { xp = 800 },
    [41809] = { xp = 4800, choice = { 41912, 41911, 41910 } },
    [41810] = { reward = { 41915 } },
    [41811] = { xp = 4150, choice = { 41916, 41917 } },
    [41812] = { xp = 2450, reward = { 41919 } },
    [41813] = { xp = 2583, reward = { { 41944, 5 } } },
    [41814] = { xp = 4083, choice = { 58261, 58262 } },
    [41815] = { xp = 2800 },
    [41816] = { xp = 2800 },
    [41817] = { xp = 3000 },
    [41818] = { xp = 3000, choice = { 58263, 58264, 58265 } },
    [41819] = { xp = 2800 },
    [41820] = { xp = 2500, reward = { 58266 } },
    [41821] = { xp = 4200 },
    [41822] = { xp = 2800, reward = { 58267 } },
    [41823] = { xp = 3200 },
    [41824] = { xp = 4200 },
    [41825] = { xp = 2000, choice = { 58268, 58269, 58270 } },
    [41826] = { xp = 2800 },
    [41827] = { xp = 1500 },
    [41828] = { xp = 2400, reward = { 58271 } },
    [41829] = { xp = 2800 },
    [41830] = { xp = 2400 },
    [41831] = { xp = 2800 },
    [41832] = { xp = 3400 },
    [41833] = { xp = 4900 },
    [41834] = { xp = 2500, choice = { 58272, 58273, 58274 } },
    [41835] = { xp = 2600 },
    [41836] = { xp = 2800 },
    [41837] = { xp = 2000, reward = { 41913 } },
    [41838] = { xp = 2800 },
    [41840] = { xp = 1400 },
    [41841] = { xp = 1400, choice = { 58277, 58278 } },
    [41842] = { xp = 3733, choice = { 58279, 58280 } },
    [41843] = { xp = 3617 },
    [41844] = { xp = 3267, reward = { 58281 } },
    [41845] = { xp = 3617 },
    [41846] = { xp = 450 },
    [41847] = { xp = 450 },
    [41848] = { xp = 2250 },
    [41849] = { xp = 3350, choice = { 41946, 41947 } },
    [41850] = { xp = 3200 },
    [41851] = { xp = 3200 },
    [41852] = { xp = 3200 },
    [41853] = { xp = 3250, choice = { 41952, 41953 } },
    [41854] = { xp = 1500, reward = { { 4623, 3 } } },
    [41855] = { xp = 3000 },
    [41856] = { xp = 3100, choice = { 41955, 41956 } },
    [41857] = { xp = 2560 },
    [41858] = { xp = 2730, choice = { 41958, 41959 } },
    [41859] = { xp = 1550 },
    [41862] = { xp = 450 },
    [41863] = { xp = 2660 },
    [41864] = { xp = 2600, reward = { 41964 } },
    [41865] = { xp = 2720 },
    [41866] = { xp = 2450 },
    [41867] = { xp = 2350 },
    [41868] = { xp = 2550, reward = { { 1710, 5 } } },
    [41869] = { xp = 2460 },
    [41870] = { xp = 2660, reward = { 41971 } },
    [41871] = { xp = 450 },
    [41872] = { xp = 2400 },
    [41873] = { xp = 900, reward = { 41975 } },
    [41874] = { xp = 2580 },
    [41875] = { xp = 2400 },
    [41876] = { xp = 450 },
    [41877] = { xp = 650 },
    [41878] = { xp = 650 },
    [41879] = { xp = 3500, reward = { 41980 } },
    [41880] = { xp = 3450 },
    [41881] = { xp = 2600 },
    [41882] = { xp = 850, choice = { 41966, 41967, 41968 } },
    [41883] = { xp = 500 },
    [41884] = { xp = 3150, choice = { 41713, 41714, 41715 } },
    [41885] = { xp = 3150 },
    [41886] = { xp = 3150 },
    [41888] = { reward = { 41986 } },
    [41889] = { reward = { 41990 } },
    [41890] = { reward = { 41986 } },
    [41891] = { reward = { 41986 } },
    [41892] = { reward = { 41990 } },
    [41893] = { xp = 500 },
    [41894] = { xp = 1850 },
    [41895] = { xp = 650 },
    [41897] = { reward = { 41986 } },
    [41898] = { xp = 4250, choice = { 41997, 41998, 41999 } },
    [41905] = { xp = 1320 },
    [41906] = { xp = 1320, choice = { { 929, 3 }, { 3385, 3 } } },
    [41907] = { choice = { 42074, 42075 } },
    [41910] = { xp = 250 },
    [41911] = { xp = 4250 },
    [41912] = { xp = 1850 },
    [41913] = { xp = 5950 },
    [41914] = { xp = 6650 },
    [41915] = { xp = 850 },
    [41916] = { xp = 7500, choice = { 33347, 33348, 33349, 33350 } },
    [41917] = { xp = 950, reward = { 33351 } },
    [41918] = { xp = 4800 },
    [41920] = { xp = 4900 },
    [41921] = { xp = 1200 },
    [41922] = { xp = 1200 },
    [41935] = { xp = 2300 },
    [41936] = { xp = 2300 },
    [41938] = { xp = 250 },
    [41939] = { xp = 2508, choice = { 58127, 58128, 58129 } },
    [41940] = { xp = 2833, choice = { { 3928, 3 }, { 6149, 3 } } },
    [41941] = { xp = 6300 },
    [41942] = { xp = 6500, choice = { 33860, 33861, 33862 } },
    [41943] = { xp = 6183, choice = { 33863, 33864, 33865 } },
    [41944] = { xp = 6300, reward = { 53038 } },
    [41945] = { xp = 6300, choice = { 33352, 33353, 33354 } },
    [41946] = { xp = 5800, reward = { { 42000, 10 }, 33355 } },
    [41947] = { xp = 7500, choice = { 33356, 33357, 33358 } },
    [41948] = { xp = 6300 },
    [41950] = { xp = 1200 },
    [41951] = { xp = 800 },
    [41952] = { xp = 6800 },
    [41953] = { xp = 8867, choice = { 33361, 33362, 33363, 33364 } },
    [41954] = { xp = 5800 },
    [41955] = { xp = 5800 },
    [41956] = { reward = { 58312 } },
    [41957] = { reward = { 58312 } },
    [41958] = { reward = { 58312 } },
    [41959] = { reward = { 58312 } },
    [41960] = { reward = { 58312 } },
    [41961] = { reward = { 58312 } },
    [41967] = { xp = 2000 },
    [41968] = { xp = 4850, choice = { 42247, 42248, 42249 } },
    [41969] = { xp = 3467, choice = { 42251, 42252 } },
    [41972] = { xp = 450 },
    [41973] = { xp = 400 },
    [41974] = { xp = 5000, choice = { 42259, 42260 } },
    [41975] = { xp = 1800 },
    [41976] = { xp = 2350 },
    [41977] = { xp = 2350, reward = { 42263 } },
    [41978] = { xp = 2200, choice = { 42264, 42265 } },
    [41979] = { xp = 410 },
    [41980] = { xp = 80 },
    [41981] = { xp = 80 },
    [41982] = { xp = 3400, choice = { 42268, 42269, 42270 } },
    [41983] = { xp = 4300, reward = { 42333 } },
    [41984] = { xp = 4300, reward = { 42332 } },
    [41985] = { xp = 4300, reward = { 42335 } },
    [41986] = { reward = { 42272 } },
    [41988] = { xp = 1200 },
    [41989] = { xp = 3900, choice = { 33866, 35999 } },
    [41990] = { xp = 6100, choice = { 33359, 33360 } },
    [41991] = { xp = 4100, choice = { 42254, 42255 } },
    [41992] = { xp = 6300 },
    [41993] = { xp = 6300, choice = { 42359, 42360, 42361 } },
    [41994] = { xp = 6500, reward = { 42362 } },
    [41995] = { xp = 6300 },
    [41996] = { xp = 6300, reward = { { 6533, 3 } } },
    [41997] = { xp = 7000 },
    [41998] = { xp = 6300 },
    [41999] = { xp = 6300, choice = { 42363, 42364 } },
    [42000] = { xp = 6300, reward = { 42365 } },
    [42001] = { xp = 6300 },
    [42006] = { xp = 1677 },
    [42007] = { xp = 1240, reward = { 136 } },
    [42008] = { xp = 1458, reward = { 158 } },
    [42010] = { xp = 6700 },
    [42011] = { xp = 6300 },
    [42012] = { xp = 3600, reward = { 42366 } },
    [42013] = { xp = 6300 },
    [42014] = { xp = 6500, choice = { 42367, 42368 } },
    [42015] = { xp = 6300, choice = { 42369, 42370 } },
    [42016] = { xp = 6300 },
    [42017] = { xp = 6500 },
    [42018] = { xp = 6300, reward = { 42371 } },
    [42019] = { xp = 6500, choice = { 42377, 42378 } },
    [42020] = { xp = 6300 },
    [42037] = { xp = 1113, choice = { 42321, 42322 } },
    [42038] = { xp = 1375 },
    [42039] = { xp = 1200, choice = { 42323, 42324, 42325 } },
    [42040] = { xp = 1489 },
    [42041] = { xp = 4800 },
    [42042] = { xp = 8100, choice = { 42338, 42339, 42340, 42341 } },
    [42043] = { xp = 7600 },
    [42044] = { xp = 1200 },
    [42046] = { xp = 6800 },
    [42047] = { xp = 6300 },
    [42048] = { xp = 6300 },
    [42049] = { xp = 3150 },
    [42050] = { xp = 3150 },
    [42051] = { choice = { 42372, 42373, 42374 } },
    [42052] = { xp = 9300 },
    [42053] = { xp = 9300, choice = { 42375, 42376 } },
    [42055] = { xp = 100 },
    [42056] = { xp = 250, reward = { 42358 } },
    [42061] = { xp = 760 },
    [42062] = { xp = 760 },
    [42063] = { xp = 760 },
    [42064] = { xp = 4900, choice = { 33870, 33871 } },
    [42065] = { xp = 4900 },
    [42066] = { xp = 4500 },
    [42067] = { xp = 4500 },
    [42068] = { xp = 450 },
    [42069] = { xp = 5100, choice = { 33867, 33868 } },
    [42070] = { xp = 500 },
    [42071] = { xp = 500 },
    [42072] = { xp = 500 },
    [42073] = { xp = 500 },
    [42074] = { xp = 4200 },
    [42075] = { xp = 8100 },
    [42076] = { xp = 8100 },
    [42077] = { xp = 9200, choice = { 42382, 42383, 42384 } },
    [42078] = { xp = 4200 },
    [42079] = { xp = 1800, reward = { 42386 } },
    [42080] = { xp = 4200 },
    [42081] = { xp = 300 },
    [42082] = { xp = 4500 },
    [42083] = { xp = 4800 },
    [42084] = { xp = 7250 },
    [42085] = { xp = 650, choice = { 42391, 42392, 42393 } },
    [42086] = { xp = 4500 },
    [42087] = { xp = 4900, reward = { 33878 } },
    [42088] = { xp = 4900, reward = { 33877 } },
    [42089] = { xp = 4900 },
    [42090] = { xp = 5100, choice = { 33872, 33874 } },
    [42091] = { xp = 5100, reward = { 33875 } },
    [42092] = { xp = 5100, reward = { 33876 } },
    [42093] = { xp = 4400 },
    [42094] = { xp = 4900, reward = { 33873 } },
    [42095] = { xp = 3200 },
    [42096] = { xp = 4900 },
    [42097] = { xp = 5100 },
    [42098] = { xp = 5900 },
    [42099] = { xp = 5900 },
    [42201] = { reward = { 98801 } },
    [42202] = { reward = { 98800 } },
    [42203] = { reward = { 98923 } },
    [50002] = { reward = { 50065 } },
    [50004] = { reward = { 50065 } },
    [50227] = { reward = { 50071 } },
    [50230] = { reward = { 6183 } },
    [50305] = { xp = 6830, reward = { 3678 } },
    [50310] = { xp = 833, reward = { 50522, 51002 } },
    [50311] = { xp = 833, reward = { 51004 } },
    [50312] = { xp = 833, reward = { 50523, 51003 } },
    [50313] = { xp = 833, reward = { 51005 } },
    [50315] = { xp = 833, reward = { 51006 } },
    [50316] = { reward = { 51009 } },
    [50318] = { reward = { 51060 } },
    [50319] = { xp = 2000, reward = { 51060 } },
    [50320] = { xp = 2000, reward = { 17712 } },
    [50321] = { xp = 2000, reward = { 51250, 51251 } },
    [50322] = { xp = 6667 },
    [50323] = { xp = 6667 },
    [50326] = { xp = 5833, reward = { 51253 } },
    [50328] = { xp = 1650, reward = { { 21519, 10 }, { 21721, 10 } } },
    [50330] = { xp = 6667 },
    [50331] = { xp = 6667 },
    [50332] = { xp = 6667 },
    [55000] = { xp = 4000 },
    [55001] = { xp = 4000 },
    [55002] = { xp = 1500 },
    [55003] = { xp = 3750, reward = { 81294 } },
    [55004] = { xp = 3750 },
    [55005] = { xp = 1350, choice = { 81316, 81317 } },
    [55006] = { xp = 2700, choice = { 81319, 81320 } },
    [55007] = { xp = 750 },
    [55008] = { xp = 750 },
    [55009] = { xp = 750 },
    [55010] = { xp = 4250, reward = { 81321 } },
    [55011] = { xp = 1227 },
    [55012] = { xp = 1391 },
    [55013] = { xp = 900 },
    [55014] = { xp = 3850 },
    [55015] = { xp = 3850 },
    [55016] = { xp = 5150, reward = { 81325 } },
    [55017] = { xp = 1250 },
    [55018] = { xp = 7250, choice = { 81328, 81329, 81330 } },
    [55019] = { xp = 720 },
    [55020] = { xp = 275 },
    [55021] = { xp = 2850 },
    [55022] = { xp = 250 },
    [55023] = { xp = 1150 },
    [55025] = { xp = 1250 },
    [55026] = { xp = 375 },
    [55027] = { xp = 2075 },
    [55028] = { xp = 150 },
    [55029] = { xp = 150 },
    [55030] = { xp = 850 },
    [55031] = { xp = 3250 },
    [55032] = { xp = 2175, reward = { 81340 } },
    [55035] = { xp = 1750, reward = { 81341 } },
    [55036] = { xp = 400 },
    [55037] = { xp = 2700 },
    [55038] = { xp = 650 },
    [55039] = { xp = 2675 },
    [55040] = { xp = 3150, reward = { 81342 } },
    [55041] = { xp = 2050 },
    [55042] = { xp = 1550 },
    [55043] = { xp = 1750, reward = { { 9260, 5 } } },
    [55044] = { xp = 950 },
    [55045] = { xp = 7950 },
    [55046] = { xp = 3795 },
    [55047] = { xp = 4495 },
    [55048] = { xp = 1119 },
    [55049] = { xp = 1695 },
    [55050] = { xp = 1750, reward = { 81349 } },
    [55051] = { xp = 3250, reward = { 81339 } },
    [55200] = { xp = 1750 },
    [55201] = { xp = 2175, reward = { 81402 } },
    [55202] = { xp = 500 },
    [55203] = { xp = 900 },
    [55204] = { xp = 475 },
    [55205] = { xp = 474 },
    [55206] = { xp = 2175 },
    [55207] = { xp = 575 },
    [55208] = { xp = 1025 },
    [55209] = { xp = 1375 },
    [55210] = { xp = 2575 },
    [55211] = { xp = 345, reward = { 81411 } },
    [55212] = { xp = 300 },
    [55213] = { xp = 900 },
    [55215] = { xp = 175 },
    [55216] = { xp = 275 },
    [55217] = { xp = 175 },
    [55218] = { xp = 272 },
    [55219] = { xp = 500 },
    [55220] = { xp = 1075 },
    [55221] = { xp = 2075 },
    [55222] = { xp = 475 },
    [55223] = { xp = 1000 },
    [55224] = { xp = 500 },
    [55225] = { xp = 3500, choice = { 81416, 81417, 81418 } },
    [55300] = { reward = { 83518 } },
    [60005] = { xp = 7750, reward = { 4241 } },
    [60007] = { xp = 14420, reward = { 51221 } },
    [60008] = { xp = 14420, reward = { 51224, 51219 } },
    [60010] = { xp = 3667, reward = { { 51267, 5 } } },
    [60011] = { xp = 1000 },
    [60012] = { xp = 1000 },
    [60013] = { reward = { 21044 } },
    [60020] = { xp = 2500, reward = { 51300, 51301 } },
    [60030] = { reward = { 51217 } },
    [60031] = { reward = { 51217 } },
    [60032] = { reward = { 51217 } },
    [60033] = { reward = { 51217 } },
    [60034] = { reward = { 51217 } },
    [60035] = { reward = { 51217 } },
    [60036] = { reward = { { 51217, 3 } } },
    [60040] = { xp = 8330, choice = { 51400, 51401 } },
    [60041] = { xp = 8330, reward = { 51330, 51332 } },
    [60042] = { xp = 9170, reward = { { 858, 3 } }, choice = { 51403, 51810 } },
    [60050] = { xp = 4670 },
    [60060] = { xp = 2750, reward = { 51705, 51719, { 11018, 20 } } },
    [60061] = { xp = 2750, reward = { 51705, 51719, { 11018, 20 } } },
    [60065] = { xp = 3667 },
    [60070] = { xp = 7500 },
    [60071] = { xp = 4200 },
    [60072] = { xp = 4400 },
    [60073] = { xp = 6100, reward = { 51755 } },
    [60074] = { xp = 6100, choice = { 51756, 51757 } },
    [60104] = { xp = 5830, reward = { 51310 } },
    [60107] = { xp = 7500 },
    [60108] = { xp = 3300, reward = { 51805 } },
    [60109] = { xp = 2000 },
    [60110] = { xp = 5000, reward = { 51816, 51817 } },
    [60111] = { xp = 9750, reward = { 51818, 51819 } },
    [60112] = { xp = 3920, reward = { 51820, 51821 } },
    [60113] = { xp = 5070 },
    [60114] = { xp = 5210, choice = { 51825, 51824 } },
    [60115] = { xp = 6700, reward = { 51829 }, choice = { 51827, 51828 } },
    [60116] = { xp = 2950, choice = { 51832, 51833, 51834 } },
    [60117] = { xp = 1200 },
    [60119] = { xp = 3500, choice = { 51842, 51843, 51844 } },
    [60120] = { xp = 7800 },
    [60121] = { xp = 2000 },
    [60122] = { xp = 4220 },
    [60124] = { xp = 2200, choice = { 51848, 51849 } },
    [60125] = { xp = 1700, choice = { 51850, 51851 } },
    [60130] = { xp = 6000, reward = { 51856 } },
    [60131] = { xp = 2373, reward = { 4950 } },
    [60132] = { xp = 2550 },
    [60133] = { xp = 925 },
    [60134] = { xp = 740, choice = { 51861, 51862 } },
    [60135] = { xp = 3333, choice = { 51864, 51865 } },
    [60137] = { xp = 3333, choice = { 51864, 51865 } },
    [60138] = { xp = 3960, reward = { 5081 } },
    [60139] = { xp = 4580, reward = { { 118, 5 } } },
    [60140] = { xp = 4580 },
    [60141] = { xp = 3670, reward = { 4238 } },
    [60142] = { xp = 2920, choice = { { 3239, 2 }, { 2862, 2 } } },
    [60143] = { xp = 7500, choice = { 2576, 2575, 2577, { 2589, 10 } } },
    [60145] = { xp = 3500, choice = { 51875, 51876, 51877 } },
    [60147] = { xp = 2500, choice = { 51880, 51881, 51882 } },
    [60148] = { xp = 3330, choice = { 51885, 51886 } },
    [60150] = { xp = 3330, choice = { 51887, 51888 } },
    [60152] = { xp = 3600 },
    [60153] = { xp = 6100, choice = { 51896, 51897 } },
    [60154] = { xp = 6300 },
    [60155] = { xp = 3000, choice = { 81014, 81015 } },
    [60160] = { xp = 8400 },
    [60161] = { xp = 8400 },
    [60162] = { xp = 8400 },
    [60163] = { xp = 4200 },
    [70000] = { xp = 1067 },
    [70001] = { xp = 1067, reward = { 83002 } },
    [70002] = { xp = 640 },
    [70003] = { xp = 640, reward = { 83003 } },
    [70020] = { xp = 360 },
    [70021] = { xp = 1750, reward = { 1970 } },
    [70022] = { xp = 1750, reward = { 70003 } },
    [70023] = { xp = 867 },
    [70024] = { xp = 2533, reward = { 933 } },
    [70025] = { xp = 3033, choice = { 70004, 70005, 70006 } },
    [70026] = { xp = 3267, reward = { 70008 } },
    [70027] = { xp = 600 },
    [70028] = { xp = 3267, choice = { 70010, 70011 } },
    [70029] = { xp = 2300 },
    [70030] = { xp = 750 },
    [70031] = { xp = 3250, reward = { 70009 } },
    [70032] = { xp = 600 },
    [70033] = { xp = 4400, choice = { 70012, 81290 } },
    [70034] = { xp = 2750, reward = { 70014 } },
    [70040] = { xp = 900, reward = { 83519 } },
    [70049] = { xp = 3450 },
    [70050] = { xp = 3450 },
    [70051] = { xp = 6300, reward = { 70032 } },
    [70052] = { xp = 419, reward = { 70033 } },
    [70053] = { xp = 1050, reward = { 70034 } },
    [70054] = { xp = 1000 },
    [70055] = { xp = 2000, choice = { 70036, 70037 } },
    [70056] = { xp = 2000 },
    [70057] = { xp = 2000, reward = { 70045 } },
    [70058] = { xp = 2500, choice = { 70046, 70047, 70048 } },
    [80100] = { xp = 1750, choice = { 80101, 80102 } },
    [80101] = { xp = 2500, reward = { { 80104, 5 } } },
    [80102] = { xp = 2000, choice = { 80105, 80106, 80107, 80113 } },
    [80103] = { xp = 2500, choice = { 80108, 80109, 80110, 80111 } },
    [80104] = { xp = 2000, choice = { 80115, 80116, 80117, 80118 } },
    [80105] = { xp = 3000, choice = { 80120, 80121 } },
    [80106] = { xp = 3000, choice = { 80122, 80123 } },
    [80107] = { xp = 4000, choice = { 80124, 80125 } },
    [80108] = { xp = 3000, choice = { 80126, 80127, 80128, 80129 } },
    [80109] = { xp = 3000, choice = { { 159, 5 }, { 7097, 5 } } },
    [80110] = { xp = 3000, choice = { 80131, 80132, 80133 } },
    [80115] = { xp = 400 },
    [80116] = { xp = 400 },
    [80117] = { xp = 400 },
    [80118] = { xp = 400 },
    [80119] = { xp = 400 },
    [80120] = { xp = 2000 },
    [80121] = { xp = 3550 },
    [80200] = { xp = 400 },
    [80201] = { xp = 900, choice = { 80202, 80203 } },
    [80203] = { xp = 3100, choice = { 80204, 80205 } },
    [80204] = { xp = 3430, choice = { 80206, 80207, 80208, 80211 } },
    [80205] = { xp = 3430, choice = { 80212, 80213, 80214, 80215 } },
    [80206] = { xp = 3430 },
    [80207] = { xp = 3730, choice = { 80217, 80218, 80219, 80220 } },
    [80208] = { xp = 3730, reward = { 80221 } },
    [80209] = { xp = 4230 },
    [80210] = { xp = 4400, choice = { { 118, 5 }, { 2455, 5 } } },
    [80211] = { xp = 400 },
    [80212] = { xp = 400 },
    [80213] = { xp = 400 },
    [80214] = { xp = 400 },
    [80215] = { xp = 400 },
    [80216] = { xp = 400 },
    [80217] = { xp = 3080, reward = { 80234 } },
    [80219] = { xp = 645 },
    [80220] = { xp = 1670 },
    [80250] = { xp = 10830 },
    [80251] = { xp = 10830 },
    [80256] = { xp = 10000 },
    [80260] = { xp = 650, reward = { 80410 } },
    [80261] = { xp = 650 },
    [80262] = { xp = 650 },
    [80263] = { xp = 650 },
    [80264] = { xp = 650 },
    [80265] = { xp = 650 },
    [80289] = { xp = 475 },
    [80290] = { xp = 2475 },
    [80291] = { xp = 3575 },
    [80292] = { xp = 575 },
    [80300] = { xp = 10830 },
    [80302] = { xp = 10830 },
    [80305] = { xp = 25500, reward = { 19222 } },
    [80306] = { xp = 10830 },
    [80307] = { xp = 1773 },
    [80308] = { xp = 2319, reward = { 80400 } },
    [80309] = { xp = 1354 },
    [80310] = { xp = 1354, reward = { { 21114, 10 } } },
    [80311] = { xp = 1607 },
    [80312] = { xp = 3367, choice = { 80860, 80861 } },
    [80313] = { xp = 10830 },
    [80314] = { xp = 10830 },
    [80315] = { xp = 10830, reward = { { 80866, 5 } } },
    [80320] = { xp = 2418 },
    [80321] = { xp = 1269 },
    [80322] = { xp = 1483 },
    [80323] = { xp = 2183 },
    [80330] = { xp = 850 },
    [80331] = { xp = 8400 },
    [80332] = { xp = 8400 },
    [80333] = { xp = 8400 },
    [80334] = { xp = 4200 },
    [80339] = { xp = 850 },
    [80340] = { xp = 8400 },
    [80341] = { xp = 8400 },
    [80342] = { xp = 8400 },
    [80343] = { xp = 4200 },
    [80350] = { xp = 400 },
    [80352] = { xp = 1517 },
    [80353] = { xp = 1517 },
    [80366] = { xp = 850 },
    [80369] = { xp = 1067, reward = { { 15723, 10 } } },
    [80370] = { xp = 650 },
    [80371] = { xp = 1650 },
    [80372] = { xp = 3300 },
    [80373] = { xp = 6600 },
    [80375] = { xp = 650 },
    [80376] = { xp = 1650 },
    [80377] = { xp = 3300 },
    [80378] = { xp = 6600 },
    [80380] = { xp = 1417, reward = { 81116 } },
    [80381] = { xp = 1417, reward = { 81118 }, choice = { 81111, 81112 } },
    [80382] = { xp = 1417, reward = { 81110 } },
    [80383] = { xp = 1417, reward = { 21168 }, choice = { 81113, 81114 } },
    [80384] = { xp = 7750, reward = { 81159 } },
    [80386] = { xp = 775 },
    [80390] = { xp = 3108 },
    [80391] = { xp = 1450, reward = { { 2683, 5 } } },
    [80392] = { xp = 3500 },
    [80393] = { xp = 4833, choice = { 51766, 51767, 51768 } },
    [80395] = { xp = 1910 },
    [80396] = { xp = 2673, reward = { 51792 } },
    [80397] = { xp = 1200, reward = { { 2459, 5 } } },
    [80398] = { xp = 1633 },
    [80399] = { xp = 8500, choice = { 59993, 59994 } },
    [80400] = { xp = 4967 },
    [80401] = { choice = { 81253, 81252, 81251, 81250 } },
    [80403] = { xp = 1350 },
    [80404] = { xp = 1633 },
    [80405] = { xp = 3300 },
    [80407] = { xp = 1517 },
    [80408] = { xp = 4850 },
    [80409] = { xp = 1517, choice = { 51793, 51794 } },
    [80410] = { xp = 1067 },
    [80411] = { xp = 1067, reward = { 81288 } },
    [80604] = { xp = 1067 },
    [80605] = { xp = 1067, choice = { 82950, 82951, 82952, 82953 } },
    [80606] = { xp = 2000, reward = { 84039 } },
    [80700] = { reward = { 53000 } },
    [80702] = { xp = 1067 },
    [80703] = { xp = 1067 },
    [80704] = { xp = 1067 },
    [80705] = { xp = 1067 },
    [80706] = { xp = 1067 },
    [80707] = { xp = 1067 },
    [80708] = { xp = 1067 },
    [80709] = { xp = 1067 },
    [80710] = { xp = 1067 },
    [80711] = { xp = 1067, reward = { 53005 } },
    [80721] = { xp = 1067 },
    [80722] = { xp = 1067 },
    [80723] = { xp = 1067 },
    [80724] = { xp = 1067 },
    [80725] = { xp = 1067 },
    [80726] = { xp = 1067 },
    [80727] = { xp = 1067 },
    [80728] = { xp = 1067 },
    [80729] = { xp = 1067 },
    [80730] = { xp = 1067 },
    [80738] = { reward = { 53016 } },
    [80739] = { reward = { 53017 } },
    [80740] = { xp = 245, reward = { 91792 } },
    [80755] = { xp = 4200 },
    [140821] = { xp = 440, reward = { 50246 } },
    [1140820] = { xp = 440, reward = { 50245 } },
}
```

## README.md
```md
# pfExtend

English | [简体中文](README-zhCN.md)

pfExtend is an extension addon for [pfQuest](https://github.com/shagu/pfQuest), providing monster loot display, quest chain visualization and quest reward lookup. Compatible with **Turtle WoW** (1.12.0 client).

## Features

### ShowLoots - Monster Loot Display

When hovering over a monster, automatically displays its full loot table in the tooltip.
![ShowLoots Browser](img/Snipaste_2026-02-10_17-51-52.jpg)
**Key Features:**
- **Real-time Loot Preview**: Hover over any monster to see its complete drop list directly in the game tooltip
- **Drop Rate Visualization**: Shows exact drop percentages with color-coded indicators (green = common, red = rare)
- **Smart Filtering**: Filter loot by item quality (Poor, Common, Uncommon, Rare, Epic, Legendary)
- **Favorites System**: Mark items as favorites to highlight them in the loot list (favorited items appear at top)
- **Detailed Browser**: Press `Alt+Ctrl` while hovering to open a full loot browser window showing:
  - Item links with quality colors
  - Exact drop rates with percentage coloring
  - Item sources (NPCs, Objects, Vendors)
  - Zone locations for each source
  - Reference loot tables support (indirect drops)
  - Clickable item links for detailed inspection

**Supported Loot Types:**
- **Unit (NPC) Drops**: Direct monster loot
- **Object Loot**: Chests, containers, mining nodes, herbs, etc.
- **Reference Tables**: Complex loot tables linking multiple sources (e.g., "World Drop" tables)

**Configuration Options:**
- Enable/disable the feature
- Set maximum number of items displayed in tooltip
- Filter by minimum item quality (hide junk items)
- Toggle item ID display in browser

---

### QuestHelper - Quest Chain Browser

A powerful quest chain visualization tool integrated into the World Map, with quest reward lookup and quest detail viewing.
![QuestHelper Browser](img/Snipaste_2026-02-10_17-50-45.jpg)

**Key Features:**
- **Interactive Quest Tree**: Displays all available quests in current zone as an expandable tree structure
- **Quest Chain Visualization**: Automatically builds and displays complete quest chains (prerequisites → follow-ups)
- **Smart Quest Filtering**: Automatically filters quests by:
  - Race compatibility
  - Class requirements
  - Profession requirements
  - Level requirements
  - Event quests
  - Prerequisite completion status

**Quest Status Indicators:**

| Color | Tag | Meaning |
|-------|-----|---------|
| <span style="color:#3eff2b">●</span> Green | Active | Currently in quest log |
| <span style="color:#ffff2b">●</span> Yellow | Available | Can be accepted now |
| <span style="color:#ff2b2b">●</span> Red | Prereq | Missing prerequisite quests |
| <span style="color:#ff2b2b">●</span> Red | High-Level | Level requirement not met |
| <span style="color:#5a5a5a">●</span> Gray | Finished | Completed (dimmed if all follow-ups done) |
| <span style="color:#5a5a5a">●</span> Gray | Race/Class/Skill | Requirements not met |
| <span style="color:#2b3eff">●</span> Blue | Event | Seasonal or event quest |
| <span style="color:#ffff2b">●</span> Yellow | Hidden | Starts from item drop |

**Interactive Map Integration:**
- **Map Toggle Button**: Quick access button on World Map (`QH` button)
- **Quest Pinning**: Click any quest to pin it on the world map
- **Automatic Map Markers**: Shows quest giver locations (NPCs, Objects, Items)
- **Smart Clustering**: Groups nearby quest markers to reduce clutter
- **Cross-Zone Tracking**: 
  - Click to track quests from other zones (auto-switch map)
  - Ctrl+Click to find and track prerequisite quests in their respective zones

**Quest Chain Navigation:**
- **Expandable Tree**: Click `+`/`-` to expand or collapse quest chains
- **Double-Click**: Expand/collapse entire subtree at once
- **Auto-Expand**: Automatically expands the tree to quests currently in your quest log
- **Auto-Scroll**: Automatically scrolls to relevant quest when switching zones
- **Persistent Pins**: Quest pins remain on map until manually removed

**Quest Log Chain Viewer:**
- Quests in the quest log that have follow-ups show a chain button; click it to open a window listing all follow-up quests
- In the chain window: click to locate the quest on the World Map, Shift+Click to insert a quest link into chat

**Quest Rewards in Tooltips:**
- Quest tooltips automatically show reward information:
  - Experience
  - Max-level money (the data source only provides max-level converted money)
  - Fixed reward items / choice reward items (with quality colors and counts)
- Toggleable in settings (QuestHelper → Show rewards in quest tooltips)
- Reward data covers 6000+ quests (including all Turtle WoW custom quests), sourced from [OctoWow Database](https://octowow.st/db/)

**Quest Detail Window:**
- **Right-click** a quest name in the chain list or chain window to open a detail window showing:
  - Quest title (with level, colored by difficulty)
  - Objective text and live progress (for quests in your quest log)
  - Full description text
  - Rewards: XP, max-level money, item icon rows (hover icons for item tooltips, Shift+Click to insert item links)
- The window is draggable and closes with Esc

**Advanced Features:**
- **Prerequisite Finder**: Automatically locates prerequisite quests when current quest is unavailable
- **Multi-Zone Support**: Handles quests available in multiple zones or locations
- **Item-Start Quests**: Tracks quests that begin from item drops (with drop source locations)
- **Unified Cache**: Optimized database for fast quest zone lookups

---

## Dependencies

- **[pfQuest](https://github.com/shagu/pfQuest)** - Required database provider
- **[pfQuest-turtle](https://github.com/shagu/pfQuest-turtle)** / **[pfQuest-octo](https://github.com/paokkerkir/pfQuest-octo)** - Additional database for Turtle WoW (required only for Turtle WoW)
- **[pfUI](https://github.com/shagu/pfUI)** - Recommended UI framework (optional)

## Installation

1. Download the latest release (`pfExtend_X.X.X.zip`)
2. Extract to your WoW addons folder: `Interface\AddOns\`
3. Ensure the folder is named `pfExtend` (not `pfExtend_X.X.X`)
4. Restart the game or reload UI (`/reload`)

## Commands

| Command | Description |
|---------|-------------|
| `/pfex` | Open pfExtend configuration window |

## Configuration

Access settings via:
- Slash command: `/pfex`
- Browser window settings button (gear icon)
![Configuration Panel](img/Snipaste_2026-02-10_17-52-11.jpg)


## Database Update

The loot display and quest chain features require a one-time database initialization:
- Automatically updates on first login after installation
- Manual update available via settings
- Update required when pfQuest database changes

Quest reward data ships as a built-in data file (no initialization needed), covering both vanilla and Turtle WoW custom quests.

## For Developers

The `questGaindb/` directory is the scraping workspace for quest reward data (not needed by players):
- Includes a Python scraper that fetches quest rewards (items/XP) in bulk from [OctoWow Database](https://octowow.st/db/)
- To regenerate the data: run `python scrape.py all` inside that directory; the generated data file is automatically synced into the addon
- See `questGaindb/README.md` for details

## Compatibility

- **Client**: World of Warcraft 1.12.0 (Vanilla), compatible with **Turtle WoW**
- **Dependencies**: pfQuest (and pfQuest-turtle or pfQuest-octo for Turtle WoW), pfUI (optional)
- **Conflicts**: None known

## Credits

- **Author**: Cliencer
- **Base Framework**: pfQuest by Shagu
- **UI Framework**: pfUI by Shagu
- **Other Contributors**: roby-brok
```

## README-zhCN.md
```md
# pfExtend

[English](README.md) | 简体中文

pfExtend 是 [pfQuest](https://github.com/shagu/pfQuest) 的扩展插件，提供怪物掉落显示、任务链可视化、任务奖励查询等功能。兼容 **Turtle WoW**（1.12.0 客户端）。

## 功能特性

### ShowLoots - 怪物掉落显示

鼠标悬停在怪物身上时，自动在提示框中显示完整的掉落列表。

![ShowLoots 浏览器](img/Snipaste_2026-02-10_17-51-52.jpg)

**核心功能：**
- **实时掉落预览**：鼠标悬停即可在游戏提示框中查看完整掉落列表
- **掉率可视化**：显示精确掉落百分比，并用颜色标识（绿色=常见，红色=稀有）
- **智能过滤**：按物品品质过滤（粗糙、普通、优秀、精良、史诗、传说）
- **收藏系统**：标记物品为收藏，在掉落列表中高亮显示（收藏物品置顶）
- **详细浏览器**：悬停时按 `Alt+Ctrl` 打开完整掉落浏览器窗口，显示：
  - 带品质颜色的物品链接
  - 精确掉率及颜色标识
  - 物品来源（NPC、物体）
  - 各来源的区域位置
  - 引用掉落表支持（间接掉落）
  - 可点击的物品链接查看详情

**支持的掉落类型：**
- **单位（NPC）掉落**：直接击杀怪物掉落
- **物体掉落**：宝箱、容器、矿点、草药等
- **引用表**：复杂掉落表，链接多个来源（如"世界掉落"表）

**配置选项：**
- 启用/禁用功能
- 设置提示框中显示的最大物品数量
- 按最低物品品质过滤（隐藏垃圾物品）
- 在浏览器中显示物品 ID

---

### QuestHelper - 任务助手

集成在世界地图中的强大任务链可视化工具，并提供任务奖励查询与任务详情查看。

![QuestHelper 浏览器](img/Snipaste_2026-02-10_17-50-45.jpg)

**核心功能：**
- **交互式任务树**：以可展开的树形结构显示当前区域所有可用任务
- **任务链可视化**：自动构建并显示完整任务链（前置任务 → 后续任务）
- **智能任务过滤**：自动按以下条件过滤任务：
  - 种族兼容性
  - 职业要求
  - 专业要求
  - 等级要求
  - 事件任务
  - 前置任务完成状态

**任务状态标识：**

| 颜色 | 标签 | 含义 |
|------|------|------|
| <span style="color:#3eff2b">●</span> 绿色 | 进行中 | 当前在任务日志中 |
| <span style="color:#ffff2b">●</span> 黄色 | 可接取 | 现在可以接取 |
| <span style="color:#ff2b2b">●</span> 红色 | 前置 | 缺少前置任务 |
| <span style="color:#ff2b2b">●</span> 红色 | 高等级 | 未达到等级要求 |
| <span style="color:#5a5a5a">●</span> 灰色 | 已完成 | 已完成（如后续全部完成则变暗） |
| <span style="color:#5a5a5a">●</span> 灰色 | 种族/职业/专业 | 不满足要求 |
| <span style="color:#2b3eff">●</span> 蓝色 | 事件 | 节日或事件任务 |
| <span style="color:#ffff2b">●</span> 黄色 | 隐藏 | 从物品掉落开始 |

**地图交互集成：**
- **地图切换按钮**：世界地图上的快速访问按钮（`QH` 按钮）
- **任务标记**：点击任意任务可在世界地图上标记
- **自动地图标记**：显示任务给予者位置（NPC、物体、物品）
- **智能聚类**：将附近的任务标记分组以减少混乱
- **跨区域追踪**：
  - 点击追踪其他区域的任务（自动切换地图）
  - Ctrl+点击查找并追踪各自区域的前置任务

**任务链导航：**
- **可展开树**：点击 `+`/`-` 展开或折叠任务链
- **双击**：一次展开/折叠整个子树
- **自动展开**：打开列表时自动展开到当前正在进行中的任务
- **自动滚动**：切换区域时自动滚动到相关任务
- **持久标记**：任务标记保持显示直到手动移除

**任务日志任务链：**
- 任务日志中有后续任务的条目旁显示链条按钮，点击弹出该任务的后续环节查看窗口
- 任务链窗口中：单击跳转到世界地图定位，Shift+单击插入任务链接到聊天框

**任务奖励显示：**
- 任务提示框（tooltip）中自动追加奖励信息：
  - 经验值
  - 满级金钱（数据来源仅提供满级折算金钱）
  - 固定奖励物品 / 自选奖励物品（带品质颜色与数量）
- 可在设置中开关（任务助手 → 任务提示中显示奖励）
- 奖励数据覆盖 6000+ 任务（含全部乌龟服自定义任务），数据来源 [OctoWow Database](https://octowow.st/db/)

**任务详情窗口：**
- 在任务链列表或任务链窗口中**右键点击任务名称**打开详情窗口，显示：
  - 任务标题（含等级，按难度着色）
  - 任务目标与当前进度（已在任务日志中的任务显示实时进度）
  - 完整描述文本
  - 奖励：经验、满级金钱、物品图标列表（图标悬停查看物品详情，Shift+点击插入物品链接）
- 窗口可随意拖动，Esc 关闭

**高级功能：**
- **前置查找器**：当前任务不可用时自动定位前置任务
- **多区域支持**：处理在多个区域或位置可用的任务
- **物品起始任务**：追踪从物品掉落开始的任务（显示掉落来源位置）
- **统一缓存**：优化的数据库，实现快速任务区域查找

---

## 依赖插件

- **[pfQuest](https://github.com/shagu/pfQuest)** - 必需的数据库提供插件
- **[pfQuest-turtle](https://github.com/shagu/pfQuest-turtle)** / **[pfQuest-octo](https://github.com/paokkerkir/pfQuest-octo)** - Turtle WoW 的额外数据库（仅 Turtle WoW 需要）
- **[pfUI](https://github.com/shagu/pfUI)** - 推荐的 UI 框架（可选）

## 安装方法

1. 下载最新版本 (`pfExtend_X.X.X.zip`)
2. 解压到你的 WoW 插件文件夹：`Interface\AddOns\`
3. 确保文件夹名为 `pfExtend`（不是 `pfExtend_X.X.X`）
4. 重启游戏或重载界面 (`/reload`)

## 命令

| 命令 | 说明 |
|------|------|
| `/pfex` | 打开 pfExtend 配置窗口 |

## 配置

可通过以下方式访问设置：
- 斜杠命令：`/pfex`
- 浏览器窗口的设置按钮（齿轮图标）

![配置面板](img/Snipaste_2026-02-10_17-52-11.jpg)

## 数据库更新

掉落显示与任务链功能需要一次性数据库初始化：
- 安装后首次登录时自动更新
- 可通过设置手动更新
- pfQuest 数据库变更时需要更新

任务奖励数据为插件内置文件（无需初始化），覆盖香草与乌龟服自定义任务。

## 开发者说明

`questGaindb/` 目录为任务奖励数据的抓取工作区（玩家无需使用）：
- 内置 Python 抓取脚本，从 [OctoWow Database](https://octowow.st/db/) 批量获取任务奖励（物品/经验）
- 重新生成数据：进入该目录运行 `python scrape.py all`，生成的数据文件会自动同步到插件目录
- 详见 `questGaindb/README.md`

## 兼容性

- **客户端**：魔兽世界 1.12.0（经典版），兼容 **Turtle WoW**
- **依赖**：pfQuest（Turtle WoW 还需 pfQuest-turtle 或 pfQuest-octo）、pfUI（可选）
- **冲突**：无已知冲突

## 其它

- **作者**：Cliencer
- **基础框架**：pfQuest by Shagu
- **UI 框架**：pfUI by Shagu
- **其他贡献者**: roby-brok
```

