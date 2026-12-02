script_name('Vehicle Rename Mobile')
script_author('Edward')
script_version('3.1-translit')

require 'lib.moonloader'
local okEvents, sampev = pcall(require, 'samp.events')
if not okEvents then sampev = require 'lib.samp.events' end
local encoding = require 'encoding'
local json = require 'dkjson'
pcall(require, 'RakLua')

encoding.default = 'CP1251'
local u8 = encoding.UTF8

local min, max, floor, abs = math.min, math.max, math.floor, math.abs

local CEF_PACKET = 220
local CEF_EXECUTE = 17
local CEF_ACTION = 18
local TOLERANCE = 350
local CONFIG = getWorkingDirectory() .. '/config/VehicleRename_mobile.json'
local LEGACY_CONFIG = getWorkingDirectory() .. '/config/VehicleRename_mobile.tsv'
local configWritable = true

local cars, assignRec, listItems = {}, {}, {}
local replaying = false
local enabled = true
local menuOpen, inDetail = false, false
local cur
local pendingIdx, pendingAt = nil, 0
local selectVehicle
local dirty = false
local stats = { tooBig = 0 }
local RENAME_ACTION = '__vr_rename_local'
local RENAME_DIALOG = 32691
local editor = {requested = false, active = false, vehicle = nil, response = nil}
local function msg(text)
    sampAddChatMessage('{D2772C}[VehRename] {FFFFFF}' .. u8:decode(text), -1)
end

local function encodeName(s, cp1251)
    local out = {}
    for ch in s:gmatch('[\1-\127\194-\244][\128-\191]*') do
        local n, cp = #ch, nil
        if n == 1 then
            cp = ch:byte()
        elseif n == 2 then
            cp = (ch:byte(1) - 192) * 64 + (ch:byte(2) - 128)
        elseif n == 3 then
            cp = (ch:byte(1) - 224) * 4096
                + (ch:byte(2) - 128) * 64 + (ch:byte(3) - 128)
        else
            cp = (ch:byte(1) - 240) * 262144 + (ch:byte(2) - 128) * 4096
                + (ch:byte(3) - 128) * 64 + (ch:byte(4) - 128)
        end
        if cp < 128 then
            out[#out + 1] = ch
        elseif cp1251 and cp >= 0x410 and cp <= 0x44F then
            out[#out + 1] = string.char(cp - 0x410 + 0xC0)
        elseif cp1251 and cp == 0x401 then
            out[#out + 1] = string.char(0xA8)
        elseif cp1251 and cp == 0x451 then
            out[#out + 1] = string.char(0xB8)
        elseif cp1251 and cp == 0x2116 then
            out[#out + 1] = string.char(0xB9)
        elseif cp < 0x10000 then
            out[#out + 1] = ('\\u%04x'):format(cp)
        else
            cp = cp - 0x10000
            out[#out + 1] = ('\\u%04x\\u%04x'):format(
                0xD800 + floor(cp / 1024), 0xDC00 + cp % 1024)
        end
    end
    return table.concat(out)
end

local function isUtf8(s)
    local i = 1
    while i <= #s do
        local first = s:byte(i)
        local count = 1
        if first >= 0xC2 and first <= 0xDF then count = 2
        elseif first >= 0xE0 and first <= 0xEF then count = 3
        elseif first >= 0xF0 and first <= 0xF4 then count = 4
        elseif first >= 0x80 then return false end
        if i + count - 1 > #s then return false end
        for offset = 1, count - 1 do
            local byte = s:byte(i + offset)
            if byte < 0x80 or byte > 0xBF then return false end
        end
        i = i + count
    end
    return true
end

local function toUtf8(s)
    if not isUtf8(s) then return u8(s) end
    local ok, back = pcall(function() return u8:decode(s) end)
    if ok and type(back) == 'string' and back ~= s and back:find('[%z\128-\255]') and isUtf8(back) then return back end
    return s
end
local function clean(s)
    s = s:gsub('[\1-\31\127`\\"$]', '')
    return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

local lowerRu = {'а','б','в','г','д','е','ё','ж','з','и','й','к','л','м','н','о','п','р','с','т','у','ф','х','ц','ч','ш','щ','ъ','ы','ь','э','ю','я'}
local upperRu = {'А','Б','В','Г','Д','Е','Ё','Ж','З','И','Й','К','Л','М','Н','О','П','Р','С','Т','У','Ф','Х','Ц','Ч','Ш','Щ','Ъ','Ы','Ь','Э','Ю','Я'}
local latinRu = {'a','b','v','g','d','e','yo','zh','z','i','y','k','l','m','n','o','p','r','s','t','u','f','kh','ts','ch','sh','shch','','y','','e','yu','ya'}
local translit = {}
for i, letter in ipairs(lowerRu) do
    translit[letter] = {text = latinRu[i], upper = false}
    translit[upperRu[i]] = {text = latinRu[i], upper = true}
end

local function latinName(value)
    local text = clean(toUtf8(value or ''))
    return (text:gsub('[\128-\255]+', function(word)
        local mixedCase = false
        for _, letter in ipairs(lowerRu) do
            if word:find(letter, 1, true) then mixedCase = true break end
        end
        local out = {}
        for char in word:gmatch('[\194-\244][\128-\191]*') do
            local replacement = translit[char]
            if replacement then
                local latin = replacement.text
                if replacement.upper then
                    latin = mixedCase and latin:gsub('^%l', string.upper) or latin:upper()
                end
                out[#out + 1] = latin
            end
        end
        return table.concat(out)
    end))
end

local function loadLegacyConfig()
    local f = io.open(LEGACY_CONFIG, 'rb')
    if not f then return end
    local data = f:read('*a') or ''
    f:close()
    if data:sub(1, 3) == '\239\187\191' then data = data:sub(4) end
    for line in (data .. '\n'):gmatch('(.-)\r?\n') do
        local uid, sys, rating, rating0, idx, hint, title, name = line:match(
            '^car3\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d*)\t(.-)\t(.*)$')
        name = name and latinName(name)
        if uid and name ~= '' then
            cars[uid] = {
                name = name,
                sys = sys,
                rating = tonumber(rating),
                idx = tonumber(idx),
                title = toUtf8(title),
                rating0 = tonumber(rating0) ~= 0 and tonumber(rating0) or nil,
                hint = hint ~= '' and hint or nil,
            }
        end
    end
end

local function readConfigText(path)
    local f = io.open(path, 'rb')
    if not f then return end
    local data = f:read('*a') or ''
    f:close()
    if data:sub(1, 3) == string.char(239, 187, 191) then data = data:sub(4) end
    return data
end

local function loadConfig()
    local data = readConfigText(CONFIG)
    if not data then data = readConfigText(CONFIG .. '.bak') end
    if data then
        local decoded, _, err = json.decode(data, 1, json.null)
        if err or type(decoded) ~= 'table' or type(decoded.cars) ~= 'table' then
            configWritable = false
            msg('Ошибка JSON-конфига: ' .. tostring(err or 'ожидается объект cars'))
            return
        end
        for uid, record in pairs(decoded.cars) do
            if tostring(uid):match('^%d+$') and type(record) == 'table'
               and type(record.name) == 'string' and tonumber(record.sys) then
                local name = latinName(record.name)
                if name ~= '' then
                    cars[tostring(uid)] = {
                        name = name, sys = tostring(record.sys),
                        title = toUtf8(tostring(record.title or '')), idx = tonumber(record.idx) or 0,
                        rating = tonumber(record.rating), rating0 = tonumber(record.rating0),
                        hint = record.hint and tostring(record.hint) or nil,
                    }
                end
            end
        end
    end
    if not next(cars) then loadLegacyConfig() end
    dirty = true
end

local function saveConfig()
    if not configWritable then return false end
    createDirectory(getWorkingDirectory() .. '/config')
    local records = setmetatable({}, {__jsontype = 'object'})
    for uid, record in pairs(cars) do records[tostring(uid)] = record end
    local data, err = json.encode({version = 1, cars = records}, {indent = true})
    if not data then msg('Не удалось подготовить JSON: ' .. tostring(err)); return false end
    local temp = CONFIG .. '.tmp'
    local f = io.open(temp, 'wb')
    if not f then msg('Не удалось записать: ' .. temp); return false end
    local written = f:write(data)
    local closed = f:close()
    if not written or not closed then
        os.remove(temp)
        msg('Не удалось полностью записать JSON-конфиг')
        return false
    end
    local hadOriginal = readConfigText(CONFIG) ~= nil
    if hadOriginal then
        os.remove(CONFIG .. '.bak')
        local moved, moveError = os.rename(CONFIG, CONFIG .. '.bak')
        if not moved then
            os.remove(temp)
            msg('Не удалось сохранить резервную копию: ' .. tostring(moveError))
            return false
        end
    end
    local saved, saveError = os.rename(temp, CONFIG)
    if not saved then
        if hadOriginal then os.rename(CONFIG .. '.bak', CONFIG) end
        msg('Не удалось сохранить JSON-конфиг: ' .. tostring(saveError))
        return false
    end
    dirty = false
    return true
end
local function nextUid()
    local top = 1000
    for k in pairs(cars) do
        local n = tonumber(k)
        if n and n >= top then top = n + 1 end
    end
    return tostring(top)
end

local function normalizeJson(value)
    if type(value) == 'string' then return toUtf8(value) end
    if type(value) == 'table' then
        for key, child in pairs(value) do value[key] = normalizeJson(child) end
    end
    return value
end

local function readPayload(payload)
    local data, _, err = json.decode(payload, 1, json.null)
    if err or type(data) ~= 'table' then error('Не удалось разобрать данные транспорта: ' .. tostring(err)) end
    return normalizeJson(data)
end

local function writePayload(data)
    return encodeName(assert(json.encode(data)))
end

local function listData(payload)
    local data = readPayload(payload)
    local items = data[1]
    if type(items) ~= 'table' then return data, {} end
    if items.id ~= nil then items = data end
    return data, items
end

local function parseItems(payload)
    local _, items = listData(payload)
    local count = 0
    for _, item in ipairs(items) do
        local idx = tonumber(item.id)
        if idx and item.sysName ~= nil then
            local dbId
            for _, label in ipairs(item.labels or {}) do
                if label.icon == 'icon-id' then dbId = tostring(label.title):match('^(%d+)$') end
            end
            listItems[idx] = {
                idx = idx, title = tostring(item.title or ''), raw = tostring(item.title or ''),
                sys = tostring(item.sysName), status = tostring(item.status or ''),
                rating = tonumber(item.rarityLevel) or 0, dbId = dbId,
            }
            count = count + 1
        end
    end
    stats.listCount = count
    stats.listPackets = (stats.listPackets or 0) + 1
end
local function ratingGap(item, rec)
    local gap = rec.rating and abs(item.rating - rec.rating) or 0
    if rec.rating0 then gap = min(gap, abs(item.rating - rec.rating0)) end
    return gap
end

local function computeAssign()
    local assign, owner = {}, {}
    local groups, records = {}, {}
    for _, item in pairs(listItems) do
        if item.sys then
            groups[item.sys] = groups[item.sys] or {}
            table.insert(groups[item.sys], item)
        end
    end
    for uid, rec in pairs(cars) do
        if rec.sys then
            records[rec.sys] = records[rec.sys] or {}
            table.insert(records[rec.sys], { uid = uid, rec = rec })
        end
    end

    for sys, items in pairs(groups) do
        local recs = records[sys]
        if recs then
            local pairsList = {}
            for _, item in ipairs(items) do
                for _, saved in ipairs(recs) do
                    pairsList[#pairsList + 1] = {
                        item = item,
                        saved = saved,
                        gap = ratingGap(item, saved.rec),

                        hint = (item.dbId and item.dbId == saved.rec.hint) and 0 or 1,
                        near = abs(item.idx - (saved.rec.idx or item.idx)),
                    }
                end
            end
            table.sort(pairsList, function(a, b)
                if a.gap ~= b.gap then return a.gap < b.gap end
                if a.hint ~= b.hint then return a.hint < b.hint end
                if a.near ~= b.near then return a.near < b.near end
                return a.item.idx < b.item.idx
            end)

            local single = #items == 1 and #recs == 1
            local usedItem, usedRec = {}, {}
            for _, match in ipairs(pairsList) do
                local item, saved = match.item, match.saved
                if not usedItem[item.idx] and not usedRec[saved.uid]
                    and (single or match.gap <= TOLERANCE) then
                    usedItem[item.idx], usedRec[saved.uid] = true, true
                    local rec = saved.rec
                    assign[item.idx], owner[item.idx] = rec.name, saved.uid

                    local before = table.concat({
                        rec.rating or 0, rec.rating0 or 0, tostring(rec.hint),
                        tostring(rec.idx), tostring(rec.title),
                    }, '|')
                    if item.status == 'loaded' then
                        rec.rating, rec.hint = item.rating, item.dbId
                    else
                        rec.rating0, rec.hint = item.rating, nil
                    end
                    rec.rating = rec.rating or item.rating
                    rec.rating0 = rec.rating0 or item.rating
                    rec.idx, rec.title = item.idx, item.title
                    local after = table.concat({
                        rec.rating or 0, rec.rating0 or 0, tostring(rec.hint),
                        tostring(rec.idx), tostring(rec.title),
                    }, '|')
                    if before ~= after then dirty = true end
                end
            end
        end
    end

    assignRec = owner
    return assign
end

local function fieldSpan(payload, start, wanted)
    local pos = start + 1
    while true do
        pos = payload:find('[^%s,]', pos)
        if not pos or payload:sub(pos, pos) == '}' then return end
        local key, nextPos, err = json.decode(payload, pos)
        if err or type(key) ~= 'string' then return end
        local colon = payload:find('[^%s]', nextPos)
        if not colon or payload:sub(colon, colon) ~= ':' then return end
        local first = payload:find('[^%s]', colon + 1)
        local _, last, valueErr = json.decode(payload, first, json.null)
        if valueErr then return end
        if key == wanted then return first, last end
        pos = last
    end
end

local function utf8Length(text)
    return select(2, text:gsub('[^\128-\191]', ''))
end

local function displayName(name, limit)
    if not limit or utf8Length(name) <= limit then return name end
    local pos, count = 1, 0
    while pos <= #name and count < limit do
        local byte = name:byte(pos)
        pos = pos + (byte >= 240 and 4 or byte >= 224 and 3 or byte >= 192 and 2 or 1)
        count = count + 1
    end
    return name:sub(1, pos - 1) .. '...'
end

local function patchChunk(payload, assign, limit)
    local parts, pos, search = {}, 1, 1
    stats.listMatched, stats.listPatched = 0, 0
    while true do
        local first = payload:find('{', search, true)
        if not first then break end
        local item, last, err = json.decode(payload, first, json.null)
        if err or type(item) ~= 'table' then break end
        search = last
        local name = item.sysName and assign[tonumber(item.id)]
        if name then
            stats.listMatched = stats.listMatched + 1
            local from, to = fieldSpan(payload, first, 'title')
            if from then
                parts[#parts + 1] = payload:sub(pos, from - 1)
                local encoded = assert(json.encode(displayName(name, limit)))
                if not isUtf8(payload) then encoded = encodeName(encoded, true) end
                parts[#parts + 1] = encoded
                pos = to
                stats.listPatched = stats.listPatched + 1
            end
        end
    end
    if stats.listPatched == 0 then return end
    parts[#parts + 1] = payload:sub(pos)
    return table.concat(parts)
end
local function readEvent(bs)
    local ok, text, header, trailer, flag, size = pcall(function()
        local size = raknetBitStreamGetNumberOfBytesUsed(bs)
        if not size or size < 9 then return end
        raknetBitStreamResetReadPointer(bs)
        if raknetBitStreamReadInt8(bs) % 256 ~= CEF_PACKET
           or raknetBitStreamReadInt8(bs) % 256 ~= CEF_EXECUTE then return end
        local header = raknetBitStreamReadInt32(bs)
        local length = raknetBitStreamReadInt16(bs) % 65536
        local flag = raknetBitStreamReadInt8(bs) % 256
        if length == 0 or (flag ~= 0 and flag ~= 1) then return end
        local text, trailer = nil, -1
        if flag == 1 then
            text = raknetBitStreamDecodeString(bs, length + 1)
        else
            if size < 9 + length then return end
            text = raknetBitStreamReadString(bs, length)
            if size >= 13 + length then trailer = raknetBitStreamReadInt32(bs) end
        end
        return text, header, trailer, flag, size
    end)
    pcall(raknetBitStreamResetReadPointer, bs)
    if not ok then error(text) end
    if type(text) ~= 'string' or text == '' then return end
    local prefix, event, args = text:match([=[^(%s*window%.executeEvent%(%s*['"]([^'"]+)['"]%s*,%s*)(.*)$]=])
    if not event then return end
    local quote = args:sub(1, 1)
    if quote ~= string.char(96) and quote ~= "'" and quote ~= '"' then return end
    local payload, suffix = args:match('^' .. quote .. '(.*)(' .. quote .. '%s*%)%s*;?%s*)$')
    if not payload then return end
    return {event = event, payload = payload, prefix = prefix .. quote, suffix = suffix,
        header = header, trailer = trailer, flag = flag, size = size}
end
local function writeEvent(bs, packet, text, compressed)
    raknetBitStreamWriteInt8(bs, CEF_EXECUTE)
    raknetBitStreamWriteInt32(bs, packet.header)
    raknetBitStreamWriteInt16(bs, #text)
    raknetBitStreamWriteInt8(bs, compressed and 1 or 0)
    if compressed then raknetBitStreamEncodeString(bs, text)
    else raknetBitStreamWriteString(bs, text) end
    raknetBitStreamWriteInt32(bs, packet.trailer)
end
local function emitLocalCef(event, payload)
    if type(raknetEmulPacketReceiveBitStream) ~= 'function' then
        error('Загрузчик не поддерживает локальные CEF-пакеты')
    end
    local bs = raknetNewBitStream()
    local text = "window.executeEvent('" .. event .. "', " .. string.char(96) .. payload .. string.char(96) .. ");"
    local ok, accepted = pcall(function()
        writeEvent(bs, {header = 0, trailer = -1}, text)
        replaying = true
        return raknetEmulPacketReceiveBitStream(CEF_PACKET, bs)
    end)
    replaying = false
    raknetDeleteBitStream(bs)
    if not ok then error(accepted) end
    if accepted == false then error('Загрузчик отклонил локальное CEF-событие') end
end

local function patchDetail(payload, name)
    local data = readPayload(payload)
    local info = type(data[1]) == 'table' and data[1] or data
    local first = payload:find('{', 1, true)
    if not first then return end
    local edits = {}
    local found = false
    for _, action in ipairs(info.actions or {}) do
        if action.id == RENAME_ACTION then found = true break end
    end
    if not found then
        local from, to = fieldSpan(payload, first, 'actions')
        local button = encodeName(assert(json.encode({id = RENAME_ACTION, title = 'Переименовать',
            icon = 'icon-pass', color = '#D2772C'})))
        if from then
            local array = payload:sub(from, to - 1)
            local comma = array:match('^%[%s*%]$') and '' or ','
            edits[#edits + 1] = {from = from + 1, to = from + 1, text = button .. comma}
        else
            info.actions = {{id = RENAME_ACTION, title = 'Переименовать', icon = 'icon-pass', color = '#D2772C'}}
            if name then info.title = name end
            return writePayload(data)
        end
    end
    if name and info.title ~= name then
        local from, to = fieldSpan(payload, first, 'title')
        if from then edits[#edits + 1] = {from = from, to = to, text = encodeName(assert(json.encode(name)))} end
    end
    if #edits == 0 then return end
    table.sort(edits, function(a, b) return a.from > b.from end)
    for _, edit in ipairs(edits) do
        payload = payload:sub(1, edit.from - 1) .. edit.text .. payload:sub(edit.to)
    end
    return payload
end

local function replacementPacket(packet, text, compressed)
    local bs = raknetNewBitStream()
    local ok, err = pcall(writeEvent, bs, packet, text, compressed)
    if not ok then raknetDeleteBitStream(bs); return nil, err end
    return bs
end

local function fitPacket(packet, payload)
    local text = packet.prefix .. payload .. packet.suffix
    if #text > 65535 then return end
    local best, bestSize, minimumSize
    local modes = type(raknetBitStreamEncodeString) == 'function' and {false, true} or {false}
    for _, compressed in ipairs(modes) do
        local bs = replacementPacket(packet, text, compressed)
        if bs then
            local size = raknetBitStreamGetNumberOfBytesUsed(bs) + 1
            minimumSize = minimumSize and min(minimumSize, size) or size
            if size <= packet.size and (not bestSize or size < bestSize) then
                if best then raknetDeleteBitStream(best) end
                best, bestSize = bs, size
            else
                raknetDeleteBitStream(bs)
            end
        end
    end
    stats.have = packet.size
    stats.need = bestSize or minimumSize
    return best
end

local function deliver(bs, packet, payload)
    local replacement = fitPacket(packet, payload)
    if not replacement and packet.event == 'event.vehicleMenu.initializeVehicleList' then
        local assign, high = computeAssign(), 0
        for _, name in pairs(assign) do high = max(high, utf8Length(name)) end
        local low, bestPayload, bestLimit = 0, nil, nil
        while low <= high do
            local limit = floor((low + high) / 2)
            local shortened = patchChunk(packet.payload, assign, limit)
            local candidate = shortened and fitPacket(packet, shortened)
            if candidate then
                if replacement then raknetDeleteBitStream(replacement) end
                replacement, bestPayload, bestLimit = candidate, shortened, limit
                low = limit + 1
            else
                high = limit - 1
            end
        end
        if bestPayload then
            payload = bestPayload
            stats.trimmed = (stats.trimmed or 0) + 1
            stats.lastLimit = bestLimit
        end
    end
    if replacement then
        local size = raknetBitStreamGetNumberOfBytesUsed(replacement)
        raknetBitStreamSetWriteOffset(bs, 8)
        raknetBitStreamWriteBuffer(bs, raknetBitStreamGetDataPtr(replacement), size)
        raknetBitStreamResetReadPointer(bs)
        raknetDeleteBitStream(replacement)
        stats.applied = (stats.applied or 0) + 1
        if packet.event == 'event.vehicleMenu.initializeVehicleList' then stats.listApplied = (stats.listApplied or 0) + 1 end
        return
    end
    if packet.event == 'event.vehicleMenu.initializeVehicleInformation'
       and type(raknetEmulPacketReceiveBitStream) == 'function' then
        local text = packet.prefix .. payload .. packet.suffix
        if #text <= 65535 then
            replacement = replacementPacket(packet, text, type(raknetBitStreamEncodeString) == 'function')
            if replacement then
                replaying = true
                local ok, accepted = pcall(raknetEmulPacketReceiveBitStream, CEF_PACKET, replacement)
                replaying = false
                raknetDeleteBitStream(replacement)
                if ok and accepted ~= false then
                    stats.emulated = (stats.emulated or 0) + 1
                    return false
                end
            end
        end
    end
    stats.tooBig = stats.tooBig + 1
end
local function nameOfCurrent()
    if cur and cur.uid and cars[cur.uid] then return cars[cur.uid].name end
end

local function onReceive(id, bs)
    if id ~= CEF_PACKET or replaying then return end
    local packet = readEvent(bs)
    if not packet then return end

    local event, payload = packet.event, packet.payload
    if payload:match('^%s*%[%s*"vehicleMenu"%s*%]%s*$') then
        if event == 'cef.modals.showModal' then
            menuOpen = true
            if not pendingIdx or os.clock() - pendingAt > 5 then
                inDetail = false
                cur, listItems, assignRec = nil, {}, {}
            end
        elseif event == 'cef.modals.closeModal' then
            menuOpen, inDetail = false, false
            cur = nil
        end
        return
    end

    if event == 'event.vehicleMenu.initializeVehicleList' then
        parseItems(payload)
        local assign = computeAssign()
        if pendingIdx and listItems[pendingIdx] then selectVehicle(pendingIdx) end
        if dirty then saveConfig() end
        if enabled then
            local out = patchChunk(payload, assign)
            if out then return deliver(bs, packet, out) end
        end
    elseif event == 'event.vehicleMenu.initializeVehicleInformation' then
        menuOpen, inDetail = true, true
        if pendingIdx and listItems[pendingIdx] then selectVehicle(pendingIdx) end
        local out = patchDetail(payload, enabled and nameOfCurrent())
        if out then return deliver(bs, packet, out) end
    end
end
selectVehicle = function(idx)
    local item = listItems[idx]
    if not item then
        cur, inDetail = nil, true
        return
    end
    inDetail = true
    cur = { idx = idx, item = item, raw = item.raw, title = item.title, uid = assignRec[idx] }
end

local function onSend(id, bs)
    if id ~= CEF_PACKET then return end
    local ok, action = pcall(function()
        raknetBitStreamResetReadPointer(bs)
        local size = raknetBitStreamGetNumberOfBytesUsed(bs)
        if size < 8 then return end
        if raknetBitStreamReadInt8(bs) % 256 ~= CEF_PACKET
           or raknetBitStreamReadInt8(bs) % 256 ~= CEF_ACTION then return end
        local len = raknetBitStreamReadInt16(bs) % 65536
        if len == 0 or len + 8 > size then return end
        return raknetBitStreamReadString(bs, len)
    end)
    pcall(raknetBitStreamResetReadPointer, bs)
    if not ok then error(action) end
    if type(action) ~= 'string' then return end
    if action == 'vehicleMenu.loadList' then
        stats.listRequests = (stats.listRequests or 0) + 1
        return
    end
    if action:find(RENAME_ACTION, 1, true) then
        if inDetail and not editor.active then editor.requested = true end
        return false
    end
    local idx = action:match('^vehicleMenu%.loadVehicleInfo|(%d+)$')
    if idx then
        pendingIdx, pendingAt = tonumber(idx), os.clock()
        menuOpen = true
        selectVehicle(pendingIdx)
    elseif action == 'vehicleMenu.backToList' or action == 'vehicleMenu.close' then
        pendingIdx = nil
        cur, inDetail = nil, false
    end
end
local function guarded(fn)
    return function(...)
        local ok, res = pcall(fn, ...)
        if ok then return res end
        stats.lastErr = tostring(res)
    end
end

onReceive, onSend = guarded(onReceive), guarded(onSend)

if not pcall(addEventHandler, 'onReceivePacket', onReceive) then
    onReceivePacket = onReceive
end
if not pcall(addEventHandler, 'onSendPacket', onSend) then
    onSendPacket = onSend
end

local function sendSelect(idx)
    local bs = raknetNewBitStream()
    local action = ('vehicleMenu.loadVehicleInfo|%d'):format(idx)
    raknetBitStreamWriteInt8(bs, CEF_PACKET)
    raknetBitStreamWriteInt8(bs, CEF_ACTION)
    raknetBitStreamWriteInt16(bs, #action)
    raknetBitStreamWriteString(bs, action)
    raknetBitStreamWriteInt32(bs, 0)
    if raknetSendBitStreamEx then
        raknetSendBitStreamEx(bs, 1, 7, 0)
    else
        raknetSendBitStream(bs)
    end
    raknetDeleteBitStream(bs)
end

local function refreshDetail()
    if not cur or not inDetail then return end
    local ok = pcall(sendSelect, cur.idx)
    if not ok then msg('Откройте машину заново, чтобы увидеть новое название') end
end

local function applyName(name)
    if not cur then return end
    local entered = clean(toUtf8(name or ''))
    name = latinName(entered)
    if entered ~= '' and name == '' then
        msg('Введите латинские буквы или цифры. Русские буквы переводятся в транслит.')
        return
    end
    local item = cur.item
    if name == '' then
        if cur.uid then cars[cur.uid] = nil end
        assignRec[cur.idx] = nil
        cur.uid = nil
    elseif item and item.sys then
        local uid = cur.uid
        if not uid then
            for k, rec in pairs(cars) do
                if rec.sys == item.sys and rec.idx == item.idx and rec.title == item.title then
                    uid = k
                    break
                end
            end
        end
        uid = uid or nextUid()
        local prev = cars[uid]
        local loaded = item.status == 'loaded'
        cars[uid] = {
            name = name,
            sys = item.sys,
            idx = item.idx,
            title = item.title,
            rating = loaded and item.rating or (prev and prev.rating) or item.rating,
            rating0 = (not loaded) and item.rating or (prev and prev.rating0) or item.rating,
            hint = loaded and item.dbId or nil,
        }
        assignRec[item.idx] = uid
        cur.uid = uid
    else
        msg('Не удалось определить машину. Закройте меню и откройте его заново')
        return
    end
    if not saveConfig() then return end
    refreshDetail()
    msg(name == '' and 'Имя сброшено' or ('Сохранено: ' .. name))
end

local function requestRename()
    if not menuOpen or not inDetail or not cur then
        msg('Откройте меню транспорта и выберите машину')
        return
    end
    if not editor.active then editor.requested = true end
end

local function restoreVehicleMenu(vehicle)
    cur, menuOpen, inDetail = vehicle, true, true
    emitLocalCef('cef.modals.showModal', '["vehicleMenu"]')
    emitLocalCef('cef.toggleServerCursor', '[true,true]')
    refreshDetail()
end

local function processEditor()
    if editor.requested then
        editor.requested = false
        if editor.active or not menuOpen or not inDetail then return end
        if not cur then
            msg('Машина ещё не определена. Вернитесь в список транспорта и выберите её заново.')
            return
        end
        if type(sampShowDialog) ~= 'function' then error('В загрузчике нет sampShowDialog') end
        editor.vehicle, editor.active = cur, true
        emitLocalCef('cef.modals.closeModal', '["vehicleMenu"]')
        emitLocalCef('cef.toggleServerCursor', '[false,true]')
        wait(150)
        sampShowDialog(RENAME_DIALOG, u8:decode('Название машины'),
            u8:decode('Русские буквы заменяются латиницей. Пустая строка сбросит имя.'),
            u8:decode('Сохранить'), u8:decode('Отмена'), 1)
        if type(sampSetCurrentDialogEditboxText) == 'function' then
            sampSetCurrentDialogEditboxText(u8:decode(nameOfCurrent() or ''))
        end
        return
    end
    local response = editor.response
    if not response then return end
    editor.response = nil
    local vehicle = editor.vehicle
    editor.active, editor.vehicle = false, nil
    if not vehicle then return end
    cur, inDetail = vehicle, false
    if response.button == 1 then applyName(response.name) end
    restoreVehicleMenu(vehicle)
end

function sampev.onSendDialogResponse(dialogId, button, listboxId, text)
    if dialogId ~= RENAME_DIALOG or not editor.active then return end
    editor.response = {button = button, name = text or ''}
    return false
end
function main()
    while not isSampAvailable() do wait(100) end
    loadConfig()

    sampRegisterChatCommand('vname', function(arg)
        arg = arg or ''
        if not (menuOpen and inDetail and cur) then
            msg('Откройте меню транспорта и выберите машину')
            return
        end
        if arg:match('^%s*$') then
            requestRename()
        elseif arg:match('^%s*reset%s*$') then
            applyName('')
        else
            applyName(arg)
        end
    end)

    sampRegisterChatCommand('vrdiag', function()
        local saved, listed, matched = 0, 0, 0
        for _ in pairs(cars) do saved = saved + 1 end
        for _ in pairs(listItems) do listed = listed + 1 end
        for _, uid in pairs(assignRec) do if cars[uid] then matched = matched + 1 end end
        msg(('3.1-translit | имён: %d | машин: %d | пакетов: %d | совпало: %d | пакетов списка изменено: %d')
            :format(saved, listed, stats.listPackets or 0, matched, stats.listApplied or 0))
        msg(('Применено пакетов: %d | сжатая карточка: %d | подписи сокращены: %d | размер: %s/%s байт')
            :format(stats.applied or 0, stats.emulated or 0, stats.trimmed or 0, tostring(stats.need or '-'), tostring(stats.have or '-')))
        if stats.lastErr then msg(stats.lastErr) end
    end)

    sampRegisterChatCommand('vrt', function()
        enabled = not enabled
        msg('Подмена названий: ' .. (enabled and 'вкл' or 'выкл'))
    end)

    msg('Версия 3.1-translit загружена. В меню транспорта нажмите «Переименовать» или /vname {73B8FF}By {FF7A7A}Edward')
    while true do
        wait(100)
        local ok, err = pcall(processEditor)
        if not ok then
            stats.lastErr = tostring(err)
            local vehicle = editor.vehicle
            editor.active, editor.vehicle, editor.response = false, nil, nil
            if vehicle then pcall(restoreVehicleMenu, vehicle) end
        end
        if dirty then saveConfig() end
        if stats.lastErr and stats.lastErr ~= stats.toldErr then
            stats.toldErr = stats.lastErr
            pcall(msg, 'Ошибка: ' .. stats.lastErr:sub(1, 160))
        end
        if stats.tooBig > 0 and not stats.told then
            stats.told = true
            msg('Название не поместилось в пакет и не будет показано. Попробуйте название короче')
        end
    end
end