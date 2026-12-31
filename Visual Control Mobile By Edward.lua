script_name('Visual Control By Edward')
script_author('Edward')
script_version('2.2.3')
require 'lib.moonloader'
local ui=require 'mimgui'
local ffi=require 'ffi'
local V=ui.ImVec2
local dir=getWorkingDirectory()..'/config/EdwardColorsMobile'
local opened,enabled,ready=false,false,false
local font,dirty,changedAt
local page,slot,active,status=1,1,0,''
local comparing,original,fine=false,false,false
local palette={
 0xffffff,0xdceeff,0xb8ddff,0x80c9ff,0x4693e6,0x386cca,0x243d80,0x151f44,
 0xd8ffed,0x82f3d5,0x35c4ba,0x159d9d,0x12708b,0x284761,0x8270ba,0xc9acff,
 0xffefcc,0xffd99f,0xffb76e,0xf18957,0xee767a,0xf2aec9,0xd3d4dd,0x707f94
}
local default={100,100,100,0,100,100,100,0,100,100,100,0,100,0,0,0}
local styles={
 {'Зима',{100,97,96,4,183,218,255,11,108,155,207,14,87,18,12,0}},
 {'Весна',{104,102,114,3,255,217,167,5,102,186,255,12,100,14,8,0}},
 {'Насыщенный',{101,109,135,3,255,188,135,5,54,127,255,9,96,22,16,0}},
 {'Тёмный',{69,98,85,2,85,119,195,17,42,65,126,47,59,62,31,0}}
}
for _,style in ipairs(styles) do
 local q=style[2]
 q[16],q[17],q[18],q[19],q[20]=0,64,164,188,0
end
default[17],default[18],default[19],default[20]=64,164,188,0

local function extend(q)
 for i,v in ipairs({100,100,100,0,0,100,100,100,194,210,228,0,231,239,255,0,255,220,156,0}) do q[i+20]=v end
end
extend(default)
for i,style in ipairs(styles) do
 local q=style[2]
 extend(q)
 q[21]=({100,90,88,76})[i]
 q[23]=({95,110,100,62})[i]
 q[27]=({85,108,110,70})[i]
 q[32]=25
 if i==4 then
  q[17],q[18],q[19]=30,55,87
  q[25],q[26],q[27]=54,62,45
  q[29],q[30],q[31]=65,84,133
  q[33],q[34],q[35],q[40]=112,133,184,48
  q[37],q[38],q[39]=212,174,137
 end
end
local tabs={
 {'Свет',{1,2,3,4,8}},
 {'Фильтр',{12,5,6,7}},
 {'Небо',{13,14,9,10,11}},
 {'Вода',{15,17,18,19,28}},
 {'Облака',{21,22,23,40}},
 {'Горизонт',{25,26,29,30,31}},
 {'Солнце',{27,32,37,38,39}},
 {'Профили',{}}
}
local labels={'Яркость','Контраст','Насыщенность','Свет в тенях','Красный','Зелёный','Синий','Приглушить белое','Красный','Зелёный','Синий','Сила фильтра','Яркость верха','Синие тона неба','Сила окраски','','Красный','Зелёный','Синий'}
local lo={65,60,0,0,0,0,0,0,0,0,0,0,45,0,0,0,0,0,0,0}
local hi={130,145,170,25,255,255,255,35,255,255,255,60,120,80,80,0,255,255,255,0}
for j,v in ipairs({'Плотность','Скорость','Яркость облаков','','Дымка','Ширина дымки','Яркость солнца','Рябь','Красный','Зелёный','Синий','Сила солнца','Красный','Зелёный','Синий',''}) do
 labels[20+j]=v lo[20+j]=0 hi[20+j]=({100,500,160,0,75,100,140,100,255,255,255,100,255,255,255,0})[j]
end
labels[13],labels[14]='Яркость неба','Цвет неба'
labels[21],labels[22]='Видимость','Вращение'
labels[25],labels[26],labels[28]='Сила цвета','Яркость','Непрозрачность'
labels[37],labels[38],labels[39],labels[40]='Красный','Зелёный','Синий','Цвет облаков'
hi[12],hi[14],hi[15],hi[21],hi[25],hi[26],hi[32]=100,100,100,150,150,100,100
for i=37,40 do lo[i]=0 hi[i]=i==40 and 100 or 255 end
local p={unpack(default)}
local reason='Проверка движка'
local builds={
 {'4.3.0',0x40f87c0,0x3d5f128,
  {0x9bcb18,'e00315aac1b9ff9021740491d4eeff97e10314aa7c040094f404009408231a8b009d00bd'},
  {0xba5734,'a8aa01b008812891aeaa01b0ce810791c5aa01b0a5802591'},
  {0xba6740,'1756f897e0830191f0fbff9788aa01d008011f91d3aa01b0'},
  {0xb95e28,'598e01d0339340f9730a00b4488e01d0e0530091e1430091002941bddb230894'},
  id='4f8e413f265ccc8d98c51ed10ebaffdee8d1192d'},
 {'4.3.1',0x417fdf0,0x3de6548,
  {0xa2b16c,'e00315aa41b6ffb021c42391d4eeff97e10314aa7c040094f404009408231a8b009d00bd'},
  {0xc1c744,'28ab01d0084101912eab01b0ce41209145ab01b0a5403e91'},
  {0xc1d750,'a833f897e0830191f0fbff9708ab01d008c1379153ab01b0'},
  {0xc066d0,'198f019033a342f9730a00b4088f0190e0530091e1430091004945bda5440894'},
  id='073c340dbccc3698e18bb6ef60b1d22c5e2c6ec5'},
 {'4.3.3',0x48486b0,0x44a6e5c,
  {0x105ebdc,'e00315aac18affb021500091d4eeff97e10314aa7c040094f404009408231a8b009d00bd'},
  {0x12569e0,'a8af019008412491aeaf0190ce410391c5af0190a5402191'},
  {0x12579ec,'9d19f897e0830191f0fbff9788af01b008c11a91d3af0190'},
  {0x123e4cc,'5993019033e346f9730a00b448930190e0530091e1430091005d4ebdc6520894'},
  id='59527a9b31250aab62ed68e95d8efe9a30ea3cc0'},
 {'4.3.4',0x486de30,0x44cc5dc,
  {0x105f080,'e00315aac18aff9021500091d4eeff97e10314aa7c040094f404009408231a8b009d00bd'},
  {0x1259f20,'a8b001f008410291aeb001d0ce412191c5b001d0a5403f91'},
  {0x125af2c,'760df897e0830191f0fbff9788b001f008c13891d3b001d0'},
  {0x1241a0c,'599401f033a342f9730a00b4489401f0e0530091e143009100dd45bd62530894'},
  id='1753f90f70c5ae85d9b1ed150773ab99ee117928'},
 {'4.3.5',0x486e070,0x44cc81c,
  {0x105f2bc,'e00315aac18aff9021500091d4eeff97e10314aa7c040094f404009408231a8b009d00bd'},
  {0x125a150,'a8b001d008410b91aeb001b0ce412a91c5b001d0a5400891'},
  {0x125b15c,'790df897e0830191f0fbff9788b001f008c10191d3b001b0'},
  {0x1241c3c,'599401f033c343f9730a00b4489401f0e0530091e1430091001d48bd66530894'},
  id='02d0b8e1a5408c82c9080b98249da62419064dad'},
 {'Rodina 18.0.7 / 18.0.8',0x331b668,0x2f79e0c,
  {0x10862e0,'e00315aa0189fff021703591877afd97e10314aa9b0400941305009408231a8b009100bde00315aa0189fff0217035917e7afd97'},
  {0x12874b4,'a80401d008212391ae0401d0ce210291c50401d0a5202091e88f02f9a80401d008212e91eeaf02f9'},
  {0x12884c0,'c6f4f797e0830191f0fbff97880401f008a11991d30401d073721691890401f029611c91000544ad'},
  {0x126eac0,'59e800f033bb46f9730a00b448e800f0e0530091e1430091000d4ebda5db0894e103422d08f0a752'},
  id='840a968ca569dfb3534590ae269e200bb3928adc'},
}
local diag={id='unknown',kind='unavailable',match='-',blocks=0,exact='-',checks='-'}
local function identify(header)
 if header:sub(1,4)~=string.char(127)..'ELF' or header:byte(5)~=2 or
    header:byte(6)~=1 or header:byte(19)~=183 or header:byte(20)~=0 then return nil end
 local function u32(pos)
  local a,b,c,d=header:byte(pos+1,pos+4)
  return a+b*256+c*65536+d*16777216
 end
 local ph=u32(32)
 local count=header:byte(57)+256*header:byte(58)
 if ph+count*56>#header or header:byte(55)~=56 then return 'unknown' end
 for i=0,count-1 do
  local off=ph+i*56
  if u32(off)==4 then
   local n=u32(off+8)
   local limit=math.min(#header,n+u32(off+32))
   while n+12<=limit do
    local name,size,kind=u32(n),u32(n+4),u32(n+8)
    if kind==3 and name==4 and size>=8 and size<=32 and n+16+size<=limit
      and header:sub(n+13,n+16)==string.char(71,78,85,0) then
     return (header:sub(n+17,n+16+size):gsub('.',function(c)return string.format('%02x',c:byte()) end))
    end
    n=n+12+math.ceil(name/4)*4+math.ceil(size/4)*4
   end
  end
 end
 return 'unknown'
end
local function findEngine()
 diag={id='unknown',kind='unavailable',match='-',blocks=0,exact='-',checks='-'}
 if ffi.arch~='arm64' then reason='Нужен клиент ARM64' return nil end
 local f=io.open('/proc/self/maps','r')
 if not f then reason='Нет доступа к карте памяти' return nil end
 local base,ranges=nil,{}
 for line in f:lines() do
  local a,b,perm,off=line:match('^(%x+)%-(%x+)%s+(%S+)%s+(%x+)')
  if a then
   a,b=tonumber('0x'..a),tonumber('0x'..b)
   if line:find('libag-client.so',1,true) and tonumber(off,16)==0 then base=a end
   if perm:sub(1,1)=='r' then ranges[#ranges+1]={a,b,perm} end
  end
 end
 f:close()
 if not base then reason='Не найдена библиотека игры' return nil end
 local function mapped(a,n,kind)
  for _,r in ipairs(ranges) do
   if base+a>=r[1] and base+a+n<=r[2] and r[3]:find(kind,1,true) then return true end
  end
  return false
 end
 if not mapped(0,4096,'r') then reason='Нет доступа к заголовку игры' return end
 local id=identify(ffi.string(ffi.cast('const char*',base),4096))
 if not id then reason='Неизвестный формат библиотеки' return end
 diag.id=id
 for _,v in ipairs(builds) do if id==v.id then diag.exact=v[1] end end
 local selected,checks=nil,{}
 for _,v in ipairs(builds) do
  local hits=0
  for k=4,#v do
   local a,hex=unpack(v[k])
   local bytes=hex:gsub('%x%x',function(pair)return string.char(tonumber(pair,16))end)
   if mapped(a,#bytes,'x') and ffi.string(ffi.cast('const char*',base+a),#bytes)==bytes then
    hits=hits+1
   end
  end
  checks[#checks+1]=v[1]..'='..hits..'/4'
  if hits>diag.blocks then diag.blocks=hits end
  if hits==4 and (diag.exact=='-' or diag.exact==v[1]) then
   if selected then reason='Неоднозначная сборка' return end
   selected=v
  end
 end
 diag.checks=table.concat(checks,' ')
 if not selected then
  diag.kind='unsupported'
  reason=diag.exact=='-' and 'Нужна поддержка новой сборки' or 'Код игры не совпал с версией'
  return
 end
 local v=selected
 diag.match=v[1]
 diag.kind=id==v.id and 'exact' or 'compatible-layout'
 if not mapped(v[2],0x6ca0,'w') or not mapped(v[3],4,'w') then
  reason='Нет доступа к таблицам игры' return
 end
 local anglePtr=ffi.cast('float*',base+v[3])
 local a=anglePtr[0]
 if not (a>=-6.4 and a<=12.7) then reason='Проверь вращение облаков' return end
 return base+v[2],anglePtr,v[1]
end
local N=176
local fields,angle,version={},nil,nil
local phase,lastSpeed,lastTimer
local requested=false
local function capture(base)
 local function take(name,offset,kind,n)
  local a=ffi.cast(kind..'*',base+offset)
  local src=ffi.new(kind..'[?]',n)
  local last=ffi.new(kind..'[?]',n)
  for j=0,n-1 do
   local x=a[j]
   if not (x>=-1 and x<=512) then reason='Проверь Timecycle: '..name..' '..j return false end
   src[j],last[j]=x,x
  end
  fields[name]={a=a,src=src,last=last,n=n,byte=kind=='uint8_t'}
  return true
 end
 if not (take('ambient',0,'uint8_t',N*9) and take('water',0x11e0,'uint8_t',N*4)
  and take('sky',0x1fa0,'float',N*6) and take('horizon',0x3020,'float',N*9)
  and take('sun',0x48e0,'float',N*3) and take('filter',0x5960,'float',N*3)
  and take('cloud',0x61a0,'float',N*3) and take('mix',0x69e0,'float',N)) then return false end
 local valid=false
 for j=0,N-1 do
  local mix=fields.mix.src[j]
  if mix<0 or mix>1.001 then reason='Неверная смесь облаков '..j return false end
  if fields.sky.src[j]>0 and fields.cloud.src[j]>0 then valid=true end
 end
 if not valid then reason='Цвета неба ещё не загружены' end
 return valid
end
local function isOn()
 return ready and ((comparing and not original) or (not comparing and enabled))
end
local function sync() requested=true end
local function restore()
 if not ready then return end
 for _,f in pairs(fields)do
  for j=0,f.n-1 do
   if f.a[j]==f.last[j] and f.last[j]~=f.src[j] then f.a[j]=f.src[j] end
   f.last[j]=f.src[j]
  end
 end
 phase=nil lastTimer=nil
end
local function mixRGB(r,g,b,k,power,gain)
 local grey=(r*.299+g*.587+b*.114)
 local function channel(x,i)
  local value=grey+(x-grey)*p[3]/100
  if k then value=value*(1-power)+math.max(r,g,b,.08)*power*p[k+i]/255 end
  return math.max(0,value*gain)
 end
 return channel(r,0),channel(g,1),channel(b,2)
end
local function apply()
 requested=false
 if not isOn() then restore() return end
 for _,f in pairs(fields) do
  for j=0,f.n-1 do
   if f.a[j]~=f.last[j] and f.a[j]~=f.src[j] then
    restore() ready=false reason='Timecycle изменён извне' return
   end
  end
 end
 local function put(f,j,x)
  if f.byte then x=math.max(0,math.min(255,math.floor(x+.5))) end
  if f.a[j]~=x then f.a[j]=x f.last[j]=f.a[j] end
 end
 local exposure=p[1]/100
 local function tint(j)
  return 1+(p[5+j]/255-.5)*p[12]/100
 end
 local function group(name,k,strength,gain)
  local f=fields[name]
  for j=0,f.n-1,3*N do
   for i=j,j+N-1 do
    local r,g,b=mixRGB(f.src[i],f.src[i+N],f.src[i+2*N],k,strength/100,gain/100)
    local scale=math.sqrt(exposure)
    put(f,i,r*scale*tint(0)) put(f,i+N,g*scale*tint(1)) put(f,i+2*N,b*scale*tint(2))
   end
  end
 end
 group('sky',9,p[14],p[13])
 group('horizon',29,p[25],p[26])
 group('sun',37,p[32],p[27])
 group('cloud',33,p[40],p[23])
 local cloud=fields.mix
 for i=0,N-1 do put(cloud,i,p[21]==100 and cloud.src[i] or math.max(0,1-(1-cloud.src[i])*p[21]/100)) end
 for j=0,2 do
  local factor=tint(j)*p[2]/100*math.sqrt(exposure)
  for i=0,N-1 do
   local idx=i+j*N
   local f=fields.filter
   put(f,idx,f.src[idx]*factor)
   f=fields.water
   put(f,idx,f.src[idx]+(p[17+j]-f.src[idx])*p[15]/100)
  end
 end
 local light=fields.ambient
 for offset=0,6*N,3*N do
  for i=offset,offset+N-1 do
   local a=light.src
   local gray=a[i]*.299+a[i+N]*.587+a[i+2*N]*.114
   for j=0,2 do
    local idx=i+N*j
    local v=gray+(a[idx]-gray)*p[3]/100
    local curve=(v-90)*(p[2]/100-1)*.4
    local shadows=math.max(0,70-v)*p[4]/100
    local highlights=math.max(0,v-60)*p[8]/100
    put(light,idx,(v+curve+shadows-highlights)*exposure*tint(j))
   end
  end
 end
 for i=N*3,N*4-1 do
  local f=fields.water
  put(f,i,f.src[i]*p[28]/100)
 end
end
local function rotate(now)
 if not isOn() or p[22]==100 then phase=nil return end
 local a=angle[0]
 if not (a>=-6.4 and a<=12.7) then phase=nil return end
 if not phase or lastSpeed~=p[22] then phase=a lastTimer=now lastSpeed=p[22] end
 local dt=math.min(100,math.max(0,now-lastTimer))
 lastTimer=now
 phase=(phase+dt*p[22]*.00000012)%(2*math.pi)
 angle[0]=phase
end

local function change()
 dirty=true changedAt=getGameTimer() sync()
end
local function save(n)
 local path=dir..n..'.txt'
 local f=io.open(path..'.tmp','w')
 if not f then status='Ошибка записи' return end
 local ok=f:write((enabled and '1 ' or '0 ')..active..' '..table.concat(p,' '))
 if not f:close() or not ok or not os.rename(path..'.tmp',path) then status='Ошибка записи' return end
 if n==0 then dirty=false else status='Профиль сохранён' end
end
local function loadProfile(n)
 local f=io.open(dir..n..'.txt','r')
 if not f then if n~=0 then status='Пустой профиль' end return end
 local a={}
 for v in f:read('*a'):gmatch('%S+') do a[#a+1]=tonumber(v) or -1 end
 f:close()
 if #a==22 or #a==38 then
  local size=#a
  for i=1,40 do if i+2>size then a[i+2]=default[i] end end
  a[28],a[30]=100,100
  if size==38 then a[42]=math.min(100,a[23]) a[23]=100 end
 end
 if #a~=42 then status='Ошибка профиля' return end
 for i=1,40 do if not (a[i+2]>=lo[i] and a[i+2]<=hi[i]) then status='Ошибка профиля' return end end
 p={unpack(a,3,42)} active=a[2] enabled=a[1]==1
 if active==4 and p[1]==82 and p[2]==107 and p[13]==79 then p={unpack(styles[4][2])} end
 if n~=0 then enabled=true status='Профиль загружен' change() else sync() end
end
local function hueRGB(t)
 local function channel(n)
  local x=(t*6+n)%6
  return math.floor(255*(1-math.min(1,math.max(0,math.min(x,4-x))))+.5)
 end
 return channel(5),channel(3),channel(1)
end
local function hueAt(k)
 local r,g,b=p[k],p[k+1],p[k+2]
 local m=math.max(r,g,b)
 local d=m-math.min(r,g,b)
 if d==0 then return 0 end
 if m==r then return ((g-b)/d%6)/6 end
 if m==g then return ((b-r)/d+2)/6 end
 return ((r-g)/d+4)/6
end
ui.OnInitialize(function()
 local path=getWorkingDirectory()..'/lib/mimgui/trebucbd.ttf'
 if not doesFileExist(path) then path='/system/fonts/Roboto-Regular.ttf' end
 if doesFileExist(path) then
  local atlas=ui.GetIO().Fonts
  font=atlas:AddFontFromFileTTF(path,36,nil,atlas:GetGlyphRangesCyrillic())
 end
end)
local function rgb(r,g,b) return ui.U32(r/255,g/255,b/255,1) end
local white,mint,muted=rgb(239,249,252),rgb(74,228,199),rgb(155,180,196)
local dark,card,sel=rgb(16,25,36),rgb(33,49,64),rgb(22,94,95)
local function close()
 opened=false comparing=false original=false sync()
 if dirty then save(0) end
end
local accents={rgb(155,204,255),rgb(138,229,160),rgb(255,180,97),rgb(163,151,255)}
local undo
local function choose(i)
 if not ready then return end
 undo={p={unpack(p)},active=active,enabled=enabled}
 p={unpack(styles[i][2])} active=i enabled=true original=false status='' change()
end
local diagnostics,reportStatus=false,''
local reportFile=getWorkingDirectory()..'/config/VisualControl-report.txt'
local function loaderInfo()
 local f=io.open(getWorkingDirectory()..'/version.json','r')
 if not f then return '?' end
 local s=f:read(4096) or ''
 f:close()
 return (s:match('"version"%s*:%s*"([%d%.]+)"') or '?')..' ('..(s:match('"build_number"%s*:%s*(%d+)') or '?')..')'
end
local loader='?'
local function report()
 return table.concat({'Visual Control Mobile By Edward 2.2.3','Architecture = '..ffi.arch,'Loader = '..loader,
 'Game Build ID = '..diag.id,'Exact release = '..diag.exact,'Layout = '..diag.match,
 'Detection = '..diag.kind,'Checks = '..diag.checks,
 'Timecycle = '..(ready and 'OK' or reason),'Enabled = '..tostring(ready and enabled)},string.char(10))
end
local function saveReport()
 local file=io.open(reportFile,'w')
 if not file then reportStatus='Не удалось записать файл' return end
 local ok=file:write(report())
 reportStatus=file:close() and ok and 'Отчёт сохранён' or 'Ошибка записи'
end
local function panel(s)
 local a=ui.GetWindowPos()
 local d=ui.GetWindowDrawList()
 local function pt(x,y)return V(a.x+x*s,a.y+y*s)end
 local function box(x,y,w,h,c,r)d:AddRectFilled(pt(x,y),pt(x+w,y+h),c,(r or 8)*s)end
 local function txt(x,y,t,c,z)
  if font then d:AddTextFontPtr(font,(z or 16)*s,pt(x,y),c,t)
  else d:AddText(pt(x,y),c,t) end
 end
 local function hit(id,x,y,w,h)
  ui.SetCursorScreenPos(pt(x,y))
  return ui.InvisibleButton('##ec'..id,V(w*s,h*s))
 end
 local function button(id,x,y,w,h,t,on)
  local b=hit(id,x,y,w,h)
  box(x,y,w,h,(on or ui.IsItemActive()) and sel or card)
  txt(x+12,y+(h-18)/2,t,on and mint or white,17)
  return b
 end
 if comparing and ready then
  box(0,0,748,72,dark,15)
  if button('before',8,9,74,54,'До',original) then original=true sync() end
  if button('after',88,9,86,54,'После',not original) then original=false sync() end
  local x=182
  for i,style in ipairs(styles) do
   local w=({86,88,148,101})[i]
   if button('quick'..i,x,9,w,54,style[1],active==i and not original) then choose(i) end
   box(x+10,56,w-20,3,accents[i],1)
   x=x+w+6
  end
  if button('back',635,9,105,54,'В меню') then comparing=false original=false sync() end
  return
 end
 box(0,0,764,492,dark,17)
 box(20,19,4,24,rgb(255,0,0),2)
 txt(34,16,'Visual Control',white,23)
 txt(207,21,'By',rgb(255,0,0),17) txt(234,21,'Edward',rgb(0,255,255),17)
 if button('compare',343,10,130,43,'До / после') and ready then comparing=true original=false sync() end
 if button('enable',482,10,143,43,enabled and 'Включено' or 'Выключено',enabled) and ready then enabled=not enabled change() end
 if button('close',634,10,110,43,'Закрыть') then close() return end
 if diagnostics or not ready then
  box(20,69,724,342,card,12)
  txt(40,86,'Диагностика   /   Visual Control 2.2.3',white,22)
  txt(40,126,ready and 'Timecycle готов' or reason,ready and mint or rgb(255,170,112),19)
  txt(40,163,'Версия игры   '..(diag.exact=='-' and 'неизвестна' or diag.exact)..'     •     '..ffi.arch,white,17)
  txt(40,194,'Профиль движка   '..diag.match..'     •     Проверки   '..diag.blocks..' / 4',white,17)
  txt(40,225,'Загрузчик   '..loader,white,17)
  txt(40,256,'Build ID   '..diag.id,muted,15)
  txt(40,296,'Отчёт сохраняется на телефоне. Отправь файл автору вручную.',muted,16)
  txt(40,326,'config/VisualControl-report.txt',mint,17)
  txt(40,368,reportStatus,white,16)
  if button('report',20,425,342,51,'Сохранить отчёт',true) then saveReport() end
  if button('return',380,425,364,51,ready and 'К настройкам' or 'Закрыть окно') then
   diagnostics=false if not ready then close() end
  end
  return
 end
 for i,style in ipairs(styles) do
  if button('preset'..i,20+(i-1)*183,66,175,49,style[1],active==i) and ready then
   choose(i)
  end
  local x=20+(i-1)*183
  box(x+154,80,9,21,accents[i],4)
  if active==i and enabled then box(x+9,110,156,3,accents[i],1) end
 end
 for i,tab in ipairs(tabs)do
  if button('page'..i,20,126+(i-1)*39,158,36,tab[1],page==i)then page=i fine=i==5 status='' end
 end
 if button('reset',20,446,158,40,'Сбросить') and ready then
  undo={p={unpack(p)},active=active,enabled=enabled}
  p={unpack(default)} enabled=false active=0 change()
 end
 if undo and button('undo',497,446,116,40,'Отменить') then
  p,active,enabled=undo.p,undo.active,undo.enabled
  undo=nil status='' change()
 end
 if page>=2 and page<=7 and not fine then
  local k=({[2]=5,[3]=9,[4]=17,[5]=33,[6]=29,[7]=37})[page]
  local strength=({[2]=12,[3]=14,[4]=15,[5]=40,[6]=25,[7]=32})[page]
  box(204,135,177,46,rgb(p[k],p[k+1],p[k+2]))
  txt(396,148,({[2]='Фильтр',[3]='Небо',[4]='Вода',[5]='Облака',[6]='Горизонт',[7]='Солнце'})[page],white,17)
  if button('fine',561,135,174,46,'Настроить') then fine=true end
  txt(214,148,p[strength]..'%',p[k]+p[k+1]+p[k+2]>395 and dark or white,17)
  local left,wide=207,522
  hit('hue',200,184,540,55)
  local t=hueAt(k)
  if ui.IsItemActive() and ready then
   t=math.max(0,math.min(1,((ui.GetMousePos().x-a.x)/s-left)/wide))
   p[k],p[k+1],p[k+2]=hueRGB(t)
   if p[strength]==0 then p[strength]=50 end
   active=0 enabled=true change()
  end
  for j=0,5 do
   local x=left+wide*j/6
   local c1,c2=rgb(hueRGB(j/6)),rgb(hueRGB((j+1)/6))
   d:AddRectFilledMultiColor(pt(x,195),pt(x+wide/6,228),c1,c2,c2,c1)
  end
  local mark=left+t*wide
  box(mark-4,189,8,45,dark,3)
  box(mark-2,191,4,41,white,2)
  for i,c in ipairs(palette) do
   local x,y=204+((i-1)%8)*67,240+math.floor((i-1)/8)*44
   local r,g,b=math.floor(c/65536),math.floor(c/256)%256,c%256
   if hit('swatch'..i,x,y,62,42) and ready then
    p[k],p[k+1],p[k+2]=r,g,b
    if p[strength]==0 then p[strength]=35 end
    active=0 enabled=true change()
   end
   if p[k]==r and p[k+1]==g and p[k+2]==b then box(x-2,y-2,64,42,mint,10) end
   box(x,y,60,38,rgb(r,g,b),8)
  end
  for i,v in ipairs({0,25,50,75,100}) do
   if button('power'..i,204+(i-1)*107,377,100,49,v..'%',p[strength]==v) and ready then
    p[strength]=v active=0 enabled=true change()
   end
  end
 elseif page~=8 then
  for j,i in ipairs(tabs[page][2])do
   local y=133+59*(j-1)
   local x,w=256,420
   txt(204,y,labels[i],white,16)
   txt(671,y,tostring(p[i])..(hi[i]==255 and '' or '%'),mint,16)
   local new=p[i]
   if button('minus'..i,201,y+18,42,38,'-') then new=math.max(lo[i],p[i]-1) end
   if button('plus'..i,692,y+18,42,38,'+') then new=math.min(hi[i],p[i]+1) end
   hit('slide'..i,x-8,y+15,w+16,42)
   local dragging=ui.IsItemActive()
   if dragging and ready then
    local ratio=math.max(0,math.min(1,((ui.GetMousePos().x-a.x)/s-x)/w))
    new=math.floor(lo[i]+ratio*(hi[i]-lo[i])+.5)
   end
   if ready and p[i]~=new then
     p[i]=new active=0 enabled=true
     if (i==22 or i==23) and p[21]==0 then p[21]=65 end
     if i==27 and p[32]==0 then p[32]=45 end
     if i>=29 and i<=31 and p[25]==0 then p[25]=40 end
     if i>=37 and i<=39 and p[32]==0 then p[32]=45 end
     if (i>=17 and i<=19) and p[15]==0 then p[15]=45 end
     if i>=5 and i<=7 and p[12]==0 then p[12]=25 end
     if i>=9 and i<=11 and p[14]==0 then p[14]=35 end
     change()
   end
   local dx=w*(p[i]-lo[i])/(hi[i]-lo[i])
   box(x,y+33,w,8,card,4)
   if dx>0 then box(x,y+33,dx,8,mint,4)end
   d:AddCircleFilled(pt(x+dx,y+37),(dragging and 14 or 10)*s,white,24)
   d:AddCircleFilled(pt(x+dx,y+37),5*s,mint,16)
  end
  if page==5 then
   
   for j,t in ipairs({'Стоп','Медленно','Обычно','Быстро'}) do
    local rate=({0,35,100,400})[j]
    if button('rate'..j,204+(j-1)*134,376,127,49,t,p[22]==rate) and ready then
     p[22]=rate
     if p[21]==0 then p[21]=65 end
     active=0 enabled=true change()
    end
   end
  end
  if page>=2 and page<=7 then
   if button('palette',196,446,135,40,'Цвета') then fine=false end
   local k=page==4 and 17 or 5
   if page==2 then box(204,379,530,40,rgb(p[k],p[k+1],p[k+2])) end
  end
 else
  txt(205,143,'Мои настройки',white,21)
  for i=1,3 do if button('slot'..i,204+(i-1)*180,184,170,53,'Профиль '..i,slot==i)then slot=i status='' end end
  if button('save',204,250,259,53,'Сохранить')then save(slot)end
  if button('load',475,250,259,53,'Загрузить')then loadProfile(slot)end
  txt(205,327,'Edward Climate',mint,18)
  txt(205,359,'/st 13   день      /st 0   ночь      /sw 15   погода',white,17)
  txt(205,390,'/st off   и   /sw off   возвращают настройки сервера',muted,16)
 end
 box(20,444,724,1,card,0)
 local note=active>0 and styles[active] and styles[active][1] or 'Вручную'
 local compact=fine and page>=2 and page<=7
 if button('diag',619,446,129,40,'Проверка') then diagnostics=true reportStatus='' end
 local caption=not ready and reason or (status~='' and status or note..'   •   '..(enabled and 'Вкл.' or 'Выкл.'))
 if compact and undo then caption=enabled and 'Включено' or 'Выключено' end
 txt(compact and 341 or 204,457,caption,muted,15)
end
local menu=ui.OnFrame(function()return opened end,function()
 local w,h=getScreenResolution()
 local s=math.min(w/794,h/507)
 ui.SetNextWindowPos(V(w/2,comparing and h-55*s or h/2),ui.Cond.Always,V(.5,.5))
 ui.SetNextWindowSize(comparing and V(748*s,72*s) or V(764*s,492*s),ui.Cond.Always)
 ui.PushStyleVar(ui.StyleVar.WindowPadding,V(0,0))
 ui.PushStyleVar(ui.StyleVar.WindowRounding,17*s)
 ui.PushStyleVar(ui.StyleVar.WindowBorderSize,0)
 local F=ui.WindowFlags
 ui.Begin('##VisualControlMobile',nil,F.NoTitleBar+F.NoResize+F.NoMove+F.NoScrollbar+F.NoScrollWithMouse+F.NoSavedSettings)
 local ok,err=pcall(panel,s)
 ui.End() ui.PopStyleVar(3)
 if not ok then close() print('[Visual Control] '..tostring(err)) end
end)
menu.LockPlayer=true
function main()
 repeat wait(100) until isSampAvailable()
 local base
 if type(createDirectory)=='function' and type(doesDirectoryExist)=='function' then
  local cfg=getWorkingDirectory()..'/config'
  if not doesDirectoryExist(cfg) then pcall(createDirectory,cfg) end
 end
 loader=loaderInfo()
 base,angle,version=findEngine()
 if base then
  for i=1,30 do
   if capture(base) then ready=true break end
   wait(250)
  end
 end
 print('[Visual Control 2.2.3] '..diag.kind..' '..diag.match..' '..(ready and 'OK' or reason))
 if ready then loadProfile(0) end
 local function toggleMenu() if opened then close() else diagnostics=false opened=true end end
 sampRegisterChatCommand('vcontrol',toggleMenu)
 sampRegisterChatCommand('vc',toggleMenu)
 sampRegisterChatCommand('ecdiag',function()
  comparing=false original=false diagnostics=true opened=true sync() saveReport()
 end)
 sampAddChatMessage('{FF0000}| {FFFFFF}Visual Control \231\224\227\240\243\230\229\237 {C0C0C0}/vc | /vcontrol {FF0000}By {00FFFF}Edward',-1)
 while true do
  wait(0)
  if requested then apply() end
  if comparing and not ready then comparing=false original=false end
  if ready then rotate(getGameTimer()) end
  if dirty and math.abs(getGameTimer()-changedAt)>450 then save(0) end
 end
end
function onScriptTerminate(scr)
 if scr==thisScript() then
  restore()
  if dirty then save(0) end
 end
end
