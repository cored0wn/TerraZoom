-- TerraZoom: Zonenuebergaenge als kleine gruene Pfeile am Zonenrand (R-13)
-- Daten: TerraZoomInfo[<Karte>].exits = { {x%, y%, "<Zielkarte>", Grad}, ... } (generiert, ADR-0008).
-- Ein Klick oeffnet die Zielzone, der Tooltip nennt Zielzone und Level-Bereich.
-- Die Pfeile behalten ihre Bildschirmgroesse (Gegenskalierung zum Kartenzoom) und fangen
-- Mausereignisse nur auf ihrer eigenen Flaeche ab (R-07).

local G = {}
TerraZoomPfeile = G

local I = TerraZoomInfo or {}
local db
local holder
local buttons = {}
local shownKey, shownScale, elapsed = nil, nil, 0

local de = GetLocale and GetLocale() == "deDE"
local SIZE = 22
local TEXTURE = "Interface\\AddOns\\TerraZoom\\assets\\WorldMapArrow"

local function msg(s)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffTerraZoom:|r " .. s)
end

-- Textur um deg Grad (im Uhrzeigersinn) drehen, ohne SetRotation (gibt es in 3.3.5 nicht)
local function rotate(tex, deg)
    local a = math.rad(-deg)
    local s, c = math.sin(a), math.cos(a)
    local function pt(x, y)
        local dx, dy = (x - 0.5) * 0.75, (y - 0.5) * 0.75
        return 0.5 + dx * c - dy * s, 0.5 + dx * s + dy * c
    end
    local ulx, uly = pt(0, 0)
    local llx, lly = pt(0, 1)
    local urx, ury = pt(1, 0)
    local lrx, lry = pt(1, 1)
    tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
end

local function zoneName(key)
    local e = I[key]
    if not e or not e.nm then return key end
    return de and e.nm[2] or e.nm[1]
end

-- Zielzone oeffnen: Index ueber den (lokalisierten) Namen in GetMapZones der aktuellen Kontinentkarte
local function openZone(key)
    local cont = GetCurrentMapContinent()
    if not cont or cont <= 0 then return end
    local e = I[key]
    local learned = db and db.names
    local list = { GetMapZones(cont) }
    for idx, name in ipairs(list) do
        if (learned and learned[name] == key) or (e and e.nm and (name == e.nm[1] or name == e.nm[2])) then
            SetMapZoom(cont, idx)
            return
        end
    end
    msg("Zielzone nicht gefunden: " .. zoneName(key))
end

local function getButton(i)
    local b = buttons[i]
    if b then return b end
    -- Ankerframe im Kartenraum (skaliert mit der Karte); der Pfeil haengt mit Gegenskalierung daran
    local anchor = CreateFrame("Frame", nil, holder)
    anchor:SetWidth(1)
    anchor:SetHeight(1)
    b = CreateFrame("Button", nil, anchor)
    b.anchor = anchor
    b:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    b:SetWidth(SIZE)
    b:SetHeight(SIZE)
    b.tex = b:CreateTexture(nil, "OVERLAY")
    b.tex:SetAllPoints(b)
    b.tex:SetTexture(TEXTURE)
    b.tex:SetVertexColor(0.2, 1, 0.2)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(zoneName(self.target), 0.2, 1, 0.2)
        if self.sub then GameTooltip:AddLine(self.sub, 0.7, 0.7, 0.7) end
        local t = I[self.target]
        if t and t.lvl then
            GameTooltip:AddLine(format("Stufe %d–%d", t.lvl[1], t.lvl[2]), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) openZone(self.target) end)
    buttons[i] = b
    return b
end

local function layout(key, scale)
    local e = I[key]
    local list = db.arrows and e and e.exits
    local w, h = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local n = 0
    if list then
        for _, x in ipairs(list) do
            n = n + 1
            local b = getButton(n)
            b.target = x[3]
            b.sub = x[5] and (de and x[6] or x[5]) or nil
            b:SetScale(1 / (scale > 0 and scale or 1))
            -- Position in Prozent der Zonenkarte (Kartenraum, ohne Zoom-Faktor)
            b.anchor:ClearAllPoints()
            b.anchor:SetPoint("CENTER", holder, "TOPLEFT", x[1] / 100 * w, -x[2] / 100 * h)
            rotate(b.tex, x[4])
            b:Show()
        end
    end
    for i = n + 1, #buttons do buttons[i]:Hide() end
end

local function currentKey()
    local zone = GetCurrentMapZone()
    if not zone or zone <= 0 then return nil end
    local mapFile = GetMapInfo()
    return mapFile and strlower(mapFile) or nil
end

local function refresh()
    local key = currentKey()
    local scale = WorldMapDetailFrame:GetScale() or 1
    if key == shownKey and scale == shownScale then return end
    shownKey, shownScale = key, scale
    layout(key, scale)
end

function G.Init(savedVars)
    db = savedVars
    if db.arrows == nil then db.arrows = true end
    holder = CreateFrame("Frame", "TerraZoomArrowFrame", WorldMapDetailFrame)
    holder:SetAllPoints(WorldMapDetailFrame)
    holder:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 4)
    holder:EnableMouse(false)
    holder:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        refresh()
    end)
end

-- Pfeile neu aufbauen (nach einer Aenderung im Optionsfenster)
function G.Refresh()
    shownKey = nil
end

-- /tz arrows on|off
function G.Command(arg)
    arg = strlower(arg or "")
    if arg == "on" then db.arrows = true elseif arg == "off" then db.arrows = false else db.arrows = not db.arrows end
    shownKey = nil
    msg("Zonenuebergangs-Pfeile: " .. (db.arrows and "an" or "aus"))
end
