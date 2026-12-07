-- TerraZoom: durchgehende Weltkarte (R-22, ADR-0012)
-- Liegt das Datenaddon TerraZoom_Weltkarte vor (lokal erzeugt mit tools/worldbake/), ersetzt dessen Karte auf
-- den enthaltenen Zonen das Zonenbild und die Nachbarzonen. Unerkundetes wird als Ganzes abgedunkelt; erkundete
-- Bereiche (db.explored, ADR-0009) werden mit passgenauen Ausschnitten derselben Karte wieder aufgehellt.
-- Der Teil innerhalb der angezeigten Zone liegt auf einem eigenen Frame, der beim Hineinzoomen ausgeblendet wird:
-- Die Weltkarte verdeckt im Spiel sonst das Minimap-Gelaende, auch wenn dessen Ebene hoeher gemeldet wird.

local W = {}
TerraZoomWelt = W

local PATH = "Interface\\AddOns\\TerraZoom_Weltkarte\\"
local MAPW, MAPH = 1002, 668     -- Koordinatensystem der Blizzard-Karte
local BIG = 100000               -- "unendlich" in Pixeln der Weltkarte

local db, data
local root, inner                -- ausserhalb bzw. innerhalb der angezeigten Zone
local pools = {}
local builtSig
local dirty = true
local elapsed = 0
local terrain = 0                -- Einblendung des Minimap-Gelaendes (0..1)
local shownTiles, shownLit = 0, 0

local pairs, ipairs, strlower, strmatch, floor, max, min = pairs, ipairs, strlower, strmatch, floor, max, min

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

-- naechste freie Textur eines Frames in der Ebene layer (wiederverwendet)
local function take(frame, layer)
    local key = (frame == inner and "i" or "o") .. layer
    local pool = pools[key]
    if not pool then
        pool = { frame = frame, layer = layer, n = 0 }
        pools[key] = pool
    end
    pool.n = pool.n + 1
    local t = pool[pool.n]
    if not t then
        t = frame:CreateTexture(nil, layer)
        pool[pool.n] = t
    end
    return t
end

-- Zeichnet ein Rechteck (x, y, w, h in Pixeln der Weltkarte), zerteilt am Rand der angezeigten Zone z.
-- path = nil ergibt die schwarze Abdunklung; um, vm = genutzter Teil der Textur.
local function emit(z, FW, FH, layer, path, x, y, w, h, um, vm)
    local zr, zb = z.x + z.w, z.y + z.h
    local parts = {
        { inner, z.x, z.y, zr, zb },
        { root, -BIG, -BIG, BIG, z.y }, { root, -BIG, zb, BIG, BIG },
        { root, -BIG, z.y, z.x, zb }, { root, zr, z.y, BIG, zb },
    }
    for _, part in ipairs(parts) do
        local l, t = max(x, part[2]), max(y, part[3])
        local r, b = min(x + w, part[4]), min(y + h, part[5])
        if r - l > 0.01 and b - t > 0.01 then
            local tex = take(part[1], layer)
            if path then
                tex:SetTexture(path)
                tex:SetTexCoord((l - x) / w * um, (r - x) / w * um, (t - y) / h * vm, (b - y) / h * vm)
            else
                tex:SetTexture(0, 0, 0, 1)
                tex:SetAlpha(db.shade)
            end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", root, "TOPLEFT", (l - z.x) / z.w * FW, -(t - z.y) / z.h * FH)
            tex:SetWidth((r - l) / z.w * FW)
            tex:SetHeight((b - t) / z.h * FH)
            tex:Show()
        end
    end
end

local function build(z, FW, FH, i0, i1, j0, j1)
    for _, pool in pairs(pools) do pool.n = 0 end
    local count, lit = 0, 0
    for j = j0, j1 do
        for i = i0, i1 do
            emit(z, FW, FH, "BACKGROUND", PATH .. "k_" .. i .. "_" .. j,
                i * data.tile, j * data.tile, data.tile, data.tile, 1, 1)
            count = count + 1
        end
    end
    if not db.reveal then
        emit(z, FW, FH, "BORDER", nil, 0, 0, data.width, data.height)
        local cache = db.explored[(GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")] or {}
        for key, list in pairs(cache) do
            local owner = data.zones[key]
            if owner then
                for _, o in ipairs(list) do
                    local piece = strmatch(o[1], "([^\\]+)$")
                    local p = piece and data.pieces[key .. "/" .. strlower(piece)]
                    if p then
                        local kx, ky = owner.w / MAPW, owner.h / MAPH
                        emit(z, FW, FH, "ARTWORK", PATH .. p[1], owner.x + (o[4] - data.pad) * kx,
                            owner.y + (o[5] - data.pad) * ky, p[2] * kx, p[3] * ky, p[4], p[5])
                        lit = lit + 1
                    end
                end
            end
        end
    end
    for _, pool in pairs(pools) do
        for i = pool.n + 1, #pool do pool[i]:Hide() end
    end
    shownTiles, shownLit = count, lit
end

local function keepLevel()
    local want = TerraZoomFrame:GetFrameLevel()
    if root:GetFrameLevel() ~= want then root:SetFrameLevel(want) end
    if inner:GetFrameLevel() ~= want then inner:SetFrameLevel(want) end
end

-- vom Kern bei jeder Aenderung der Gelaende-Einblendung aufgerufen
function W.SetTerrain(a)
    terrain = a
    if inner then inner:SetAlpha(1 - a) end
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
    -- nur Kacheln zeichnen (und damit laden), die den sichtbaren Ausschnitt plus Rand beruehren
    local l, t, r, b = TerraZoomZoom.ViewBox()
    local mx, my = (r - l) / 2, (b - t) / 2
    local i0 = max(0, floor((z.x + (l - mx) * z.w) / data.tile))
    local i1 = min(data.cols - 1, floor((z.x + (r + mx) * z.w) / data.tile))
    local j0 = max(0, floor((z.y + (t - my) * z.h) / data.tile))
    local j1 = min(data.rows - 1, floor((z.y + (b + my) * z.h) / data.tile))
    local sig = table.concat({ key, floor(FW), tostring(db.reveal), db.shade, i0, i1, j0, j1 }, "|")
    if sig ~= builtSig or dirty then
        builtSig, dirty = sig, false
        build(z, FW, FH, i0, i1, j0, j1)
        root:Show()
    end
end

-- nur zusammen mit dem eingebauten Zoom aufrufen: dessen Kartenrahmen schneidet alles ausserhalb ab
function W.Init(savedVars)
    db = savedVars
    data = TerraZoomWeltData
    if not data then return end
    root = CreateFrame("Frame", "TerraZoomWeltFrame", TerraZoomFrame)
    root:SetAllPoints(WorldMapDetailFrame)
    root:EnableMouse(false)
    root:Hide()
    inner = CreateFrame("Frame", nil, root)
    inner:SetAllPoints(root)
    inner:EnableMouse(false)
    inner:SetAlpha(1 - terrain)
    keepLevel()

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
