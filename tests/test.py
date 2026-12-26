"""Spielt das Addon in einem nachgebauten 1.12-Client durch.

Aufruf: py -3.12 tests/test.py [Pfad zu lua51.dll]
Ohne Angabe wird die lua51.dll aus OBS Studio benutzt.
"""
import os
import ctypes, sys
DLL = sys.argv[1] if len(sys.argv) > 1 else r"C:\Program Files\obs-studio\bin\64bit\lua51.dll"
ADDON = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Spielzeit.lua")
L = ctypes.CDLL(DLL)
L.luaL_newstate.restype = ctypes.c_void_p
for f in ("luaL_openlibs",): getattr(L, f).argtypes = [ctypes.c_void_p]
L.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
L.lua_pcall.argtypes = [ctypes.c_void_p] + [ctypes.c_int] * 3
L.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
L.lua_tolstring.restype = ctypes.c_char_p
S = L.luaL_newstate(); L.luaL_openlibs(S)
src = r'''
ADDON = [[@ADDON@]]
math.mod = math.fmod or math.mod
-- 5.1-only names away, as in the 1.12 client
math.fmod, string.gmatch, select, string.match = nil, nil, nil, nil
local now, wall = 1000, 50000
function GetTime() return now end
function time() return wall end
local frames, texts, requests, chat
local function obj()
  local o = {scripts={}, events={}, shown=true}
  local m = {}
  function m.SetScript(s,k,f) s.scripts[k]=f end
  function m.RegisterEvent(s,e) s.events[e]=true end
  function m.Show(s) s.shown=true end
  function m.Hide(s) s.shown=false end
  function m.IsVisible(s) return s.shown end
  function m.SetText(s,t) s.text=t end
  function m.SetPoint(s,...) s.point={...} end
  function m.GetLeft() return 300 end
  function m.GetTop() return 400 end
  function m.CreateFontString() local t=obj(); table.insert(texts,t); return t end
  for _,n in ipairs{"SetWidth","SetHeight","SetFrameStrata","SetClampedToScreen","SetMovable","EnableMouse",
    "RegisterForDrag","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetJustifyH","ClearAllPoints",
    "StartMoving","StopMovingOrSizing"} do m[n]=function() end end
  return setmetatable(o,{__index=m})   -- unknown method => error
end
UIParent = obj()
DEFAULT_CHAT_FRAME = {AddMessage=function() end}
function RequestTimePlayed() requests = requests+1 end
function boot()
  frames, texts, requests, chat = {}, {}, 0, 0
  SlashCmdList = {}
  CreateFrame = function() local f=obj(); table.insert(frames,f); return f end
  ChatFrame_DisplayTimePlayed = function() chat = chat+1 end
  assert(loadfile(ADDON))()
end
function fire(e,a,b,chatFirst)
  event,arg1,arg2 = e,a,b
  if e=="TIME_PLAYED_MSG" and chatFirst then ChatFrame_DisplayTimePlayed(a,b) end
  local f=frames[2]; if f.events[e] then this=f; event,arg1,arg2=e,a,b; f.scripts.OnEvent() end
  if e=="TIME_PLAYED_MSG" and not chatFirst then ChatFrame_DisplayTimePlayed(a,b) end
end
function tick(n) for i=1,n do now=now+1; wall=wall+1; arg1=1; this=frames[2]; frames[2].scripts.OnUpdate() end end
local count=0
function eq(a,b,w) count=count+1; if a~=b then error(w..": got "..tostring(a).." want "..tostring(b),2) end end
function row(i) return texts[i*2].text end

for _,cf in ipairs{true,false} do
  SpielzeitDB=nil; boot(); fire("VARIABLES_LOADED"); fire("PLAYER_ENTERING_WORLD")
  eq(requests,1,"request"); tick(3); eq(row(1),"...","waiting")
  tick(8); eq(requests,2,"retry")
  fire("TIME_PLAYED_MSG",93784,3000,cf); eq(chat,0,"muted")
  eq(row(1),"1 T 2 Std 3 Min","total"); eq(row(2),"50 Min 0 Sek","level"); eq(row(3),"0 Min 0 Sek","session")
  tick(65); eq(row(1),"1 T 2 Std 4 Min","total+65"); eq(row(2),"51 Min 5 Sek","lvl+65"); eq(row(3),"1 Min 5 Sek","sess+65")
  eq(requests,2,"no more requests")
  fire("TIME_PLAYED_MSG",93849,3065,cf); eq(chat,1,"manual /played visible")
  fire("PLAYER_ENTERING_WORLD"); eq(requests,2,"zone change")
  fire("PLAYER_LEVEL_UP",12); eq(requests,3,"levelup"); fire("TIME_PLAYED_MSG",93849,0,cf); eq(chat,1,"levelup muted"); eq(row(2),"0 Min 0 Sek","lvl reset")
  tick(5)
  -- reload after 20 s: session continues
  wall=wall+20; now=now+20; boot(); fire("VARIABLES_LOADED"); fire("PLAYER_ENTERING_WORLD"); fire("TIME_PLAYED_MSG",93874,25,cf)
  eq(row(3),"1 Min 30 Sek","session continues")
  -- hidden window: still tracks, stays hidden
  SlashCmdList.SPIELZEIT(""); eq(frames[1].shown,false,"hide"); tick(10)
  this=frames[1]; frames[1].scripts.OnDragStart(); frames[1].scripts.OnDragStop()
  -- long break: new session
  wall=wall+4000; boot(); fire("VARIABLES_LOADED"); eq(frames[1].shown,false,"still hidden"); eq(frames[1].point[4],300,"pos kept")
  fire("PLAYER_ENTERING_WORLD"); fire("TIME_PLAYED_MSG",93884,35,cf); eq(row(3),"0 Min 0 Sek","new session")
  SlashCmdList.SPIELZEIT(""); eq(frames[1].shown,true,"show")
  SlashCmdList.SPIELZEIT("reset"); eq(frames[1].point[4],20,"pos reset")
end
RESULT = count.." checks ok"
error(RESULT,0)
'''
r = L.luaL_loadstring(S, src.replace("@ADDON@", ADDON).encode()) or L.lua_pcall(S, 0, 0, 0)
msg = L.lua_tolstring(S, -1, None).decode()
print(msg); sys.exit(0 if msg.endswith("checks ok") else 1)
