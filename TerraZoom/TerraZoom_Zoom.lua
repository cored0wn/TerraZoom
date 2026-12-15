-- TerraZoom: Zoom (Mausrad) und Verschieben (Ziehen) der Weltkarte (R-17, ADR-0007)
-- Angepasst aus Magnify-WotLK von rissole (MIT-Lizenz, siehe Magnify-WotLK-LICENSE.txt).
-- Wird nur eingerichtet, wenn Magnify-WotLK nicht geladen ist (siehe TerraZoom.lua).

local Z = {}
TerraZoomZoom = Z

local ASSETS = "Interface\\AddOns\\TerraZoom\\assets\\"
local MIN_ZOOM = 1.0      -- Grundzustand: Zone füllt die Kartenfläche
local OUT_ZOOM = 0.4     -- kleinster Zoom: Karte verkleinert, Nachbargelände ringsum sichtbar (R-16)
local MINI_MIN_ZOOM, MINI_MAX_ZOOM, MINI_ZOOM_STEP = 1.0, 3.0, 0.1   -- Ctrl+Rad im Fenstermodus
local PLAYER_ARROW_SIZE = 36
Z.MARGIN = 2.0     -- R-16: so weit (Anteil der Kartengroesse) darf die Karte ueber den Zonenrand hinaus verschoben werden
local active = false
local outside = false     -- die Karte wurde ueber den Zonenrand geschoben (Nachbargelaende noetig)

local db
local scroll
local lastMapKey

local min, max, abs = min, max, math.abs

local function updatePointRelativeTo(frame, newRelativeFrame)
    local point, _, relativePoint, x, y = frame:GetPoint()
    frame:ClearAllPoints()
    frame:SetPoint(point, newRelativeFrame, relativePoint, x, y)
end

local function getMapster(configName)
    if LibStub and LibStub:GetLibrary("AceAddon-3.0", true) then
        local mapster = LibStub:GetLibrary("AceAddon-3.0"):GetAddon("Mapster", true)
        if mapster and mapster.db and mapster.db.profile then
            return mapster, mapster.db.profile[configName]
        end
    end
    return nil, nil
end

local function resizePOI(poiButton)
    if not poiButton then return end
    local _, _, _, x, y = poiButton:GetPoint()
    local mapster = getMapster("poiScale")
    if mapster then
        -- Mapster darf die Quest-POIs nicht selbst skalieren
        mapster.WorldMapFrame_DisplayQuestPOI = function() end
    end
    if x ~= nil and y ~= nil then
        local s = WORLDMAP_SETTINGS.size / WorldMapDetailFrame:GetEffectiveScale()
        local posX, posY = x / s, y / s
        poiButton:SetScale(s)
        poiButton:SetPoint("CENTER", poiButton:GetParent(), "TOPLEFT", posX, posY)
    end
end

local function resizeQuestPOIs()
    for i = 1, 4 do
        for j = 1, 25 do
            resizePOI(_G["poiWorldMapPOIFrame" .. i .. "_" .. j])
        end
    end
    resizePOI(QUEST_POI_SWAP_BUTTONS and QUEST_POI_SWAP_BUTTONS["WorldMapPOIFrame"])
end

local function redrawSelectedQuest()
    if WORLDMAP_SETTINGS.selectedQuestId then
        WorldMapFrame_SelectQuestById(WORLDMAP_SETTINGS.selectedQuestId)
    else
        WorldMapFrame_SelectQuestFrame(_G["WorldMapQuestFrame1"])
    end
end

local function afterScrollOrPan()
    if WORLDMAP_SETTINGS.selectedQuest then
        WorldMapBlobFrame:DrawQuestBlob(WORLDMAP_SETTINGS.selectedQuestId, false)
        WorldMapBlobFrame:DrawQuestBlob(WORLDMAP_SETTINGS.selectedQuestId, true)
    end
end

-- Skaliert den Kartenrahmen; Marker werden gegenskaliert und behalten ihre Bildschirmgroesse (R-17)
local function setDetailFrameScale(num)
    WorldMapDetailFrame:SetScale(num)
    local inv = 1 / num

    WorldMapPOIFrame:SetScale(1 / WORLDMAP_SETTINGS.size)
    WorldMapBlobFrame:SetScale(num)

    WorldMapPlayer:SetScale(inv)
    WorldMapDeathRelease:SetScale(inv)
    WorldMapCorpse:SetScale(inv)
    for i = 1, GetNumBattlefieldFlagPositions() do
        local f = _G["WorldMapFlag" .. i]
        if f then f:SetScale(inv) end
    end
    for i = 1, MAX_PARTY_MEMBERS do
        local f = _G["WorldMapParty" .. i]
        if f then f:SetScale(inv) end
    end
    for i = 1, MAX_RAID_MEMBERS do
        local f = _G["WorldMapRaid" .. i]
        if f then f:SetScale(inv) end
    end
    for i = 1, #MAP_VEHICLES do
        if MAP_VEHICLES[i] then MAP_VEHICLES[i]:SetScale(inv) end
    end

    WorldMapFrame_OnEvent(WorldMapFrame, "DISPLAY_SIZE_CHANGED")
    if WorldMapFrame_UpdateQuests() > 0 then
        redrawSelectedQuest()
    end
end

function Z.Active()
    return active
end

function Z.Outside()
    return outside
end

-- Stadtkarte: keine Nachbarzonen und kein Herauszoomen; Hineinzoomen samt Gelaende bleibt (R-10).
-- Die Scharlachrote Enklave traegt das Stadt-Kennzeichen (immer erkundet), ist aber eine Zone.
function Z.CityMap()
    local zone = GetCurrentMapZone()
    if not zone or zone <= 0 then return false end
    local mapFile = GetMapInfo()
    local key = mapFile and strlower(mapFile)
    local z = key and TerraZoomData.zones[key]
    return (z and z.cit and key ~= "scarletenclave") and true or false
end

-- Scrollbereich der Karte bei der aktuellen Skalierung
local function updateRange()
    local s = WorldMapDetailFrame:GetScale()
    scroll.maxX = max(0, (WorldMapDetailFrame:GetWidth() * s - scroll:GetWidth()) / s)
    scroll.maxY = max(0, (WorldMapDetailFrame:GetHeight() * s - scroll:GetHeight()) / s)
end

-- merkt, ob ein Teil hinter dem Zonenrand sichtbar ist (bleibt bis zum Zuruecksetzen gesetzt)
local function checkOutside()
    local h, v = scroll:GetHorizontalScroll(), scroll:GetVerticalScroll()
    if h < -0.5 or v < -0.5 or h > scroll.maxX + 0.5 or v > scroll.maxY + 0.5 then outside = true end
end

-- Grundansicht: auf Zonenkarten der Zoom aus db.homezoom (verkleinert, Nachbarzonen ringsum), sonst 1,0
local function homeScale()
    local zone = GetCurrentMapZone()
    local h = db and db.homezoom or 1
    if zone and zone > 0 and h < 1 and not Z.CityMap() then return max(OUT_ZOOM, h) end
    return MIN_ZOOM
end

local function resetZoom()
    if not scroll then return end
    local s = homeScale()
    setDetailFrameScale(s)
    updateRange()
    -- verkleinert: Karte in der Mitte der Kartenflaeche
    local ex = max(0, scroll:GetWidth() / s - WorldMapDetailFrame:GetWidth()) / 2
    local ey = max(0, scroll:GetHeight() / s - WorldMapDetailFrame:GetHeight()) / 2
    scroll:SetHorizontalScroll(-ex)
    scroll:SetVerticalScroll(-ey)
    scroll.zoomedIn = false
    outside = s < MIN_ZOOM
    afterScrollOrPan()
end

function Z.Home()
    resetZoom()
end

local function setupWorldMapFrame()
    WorldMapScrollFrameScrollBar:Hide()
    WorldMapFrame:EnableMouse(true)
    scroll:EnableMouse(true)
    scroll.panning = false
    scroll.moved = false

    if WORLDMAP_SETTINGS.size == WORLDMAP_QUESTLIST_SIZE then
        scroll:SetPoint("TOPLEFT", WorldMapPositioningGuide, "TOP", -726, -99)
        WorldMapTrackQuest:SetPoint("BOTTOMLEFT", WorldMapPositioningGuide, "BOTTOMLEFT", 8, 4)
    elseif WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
        WorldMapTrackQuest:SetPoint("BOTTOMLEFT", WorldMapPositioningGuide, "BOTTOMLEFT", 16, -9)

        WorldMapFrame:SetPoint("TOPLEFT", WorldMapScreenAnchor, 0, 0)
        WorldMapFrame:SetScale(WorldMapScreenAnchor.preferredMinimodeScale)
        WorldMapFrame:SetMovable(true)
        WorldMapTitleButton:Show()
        WorldMapTitleButton:ClearAllPoints()
        WorldMapFrameTitle:Show()
        WorldMapFrameTitle:ClearAllPoints()
        WorldMapFrameTitle:SetPoint("CENTER", WorldMapTitleButton, "CENTER", 32, 0)

        if WORLDMAP_SETTINGS.advanced then
            scroll:SetPoint("TOPLEFT", 19, -42)
            WorldMapTitleButton:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 13, 0)
        else
            scroll:SetPoint("TOPLEFT", 37, -66)
            WorldMapTitleButton:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 13, -14)
        end
    else
        scroll:SetPoint("TOPLEFT", WorldMapPositioningGuide, "TOPLEFT", 11, -70.5)
        WorldMapTrackQuest:SetPoint("BOTTOMLEFT", WorldMapPositioningGuide, "BOTTOMLEFT", 16, -9)
    end

    scroll:SetScale(WORLDMAP_SETTINGS.size)

    setDetailFrameScale(1)
    WorldMapDetailFrame:SetAllPoints(scroll)
    scroll:SetHorizontalScroll(0)
    scroll:SetVerticalScroll(0)
    scroll.zoomedIn = false
    outside = false
    updateRange()

    WorldMapButton:SetScale(1)
    WorldMapButton:SetAllPoints(WorldMapDetailFrame)
    WorldMapButton:SetParent(WorldMapDetailFrame)

    WorldMapPOIFrame:SetParent(WorldMapDetailFrame)
    WorldMapBlobFrame:SetParent(WorldMapDetailFrame)
    WorldMapBlobFrame:ClearAllPoints()
    WorldMapBlobFrame:SetAllPoints(WorldMapDetailFrame)

    WorldMapPlayer:SetParent(WorldMapDetailFrame)

    updatePointRelativeTo(WorldMapQuestScrollFrame, scroll)
    updatePointRelativeTo(WorldMapQuestDetailScrollFrame, scroll)
end

-- erlaubter Scrollbereich: bis zu einer halben Kartenbreite/-hoehe ueber den Rand hinaus (R-16)
local function panLimits()
    -- Stadtplan: nicht ueber den Rand hinaus
    if Z.CityMap() then return 0, scroll.maxX, 0, scroll.maxY end
    -- durchgehende Weltkarte (R-22): bis an ihren Rand
    local l, t, r, b = TerraZoomWelt.Bounds()
    if l then
        local fw, fh, s = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight(), WorldMapDetailFrame:GetScale()
        return l * fw, max(l * fw, r * fw - scroll:GetWidth() / s), t * fh, max(t * fh, b * fh - scroll:GetHeight() / s)
    end
    local mx, my = WorldMapDetailFrame:GetWidth() * Z.MARGIN, WorldMapDetailFrame:GetHeight() * Z.MARGIN
    -- verkleinert (Zoom < 1) ist der sichtbare Ausschnitt größer als die Karte: zusätzlicher Spielraum nach links/oben
    local s = WorldMapDetailFrame:GetScale()
    local ex = max(0, scroll:GetWidth() / s - WorldMapDetailFrame:GetWidth())
    local ey = max(0, scroll:GetHeight() / s - WorldMapDetailFrame:GetHeight())
    return -mx - ex, scroll.maxX + mx, -my - ey, scroll.maxY + my
end

-- sichtbarer Kartenausschnitt als Bruchteile der Detailkarte: links, oben, rechts, unten
function Z.ViewBox()
    local s = WorldMapDetailFrame:GetScale()
    local fw, fh = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local h, v = scroll:GetHorizontalScroll(), scroll:GetVerticalScroll()
    return h / fw, v / fh, (h + scroll:GetWidth() / s) / fw, (v + scroll:GetHeight() / s) / fh
end

-- Mausposition als Bruchteil der Detailkarte (ausserhalb 0..1 = hinter dem Zonenrand); nil ohne Kartenflaeche
function Z.CursorFraction()
    local left, top = WorldMapButton:GetLeft(), WorldMapButton:GetTop()
    local w, h = WorldMapButton:GetWidth(), WorldMapButton:GetHeight()
    if not left or not top or not w or w <= 0 or h <= 0 then return nil end
    local es = WorldMapButton:GetEffectiveScale()
    local x, y = GetCursorPosition()
    return (x / es - left) / w, (top - y / es) / h
end

local function onPan(self, cursorX, cursorY)
    local dX = scroll.cursorX - cursorX
    local dY = cursorY - scroll.cursorY
    dX = dX / self:GetEffectiveScale()
    dY = dY / self:GetEffectiveScale()
    if abs(dX) >= 1 or abs(dY) >= 1 then
        scroll.moved = true
        local minX, maxX, minY, maxY = panLimits()
        scroll:SetHorizontalScroll(min(max(minX, dX + scroll.x), maxX))
        scroll:SetVerticalScroll(min(max(minY, dY + scroll.y), maxY))
        checkOutside()
        afterScrollOrPan()
    end
end

local function colorPartyMember(frame, unit)
    local _, class = UnitClass(unit)
    local c = class and RAID_CLASS_COLORS[class]
    if c and frame.colorIcon then
        frame.colorIcon:Show()
        frame.icon:Hide()
        frame.colorIcon:SetVertexColor(c.r, c.g, c.b, 1)
    else
        if frame.colorIcon then frame.colorIcon:Hide() end
        frame.icon:Show()
    end
end

-- Positioniert Spieler, Gruppe, Flaggen, Leiche und Fahrzeuge (Blizzard-Standard rechnet ohne Zoom)
local function onButtonUpdate(self)
    local x, y = GetCursorPosition()
    x = x / self:GetEffectiveScale()
    y = y / self:GetEffectiveScale()

    local centerX, centerY = self:GetCenter()
    local width, height = self:GetWidth(), self:GetHeight()
    local adjustedY = (centerY + (height / 2) - y) / height
    local adjustedX = (x - (centerX - (width / 2))) / width

    local name, fileName, texPercentageX, texPercentageY, textureX, textureY, scrollChildX, scrollChildY
    if self:IsMouseOver() then
        name, fileName, texPercentageX, texPercentageY, textureX, textureY, scrollChildX, scrollChildY =
            UpdateMapHighlight(adjustedX, adjustedY)
    end

    WorldMapFrame.areaName = name
    if not WorldMapFrame.poiHighlight then
        WorldMapFrameAreaLabel:SetText(name)
    end
    if fileName then
        WorldMapHighlight:SetTexCoord(0, texPercentageX, 0, texPercentageY)
        WorldMapHighlight:SetTexture("Interface\\WorldMap\\" .. fileName .. "\\" .. fileName .. "Highlight")
        textureX = textureX * width
        textureY = textureY * height
        scrollChildX = scrollChildX * width
        scrollChildY = -scrollChildY * height
        if textureX > 0 and textureY > 0 then
            WorldMapHighlight:SetWidth(textureX)
            WorldMapHighlight:SetHeight(textureY)
            WorldMapHighlight:SetPoint("TOPLEFT", "WorldMapDetailFrame", "TOPLEFT", scrollChildX, scrollChildY)
            WorldMapHighlight:Show()
        end
    else
        WorldMapHighlight:Hide()
    end

    local fw = WorldMapDetailFrame:GetWidth() * WorldMapDetailFrame:GetScale()
    local fh = WorldMapDetailFrame:GetHeight() * WorldMapDetailFrame:GetScale()

    -- Spieler
    UpdateWorldMapArrowFrames()
    local playerX, playerY = GetPlayerMapPosition("player")
    if playerX == 0 and playerY == 0 then
        ShowWorldMapArrowFrame(nil)
        WorldMapPing:Hide()
        WorldMapPlayer:Hide()
    else
        PositionWorldMapArrowFrame("CENTER", "WorldMapDetailFrame", "TOPLEFT",
            playerX * fw * WORLDMAP_SETTINGS.size, -playerY * fh * WORLDMAP_SETTINGS.size)
        ShowWorldMapArrowFrame(nil)
        WorldMapPlayer:SetAllPoints(PlayerArrowFrame)
        WorldMapPlayer.Icon:SetRotation(PlayerArrowFrame:GetFacing())
        local _, arrowScale = getMapster("arrowScale")
        WorldMapPlayer.Icon:SetSize(PLAYER_ARROW_SIZE * (arrowScale or 1), PLAYER_ARROW_SIZE * (arrowScale or 1))
        WorldMapPlayer:Show()
    end

    -- Gruppe und Schlachtzug
    local playerCount = 0
    if GetNumRaidMembers() > 0 then
        for i = 1, MAX_PARTY_MEMBERS do
            _G["WorldMapParty" .. i]:Hide()
        end
        for i = 1, MAX_RAID_MEMBERS do
            local unit = "raid" .. i
            local partyX, partyY = GetPlayerMapPosition(unit)
            local frame = _G["WorldMapRaid" .. (playerCount + 1)]
            if (partyX == 0 and partyY == 0) or UnitIsUnit(unit, "player") then
                frame:Hide()
            else
                frame:SetPoint("CENTER", "WorldMapDetailFrame", "TOPLEFT", partyX * fw, -partyY * fh)
                frame.name = nil
                frame.unit = unit
                colorPartyMember(frame, unit)
                frame:Show()
                playerCount = playerCount + 1
            end
        end
    else
        for i = 1, MAX_PARTY_MEMBERS do
            local partyX, partyY = GetPlayerMapPosition("party" .. i)
            local frame = _G["WorldMapParty" .. i]
            if partyX == 0 and partyY == 0 then
                frame:Hide()
            else
                frame:SetPoint("CENTER", "WorldMapButton", "TOPLEFT",
                    partyX * WorldMapButton:GetWidth() * WorldMapDetailFrame:GetScale(),
                    -partyY * WorldMapButton:GetHeight() * WorldMapDetailFrame:GetScale())
                colorPartyMember(frame, "party" .. i)
                frame:Show()
            end
        end
    end

    -- Teammitglieder (Schlachtfeld)
    for i = playerCount + 1, MAX_RAID_MEMBERS do
        local partyX, partyY, bgName = GetBattlefieldPosition(i - playerCount)
        local frame = _G["WorldMapRaid" .. i]
        if partyX == 0 and partyY == 0 then
            frame:Hide()
        else
            frame:SetPoint("CENTER", "WorldMapDetailFrame", "TOPLEFT", partyX * fw, -partyY * fh)
            frame.name = bgName
            frame.unit = nil
            if frame.colorIcon then frame.colorIcon:Hide() end
            frame.icon:Show()
            frame:Show()
        end
    end

    -- Flaggen
    local numFlags = GetNumBattlefieldFlagPositions()
    for i = 1, numFlags do
        local flagX, flagY, flagToken = GetBattlefieldFlagPosition(i)
        local flagFrameName = "WorldMapFlag" .. i
        local flagFrame = _G[flagFrameName]
        if flagX == 0 and flagY == 0 then
            flagFrame:Hide()
        else
            flagFrame:SetPoint("CENTER", "WorldMapDetailFrame", "TOPLEFT", flagX * fw, -flagY * fh)
            _G[flagFrameName .. "Texture"]:SetTexture("Interface\\WorldStateFrame\\" .. flagToken)
            flagFrame:Show()
        end
    end
    for i = numFlags + 1, NUM_WORLDMAP_FLAGS do
        _G["WorldMapFlag" .. i]:Hide()
    end

    -- Leiche
    local corpseX, corpseY = GetCorpseMapPosition()
    if corpseX == 0 and corpseY == 0 then
        WorldMapCorpse:Hide()
    else
        WorldMapCorpse:SetPoint("CENTER", "WorldMapDetailFrame", "TOPLEFT", corpseX * fw, -corpseY * fh)
        WorldMapCorpse:Show()
    end

    -- Freilassen-Markierung
    local relX, relY = GetDeathReleasePosition()
    if (relX == 0 and relY == 0) or UnitIsGhost("player") then
        WorldMapDeathRelease:Hide()
    else
        WorldMapDeathRelease:SetPoint("CENTER", "WorldMapDetailFrame", "TOPLEFT", relX * fw, -relY * fh)
        WorldMapDeathRelease:Show()
    end

    -- Fahrzeuge
    local numVehicles
    if GetCurrentMapContinent() == WORLDMAP_WORLD_ID or (GetCurrentMapContinent() ~= -1 and GetCurrentMapZone() == 0) then
        numVehicles = 0
    else
        numVehicles = GetNumBattlefieldVehicles()
    end
    local totalVehicles = #MAP_VEHICLES
    local index = 0
    for i = 1, numVehicles do
        if i > totalVehicles then
            local vehicleName = "WorldMapVehicles" .. i
            MAP_VEHICLES[i] = CreateFrame("FRAME", vehicleName, WorldMapButton, "WorldMapVehicleTemplate")
            MAP_VEHICLES[i].texture = _G[vehicleName .. "Texture"]
        end
        local vehicleX, vehicleY, unitName, isPossessed, vehicleType, orientation, isPlayer, isAlive =
            GetBattlefieldVehicleInfo(i)
        if vehicleX and isAlive and not isPlayer and VEHICLE_TEXTURES[vehicleType] then
            local v = MAP_VEHICLES[i]
            v.texture:SetRotation(orientation)
            v.texture:SetTexture(WorldMap_GetVehicleTexture(vehicleType, isPossessed))
            v:SetPoint("CENTER", "WorldMapDetailFrame", "TOPLEFT", vehicleX * fw, -vehicleY * fh)
            v:SetWidth(VEHICLE_TEXTURES[vehicleType].width)
            v:SetHeight(VEHICLE_TEXTURES[vehicleType].height)
            v.name = unitName
            v:Show()
            index = i
        else
            MAP_VEHICLES[i]:Hide()
        end
    end
    for i = index + 1, totalVehicles do
        MAP_VEHICLES[i]:Hide()
    end

    if scroll.panning then
        onPan(self, GetCursorPosition())
    end
end

local function onMouseWheel(self, delta)
    -- Ctrl + Rad skaliert die Karte im Fenstermodus
    if IsControlKeyDown() and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
        local newScale = min(MINI_MAX_ZOOM, max(MINI_MIN_ZOOM, WorldMapFrame:GetScale() + delta * MINI_ZOOM_STEP))
        WorldMapFrame:SetScale(newScale)
        WorldMapScreenAnchor.preferredMinimodeScale = newScale
        return
    end

    local oldScrollH = self:GetHorizontalScroll()
    local oldScrollV = self:GetVerticalScroll()

    local cursorX, cursorY = GetCursorPosition()
    cursorX = cursorX / self:GetEffectiveScale()
    cursorY = cursorY / self:GetEffectiveScale()

    local frameX = cursorX - self:GetLeft()
    local frameY = self:GetTop() - cursorY

    local oldScale = WorldMapDetailFrame:GetScale()
    local newScale = min(db.maxzoom, max(Z.CityMap() and MIN_ZOOM or OUT_ZOOM, oldScale * (1.0 + delta * db.zoomstep)))
    -- bei 1,0 einrasten, damit man den Grundzustand treffen kann; erst der nächste Schritt geht darunter
    if (oldScale > MIN_ZOOM and newScale < MIN_ZOOM) or (oldScale < MIN_ZOOM and newScale > MIN_ZOOM) then
        newScale = MIN_ZOOM
    end

    setDetailFrameScale(newScale)

    updateRange()
    self.zoomedIn = WorldMapDetailFrame:GetScale() ~= MIN_ZOOM

    -- der Punkt unter dem Mauszeiger bleibt an seiner Stelle
    local centerX = oldScrollH + frameX / oldScale
    local centerY = oldScrollV + frameY / oldScale
    -- auf der durchgehenden Weltkarte bleibt auch bei 1,0 der Ausschnitt stehen, statt auf die Zone zu springen
    if newScale == MIN_ZOOM and not TerraZoomWelt.Bounds() then
        self:SetHorizontalScroll(0)
        self:SetVerticalScroll(0)
        outside = false
    else
        local minX, maxX, minY, maxY = panLimits()
        self:SetHorizontalScroll(max(minX, min(centerX - frameX / newScale, maxX)))
        self:SetVerticalScroll(max(minY, min(centerY - frameY / newScale, maxY)))
        if newScale < MIN_ZOOM then outside = true end
        checkOutside()
    end
    afterScrollOrPan()
end

local function onMouseDown(_, button)
    if button == "LeftButton" then
        scroll.panning = true
        scroll.cursorX, scroll.cursorY = GetCursorPosition()
        scroll.x = scroll:GetHorizontalScroll()
        scroll.y = scroll:GetVerticalScroll()
        scroll.moved = false
    end
end

local function onMouseUp(_, button)
    scroll.panning = false
    local fx, fy = Z.CursorFraction()
    local inside = fx and fx >= 0 and fx <= 1 and fy >= 0 and fy <= 1
    -- ein Klick hinter dem Zonenrand (Nachbargelaende) tut nichts
    if not scroll.moved and inside then
        -- ein Klick ohne Ziehen wirkt wie gewohnt (Zone oeffnen, Herauszoomen);
        -- bei Zonenwechsel setzt WORLD_MAP_UPDATE den Zoom zurueck
        -- Rechtsklick auf einer Zonenkarte soll nicht auf die Kontinentkarte zurueckschalten (der stufenlose Zoom ersetzt das):
        -- Blizzards Herauszoomen fuer diesen Klick stilllegen, damit TomTom & Co. den Rechtsklick auswerten koennen
        local zone = GetCurrentMapZone()
        if button == "RightButton" and db.rclicklock and zone and zone > 0 then
            local zoomOut = WorldMapZoomOutButton_OnClick
            WorldMapZoomOutButton_OnClick = function() end
            local ok, err = pcall(WorldMapButton_OnClick, WorldMapButton, button)
            WorldMapZoomOutButton_OnClick = zoomOut
            if not ok then error(err, 0) end
        else
            WorldMapButton_OnClick(WorldMapButton, button)
        end
    end
    scroll.moved = false
end

local function createClassColorIcon(frame)
    if frame then
        frame.colorIcon = frame:CreateTexture(nil, "ARTWORK")
        frame.colorIcon:SetAllPoints(frame)
        frame.colorIcon:SetTexture(ASSETS .. "WorldMapPlayer")
        frame.icon:Hide()
    end
end

local function mapKey()
    return GetCurrentMapContinent() .. ":" .. GetCurrentMapZone()
end

-- Zoom beibehalten (R-19): beim Schliessen der Karte Skalierung und Position merken, beim Oeffnen derselben Zone wiederherstellen
local kept

local function keepView()
    kept = db.keepzoom and { key = mapKey(), scale = WorldMapDetailFrame:GetScale(),
        h = scroll:GetHorizontalScroll(), v = scroll:GetVerticalScroll() } or nil
end

local function restoreView()
    if not (kept and db.keepzoom and kept.key == mapKey()) then return false end
    setDetailFrameScale(kept.scale)
    updateRange()
    local minX, maxX, minY, maxY = panLimits()
    scroll:SetHorizontalScroll(max(minX, min(kept.h, maxX)))
    scroll:SetVerticalScroll(max(minY, min(kept.v, maxY)))
    scroll.zoomedIn = kept.scale ~= MIN_ZOOM
    outside = false
    checkOutside()
    if kept.scale < MIN_ZOOM then outside = true end
    afterScrollOrPan()
    return true
end

-- Richtet Zoom und Verschieben ein. d = TerraZoomDB (zoomstep, maxzoom).
function Z.Init(d)
    db = d

    scroll = CreateFrame("ScrollFrame", "WorldMapScrollFrame", WorldMapFrame, "FauxScrollFrameTemplate")
    scroll:SetSize(1002, 668)
    scroll:SetPoint("TOPLEFT", WorldMapPositioningGuide, "TOPLEFT")
    scroll.panning, scroll.moved, scroll.zoomedIn = false, false, false

    scroll:SetScrollChild(WorldMapDetailFrame)
    scroll:SetScript("OnMouseWheel", onMouseWheel)
    WorldMapButton:SetScript("OnMouseDown", onMouseDown)
    WorldMapButton:SetScript("OnMouseUp", onMouseUp)
    -- hinter dem Zonenrand liegt nur der Kartenrahmen: auch dort ziehen (R-16)
    scroll:SetScript("OnMouseDown", onMouseDown)
    scroll:SetScript("OnMouseUp", onMouseUp)
    active = true
    WorldMapDetailFrame:SetParent(scroll)

    WorldMapFrameAreaFrame:SetParent(WorldMapFrame)
    WorldMapFrameAreaFrame:SetFrameLevel(WORLDMAP_POI_FRAMELEVEL)
    WorldMapFrameAreaFrame:SetPoint("TOP", scroll, "TOP", 0, -10)

    -- der Ping laesst sich nicht sauber mit Zoom darstellen
    WorldMapPing.Show = function() end
    WorldMapPing:SetModelScale(0)

    -- Spielerpfeil als Textur: wird beim Verschieben am Kartenrand korrekt abgeschnitten
    WorldMapPlayer.Icon = WorldMapPlayer:CreateTexture(nil, "ARTWORK")
    WorldMapPlayer.Icon:SetSize(PLAYER_ARROW_SIZE, PLAYER_ARROW_SIZE)
    WorldMapPlayer.Icon:SetPoint("CENTER", 0, 0)
    WorldMapPlayer.Icon:SetTexture(ASSETS .. "WorldMapArrow")

    hooksecurefunc("WorldMapFrame_SetFullMapView", setupWorldMapFrame)
    hooksecurefunc("WorldMapFrame_SetQuestMapView", setupWorldMapFrame)
    hooksecurefunc("WorldMap_ToggleSizeDown", setupWorldMapFrame)
    hooksecurefunc("WorldMap_ToggleSizeUp", setupWorldMapFrame)
    hooksecurefunc("WorldMapFrame_UpdateQuests", resizeQuestPOIs)

    hooksecurefunc("WorldMapQuestShowObjectives_AdjustPosition", function()
        if WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE then
            WorldMapQuestShowObjectives:SetPoint("BOTTOMRIGHT", WorldMapPositioningGuide, "BOTTOMRIGHT",
                -30 - WorldMapQuestShowObjectivesText:GetWidth(), -9)
        else
            WorldMapQuestShowObjectives:SetPoint("BOTTOMRIGHT", WorldMapPositioningGuide, "BOTTOMRIGHT",
                -15 - WorldMapQuestShowObjectivesText:GetWidth(), 4)
        end
    end)

    WorldMapScreenAnchor:StartMoving()
    WorldMapScreenAnchor:SetPoint("TOPLEFT", 10, -118)
    WorldMapScreenAnchor:StopMovingOrSizing()
    WorldMapScreenAnchor.preferredMinimodeScale = 1 + (0.4 * WorldMapFrame:GetHeight() / WorldFrame:GetHeight())

    WorldMapTitleButton:SetScript("OnDragStart", function()
        WorldMapScreenAnchor:ClearAllPoints()
        WorldMapFrame:ClearAllPoints()
        WorldMapFrame:StartMoving()
    end)
    WorldMapTitleButton:SetScript("OnDragStop", function()
        WorldMapFrame:StopMovingOrSizing()
        WorldMapScreenAnchor:StartMoving()
        WorldMapScreenAnchor:SetPoint("TOPLEFT", WorldMapFrame)
        WorldMapScreenAnchor:StopMovingOrSizing()
    end)

    WorldMapButton:SetScript("OnUpdate", onButtonUpdate)

    local originalOnShow = WorldMapFrame:GetScript("OnShow")
    WorldMapFrame:SetScript("OnShow", function(self)
        if originalOnShow then originalOnShow(self) end
        setupWorldMapFrame()
        -- setupWorldMapFrame setzt auf 1,0 zurueck: gemerkte Ansicht oder Grundansicht der Zone herstellen
        if not restoreView() then resetZoom() end
    end)
    WorldMapFrame:HookScript("OnHide", keepView)

    for i = 1, MAX_RAID_MEMBERS do
        createClassColorIcon(_G["WorldMapParty" .. i])
        createClassColorIcon(_G["WorldMapRaid" .. i])
    end

    -- Zonenwechsel setzt Zoom und Position zurueck
    local events = CreateFrame("Frame")
    events:RegisterEvent("WORLD_MAP_UPDATE")
    events:SetScript("OnEvent", function()
        local key = mapKey()
        if key ~= lastMapKey then
            lastMapKey = key
            resetZoom()
        end
    end)
end
