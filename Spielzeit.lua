-- Spielzeit: gesamte Spielzeit des Charakters als kleines Fenster.
--
-- Die Gesamtzeit zählt der Server (dieselbe Zahl wie bei /played). Das Addon
-- fragt sie beim Einloggen ab und zählt dann selbst weiter. So ist auch die
-- Zeit vor der Installation dabei, und ein Absturz kostet nichts.
--
-- Client 1.12 = Lua 5.0: kein #, kein %, Handler bekommen this/event/arg1 global.

local PAUSE_MAX = 300     -- kürzere Pausen (Reload, Disconnect) beenden die Sitzung nicht
local RETRY = 10          -- Sekunden bis zur nächsten Anfrage, wenn der Server schweigt

local total, level        -- letzte Serverantwort in Sekunden
local answeredAt          -- GetTime() dieser Antwort
local requestedAt         -- GetTime() der offenen eigenen Anfrage, sonst nil
local muteChat = false    -- Antwort auf die eigene Anfrage nicht in den Chat schreiben
local unmuteNext = false
local elapsed = 0

local function Format(sec)
	sec = math.floor(sec)
	local d = math.floor(sec / 86400)
	local h = math.floor(math.mod(sec, 86400) / 3600)
	local m = math.floor(math.mod(sec, 3600) / 60)
	if d > 0 then return string.format("%d T %d Std %d Min", d, h, m) end
	if h > 0 then return string.format("%d Std %d Min", h, m) end
	return string.format("%d Min %d Sek", m, math.mod(sec, 60))
end

local function Request()
	requestedAt = GetTime()
	muteChat = true
	RequestTimePlayed()
end

-- Fenster ---------------------------------------------------------------

local win = CreateFrame("Frame", "SpielzeitFrame", UIParent)
win:SetWidth(190)
win:SetHeight(58)
win:SetFrameStrata("LOW")
win:SetClampedToScreen(true)
win:SetMovable(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetBackdrop({
	bgFile = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Buttons\\WHITE8X8",
	edgeSize = 1,
	insets = { left = 1, right = 1, top = 1, bottom = 1 },
})
win:SetBackdropColor(0.08, 0.08, 0.08, 0.85)
win:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local function Row(label, y)
	local l = win:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	l:SetPoint("TOPLEFT", win, "TOPLEFT", 8, y)
	l:SetText(label)
	local v = win:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	v:SetPoint("TOPRIGHT", win, "TOPRIGHT", -8, y)
	v:SetJustifyH("RIGHT")
	v:SetText("...")
	return v
end

local totalText = Row("Gesamt", -8)
local levelText = Row("Dieses Level", -23)
local sessionText = Row("Sitzung", -38)

local function Place()
	win:ClearAllPoints()
	if SpielzeitDB.left and SpielzeitDB.top then
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", SpielzeitDB.left, SpielzeitDB.top)
	else
		win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -140)
	end
end

win:SetScript("OnDragStart", function() this:StartMoving() end)
win:SetScript("OnDragStop", function()
	this:StopMovingOrSizing()
	SpielzeitDB.left, SpielzeitDB.top = this:GetLeft(), this:GetTop()
end)

local function Update()
	if not total then return end
	local since = GetTime() - answeredAt
	totalText:SetText(Format(total + since))
	levelText:SetText(Format(level + since))
	sessionText:SetText(Format(total + since - SpielzeitDB.sessionStart))
	SpielzeitDB.lastSeen = time()
end

-- Serverantwort ---------------------------------------------------------

local function Answer(newTotal, newLevel)
	if not total then
		local db = SpielzeitDB
		local pause = db.lastSeen and time() - db.lastSeen
		local goesOn = db.sessionStart and db.sessionStart <= newTotal
			and pause and pause >= 0 and pause < PAUSE_MAX
		if not goesOn then db.sessionStart = newTotal end
	end
	total, level, answeredAt = newTotal, newLevel, GetTime()
	requestedAt = nil
	-- Erst im nächsten Bild wieder freigeben: Die Chatfenster bekommen dasselbe
	-- Ereignis, je nach Reihenfolge auch nach uns.
	unmuteNext = true
	Update()
end

local origDisplay = ChatFrame_DisplayTimePlayed
if origDisplay then
	ChatFrame_DisplayTimePlayed = function(a, b)
		if not muteChat then return origDisplay(a, b) end
	end
end

-- Eigener Rahmen, weil OnUpdate bei ausgeblendetem Fenster nicht läuft.
local driver = CreateFrame("Frame")
driver:RegisterEvent("VARIABLES_LOADED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("PLAYER_LEVEL_UP")
driver:RegisterEvent("TIME_PLAYED_MSG")

driver:SetScript("OnEvent", function()
	if event == "VARIABLES_LOADED" then
		SpielzeitDB = SpielzeitDB or {}
		Place()
		if SpielzeitDB.hidden then win:Hide() end
	elseif event == "TIME_PLAYED_MSG" then
		Answer(arg1, arg2)
	elseif event == "PLAYER_LEVEL_UP" or not total then
		Request()
	end
end)

driver:SetScript("OnUpdate", function()
	if unmuteNext then
		muteChat, unmuteNext = false, false
	end
	elapsed = elapsed + arg1
	if elapsed < 1 then return end
	elapsed = 0
	if requestedAt and GetTime() - requestedAt >= RETRY then Request() end
	Update()
end)

-- Befehle ---------------------------------------------------------------

SLASH_SPIELZEIT1 = "/sz"
SLASH_SPIELZEIT2 = "/spielzeit"
SlashCmdList["SPIELZEIT"] = function(msg)
	if string.lower(msg or "") == "reset" then
		SpielzeitDB.left, SpielzeitDB.top, SpielzeitDB.hidden = nil, nil, nil
		Place()
		win:Show()
	elseif win:IsVisible() then
		win:Hide()
		SpielzeitDB.hidden = true
		DEFAULT_CHAT_FRAME:AddMessage("Spielzeit ausgeblendet. /sz zeigt sie wieder.")
	else
		win:Show()
		SpielzeitDB.hidden = nil
	end
end
