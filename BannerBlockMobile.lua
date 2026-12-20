script_name('Banner Block Mobile')
script_author('Edward')
script_version('1.3')
local rak = require 'RakLua'
local close = {DonateBanner='donateBanner.close', RewardBanner='rewardBanner.close'}
local phase, started
local path = getWorkingDirectory()..'/config/BannerBlockMobile.cfg'
local enabled = true
do
    local f = io.open(path,'r')
    if f then
        enabled = f:read('*l') ~= '0'
        f:close()
    end
end

local function say(text)
    sampAddChatMessage('{FF0000}| {FFFFFF}Banner Block '..text..' {FF0000}By {00FFFF}Edward',-1)
end

local function toggle()
    local tmp = path..'.tmp'
    local f = io.open(tmp,'w')
    if f then
        local written = f:write(enabled and '0' or '1')
        if f:close() and written and os.rename(tmp,path) then
            enabled = not enabled
            phase = nil
            say(enabled and 'Блокировка включена. Баннеры скрыты' or 'Блокировка отключена. Баннеры видны')
            return
        end
        os.remove(tmp)
    end
    say('Не удалось сохранить настройку')
end

local function readEvent(bs, size)
    raknetBitStreamResetReadPointer(bs)
    if raknetBitStreamReadInt8(bs)%256 ~= 220 or raknetBitStreamReadInt8(bs) ~= 17 then return end
    raknetBitStreamIgnoreBits(bs,32)
    local n = raknetBitStreamReadInt16(bs)%65536
    local enc = raknetBitStreamReadInt8(bs)
    if n < 1 or n > 16384 then return end
    if enc == 0 and n <= size-9 then return raknetBitStreamReadString(bs,n) end
    if enc == 1 and (phase or n <= 128) then return raknetBitStreamDecodeString(bs,n+1) end
end

local function sendClose(cmd)
    local out = raknetNewBitStream()
    local ok, result = pcall(function()
        raknetBitStreamWriteInt8(out,220)
        raknetBitStreamWriteInt8(out,18)
        raknetBitStreamWriteInt16(out,#cmd)
        raknetBitStreamWriteString(out,cmd)
        raknetBitStreamWriteInt32(out,0)
        return raknetSendBitStream(out)
    end)
    raknetDeleteBitStream(out)
    return ok and result ~= false
end

local function receive(id,bs)
    if not enabled or id ~= 220 then return end
    local size = raknetBitStreamGetNumberOfBytesUsed(bs)
    if size < 10 then return end
    if phase and os.difftime(os.time(),started) >= 2 then phase=nil end
    local offset = raknetBitStreamGetReadOffset(bs)
    local ok,s = pcall(readEvent,bs,size)
    raknetBitStreamSetReadOffset(bs,offset)
    if not ok or type(s) ~= 'string' then return end
    local event = s:match([=[^%s*window%.executeEvent%(['"]([^'"]+)['"]]=])
    if event == 'event.setActiveView' then
        phase=nil
        local view = s:match([=[,%s*['"`]%s*%[%s*["'](%w+)["']%s*%]%s*['"`]%s*%);?%s*$]=])
        if close[view] and sendClose(close[view]) then
            phase,started='cursor',os.time()
            return false
        end
    elseif event and (event:match('^event%.donateBanner%.initialize') or event:match('^event%.rewardBanner%.initialize')) then
        if phase then phase='data'; return false end
    elseif phase == 'cursor' and s == "window.executeEvent('cef.toggleServerCursor', `[true,true]`);" then
        phase='hud'
        return false
    elseif phase == 'hud' and s == "window.executeEvent('cef.hud.updateVisibleComponents', JSON.stringify([[]]));" then
        phase='data'
        return false
    elseif event then
        phase=nil
    end
end

rak.registerHandler(RakLuaEvents.INCOMING_PACKET,receive)
function main()
    repeat wait(100) until isSampAvailable()
    sampRegisterChatCommand('banner',toggle)
    if not enabled then
        say('загружен. Баннеры видны. {C0C0C0}Активация /banner')
    end
    wait(-1)
end

