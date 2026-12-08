-- TerraZoom: Gebietsinformation (R-14, R-15)
-- Zeigt unten auf der Weltkarte (eine Zeile, durch Mittelpunkte getrennt) den Level-Bereich und die Sammelberuf-Skills des Gebiets.
--   Zonenkarte: das Gebiet der Karte. Kontinentkarte: das Gebiet unter dem Mauszeiger
--   (der Kartenname wird gelernt, sobald die Zone einmal geoeffnet wurde).
-- Daten: TerraZoomInfo (TerraZoom_Info.lua, generiert). Einstellungen: db.info, db.skills.

local G = {}
TerraZoomGebiet = G

local I = TerraZoomInfo or {}
local db
local text, topText
local names           -- db.names: lokalisierter Gebietsname -> Kartendatei (gelernt)
local elapsed = 0

local SKILLNAMES = {
    deDE = { fish = "Angeln", herb = "Kräuterkunde", mine = "Bergbau" },
    enUS = { fish = "Fishing", herb = "Herbalism", mine = "Mining" },
}
local skillNames = SKILLNAMES[GetLocale and GetLocale() or "enUS"] or SKILLNAMES.enUS
local ORDER = { "fish", "herb", "mine" }

local function msg(s)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffTerraZoom:|r " .. s)
end

local function hex(r, g, b)
    return format("|cff%02x%02x%02x", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

local GREY, GREEN, YELLOW, ORANGE, RED = hex(0.5, 0.5, 0.5), hex(0.25, 0.75, 0.25),
    hex(1, 0.82, 0), hex(1, 0.5, 0.25), hex(1, 0.1, 0.1)

-- Farbe nach Abstand zur Charakterstufe (wie die Blizzard-Konturfarben)
local function levelColor(lo, hi)
    local pl = UnitLevel("player") or 1
    if pl < lo then
        local d = lo - pl
        if d >= 5 then return RED elseif d >= 3 then return ORANGE end
        return YELLOW
    elseif pl > hi then
        local range = GetQuestGreenRange and GetQuestGreenRange() or 5
        if pl - hi > range then return GREY end
        return GREEN
    end
    return YELLOW
end

-- Skill-Raenge des Charakters je Beruf: { rank } oder nil, wenn nicht gelernt
local function ownSkills()
    local own = {}
    for i = 1, GetNumSkillLines() do
        local name, header, _, rank = GetSkillLineInfo(i)
        if name and not header then
            for _, k in ipairs(ORDER) do
                if name == skillNames[k] then own[k] = rank end
            end
        end
    end
    return own
end

local function range(r)
    if r[1] == r[2] then return tostring(r[1]) end
    return r[1] .. "–" .. r[2]
end

-- Textzeilen fuer ein Gebiet (leer, wenn nichts anzuzeigen ist)
local function lines(key)
    local e = I[key]
    if not e then return nil end
    local out = {}
    if db.info and e.lvl then
        out[#out + 1] = format("%sStufe %s|r", levelColor(e.lvl[1], e.lvl[2]), range(e.lvl))
    end
    if db.skills ~= "off" then
        local own = ownSkills()
        for _, k in ipairs(ORDER) do
            local v = e[k]
            if v and (db.skills == "all" or own[k]) then
                local lo, label = type(v) == "table" and v[1] or v, skillNames[k]
                local val = type(v) == "table" and range(v) or tostring(v)
                local color = own[k] and (own[k] >= lo and GREEN or RED) or GREY
                out[#out + 1] = format("%s%s %s|r", color, label, val)
            end
        end
    end
    if #out == 0 then return nil end
    return table.concat(out, "  |cff808080·|r  ")
end

-- Kartendatei des angezeigten Gebiets
local function currentKey()
    local cont, zone = GetCurrentMapContinent(), GetCurrentMapZone()
    if zone and zone > 0 then
        local mapFile = GetMapInfo()
        if not mapFile then return nil end
        local key = strlower(mapFile)
        local list = { GetMapZones(cont) }
        if list[zone] then names[list[zone]] = key end
        return key
    end
    if cont and cont > 0 and WorldMapFrameAreaLabel and WorldMapFrameAreaLabel:IsShown() then
        local label = WorldMapFrameAreaLabel:GetText()
        if label then return names[label] end
    end
    return nil
end

G.Lines = lines   -- fuer Tests

-- Nachbarzone unter der Maus, wenn der Zeiger hinter dem Zonenrand steht (R-16): kleinste Zonenkarte, die den Punkt enthaelt
local function neighborKey(key)
    local z = key and TerraZoomData and TerraZoomData.zones[key]
    if not z or not TerraZoomZoom or not TerraZoomZoom.Active or not TerraZoomZoom.Active() then return nil end
    if not TerraZoomZoom.Outside() or not WorldMapScrollFrame:IsMouseOver() then return nil end
    local fx, fy = TerraZoomZoom.CursorFraction()
    if not fx or (fx >= 0 and fx <= 1 and fy >= 0 and fy <= 1) then return nil end
    local wx, wy = z.x + fx * z.w, z.y + fy * z.h
    local best, bestArea
    for k, n in pairs(TerraZoomData.zones) do
        if k ~= key and n.set == z.set and wx >= n.x and wx <= n.x + n.w and wy >= n.y and wy <= n.y + n.h then
            local area = n.w * n.h
            if not bestArea or area < bestArea then best, bestArea = k, area end
        end
    end
    return best
end

-- Mit eingebautem Zoom haengen die Zeilen am sichtbaren Kartenausschnitt, damit sie beim Zoomen und
-- Verschieben stehen bleiben; ohne ihn (Magnify) bleibt die untere Zeile auf der Karte.
local anchored
local function anchor()
    if anchored or not (TerraZoomZoom and TerraZoomZoom.Active and TerraZoomZoom.Active()) then return end
    anchored = true
    text:SetText("")
    text = topText:GetParent():CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetJustifyH("CENTER")
    text:SetPoint("BOTTOM", WorldMapScrollFrame, "BOTTOM", 0, 6)
    topText:ClearAllPoints()
    topText:SetPoint("TOP", WorldMapScrollFrame, "TOP", 0, -8)
end

local function refresh()
    anchor()
    local key = currentKey()
    text:SetText(key and lines(key) or "")
    local nk = neighborKey(key)
    topText:SetText(nk and lines(nk) or "")
end

function G.Init(savedVars)
    db = savedVars
    if db.info == nil then db.info = true end
    if db.skills == nil then db.skills = "own" end
    db.names = db.names or {}
    names = db.names

    local f = CreateFrame("Frame", "TerraZoomInfoFrame", WorldMapDetailFrame)
    f:SetAllPoints(WorldMapDetailFrame)
    f:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 3)
    f:EnableMouse(false)
    text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("BOTTOM", f, "BOTTOM", 0, 6)
    text:SetJustifyH("CENTER")
    -- Frame ueber der Karte, nicht mitskaliert: obere Zeile (Nachbarzonen) und, mit eingebautem Zoom, die untere
    local top = CreateFrame("Frame", "TerraZoomTopInfoFrame", WorldMapFrame)
    top:SetFrameLevel(WorldMapFrame:GetFrameLevel() + 20)
    top:SetAllPoints(WorldMapFrame)
    top:EnableMouse(false)
    topText = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    topText:SetPoint("TOP", WorldMapFrame, "TOP", 0, -72)
    topText:SetJustifyH("CENTER")
    f:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        refresh()
    end)
end

-- /tz info on|off, /tz skills on|off|all
function G.Command(cmd, arg)
    arg = strlower(arg or "")
    if cmd == "info" then
        if arg == "on" then db.info = true elseif arg == "off" then db.info = false else db.info = not db.info end
    else
        if arg == "on" or arg == "own" then db.skills = "own"
        elseif arg == "off" or arg == "all" then db.skills = arg
        else db.skills = (db.skills == "off") and "own" or "off" end
    end
    msg(format("Level-Anzeige: %s, Berufs-Skills: %s", db.info and "an" or "aus",
        db.skills == "own" and "eigene Berufe" or (db.skills == "all" and "alle" or "aus")))
end
