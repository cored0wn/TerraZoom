-- TerraZoom: Reisepunkte auf der Zonenkarte (R-20), derzeit Flugpunkte
-- Daten: TerraZoomPois[<Karte>] (generiert, ADR-0010). Ein gruenes Ausrufezeichen kennzeichnet einen noch nicht
-- entdeckten Flugpunkt. Der Entdeckungsstand wird beim Oeffnen der Flugkarte gelesen und pro Charakter gespeichert.
-- Die Icons behalten ihre Bildschirmgroesse (Gegenskalierung) und fangen Mausereignisse nur auf ihrer Flaeche ab (R-07).

local G = {}
TerraZoomReise = G

local P = TerraZoomPois or {}
local db
local holder
local buttons = {}
local shownKey, shownScale, shownSig, elapsed = nil, nil, nil, 0

local SIZE = 16
local ICON = "Interface\\TaxiFrame\\UI-Taxi-Icon-Green"
local TOLERANCE = 0.02      -- Abstand (Anteil der Kontinentkarte) fuer die Zuordnung ueber die Position
local de = GetLocale and GetLocale() == "deDE"

local function msg(s)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffTerraZoom:|r " .. s)
end

local function charKey()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")
end

local function known()
    db.taxi = db.taxi or {}
    local k = charKey()
    db.taxi[k] = db.taxi[k] or {}
    return db.taxi[k]
end

local function poiId(zone, p)
    return format("%s:%.1f:%.1f", zone, p[2], p[3])
end

local function poiName(p)
    return de and p[9] or p[8]
end

-- eigene Fraktion: 1 Allianz, 2 Horde
local function myFaction()
    local f = UnitFactionGroup("player")
    return f == "Alliance" and 1 or (f == "Horde" and 2 or 0)
end

-- Flugkarte gelesen: bekannte Knoten den Daten zuordnen (erst ueber den Namen, sonst die naechste Position)
local function onTaxiMap()
    local num = NumTaxiNodes and NumTaxiNodes() or 0
    if num == 0 then return end
    local nodes, tally = {}, {}
    for i = 1, num do
        local name = TaxiNodeName(i)
        local x, y = TaxiNodePosition(i)
        local typ = TaxiNodeGetType(i)
        local hit
        for zone, list in pairs(P) do
            for _, p in ipairs(list) do
                if poiName(p) == name then hit = { zone, p } end
            end
        end
        if hit then tally[hit[2][5]] = (tally[hit[2][5]] or 0) + 1 end
        nodes[#nodes + 1] = { name = name, x = x, y = y, known = typ ~= "NONE", hit = hit }
    end
    local cont, most = nil, 0
    for c, n in pairs(tally) do
        if n > most then cont, most = c, n end
    end
    local mine = known()
    local added = 0
    for _, n in ipairs(nodes) do
        local hit = n.hit
        if not hit and cont and n.x then
            local best = TOLERANCE * TOLERANCE
            for zone, list in pairs(P) do
                for _, p in ipairs(list) do
                    if p[5] == cont then
                        local d = (p[6] - n.x) ^ 2 + (p[7] - n.y) ^ 2
                        if d < best then best, hit = d, { zone, p } end
                    end
                end
            end
        end
        if hit and n.known then
            local id = poiId(hit[1], hit[2])
            if not mine[id] then
                mine[id] = true
                added = added + 1
            end
        end
    end
    shownKey = nil
    if db.poidebug then
        msg(format("Flugkarte: %d Knoten, Kontinent %s, %d neu zugeordnet", num, tostring(cont), added))
    end
end

local function getButton(i)
    local b = buttons[i]
    if b then return b end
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
    b.tex:SetTexture(ICON)
    b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b.mark:SetPoint("LEFT", b, "RIGHT", -2, 3)
    b.mark:SetText("|cff20ff20!|r")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local name = poiName(self.poi)
        GameTooltip:AddLine(strmatch(name, "^[^,]+") or name, 1, 1, 1)
        GameTooltip:AddLine(de and "Flugpunkt" or "Flight point", 0.7, 0.7, 0.7)
        if self.unknown then
            GameTooltip:AddLine(de and "Noch nicht entdeckt" or "Not yet discovered", 0.2, 1, 0.2)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    buttons[i] = b
    return b
end

local function layout(key, scale)
    local list = db.pois and db.poifly and key and P[key]
    local w, h = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local mine, fac, n = known(), myFaction(), 0
    if list then
        for _, p in ipairs(list) do
            if p[4] == 0 or p[4] == fac then
                n = n + 1
                local b = getButton(n)
                b.poi = p
                b.unknown = not mine[poiId(key, p)]
                b:SetScale(1 / (scale > 0 and scale or 1))
                b.anchor:ClearAllPoints()
                b.anchor:SetPoint("CENTER", holder, "TOPLEFT", p[2] / 100 * w, -p[3] / 100 * h)
                local c = b.unknown and 0.6 or 1
                b.tex:SetVertexColor(c, c, c)
                if b.unknown and db.poiknown then b.mark:Show() else b.mark:Hide() end
                b:Show()
            end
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
    local sig = format("%s%s%s", tostring(db.pois), tostring(db.poifly), tostring(db.poiknown))
    if key == shownKey and scale == shownScale and sig == shownSig then return end
    shownKey, shownScale, shownSig = key, scale, sig
    layout(key, scale)
end

function G.Init(savedVars)
    db = savedVars
    if db.pois == nil then db.pois = true end
    if db.poifly == nil then db.poifly = true end
    if db.poiknown == nil then db.poiknown = true end
    holder = CreateFrame("Frame", "TerraZoomPoiFrame", WorldMapDetailFrame)
    holder:SetAllPoints(WorldMapDetailFrame)
    holder:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 4)
    holder:EnableMouse(false)
    holder:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        refresh()
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("TAXIMAP_OPENED")
    ev:SetScript("OnEvent", onTaxiMap)
end

-- /tz pois on|off, /tz pois fly, /tz pois known, /tz pois debug
function G.Command(arg)
    arg = strlower(arg or "")
    if arg == "on" then db.pois = true
    elseif arg == "off" then db.pois = false
    elseif arg == "fly" then db.poifly = not db.poifly
    elseif arg == "known" then db.poiknown = not db.poiknown
    elseif arg == "debug" then db.poidebug = not db.poidebug
    else db.pois = not db.pois end
    msg(format("Reisepunkte: %s, Flugpunkte: %s, Ausrufezeichen bei unentdeckten: %s",
        db.pois and "an" or "aus", db.poifly and "an" or "aus", db.poiknown and "an" or "aus"))
end
