script_name('Bank Menu')
script_author('Edward')
script_version('1.0.5')

local imgui = require 'mimgui'
local encoding = require 'encoding'
local ffi = require 'ffi'
encoding.default = 'CP1251'
local u8 = encoding.UTF8
local sampev = require 'samp.events'

local COMMAND = 'bank'

local WinState = imgui.new.bool(false)
local S = 1
local DW, DH = 1271, 725

local ICON_B64 = [==[
T1RUTwAJAIAAAwAQQ0ZGIOS+FNYAAACkAAATaE9TLzJi6FqSAAAU4AAAAGBjbWFwKCk5ngAAFtwAAAEUaGVhZDISKB0AABQMAAAANmhoZWEEPAJWAAAUvAAA
ACRobXR4OAAAcgAAFEQAAAB4bWF4cAAeUAAAAACcAAAABm5hbWUeBTjiAAAVQAAAAZxwb3N0AAMAAAAAF/AAAAAgAABQAAAeAAABAAQCAAEBARdGb250QXdl
c29tZTdGcmVlLVNvbGlkAAEBAVP4NwD4OAH4OAwA+DkC+DoD+DsEHuUaLwwDHiWm/wwEHhlTElyfi4seGVMSXJ+LiwwHiw0e56VJmZf/HuEo/x5kCl8eUSof
BfgfD5EcE2IS+CYRACEBAQUJDREVGR0hJSktMTU5PUFFSU1RVVldYWVpbXKkvtfq72kxMzZpNDM0aTQzOWk0NDBpNDQ4aTQ5M2k0OTZpNTAyaTUwNGk1MDhp
NTExaTU0NWk1NjJpNTkzaTY0NWk2NzlpNjgyaTcwN2k3MTFpNzE3aTczM2k4NjJpODkyaTkwM2k5MDZpOTEwaTk4NWkxMDIwVmVyc2lvbiA4OTkuMDExNzE4
NzUgKEZvbnQgQXdlc29tZSB2ZXJzaW9uOiA3LjMuMSlDb3B5cmlnaHQgKGMpIEZvbnQgQXdlc29tZUZvbnQgQXdlc29tZSA3IEZyZWUgU29saWRGb250IEF3
ZXNvbWUgNyBGcmVlU29saWQAAAEADAABhxsAHgIAAQAEAGMBJQGMAnQC5gNFA8oEOgSJBNkFAwV/Bg0Gpgb/CB0IvAleCh8LIgvgDKENIw24Dh8PUQ+rEHoR
kPswDi/3lPgUFYudfZl5iwh5i319i3kIi/s0Bfs0iwV5i319i3kIi3mZfZ2LCPc0iwWL+zQFi3mZfZ2LCJ2LmZmLnQiL9zQF9zSLBZ2LmZmLnQiLnX2ZeYsI
+zSLBYv3NAUOy/g0FWiLbm6LaAiL+9QFi2iobq6LCIt5mX2diwidi5mZi50I95SLBYt5mX2diwidi5mZi50IrouoqIuuCIv31AWLrm6oaIsI/BSLBfdU+3QV
i65uqGiLCGiLbm6LaAiLaKhurosIrouoqIuuCPtUixWL0sTE0osI0ovEUotECItEUlJEiwhEi1LEi9II+BS7FYt5gXx9ggiLPQWLfoCAfosIfouAlouYCIvZ
BX2UgZqLnQiLpaGhpYsIpougdYtxCA77MML4CxV/l3aLf38Ifn6Ld5h+CPcd+x0F+x37HQV+fot3mH4Il3+gi5eXCPce9x4F9x37HgWXf6CLl5cImJiLn36Y
CPsd9x0F9x33HQWYmIuffpgIf5d2i39/CPsd+x4F+x73HgUO91f4ShWOmpiWmosIx4sFmouZgI58CJlFBZmFmISXggjPoQWakJqFk34IqVcFkn6Jen+BCFZc
BYyDi4SLgwiLg4uEioMIwFwFl4GNeoR+CG1XBYN+fIV8kAhHoQV/gn6DfYUIfUUFiH1+gHuLCFCLBXuLfpaImQh90QV9kX6Tf5QIR3UFfIZ7kYSYCG2/BYOY
jpyWlQjBugWKk4qSi5MIi5OMkoyTCFW6BYCViJyTmAipvwWSmJuRmoYIznUFl5SZkpmSCJnQBcj72hW3i6+vi7cIi7dnr1+LCF+LZ2eLXwiLX69nt4sIDveq
+EsVf5d4i35/CPt0+2QFgoKHfZB/CJB/l4OYiwibiwWL+0QFi2iobq6LCPe0iwWui6ioi64Ii/dEBZuLBZiLl5OQlwiQl4eZgpQI+3T3ZAVl+8sVq4sFpoug
dYtxCIsrBfsUiwWL6wWLpaGhpYsIDvsw9xT39BWLSwX3FIsFi8sFi65uqGiLCGiLbm6LaAhLSxWLywWL0sTE0osI0ovEUotECItLBa6LqG6LaAiL+3QFi2hu
bmiLCPuUiwVoi26oi64Ii/d0BYuuqKiuiwgO95RLFfchi/cH9weL9yEIi/ch+wf3B/shiwj7IYv7B/sHi/shCIv7IfcH+wf3IYsIc/c8FYvLBUuLBX6LgJaL
mAiLmJaWmIsIy4sFi8sFi5iWlpiLCJiLloCLfgiLSwXLiwWYi5aAi34Ii36AgH6LCEuLBYtLBYt+gIB+iwh+i4CWi5gIDveUSxX7IYv7B/cHi/chCIv3IfcH
9wf3IYsI9yGL9wf7B4v7IQiL+yH7B/sH+yGLCPcK+AIVgJN8iYSACPsM+zgFV78FgpR7i4KCCIKBi3yUggjTQwWQhpKIkowIkouRj4+RCPcc908Fk5WJmoCT
CA74i/c9FZeYi59/mAj7NPc0BX6Xd4t+fwh/fot3l34I9SIF/AeLBXmLfX2LeQiLeZl9nYsI+AeLBSEiBX9+i3eXfgiYf5+LmJcI9zT3NAUO+zD3PVQVmH+f
i5iXCPc09zQFl5iLn3+YCH6Xd4t+fwgiIQWL+AcFi519mXmLCHmLfX2LeQiL/AcFIvUFfpd3i35/CH9+i3eXfgj3NPs0BQ4vi/dUFYudmZmdiwj4FIsFnYuZ
fYt5CIt5fX15iwj8FIsFeYt9mYudCA74a/hNFZKRlI6UiAiUh5KCi4EIi/tPBYv7F/sAIfsXiwg+i0m8c9EIZ2x1XotYCIt+gIB+iwh+i4CWi5gIi9axzcWy
CK6itpi1iwjbiwWYi5aWi5gIi5iAln6LCDuLBWOLZoJpewii0c2+2YsIzYu9oayhCJ6Ym5qanAgOi/fUFYtrBfiUiwWLqwWLrm6oaIsI/BSLBWiLbm6LaAiL
OxWL+0QFi2iobq6LCPgUiwWui6ioi64Ii/dEBfyUiwXL+ywVi5iWlpiLCLuLBZiLloCLfgiLfoCAfosIW4sFfouAlouYCPckixWLmJaWmIsIy4sFmIuWgIt+
CIt+gIB+iwhLiwV+i4CWi5gIDvdc+CQV9wSLBY+Lj4eLhwiLYwX7FIsFi7MFi4+Pj4+LCFODFYtjBTuLBWiLbm6LaAiLKwX4lIsFi+sFi65uqGiLCDuLBYuz
BYuqcqRsiwj7BIsFbItycotsCPgE+4wV+1SLBYt7BYt5fX15iwhLiwV5i32Zi50Ii5sF+1SLBYv7BAWLaKhurosI+BSLBa6LqKiLrgiL9wQFDi/35/heFZeC
j3yGfQg8+1gF9yWLBZmLl4OPfgiQfod9gYII+7T7hAV/gnuKf5QIf5SHmpCZCNr3WAX7JYsFfot/k4aYCIaYj5mWlAj3tPeEBZaUm4yXgggO93T4VBWui6h1
i3EIi4GHgYODCISEhoOLgQiLfJd/mosIuIsFpougdYtxCIteBYt8l3+aiwiVi5OQkpIIk5KVkJWLCKaLoG6LaAiLaHZucIsIgYuBj4OTCISSg5CBiwh8i39/
i3wIi/sBBYtwdnZwiwhSiwV+i4GVi5gIi5SRk5KRCJeUkpeLmAiLpW6haIsIaItudYtxCIt+kn+XggiShZGDi4IIi36BgX6LCPsNiwVxi3Wgi6YIi/cNBYuY
lZWYiwiUi5SFkIQIlH+XhJiLCKaLoKiLrgiLrnaocIsIfot/hIJ/CIaEg4WBiwh+i4GVi5gIi8QFi6WhoaWLCPcBiwWai5eXi5oIi5WGk4SSCISThpWLlQiL
paihrosIDi/3BPg0FXmLfX2LeQiL+2QFY4sFfouAgIt+CIt+loCYiwiziwWLWwVjiwV+i4CAi34Ii36WgJiLCLOLBYtrBYt5mX2diwidi5mZi50Ii6sF9yyL
BZiLlpaLmAiLmICWfosI+yyLBYu7BfcEiwXbi8vLi9sIi9pLzDuLCPskiwX3JPt0FfsEiwWL9zQF9wSLBbeLr2eLXwiLX2dnX4sIDvswi/gUFYuuqKiuiwj3
KosFnIubhJd/CPUhBZd/knqLegiL+6kFi2hubmiLCPuUiwVoi26oi64Ii/gUBfdkkBWLLgWLfpaAmIsI6YsF+wr3CQUz+1kVfouAgIt+CIt+loCYiwj3JIsF
mIuWlouYCIuYgJZ+iwj7JIsFiysVfouAgIt+CIt+loCYiwj3JIsFmIuWlouYCIuYgJZ+iwj7JIsFDvek+EAVgZB/i4GGCPt0+xQFf4SEfI99CI99mIGZiwir
iwWL+2QFi4sFWGUFg4WGgYuBCIt5mX2diwj4VIsFnYuZmYudCIuVhpWDkQhYsQWL92QFq4sFmouXlY+ZCI+ZhJp/kgj7dPcUBfcU+1AVi/tkBUuLBYv3ZAXL
iwX7BIsVi/tkBUuLBYv3ZAXLiwX7BIsVi/tkBUuLBYv3ZAXLiwXb9wQVnYuZfYt5CIt5fX15iwh5i32Zi50Ii52ZmZ2LCA77MMv4VBVoi25ui2gIi/wUBYto
qG6uiwj3lIsFrouoqIuuCIv4FAWLrm6oaIsI+5SLBfcE+/QVq4sFnYuZfYt5CIs7BSuLBYvbBYudmZmdiwg794QVi5SSkpSLCKuLBZSLkoSLggiLawWLgoSE
gosIa4sFgouEkouUCIurBfckmxWriwWUi5KEi4IIi2sFi4KEhIKLCGuLBYKLhJKLlAiLqwWLlJKSlIsI+yT7JBWLlJKSlIsIq4sFlIuShIuCCItrBYuChISC
iwhriwWCi4SSi5QIi6sF9ySbFauLBZSLkoSLggiLawWLgoSEgosIa4sFgouEkouUCIurBYuUkpKUiwgO9xv33xVxQAX3uosFcdYFhpd/lH6LCPtKiwV+i3+C
hn8ILDsVrvAFmLGwpbOLCPdKiwWzi7BxmGUIriYFo4KbdItwCIv7VAWLeX19eYsIa4sFeYt9mYudCIurBfvUiwWLawWLeX19eYsIa4sFeYt9mYudCIv3VAWL
ppuio5QI4yAVi519mXmLCHmLfX2LeQiLeZl9nYsInYuZmYudCPe0axWdi5mZi50Ii519mXmLCHmLfX2LeQiLeZl9nYsIDq/3tPgUFfWL4TWLIQiLITU1IYsI
SotRq2i9CIGad459gQh8gYh3lX0IuUjYYOKLCPchi/cH9weL9yEIi/ch+wf3B/shiwg1i0BhXEoIi6YFi519mXmLCHmLfX2LeQiL+wQFi3mZfZ2LCKSLBYuL
jIuLiwjhiwWdi5mZi50Ii519mXmLCGWLBazEybLSiwijMxWLmICWfosIfouAgIt+CIsjBYuFjoSPhwjTQwWUgpuLlJQIlJSLm4KUCErMBYvpBQ6j95QV9ySL
BZWLlJGOlAiPlImVhJIIXLoF18X3AYbQRgjWQIv7DkBACEBA+w6LQNYIgZWCl4SWCIGaeJB8gQh8goZ3lXwIlXuWfJl+CO8n9zaL7+8I7++L9zYn7wgt6fsq
kSc3CFe/BYSSgY2ChwiCh4WDi4EIi/skBYt+loCYiwgO+Iv3vRUrKwWBgn6If5AIf5CDl4uYCIvLBfvUiwV5i32Zi50Ii52ZmZ2LCPfUiwWLywWLmJOXl5AI
l5CZiJSCCOsrBZd+i3d/fgj8Ivv0FSvrBX+Yi5+XmAjr6wWVlJiOl4YIl4aTf4t+CItLBffUiwWdi5l9i3kIi3l9fXmLCPvUiwWLSwWLfoN/f4YIf4Z+joGU
CA77MJv4FBWLrqiorosI93SLBa6LqG6LaAiL/BQFi2hubmiLCPt0iwVoi26oi64Ii/gUBcuLFYv7xAX3dIsFi/fEBft0iwX3BPwsFZ2LmZmLnQiLnX2ZeYsI
eYt9fYt5CIt5mX2diwgOy/gUFWiLbm6LaAiL+5QFi2iobq6LCPgUiwWui6ioi64Ii/eUBYuubqhoiwj8FIsF91Q7FcmLvVmLTQiLTVlZTYsITYtZvYvJCIvJ
vb3Jiwj7VGMVi7sFi4+Pj4+LCLuLBY+Lj4eLhwiHbnR0bocIh4uHj4uPCIv7JBWLj4+Pj4oIqIiidI9uCIuHh4eHiwhbiwWHi4ePi48Ii7sF+Az3HBVuj3Si
iKgIio+Pj4+LCLuLBY+Lj4eLhwiLWwWLh4eHh4sIk/scFYtbBYuHh4eHiwhbiwWHi4ePjI8IjqiioqiOCI+Mj4eLhwj7ZPcgFYCLgoKLgAiLgZKDlIkIi1sF
h4sFgIuCgouACIuAlIKWiwi7iwWWi5SUi5YIi5aClICLCIeLBYvPBYuWgpSAiwh7iwUO95T4VBWQi4+Kj4kI91E7BaGCm3WLcQiLKGL7SvtAOQh6g3eLe5MI
+0HdY/dKiu4Ii6WboaGUCPdR2wWPjY+MkIsIi0gVi/wOBfcezrD3KIzjCPtE1gWLiwUOr/e0+HQVwIu2YItWCItWYGBWiwhWi2C2i8AIi8C2tsCLCPuE++QV
i9G6yNGtCKRiuW+/iwjDi7uro7kIm5aekqCLCJ+LBZWLk4GIgQh6RwWVfpN+kX0IoYsFmIuWgIt+CIv7BAWLfoCAfosIY4sFe3V1eXGACItuBYt5fX15iwhq
iwV9i36Uh5kIhKQFOYsFhHIFh31+gn2LCGqLBXmLfZmLnQiLqAVTpGPDi80I+Ax7FZiLlpaLmAiLmICWfosIfouAgIt+CIt+loCYiwgO9xT39BWLmwWLt+Gv
9YsI9YvhZ4tfCIt7BYtsYnFOfQiJjoiOiY0Ie5t3lnaUCGGcVZVRiwh1i3aJdokIi4yLjIuNCPfE+5UVi7kFmo+ZkJiQCJiRmJGXkwiLfAWLcGxzWn0Ii+sV
i6wFi4+LkIqPCJuPmZCYkAiYkZiRl5MIi3wFi3BsdFp8CPxEnBWLmwWLt+Gv9YsI9YvhZ4tfCIt7BYtfNWchiwghizWvi7cI+BQrFYtfNWchiwghizWvi7cI
i5oFl4OYhZiFCLV6wYHFiwjFi8GVtZwImJGYkZeTCIt8BYs6FYt8BYtfNWchiwghizWvi7cIi5oFl4OYhZiFCLV6wYHFiwjFi8GVtZwImJGYkZeTCA74lBT4
sBUAAQAAA4MDAO5Sh1FfDzz1AAsCAAAAAADme/JQAAAAAOZ78lD/+f+AAoACAAAAAAgAAgAAAAAAAAGAAAABwAAAAgAAAAGAAAACAAACAgAAAAGAAAACAAAA
AgAAAAIAAAABgAAAAcAAAAIAAAACAAAAAgAAAAHAAAACAAAAAcAAEAGAAAACAAAAAYAAAAIAAAACQAAQAgAAAAIAAAABgAAQAgAAAAIAABACQAAwAgAAAAAB
AAABwP/AAAACgP/4//cCgQABAAAAAAAAAAAAAAAAAAAAHgAEAfwDhAAFAAACAAIAAAAAQAIAAgAAAAEAABkAhAAAAgAJAwAAAAAAAAAAAAEQAAAAAAAAAAAA
AABBV1NNAYAAK/UeAcD/wAAAAcAAQAAAAAEAAAAAAgACAAAAACAAAAAAAAcAWgADAAEECQAAADQAAAADAAEECQABADIANAADAAEECQACAA4AZgADAAEECQAD
AD4AdAADAAEECQAEADIANAADAAEECQAFAGQAsgADAAEECQAGACwBFgBDAG8AcAB5AHIAaQBnAGgAdAAgACgAYwApACAARgBvAG4AdAAgAEEAdwBlAHMAbwBt
AGUARgBvAG4AdAAgAEEAdwBlAHMAbwBtAGUAIAA3ACAARgByAGUAZQAgAFMAbwBsAGkAZABSAGUAZwB1AGwAYQByAEYAbwBuAHQAIABBAHcAZQBzAG8AbQBl
ACAANwAgAEYAcgBlAGUAIABTAG8AbABpAGQALQA3AC4AMwAuADEAVgBlAHIAcwBpAG8AbgAgADgAOQA5AC4AMAAxADEANwAxADgANwA1ACAAKABGAG8AbgB0
ACAAQQB3AGUAcwBvAG0AZQAgAHYAZQByAHMAaQBvAG4AOgAgADcALgAzAC4AMQApAEYAbwBuAHQAQQB3AGUAcwBvAG0AZQA3AEYAcgBlAGUALQBTAG8AbABp
AGQAAAACAAAAAwAAABQAAwABAAAAFAAEAQAAAAA8ACAABAAcACvixfAN8BPwFfAj8FXwWPBh8GPwaPBs8J3wsfDn8S7xWPFc8ZzxrfG58dry6vNi883z0fPt
9NP1Hv//AAAAK+LF8A3wE/AV8CPwVfBY8GHwY/Bo8GzwnfCx8OfxLvFY8VzxnPGt8bnx2vLq82LzzfPR8+300/Ue////1h09D/YP8Q/wD+MPsg+wD6gPpw+j
D6APcA9dDygO4g65DrYOdw5nDlwOPA0tDLYMTAxJDC4LSQr/AAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA==
]==]

local function b64decode(s)
    local chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    local map = {}
    for i = 1, 64 do map[chars:byte(i)] = i - 1 end
    s = s:gsub('%s', '')
    local len = #s
    local pad = (s:sub(-2) == '==') and 2 or ((s:sub(-1) == '=') and 1 or 0)
    local out = {}
    for i = 1, len, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        a, b, c, d = map[a] or 0, map[b] or 0, map[c] or 0, map[d] or 0
        local v = a * 262144 + b * 4096 + c * 64 + d
        out[#out + 1] = string.char(math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256)
    end
    local str = table.concat(out)
    return str:sub(1, #str - pad)
end

local textRanges = ffi.new('ImWchar[13]', { 0x0020, 0x007E, 0x00A0, 0x00FF, 0x0400, 0x045F, 0x2013, 0x2026, 0x20AC, 0x20AC, 0x2116, 0x2116, 0 })
local iconRanges = ffi.new('ImWchar[5]', { 0x002B, 0x002B, 0xE000, 0xF8FF, 0 })

local TSIZES = { 20, 12, 14.5, 17, 26, 34, 46, 54 }
local ISIZES = { 26, 14, 18, 22, 32, 40, 54 }
local textFonts, iconFonts = {}, {}
local iconSet = nil

local function bucket(list, size)
    local target = math.max(size * S, 1)
    local best, bd
    for _, e in ipairs(list) do
        local d = math.abs(math.log(target / e.px))
        if not bd or d < bd then best, bd = e, d end
    end
    return best
end

local function wdir()
    local ok, wd = pcall(getWorkingDirectory)
    return ok and wd or '.'
end

local MOBILE = (MONET_VERSION ~= nil) or (wdir():sub(1, 1) == '/')
local INPUT_TOP = MOBILE

local cfg = { scale = MOBILE and 0.9 or 0.65, escMenu = true, noAuto = false }

local function cfgPath() return wdir() .. '/config/BankMenu.cfg' end

local function saveCfg()
    pcall(function()
        local fh = io.open(cfgPath(), 'w')
        if not fh then return end
        fh:write('scale=', string.format('%.2f', cfg.scale), '\n')
        fh:write('escMenu=', cfg.escMenu and 1 or 0, '\n')
        fh:write('noAuto=', cfg.noAuto and 1 or 0, '\n')
        fh:close()
    end)
end

local function loadCfg()
    pcall(function()
        local fh = io.open(cfgPath(), 'r')
        if not fh then return end
        for ln in fh:lines() do
            local k, v = ln:match('^(.-)=(.*)$')
            if k then
                if k == 'scale' then
                    local n = tonumber(v)
                    if n then cfg.scale = math.max(0.4, math.min(1.0, n)) end
                elseif k == 'noAuto' then cfg.noAuto = (v == '1')
                end
            end
        end
        fh:close()
    end)
end

pcall(createDirectory, wdir() .. '/config')
loadCfg()

local function textFontPaths()
    local wd = wdir()
    local list = {
        wd .. '/resource/fonts/BankMenu.ttf',
        wd .. '/config/BankMenu.ttf',
        wd .. '/resource/fonts/arialbd.ttf',
        wd .. '/resource/fonts/arial.ttf',
        '/system/fonts/Roboto-Medium.ttf',
        '/system/fonts/Roboto-Regular.ttf',
        '/system/fonts/RobotoStatic-Regular.ttf',
        '/system/fonts/NotoSans-Regular.ttf',
        '/system/fonts/DroidSans.ttf',
    }
    local ok2, win = pcall(getFolderPath, 0x14)
    if ok2 and win then
        list[#list + 1] = win .. '\\arialbd.ttf'
        list[#list + 1] = win .. '\\arial.ttf'
    end
    return list
end

local function loadSizes(fonts, path, sizes, ranges, S0, out)
    for _, sz in ipairs(sizes) do
        local px = math.max(math.floor(sz * S0 + 0.5), 8)
        local ok, f = pcall(function() return fonts:AddFontFromFileTTF(path, px, nil, ranges) end)
        if ok and f ~= nil then out[#out + 1] = { size = sz, font = f, px = px } end
    end
end

imgui.OnInitialize(function()
    imgui.GetIO().IniFilename = nil
    local fonts = imgui.GetIO().Fonts
    local sw, sh = getScreenResolution()
    local S0 = math.min(sw * 0.96 / DW, sh * 0.94 / DH) * cfg.scale
    local wd = wdir()

    for _, path in ipairs(textFontPaths()) do
        if doesFileExist(path) then
            loadSizes(fonts, path, TSIZES, textRanges, S0, textFonts)
            if #textFonts > 0 then break end
        end
    end

    local faPath = wd .. '/resource/fonts/fontawesome-webfont.ttf'
    if doesFileExist(faPath) then
        loadSizes(fonts, faPath, ISIZES, iconRanges, S0, iconFonts)
        if #iconFonts > 0 then iconSet = 'fa4' end
    end
    if #iconFonts == 0 then
        local ok = pcall(function()
            local data = b64decode(ICON_B64)
            local target
            for _, p in ipairs({ wd .. '/config/BankMenu_icons.ttf', wd .. '/BankMenu_icons.ttf' }) do
                local fh = io.open(p, 'wb')
                if fh then fh:write(data); fh:close(); target = p; break end
            end
            if target then loadSizes(fonts, target, ISIZES, iconRanges, S0, iconFonts) end
        end)
        if ok and #iconFonts > 0 then iconSet = 'fa7' end
    end
end)

local function K(r, g, b, a) return { r, g, b, a or 255 } end
local function pk(t) return math.floor(t[4]) * 16777216 + math.floor(t[3]) * 65536 + math.floor(t[2]) * 256 + math.floor(t[1]) end
local function c(r, g, b, a) return pk({ r, g, b, a or 255 }) end
local function mixt(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t }
end
local function lt(t, d) return { math.min(t[1] + d, 255), math.min(t[2] + d, 255), math.min(t[3] + d, 255), t[4] } end

local COL = {
    white   = c(246, 244, 253),
    gray    = c(170, 162, 196),
    gold    = c(232, 188, 104),
    goldT   = c(44, 30, 8),
    green   = c(98, 218, 134),
    red     = c(242, 94, 106),
    purpleL = c(178, 148, 255),
}

local PANEL = { top = K(48, 40, 88), bot = K(28, 23, 54), bt = K(104, 86, 170), bb = K(50, 42, 92) }

local ST = {
    dark   = { top = K(62, 53, 106), bot = K(38, 32, 72), bt = K(110, 94, 178), bb = K(62, 52, 112) },
    purple = { top = K(138, 108, 238), bot = K(86, 60, 174), bt = K(184, 158, 255), bb = K(112, 84, 204), glow = K(140, 100, 255) },
    gold   = { top = K(248, 218, 134), bot = K(198, 148, 66), bt = K(255, 238, 176), bb = K(226, 180, 92), glow = K(255, 200, 100) },
}

local dl, ox, oy = nil, 0, 0
ST.off = { top = K(46, 42, 68), bot = K(33, 30, 54), bt = K(74, 68, 106), bb = K(48, 44, 76) }

local function V(x, y) return imgui.ImVec2(ox + x * S, oy + y * S) end

local function gradRect(x, y, w, h, r, c1, c2)
    local sx, sy = ox + x * S, oy + y * S
    dl:AddRectFilled(imgui.ImVec2(sx, sy), imgui.ImVec2(sx + w * S, sy + h * S), pk(mixt(c1, c2, 0.5)), math.min(r, w / 2, h / 2) * S)
end

local function solidRound(x, y, w, h, r, col)
    dl:AddRectFilled(V(x, y), V(x + w, y + h), col, r * S)
end

local function shadow(x, y, w, h, r, k)
    solidRound(x - 3, y + 2, w + 6, h + 5, r + 3, c(4, 2, 14, 60 * (k or 1)))
end

local function glow(x, y, w, h, r, col, k)
    solidRound(x - 4, y - 4, w + 8, h + 8, r + 4, pk({ col[1], col[2], col[3], 36 * k }))
end

local function panel(x, y, w, h, r, st)
    st = st or PANEL
    shadow(x, y, w, h, r, 1)
    gradRect(x, y, w, h, r, st.bt, st.bb)
    gradRect(x + 1.5, y + 1.5, w - 3, h - 3, r - 1.5, st.top, st.bot)
end

local function line(x1, y1, x2, y2, col, th)
    dl:AddLine(V(x1, y1), V(x2, y2), col, (th or 2) * S)
end

local function circf(cx, cy, r, col)
    dl:AddCircleFilled(V(cx, cy), r * S, col, 32)
end

local function tri(x1, y1, x2, y2, x3, y3, col)
    dl:AddTriangleFilled(V(x1, y1), V(x2, y2), V(x3, y3), col)
end

local function textWidth(str, size)
    return imgui.CalcTextSize(str).x * size / imgui.GetFontSize()
end

local function lineH(size)
    return imgui.CalcTextSize('Ay').y * size / imgui.GetFontSize()
end

local function putText(font, px, p, col, str)
    local ok = pcall(function() dl:AddTextFontPtr(font, px, p, col, str) end)
    if not ok then dl:AddText(p, col, str) end
end

local function text(str, x, y, size, col, align, bold, shad)
    local w = textWidth(str, size)
    if align == 'c' then x = x - w / 2 elseif align == 'r' then x = x - w end
    local tf = bucket(textFonts, size)
    local font = tf and tf.font or imgui.GetFont()
    local px = size * S
    if shad then putText(font, px, V(x, y + size * 0.07), c(0, 0, 0, 120), str) end
    putText(font, px, V(x, y), col, str)
    if bold then putText(font, px, V(x + 0.6, y), col, str) end
end

local function textM(str, x, cy, size, col, align, bold, shad)
    text(str, x, cy - lineH(size) / 2, size, col, align, bold, shad)
end

local function linesM(str, x, cy, size, col, align, bold, lh)
    lh = lh or size * 1.25
    local arr = {}
    for ln in (str .. '\n'):gmatch('(.-)\n') do arr[#arr + 1] = ln end
    local y0 = cy - (#arr * lh) / 2 + (lh - lineH(size)) / 2
    for i, ln in ipairs(arr) do text(ln, x, y0 + (i - 1) * lh, size, col, align, bold) end
end

local function u8char(cp)
    if cp < 0x80 then return string.char(cp) end
    if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64) end
    return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

local CP7 = {
    bank = 0xF19C, home = 0xF015, card = 0xF09D, cash = 0xF3D1, plusc = 0xF055, transfer = 0xF362,
    history = 0xF1DA, bolt = 0xF0E7, phone = 0xF3CD, shield = 0xF3ED, car = 0xF1B9, brief = 0xF0B1,
    building = 0xF1AD, leaf = 0xF06C, doc = 0xF15C, coins = 0xF51E, checkc = 0xF058, down = 0xF063,
    right = 0xF061, plus = 0x2B, close = 0xF00D, vault = 0xE2C5, ruble = 0xF158, lock = 0xF023,
    gear = 0xF013, puzzle = 0xF12E, minus = 0xF068, undo = 0xF2EA,
}
local CP4 = {
    bank = 0xF19C, home = 0xF015, card = 0xF09D, cash = 0xF0D6, plusc = 0xF055, transfer = 0xF0EC,
    history = 0xF1DA, bolt = 0xF0E7, phone = 0xF10B, shield = 0xF132, car = 0xF1B9, brief = 0xF0B1,
    building = 0xF1AD, leaf = 0xF06C, doc = 0xF15C, coins = 0xF155, checkc = 0xF058, down = 0xF063,
    right = 0xF061, plus = 0xF067, close = 0xF00D, vault = 0xF023, ruble = 0xF158, lock = 0xF023,
    gear = 0xF013, puzzle = 0xF12E, minus = 0xF068, undo = 0xF0E2,
}
local G = nil
local natCache = {}

local function glyphs()
    if not G then
        G = {}
        local map = (iconSet == 'fa4') and CP4 or CP7
        for k, v in pairs(map) do G[k] = u8char(v) end
    end
    return G
end

local function nat(name, f)
    local key = f.size .. name
    local e = natCache[key]
    if not e then
        imgui.PushFont(f.font)
        local sz = imgui.CalcTextSize(glyphs()[name])
        imgui.PopFont()
        e = { sz.x, sz.y }
        natCache[key] = e
    end
    return e[1], e[2]
end

local function ico(name, x, cy, size, col, align, withGlow)
    local f = bucket(iconFonts, size)
    local g = glyphs()[name]
    if not f or not g then return end
    local bw, bh = nat(name, f)
    local k = size / f.px
    local w, h = bw * k, bh * k
    if align == 'l' then x = x + w / 2 elseif align == 'r' then x = x - w / 2 end
    putText(f.font, size * S, V(x - w / 2, cy - h / 2), col, g)
end

local function iconWidth(name, size)
    local f = bucket(iconFonts, size)
    if not f or not glyphs()[name] then return 0 end
    local bw = nat(name, f)
    return bw * size / f.px
end

local function iconLabel(cx, cy, name, label, size, col, icol, gap, isize)
    isize = isize or size * 1.15
    gap = gap or 10
    local iw = iconWidth(name, isize)
    local tw = textWidth(label, size)
    local x0 = cx - (iw + gap + tw) / 2
    ico(name, x0, cy, isize, icol or col, 'l')
    textM(label, x0 + iw + gap, cy, size, col, 'l', true)
end

local function money(str, x, cy, size, col, bold)
    textM(str, x, cy, size, col, 'l', bold, bold)
    local w = textWidth(str, size)
    if #iconFonts > 0 then
        ico('ruble', x + w + size * 0.14, cy + size * 0.02, size * 0.78, col, 'l')
    else
        textM('P', x + w + size * 0.14, cy, size, col, 'l', bold)
    end
end

local CHAT_PREFIX = '{FF3333}| {00FFFF}Bank Menu {FFFFFF}'
local function chatRaw(msg)
    sampAddChatMessage(u8:decode(CHAT_PREFIX .. msg), -1)
end
local function gray(m)
    local core, tail = m:match('^(.-%w)([^%w]*)$')
    return '{C0C0C0}' .. core .. '{FFFFFF}' .. tail
end
local function chat(msg)
    if not msg:find('{%x%x%x%x%x%x}') then
        msg = msg:gsub('%d[%d :%.]*', gray)
        msg = msg:gsub('/%a+', gray)
    end
    chatRaw(msg)
end

local DBG = { file = true, chat = false }
local DBG_T0, DBG_C0 = os.time(), os.clock()
local function dbg(msg)
    if DBG.file then
        pcall(function()
            local path = wdir() .. '/config/BankMenu_debug.log'
            local fh = io.open(path, 'a')
            if fh and fh:seek('end') > 1500000 then fh:close(); fh = io.open(path, 'w') end
            if fh then
                local ts = DBG_T0 + (os.clock() - DBG_C0)
                fh:write(os.date('%H:%M:%S', math.floor(ts)), string.format('.%03d ', math.floor((ts % 1) * 1000)), msg, '\n')
                fh:close()
            end
        end)
    end
    if DBG.chat then chat('dbg: ' .. msg) end
end

local ACTIONS = {}
local blocked = false

local function onClick(label, id)
    if label == 'Закрыть' then WinState[0] = false end
    if ACTIONS[id] then ACTIONS[id]() end
end

local BTN_R = 8

local function btn(id, label, x, y, w, h, r, st)
    r = math.min(r, BTN_R)
    local clicked, hov, act = false, false, false
    if not blocked then
        imgui.SetCursorScreenPos(V(x, y))
        clicked = imgui.InvisibleButton('##' .. id, imgui.ImVec2(w * S, h * S))
        hov, act = imgui.IsItemHovered(), imgui.IsItemActive()
    end
    local off = act and 1.5 or 0
    local d = act and -14 or (hov and 12 or 0)
    if st.glow and not act then glow(x, y, w, h, r, st.glow, hov and 1.5 or 1) end
    gradRect(x, y + off, w, h, r, lt(st.bt, d), lt(st.bb, d))
    gradRect(x + 1.5, y + 1.5 + off, w - 3, h - 3, r - 1.5, lt(st.top, d), lt(st.bot, d))
    if clicked then onClick(label, id) end
    return off, clicked
end

local function ghost(id, label, x, y, w, h, r)
    r = math.min(r, BTN_R)
    if blocked then return end
    imgui.SetCursorScreenPos(V(x, y))
    local clicked = imgui.InvisibleButton('##' .. id, imgui.ImVec2(w * S, h * S))
    if imgui.IsItemActive() then
        solidRound(x, y, w, h, r, c(150, 120, 255, 60))
    elseif imgui.IsItemHovered() then
        solidRound(x, y, w, h, r, c(150, 120, 255, 30))
    end
    if clicked then onClick(label) end
end

local function tile(t)
    return {
        top = lt(t, 22), bot = { t[1] * 0.78, t[2] * 0.78, t[3] * 0.78, 255 },
        bt = lt(t, 62), bb = lt(t, 30),
    }
end

local TAXES = {
    { 'tax_realty',   'Налог на дома',     'Налог\nна дома',     'home',     740, 161, 226, K(78, 44, 62) },
    { 'tax_vehicle',  'Транспортный налог','Транспортный\nналог','car',      977, 161, 227, K(52, 46, 82) },
    { 'tax_business', 'Налог на бизнес',   'Налог\nна бизнес',   'brief',    740, 234, 226, K(74, 48, 62) },
    { 'tax_trailer',  'Налог на трейлеры', 'Налог\nна трейлеры', 'leaf',     977, 234, 227, K(40, 70, 64) },
    { 'tax_garage',   'Налог на гараж',    'Налог на гараж',     'building', 740, 307, 465, K(54, 46, 82) },
}

local page = 'main'
local COOLDOWN = 3600
local DEP_LIMIT = 20000000
local RES_STEP = 140000000
local HAND_LIMIT = 2000000000
local FAST = 150
local BANK_IDS = { [252]=true, [671]=true, [672]=true, [705]=true, [706]=true, [707]=true, [708]=true,
    [756]=true, [779]=true, [780]=true, [781]=true, [999]=true, [1577]=true }

local ITEMS = {
    balance = 'Узнать сч', withdraw = 'Снять с банковского', phone = 'телефона',
    topup = 'Пополнить банковский', transfer = 'Перевести деньги', deposit = 'Депозиты',
    tax_all = 'Оплатить все', tax_vehicle = 'на транспорт', tax_realty = 'на дом',
    tax_business = 'на бизнес', tax_trailer = 'на трейлер', tax_garage = 'на гараж',
    res_put = 'Положить на резерв', res_take = 'Снять с резерв',
}

local B = {
    open = false, items = {}, pending = nil, queued = nil, idq = nil, found = nil,
    taxes = {}, bizDone = {}, paid = {}, status = '', modal = nil, intercept = true, inc = {},
    histPage = 1, data = {}, act = {},
    amount = imgui.new.char[16](), target = imgui.new.char[32](),
}

local function dataPath() return wdir() .. '/config/BankMenu_data.json' end

local function loadData()
    local fh = io.open(dataPath(), 'r')
    if not fh then return end
    local ok, t = pcall(decodeJson, fh:read('*a'))
    fh:close()
    if ok and type(t) == 'table' then B.data = t end
end

local function saveData()
    local fh = io.open(dataPath(), 'w')
    if not fh then return end
    fh:write(encodeJson(B.data))
    fh:close()
end
loadData()

local function myNick()
    local ok, nick = pcall(function()
        local _, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
        return sampGetPlayerNickname(id)
    end)
    return ok and nick or 'default'
end

local cleaned = {}
local function cleanHistory(n)
    cleaned[n] = true
    local h, keep = B.data[n].history, {}
    for _, r in ipairs(h) do
        if not r.test and (r.kind == 'in' or r.kind == 'payday' or r.kind == 'tax' or (r.kind == nil and r.nick)) then
            keep[#keep + 1] = r
        end
    end
    if #keep == #h then return end
    local src = io.open(dataPath(), 'r')
    if src then
        local bak = io.open(dataPath() .. '.bak', 'w')
        if bak then bak:write(src:read('*a')); bak:close() end
        src:close()
    end
    B.data[n].history = keep
    saveData()
end

local function D()
    local n = myNick()
    B.data[n] = B.data[n] or {}
    B.data[n].history = B.data[n].history or {}
    B.data[n].last = B.data[n].last or {}
    if not cleaned[n] then cleanHistory(n) end
    return B.data[n]
end

local function fmt(n)
    if not n then return '—' end
    local s = string.format('%.0f', n)
    return (s:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''))
end

local function num(s)
    if not s then return nil end
    return tonumber((s:gsub('%D', '')))
end

local function clean(s) return (u8(s or ''):gsub('{%x%x%x%x%x%x}', '')) end

local function cash()
    local ok, v = pcall(getPlayerMoney, PLAYER_HANDLE)
    return ok and v or nil
end

local function room()
    local m = cash()
    return m and math.max(HAND_LIMIT - m, 0) or HAND_LIMIT
end

local function entryTs(r)
    if r.ts then return r.ts end
    local dd, mm, yy, h, mi = tostring(r.time or ''):match('(%d+)%.(%d+)%.(%d+) (%d+):(%d+)')
    if not dd then return 0 end
    r.ts = os.time({ year = tonumber(yy), month = tonumber(mm), day = tonumber(dd), hour = tonumber(h), min = tonumber(mi) })
    return r.ts
end

local function pushHist(d, r)
    r.ts = r.ts or os.time()
    table.insert(d.history, 1, r)
    local i = #d.history
    while #d.history > 3000 and i > 0 do
        if d.history[i].kind ~= 'tax' then table.remove(d.history, i) end
        i = i - 1
    end
end

local function taxTotal(d)
    local sum = 0
    for _, r in ipairs(d.history) do
        if r.kind == 'tax' then sum = sum + (r.amount or 0) end
    end
    return sum
end

local function cdLeft(k) return math.max((D()[k] or 0) - os.time(), 0) end

local function fmtCd(l)
    if l >= 3600 then return string.format('%d:%02d:%02d', math.floor(l / 3600), math.floor(l / 60) % 60, l % 60) end
    return string.format('%02d:%02d', math.floor(l / 60), l % 60)
end

local function depMax(kind)
    local d = D()
    local a = (kind == 'dep_put') and d.depPutMax or d.depTakeMax
    if a and a > 0 then return a end
    return d.depLimit or DEP_LIMIT
end

local function setStatus(msg, toChat)
    B.status = msg
    if toChat then chat(msg) end
end

local function st()
    return 'open=' .. tostring(B.open) .. ' pend=' .. (B.pending and tostring(B.pending.kind) or '-')
        .. ' queued=' .. (B.queued and tostring(B.queued.kind) or '-') .. ' opening=' .. tostring(B.opening)
        .. ' statsWait=' .. tostring(B.statsWait ~= nil) .. ' win=' .. tostring(WinState[0]) .. ' taxes=' .. #B.taxes
end

local function reply(id, button, list, input)
    dbg('REPLY id=' .. id .. ' btn=' .. tostring(button) .. ' list=' .. tostring(list or -1) .. ' input=' .. tostring(input or '') .. ' | ' .. st())
    B.tail = os.clock() + 3
    B.reopenAt = os.clock() + 1.2
    lua_thread.create(function()
        wait(50)
        sampSendDialogResponse(id, button, list or -1, input or '')
    end)
end

local bit = require 'bit'
local KEY_ALT = 1024
local last = {}

addEventHandler('onSendPacket', function(id, bs)
    if id ~= 220 or B.opening then return end
    local n = raknetBitStreamGetNumberOfBytesUsed(bs)
    if n < 2 or n > 256 then return end
    local bytes = {}
    raknetBitStreamResetReadPointer(bs)
    for i = 1, n do bytes[i] = raknetBitStreamReadInt8(bs) end
    raknetBitStreamResetReadPointer(bs)
    if bytes[2] == 18 then last.cef, last.cefTime = bytes, os.clock() end
end)

B.pickups = B.pickups or {}

local function scanPickups()
    for id = 0, 4095 do
        local ok, h = pcall(sampGetPickupHandleBySampId, id)
        if ok and h and h ~= 0 then
            local r = { pcall(getPickupCoordinates, h) }
            local nums = {}
            for k = 2, #r do if type(r[k]) == 'number' then nums[#nums + 1] = r[k] end end
            if #nums >= 3 and not B.pickups[id] then B.pickups[id] = { x = nums[1], y = nums[2], z = nums[3] } end
        end
    end
end

local CASHDESKS = {
    { x = 582.0, y = 602.625, z = 1101.0 },
    { x = 586.8, y = 602.625, z = 1101.0 },
}

local function savedPickups(o)
    local list = { CASHDESKS[1], CASHDESKS[2] }
    if o.pks and #o.pks > 0 then
        for _, v in ipairs(o.pks) do list[#list + 1] = v end
    elseif o.pickup then
        list[#list + 1] = { id = o.pickup, x = o.px, y = o.py, z = o.pz, model = o.pmodel }
    end
    return list
end

local function resolvePickup(o)
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local best, bd, how
    for _, sp in ipairs(savedPickups(o)) do
        local id, x, y, z = sp.id, sp.x, sp.y, sp.z
        if x then
            local live, ld
            for lid, pk_ in pairs(B.pickups) do
                if not sp.model or not pk_.model or pk_.model == sp.model then
                    local dd = getDistanceBetweenCoords3d(pk_.x, pk_.y, pk_.z, x, y, z)
                    if dd <= 1.5 and (not ld or dd < ld) then live, ld = lid, dd end
                end
            end
            if live then id = live end
        elseif B.pickups[id] then
            x, y, z = B.pickups[id].x, B.pickups[id].y, B.pickups[id].z
        end
        if x and id then
            local dd = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
            if dd <= 4 and (not bd or dd < bd) then best, bd, how = id, dd, string.format('до пикапа %.1f м', dd) end
        end
    end
    return best, how
end

local function learnOpen()
    local now = os.clock()
    if B.opening or now < (B.tail or 0) then return end
    local x, y, z = getCharCoordinates(PLAYER_PED)
    local o = B.data._open or {}
    o.spots, o.pks = o.spots or {}, o.pks or {}
    if o.x and #o.spots == 0 then o.spots[1] = { x = o.x, y = o.y, z = o.z } end
    if o.pickup and #o.pks == 0 then o.pks[1] = { id = o.pickup, x = o.px, y = o.py, z = o.pz, model = o.pmodel } end
    o.pickup, o.px, o.py, o.pz, o.pmodel = nil, nil, nil, nil, nil
    local got = {}
    if last.altTime and now - last.altTime < 2 then o.alt = true; got[#got + 1] = 'ALT' end
    if last.pickTime and now - last.pickTime < 2 then
        if not B.pickups[last.pickup] then scanPickups() end
        local pk_ = B.pickups[last.pickup]
        local e
        for _, v in ipairs(o.pks) do if v.id == last.pickup then e = v; break end end
        if not e then e = { id = last.pickup }; o.pks[#o.pks + 1] = e; while #o.pks > 8 do table.remove(o.pks, 1) end end
        if pk_ then e.x, e.y, e.z, e.model = pk_.x, pk_.y, pk_.z, pk_.model end
        got[#got + 1] = 'пикап#' .. tostring(last.pickup) .. (pk_ and string.format(' (%.1f %.1f %.1f)', pk_.x, pk_.y, pk_.z) or ' (координаты неизвестны)')
    end
    if last.cefTime and now - last.cefTime < 1 then o.cef = last.cef; got[#got + 1] = 'CEF(' .. #last.cef .. ' байт)' end
    if #got == 0 then dbg('learnOpen: способ открытия не определён'); return end
    local known
    for _, sp in ipairs(o.spots) do
        if getDistanceBetweenCoords3d(x, y, z, sp.x, sp.y, sp.z) <= 1.5 then known = true; break end
    end
    if not known then
        o.spots[#o.spots + 1] = { x = x, y = y, z = z }
        while #o.spots > 8 do table.remove(o.spots, 1) end
    end
    o.x, o.y, o.z = x, y, z
    B.data._open = o
    saveData()
    dbg('learnOpen: выучено ' .. table.concat(got, ', ') .. string.format(' | касса %.1f %.1f %.1f | касс %d, пикапов %d', x, y, z, #o.spots, #o.pks))
end

local function nearCounter()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    for _, k in ipairs(CASHDESKS) do
        if getDistanceBetweenCoords3d(px, py, pz, k.x, k.y, k.z) <= 4 then return true end
    end
    local o = B.data._open
    if not o then return true end
    local x, y, z = getCharCoordinates(PLAYER_PED)
    local any = false
    for _, sp in ipairs(o.spots or {}) do
        any = true
        if getDistanceBetweenCoords3d(x, y, z, sp.x, sp.y, sp.z) <= 3 then return true end
    end
    if not any and o.x then return getDistanceBetweenCoords3d(x, y, z, o.x, o.y, o.z) <= 3 end
    return not any
end

local function sendPickupRpc(id)
    local bs = raknetNewBitStream()
    raknetBitStreamWriteInt32(bs, id)
    raknetSendRpc(131, bs)
    raknetDeleteBitStream(bs)
    dbg('RPC 131 отправлен, pickup id=' .. id)
end

local function sendAlt()
    B.forceAlt = true
    pcall(sampForceOnfootSync)
    wait(80)
    B.forceAlt = false
    pcall(sampForceOnfootSync)
end

local function sendCef(bytes)
    local bs = raknetNewBitStream()
    for _, v in ipairs(bytes) do raknetBitStreamWriteInt8(bs, v) end
    raknetSendBitStream(bs)
    raknetDeleteBitStream(bs)
end

local function pressAlt(delay)
    lua_thread.create(function()
        wait(delay or 100)
        if cfg.noAuto and not WinState[0] and not B.queued and #B.taxes == 0 then return end
        if B.opening or B.open or B.pending or B.statsWait or not B.intercept then
            dbg('pressAlt: пропуск | ' .. st())
            return
        end
        if not nearCounter() then
            dbg('pressAlt: игрок далеко от кассы')
            setStatus('Вы отошли от кассы: подойдите и нажмите ALT')
            return
        end
        local o = B.data._open or { alt = true }
        local methods = {}
        if MOBILE and B.interact then methods[#methods + 1] = { 'mobileHud ALT', B.interact } end
        if #savedPickups(o) > 0 then
            methods[#methods + 1] = { 'пикап (RPC) + ALT', function()
                local id, how = resolvePickup(o)
                if not id then scanPickups(); id, how = resolvePickup(o) end
                if id then
                    dbg('RPC PickedUpPickup id=' .. id .. ' (' .. how .. ')')
                    sendPickupRpc(id)
                    wait(60)
                else
                    dbg('пикап кассы не найден рядом с игроком')
                end
                sendAlt()
            end }
        end
        if o.cef then methods[#methods + 1] = { 'CEF-пакет', function() sendCef(o.cef) end } end
        methods[#methods + 1] = { 'ближайший пикап', function()
            scanPickups()
            local px, py, pz = getCharCoordinates(PLAYER_PED)
            local best, bd
            for id, pk_ in pairs(B.pickups) do
                local dd = getDistanceBetweenCoords3d(px, py, pz, pk_.x, pk_.y, pk_.z)
                if dd <= 3.5 and (not bd or dd < bd) then best, bd = id, dd end
            end
            if best then
                dbg('RPC PickedUpPickup id=' .. best .. string.format(' (ближайший, dist=%.2f)', bd))
                sendPickupRpc(best)
            else
                dbg('рядом нет пикапов')
            end
        end }
        dbg('pressAlt: старт | способов=' .. #methods .. ' | ' .. st())
        B.opening = true
        local seen = B.seen or 0
        local function opened() return B.open or (B.seen or 0) > seen end
        for attempt = 1, 2 do
            for _, m in ipairs(methods) do
                dbg('open: попытка ' .. attempt .. ', способ «' .. m[1] .. '»')
                local ok, err = pcall(m[2])
                if not ok then dbg('ОШИБКА способа «' .. m[1] .. '»: ' .. tostring(err)) end
                for _ = 1, 35 do
                    if opened() then break end
                    wait(20)
                end
                if opened() then dbg('open: банк открылся способом «' .. m[1] .. '»'); break end
            end
            if opened() then break end
            wait(400)
        end
        B.opening = false
        if not opened() then
            dbg('open: банк НЕ открылся | ' .. st())
            if B.queued and B.queued.total then
                B.queued.expire = os.clock() + 2
                setStatus('Резерв: банк пока не открылся, пробую ещё раз...')
            else
                setStatus('Банк не открылся сам, нажмите ALT у кассы')
            end
        end
    end)
end

local function dumpPickups()
    scanPickups()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local arr = {}
    for id, pk_ in pairs(B.pickups) do
        arr[#arr + 1] = { id = id, m = pk_.model, x = pk_.x, y = pk_.y, z = pk_.z, d = getDistanceBetweenCoords3d(px, py, pz, pk_.x, pk_.y, pk_.z) }
    end
    table.sort(arr, function(a, b) return a.d < b.d end)
    local o = B.data._open
    local info = 'запомнено: ' .. (o and ('alt=' .. tostring(o.alt) .. ' пикапов=' .. #savedPickups(o) .. ' касс=' .. #(o.spots or {})
        .. ' cef=' .. tostring(o.cef ~= nil)) or 'ничего')
    chat(info)
    dbg(string.format('PICK: игрок %.1f %.1f %.1f | всего пикапов %d | %s', px, py, pz, #arr, info))
    for i = 1, math.min(#arr, 6) do
        local a = arr[i]
        local line = string.format('пикап id=%d model=%s dist=%.1f (%.1f %.1f %.1f)', a.id, tostring(a.m), a.d, a.x, a.y, a.z)
        chat(line)
        dbg('PICK: ' .. line)
    end
    if #arr == 0 then chat('Пикапы не найдены') end
end

local function run(p)
    local item = B.items[p.key]
    if not item then setStatus('В вашем меню банка нет этого пункта', true); return end
    B.open, B.pending, p.t = false, p, os.clock()
    reply(704, 1, item.index, item.raw)
end

local function start(p)
    if B.pending or B.check then setStatus('Подождите, идёт предыдущая операция'); return end
    B.modal = nil
    if B.open then
        run(p)
    else
        B.queued, p.expire = p, os.clock() + 15
        setStatus('Открываю банк... если не открылся, подойдите к кассе и нажмите ALT')
        pressAlt()
    end
end

local function nextTax()
    while B.taxes[1] do
        if B.items[B.taxes[1]] then
            run({ kind = 'tax', key = B.taxes[1] })
            return
        end
        table.remove(B.taxes, 1)
    end
    setStatus('Оплата налогов завершена', true)
end

local function startTaxes(key)
    if B.pending or B.check or #B.taxes > 0 then setStatus('Подождите, идёт предыдущая операция'); return end
    B.bizDone = {}
    if key ~= 'tax_all' then
        B.taxes = { key }
    elseif next(B.items) == nil then
        setStatus('Сначала откройте банк, чтобы скрипт увидел ваши пункты', true)
        pressAlt()
        return
    elseif B.items.tax_all then
        B.taxes = { 'tax_all' }
    else
        B.taxes = {}
        for _, k in ipairs({ 'tax_vehicle', 'tax_realty', 'tax_business', 'tax_trailer', 'tax_garage' }) do
            if B.items[k] then B.taxes[#B.taxes + 1] = k end
        end
    end
    if B.open then
        nextTax()
    else
        setStatus('Подойдите к кассе и нажмите ALT, оплата начнётся сама')
        pressAlt()
    end
end

local function rate()
    B.data._rate = B.data._rate or {}
    return B.data._rate
end

local function ratePct()
    return rate().pct or 1
end

local function withPct(buy)
    return math.floor(buy * (1 + ratePct() / 100) + 0.5)
end

local function openModal(kind, title)
    B.modal = { kind = kind, title = title, focus = (kind == 'transfer' or kind == 'rate') and 'target' or 'amount' }
    B.status = ''
    B.typingAt = os.clock() + 0.5
    B.found, B.idq = nil, nil
    ffi.fill(B.amount, 16)
    ffi.fill(B.target, 32)
    B.fresh = { amount = true, target = true }
    B.field = nil
    local last = D().last[kind]
    if last and kind ~= 'rate' then
        local str = string.format('%.0f', last)
        if #str <= 15 then ffi.copy(B.amount, str) end
    end
end

local function checkTarget()
    local s = ffi.string(B.target):gsub('%s', '')
    B.found, B.idq = nil, nil
    if s == '' then setStatus('Введите ник или ID игрока'); return end
    local id = s:match('^%d+$') and tonumber(s)
    if not id then
        for i = 0, sampGetMaxPlayerId(false) do
            if sampIsPlayerConnected(i) and sampGetPlayerNickname(i):lower() == s:lower() then id = i; break end
        end
        if not id then setStatus('Игрок с таким ником не в сети'); return end
    end
    B.idq = { id = id, t = os.clock() }
    setStatus('Проверяю ID ' .. id .. '...')
    sampSendChat('/id ' .. id)
end

local function confirmModal()
    local m = B.modal
    if not m then return end
    if m.kind == 'rate' then
        local buy, sell = num(ffi.string(B.target)), num(ffi.string(B.amount))
        if not buy or buy <= 0 then setStatus('Введите курс покупки'); return end
        local r = rate()
        if sell and sell >= buy then
            r.pct = math.floor((sell - buy) / buy * 10000 + 0.5) / 100
        else
            sell = withPct(buy)
        end
        r.buy, r.sell, r.manual, r.time = buy, sell, true, os.date('%H:%M')
        saveData()
        B.modal = nil
        setStatus('Курс задан вручную')
        return
    end
    local amount = num(ffi.string(B.amount))
    if not amount or amount <= 0 then setStatus('Введите сумму'); return end
    local d, kind = D(), m.kind
    local money_ = cash()
    if kind == 'withdraw' or kind == 'res_take' or kind == 'dep_take' then
        local r = room()
        if kind == 'res_take' then r = r - r % 1000 end
        if r <= 0 then setStatus('На руках уже максимум: ' .. fmt(HAND_LIMIT), true); return end
        if amount > r then
            amount = r
            ffi.fill(B.amount, 16)
            ffi.copy(B.amount, string.format('%.0f', amount))
            chat('Сумма уменьшена до ' .. fmt(amount) .. ', чтобы на руках было не больше ' .. fmt(HAND_LIMIT))
        end
    end
    if kind == 'res_put' or kind == 'res_take' then
        amount = amount - amount % 1000
        if amount <= 0 then setStatus('Для резерва минимум 1 000, сумма кратна 1 000', true); return end
        ffi.fill(B.amount, 16)
        ffi.copy(B.amount, string.format('%.0f', amount))
    end
    if (kind == 'withdraw' or kind == 'transfer') and d.bank and amount > d.bank then
        setStatus('У вас нет столько в банке', true); return
    end
    if kind == 'topup' and money_ and amount > money_ then
        setStatus('У вас нет столько на руках', true); return
    end
    if kind == 'dep_put' or kind == 'dep_take' then
        local key = (kind == 'dep_put') and 'cdPut' or 'cdTake'
        if cdLeft(key) > 0 then setStatus('Недоступно: КД ещё ' .. fmtCd(cdLeft(key)), true); return end
        local limit = depMax(kind)
        if amount > limit then setStatus('За один раз можно не более ' .. fmt(limit)); return end
        if kind == 'dep_take' and d.deposit and amount > d.deposit then
            setStatus('На депозите нет столько', true); return
        end
    end
    if kind == 'res_take' and d.reserve and amount > d.reserve then
        setStatus('На резервном счёте нет столько', true); return
    end
    local p = { kind = kind, amount = amount }
    if kind == 'res_take' then
        p.total, p.n, p.parts = amount, 1, math.ceil(amount / RES_STEP)
        p.amount = math.min(amount, RES_STEP)
        p.rest = amount - p.amount
    end
    if kind == 'transfer' then
        if not B.found then setStatus('Сначала нажмите «Проверить»'); return end
        p.target = B.found
        p.key = 'transfer'
    elseif kind == 'dep_put' or kind == 'dep_take' then
        p.key = 'deposit'
    else
        p.key = kind
    end
    d.last[kind] = amount
    saveData()
    if not (p.rest and p.rest > 0) then B.refreshAt = os.clock() + 1.0 end
    start(p)
end

local lastEnter, lastEsc = 0, 0

local function modalEnter()
    local now = os.clock()
    if now - lastEnter < 0.3 then return end
    lastEnter = now
    local m = B.modal
    if not m then return end
    local toNick = (m.kind == 'transfer' and not B.found)
    if toNick then checkTarget() else confirmModal() end
    if B.modal then B.modal.focus = toNick and 'target' or ((m.kind == 'rate') and 'target' or 'amount') end
end

local function goBack()
    local now = os.clock()
    if now - lastEsc < 0.3 then return true end
    if B.modal then lastEsc = now; B.modal, B.idq = nil, nil; return true end
    if page ~= 'main' then lastEsc = now; page = 'main'; return true end
    if cfg.escMenu then lastEsc = now; WinState[0] = false; return true end
    return false
end

if not MOBILE then
addEventHandler('onWindowMessage', function(msg, wparam, lparam)
    if (msg ~= 0x100 and msg ~= 0x104) or not WinState[0] then return end
    if wparam ~= 0x1B and wparam ~= 0x0D then return end
    local okc, typing = pcall(sampIsChatInputActive)
    if okc and typing then return end
    if wparam == 0x1B then
        if B.modal and os.clock() - (B.typingAt or 0) < 0.7 then
            dbg('Esc проигнорирован: идёт ввод в поле')
            consumeWindowMessage(true, true)
            return
        end
        if goBack() then
            dbg('Esc: закрыл окно/раздел | modal=' .. tostring(B.modal ~= nil) .. ' page=' .. page)
            consumeWindowMessage(true, false)
        end
    elseif B.modal then
        modalEnter()
        consumeWindowMessage(true, false)
    end
end)
end

local function typeChar(code)
    local m = B.modal
    local id = B.field or 'amount'
    local buf = (id == 'target') and B.target or B.amount
    local numeric = (id == 'amount' or m.kind == 'rate')
    local str = ffi.string(buf)
    if code == 8 then
        str = str:sub(1, -2)
    elseif code >= 33 and code <= 126 then
        local ch = string.char(code)
        if numeric and not ch:match('%d') then return end
        if B.fresh[id] then str = '' end
        if #str < (numeric and 12 or 24) then str = str .. ch end
    else
        if code >= 128 and not numeric then setStatus('Переключите раскладку на английскую') end
        return
    end
    B.fresh[id] = false
    ffi.fill(buf, ffi.sizeof(buf))
    ffi.copy(buf, str)
end

if not MOBILE then
addEventHandler('onWindowMessage', function(msg, wparam, lparam)
    if MOBILE or not WinState[0] or not B.modal then return end
    if msg ~= 0x100 and msg ~= 0x102 then return end
    local okc, chatOn = pcall(sampIsChatInputActive)
    if (okc and chatOn) or sampIsDialogActive() then return end
    if msg == 0x100 then
        if wparam == 0x1B or wparam == 0x0D or (wparam >= 0x70 and wparam <= 0x87) then return end
        if wparam == 0x09 and (B.modal.kind == 'transfer' or B.modal.kind == 'rate') then
            B.field = (B.field == 'target') and 'amount' or 'target'
        elseif wparam == 0x2E then
            local buf = (B.field == 'target') and B.target or B.amount
            ffi.fill(buf, ffi.sizeof(buf))
        end
    else
        typeChar(wparam)
    end
    consumeWindowMessage(true, true)
end)
end

local function updateRates()
    B.rateAt = os.clock() + 300
    if rate().manual then return end
    local ok, ml = pcall(require, 'moonloader')
    local done = ok and ml.download_status and ml.download_status.STATUS_ENDDOWNLOADDATA or 6
    for field, side in pairs({ buy = 'sell' }) do
        local path = wdir() .. '/config/BankMenu_btc_' .. side .. '.json'
        os.remove(path)
        downloadUrlToFile('https://api.coinbase.com/v2/prices/BTC-USD/' .. side, path, function(_, status)
            if status ~= done then return end
            local fh = io.open(path, 'r')
            if not fh then return end
            local good, j = pcall(decodeJson, fh:read('*a'))
            fh:close()
            os.remove(path)
            local v = good and type(j) == 'table' and j.data and tonumber(j.data.amount)
            if v and not rate().manual then
                rate()[field], rate().time = math.floor(v + 0.5), os.date('%H:%M')
                rate().sell = withPct(rate().buy)
                saveData()
            end
        end)
    end
end

local STATS = {
    bank = 'Деньги в банке', deposit = 'Деньги на депозите', reserve = 'На резервном счету',
    phone = 'Баланс телефона', btc = 'Биткоины',
}

local function requestStats()
    if B.statsWait or B.pending or B.check or (B.queued and B.queued.total) or #B.taxes > 0 then B.statsAt = os.clock() + 2; return end
    if cfg.noAuto and sampIsDialogActive() then B.statsAt = os.clock() + 2; return end
    if B.open then
        B.open, B.reopen = false, true
        sampSendDialogResponse(704, 0, -1, '')
    end
    B.statsWait = os.clock()
    sampSendChat('/stats')
end

local function incLog(line)
    pcall(function()
        local fh = io.open(wdir() .. '/config/BankMenu_incoming.log', 'a')
        if fh then fh:write(os.date('%d.%m.%Y %H:%M:%S'), ' | ', line, '\n'); fh:close() end
    end)
end

local function onIncoming(amount, nick, id)
    if not amount or amount <= 0 then return end
    local d = D()
    if #B.inc == 0 then B.incBefore = d.bank end
    B.inc[#B.inc + 1] = { amount = amount, nick = nick, id = id, time = os.date('%d.%m.%Y %H:%M') }
    B.incTry = 0
    B.statsAt = os.clock() + 0.3
    incLog('получено сообщение: +' .. fmt(amount) .. ' от ' .. nick .. ' [' .. tostring(id) .. '], на счёте было ' .. fmt(B.incBefore))
end

local function checkIncoming()
    if #B.inc == 0 then return end
    local d = D()
    local sum = 0
    for _, r in ipairs(B.inc) do sum = sum + r.amount end
    local before = B.incBefore
    if before == nil or (d.bank and d.bank - before >= sum) then
        local running = d.bank and (d.bank - sum) or nil
        for _, r in ipairs(B.inc) do
            if running then running = running + r.amount end
            pushHist(d, { time = r.time, kind = 'in', nick = r.nick, id = r.id, amount = r.amount, total = running })
            incLog('ПОДТВЕРЖДЕНО: +' .. fmt(r.amount) .. ' от ' .. r.nick .. ' [' .. tostring(r.id) .. '], счёт стал ' .. fmt(running))
            setStatus('Поступление +' .. fmt(r.amount) .. ' от ' .. r.nick .. ' записано', true)
        end
        B.inc, B.incBefore = {}, nil
        saveData()
    elseif (B.incTry or 0) < 1 then
        B.incTry = (B.incTry or 0) + 1
        B.statsAt = os.clock() + 3
    else
        for _, r in ipairs(B.inc) do
            incLog('НЕ подтверждено статистикой: +' .. fmt(r.amount) .. ' от ' .. r.nick .. ' [' .. tostring(r.id) .. ']')
        end
        B.inc, B.incBefore = {}, nil
    end
end

local function parseDeposit(head, text_)
    local d = D()
    d.deposit = num(head:match('На депозите:%s*(%d[%d%.]*)')) or d.deposit
    for raw in (text_ .. '\n'):gmatch('([^\n]*)\n') do
        local ln = clean(raw)
        local key, mk
        if ln:find('Положить на депозит', 1, true) then key, mk = 'cdPut', 'depPutMax'
        elseif ln:find('Снять с депозита', 1, true) then key, mk = 'cdTake', 'depTakeMax' end
        if key then
            local tail = ln:match('осталось(.*)$')
            if tail then
                local secs = (tonumber(tail:match('(%d+)%s*д')) or 0) * 86400
                    + (tonumber(tail:match('(%d+)%s*ч')) or 0) * 3600
                    + (tonumber(tail:match('(%d+)%s*мин')) or 0) * 60
                    + (tonumber(tail:match('(%d+)%s*сек')) or 0)
                if secs <= 0 then secs = 60 end
                d[key] = os.time() + secs
            else
                d[key] = 0
            end
            d[mk] = num(ln:match('доступно%s*(%d[%d%.]*)'))
        end
    end
    saveData()
end

local function parseStats(t)
    local d = D()
    for key, label in pairs(STATS) do
        local v = num(t:match(label .. ':%s*(%d[%d%.]*)'))
        if v then d[key] = v end
    end
    saveData()
    local e = B.expect
    if e and os.clock() < e.till and d.reserve then
        B.expect = nil
        dbg('проверка резерва: ожидали ' .. fmt(e.reserve) .. ', по /stats ' .. fmt(d.reserve))
        if d.reserve > e.reserve then
            setStatus('Последняя часть ' .. fmt(e.amount) .. ' не снялась, на резерве ' .. fmt(d.reserve), true)
        end
    end
    checkIncoming()
end

local function swallow(id, style, head, t)
    dbg('swallow: закрываю скрытно id=' .. id .. ' «' .. head .. '»')
    local fh = io.open(wdir() .. '/config/BankMenu_dialogs.log', 'a')
    if fh then
        fh:write(os.date('%d.%m %H:%M:%S'), ' | ID ', id, ' | тип ', style, ' | ', head, '\n', t, '\n\n')
        fh:close()
    end
    local short = t:gsub('%s+', ' ')
    if #short > 150 then short = head end
    setStatus(short, true)
    reply(id, 0)
end

ACTIONS.main_withdraw = function() openModal('withdraw', 'Снять со счёта') end
ACTIONS.main_deposit  = function() openModal('topup', 'Пополнить счёт') end
ACTIONS.main_transfer = function() openModal('transfer', 'Перевод игроку') end
ACTIONS.main_history  = function() page, B.histPage = 'history', 1 end
ACTIONS.bal_refresh   = requestStats
ACTIONS.dep_refresh   = function() requestStats(); B.depInfoAt = os.clock() + 1 end
ACTIONS.dep_put       = function()
    local l = cdLeft('cdPut')
    if l > 0 then setStatus('Недоступно: пополнение депозита на КД, ещё ' .. fmtCd(l), true); return end
    openModal('dep_put', 'Пополнить депозит')
end
ACTIONS.dep_take      = function()
    local l = cdLeft('cdTake')
    if l > 0 then setStatus('Недоступно: снятие с депозита на КД, ещё ' .. fmtCd(l), true); return end
    openModal('dep_take', 'Снять с депозита')
end
ACTIONS.res_put       = function() openModal('res_put', 'Положить в резерв') end
ACTIONS.res_take      = function() openModal('res_take', 'Снять из резерва') end
ACTIONS.phone_topup   = function() openModal('phone', 'Пополнить телефон') end
local function hideKeyboardThen(fn)
    if not MOBILE then fn(); return end
    if not B.closing then B.closing = { frames = 5, fn = fn } end
end

ACTIONS.md_ok         = function() hideKeyboardThen(confirmModal) end
ACTIONS.rate_edit     = function()
    openModal('rate', 'Курс биткоина, $')
end
ACTIONS.rate_auto     = function()
    rate().manual = false
    saveData()
    updateRates()
    setStatus('Курс снова обновляется автоматически')
end
ACTIONS.md_max        = function()
    local d, m = D(), B.modal
    if not m then return end
    if m.kind == 'topup' or m.kind == 'res_put' then
        local v = cash()
        if not v or v <= 0 then setStatus('На руках нет денег'); return end
        if m.kind == 'res_put' then v = v - v % 1000 end
        ffi.copy(B.amount, string.format('%.0f', v))
        B.fresh.amount = true
        return
    end
    if m.kind == 'withdraw' then
        if not d.bank or d.bank <= 0 then setStatus('На банковском счёте нет денег'); return end
        local v = math.min(d.bank, room())
        if v <= 0 then setStatus('На руках уже максимум'); return end
        ffi.copy(B.amount, string.format('%.0f', v))
        B.fresh.amount = true
        return
    end
    if m.kind == 'res_take' then
        local v = math.min(d.reserve or RES_STEP, room())
        if v < 1000 then setStatus('Снимать нечего или на руках уже максимум'); return end
        ffi.copy(B.amount, string.format('%.0f', v - v % 1000))
        return
    end
    local v = depMax(m.kind)
    if m.kind == 'dep_take' then v = math.min(v, d.deposit or v, room()) end
    ffi.copy(B.amount, tostring(v))
end
ACTIONS.md_check      = checkTarget
ACTIONS.md_cancel     = function() hideKeyboardThen(function() B.modal, B.idq = nil, nil end) end
ACTIONS.hist_prev     = function() B.histPage = math.max(B.histPage - 1, 1) end
ACTIONS.hist_next     = function() B.histPage = B.histPage + 1 end
for _, k in ipairs({ 'tax_all', 'tax_realty', 'tax_vehicle', 'tax_business', 'tax_trailer', 'tax_garage' }) do
    ACTIONS[k] = function() startTaxes(k) end
end

local function parseBankMenu(text)
    B.items = {}
    local index = 0
    for raw in (text .. '\n'):gmatch('([^\n]*)\n') do
        local line_ = clean(raw)
        for key, part in pairs(ITEMS) do
            if line_:find(part, 1, true) then B.items[key] = { index = index, raw = raw } end
        end
        index = index + 1
    end
end

local function parseBalance(t)
    return num(t:match('банковск[^\n%d]*(%d[%d%.]*)') or t:match('счете[^\n%d]*(%d[%d%.]*)')
        or t:match('счету[^\n%d]*(%d[%d%.]*)') or t:match('аланс[^\n%d]*(%d[%d%.]*)'))
end

local function paid(p)
    B.paid[p.key] = true
    B.pending = nil
    if p.key == 'tax_all' then
        for key in pairs(ITEMS) do
            if key:find('^tax_') then B.paid[key] = true end
        end
    end
    if p.key ~= 'tax_business' then table.remove(B.taxes, 1) end
    if #B.taxes == 0 then setStatus('Оплата налогов отправлена', true) end
    pressAlt(900)
end

local function logTax(p, amount)
    local name = p.key == 'tax_all' and 'Все налоги' or p.key
    for _, t in ipairs(TAXES) do
        if t[1] == p.key then name = t[2] end
    end
    if p.biz then name = name .. ': ' .. p.biz end
    local d = D()
    local rec = { time = os.date('%d.%m.%Y %H:%M'), kind = 'tax', name = name, amount = amount }
    pushHist(d, rec)
    B.lastTax = rec
    saveData()
    pcall(function()
        local fh = io.open(wdir() .. '/config/BankMenu_taxes.log', 'a')
        if fh then fh:write(os.date('%d.%m.%Y %H:%M:%S'), ' | ', name, ' | ', fmt(amount), '\n'); fh:close() end
    end)
    chat(name .. ': ' .. fmt(amount) .. '. Налогов за всё время: ' .. fmt(taxTotal(d)))
end

local function handleTax(p, id, style, button1, t, list)
    if (style == 5 or style == 4) and t:find('Налог') then
        local row, i = nil, 0
        local header = (style == 5)
        for raw in (list .. '\n'):gmatch('([^\n]*)\n') do
            if header then
                header = false
            elseif raw ~= '' then
                local name = clean(raw):match('^[^\t]*')
                if not B.bizDone[name] then row = { i = i, name = name, raw = raw:match('^[^\t]*') }; break end
                i = i + 1
            end
        end
        if row then
            B.bizDone[row.name] = true
            p.biz = row.name
            p.t = os.clock()
            reply(id, 1, row.i, row.raw)
        else
            B.pending = nil
            table.remove(B.taxes, 1)
            reply(id, 0)
            pressAlt(900)
        end
        return true
    end
    if style == 1 and t:find('долг') then
        local debt = num(t:match('долг[^\n%d]*(%d[%d%.]*)'))
        if debt and debt > 0 then
            reply(id, 1, -1, tostring(debt))
            logTax(p, debt)
            paid(p)
        else
            B.pending = nil
            table.remove(B.taxes, 1)
            reply(id, 0)
            pressAlt(900)
        end
        return true
    end
    if style == 0 and button1 == 'Оплатить' then
        local total = t:match('сумму:%s*(%d[%d%.]*)')
        if total then chat('Всего налогов: ' .. total .. ' руб.') end
        reply(id, 1)
        logTax(p, num(total))
        paid(p)
        return true
    end
    return false
end

local function finishPayday()
    local p = B.pd
    B.pd = nil
    if not p or not (p.bank or p.dep) then return end
    pcall(function()
        local fh = io.open(wdir() .. '/config/BankMenu_payday.log', 'a')
        if fh then
            fh:write(os.date('%d.%m %H:%M:%S'), '\n', table.concat(p.raw or {}, '\n'), '\n\n')
            fh:close()
        end
    end)
    local d = D()
    local pid = os.time() .. '_' .. math.random(1000, 9999)
    local tm, title = os.date('%d.%m.%Y %H:%M'), p.title or 'PayDay'
    local sum = (p.bankAdd or 0) + (p.depAdd or 0)
    if p.bank then
        pushHist(d, { time = tm, kind = 'payday', part = 'bank', pid = pid, title = title,
            add = p.bankAdd, total = p.bank, sum = sum })
    end
    if p.dep then
        pushHist(d, { time = tm, kind = 'payday', part = 'dep', pid = pid, title = title,
            add = p.depAdd, total = p.dep, sum = sum })
    end
    if p.bank then d.bank = p.bank end
    if p.dep then d.deposit = p.dep end
    saveData()
    setStatus('PayDay записан' .. (p.bankAdd and (': +' .. fmt(p.bankAdd) .. ' на счёт') or ''))
end

local function paydayLine(t)
    local head = t:match('^%s*_+%s*(.-)%s*_+%s*$')
    if head then
        local low = head:lower()
        if low:find('pay', 1, true) and low:find('day', 1, true) then
            if B.pd then finishPayday() end
            B.pd = { title = head, t = os.clock(), raw = { t } }
        end
        return
    end
    if t:find('Депозит в банке:', 1, true) then
        local v = num(t:match(':%s*([%d%.,]+)'))
        if v then
            if B.pd and B.pd.dep then finishPayday() end
            B.pd = B.pd or { t = os.clock(), raw = {} }
            B.pd.dep, B.pd.depAdd, B.pd.t = v, num(t:match('%(%+([%d%.,]+)')), os.clock()
            B.pd.raw[#B.pd.raw + 1] = t
        end
        return
    end
    if B.pd and t:find('На банковском сч', 1, true) then
        local v = num(t:match(':%s*([%d%.,]+)'))
        if v then
            local add = num(t:match('%(%+([%d%.,]+)'))
            B.pd.bank, B.pd.t = v, os.clock()
            B.pd.raw[#B.pd.raw + 1] = t
            if add then B.pd.bankAdd = add; finishPayday() end
        end
    end
end

local T = { on = false, buf = {}, altDown = false, replay = { [50] = true, [62] = true, [83] = true, [131] = true } }

function T.path(name) return wdir() .. '/config/' .. name end

function T.log(line)
    pcall(function()
        local fh = io.open(T.path('BankMenu_rpc.log'), 'a')
        if fh then fh:write(os.date('%H:%M:%S'), ' ', line, '\n'); fh:close() end
    end)
end

function T.bytes(bs)
    local out = {}
    pcall(function()
        local n = math.min(raknetBitStreamGetNumberOfBytesUsed(bs), 512)
        raknetBitStreamResetReadPointer(bs)
        for i = 1, n do out[i] = raknetBitStreamReadInt8(bs) % 256 end
    end)
    pcall(raknetBitStreamResetReadPointer, bs)
    return out
end

function T.hex(b)
    local out = {}
    for i = 1, math.min(#b, 64) do out[i] = string.format('%02X', b[i]) end
    return table.concat(out, ' ') .. (#b > 64 and ' ...' or '')
end

function T.ascii(b)
    local out = {}
    for i = 1, math.min(#b, 200) do out[i] = (b[i] >= 32 and b[i] < 127) and string.char(b[i]) or '.' end
    return table.concat(out)
end

function T.name(kind, id)
    local ok, n = pcall(kind == 'rpc' and raknetGetRpcName or raknetGetPacketName, id)
    return (ok and n) and tostring(n) or '?'
end

function T.add(e)
    e.t = os.clock()
    T.buf[#T.buf + 1] = e
    while #T.buf > 300 or (T.buf[1] and e.t - T.buf[1].t > 4) do table.remove(T.buf, 1) end
end

function T.describe(e)
    if e.k == 'alt' then return 'OUT ALT (onfoot sync)' end
    if e.k == 'cef' then return 'OUT PACKET 220/18 len=' .. #e.b .. ' | ' .. T.hex(e.b) .. ' | ' .. T.ascii(e.b) end
    if e.k == 'cefin' then return 'IN  PACKET 220 | ' .. e.s end
    local dir = e.k == 'rpc' and 'OUT' or 'IN '
    return dir .. ' RPC ' .. e.id .. ' ' .. T.name('rpc', e.id) .. ' len=' .. #e.b .. ' | ' .. T.hex(e.b)
end

function T.dialog(id, title)
    if not T.on or B.opening or os.clock() < (B.tail or 0) then return end
    local now = os.clock()
    T.log('===== МЕНЮ ОТКРЫТО: dialog ' .. id .. ' «' .. title .. '» =====')
    local steps = {}
    for _, e in ipairs(T.buf) do
        T.log(string.format('-%.2f ', now - e.t) .. T.describe(e))
        if now - e.t <= 2.5 and (e.k == 'alt' or e.k == 'cef' or (e.k == 'rpc' and T.replay[e.id])) then
            local step = { k = e.k, id = e.id, b = e.b, dt = e.t }
            if e.k == 'rpc' and e.id == 131 and e.b[4] then
                local pid = e.b[1] + e.b[2] * 256 + e.b[3] * 65536 + e.b[4] * 16777216
                if not B.pickups[pid] then scanPickups() end
                local p = B.pickups[pid]
                if p then step.x, step.y, step.z = p.x, p.y, p.z end
            end
            steps[#steps + 1] = step
        end
    end
    T.buf = {}
    if #steps == 0 then chat('Открытие поймано, но запроса клиента перед ним нет'); return end
    local names = {}
    for i, st_ in ipairs(steps) do
        local nxt = steps[i + 1]
        names[i] = st_.k == 'rpc' and ('RPC ' .. st_.id) or (st_.k == 'cef' and 'CEF' or 'ALT')
        st_.wait = nxt and math.min(math.floor((nxt.dt - st_.dt) * 1000), 1000) or 0
    end
    for _, st_ in ipairs(steps) do st_.dt = nil end
    T.steps = steps
    pcall(function()
        local fh = io.open(T.path('BankMenu_trigger.json'), 'w')
        if fh then fh:write(encodeJson({ steps = steps })); fh:close() end
    end)
    T.log('СОХРАНЕНО: ' .. table.concat(names, ' > '))
    chat('Открытие поймано. Вызов: /bankcall')
end

function T.sendInteract()
    local name = 'mobileHud.interact|ALT'
    local bs = raknetNewBitStream()
    for _, v in ipairs({ 220, 18, #name, 0 }) do raknetBitStreamWriteInt8(bs, v) end
    for i = 1, #name do raknetBitStreamWriteInt8(bs, name:byte(i)) end
    for _ = 1, 4 do raknetBitStreamWriteInt8(bs, 0) end
    local m = B.data._cef
    local ok = false
    if m and m.p and m.r and m.c then ok = pcall(raknetSendBitStreamEx, bs, m.p, m.r, m.c) end
    if not ok then raknetSendBitStream(bs) end
    raknetDeleteBitStream(bs)
    T.log('CALL CEF ' .. name .. (ok and string.format(' (p=%d r=%d c=%d)', m.p, m.r, m.c) or ''))
end

function T.rearm()
    T.fake = { n = 0 }
    pcall(sampForceOnfootSync)
    wait(600)
    pcall(sampForceOnfootSync)
    wait(600)
    local n = T.fake.n
    T.fake = nil
    pcall(sampForceOnfootSync)
    wait(300)
    T.log('CALL: отход от метки, подменено синхронизаций: ' .. n)
end

function T.interact()
    if not T.button then
        scanPickups()
        local pid = resolvePickup(B.data._open or {})
        if pid then
            T.rearm()
            sendPickupRpc(pid)
            T.log('CALL RPC 131 id=' .. pid)
            for _ = 1, 15 do
                if T.button then break end
                wait(100)
            end
        else
            T.log('CALL: пикап кассы рядом не найден')
        end
    end
    T.log('CALL: кнопка «Услуги банка» ' .. (T.button and 'есть' or 'не появилась'))
    T.sendInteract()
end
B.interact = T.interact

function T.call()
    if B.opening or B.pending then chat('Подождите, идёт другая операция'); return end
    if B.open then WinState[0] = true; return end
    B.intercept = true
    lua_thread.create(function()
        B.opening = true
        local wasOn, seen = T.on, B.seen or 0
        T.on, T.buf = true, {}
        T.log('===== /bankcall =====')
        local ok, err = pcall(function()
            T.interact()
            for _ = 1, 20 do
                if (B.seen or 0) > seen then break end
                wait(100)
            end
        end)
        B.opening, T.on = false, wasOn
        local now = os.clock()
        for _, e in ipairs(T.buf) do T.log(string.format('-%.2f ', now - e.t) .. T.describe(e)) end
        T.buf = {}
        if not ok then T.log('ОШИБКА: ' .. tostring(err)) end
        if (B.seen or 0) > seen then
            WinState[0] = true
            T.log('CALL: меню открыто')
        else
            T.log('CALL: меню НЕ открылось')
            chat('Меню не открылось. Пришлите лог BankMenu_rpc.log')
        end
    end)
end

addEventHandler('onSendRpc', function(id, bs)
    if T.on then T.add({ k = 'rpc', id = id, b = T.bytes(bs) }) end
end)

addEventHandler('onReceiveRpc', function(id, bs)
    if T.on then T.add({ k = 'rpcin', id = id, b = T.bytes(bs) }) end
end)

addEventHandler('onSendPacket', function(id, bs, priority, reliability, channel)
    if id ~= 220 then return end
    local b = T.bytes(bs)
    if b[2] ~= 18 then return end
    if T.on then T.add({ k = 'cef', id = 220, b = b }) end
    if not B.opening and T.ascii(b):find('mobileHud.interact|ALT', 1, true) and priority and reliability and channel then
        B.data._cef = { p = priority, r = reliability, c = channel }
        saveData()
        T.log('клиент шлёт interact: p=' .. priority .. ' r=' .. reliability .. ' c=' .. channel)
    end
end)

local function parseIncoming(ln)
    if not ln:find('Вам поступил перевод', 1, true) then return end
    local amt, nick, pid = ln:match('в размере%s*([%d%.,]+)%s*руб%S*%s+от%s+%S+%s+(.-)%s*%((%d+)%)')
    if amt then return num(amt), nick, tonumber(pid) end
end

local function resQueue(p, delay)
    p.expire, p.tries = os.clock() + 15, 0
    if B.open then
        run(p)
    else
        B.queued = p
        pressAlt(delay or FAST)
    end
end

local function resRetry(p)
    p.fails = (p.fails or 0) + 1
    if p.fails <= 5 then
        dbg('резерв: повтор части ' .. p.fails .. '/5')
        setStatus('Резерв: не прошло, повторяю (' .. p.fails .. '/5)...')
        resQueue(p, FAST + p.fails * 400)
    else
        B.queued = nil
        setStatus('Снятие остановлено, не снято: ' .. fmt(p.amount + (p.rest or 0)), true)
        B.refreshAt = os.clock() + 1
    end
end

local sampevHandlers = {}

function sampevHandlers.onShowDialog(id, style, title, button1, button2, text_)
    local t, head, b1 = clean(text_), clean(title), clean(button1)
    local d = D()
    dbg('DIALOG id=' .. id .. ' style=' .. style .. ' «' .. (head:gsub('%s+', ' ')) .. '» btn=' .. b1 .. ' text=' .. ((t:gsub('%s+', ' ')):sub(1, 110)) .. ' | ' .. st())

    if head:find('Статистика игрока', 1, true) then
        parseStats(t)
        if B.statsWait then
            B.statsWait = nil
            reply(id, 0)
            if B.reopen or B.queued then B.reopen = false; pressAlt(400) end
            return false
        end
        dbg('окно скрыто: /stats ввели сами')
        WinState[0] = false
        return
    end
    if not B.intercept then return end

    if id == 704 and t:find('Пополнить банковский', 1, true) then
        B.seen = (B.seen or 0) + 1
        T.dialog(id, (head:gsub('%s+', ' ')))
        learnOpen()
        parseBankMenu(text_)
        if cfg.noAuto and not WinState[0] and #B.taxes == 0 and not (B.queued and os.clock() < B.queued.expire) then
            B.open, B.queued = false, nil
            return
        end
        B.open = true
        WinState[0] = true
        local q = B.queued
        B.queued = nil
        if #B.taxes > 0 then
            B.pending = nil
            nextTax()
        else
            B.pending = nil
            if q and os.clock() < q.expire then run(q) end
        end
        return false
    end

    local p = B.pending
    if not p and #B.taxes > 0 then p = { kind = 'tax', key = B.taxes[1] } end
    if not p then
        if id == 779 then parseDeposit(head, text_) end
        if WinState[0] and (BANK_IDS[id] or os.clock() < (B.tail or 0)) then
            swallow(id, style, head, t)
            return false
        end
        dbg('окно СКРЫТО: диалог id=' .. id .. ' не из банка (нет pending, не в BANK_IDS, tail вышел)')
        WinState[0] = false
        return
    end

    if p.kind == 'tax' then
        B.pending = p
        if handleTax(p, id, style, b1, t, text_) then return false end
    elseif (p.kind == 'withdraw' and id == 706) or (p.kind == 'topup' and id == 705) then
        local sign = p.kind == 'withdraw' and -1 or 1
        if sign < 0 then p.amount = math.min(p.amount, room()) end
        if p.amount <= 0 then
            B.pending = nil
            reply(id, 0)
            setStatus('На руках уже максимум', true)
            return false
        end
        reply(id, 1, -1, tostring(p.amount))
        if d.bank then d.bank = math.max(d.bank + sign * p.amount, 0); saveData() end
        B.pending = nil
        setStatus((sign < 0 and 'Снятие ' or 'Пополнение ') .. fmt(p.amount) .. ' отправлено')
        return false
    elseif p.kind == 'phone' and id == 252 then
        d.phone = num(t:match('Баланс мобильного:%s*(%d[%d%.]*)')) or d.phone
        reply(id, 1, -1, tostring(p.amount))
        if d.phone then d.phone = d.phone + p.amount end
        saveData()
        B.pending = nil
        setStatus('Пополнение телефона отправлено')
        return false
    elseif p.kind == 'transfer' and id == 707 then
        p.t = os.clock()
        reply(id, 1, -1, tostring(p.target.id))
        return false
    elseif p.kind == 'transfer' and id == 708 then
        reply(id, 1, -1, tostring(p.amount))
        B.lastTransfer = { time = os.date('%d.%m.%Y %H:%M'), nick = p.target.nick, id = p.target.id, amount = p.amount }
        pushHist(d, B.lastTransfer)
        if d.bank then d.bank = math.max(d.bank - p.amount, 0) end
        saveData()
        B.pending = nil
        setStatus('Перевод ' .. fmt(p.amount) .. ' игроку ' .. p.target.nick .. ' отправлен', true)
        return false
    elseif p.kind == 'dep_info' and id == 779 then
        parseDeposit(head, text_)
        B.pending = nil
        reply(id, 0)
        setStatus('Депозит: данные обновлены')
        return false
    elseif (p.kind == 'dep_put' or p.kind == 'dep_take') and id == 779 then
        parseDeposit(head, text_)
        local cdk = p.kind == 'dep_put' and 'cdPut' or 'cdTake'
        if cdLeft(cdk) > 0 then
            B.pending = nil
            reply(id, 0)
            setStatus('Недоступно: КД ещё ' .. fmtCd(cdLeft(cdk)), true)
            return false
        end
        local want = p.kind == 'dep_put' and 'Положить на депозит' or 'Снять с депозита'
        local index = 0
        for raw in (text_ .. '\n'):gmatch('([^\n]*)\n') do
            if clean(raw):find(want, 1, true) then
                p.t = os.clock()
                reply(id, 1, index, raw:match('^[^\t]*'))
                return false
            end
            index = index + 1
        end
    elseif (p.kind == 'dep_put' and id == 780) or (p.kind == 'dep_take' and id == 781) then
        local limit = num(t:match('не более%s*(%d[%d%.]*)'))
        B.pending = nil
        if limit then d.depLimit = limit; saveData() end
        if p.kind == 'dep_take' then p.amount = math.min(p.amount, room()) end
        if p.amount <= 0 then
            reply(id, 0)
            setStatus('На руках уже максимум', true)
        elseif limit and p.amount > limit then
            reply(id, 0)
            setStatus('За один раз можно не более ' .. fmt(limit), true)
        else
            reply(id, 1, -1, tostring(p.amount))
            setStatus('Операция по депозиту отправлена', true)
        end
        return false
    elseif (p.kind == 'res_put' or p.kind == 'res_take') and style == 1 then
        local cur = num(t:match('езервн[^\n%d]*(%d[%d%.]*)'))
        if cur then d.reserve = cur end
        if p.kind == 'res_take' then
            local r = room()
            r = r - r % 1000
            if r <= 0 then
                B.pending = nil
                B.refreshAt = os.clock() + 1.0
                reply(id, 0)
                setStatus('Снятие остановлено: на руках уже максимум', true)
                return false
            end
            if p.amount > r then
                if p.total then p.total = p.total - (p.rest or 0) - p.amount + r end
                p.amount, p.rest = r, 0
            end
        end
        local before = cash()
        reply(id, 1, -1, tostring(p.amount))
        B.pending = nil
        if p.kind == 'res_take' then
            B.check = { p = p, cash0 = before, till = os.clock() + 5 }
        else
            if d.reserve then d.reserve = d.reserve + p.amount end
            setStatus('Операция по резервному счёту отправлена')
        end
        saveData()
        return false
    end

    B.pending = nil
    swallow(id, style, head, t)
    if p.kind == 'res_take' then
        resRetry(p)
        return false
    end
    if p.kind == 'tax' then
        table.remove(B.taxes, 1)
        pressAlt(900)
    end
    return false
end

function sampevHandlers.onSendDialogResponse(id, button, list, input)
    if (id == 780 or id == 781) and button == 1 then
        local amount = num(input)
        if amount and amount > 0 then
            local d = D()
            d[id == 780 and 'cdPut' or 'cdTake'] = os.time() + COOLDOWN
            if d.deposit then d.deposit = math.max(d.deposit + (id == 780 and 1 or -1) * amount, 0) end
            saveData()
            B.depInfoAt = os.clock() + 3
        end
    end
end

function sampevHandlers.onServerMessage(color, msg)
    local t = clean(msg)
    if B.expect and os.clock() < B.expect.till then dbg('сервер: ' .. t) end
    for ln in (t .. '\n'):gmatch('([^\n]*)\n') do
        paydayLine(ln)
        local amt, nick, pid = parseIncoming(ln)
        if amt then onIncoming(amt, nick, pid) end
    end
    local q = B.idq
    if q then
        local id, nick = t:match('^%s*ID:%s*(%d+)%s*|%s*Имя:%s*([^%s]+)')
        if id then
            if tonumber(id) == q.id then
                B.found, B.idq = { id = q.id, nick = nick }, nil
                if B.modal then B.modal.focus = 'amount' end
                setStatus('Найден: ' .. nick .. ' [' .. id .. ']')
            end
            return false
        end
    end
end

function sampevHandlers.onSendPlayerSync(data)
    if T.fake then
        data.position.y = data.position.y - 6.0
        data.moveSpeed.x, data.moveSpeed.y, data.moveSpeed.z = 0, 0, 0
        T.fake.n = T.fake.n + 1
        return
    end
    local altNow = bit.band(data.keysData, KEY_ALT) ~= 0
    if T.on and altNow and not T.altDown then T.add({ k = 'alt' }) end
    T.altDown = altNow
    if B.forceAlt then
        data.keysData = bit.bor(data.keysData, KEY_ALT)
    elseif not B.opening and bit.band(data.keysData, KEY_ALT) ~= 0 then
        last.altTime = os.clock()
    end
end

function sampevHandlers.onSendPickedUpPickup(id)
    if T.fake then return false end
    dbg('PickedUpPickup id=' .. id .. (B.opening and ' (отправил скрипт)' or ' (отправил игрок)'))
    if not B.opening then last.pickup, last.pickTime = id, os.clock() end
end

function sampevHandlers.onCreatePickup(id, model, ptype, pos)
    B.pickups[id] = { model = model, type = ptype, x = pos.x, y = pos.y, z = pos.z }
end

function sampevHandlers.onDestroyPickup(id)
    B.pickups[id] = nil
end

function sampevHandlers.onSendSpawn()
    B.statsAt = os.clock() + 3
end

for name, fn in pairs(sampevHandlers) do sampev[name] = fn end

local function packetText(bs)
    local n = raknetBitStreamGetNumberOfBytesUsed(bs)
    if n < 10 or n > 4096 then return nil end
    local raw = {}
    raknetBitStreamResetReadPointer(bs)
    for i = 1, n do raw[i] = string.char(raknetBitStreamReadInt8(bs) % 256) end
    local str = table.concat(raw)
    if str:byte(2) == 17 and not str:find('cef.addNotification', 1, true) then
        raknetBitStreamResetReadPointer(bs)
        raknetBitStreamIgnoreBits(bs, 48)
        local len = raknetBitStreamReadInt16(bs)
        local enc = raknetBitStreamReadInt8(bs)
        if enc ~= 0 and len > 0 and len < 4096 then str = raknetBitStreamDecodeString(bs, len + enc) end
    end
    raknetBitStreamResetReadPointer(bs)
    return str
end

addEventHandler('onReceivePacket', function(id, bs)
    if id ~= 220 then return end
    if not (B.pending or B.queued or #B.taxes > 0 or os.clock() < (B.tail or 0)) then return end
    local ok, str = pcall(packetText, bs)
    pcall(raknetBitStreamResetReadPointer, bs)
    if not ok or not str or not str:find('cef.addNotification', 1, true) then return end
    if not str:find('"type"%s*:%s*"error"') then return end
    local desc = str:match('"description"%s*:%s*"(.-)"%s*[,}]')
    if desc then
        if not desc:find('[\208\209][\128-\191]') then desc = u8(desc) end
        B.cefError = desc
    end
end)

addEventHandler('onReceivePacket', function(id, bs)
    if id ~= 220 then return end
    local ok, str = pcall(packetText, bs)
    pcall(raknetBitStreamResetReadPointer, bs)
    if ok and str then
        if str:find('updateVisibleComponents', 1, true) then
            if not str:find('interactionButton', 1, true) then T.button = false end
        elseif str:find('interactionButton.initializeTitle', 1, true) then
            local title = str:find('[\208\209][\128-\191]') and str or u8(str)
            T.button = title:find('Услуги банка', 1, true) ~= nil
        end
    end
    if T.on and ok and str then T.add({ k = 'cefin', s = (str:sub(1, 300):gsub('%c', '.')) }) end
end)

local function abortOperation(desc)
    if B.check then
        chat('Ошибка сервера: ' .. desc .. '. Проверяю и повторяю')
        B.check.till = math.min(B.check.till, os.clock() + 1.5)
        return
    end
    local left = B.queued and B.queued.total and (B.queued.amount + B.queued.rest)
    if B.pending and B.pending.total then left = B.pending.amount + (B.pending.rest or 0) end
    B.pending, B.queued, B.expect, B.taxes, B.reopen = nil, nil, nil, {}, false
    local t = B.lastTransfer
    if t and os.clock() < (B.tail or 0) then
        local h = D().history
        for i = 1, math.min(#h, 5) do
            if h[i] == t then table.remove(h, i); saveData(); break end
        end
    end
    B.lastTransfer = nil
    if B.lastTax and os.clock() < (B.tail or 0) then
        local h = D().history
        for i = 1, math.min(#h, 5) do
            if h[i] == B.lastTax then table.remove(h, i); saveData(); break end
        end
    end
    B.lastTax = nil
    dbg('ошибка сервера: ' .. desc .. ' | ' .. st())
    setStatus('Ошибка: ' .. desc, true)
    if left then chat('Снятие остановлено, не снято: ' .. fmt(left)) end
    B.refreshAt = os.clock() + 1
end

local function notifyReady(k)
    local what = (k == 'cdPut') and 'Пополнение депозита' or 'Снятие с депозита'
    chat(what .. ' снова доступно!')
    B.toasts = B.toasts or {}
    B.toasts[#B.toasts + 1] = { title = what, sub = 'Снова доступно!', icon = (k == 'cdPut') and 'plusc' or 'down' }
    setStatus(what .. ' снова доступно')
    pcall(addOneOffSound, 0, 0, 0, 1058)
end

local function checkReserve()
    local k = B.check
    if not k then return end
    local p, money_ = k.p, cash()
    local got = (money_ and k.cash0) and (money_ - k.cash0) or 0
    local ok = got >= p.amount
    if not ok and os.clock() < k.till then return end
    B.check = nil
    local d = D()
    if d.reserve and got > 0 then d.reserve = math.max(d.reserve - math.min(got, p.amount), 0); saveData() end
    if not ok and got > 0 then
        local left = p.amount - got
        p.amount = left - left % 1000
        ok = p.amount <= 0
    end
    if not ok then
        resRetry(p)
    elseif (p.rest or 0) > 0 then
        local nxt = math.min(p.rest, RES_STEP)
        setStatus('Резерв: снято ' .. fmt(p.total - p.rest) .. ' из ' .. fmt(p.total))
        resQueue({ kind = 'res_take', key = 'res_take', amount = nxt, rest = p.rest - nxt, total = p.total })
    else
        setStatus('Снятие из резерва завершено: ' .. fmt(p.total), true)
        B.refreshAt = os.clock() + 1.0
    end
end

local function tick()
    local now = os.clock()
    if B.cefError then
        local desc = B.cefError
        B.cefError = nil
        abortOperation(desc)
    end
    if now >= (B.rateAt or 0) then updateRates() end
    if B.statsWait and now - B.statsWait > 5 then B.statsWait = nil end
    if B.pd and now - B.pd.t > 6 then finishPayday() end
    if B.statsAt and now >= B.statsAt then
        B.statsAt = nil
        if sampIsLocalPlayerSpawned() then requestStats() end
    end
    if B.refreshAt and now >= B.refreshAt and not B.pending and #B.taxes == 0 then
        B.refreshAt = nil
        if not B.queued then requestStats() end
    end
    if B.reopenAt and now >= B.reopenAt and not B.check and not B.pending and not B.statsWait and not B.refreshAt then
        B.reopenAt = nil
        if WinState[0] and not B.open then pressAlt(0) end
    end
    checkReserve()
    local q = B.queued
    if q and q.total and q.expire and now > q.expire and not B.opening then
        q.tries = (q.tries or 0) + 1
        if q.tries <= 6 and nearCounter() then
            q.expire = now + 15
            dbg('ЦЕПОЧКА: повтор открытия ' .. q.tries .. '/6 | ' .. st())
            pressAlt(0)
        else
            B.queued = nil
            dbg('ЦЕПОЧКА прервана: банк не открылся | ' .. st())
            setStatus('Снятие прервано, осталось снять ' .. fmt(q.amount + q.rest), true)
            B.refreshAt = now + 1
        end
    end
    local p = B.pending
    if p and os.clock() - p.t > 5 then
        B.pending = nil
        if p.kind == 'tax' then
            dbg('ТАЙМАУТ налога ' .. tostring(p.key))
            setStatus('По одному из налогов сервер не открыл окно, пропускаю', true)
            table.remove(B.taxes, 1)
            pressAlt()
        else
            dbg('ТАЙМАУТ: сервер не ответил на ' .. tostring(p.kind) .. ' | ' .. st())
            if p.kind == 'res_take' then
                resRetry(p)
            else
                setStatus('Сервер не ответил', true)
            end
        end
    end
    if B.idq and os.clock() - B.idq.t > 4 then
        B.idq = nil
        setStatus('Игрок не найден')
    end
    if B.open and not WinState[0] then
        dbg('меню закрыто игроком: отпускаю диалог 704')
        B.open, B.modal = false, nil
        sampSendDialogResponse(704, 0, -1, '')
    end
    if B.depInfoAt and now >= B.depInfoAt and WinState[0] and not B.modal and not B.pending and #B.taxes == 0
        and not B.statsWait and not B.refreshAt and not B.queued then
        B.depInfoAt = nil
        start({ kind = 'dep_info', key = 'deposit' })
    end
    local d = D()
    for _, k in ipairs({ 'cdPut', 'cdTake' }) do
        if d[k] and d[k] > 0 and os.time() >= d[k] then
            d[k] = 0
            saveData()
            notifyReady(k)
        end
    end
end

local function savingsCard(y, icon, title, sub, value, putId, putLabel, takeId, takeLabel, putOff, takeOff)
    panel(40, y, 664, 146, 20)
    ico(icon, 248, y + 27, 30, COL.gold, 'c', K(255, 200, 100))
    textM(title, 275, y + 23, 26, COL.white, 'l', true, true)
    textM(sub, 276, y + 50, 12.5, COL.gray, 'l')
    textM('Баланс', 238, y + 74, 17, COL.gray, 'l')
    money(fmt(value), 238, y + 112, 40, COL.white, true)

    local o = btn(putId, putLabel, 517, y + 18, 176, 50, 15, putOff and ST.off or ST.dark)
    local pc = putOff and COL.gray or COL.white
    ico('plus', 544, y + 43 + o, 18, pc)
    linesM(putLabel, 567, y + 43 + o, 14.5, pc, 'l', true, 17.5)
    o = btn(takeId, takeLabel, 517, y + 78, 176, 50, 15, takeOff and ST.off or ST.dark)
    local tc = takeOff and COL.gray or COL.white
    ico('down', 544, y + 103 + o, 18, tc)
    linesM(takeLabel, 567, y + 103 + o, 14.5, tc, 'l', true, 17.5)
end

local function drawMain()
    local d = D()
    panel(40, 93, 664, 271, 22)
    ico('card', 88, 135, 24, COL.white)
    textM('Основной счёт', 120, 134, 26, COL.white, 'l', true, true)
    textM('Баланс в банке', 80, 174, 18, COL.gray, 'l')
    money(fmt(d.bank), 80, 210, 50, COL.white, true)
    textM('На руках:', 93, 258, 15, COL.gray, 'l')
    money(fmt(cash()), 170, 258, 15, COL.white, true)
    local o = btn('bal_refresh', 'Обновить счета', 540, 116, 150, 38, 12, ST.dark)
    textM('Обновить', 615, 135 + o, 15, COL.white, 'c', true)

    o = btn('main_withdraw', 'Снять', 57, 298, 168, 51, 15, ST.gold)
    iconLabel(141, 323.5 + o, 'cash', 'Снять', 22, COL.goldT, COL.goldT, 12, 26)
    o = btn('main_deposit', 'Пополнить', 236, 298, 146, 51, 15, ST.dark)
    iconLabel(309, 323.5 + o, 'plusc', 'Пополнить', 18, COL.white, COL.white, 9, 22)
    o = btn('main_transfer', 'Перевести', 394, 298, 146, 51, 15, ST.dark)
    iconLabel(467, 323.5 + o, 'transfer', 'Перевести', 18, COL.white, COL.white, 9, 22)
    o = btn('main_history', 'История', 552, 298, 138, 51, 15, ST.dark)
    iconLabel(621, 323.5 + o, 'history', 'История', 18, COL.white, COL.white, 9, 22)

    local lp, lt = cdLeft('cdPut'), cdLeft('cdTake')
    local cd = 'Можно снять или пополнить'
    if lp > 0 and lt > 0 then cd = 'КД: пополн. ' .. fmtCd(lp) .. ' · снятие ' .. fmtCd(lt)
    elseif lp > 0 then cd = 'Пополнить: КД ' .. fmtCd(lp)
    elseif lt > 0 then cd = 'Снять: КД ' .. fmtCd(lt) end
    savingsCard(380, 'coins', 'Депозит', cd, d.deposit, 'dep_put', 'Пополнить\nдепозит', 'dep_take', 'Снять\nс депозита', lp > 0, lt > 0)
    o = btn('dep_refresh', 'Обновить депозит', 57, 432, 150, 42, 13, ST.dark)
    textM('Обновить', 132, 453 + o, 15, COL.white, 'c', true)
    savingsCard(536, 'shield', 'Резервный счёт', 'Защищённый счёт для хранения средств', d.reserve,
        'res_put', 'Положить\nв резервный счёт', 'res_take', 'Снять\nс резервного счёта')

    panel(724, 93, 496, 346, 22)
    ico('doc', 762, 126, 30, COL.white)
    textM('Налоги', 794, 117, 28, COL.white, 'l', true, true)
    textM('Оплатите обязательные платежи', 794, 141, 13, COL.gray, 'l')

    for _, t in ipairs(TAXES) do
        local id, label, caption, ic, x, y, w, tint = t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8]
        btn(id, label, x, y, w, 62, 15, tile(tint))
        ico(ic, x + 28, y + 31, 26, COL.white)
        if caption:find('\n') then
            linesM(caption, x + 58, y + 20, 15, COL.white, 'l', true, 16.5)
        else
            textM(caption, x + 58, y + 20, 15, COL.white, 'l', true)
        end
        local badge = 'Оплатить'
        if B.paid[id] then badge = 'Отправлено'
        elseif next(B.items) and not B.items[id] then badge = 'Нет в меню' end
        textM(badge, x + 58, y + 48, 11.5, B.paid[id] and COL.green or COL.gray, 'l')
    end

    local o2 = btn('tax_all', 'Оплатить все налоги', 740, 384, 465, 41, 13, ST.purple)
    iconLabel(972, 404.5 + o2, 'checkc', 'Оплатить все налоги', 20, COL.white, COL.white, 12, 22)

    local r = rate()
    panel(724, 455, 274, 200, 20)
    ico('coins', 752, 484, 24, COL.gold)
    textM('Биткоины', 776, 476, 20, COL.white, 'l', true, true)
    textM((r.manual and 'вручную ' or 'Coinbase ') .. (r.time or '...'), 778, 497, 11, COL.gray, 'l')
    local rows = {
        { 'У вас', fmt(d.btc) .. ' BTC', COL.white },
        { 'Банк купит', r.buy and ('$' .. fmt(r.buy)) or '—', COL.green },
        { 'Банк продаст', r.buy and ('$' .. fmt(withPct(r.buy))) or '—', COL.red },
        { 'Наценка', '+' .. string.format('%.2f', ratePct()) .. '%', COL.gray },
        { 'При обмене', (d.btc and r.buy) and ('$' .. fmt(d.btc * r.buy)) or '—', COL.gold },
    }
    for i, row in ipairs(rows) do
        local y = 519 + (i - 1) * 21
        textM(row[1], 740, y, 13, COL.gray, 'l')
        textM(row[2], 984, y, 14.5, row[3], 'r', true)
    end
    local ob = btn('rate_edit', 'Задать курс', 738, 614, 118, 32, 11, ST.dark)
    textM('Свой курс', 797, 630 + ob, 13, COL.white, 'c', true)
    ob = btn('rate_auto', 'Авто курс', 866, 614, 118, 32, 11, ST.dark)
    textM('Авто', 925, 630 + ob, 13, COL.white, 'c', true)

    panel(1012, 455, 208, 200, 20)
    ico('phone', 1042, 489, 30, COL.white)
    linesM('Пополнение\nтелефона', 1068, 489, 19, COL.white, 'l', true, 22)
    textM('Баланс мобильного', 1026, 540, 12, COL.gray, 'l')
    money(fmt(D().phone), 1026, 566, 22, COL.white, true)
    local o3 = btn('phone_topup', 'Пополнение телефона: Пополнить', 1026, 598, 182, 42, 13, ST.purple)
    local tw = textWidth('Пополнить', 18)
    textM('Пополнить', 1048, 619 + o3, 18, COL.white, 'l', true)
    ico('right', 1048 + tw + 12, 619 + o3, 18, COL.white, 'l')
end

local function switch(x, y, on)
    gradRect(x, y, 64, 32, 16, on and K(170, 140, 255) or K(96, 86, 140), on and K(110, 80, 210) or K(64, 56, 100))
    gradRect(x + 1.5, y + 1.5, 61, 29, 14.5, on and K(128, 96, 236) or K(46, 40, 78), on and K(90, 62, 184) or K(30, 26, 56))
    local kx = on and (x + 48) or (x + 16)
    circf(kx, y + 17.5, 12.5, c(0, 0, 0, 70))
    circf(kx, y + 16, 12, c(250, 248, 255))
end

local function cardBox(x, y, w, h, st)
    gradRect(x, y, w, h, 16, st.bt, st.bb)
    gradRect(x + 1.5, y + 1.5, w - 3, h - 3, 14.5, st.top, st.bot)
end

local HIST_TYPES = { { 'all', 'Все', 90 }, { 'transfer', 'Переводы', 140 }, { 'payday', 'PayDay', 120 }, { 'tax', 'Налоги', 120 } }
local HIST_DAYS = { { 7, '7 дней', 110 }, { 30, '30 дней', 120 }, { 0, 'Всё время', 140 } }

local function histKind(r)
    if r.kind == 'payday' or r.kind == 'tax' then return r.kind end
    return 'transfer'
end

local function drawHistory()
    local d = D()
    local ftype, days = B.histType or 'all', B.histDays or 0
    panel(40, 93, 1180, 589, 22)
    ico('history', 78, 122, 30, COL.white)
    textM('История', 110, 122, 28, COL.white, 'l', true, true)

    local x = 72
    for _, f in ipairs(HIST_TYPES) do
        local o, cl = btn('ftype_' .. f[1], f[2], x, 148, f[3], 36, 10, (ftype == f[1]) and ST.purple or ST.dark)
        textM(f[2], x + f[3] / 2, 166 + o, 15, COL.white, 'c', true)
        if cl then B.histType, B.histPage = f[1], 1 end
        x = x + f[3] + 8
    end
    x = 1188 - (110 + 120 + 140 + 16)
    for _, f in ipairs(HIST_DAYS) do
        local o, cl = btn('fdays_' .. f[1], f[2], x, 148, f[3], 36, 10, (days == f[1]) and ST.purple or ST.dark)
        textM(f[2], x + f[3] / 2, 166 + o, 15, COL.white, 'c', true)
        if cl then B.histDays, B.histPage = f[1], 1 end
        x = x + f[3] + 8
    end

    local from = days > 0 and (os.time() - days * 86400) or 0
    local h = {}
    local n, sumBank, sumDep, seen = 0, 0, 0, {}
    local got, sent, taxSum, taxN = 0, 0, 0, 0
    for _, r in ipairs(d.history) do
        local k = histKind(r)
        if (ftype == 'all' or ftype == k) and (from == 0 or entryTs(r) >= from) then
            h[#h + 1] = r
            if k == 'payday' then
                if r.part == 'dep' then sumDep = sumDep + (r.add or 0)
                elseif r.part == 'bank' then sumBank = sumBank + (r.add or 0)
                else sumBank = sumBank + (r.add or 0); sumDep = sumDep + (r.depAdd or 0) end
                local key = r.pid or r
                if not seen[key] then seen[key] = true; n = n + 1 end
            elseif k == 'tax' then
                taxSum, taxN = taxSum + (r.amount or 0), taxN + 1
            elseif r.kind == 'in' then
                got = got + (r.amount or 0)
            else
                sent = sent + (r.amount or 0)
            end
        end
    end

    local per = 8
    local pages = math.max(math.ceil(#h / per), 1)
    B.histPage = math.min(B.histPage, pages)

    local total
    if ftype == 'tax' then
        total = 'Налогов за период: ' .. fmt(taxSum) .. ' (оплат: ' .. taxN .. ')   ·   за всё время: ' .. fmt(taxTotal(d))
    elseif ftype == 'transfer' then
        total = 'Получено: +' .. fmt(got) .. '   ·   отправлено: ' .. fmt(sent)
    elseif ftype == 'payday' then
        total = 'PayDay: ' .. n .. '   ·   на счёт +' .. fmt(sumBank) .. '   ·   на депозит +' .. fmt(sumDep)
    else
        total = 'PayDay +' .. fmt(sumBank + sumDep) .. '   ·   получено +' .. fmt(got) .. '   ·   отправлено ' .. fmt(sent) .. '   ·   налоги ' .. fmt(taxSum)
    end
    textM(total, 630, 592, 17, COL.gold, 'c', true)

    local ohm, home = btn('hist_home', 'История: на главную', 64, 618, 160, 44, 13, ST.purple)
    textM('Назад', 144, 640 + ohm, 17, COL.white, 'c', true)
    if home then page = 'main' end
    local o = btn('hist_prev', 'Назад', 450, 618, 110, 44, 13, ST.dark)
    textM('<', 505, 640 + o, 20, COL.white, 'c', true)
    textM(B.histPage .. ' / ' .. pages, 630, 640, 17, COL.white, 'c')
    o = btn('hist_next', 'Вперёд', 700, 618, 110, 44, 13, ST.dark)
    textM('>', 755, 640 + o, 20, COL.white, 'c', true)

    if #h == 0 then textM('Записей пока нет', 630, 380, 18, COL.gray, 'c') end
    for i = 1, per do
        local r = h[(B.histPage - 1) * per + i]
        if r then
            local y = 216 + (i - 1) * 46
            textM(tostring(r.time or '—'), 72, y, 15, COL.gray, 'l')
            if r.kind == 'tax' then
                textM(r.name or 'Налог', 320, y - 9, 17, COL.white, 'l', true)
                textM('Оплата налога', 320, y + 10, 13, COL.gray, 'l')
                money(r.amount and ('-' .. fmt(r.amount)) or '—', 940, y, 17, COL.red, true)
            elseif r.kind == 'payday' and r.part then
                local isDep = (r.part == 'dep')
                textM((r.title or 'PayDay') .. '  ·  ' .. (isDep and 'Депозит' or 'Банк'), 320, y - 9, 17, COL.green, 'l', true)
                local sub = (isDep and 'Итого на депозите: ' or 'Итого на счёте: ') .. fmt(r.total)
                if r.sum and r.sum > 0 then sub = sub .. '     За PayDay всего: +' .. fmt(r.sum) end
                textM(sub, 320, y + 10, 13, COL.gray, 'l')
                if r.add then money('+' .. fmt(r.add), 940, y, 17, COL.gold, true) end
            elseif r.kind == 'in' then
                textM('Перевод от ' .. tostring(r.nick) .. ' [' .. tostring(r.id or '?') .. ']', 320, y - 9, 17, COL.green, 'l', true)
                textM('Поступление на счёт' .. (r.total and ('     Итого на счёте: ' .. fmt(r.total)) or ''), 320, y + 10, 13, COL.gray, 'l')
                money('+' .. fmt(r.amount), 940, y, 17, COL.gold, true)
            elseif r.kind == 'payday' then
                textM(r.title or 'PayDay', 320, y - 9, 17, COL.green, 'l', true)
                local sub = 'Депозит ' .. fmt(r.dep) .. (r.depAdd and (' (+' .. fmt(r.depAdd) .. ')') or '')
                    .. '     Счёт ' .. fmt(r.bank)
                textM(sub, 320, y + 10, 13, COL.gray, 'l')
                if r.add then money('+' .. fmt(r.add), 940, y, 17, COL.gold, true) end
            else
                textM('Перевод игроку ' .. tostring(r.nick) .. ' [' .. tostring(r.id or '?') .. ']', 320, y, 17, COL.white, 'l', true)
                money(fmt(r.amount), 940, y, 17, COL.gold, true)
            end
            line(72, y + 23, 1188, y + 23, c(80, 66, 130, 160), 1)
        end
    end
end

local function field(id, buf, x, y, w, h, hint, rpad)
    local act = B.act[id]
    gradRect(x, y, w, h, 9, act and K(176, 148, 255) or K(92, 78, 156), act and K(122, 94, 222) or K(56, 48, 104))
    gradRect(x + 1.5, y + 1.5, w - 3, h - 3, 7.5, K(17, 13, 38), K(27, 22, 56))

    local XS = 30
    local m = B.modal
    if MOBILE then
        local f = bucket(textFonts, 20)
        if f then imgui.PushFont(f.font) end
        local padY = math.max((h * S - imgui.GetFontSize()) / 2, 0)
        imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(16 * S, padY))
        imgui.PushStyleVarFloat(imgui.StyleVar.FrameBorderSize, 0)
        imgui.PushStyleColor(imgui.Col.FrameBg, imgui.ImVec4(0, 0, 0, 0))
        imgui.PushStyleColor(imgui.Col.FrameBgHovered, imgui.ImVec4(0, 0, 0, 0))
        imgui.PushStyleColor(imgui.Col.FrameBgActive, imgui.ImVec4(0, 0, 0, 0))
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.96, 0.95, 0.99, 1))
        imgui.SetCursorScreenPos(V(x, y))
        imgui.PushItemWidth(((w - (rpad or 0) - XS - 14) * S))
        if m and m.focus == id then
            imgui.SetKeyboardFocusHere(0)
            m.focus = nil
        end
        if B.closing then
            -- поле не выводим вообще: без активного InputText ImGui снимает запрос клавиатуры
            B.act[id] = false
            local cs = ffi.string(buf)
            if cs ~= '' then textM(cs, x + 16, y + h / 2, 20, COL.white, 'l') end
        else
            imgui.InputText('##' .. id, buf, ffi.sizeof(buf), imgui.InputTextFlags.AutoSelectAll)
            B.act[id] = imgui.IsItemActive()
            if B.act[id] then B.typingAt = os.clock() end
        end
        imgui.PopItemWidth()
        imgui.PopStyleColor(4)
        imgui.PopStyleVar(2)
        if f then imgui.PopFont() end
    else
        if m and m.focus == id then B.field, m.focus = id, nil end
        imgui.SetCursorScreenPos(V(x, y))
        if imgui.InvisibleButton('##' .. id, imgui.ImVec2((w - (rpad or 0) - XS - 14) * S, h * S)) then B.field = id end
        B.act[id] = (B.field == id)
        local str = ffi.string(buf)
        if str ~= '' then textM(str, x + 16, y + h / 2, 20, COL.white, 'l') end
        if B.act[id] and os.clock() % 1 < 0.5 then
            local cx = x + 17 + textWidth(str, 20)
            line(cx, y + 12, cx, y + h - 12, COL.white, 1.5)
        end
    end

    if ffi.string(buf) ~= '' then
        local cx, cy = x + w - (rpad or 0) - XS / 2 - 10, y + h / 2
        imgui.SetCursorScreenPos(V(cx - XS / 2, cy - XS / 2))
        local clicked = imgui.InvisibleButton('##clr_' .. id, imgui.ImVec2(XS * S, XS * S))
        local hov = imgui.IsItemHovered()
        solidRound(cx - XS / 2, cy - XS / 2, XS, XS, 7, hov and c(150, 120, 255, 80) or c(150, 120, 255, 30))
        if #iconFonts > 0 then ico('close', cx, cy, 13, COL.white) else textM('x', cx, cy, 18, COL.white, 'c', true) end
        if clicked then
            ffi.fill(buf, ffi.sizeof(buf))
            if m then m.focus = id end
        end
    end

    if hint and ffi.string(buf) == '' and not B.act[id] then
        textM(hint, x + 16, y + h / 2, 18, c(120, 112, 160), 'l')
    end
    return false
end

local function drawModal()
    local m = B.modal
    local d = D()
    local kind = m.kind
    local transfer, rateK = kind == 'transfer', kind == 'rate'
    local dep = kind == 'dep_put' or kind == 'dep_take'
    local resTake = kind == 'res_take'
    local hasMax = dep or resTake or kind == 'withdraw' or kind == 'topup' or kind == 'res_put'

    local W, FB = 460, (rateK and 80 or 92)
    local H = 192
    if rateK then H = H + FB * 2
    elseif transfer then H = H + 34 + FB * 2
    else H = H + 34 + FB end
    H = H - 14
    local PX, top = (DW - W) / 2, (INPUT_TOP and 14 or math.floor((DH - H) / 2))
    local L, IW = PX + 32, W - 64

    solidRound(0, 0, DW, DH, 36, c(5, 3, 14, 190))
    panel(PX, top, W, H, 22)
    textM(m.title, DW / 2, top + 44, 26, COL.white, 'c', true, true)

    local y = top + 84
    local enter = false
    local closing = B.closing
    if closing then
        m.focus = nil
        pcall(function() imgui.SetWindowFocusStr(nil) end)
    end

    if rateK then
        textM('Покупка (по чём купят у вас)', L, y + 8, 15, COL.gray, 'l')
        enter = field('target', B.target, L, y + 22, IW, 46) or enter
        y = y + FB
        textM('Продажа (по чём продадут вам)', L, y + 8, 15, COL.gray, 'l')
        enter = field('amount', B.amount, L, y + 22, IW, 46) or enter
        y = y + FB
    else
        local label, value = 'В банке', d.bank
        if kind == 'topup' then label, value = 'На руках', cash()
        elseif kind == 'phone' then label, value = 'Баланс мобильного', d.phone
        elseif dep then label, value = 'На депозите', d.deposit
        elseif kind == 'res_put' or kind == 'res_take' then label, value = 'На резервном', d.reserve end
        textM(label .. ': ' .. fmt(value), DW / 2, y + 10, 17, COL.gold, 'c', true)
        y = y + 34

        if transfer then
            textM('Ник или ID игрока', L, y + 8, 15, COL.gray, 'l')
            enter = field('target', B.target, L, y + 22, IW - 122, 46, 'Ник или ID') or enter
            local o = btn('md_check', 'Проверить', L + IW - 112, y + 22, 112, 46, 13, ST.dark)
            textM('Проверить', L + IW - 56, y + 45 + o, 15, COL.white, 'c', true)
            local s = ffi.string(B.target):gsub('%s', ''):lower()
            if B.found and s ~= tostring(B.found.id) and s ~= B.found.nick:lower() then B.found = nil end
            local who = B.found and ('Получатель: ' .. B.found.nick .. ' [' .. B.found.id .. ']') or 'Получатель не проверен'
            textM(who, L, y + 80, 15, B.found and COL.green or COL.gray, 'l', true)
            y = y + FB
        end

        textM('Сумма', L, y + 8, 15, COL.gray, 'l')
        enter = field('amount', B.amount, L, y + 22, IW, 46, 'Введите сумму', hasMax and 90 or 0) or enter
        if hasMax then
            local om = btn('md_max', 'Макс', L + IW - 82, y + 28, 74, 34, 10, ST.dark)
            textM('Макс', L + IW - 45, y + 45 + om, 14, COL.white, 'c', true)
        end
        local a = num(ffi.string(B.amount))
        if a then money(fmt(a), L, y + 80, 14, COL.gray) end
        local extra
        if transfer and a then extra = 'Комиссия 1%: ' .. fmt(math.floor(a / 100))
        elseif dep then extra = 'За раз не более ' .. fmt(depMax(kind))
        elseif resTake then extra = a and ('Операций по ' .. fmt(RES_STEP) .. ': ' .. math.ceil(a / RES_STEP)) or ('За раз ' .. fmt(RES_STEP)) end
        if extra then textM(extra, L + IW, y + 80, 14, COL.gray, 'r') end
        y = y + FB
    end

    textM(B.status, DW / 2, y + 6, 14, COL.gold, 'c')

    local bw = (IW - 14) / 2
    local o = btn('md_ok', 'Подтвердить', L, y + 24, bw, 50, 15, ST.gold)
    textM('Подтвердить', L + bw / 2, y + 49 + o, 18, COL.goldT, 'c', true)
    o = btn('md_cancel', 'Отмена', L + bw + 14, y + 24, bw, 50, 15, ST.dark)
    textM('Отмена', L + bw + 14 + bw / 2, y + 49 + o, 18, COL.white, 'c', true)

    if enter then modalEnter() end

    if closing then
        closing.frames = closing.frames - 1
        if closing.frames <= 0 then
            B.closing = nil
            closing.fn()
        end
    end
end

local function setScale(v)
    cfg.scale = math.max(0.4, math.min(1.0, math.floor(v * 100 + 0.5) / 100))
    saveCfg()
end

local function toggleCard(id, label, x, y, title, sub, key)
    local on = cfg[key]
    local o, cl = btn(id, label, x, y, 712, 84, 16, tile(K(56, 48, 90)))
    textM(title, x + 28, y + 29 + o, 20, COL.white, 'l', true)
    textM(sub, x + 28, y + 57 + o, 13, COL.gray, 'l')
    switch(x + 712 - 92, y + 26 + o, on)
    if cl then cfg[key] = not on; saveCfg() end
end

local function drawSettings()
    panel(40, 93, 760, 589, 22)
    ico('gear', 78, 128, 30, COL.white)
    textM('Настройки', 110, 119, 28, COL.white, 'l', true, true)
    textM('Внешний вид и поведение меню', 110, 144, 13, COL.gray, 'l')

    cardBox(64, 176, 712, 100, tile(K(56, 48, 90)))
    textM('Размер меню', 92, 208, 22, COL.white, 'l', true)
    textM('Если меню слишком большое, уменьшите', 92, 236, 13, COL.gray, 'l')
    local pct = math.floor(cfg.scale * 100 + 0.5)
    local o1, c1 = btn('scale_minus', 'Настройки: Меньше', 520, 200, 52, 52, 15, ST.dark)
    ico('minus', 546, 226 + o1, 20, COL.white)
    textM(pct .. '%', 628, 226, 26, COL.white, 'c', true)
    local o2, c2 = btn('scale_plus', 'Настройки: Больше', 684, 200, 52, 52, 15, ST.dark)
    ico('plus', 710, 226 + o2, 20, COL.white)
    if c1 then setScale(cfg.scale - 0.05) end
    if c2 then setScale(cfg.scale + 0.05) end
    gradRect(92, 256, 648, 8, 4, K(30, 26, 56), K(44, 38, 76))
    local fw = 648 * (cfg.scale - 0.4) / 0.6
    if fw > 8 then gradRect(92, 256, fw, 8, 4, K(170, 140, 255), K(110, 80, 210)) end

    toggleCard('set_noauto', 'Настройки: Не открывать автоматически', 64, 292, 'Не открывать меню автоматически',
        'Открыть: /' .. COMMAND .. '. Вернуть авто-открытие: выключите здесь', 'noAuto')
    local ask = os.clock() < (B.clearAsk or 0)
    local oh, ch = btn('hist_clear', 'Настройки: Сбросить историю', 64, 388, 712, 60, 15, tile(K(96, 46, 62)))
    textM(ask and 'Нажмите ещё раз, чтобы удалить историю' or 'Сбросить историю', 420, 418 + oh, 18, COL.white, 'c', true)
    if ch then
        if ask then
            D().history = {}
            saveData()
            B.clearAsk, B.histPage = nil, 1
            setStatus('История очищена')
        else
            B.clearAsk = os.clock() + 4
        end
    end

    panel(820, 93, 400, 589, 22)
    ico('bank', 858, 128, 30, COL.gold)
    textM('О меню', 890, 128, 26, COL.white, 'l', true, true)
    local info = { { 'Версия', '1.0.5' }, { 'Команда', '/' .. COMMAND }, { 'Размер окна', pct .. '%' }, { 'Автор', 'Edward' } }
    for i, r in ipairs(info) do
        local y = 196 + (i - 1) * 44
        textM(r[1], 852, y, 15, COL.gray, 'l')
        textM(r[2], 1188, y, 15, COL.white, 'r', true)
        line(852, y + 22, 1188, y + 22, c(80, 66, 130, 160), 1)
    end
    local o3, c3 = btn('set_reset', 'Настройки: Сбросить', 848, 520, 344, 54, 15, ST.dark)
    iconLabel(1020, 547 + o3, 'undo', 'Сбросить настройки', 17, COL.white, COL.white, 10, 20)
    if c3 then
        cfg.scale, cfg.escMenu, cfg.noAuto = 0.65, true, false
        saveCfg()
    end
    local o4 = btn('set_close', 'Закрыть', 848, 590, 344, 54, 15, ST.purple)
    iconLabel(1020, 617 + o4, 'close', 'Закрыть меню', 17, COL.white, COL.white, 10, 18)
end

local TABS = {
    { 'main',     'Главная',   'home',   413, 212 },
    { 'settings', 'Настройки', 'gear',   645, 212 },
}

local function drawMenu()
    gradRect(0, 0, DW, DH, 36, K(138, 108, 230), K(70, 50, 134))
    gradRect(2, 2, DW - 4, DH - 4, 34, K(34, 25, 66), K(15, 12, 34))
    dl:PushClipRect(V(8, 8), V(DW - 8, DH - 8), true)
    for i = 1, 3 do circf(1130, 60, i * 100, c(130, 90, 240, 14)) end
    for i = 1, 3 do circf(120, 690, i * 90, c(110, 80, 220, 14)) end
    dl:PopClipRect()

    ico('bank', 90, 46, 54, COL.gold, 'c', K(255, 200, 100))
    textM('Банк', 138, 46, 54, COL.white, 'l', true, true)

    blocked = B.modal ~= nil
    local newPage
    for _, tb in ipairs(TABS) do
        local pg, label, ic, x, w = tb[1], tb[2], tb[3], tb[4], tb[5]
        local o, cl = btn('tab_' .. pg, label, x, 26, w, 44, 20, (page == pg) and ST.purple or ST.dark)
        iconLabel(x + w / 2, 48 + o, ic, label, 20, COL.white, COL.white, 10, 21)
        if cl then newPage = pg end
    end

    btn('close', 'Закрыть', 1184, 14, 50, 50, 9, ST.dark)
    ico('close', 1209, 39, 22, COL.white)

    local modal = B.modal ~= nil
    blocked = modal
    if page == 'settings' then drawSettings()
    elseif page == 'history' then drawHistory()
    else drawMain() end
    blocked = false
    if newPage then page = newPage end
    textM(B.status, DW / 2, 704, 14, COL.gold, 'c')
    textM('Edward', 1204, 704, 17, c(0, 255, 255), 'r', true)
    textM('by ', 1204 - textWidth('Edward', 17), 704, 17, c(255, 0, 0), 'r', true)
    if modal and B.modal then drawModal() end
end

local WF = imgui.WindowFlags
local flags = WF.NoDecoration + WF.NoMove + WF.NoSavedSettings + WF.NoBackground + WF.NoScrollWithMouse

imgui.OnFrame(function() return WinState[0] end, function(self)
    local sw, sh = getScreenResolution()
    S = math.min(sw * 0.96 / DW, sh * 0.94 / DH) * cfg.scale
    local ww, wh = DW * S, DH * S
    ox, oy = (sw - ww) / 2, (sh - wh) / 2

    imgui.SetNextWindowPos(imgui.ImVec2(ox, oy), imgui.Cond.Always)
    imgui.SetNextWindowSize(imgui.ImVec2(ww, wh), imgui.Cond.Always)
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowBorderSize, 0)
    imgui.Begin('##BankMenu', nil, flags)
    dl = imgui.GetWindowDrawList()
    drawMenu()
    if MOBILE then
        if B.modal then
            B.kbUp = true
        elseif B.kbUp then
            B.kbUp, B.kbKill = false, 12
        end
        if B.closing or (B.kbKill and B.kbKill > 0) then
            if B.kbKill then B.kbKill = B.kbKill - 1 end
            pcall(function() imgui.SetWindowFocusStr(nil) end)
            pcall(function() imgui.GetIO().WantTextInput = false end)
        end
    end
    imgui.End()
    imgui.PopStyleVar(2)
end)

local TW, TH, TLIFE, TFADE = 520, 108, 6, 0.5

imgui.OnFrame(function() return B.toasts ~= nil and B.toasts[1] ~= nil end, function(self)
    self.HideCursor = true
    local m = B.toasts[1]
    m.t = m.t or os.clock()
    local age = os.clock() - m.t
    if age >= TLIFE then table.remove(B.toasts, 1); return end
    local k = math.max(math.min(age / TFADE, (TLIFE - age) / TFADE, 1), 0)
    local e = 1 - (1 - k) ^ 3
    local sw, sh = getScreenResolution()
    S = math.min(sw * 0.96 / DW, sh * 0.94 / DH) * math.max(cfg.scale, 0.7)
    imgui.SetNextWindowPos(imgui.ImVec2(0, 0), imgui.Cond.Always)
    imgui.SetNextWindowSize(imgui.ImVec2(sw, (TH + 60) * S), imgui.Cond.Always)
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowBorderSize, 0)
    imgui.Begin('##BankToast', nil, flags + WF.NoInputs + WF.NoFocusOnAppearing)
    dl = imgui.GetWindowDrawList()
    ox, oy = (sw - TW * S) / 2, (-TH + (TH + 24) * e) * S
    local a = 255 * e
    local function A(r, g, b, mul) return c(r, g, b, a * (mul or 1)) end
    solidRound(-5, -3, TW + 10, TH + 12, 24, A(4, 2, 14, 0.35))
    gradRect(0, 0, TW, TH, 20, K(176, 148, 255, a), K(110, 84, 204, a))
    gradRect(2, 2, TW - 4, TH - 4, 18, K(48, 40, 88, a), K(28, 23, 54, a))
    circf(58, TH / 2, 32, A(232, 188, 104, 0.22))
    ico(m.icon, 58, TH / 2, 32, A(232, 188, 104), 'c')
    textM(m.title, 108, 36, 22, A(246, 244, 253), 'l', true)
    textM(m.sub, 108, 68, 17, A(98, 218, 134), 'l', true)
    local left = (TW - 40) * (1 - age / TLIFE)
    if left > 4 then solidRound(20, TH - 12, left, 4, 2, A(232, 188, 104)) end
    imgui.End()
    imgui.PopStyleVar(1)
end)

function main()
    while not isSampAvailable() do wait(100) end
    sampRegisterChatCommand(COMMAND, function()
        WinState[0] = not WinState[0]
        if WinState[0] then
            B.reopen = not B.open
            requestStats(); B.depInfoAt = os.clock() + 0.8
        end
    end)
    sampRegisterChatCommand('bankoff', function()
        B.intercept = not B.intercept
        if not B.intercept then WinState[0], B.pending, B.taxes = false, nil, {} end
        chat('Перехват диалога банка: ' .. (B.intercept and 'включён' or 'выключен'))
    end)
    chatRaw('Меню загружено. Команда: {C0C0C0}/' .. COMMAND .. '{FFFFFF}. {FF0000}By {00FFFF}Edward')
    dbg('=== скрипт запущен ===')
    if sampIsLocalPlayerSpawned() then B.statsAt = os.clock() + 1 end
    while true do
        wait(0)
        tick()
    end
end