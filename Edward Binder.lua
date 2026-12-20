script_name('Edward Binder')
script_author('Edward')
script_version('1.6')
require 'lib.moonloader'
local ui=require 'mimgui'
local ffi=require 'ffi'
local json=require 'dkjson'
local enc=require 'encoding'
enc.default='CP1251'
local u8=enc.UTF8
local V=ui.ImVec2
local path=getWorkingDirectory()..'/config/EdwardBinder.json'
local cfg,ready,mode,selected,first,armed,notice,font
local name,cmd=ffi.new('char[80]'),ffi.new('char[256]')
local colors={0x4DE4CE,0xFF827D,0xBDA4FF,0x78B8FF,0xFFC471}
local queue={}
local function clamp(x,a,b)return math.min(b,math.max(a,x)) end
local function now()return getGameTimer() end
local function chat(t,info)
 local s='{FF0000}|{FFFFFF} Edward Binder '..t..(info and ' {C0C0C0}'..info or '')..' {FF0000}By {00FFFF}Edward'
 sampAddChatMessage(u8:decode(s),-1)
end
local function newButton(title,command,index)
 return {name=title,cmd=command,x=.77,y=.23+(index-1)*.109,scale=100,width=100,height=100,round=false,alpha=88,color=(index-1)%5+1,show=true}
end
local function defaults()
 return {visible=true,buttons={newButton('ALT','',1),newButton('Аптечка','/usemed 3',2),newButton('Наркотики','/usedrugs',3),newButton('Броня','/armour',4)}}
end
local function load()
 local f=io.open(path,'rb')
 if not f then
  if os.rename(path..'.bak',path)then f=io.open(path,'rb')end
  if not f then return defaults()end
 end
 local raw=f:read('*a');f:close()
 local ok,t=pcall(json.decode,raw)
 if not ok or type(t)~='table' or type(t.buttons)~='table' or #t.buttons<1 then
  os.rename(path,path..'.bad')
  return defaults()
 end
 local clean={visible=t.visible~=false,buttons={newButton('ALT','',1)}}
 for i,b in ipairs(t.buttons)do
  if type(b)=='table' and type(b.name)=='string' and type(b.cmd)=='string' then
   local v=newButton(b.name,b.cmd,i)
   v.x=clamp(tonumber(b.x) or v.x,0,1);v.y=clamp(tonumber(b.y) or v.y,0,1)
   if v.name=='Наркотики' and v.cmd=='/usedrug' then v.cmd='/usedrugs' end
   v.width=clamp(tonumber(b.width) or 100,55,165)
   v.height=clamp(tonumber(b.height) or 100,70,170)
   v.round=b.round==true
   v.scale=clamp(tonumber(b.scale) or 100,65,160)
   v.alpha=clamp(tonumber(b.alpha) or 88,30,100)
   v.color=math.floor(clamp(tonumber(b.color) or 1,1,5));v.show=b.show~=false
   if i==1 then v.cmd='';clean.buttons[1]=v
   else clean.buttons[#clean.buttons+1]=v end
  end
 end
 return clean
end
local function save()
 local tmp=path..'.tmp'
 local f=io.open(tmp,'wb')
 if not f then return false end
 local data={visible=cfg.visible,buttons={}}
 for _,b in ipairs(cfg.buttons)do if not b.pending then data.buttons[#data.buttons+1]=b end end
 local ok=f:write(json.encode(data))
 local done=f:close()
 if not ok or not done then return false end
 if os.rename(tmp,path) then return true end
 local bak=path..'.bak'
 os.remove(bak)
 if not os.rename(path,bak) then return false end
 if not os.rename(tmp,path) then os.rename(bak,path);return false end
 os.remove(bak)
 return true
end
local function persist()
 if not save() then chat('Не удалось сохранить настройки') end
end
local function selectButton(i)
 selected=i;armed=false;notice=nil
 first=math.floor((i-1)/5)*5+1
 local b=cfg.buttons[i]
 ffi.fill(name,80);ffi.fill(cmd,256)
 ffi.copy(name,b.name,math.min(79,#b.name));ffi.copy(cmd,b.cmd,math.min(255,#b.cmd))
end
local function commit()
 local b=cfg.buttons[selected]
 local t=ffi.string(name):match('^%s*(.-)%s*$')
 local c=ffi.string(cmd):match('^%s*(.-)%s*$')
 if t=='' or t:find('%c') then notice='Введите название';return false end
 if selected~=1 then
  if c=='' or c=='/' or c:find('%c') or #u8:decode(c)>128 then notice='Введите текст или команду до 128 байт';return false end
  b.cmd=c
 end
 if b.pending then b.pending=nil;b.show=true;cfg.visible=true end
 b.name=t
 if not save()then notice='Ошибка сохранения';return false end
 return true
end
local function close()
 if cfg.buttons[#cfg.buttons].pending then table.remove(cfg.buttons)end
 mode='play';queue={};armed=false;notice=nil
end
local function edit(i)
 queue={};mode='menu';selectButton(i or 1)
end
local function move()
 if cfg.buttons[#cfg.buttons].pending then table.remove(cfg.buttons)end
 cfg.visible=true;mode='move';queue={};persist()
end
local actionKey='ALT'
local logPath=getWorkingDirectory()..'/config/EdwardBinder.log'
local function record(event)
 local f=io.open(logPath,'ab')
 if not f then return end
 if (f:seek('end') or 0)>131072 then
  f:close();os.remove(logPath..'.old');os.rename(logPath,logPath..'.old')
  f=io.open(logPath,'ab');if not f then return end
 end
 f:write(os.date('%Y-%m-%d %H:%M:%S '),event,'\n');f:close()
end
local points,lastTouch,prompt,pending={},nil,false,nil
local lastAction=-2000
local missed
local motion={kind='unknown',at=-10000}
local function recent()
 local age=now()-motion.at
 return age>=0 and age<1700
end
local function position()
 if recent() and motion.kind=='foot' then return {x=motion.x,y=motion.y,z=motion.z} end
 if type(getCharCoordinates)~='function' then return end
 local ok,x,y,z,w=pcall(getCharCoordinates,PLAYER_PED)
 if x==true then x,y,z=y,z,w end
 if ok and type(x)=='number' and type(y)=='number' and type(z)=='number' then return {x=x,y=y,z=z} end
end

local function distance(a,b)
 if not a or not b then return math.huge end
 return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end
local function clearPoint()
 points,lastTouch,prompt,pending={},nil,false,nil
 motion.kind='unknown';motion.at=-10000
 actionKey='ALT';lastAction=-2000;missed=nil
end
local syncAvailable=false
local function pickupEvents()
 local ok,ev=pcall(require,'samp.events')
 if not ok or type(ev)~='table' then record('no pickup events');return end
 ev.onCreatePickup=function(id,model,kind,p)
  if p then points[id]={x=p.x,y=p.y,z=p.z} end
 end
 ev.onDestroyPickup=function(id)
  points[id]=nil
  if lastTouch and lastTouch.id==id then lastTouch=nil end
 end
 ev.onSendPickedUpPickup=function(id)
  if not pending and id>=0 and id<4096 then
   local t=now()
   if not lastTouch or lastTouch.id~=id or t-lastTouch.at>1200 then record('entered pickup '..id) end
   lastTouch={id=id,pos=position(),at=t}
  end
 end
 local function vehicle()
  motion.kind='vehicle';motion.at=now()
  if pending then pending.cancel=true end
 end
 ev.onSendVehicleSync=vehicle
 ev.onSendPassengerSync=vehicle
 ev.onSendPlayerSync=function(data)
  local x,y,z=tonumber(data.position.x),tonumber(data.position.y),tonumber(data.position.z)
  if not x or not y or not z or x~=x or y~=y or z~=z or (x==0 and y==0 and z==0) then return end
  local stamp=now()
  motion.kind='foot';motion.at=stamp
  motion.x,motion.y,motion.z=x,y,z
  local p=pending
  if not p or p.cancel or p.dialog or prompt or not p.pos then return end
  if (x-p.pos.x)^2+(y-p.pos.y)^2+(z-p.pos.z)^2>1.44 then p.cancel=true;return end
  if p.phase=='outside' and stamp>=p.at and stamp<p.deadline then
   data.position.y=y-6
   p.count=p.count+1
  elseif p.phase=='return' then p.returned=true end
 end

 ev.onShowDialog=function(id)
  if id and id>=0 and id<65535 then
   prompt=false;actionKey='ALT';missed=nil
   if pending then pending.dialog=true end
  end
 end
 ev.onInitGame=clearPoint
 syncAvailable=true
end
local function nearest(pos)
 if not pos then return end
 if lastTouch and now()-lastTouch.at<90000 and distance(pos,lastTouch.pos)<2.25
  and (not points[lastTouch.id] or distance(pos,points[lastTouch.id])<4) then return lastTouch.id end
 local best,limit=nil,2.25
 for id,p in pairs(points)do
  local d=distance(pos,p)
  if d<limit then best,limit=id,d end
 end
 return best
end
local function requestPoint(id)
 local bs=raknetNewBitStream()
 if not bs then return false end
 local ok,res=pcall(function()
  raknetBitStreamWriteInt32(bs,id)
  return raknetSendRpc(131,bs)
 end)
 raknetDeleteBitStream(bs)
 return ok and res~=false
end

local function updatePrompt(text)
 if type(text)~='string' then return end
 if text:find('cef.hud.updateVisibleComponents',1,true) and not text:find('interactionButton',1,true) then
  actionKey='ALT';prompt=false
 end
 local p=text:find('hud.interactionButton.initializeTitle',1,true)
 if not p then return end
 local k=text:sub(p):match("%[%s*[\"']([%w_%-]+)[\"']%s*,")
 actionKey=k and #k<=32 and k or 'ALT'
 prompt=true;missed=nil
 record('prompt '..actionKey)
end
local function receive(id,bs)
 if id==32 or id==33 then clearPoint();return end
 if id~=220 and id~=-36 then return end
 local off=raknetBitStreamGetReadOffset(bs)
 local ok,text=pcall(function()
  raknetBitStreamResetReadPointer(bs)
  if raknetBitStreamGetNumberOfUnreadBits(bs)<72 then return end
  if raknetBitStreamReadInt8(bs)%256~=220 or raknetBitStreamReadInt8(bs)%256~=17 then return end
  raknetBitStreamIgnoreBits(bs,32)
  local n=raknetBitStreamReadInt16(bs)%65536
  local fmt=raknetBitStreamReadInt8(bs)
  if n<1 or n>32767 then return end
  if fmt==1 then return raknetBitStreamDecodeString(bs,n+1) end
  if fmt==0 and n*8<=raknetBitStreamGetNumberOfUnreadBits(bs) then return raknetBitStreamReadString(bs,n) end
 end)
 raknetBitStreamSetReadOffset(bs,off)
 if ok then updatePrompt(text) end
end
local function listen()
 local ok,r=pcall(require,'RakLua')
 if ok and type(r)=='table' and RakLuaEvents and RakLuaEvents.INCOMING_PACKET then
  local good,result=pcall(r.registerHandler,RakLuaEvents.INCOMING_PACKET,receive)
  if good and result~=false then return end
 end
 if type(addEventHandler)=='function' then
  local good,result=pcall(addEventHandler,'onReceivePacket',receive)
  if good and result~=false then return end
 end
 _G.onReceivePacket=receive
end
local function alt()
 record('tap '..actionKey)
 local bs=raknetNewBitStream()
 if not bs then return false end
 local ok,res=pcall(function()
  local text='mobileHud.interact|'..actionKey
  raknetBitStreamWriteInt8(bs,220)
  raknetBitStreamWriteInt8(bs,18)
  raknetBitStreamWriteInt16(bs,#text)
  raknetBitStreamWriteString(bs,text)
  raknetBitStreamWriteInt32(bs,0)
  return raknetSendBitStream(bs)
 end)
 raknetDeleteBitStream(bs)
 record((ok and res~=false and 'sent ' or 'send_failed ')..actionKey)
 return ok and res~=false
end
local function playable()
 if not ready or not isSampAvailable() then return false end
 if type(sampIsDialogActive)=='function' and sampIsDialogActive()==true then return false end
 return type(sampIsLocalPlayerSpawned)~='function' or sampIsLocalPlayerSpawned()~=false
end
local function syncNow()
 if type(sampForceOnfootSync)=='function' then pcall(sampForceOnfootSync) end
end
local function endAction(reason)
 local p=pending
 pending=nil
 if p and p.phase=='outside' then syncNow() end
 if reason then record(reason..' '..tostring(p and now()-p.started or 0)..'ms') end
end

local function reenter(p)
 if not syncAvailable then
  endAction('no onfoot sync');return alt()
 end
 p.phase='outside';p.at=now();p.count=0;p.again=false
 p.deadline=p.at+(p.slow and 1200 or 680)
 record(p.slow and 'reenter extended' or 'reenter fast')
 syncNow()
 return true
end
local function usePrompt()
 endAction(pending and 'prompt ready' or nil)
 prompt=false
 lastAction=now()
 local result=alt()
 actionKey='ALT'
 return result
end
local function startAction()
 if pending or now()-lastAction<320 then return true end
 lastAction=now()
 if prompt then return usePrompt() end
 if not syncAvailable then record('missing events');return alt() end
 if recent() and motion.kind=='vehicle' then record('vehicle: direct');return alt() end
 pending={phase='observe',started=now()}
 if motion.kind~='foot' or not recent() then syncNow() end
 return true
end
local function stepAction()
 local p=pending
 if not p then return end
 if p.cancel or p.dialog or not playable() or mode~='play' or not cfg.visible then
  endAction(p.dialog and 'dialog opened' or 'interaction cancelled');return
 end
 if p.phase=='observe' then
  if prompt then return usePrompt() end
  if not recent() or motion.kind~='foot' then
   if now()-p.started<220 then return end
   record('no fresh onfoot event, mode='..motion.kind)
  end
  p.pos=position()
  if not p.pos or motion.kind=='vehicle' then
   endAction('no foot position: direct');return alt()
  end
  p.id=nearest(p.pos)
  p.slow=missed and now()-missed.at<12000 and distance(missed.pos,p.pos)<2.25 or false
  record('standing source='..(recent() and motion.kind or 'coords')..' pickup='..tostring(p.id))
  if p.id and not (lastTouch and lastTouch.id==p.id and now()-lastTouch.at<300) then
   p.phase='pickup';p.at=now()
   if requestPoint(p.id) then return end
  end
  return reenter(p)
 end
 local pos=position()
 if distance(pos,p.pos)>1.44 then endAction('movement cancelled');return end
 if prompt then
  usePrompt()
  return
 end
 local elapsed=now()-p.at
 if p.phase=='pickup' then
  if elapsed>=260 then reenter(p) end
 elseif p.phase=='outside' then
  local leave=p.slow and 1100 or (p.count>=2 and 330 or 600)
  if elapsed>=leave or elapsed<0 then
   p.phase='return';p.at=now()
   syncNow()
   record('reenter return sync='..p.count)
  elseif elapsed>=(p.slow and 500 or 160) and not p.again then
   p.again=true;syncNow()
  end
 elseif p.phase=='return' then
  if elapsed>=(p.returned and 60 or 200) then
   if not p.returned then syncNow() end
   record('return observed='..tostring(p.returned==true))
   p.phase='wait';p.at=now()
   if p.id and nearest(pos)==p.id then requestPoint(p.id) end
  end
 elseif p.phase=='wait' and elapsed>=(p.slow and 1100 or 520) then
  missed={pos=p.pos,at=now()}
  endAction('no prompt after return')
  lastAction=now()
  alt()
 end
end

local function execute(i)
 local b=cfg.buttons[i]
 if not b or not b.show or not cfg.visible or mode~='play' then return end
 if i==1 then return startAction() end
 if b.cmd=='' or b.cmd=='/' or b.cmd:find('%c') then return false end
 local line=u8:decode(b.cmd)
 if #line>128 then return false end
 if line:match('^/[^%s]') and type(sampProcessChatInput)=='function' and type(sampIsChatCommandDefined)=='function' and sampIsChatCommandDefined(line:match('^/([^%s]+)')) then
  return sampProcessChatInput(line)~=false
 end
 return sampSendChat(line)~=false
end
local function color(n,a)
 return ui.ImVec4(math.floor(n/65536)/255,math.floor(n/256)%256/255,n%256/255,a or 1)
end
local function packed(n,a)return ui.ColorConvertFloat4ToU32(color(n,a))end
local flags=bit.bor(ui.WindowFlags.NoTitleBar,ui.WindowFlags.NoResize,ui.WindowFlags.NoMove,ui.WindowFlags.NoScrollbar,ui.WindowFlags.NoSavedSettings,ui.WindowFlags.NoBackground,ui.WindowFlags.NoCollapse)
local ranges=ffi.new('ImWchar[9]',{32,126,0x400,0x45f,0x2010,0x2026,0x2116,0x2116,0})
ui.OnInitialize(function()
 local atlas=ui.GetIO().Fonts
 for _,file in ipairs({getWorkingDirectory()..'/lib/mimgui/trebucbd.ttf','/system/fonts/Roboto-Regular.ttf'}) do
  local f=io.open(file,'rb')
  if f then
   f:close()
   local ok,v=pcall(function()return atlas:AddFontFromFileTTF(file,36,nil,ranges) end)
   if ok and v~=nil then font=v;break end
  end
 end
end)
local function dimensions()
 local d=ui.GetIO().DisplaySize
 return d.x,d.y,math.min(d.x/1120,d.y/680)
end
local function begin(id,x,y,w,h,s)
 ui.SetNextWindowPos(V(x,y),ui.Cond.Always)
 ui.SetNextWindowSize(V(w,h),ui.Cond.Always)
 ui.Begin(id,nil,flags)
 if font then ui.PushFont(font)end
 ui.SetWindowFontScale(s*22/(font and 36 or 16))
end
local function finish()
 ui.SetWindowFontScale(1)
 if font then ui.PopFont()end
 ui.End()
end
local function fit(text,w)
 if ui.CalcTextSize(text).x<=w then return text end
 while #text>0 and ui.CalcTextSize(text..'...').x>w do local before=#text;text=text:gsub('[%z\1-\127\194-\244][\128-\191]*$','');if #text==before then text=text:sub(1,-2)end end
 return text..'...'
end
local function button(id,x,y,w,h,label,bg,fg,s)
 ui.SetCursorPos(V(x,y))
 local click=ui.InvisibleButton(id,V(w,h))
 local dl=ui.GetWindowDrawList();local p=ui.GetItemRectMin()
 dl:AddRectFilled(p,V(p.x+w,p.y+h),packed(ui.IsItemActive() and 0x385577 or bg),10*s)
 local t=fit(label,w-10*s);local z=ui.CalcTextSize(t)
 dl:AddText(V(p.x+(w-z.x)*.5,p.y+(h-z.y)*.5),packed(fg),t)
 return click
end
local drag,last=nil,-1000
local overlay=ui.OnFrame(function()return playable() and mode~='menu' and cfg.visible end,function()
 local W,H,S=dimensions()
 local moving=mode=='move'
 for i,b in ipairs(cfg.buttons) do
  if b.show then
   local s=S*b.scale/100
   local w,h=158*s*b.width/100,58*s*b.height/100
   if b.round then w=92*s;h=w end
   local x,y=b.x*(W-w),b.y*(H-h)
   begin('##ebind'..i,x,y,w,h,s)
   ui.SetCursorPos(V(0,0))
   local hit=ui.InvisibleButton('##hit',V(w,h))
   local down=ui.IsItemActive()
   local p=ui.GetMousePos()
   local inside=not b.round or (p.x-x-w/2)^2+(p.y-y-h/2)^2<=(w/2)^2
   if inside and (down or hit) and not drag then drag={i=i,x=p.x,y=p.y,bx=x,by=y} end
   if drag and drag.i==i then
    local dx,dy=p.x-drag.x,p.y-drag.y
    if down and dx*dx+dy*dy>36*S*S then drag.moved=true end
    if moving and down and drag.moved then
     b.x=clamp((drag.bx+dx)/(W-w),0,1);b.y=clamp((drag.by+dy)/(H-h),0,1)
    end
    if not down then
     if moving and drag.moved then persist()
     elseif hit and inside and not moving and not drag.moved and now()-last>=280 then last=now();queue[1]=i end
     drag=nil
    end
   end
   local dl=ui.GetWindowDrawList();local accent=colors[b.color]
   local fill=packed(down and 0x243A54 or 0x101C30,b.alpha/100)
   local edge=packed(accent,moving and 1 or .72)
   if b.round then
    local center=V(x+w/2,y+h/2)
    dl:AddCircleFilled(center,w/2-s,fill,48)
    dl:AddCircle(center,w/2-2*s,edge,48,2*s)
   else
    dl:AddRectFilled(V(x,y),V(x+w,y+h),fill,14*s)
    dl:AddRect(V(x+s,y+s),V(x+w-s,y+h-s),edge,14*s,0,2*s)
    dl:AddRectFilled(V(x+9*s,y+h*.31),V(x+13*s,y+h*.69),packed(accent),2*s)
   end
   local title=i==1 and actionKey~='ALT' and actionKey or b.name
   local avail=b.round and w*.84 or w-28*s
   local tw=ui.CalcTextSize(title).x
   if tw>avail then ui.SetWindowFontScale(s*22/(font and 36 or 16)*math.max(.56,avail/tw))end
   local text=fit(title,avail);local size=ui.CalcTextSize(text)
   dl:AddText(V(x+(w-size.x)/2+(b.round and 0 or 4*s),y+(h-size.y)/2),packed(0xFFFFFF),text)
   finish()
  end
 end
 if not ui.IsMouseDown(0)then drag=nil end
 if moving then
  begin('##ebindDone',W/2-100*S,12*S,200*S,56*S,S)
  if button('##done',0,0,200*S,56*S,'Готово',0x4DE4CE,0x102137,S)then persist();close()end
  finish()
 end
end)
overlay.HideCursor=true
overlay.LockPlayer=false
local menu=ui.OnFrame(function()return ready and mode=='menu' end,function()
 local W,H,S=dimensions()
 local X,Y=(W-986*S)/2,(H-590*S)/2
 begin('##ebinder',X,Y,986*S,590*S,S)
 local dl=ui.GetWindowDrawList()
 local function pt(x,y)return V(X+x*S,Y+y*S)end
 local function rect(x,y,w,h,c,r)dl:AddRectFilled(pt(x,y),pt(x+w,y+h),packed(c),r*S)end
 local function label(x,y,t,c)dl:AddText(pt(x,y),packed(c or 0xEDF3FF),t)end
 local white,muted,mint,ink,base=0xF0F5FF,0xA5B9D0,0x4DE4CE,0x101C30,0x23354C
 local function key(id,x,y,w,text,bg,fg)
  return button('##'..id,x*S,y*S,w*S,48*S,text,bg or base,fg or white,S)
 end
 local function field(id,x,y,w,buf)
  ui.SetCursorPos(V(x*S,y*S))
  ui.SetNextItemWidth(w*S)
  ui.PushStyleColor(ui.Col.FrameBg,color(0x0D182B))
  ui.PushStyleColor(ui.Col.Text,color(white))
  ui.PushStyleVarVec2(ui.StyleVar.FramePadding,V(12*S,11*S))
  local changed=ui.InputText('##'..id,buf,ffi.sizeof(buf))
  ui.PopStyleVar();ui.PopStyleColor(2)
  if changed then notice=nil;armed=false end
 end
 rect(0,0,986,590,0x101B2C,22)
 rect(20,88,304,480,0x16263B,16)
 rect(344,88,622,480,0x192A40,16)
 rect(26,26,6,34,mint,3)
 label(49,30,'EDWARD  /  Биндер')
 if key('vis',416,18,154,cfg.visible and 'Скрыть все' or 'Показать все')then cfg.visible=not cfg.visible;persist()end
 if key('move',580,18,242,'Переместить кнопки')and commit() then move() end
 if key('close',834,18,132,'Закрыть')then close();finish();return end
 label(39,108,'КНОПКИ',muted)
 label(208,108,first..'–'..math.min(#cfg.buttons,first+4)..' / '..#cfg.buttons,muted)
 for j=0,4 do
  local i=first+j;local v=cfg.buttons[i]
  if v and key('pick'..i,35,150+58*j,274,(v.show and '' or '– ')..v.name,i==selected and 0x244958 or base,colors[v.color]) then selectButton(i) end
 end
 if key('prev',35,448,131,'< Назад')and first>1 then selectButton(first-5)end
 if key('next',177,448,132,'Далее >')and first+5<=#cfg.buttons then selectButton(first+5)end
 if key('add',35,506,274,'+ Новая кнопка',0x24515C,mint)then
  local i=#cfg.buttons+1
  if cfg.buttons[i-1].pending then i=i-1 end
  local v=newButton('Кнопка '..i,'',i)
  v.x=.77-.16*(math.floor((i-1)/6)%5);v.y=.17+((i-1)%6)*.12
  v.show=false;v.pending=true
  cfg.buttons[i]=v;selectButton(i)
 end
 local b=cfg.buttons[selected]
 label(368,108,'Название',muted)
 field('title'..selected,368,142,365,name)
 if key('toggle',747,142,195,b.pending and 'Новая' or b.show and 'Видна' or 'Скрыта',base,b.show and mint or muted) and not b.pending then b.show=not b.show;persist() end
 label(368,208,selected==1 and 'Игровое действие' or (ffi.string(cmd):sub(1,1)=='/' and 'Команда' or 'Текст в чат без слэша'),muted)
 if selected==1 then
  rect(368,242,574,48,0x0D182B,8)
  label(381,253,'Авто  /  Клавиша из подсказки игры',mint)
 else field('cmd'..selected,368,242,574,cmd) end
 local function step(id,x,y,title,k,min,max,inc)
  label(x,y+11,title,muted)
  if key(id..'minus',x+102,y,45,'–')then b[k]=math.max(min,b[k]-inc);persist()end
  label(x+155,y+11,b[k]..'%')
  if key(id..'plus',x+221,y,45,'+')then b[k]=math.min(max,b[k]+inc);persist()end
 end
 step('size',368,301,b.round and 'Диаметр' or 'Размер','scale',65,160,5)
 step('alpha',676,301,'Альфа','alpha',30,100,5)
 if not b.round then
  step('width',368,355,'Ширина','width',55,165,5)
  step('height',676,355,'Высота','height',70,170,5)
 else
  label(368,368,'Диаметр круга меняется кнопками – и +',muted)
 end
 if key('shape',368,410,170,b.round and 'Круг' or 'Прямоуг.',0x24515C,mint)then b.round=not b.round;persist()end
 for i,c in ipairs(colors)do
  if key('color'..i,548+(i-1)*50,410,43,b.color==i and 'OK' or '',c,ink) then b.color=i;persist()end
 end
 if selected~=1 and key('del',802,410,140,armed and 'Точно?' or 'Удалить',0x452C3B,0xFFA09F) then
  if armed or b.pending then
   local removed=table.remove(cfg.buttons,selected)
   if removed.pending or save() then
    selectButton(math.min(selected,#cfg.buttons))
   else
    table.insert(cfg.buttons,selected,removed)
    armed=false;notice='Не удалось сохранить удаление'
   end
  else armed=true end
 end
 label(368,470,notice or 'Нажмите на форму для переключения',notice and 0xFFB58A or muted)
 if key('save',368,506,574,'Сохранить',mint,ink) and commit() then selectButton(selected);notice='Сохранено' end
 finish()
end)
menu.HideCursor=true
menu.LockPlayer=false
function main()
 repeat wait(100) until isSampAvailable()
 pcall(createDirectory,getWorkingDirectory()..'/config')
 cfg=load();close();listen();pickupEvents();ready=true
 record('started 1.6')
 sampRegisterChatCommand('butreload',function() thisScript():reload() end)
 sampRegisterChatCommand('but',function() if mode=='play' then edit(1) else persist();close()end end)
 sampRegisterChatCommand('butlock',function()persist();close()end)
 sampRegisterChatCommand('butunlock',move)
 sampRegisterChatCommand('buthide',function()cfg.visible=false;close();persist()end)
 sampRegisterChatCommand('butshow',function()cfg.visible=true;close();persist()end)
 chat('загружен','/but')
 while true do
  wait(0)
  if pending then
   local ok,err=pcall(stepAction)
   if not ok then endAction();record('interaction error '..tostring(err)) end
  end
  local i=queue[1]
  if i then
   queue[1]=nil
   if playable() then
    local ok,result=pcall(execute,i)
    if i~=1 then record('button '..i..((ok and result~=false) and ' sent' or ' failed'))end
    if not ok or result==false then chat('Не удалось выполнить',cfg.buttons[i].name) end
   end
  end
 end
end
function onScriptTerminate(script)
 if script==thisScript() and ready then endAction();save() end
end
