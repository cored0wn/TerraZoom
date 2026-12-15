-- TerraZoom: Reisepunkte auf der Zonenkarte (R-20): Flugpunkte, Instanzeingaenge, Zeppeline und Schiffe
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

local SIZE = 18
local LEVEL_ABOVE = 15     -- Ebenen ueber der Kartenflaeche
local ICONS = {
    fly = "Interface\\AddOns\\TerraZoom\\assets\\PoiFlug",
    portal = "Interface\\AddOns\\TerraZoom\\assets\\PoiPortal",
    inn = "Interface\\AddOns\\TerraZoom\\assets\\PoiGasthaus",
    dun = "Interface\\AddOns\\TerraZoom\\assets\\PoiInstanz",
    raid = "Interface\\AddOns\\TerraZoom\\assets\\PoiInstanz",
    boat = "Interface\\AddOns\\TerraZoom\\assets\\PoiSchiff",
    zep = "Interface\\AddOns\\TerraZoom\\assets\\PoiZeppelin",
}
local GROUP = { fly = "poifly", dun = "poidun", raid = "poidun", boat = "poiboat", portal = "poiportal", inn = "poiinn" }
local LABEL = {
    fly = { "Flugpunkt", "Flight point" }, dun = { "Instanz", "Dungeon" }, raid = { "Schlachtzug", "Raid" },
    boat = { "Schiff / Zeppelin", "Boat / zeppelin" }, portal = { "Portal", "Portal" }, inn = { "Gasthaus (Ruhestein)", "Inn (hearthstone)" },
}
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
                local pn = poiName(p)
                -- Flugknoten heissen "Ort" oder "Ort, Gebiet"
                if p[1] == "fly" and name and (name == pn or name:sub(1, #pn + 2) == pn .. ", ") then hit = { zone, p } end
            end
        end
        if hit and hit[2][5] ~= "out" then tally[hit[2][5]] = (tally[hit[2][5]] or 0) + 1 end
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
                    if p[1] == "fly" and (p[5] == cont or p[5] == "out") then
                        local d = (p[6] - n.x) ^ 2 + (p[7] - n.y) ^ 2
                        if d < best then best, hit = d, { zone, p } end
                    end
                end
            end
        end
        if hit and n.known then
            -- derselbe Flugmeister steht auf dem Stadtplan und auf der Zonenkarte: alle Eintraege merken
            local at, new = hit[2], false
            for zone, list in pairs(P) do
                for _, p in ipairs(list) do
                    if p[1] == "fly" and p[5] == at[5] and p[6] == at[6] and p[7] == at[7] then
                        local id = poiId(zone, p)
                        if not mine[id] then mine[id], new = true, true end
                    end
                end
            end
            if new then added = added + 1 end
        end
    end
    shownKey = nil
    if db.poidebug then
        msg(format("Flugkarte: %d Knoten, Kontinent %s, %d neu zugeordnet", num, tostring(cont), added))
    end
end

local DUNGEON_MAPS = {   -- englischer Name (ohne "(side entrance)") -> Atlas-Kartendateien (Interface\AddOns\Atlas\Images\Maps)
    ["Ahn'Qiraj"] = { "TheTempleofAhnQiraj", "TheRuinsofAhnQiraj" },
    ["Auchenai Crypts"] = { "AuchindounEnt", "AuchAuchenaiCrypts" },
    ["Azjol-Nerub"] = { "AzjolNerub", "AhnKahet" },
    ["Black Temple"] = { "BlackTempleStart", "BlackTempleBasement", "BlackTempleTop" },
    ["Blackfathom Deeps"] = { "BlackfathomDeepsEnt", "BlackfathomDeeps" },
    ["Blackrock Mountain"] = { "BlackrockSpireEnt", "BlackrockDepths", "BlackrockSpireLower", "BlackrockSpireUpper", "MoltenCore", "BlackwingLair" },
    ["Caverns of Time"] = { "CoTEnt", "CoTOldHillsbrad", "CoTBlackMorass", "CoTHyjal", "CoTOldStratholme" },
    ["Coilfang Reservoir"] = { "CoilfangReservoirEnt", "CFRTheSlavePens", "CFRTheUnderbog", "CFRTheSteamvault", "CFRSerpentshrineCavern" },
    ["Dire Maul (East)"] = { "DireMaulEnt", "DireMaulEast" },
    ["Dire Maul (North)"] = { "DireMaulEnt", "DireMaulNorth" },
    ["Dire Maul (West)"] = { "DireMaulEnt", "DireMaulWest" },
    ["Drak'Tharon Keep"] = { "DrakTharonKeep" },
    ["Gnomeregan"] = { "GnomereganEnt", "Gnomeregan" },
    ["Gruul's Lair"] = { "GruulsLair" },
    ["Gundrak"] = { "Gundrak" },
    ["Halls of Lightning"] = { "UlduarHallsofLightning" },
    ["Halls of Stone"] = { "UlduarHallsofStone" },
    ["Hellfire Ramparts"] = { "HCEnt", "HCHellfireRamparts" },
    ["The Blood Furnace"] = { "HCEnt", "HCBloodFurnace" },
    ["The Shattered Halls"] = { "HCEnt", "HCTheShatteredHalls" },
    ["Magtheridon's Lair"] = { "HCMagtheridonsLair" },
    ["Icecrown Citadel"] = { "IcecrownCitadelA", "IcecrownCitadelB", "IcecrownCitadelC" },
    ["Karazhan"] = { "KarazhanEnt", "KarazhanStart", "KarazhanEnd" },
    ["Magisters' Terrace"] = { "MagistersTerrace" },
    ["Mana-Tombs"] = { "AuchindounEnt", "AuchManaTombs" },
    ["Sethekk Halls"] = { "AuchindounEnt", "AuchSethekkHalls" },
    ["Shadow Labyrinth"] = { "AuchindounEnt", "AuchShadowLabyrinth" },
    ["Maraudon"] = { "MaraudonEnt", "Maraudon" },
    ["Naxxramas"] = { "Naxxramas" },
    ["Onyxia's Lair"] = { "OnyxiasLair" },
    ["Ragefire Chasm"] = { "RagefireChasm" },
    ["Razorfen Downs"] = { "RazorfenDowns" },
    ["Razorfen Kraul"] = { "RazorfenKraul" },
    ["Scarlet Monastery"] = { "SMEnt", "SMGraveyard", "SMLibrary", "SMArmory", "SMCathedral" },
    ["Scholomance"] = { "Scholomance" },
    ["Shadowfang Keep"] = { "ShadowfangKeep" },
    ["Stratholme (Main Gate)"] = { "Stratholme" },
    ["Stratholme (Service Gate)"] = { "Stratholme" },
    ["Sunwell Plateau"] = { "SunwellPlateau" },
    ["Temple of Atal'Hakkar"] = { "TheSunkenTempleEnt", "TheSunkenTemple" },
    ["The Arcatraz"] = { "TempestKeepArcatraz" },
    ["The Botanica"] = { "TempestKeepBotanica" },
    ["The Mechanar"] = { "TempestKeepMechanar" },
    ["The Eye"] = { "TempestKeepTheEye" },
    ["The Deadmines"] = { "TheDeadminesEnt", "TheDeadmines" },
    ["The Frozen Halls"] = { "FHTheForgeOfSouls", "FHPitOfSaron", "FHHallsOfReflection" },
    ["The Nexus"] = { "TheNexus", "TheOculus", "TheEyeOfEternity" },
    ["The Stockade"] = { "TheStockade" },
    ["The Violet Hold"] = { "VioletHold" },
    ["Trial of the Champion"] = { "TrialOfTheChampion" },
    ["Trial of the Crusader"] = { "TrialOfTheCrusader" },
    ["Uldaman"] = { "UldamanEnt", "Uldaman" },
    ["Ulduar"] = { "UlduarA", "UlduarB", "UlduarC", "UlduarD", "UlduarE" },
    ["Utgarde Keep"] = { "UtgardeKeep" },
    ["Utgarde Pinnacle"] = { "UtgardePinnacle" },
    ["Vault of Archavon"] = { "VaultOfArchavon" },
    ["Wailing Caverns"] = { "WailingCavernsEnt", "WailingCaverns" },
    ["Wyrmrest Temple"] = { "ObsidianSanctum", "RubySanctum" },
    ["Zul'Aman"] = { "ZulAman" },
    ["Zul'Farrak"] = { "ZulFarrak" },
    ["Zul'Gurub"] = { "ZulGurub" },
}

-- Dungeon-Karte (R-21): Klick auf ein Dungeon-/Schlachtzugsymbol zeigt die Karten aus dem Addon Atlas (optional, wird nicht mitgeliefert)
local mapFrame

local function dungeonMaps(p)
    local en = p[8]:gsub(" %(side entrance%)$", ""):gsub(" %(rear entrance%)$", "")
    return DUNGEON_MAPS[en]
end

local function showFloor(i)
    local f = mapFrame
    local list = f.list
    f.index = ((i - 1) % #list) + 1
    local ok = f.tex:SetTexture("Interface\\AddOns\\Atlas\\Images\\Maps\\" .. list[f.index])
    if ok then f.missing:Hide() else f.missing:Show() end
    if ok then f.tex:Show() else f.tex:Hide() end
    f.count:SetText(#list > 1 and format("%d / %d", f.index, #list) or "")
    if #list > 1 then f.prev:Show() f.next:Show() else f.prev:Hide() f.next:Hide() end
end

local function openDungeonMap(p, auto)
    local list = dungeonMaps(p)
    if not list then return end
    if not mapFrame then
        local f = CreateFrame("Frame", "TerraZoomDungeonMap", WorldMapFrame)
        f:SetFrameStrata("DIALOG")
        f:SetWidth(544)
        f:SetHeight(584)
        f:SetPoint("CENTER", WorldMapFrame, "CENTER", 0, 0)
        f:EnableMouse(true)
        f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.title:SetPoint("TOP", f, "TOP", 0, -14)
        f.tex = f:CreateTexture(nil, "ARTWORK")
        f.tex:SetWidth(512)
        f.tex:SetHeight(512)
        f.tex:SetPoint("TOP", f, "TOP", 0, -36)
        f.missing = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.missing:SetPoint("CENTER", f, "CENTER", 0, 0)
        f.missing:SetWidth(400)
        f.missing:SetText(de and "Die Dungeon-Karten stammen aus dem Addon Atlas. Es ist nicht installiert oder aktiviert."
            or "Dungeon maps come from the Atlas addon, which is not installed or enabled.")
        f.count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.count:SetPoint("BOTTOM", f, "BOTTOM", 0, 16)
        f.prev = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.prev:SetWidth(32)
        f.prev:SetHeight(22)
        f.prev:SetText("<")
        f.prev:SetPoint("RIGHT", f.count, "LEFT", -20, 0)
        f.prev:SetScript("OnClick", function() showFloor(f.index - 1) end)
        f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.next:SetWidth(32)
        f.next:SetHeight(22)
        f.next:SetText(">")
        f.next:SetPoint("LEFT", f.count, "RIGHT", 20, 0)
        f.next:SetScript("OnClick", function() showFloor(f.index + 1) end)
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
        f:Hide()
        mapFrame = f
    end
    if mapFrame:IsShown() and mapFrame.poi == p then
        if not auto then mapFrame:Hide() end
        return
    end
    mapFrame.poi = p
    mapFrame.list = list
    local name = poiName(p)
    mapFrame.title:SetText(strmatch(name, "^[^,]+") or name)
    showFloor(1)
    mapFrame:Show()
end

-- Name fuer den Vergleich: klein, ohne Artikel, Klammerzusatz und Satzzeichen
local function normName(n)
    n = strlower(n or ""):gsub("%s*%b()", ""):gsub("^the ", ""):gsub("^die ", ""):gsub("^der ", ""):gsub("^das ", "")
    return (n:gsub("[%s%p]", ""))
end

-- Dungeon-Symbol zur Instanz, in der der Charakter gerade ist (Zonenname gegen Namen der Symbole, sonst gegen Atlas)
local function currentInstancePoi()
    local inInstance, kind = IsInInstance()
    if not inInstance or (kind ~= "party" and kind ~= "raid") then return nil end
    local zone = normName(GetRealZoneText and GetRealZoneText() or GetZoneText())
    if zone == "" then return nil end
    for _, list in pairs(P) do
        for _, p in ipairs(list) do
            if (p[1] == "dun" or p[1] == "raid") and dungeonMaps(p) and (normName(p[8]) == zone or normName(p[9]) == zone) then
                return p
            end
        end
    end
    -- Atlas kennt die Namen in der Spielsprache: Karte mit passendem Namen suchen, Symbol ueber die Kartendatei finden
    if AtlasMaps then
        for key, a in pairs(AtlasMaps) do
            local n = a.ZoneName and a.ZoneName[1] and normName(a.ZoneName[1])
            if n and n == zone then
                for _, list in pairs(P) do
                    for _, p in ipairs(list) do
                        local files = (p[1] == "dun" or p[1] == "raid") and dungeonMaps(p)
                        for _, f in ipairs(files or {}) do
                            if f == key then return p end
                        end
                    end
                end
            end
        end
    end
end

local function autoOpenInstanceMap()
    local p = currentInstancePoi()
    if p then openDungeonMap(p, true) end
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
    b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b.mark:SetPoint("LEFT", b, "RIGHT", -2, 3)
    b.mark:SetText("|cff20ff20!|r")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local name = poiName(self.poi)
        GameTooltip:AddLine(strmatch(name, "^[^,]+") or name, 1, 1, 1)
        local sub = de and self.poi[11] or self.poi[10]
        if sub and sub ~= "" and sub ~= LABEL.dun[1] and sub ~= LABEL.dun[2] then
            GameTooltip:AddLine(sub, 0.7, 0.7, 0.7, 1)
        end
        local lab = LABEL[self.poi[1]]
        if lab then GameTooltip:AddLine(de and lab[1] or lab[2], 0.5, 0.5, 0.5) end
        if (self.poi[1] == "dun" or self.poi[1] == "raid") and dungeonMaps(self.poi) then
            GameTooltip:AddLine(de and "Klick: Dungeon-Karte" or "Click: dungeon map", 0.5, 0.8, 1)
        end
        if self.unknown then
            GameTooltip:AddLine(de and "Noch nicht entdeckt" or "Not yet discovered", 0.2, 1, 0.2)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        if self.poi and (self.poi[1] == "dun" or self.poi[1] == "raid") then openDungeonMap(self.poi) end
    end)
    buttons[i] = b
    return b
end

local function layout(key, scale)
    local list = db.pois and key and P[key]
    local w, h = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local mine, fac, n = known(), myFaction(), 0
    local placed = {}
    if list then
        for _, p in ipairs(list) do
            if db[GROUP[p[1]] or "poifly"] and (p[4] == 0 or p[4] == fac) then
                n = n + 1
                local b = getButton(n)
                b.poi = p
                local icon = p[1]
                if icon == "boat" and strmatch(p[8], "^Zeppelin") then icon = "zep" end
                b.tex:SetTexture(ICONS[icon] or ICONS.fly)
                b.unknown = p[1] == "fly" and not mine[poiId(key, p)]
                b:SetScale(1 / (scale > 0 and scale or 1))
                b.anchor:ClearAllPoints()
                b.anchor:SetPoint("CENTER", holder, "TOPLEFT", p[2] / 100 * w, -p[3] / 100 * h)
                b.tex:SetVertexColor(1, 1, 1)
                -- liegen Punkte fast aufeinander (z. B. drei Zeppeline am selben Turm), nebeneinander setzen
                local idx = 0
                for j = 1, n - 1 do
                    local q = placed[j]
                    if abs(q[2] - p[2]) < 2.5 and abs(q[3] - p[3]) < 2.5 then idx = idx + 1 end
                end
                placed[n] = p
                b:ClearAllPoints()
                b:SetPoint("CENTER", b.anchor, "CENTER", idx * SIZE, 0)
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
    local sig = format("%s%s%s%s%s%s%s", tostring(db.pois), tostring(db.poifly), tostring(db.poidun), tostring(db.poiboat), tostring(db.poiportal), tostring(db.poiinn), tostring(db.poiknown))
    if key == shownKey and scale == shownScale and sig == shownSig then return end
    shownKey, shownScale, shownSig = key, scale, sig
    layout(key, scale)
end

function G.Init(savedVars)
    db = savedVars
    if db.pois == nil then db.pois = true end
    if db.poifly == nil then db.poifly = true end
    if db.poidun == nil then db.poidun = true end
    if db.poiboat == nil then db.poiboat = true end
    if db.poiportal == nil then db.poiportal = true end
    if db.poiinn == nil then db.poiinn = true end
    if db.poiknown == nil then db.poiknown = true end
    holder = CreateFrame("Frame", "TerraZoomPoiFrame", WorldMapDetailFrame)
    holder:SetAllPoints(WorldMapDetailFrame)
    -- Strata der Kartenflaeche, Ebene ueber den Pins anderer Addons; QuestHelper liegt in FULLSCREEN darueber
    holder:SetFrameStrata(WorldMapButton:GetFrameStrata())
    holder:SetFrameLevel(WorldMapButton:GetFrameLevel() + LEVEL_ABOVE)
    holder:EnableMouse(false)
    holder:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        -- das Kartenfenster setzt die Ebenen seiner Kinder beim Anzeigen neu: Ebene nachziehen (ein Vergleich je Takt)
        local want = WorldMapButton:GetFrameLevel() + LEVEL_ABOVE
        if holder:GetFrameLevel() ~= want then holder:SetFrameLevel(want) end
        refresh()
    end)
    -- in einer Instanz zeigt das Oeffnen der Weltkarte gleich die Instanzkarte
    WorldMapFrame:HookScript("OnShow", function()
        if db.pois and db.poidun then autoOpenInstanceMap() end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("TAXIMAP_OPENED")
    ev:SetScript("OnEvent", onTaxiMap)
end

-- /tz pois on|off|fly|dun|boat|portal|inn|known|debug|dump
function G.Command(arg)
    arg = strlower(arg or "")
    if arg == "on" then db.pois = true
    elseif arg == "off" then db.pois = false
    elseif arg == "fly" then db.poifly = not db.poifly
    elseif arg == "dun" then db.poidun = not db.poidun
    elseif arg == "boat" then db.poiboat = not db.poiboat
    elseif arg == "portal" then db.poiportal = not db.poiportal
    elseif arg == "inn" then db.poiinn = not db.poiinn
    elseif arg == "known" then db.poiknown = not db.poiknown
    elseif arg == "debug" then db.poidebug = not db.poidebug
    elseif arg == "dump" then
        local key = currentKey()
        local list = key and P[key]
        local shown = 0
        for _, b in ipairs(buttons) do if b:IsShown() then shown = shown + 1 end end
        msg(format("Karte=%s, Fraktion=%s (%s), Eintraege=%d, Buttons=%d, sichtbar=%d, pois=%s fly=%s dun=%s boat=%s, Strata=%s",
            tostring(key), tostring(myFaction()), tostring(UnitFactionGroup("player")), list and #list or 0, #buttons, shown,
            tostring(db.pois), tostring(db.poifly), tostring(db.poidun), tostring(db.poiboat), holder:GetFrameStrata()))
        for i, b in ipairs(buttons) do
            if b:IsShown() then
                local x, y = b.anchor:GetCenter()
                msg(format("  %d: %s %s tex=%s unbekannt=%s Position=%.0f,%.0f Groesse=%.0f", i, tostring(b.poi[1]), tostring(b.poi[8]),
                    tostring(b.tex:GetTexture()), tostring(b.unknown), x or -1, y or -1, b:GetWidth() * b:GetScale()))
            end
        end
        return
    else db.pois = not db.pois end
    msg(format("Reisepunkte: %s, Flugpunkte: %s, Instanzen: %s, Schiffe/Zeppeline: %s, Portale: %s, Gasthäuser: %s, Ausrufezeichen bei unentdeckten: %s",
        db.pois and "an" or "aus", db.poifly and "an" or "aus", db.poidun and "an" or "aus",
        db.poiboat and "an" or "aus", db.poiportal and "an" or "aus", db.poiinn and "an" or "aus", db.poiknown and "an" or "aus"))
end
