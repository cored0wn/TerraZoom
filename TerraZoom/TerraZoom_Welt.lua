-- TerraZoom: durchgehende Weltkarte (R-22, ADR-0012)
-- Liegt das Datenaddon TerraZoom_Weltkarte vor (lokal erzeugt mit tools/worldbake/), ersetzt dessen Karte auf
-- den enthaltenen Zonen das Zonenbild und die Nachbarzonen. Unerkundetes wird als Ganzes abgedunkelt; erkundete
-- Bereiche (db.explored, ADR-0009) werden mit passgenauen Ausschnitten derselben Karte wieder aufgehellt.

local W = {}
TerraZoomWelt = W

local PATH = "Interface\\AddOns\\TerraZoom_Weltkarte\\"
local MAPW, MAPH = 1002, 668     -- Koordinatensystem der Blizzard-Karte

local db, data
local root, darkTex
local tiles, lit = {}, {}
local builtSig
local dirty = true
local elapsed = 0
local shownTiles, shownLit = 0, 0

local pairs, ipairs, strlower, strmatch, floor = pairs, ipairs, strlower, strmatch, floor

local function currentKey()
    local zone = GetCurrentMapZone()
    if not zone or zone <= 0 then return nil end
    local mapFile = GetMapInfo()
    return mapFile and strlower(mapFile) or nil
end

-- true, wenn fuer die angezeigte Karte die durchgehende Weltkarte gezeichnet wird
function W.Active()
    if not (root and data and db.welt) then return false end
    local key = currentKey()
    return key ~= nil and data.zones[key] ~= nil
end

function W.Dirty()
    dirty = true
end

local function clear()
    if builtSig then
        builtSig = nil
        root:Hide()
    end
end

-- Setzt t auf das Rechteck (Pixel der Weltkarte), umgerechnet in die angezeigte Zone z
local function put(t, z, x, y, w, h, FW, FH)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", root, "TOPLEFT", (x - z.x) / z.w * FW, -(y - z.y) / z.h * FH)
    t:SetWidth(w / z.w * FW)
    t:SetHeight(h / z.h * FH)
end

local function buildLit(z, FW, FH)
    local n = 0
    if not db.reveal then
        local cache = db.explored[(GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")] or {}
        for key, list in pairs(cache) do
            local owner = data.zones[key]
            if owner then
                for _, o in ipairs(list) do
                    local piece = strmatch(o[1], "([^\\]+)$")
                    local p = piece and data.pieces[key .. "/" .. strlower(piece)]
                    if p then
                        n = n + 1
                        local t = lit[n]
                        if not t then
                            t = root:CreateTexture(nil, "ARTWORK")
                            lit[n] = t
                        end
                        local kx, ky = owner.w / MAPW, owner.h / MAPH
                        t:SetTexture(PATH .. p[1])
                        t:SetTexCoord(0, p[4], 0, p[5])
                        put(t, z, owner.x + (o[4] - data.pad) * kx, owner.y + (o[5] - data.pad) * ky,
                            p[2] * kx, p[3] * ky, FW, FH)
                        t:Show()
                    end
                end
            end
        end
    end
    for i = n + 1, #lit do lit[i]:Hide() end
    shownLit = n
end

-- Die Weltkarte liegt auf der untersten TerraZoom-Ebene: Abdunklung, Minimap-Gelaende, Pfeile und Reisepunkte
-- bleiben darueber. Die Ebenen koennen sich beim Umbau des Kartenfensters verschieben, daher je Takt nachziehen.
local function keepLevel()
    local want = TerraZoomFrame:GetFrameLevel()
    if root:GetFrameLevel() ~= want then root:SetFrameLevel(want) end
end

local function update()
    keepLevel()
    if not W.Active() then
        clear()
        return
    end
    local key = currentKey()
    local z = data.zones[key]
    local FW, FH = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local sig = key .. "|" .. floor(FW) .. "|" .. tostring(db.reveal) .. "|" .. db.shade
    if sig ~= builtSig or dirty then
        builtSig, dirty = sig, false
        put(darkTex, z, 0, 0, data.width, data.height, FW, FH)
        darkTex:SetAlpha(db.reveal and 0 or db.shade)
        for _, t in pairs(tiles) do
            put(t, z, t.col * data.tile, t.row * data.tile, data.tile, data.tile, FW, FH)
        end
        buildLit(z, FW, FH)
        root:Show()
    end

    -- nur Kacheln zeigen (und damit laden), die den sichtbaren Ausschnitt beruehren
    local l, t, r, b = TerraZoomZoom.ViewBox()
    local mx, my = (r - l) / 2, (b - t) / 2
    local x0, x1 = z.x + (l - mx) * z.w, z.x + (r + mx) * z.w
    local y0, y1 = z.y + (t - my) * z.h, z.y + (b + my) * z.h
    local count = 0
    for j = 0, data.rows - 1 do
        for i = 0, data.cols - 1 do
            local id = j * data.cols + i
            local tile = tiles[id]
            local visible = (i + 1) * data.tile > x0 and i * data.tile < x1
                and (j + 1) * data.tile > y0 and j * data.tile < y1
            if visible then
                if not tile then
                    tile = root:CreateTexture(nil, "BACKGROUND")
                    tile.col, tile.row = i, j
                    tile:SetTexture(PATH .. "k_" .. i .. "_" .. j)
                    put(tile, z, i * data.tile, j * data.tile, data.tile, data.tile, FW, FH)
                    tiles[id] = tile
                end
                tile:Show()
                count = count + 1
            elseif tile then
                tile:Hide()
            end
        end
    end
    shownTiles = count
end

-- nur zusammen mit dem eingebauten Zoom aufrufen: dessen Kartenrahmen schneidet alles ausserhalb ab
function W.Init(savedVars)
    db = savedVars
    data = TerraZoomWeltData
    if not data then return end
    root = CreateFrame("Frame", "TerraZoomWeltFrame", TerraZoomFrame)
    root:SetAllPoints(WorldMapDetailFrame)
    keepLevel()
    root:EnableMouse(false)
    root:Hide()
    darkTex = root:CreateTexture(nil, "BORDER")
    darkTex:SetTexture(0, 0, 0, 1)

    -- eigener Takt, damit der Frame auch aus dem ausgeblendeten Zustand wieder erscheint
    local driver = CreateFrame("Frame", nil, WorldMapDetailFrame)
    driver:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        update()
    end)
end

function W.Debug()
    if not data then return "Weltkarte: kein Datenaddon TerraZoom_Weltkarte geladen" end
    local function level(frame)
        return frame and frame:GetFrameLevel() or -1
    end
    return format("Weltkarte: an=%s, aktiv=%s, Kacheln=%d, erkundete Stuecke=%d; Ebenen: Karte=%d, TerraZoom=%d, Pfeile=%d, Reisepunkte=%d",
        tostring(db.welt), tostring(W.Active()), shownTiles, shownLit,
        level(root), level(TerraZoomFrame), level(TerraZoomArrowFrame), level(TerraZoomPoiFrame))
end
