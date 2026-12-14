script_name('Edward Climate Mobile')
script_author('Edward')
script_version('1.2')
script_description('Edward Climate: persistent local weather and time for NeoMLoader')

require 'lib.moonloader'
pcall(require,'RakLua')
local okEvents,se=pcall(require,'samp.events')
if not okEvents then se=require 'lib.samp.events' end
local ini = require 'inicfg'
local encoding = require 'encoding'
encoding.default = 'CP1251'
local u8 = encoding.UTF8

local CONFIG = 'EdwardClimate_mobile'
local sourceConfig=CONFIG
if type(getWorkingDirectory)=='function' and type(doesFileExist)=='function' then
    local dir=getWorkingDirectory()..'/config/'
    if not doesFileExist(dir..CONFIG..'.ini') and doesFileExist(dir..'Climate_mobile.ini') then
        sourceConfig='Climate_mobile'
    end
end
local cfg = ini.load({time={value=12,lock=true},weather={value=1,lock=true}},sourceConfig)
cfg = type(cfg)=='table' and cfg or {}
cfg.time = type(cfg.time)=='table' and cfg.time or {value=12,lock=true}
cfg.weather = type(cfg.weather)=='table' and cfg.weather or {value=1,lock=true}
local function validNumber(value,maximum)
    local n=tonumber(value)
    return n and n==n and n>=0 and n<=maximum and n==math.floor(n) and n or nil
end
cfg.time.value=validNumber(cfg.time.value,23) or 12
cfg.weather.value=validNumber(cfg.weather.value,45) or 1
cfg.time.lock=cfg.time.lock==true
cfg.weather.lock=cfg.weather.lock==true

-- Server values are captured from real RPCs, without accessing game memory.
local actual={time=nil,weather=nil}
local applying=false
local refresh=true
local interior=0
local function msg(text)sampAddChatMessage('{FF0000}| {FFFFFF}Edward Climate '..u8:decode(text)..' {FF0000}By {00FFFF}Edward',-1)end
local function save()
    if not ini.save(cfg,CONFIG) then msg('Не удалось сохранить {C0C0C0}config/EdwardClimate_mobile.ini');return false end
    return true
end
local function emul(id,value)
    if value==nil then return end
    local bs=raknetNewBitStream()
    raknetBitStreamWriteInt8(bs,value)
    applying=true
    local ok,err=pcall(raknetEmulRpcReceiveBitStream,id,bs)
    applying=false
    raknetDeleteBitStream(bs)
    if not ok then error(err)end
end
function isPlayerInWorld(id)
    local ip,port=sampGetCurrentServerAddress()
    if ('%s:%s'):format(tostring(ip),tostring(port))=='80.66.82.147:7777' then return id==20 end
    return id==0
end
local function applyTime()
    if cfg.time.lock then emul(94,isPlayerInWorld(interior) and cfg.time.value or actual.time)end
end
local function applyWeather()
    if cfg.weather.lock then emul(152,isPlayerInWorld(interior) and cfg.weather.value or actual.weather)end
end
-- Never cancel the initial server sync. Cancelling SetPlayerTime on spawn
-- triggers repeated stats requests. Reapply local overrides outside the RPC.
function se.onSetWeather(id)
    if applying then return end
    actual.weather=id
    if cfg.weather.lock then refresh=true end
end
function se.onSetPlayerTime(hour,minute)
    if applying then return end
    actual.time=hour
    if cfg.time.lock then refresh=true end
end
function se.onSetWorldTime(hour)
    if applying then return end
    actual.time=hour
    if cfg.time.lock then refresh=true end
end
function se.onConnectionClosed()actual={time=nil,weather=nil}end
function se.onConnectionLost()actual={time=nil,weather=nil}end
function se.onSetInterior(id)
    interior=id
    refresh=true
end
function setWorldTime(input)
    if tostring(input):lower():match('^%s*off%s*$')then
        cfg.time.lock=false
        emul(94,actual.time)
        save();msg(actual.time and 'Время сервера восстановлено.' or 'Фиксация времени выключена. Ожидаю время сервера.');return
    end
    local n=validNumber(input,23)
    if not n then msg('Использование {C0C0C0}/st [0–23 или off]');return end
    cfg.time.value,cfg.time.lock=n,true
    applyTime();save();msg(('Время {C0C0C0}%02d:00 {FFFFFF}зафиксировано.'):format(n))
end
function setWorldWeather(input)
    if tostring(input):lower():match('^%s*off%s*$')then
        cfg.weather.lock=false
        emul(152,actual.weather)
        save();msg(actual.weather and 'Погода сервера восстановлена.' or 'Фиксация погоды выключена. Ожидаю погоду сервера.');return
    end
    local n=validNumber(input,45)
    if not n then msg('Использование {C0C0C0}/sw [0–45 или off]');return end
    cfg.weather.value,cfg.weather.lock=n,true
    applyWeather();save();msg(('Погода {C0C0C0}%d {FFFFFF}зафиксирована.'):format(n))
end
function toggleFreezeTime()
    cfg.time.lock=not cfg.time.lock
    if cfg.time.lock then applyTime()else emul(94,actual.time)end
    save();msg(cfg.time.lock and 'Фиксация времени включена.' or 'Фиксация времени выключена.')
end
function toggleFreezeWeather()
    cfg.weather.lock=not cfg.weather.lock
    if cfg.weather.lock then applyWeather()else emul(152,actual.weather)end
    save();msg(cfg.weather.lock and 'Фиксация погоды включена.' or 'Фиксация погоды выключена.')
end
function main()
    repeat wait(100)until isSampAvailable()
    for _,name in ipairs({'getGameTimer','raknetNewBitStream','raknetBitStreamWriteInt8','raknetEmulRpcReceiveBitStream','raknetDeleteBitStream'})do
        if type(_G[name])~='function' then
            msg('Не хватает функции загрузчика {C0C0C0}'..name)
            return
        end
    end
    if type(getActiveInterior)=='function' then interior=getActiveInterior()end
    sampRegisterChatCommand('st',setWorldTime)
    sampRegisterChatCommand('sw',setWorldWeather)
    sampRegisterChatCommand('bt',toggleFreezeTime)
    sampRegisterChatCommand('bw',toggleFreezeWeather)
    save()
    msg('Настройки загружены. {C0C0C0}/st — время, /sw — погода, off — сброс.')
    local last
    while true do
        local now=getGameTimer()
        if refresh or not last or now<last or now-last>=500 then
            refresh=false
            last=now
            if type(getActiveInterior)=='function' then interior=getActiveInterior()end
            applyTime()
            applyWeather()
        end
        wait(0)
    end
end
