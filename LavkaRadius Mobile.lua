script_name('Lavka Radius Mobile')
script_author('Edward')
script_version('1.7')

require 'lib.moonloader'
pcall(require, 'RakLua')
local imgui = require 'mimgui'
local encoding = require 'encoding'
local json = require 'dkjson'
local bit = require 'bit'
local ffi = require 'ffi'
local nativeFill,nativeLine
do
    local ok,a,b=pcall(function()return ffi.C.ImDrawList_AddConvexPolyFilled,ffi.C.ImDrawList_AddPolyline end)
    if ok then nativeFill,nativeLine=a,b end
end
local okEvents,sampev=pcall(require,'samp.events')
if not okEvents then okEvents,sampev=pcall(require,'lib.samp.events') end
local streamedObjects={}
local streamStats={created=0,destroyed=0}
local seenModels={}
local waitingStream=false
local geometryDirty=true
encoding.default = 'CP1251'
local u8 = encoding.UTF8

local active, cefCursor = false, false
local cefModals, cefView = {}, false
local diag = {objects=0,hits=0,coords=0,excluded=0,frames=0,projected=0,lastError=''}
local RADIUS, DEFAULT_OFFSET, UPDATE_INTERVAL = 5.0, 1.5, 0.5
local COL_FILL_NORMAL, COL_FILL_INSIDE = 0x2DFF8000, 0x2D0000FF
local COL_BORDER = 0xFFFFFFFF
local FADE_START, FADE_END, ALPHA_MIN = RADIUS * 2, RADIUS * 8, 0.07
local lavkas, cachedBuiltZones, cachedScreenZones = {}, {}, {}
local frozenZ, groundReady = 0, false
local overlayAlpha, lastFrameTime, lastUpdate = 0, 0, 0
local buildAllZones

local function msg(text)
    sampAddChatMessage('{FF8000}[LavkaRadius] {FFFFFF}' .. u8:decode(text), -1)
end
local function nowSeconds()
    return type(getGameTimer) == 'function' and getGameTimer() / 1000 or os.clock()
end
local function pedHandle()
    local p=rawget(_G,'PLAYER_PED') or rawget(_G,'playerPed')
    if p and p~=0 and p~=-1 then return p end
    if type(getPlayerChar)=='function' then
        local h=rawget(_G,'PLAYER_HANDLE') or 0
        local ok,c=pcall(getPlayerChar,h)
        if ok and c and c~=0 and c~=-1 then return c end
    end
    if type(sampGetPlayerIdByCharHandle)=='function' then return nil end
    return p
end
local function validPed()
    local ped = pedHandle()
    if not ped or ped == 0 or ped == -1 then return false end
    if type(doesCharExist) == 'function' then return doesCharExist(ped) end
    return true
end
local function resetWorld()
    lavkas, cachedBuiltZones, cachedScreenZones = {}, {}, {}
    overlayAlpha, groundReady = 0, false
    geometryDirty=true
end
local function setActive(value, reason)
    active = value
    if value then cefModals,cefView={},false end
    resetWorld()
    lastUpdate, lastFrameTime = -100, nowSeconds()
    msg(value and 'Включён. Радиус лавок: 5 метров.' or (reason or 'Выключён.'))
end
local function dist2d_sq(x1, y1, x2, y2)
    return (x1-x2)^2 + (y1-y2)^2
end
local LAVKA_MODELS = {
    [5894]  = { angle = -90              },
    [1342]  = { angle = 0                },
    [15187] = { angle = 0                }, -- Market stall shown in the mobile screenshot.
    [16656] = { angle = 90               },
    [6494]  = { angle = -90, offset = 1.2 },
    [6495]  = { angle = -90, offset = 1.2 },
    [6493]  = { angle = -90, offset = 1.2 },
    [6492]  = { angle = -90, offset = 1.2 },
    [4379]  = { angle = 0                },
    [4381]  = { angle = 0                },
    [6069]  = { angle = 0                },
    [5856]  = { angle = -90              },
    [1108]  = { angle = -90              },
    [1107]  = { angle = -90              },
    [1796]  = { angle = -90              },
    [17712] = { angle = 90               },
	[14140] = { angle = 90               },
	
}


-- Standard SA-MP dialog 8 is rendered by the game's CEF skin.
-- Test both server CP1251 and UTF-8; the visual caption may be uppercased.
local shopNameTitles={}
for _,title in ipairs({'Название лавки','НАЗВАНИЕ ЛАВКИ','название лавки'})do
    shopNameTitles[#shopNameTitles+1]=title
    shopNameTitles[#shopNameTitles+1]=u8:decode(title)
end
local shopNameBody='Введите желаемое название Вашей лавки'
local shopNameBodyCp=u8:decode(shopNameBody)
local function isShopNameDialog(id,title,text)
    title=tostring(title or ''):gsub('{%x%x%x%x%x%x}',''):gsub('%s+',' ')
    for _,expected in ipairs(shopNameTitles)do
        if title:find(expected,1,true) then return true end
    end
    if id==8 then
        text=tostring(text or ''):gsub('{%x%x%x%x%x%x}',''):gsub('%s+',' ')
        return text:find(shopNameBody,1,true)~=nil or text:find(shopNameBodyCp,1,true)~=nil
    end
    return false
end
-- Keep server object positions even if the Android object enumeration is unavailable.
-- These callbacks observe the normal stream; they do not change or block RPCs.
if okEvents then
    function sampev.onShowDialog(id,style,title,button1,button2,text)
        if active and isShopNameDialog(id,title,text) then
            waitingStream=false
            setActive(false,'Выключён: открыто название установленной лавки.')
        end
        -- Observe only: leave the dialog and Central Market's response intact.
    end
    function sampev.onCreateObject(id,data)
        streamStats.created=streamStats.created+1
        if streamedObjects[id] then geometryDirty=true end
        streamedObjects[id]=nil
        if type(data)=='table' and data.modelId and data.position then
            seenModels[id]={model=data.modelId,x=data.position.x,y=data.position.y,z=data.position.z,heading=data.rotation and data.rotation.z or 0}
        end
        if type(data)~='table' or not LAVKA_MODELS[data.modelId] then return end
        local function attached(v) return v~=nil and v~=-1 and v~=65535 end
        if attached(data.attachToVehicleId) or attached(data.attachToObjectId) then return end
        local pos,rot=data.position,data.rotation
        if pos and type(pos.x)=='number' and type(pos.y)=='number' and type(pos.z)=='number' then
            geometryDirty=true
            streamedObjects[id]={model=data.modelId,x=pos.x,y=pos.y,z=pos.z,heading=rot and rot.z or 0}
        end
    end
    function sampev.onDestroyObject(id) seenModels[id]=nil;streamStats.destroyed=streamStats.destroyed+1;if streamedObjects[id] then geometryDirty=true;streamedObjects[id]=nil end end
    function sampev.onSetObjectPosition(id,pos)
        local o=streamedObjects[id]
        if o and (o.x~=pos.x or o.y~=pos.y or o.z~=pos.z) then o.x,o.y,o.z=pos.x,pos.y,pos.z;geometryDirty=true end
    end
    function sampev.onSetObjectRotation(id,rot)
        local o=streamedObjects[id]
        if o and o.heading~=rot.z then o.heading=rot.z;geometryDirty=true end
    end
    function sampev.onAttachObjectToPlayer(id) if streamedObjects[id] then streamedObjects[id]=nil;geometryDirty=true end end
    function sampev.onMoveObject(id) if streamedObjects[id] then streamedObjects[id]=nil;geometryDirty=true end end
    function sampev.onConnectionClosed() streamedObjects={};geometryDirty=true end
    function sampev.onConnectionLost() streamedObjects={};geometryDirty=true end
    function sampev.onInitGame() streamedObjects={};geometryDirty=true end
end
local function pointInConvexPoly(px, py, poly)
    local n = #poly
    if n < 3 then return false end
    for i = 1, n do
        local a = poly[i]
        local b = poly[(i % n) + 1]
        local ex, ey = b[1]-a[1], b[2]-a[2]
        local fx, fy = px-a[1],   py-a[2]
        if ex*fy - ey*fx < -1e-6 then return false end
    end
    return true
end

local function getPlayerInsideLav()
    local px, py = getCharCoordinates(pedHandle())
    for _, entry in ipairs(cachedBuiltZones) do
        if dist2d_sq(px,py,entry.lav.cx,entry.lav.cy)<=25.12 and #entry.zone >= 3 and pointInConvexPoly(px, py, entry.zone) then
            return entry.lav
        end
    end
    return nil
end

local function clipByHalfplane(poly, lpx, lpy, nx, ny)
    if #poly == 0 then return poly end
    local result = {}

    local function inside(x, y)
        return (x-lpx)*nx + (y-lpy)*ny >= -1e-6
    end

    local function intersect(x1,y1, x2,y2)
        local dx, dy = x2-x1, y2-y1
        local denom = dx*nx + dy*ny
        if math.abs(denom) < 1e-10 then return x1, y1 end
        local t = ((lpx-x1)*nx + (lpy-y1)*ny) / denom
        return x1+t*dx, y1+t*dy
    end

    local n = #poly
    for i = 1, n do
        local cur  = poly[i]
        local next = poly[(i % n) + 1]
        local ci = inside(cur[1],  cur[2])
        local ni = inside(next[1], next[2])
        if ci then
            table.insert(result, cur)
            if not ni then
                local ix, iy = intersect(cur[1],cur[2], next[1],next[2])
                table.insert(result, {ix, iy})
            end
        elseif ni then
            local ix, iy = intersect(cur[1],cur[2], next[1],next[2])
            table.insert(result, {ix, iy})
        end
    end
    return result
end

-- The same 48 tangent half-planes as v1.3, constructed once instead of per stall.
local CIRCLE_SEGS=48
local OUTER_RADIUS=RADIUS/math.cos(math.pi/CIRCLE_SEGS)
local circle={}
for i=0,CIRCLE_SEGS-1 do
    local a=i*2*math.pi/CIRCLE_SEGS
    circle[#circle+1]={math.cos(a)*OUTER_RADIUS,math.sin(a)*OUTER_RADIUS}
end
local NEIGHBOR_SQ=(2*OUTER_RADIUS)^2
local function buildVoronoiZone(lav)
    local cx,cy=lav.cx,lav.cy
    local poly={}
    for i,p in ipairs(circle)do poly[i]={cx+p[1],cy+p[2]}end
    for _,other in ipairs(lavkas)do
        if other~=lav then
            local dx,dy=cx-other.cx,cy-other.cy
            local ds=dx*dx+dy*dy
            -- A farther bisector cannot cut any point in this radius.
            if ds>0.000001 and ds<=NEIGHBOR_SQ then
                local length=math.sqrt(ds)
                poly=clipByHalfplane(poly,(cx+other.cx)/2,(cy+other.cy)/2,dx/length,dy/length)
                if #poly==0 then return poly end
            end
        end
    end
    return poly
end
buildAllZones = function()
    cachedBuiltZones = {}
    diag.builds=(diag.builds or 0)+1
    for _, lav in ipairs(lavkas) do
        local zone = buildVoronoiZone(lav)
        table.insert(cachedBuiltZones, { lav = lav, zone = zone })
    end
end


local function updateLavkas()
    if not validPed() then resetWorld();return end
    if not geometryDirty then return end
    local nextLavkas={}
    -- Proven by LavkaProbe: the RPC contains the real model, position and rotation.
    -- No 3D-text lookup and no native object handles are needed.
    for id,o in pairs(streamedObjects) do
        local cfg=LAVKA_MODELS[o.model]
        if cfg then
            local heading=math.rad(o.heading+cfg.angle)
            local offset=cfg.offset or DEFAULT_OFFSET
            nextLavkas[#nextLavkas+1]={id=id,model=o.model,x=o.x,y=o.y,z=o.z,
                cx=o.x+math.cos(heading)*offset,cy=o.y+math.sin(heading)*offset}
        end
    end
    table.sort(nextLavkas,function(a,b)return a.id<b.id end)
    lavkas,cachedScreenZones=nextLavkas,{}
    diag.objects,diag.hits,diag.coords,diag.excluded=#lavkas,#lavkas,#lavkas,0
    diag.native,diag.samp,diag.rpc=0,0,#lavkas
    buildAllZones()
    geometryDirty=false
    if waitingStream and #lavkas>0 then
        waitingStream=false
        msg(('Объекты лавок получены: %d. Зоны включены.'):format(#lavkas))
    end
end
local function applyAlpha(color, alpha)
    local a = bit.band(bit.rshift(color,24),255)
    return bit.bor(bit.band(color,0xFFFFFF),bit.lshift(math.floor(a*alpha),24))
end
local function calcFadeAlpha(dist)
    if dist <= FADE_START then return 1 end
    if dist >= FADE_END then return ALPHA_MIN end
    local t = (dist-FADE_START)/(FADE_END-FADE_START)
    return 1-t*t*(3-2*t)*(1-ALPHA_MIN)
end
local function project(x,y,z)
    if type(convert3DCoordsToScreenEx) == 'function' then
        local ok,a,b,c,d=pcall(convert3DCoordsToScreenEx,x,y,z)
        if ok then
            local sx,sy,depth,visible
            if type(a)=='boolean' then visible,sx,sy,depth=a,b,c,d
            else sx,sy,depth=a,b,c end
            if type(sx)=='number' and type(sy)=='number'
                and ((type(depth)=='number' and depth>0.0001) or (depth==nil and visible~=false)) then return sx,sy end
            if type(depth)=='number' and depth<=0 then return end
        end
    end
    if type(convert3DCoordsToScreen)=='function' then
        local ok,a,b,c=pcall(convert3DCoordsToScreen,x,y,z)
        if ok then
            if type(a)=='boolean' then
                if a and type(b)=='number' and type(c)=='number' then return b,c end
            elseif type(a)=='number' and type(b)=='number' then return a,b end
        end
    end
end
local function cameraPlane()
    if type(getActiveCameraCoordinates)~='function' or type(getActiveCameraPointAt)~='function' then return end
    local cx,cy,cz=getActiveCameraCoordinates()
    local tx,ty,tz=getActiveCameraPointAt()
    local fx,fy,fz=tx-cx,ty-cy,tz-cz
    local length=math.sqrt(fx*fx+fy*fy+fz*fz)
    if length<0.0001 then return end
    fx,fy,fz=fx/length,fy/length,fz/length
    local horizontal=fx*fx+fy*fy
    local offset=0.15-(frozenZ-cz)*fz
    if horizontal<1e-8 then return {empty=offset>0} end
    return {x=cx+offset*fx/horizontal,y=cy+offset*fy/horizontal,nx=fx,ny=fy,
        extent=OUTER_RADIUS*math.sqrt(horizontal)}
end
local function clipToCamera(entry,plane)
    if not plane then return entry.zone end
    if plane.empty~=nil then return not plane.empty and entry.zone or nil end
    local side=(entry.lav.cx-plane.x)*plane.nx+(entry.lav.cy-plane.y)*plane.ny
    if side>=plane.extent then return entry.zone end
    if side < -plane.extent-1e-6 then return end
    return clipByHalfplane(entry.zone,plane.x,plane.y,plane.nx,plane.ny)
end
local function putPoint(points,n,x,y)
    local p=points[n]
    if not p then p={};points[n]=p end
    p[1],p[2]=x,y
end
local function screenClip(points,count,axis,bound,direction,out)
    if count==0 then return 0 end
    local n=0
    local a=points[count]
    local av=(a[axis]-bound)*direction
    for i=1,count do
        local b=points[i]
        local bv=(b[axis]-bound)*direction
        if (av>=0)~=(bv>=0) then
            local t=av/(av-bv)
            n=n+1;putPoint(out,n,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t)
        end
        if bv>=0 then n=n+1;putPoint(out,n,b[1],b[2])end
        a,av=b,bv
    end
    return n
end
local function rebuildScreenZones()
    local sw,sh=getScreenResolution()
    local plane=cameraPlane() -- Read camera coordinates once per frame, not per stall.
    local visible=0
    for _,entry in ipairs(cachedBuiltZones) do
        local world=clipToCamera(entry,plane)
        if world and #world>=3 then
            local points=entry.projected
            if not points then points={};entry.projected=points;entry.clipA={};entry.clipB={} end
            local count,complete=0,true
            local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
            for _,pt in ipairs(world) do
                local sx,sy=project(pt[1],pt[2],frozenZ)
                if not sx or sx~=sx or sy~=sy or math.abs(sx)>1e6 or math.abs(sy)>1e6 then complete=false;break end
                count=count+1;putPoint(points,count,sx,sy)
                if sx<minX then minX=sx end;if sx>maxX then maxX=sx end
                if sy<minY then minY=sy end;if sy>maxY then maxY=sy end
            end
            if complete and count>=3 and maxX>=-8 and minX<=sw+8 and maxY>=-8 and minY<=sh+8 then
                local out=entry.clipA
                if minX < -8 then count=screenClip(points,count,1,-8,1,out);points,out=out,entry.clipB end
                if maxX > sw+8 then count=screenClip(points,count,1,sw+8,-1,out);points,out=out,points==entry.clipA and entry.clipA or entry.clipB end
                if minY < -8 then count=screenClip(points,count,2,-8,1,out);points,out=out,points==entry.clipA and entry.clipA or entry.clipB end
                if maxY > sh+8 then count=screenClip(points,count,2,sh+8,-1,out);points=out end
                if count>=3 then
                    if nativeFill then
                        if not entry.capacity or entry.capacity<count then
                            entry.capacity=count+8
                            entry.buffer=ffi.new('ImVec2[?]',entry.capacity)
                        end
                        for i=1,count do entry.buffer[i-1].x,entry.buffer[i-1].y=points[i][1],points[i][2]end
                    else
                        if not entry.points then entry.points={}end
                        for i=1,count do
                            local p=entry.points[i]
                            if not p then p=imgui.ImVec2(0,0);entry.points[i]=p end
                            p.x,p.y=points[i][1],points[i][2]
                        end
                    end
                    entry.count=count
                    visible=visible+1;cachedScreenZones[visible]=entry
                end
            end
        end
    end
    for i=visible+1,#cachedScreenZones do cachedScreenZones[i]=nil end
end
local font, glyphRanges, fontConfig
local russianFont=false
local function screenScale()
    local sw,sh=getScreenResolution()
    return math.max(0.65, math.min(2, math.min(sw/1920,sh/1080)))
end
imgui.OnInitialize(function()
    local atlasIO=imgui.GetIO()
    glyphRanges=atlasIO.Fonts:GetGlyphRangesCyrillic()
    fontConfig=imgui.ImFontConfig()
    for _,path in ipairs({getWorkingDirectory()..'/lib/mimgui/trebucbd.ttf','/system/fonts/Roboto-Regular.ttf'}) do
        local f=io.open(path,'rb')
        if f then
            f:close()
            font=atlasIO.Fonts:AddFontFromFileTTF(path,24*screenScale(),fontConfig,glyphRanges)
            if font then russianFont=true; break end
        end
    end
end)
local function imColor(r,g,b,a)
    return bit.bor(bit.lshift(a,24),bit.lshift(b,16),bit.lshift(g,8),r)
end
local function drawPlacementOverlay(dl,sw,sh,inside,alpha)
    if alpha<=0.01 then return end
    local scale=screenScale()
    local w,h=math.min(sw-24*scale,560*scale),92*scale
    local x,y=(sw-w)/2,math.max(12*scale,sh*0.17)
    local r,g,b=40,255,100
    if inside then r,g,b=255,60,60 end
    local opacity=math.floor(alpha*230)
    dl:AddRectFilled(imgui.ImVec2(x,y),imgui.ImVec2(x+w,y+h),imColor(18,18,24,opacity),8*scale)
    dl:AddRect(imgui.ImVec2(x,y),imgui.ImVec2(x+w,y+h),imColor(r,g,b,opacity),8*scale,0,2*scale)
    local title,sub
    if russianFont then
        title=inside and 'Нельзя ставить лавку' or 'Можно ставить лавку'
        sub=inside and 'Вы в радиусе чужой лавки' or 'Место свободно для размещения'
    else
        title=inside and 'Cannot place a stall here' or 'You can place a stall here'
        sub=inside and 'Inside another stall radius' or 'This area is free'
    end
    if font then imgui.PushFont(font) end
    dl:AddText(imgui.ImVec2(x+20*scale,y+14*scale),imColor(r,g,b,math.floor(alpha*255)),title)
    dl:AddText(imgui.ImVec2(x+20*scale,y+51*scale),imColor(180,180,190,math.floor(alpha*255)),sub)
    if font then imgui.PopFont() end
end
local function uiBusyReason()
    -- CEF-состояния учитываем только при активном курсоре сервера: иначе залипший флаг блокирует отрисовку навсегда.
    if cefCursor and cefView then return 'cefView' end
    if cefCursor and next(cefModals) then return 'cefModal' end
    for _,name in ipairs({'sampIsDialogActive','sampIsChatInputActive'}) do
        if type(_G[name])=='function' then
            local ok,res=pcall(_G[name])
            if ok and res then return name end
        end
    end
    return nil
end
local function uiBusy() return uiBusyReason()~=nil end
local frame=imgui.OnFrame(function() return active and validPed() and not uiBusy() end,function(self)
    self.HideCursor, self.LockPlayer = true,false
    diag.frames=diag.frames+1
    local ped=pedHandle()
    local px,py,pz=getCharCoordinates(ped)
    local grounded=true
    if type(getCharVelocity)=='function' then
        local _,_,vz=getCharVelocity(ped)
        grounded=type(vz)~='number' or math.abs(vz)<0.05
    end
    if not groundReady or grounded then frozenZ,groundReady=pz-0.9,true end
    local now=nowSeconds()
    local dt=math.max(0,math.min(0.1,now-lastFrameTime))
    lastFrameTime=now
    rebuildScreenZones()
    diag.projected=#cachedScreenZones
    local inside=getPlayerInsideLav()
    local near=false
    for _,lav in ipairs(lavkas) do
        if dist2d_sq(px,py,lav.cx,lav.cy)<=FADE_END^2 then near=true;break end
    end
    overlayAlpha=math.max(0,math.min(1,overlayAlpha+(near and dt*3 or -dt*3)))
    local sw,sh=getScreenResolution()
    imgui.SetNextWindowPos(imgui.ImVec2(0,0))
    imgui.SetNextWindowSize(imgui.ImVec2(sw,sh))
    -- Transparent render window; NoInputs leaves touch controls to the game.
    imgui.Begin('##LavkaRadiusMobileOverlay',nil,bit.bor(197120,1,2,4,8,16,32,128,256,4096,8192))
    local dl=imgui.GetWindowDrawList()
    -- Edwardmod's mobile binding expects 1-based Lua point tables and integer flags.
    for _,zone in ipairs(cachedScreenZones) do
        local selected=zone.lav==inside
        local alpha=selected and 1 or calcFadeAlpha(math.sqrt(dist2d_sq(px,py,zone.lav.cx,zone.lav.cy)))
        zone.borderColor=applyAlpha(COL_BORDER,alpha)
        local color=applyAlpha(selected and COL_FILL_INSIDE or COL_FILL_NORMAL,alpha)
        if nativeFill then nativeFill(dl,zone.buffer,zone.count,color)
        else dl:AddConvexPolyFilled(zone.points,zone.count,color) end
    end
    local thickness=math.max(1.5,3.5*screenScale())
    for _,zone in ipairs(cachedScreenZones) do
        if nativeLine then nativeLine(dl,zone.buffer,zone.count,zone.borderColor,1,thickness)
        else dl:AddPolyline(zone.points,zone.count,zone.borderColor,1,thickness) end
    end
    local sw,sh=getScreenResolution()
    drawPlacementOverlay(dl,sw,sh,inside~=nil,overlayAlpha)
    imgui.End()
end)
frame.HideCursor,frame.LockPlayer=true,false

local function readCef(bs)
    local ok,text=pcall(function()
        raknetBitStreamResetReadPointer(bs)
        if raknetBitStreamReadInt8(bs)~=220 or raknetBitStreamReadInt8(bs)~=17 then return end
        raknetBitStreamIgnoreBits(bs,32)
        local len=raknetBitStreamReadInt16(bs)
        local encoded=raknetBitStreamReadInt8(bs)
        if len<=0 or len>65535 or (encoded~=0 and encoded~=1) then return end
        if encoded==1 then return raknetBitStreamDecodeString(bs,len+1) end
        return raknetBitStreamReadString(bs,len)
    end)
    pcall(raknetBitStreamResetReadPointer,bs)
    if ok then return text end
end
local function onPacket(id,bs)
    if id~=220 then return end
    local text=readCef(bs)
    if type(text)~='string' then return end
    if text:find('cef.toggleServerCursor',1,true) then
        local cursor=text:match('%[%s*(%a+)%s*,')
        if cursor=='true' or cursor=='false' then
            cefCursor=cursor=='true'
            if not cefCursor then cefModals,cefView={},false end
        end
    end
    local uiPayload=text:match('`(%[.*%])`') or text:match("'(%[.*%])'")
    local uiData=uiPayload and json.decode(uiPayload)
    if type(uiData)=='table' then
        if text:find('cef.modals.showModal',1,true) and type(uiData[1])=='string' then
            cefModals[uiData[1]]=true
        elseif text:find('cef.modals.closeModal',1,true) and type(uiData[1])=='string' then
            cefModals[uiData[1]]=nil
        elseif text:find('event.setActiveView',1,true) then
            cefView=type(uiData[1])=='string' and uiData[1]~='null' and uiData[1]~=''
        end
    end
    if active and text:find('cef.addNotification',1,true) then
        local data=text:match('JSON%.stringify%((%[.*%])%)')
            or text:match('`(%[.*%])`') or text:match("'(%[.*%])'")
        local notices=data and json.decode(data)
        if type(notices)=='table' then
            for _,notice in ipairs(notices) do
                -- Match the same installation notification as the PC version.
                if type(notice)=='table' and notice.type~='error'
                    and type(notice.description)=='string' and notice.description:find('ALT',1,true) then
                    setActive(false,'Выключён (лавка поставлена).')
                    break
                end
            end
        end
    end
end
if not pcall(addEventHandler,'onReceivePacket',onPacket) then onReceivePacket=onPacket end

function main()
    while not isSampAvailable() do wait(100) end
    sampRegisterChatCommand('lr',function()
        if not active then
            if not okEvents then msg('Не удалось загрузить samp.events для чтения объектов.');return end
            if type(convert3DCoordsToScreenEx)~='function' and type(convert3DCoordsToScreen)~='function' then
                msg('Загрузчик не предоставляет функции проекции на экран.');return
            end
        end
        setActive(not active)
        waitingStream=active and next(streamedObjects)==nil
        if active then
            local ok,err=pcall(updateLavkas)
            if not ok then diag.lastError=tostring(err);msg('Ошибка чтения объектов: '..diag.lastError) end
            msg(('Найдено объектов лавок: %d. Диагностика: /lrdiag'):format(#lavkas))
            if #lavkas==0 then msg('Ожидаю загрузку объектов: выйди с рынка и зайди обратно, не перезагружая скрипт.') end
        end
    end)
    sampRegisterChatCommand('lrdiag',function()
        msg(('1.5-autoff | объектов: %d | моделей лавок: %d | координат: %d | исключено: %d'):format(diag.objects,diag.hits,diag.coords,diag.excluded))
        msg(('Событий создания: %d | удаления: %d | лавок в RPC-кэше: %d'):format(streamStats.created,streamStats.destroyed,diag.rpc or 0))
        msg(('Зон: %d | на экране: %d | кадров: %d | блок: %s | ped: %s'):format(#cachedBuiltZones,diag.projected,diag.frames,tostring(uiBusyReason()),tostring(pedHandle())))
        msg(('Пересчётов геометрии: %d | нативная отрисовка: %s'):format(diag.builds or 0,tostring(nativeFill~=nil)))
        if validPed() then
            local px,py=getCharCoordinates(pedHandle())
            local nearest,distance
            for _,lav in ipairs(lavkas) do
                local d=dist2d_sq(px,py,lav.x,lav.y)
                if not distance or d<distance then nearest,distance=lav,d end
            end
            if nearest then msg(('Ближайший объект: ID %d | модель %d | %.1f м'):format(nearest.id,nearest.model,math.sqrt(distance))) end
        end
        if diag.lastError~='' then msg('Ошибка: '..diag.lastError) end
    end)
    sampRegisterChatCommand('lrmodels',function()
        local ped=pedHandle()
        if not ped then msg('ped не найден');return end
        local px,py=getCharCoordinates(ped)
        local best={}
        for _,o in pairs(seenModels) do
            local d=math.sqrt(dist2d_sq(px,py,o.x,o.y))
            if d<=15 then
                local b=best[o.model]
                if not b or d<b then best[o.model]=d end
            end
        end
        local list={}
        for m,d in pairs(best) do list[#list+1]={m=m,d=d} end
        table.sort(list,function(a,b)return a.d<b.d end)
        if #list==0 then msg('Объектов рядом (15 м) не видно. Перезайди на рынок при включённом скрипте.');return end
        for i=1,math.min(12,#list) do
            msg(('Модель %d | %.1f м%s'):format(list[i].m,list[i].d,LAVKA_MODELS[list[i].m] and ' | уже в списке' or ''))
        end
        msg('Добавить модель: /lradd ID [угол]')
    end)
    sampRegisterChatCommand('lradd',function(arg)
        local id,ang=tostring(arg):match('^(%d+)%s*(-?%d*)')
        if not id then msg('Использование: /lradd ID [угол 0/90/-90]');return end
        LAVKA_MODELS[tonumber(id)]={angle=tonumber(ang) or 0}
        local n=0
        for oid,o in pairs(seenModels) do
            if o.model==tonumber(id) then streamedObjects[oid]={model=o.model,x=o.x,y=o.y,z=o.z,heading=o.heading};n=n+1 end
        end
        geometryDirty=true
        msg(('Модель %s добавлена (до перезагрузки скрипта), объектов: %d. Впиши её в LAVKA_MODELS, чтобы осталась.'):format(id,n))
    end)
    msg('Mobile загружен. Включить/выключить: /lr | By Edward')
    while true do
        wait(100)
        if active then
            if not validPed() then resetWorld()
            else
                local now=nowSeconds()
                if now<lastUpdate or now-lastUpdate>=UPDATE_INTERVAL then
                    lastUpdate=now
                    local ok,err=pcall(updateLavkas)
                    if not ok then diag.lastError=tostring(err) end
                end
            end
        end
    end
end
