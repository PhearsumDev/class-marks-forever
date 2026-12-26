-- A small stand-in for the game: just enough widgets, nameplates and
-- battleground scoreboard for ClassMarks to run, with the same values hidden
-- ("secret") that WoW: Forever hides. It also works out where every widget
-- lands on screen, so the options page can be checked for things that don't fit.
local DIR, FILES, SAVED = ...
ClassMarksDB = SAVED
local out, prints, all = {}, {}, {}
local function ok(c, msg) if not c then error("FAIL: " .. msg, 2) end out[#out+1] = "ok   " .. msg end
-- secrets: any use by addon code errors
local function bad() error("used a secret value") end
local SECMT = { __lt=bad,__le=bad,__add=bad,__sub=bad,__concat=bad,__index=bad,__tostring=bad,__call=bad }
local function secret() return setmetatable({}, SECMT) end
issecretvalue = function(v) return getmetatable(v) == SECMT end
-- widgets
local FX={LEFT=0,TOPLEFT=0,BOTTOMLEFT=0,RIGHT=1,TOPRIGHT=1,BOTTOMRIGHT=1}
local FY={BOTTOM=0,BOTTOMLEFT=0,BOTTOMRIGHT=0,TOP=1,TOPLEFT=1,TOPRIGHT=1}
local W = {}
W.__index = function(_, k) local m = rawget(W, k); if m then return m end if type(k)=="string" and k:match("^%u") then return function() end end end
local function New(kind, parent) local w = setmetatable({kind=kind,parent=parent,scripts={},shown=true,w=0,h=0,points={}},W); all[#all+1]=w; return w end
function W:SetScript(k,f) self.scripts[k]=f end
function W:HookScript(k,f) local o=self.scripts[k]; self.scripts[k]=function(...) if o then o(...) end f(...) end end
function W:GetScript(k) return self.scripts[k] end
function W:Show() local was=self.shown; self.shown=true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function W:Hide() local was=self.shown; self.shown=false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function W:SetShown(v) if v then self:Show() else self:Hide() end end
function W:IsShown() return self.shown end
function W:IsVisible() if not self.shown then return false end return not self.parent or self.parent:IsVisible() end
function W:SetSize(a,b) self.w,self.h=a,b end
function W:SetWidth(a) self.w=a end
function W:SetHeight(b) self.h=b end
local PX={GameFontNormalLarge=16,GameFontNormalSmall=10,GameFontHighlightSmall=10,GameFontDisableSmall=10}
function W:FontPx() return self.px or PX[self.font or ""] or 12 end
function W:Lines() local sw=self:GetStringWidth(); return self.w>0 and math.max(1,math.ceil(sw/self.w)) or 1 end
function W:GetWidth() local lo,hi for _,p in ipairs(self.points) do local x=FX[p[1]]; lo,hi=lo or x==0,hi or x==1 end
  if lo and hi then local l,_,r=self:Rect(); return (r-l)/self:GetEffectiveScale() end
  if self.isText and self.w==0 then return self:GetStringWidth() end return self.w end
function W:GetHeight() if self.isText then return self:Lines()*self:FontPx()*1.2 end return self.h end
function W:GetSize() return self:GetWidth(),self:GetHeight() end
function W:SetScale(s) self.scale=s end
function W:SetPoint(p,a,b,c,d)
  local rel,rp,x,y=self.parent,p,0,0
  if type(a)=="number" then x,y=a,b or 0
  elseif a then rel=a; if type(b)=="string" then rp,x,y=b,c or 0,d or 0 elseif b then x,y=b,c or 0 end end
  self.points[#self.points+1]={p,rel,rp,x,y} end
function W:SetAllPoints(rel) self.points={{"TOPLEFT",rel or self.parent,"TOPLEFT",0,0},{"BOTTOMRIGHT",rel or self.parent,"BOTTOMRIGHT",0,0}} end
-- left, bottom, right, top on screen
function W:Rect()
  local s=self:GetEffectiveScale(); local X,Y={},{}
  for _,p in ipairs(self.points) do local l,b,r,t=p[2]:Rect()
    X[FX[p[1]] or .5]=l+(r-l)*(FX[p[3]] or .5)+p[4]*s; Y[FY[p[1]] or .5]=b+(t-b)*(FY[p[3]] or .5)+p[5]*s end
  local function span(P,get) if P[.5] and (P[0] or P[1]) then error("an edge and a middle are both anchored: "..tostring(self._text or self.kind)) end
    if P[0] and P[1] then return P[0],P[1] end local size=self[get](self)*s
    if P[0] then return P[0],P[0]+size elseif P[1] then return P[1]-size,P[1] end local c=P[.5] or 0 return c-size/2,c+size/2 end
  local l,r=span(X,"GetWidth"); local b,t=span(Y,"GetHeight"); return l,b,r,t end
function W:ClearAllPoints() self.points={} end
function W:GetFrameLevel() return 5 end
function W:GetFrameStrata() return "LOW" end
function W:GetEffectiveScale() return (rawget(self,"scale") or 1)*(self.parent and self.parent:GetEffectiveScale() or 1) end
function W:GetCenter() local l,b,r,t=self:Rect(); local s=self:GetEffectiveScale(); return (l+r)/2/s,(b+t)/2/s end
function W:GetLeft() local l=self:Rect(); return l/self:GetEffectiveScale() end
function W:GetBottom() local _,b=self:Rect(); return b/self:GetEffectiveScale() end
function W:GetTop() local _,_,_,t=self:Rect(); return t/self:GetEffectiveScale() end
function W:StartMoving() self.moving=true end
function W:StopMovingOrSizing() self.moving=false end
function W:SetBackdropColor(...) self.bg={...} end
function W:SetBackdropBorderColor(...) self.edge={...} end
function W:SetColorTexture(...) self.fill={...} end
function W:SetVertexColor(...) self.tint={...} end
function W:SetTexCoord(...) self.coords={...} end
function W:SetTextColor(...) self.color={...} end
function W:SetFontObject(f) self.font=f; self.color=nil end
function W:SetMinMaxValues(a,b) self.lo,self.hi=a,b end
function W:IsEnabled() return self.enabled~=false end
function W:Enable() self.enabled=true end
function W:Disable() self.enabled=false end
function W:SetAlpha(a) self.alpha=a end
function W:Click(b) if self:IsEnabled() and self.scripts.OnClick then if rawget(self,"isCheck") then self.checked=not self.checked end self.scripts.OnClick(self,b or "LeftButton") end end
function W:SetTexture(t) self.tex=t end
function W:SetRotation(r) self.rot=r end
function W:SetOffset(x,y) self.off={x,y} end
function W:SetText(t) self._text=t end
function W:GetText() return self._text end
function W:SetFont(_,px) self.px=px end
function W:GetStringWidth() return type(self._text)=="string" and #self._text*self:FontPx()*.53 or 0 end
function W:GetStringHeight() return 12 end
function W:SetChecked(v) self.checked=v and true or false end
function W:GetChecked() return self.checked end
function W:SetEnabled(v) self.enabled=v and true or false end
function W:SetValue(v) self.value=v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
function W:GetValue() return self.value end
function W:RegisterEvent(e) self.ev=rawget(self,"ev") or {}; self.ev[e]=true end
function W:UnregisterEvent(e) if self.ev then self.ev[e]=nil end end
function W:IsPlaying() return rawget(self,"playing") or false end
function W:Play() self.playing=true end
function W:Stop() self.playing=false end
function W:SetDuration(d) self.dur=d end
function W:IsForbidden() return false end
function W:IsProtected() return false end
for _,k in ipairs{"CreateTexture","CreateFontString","CreateAnimationGroup","CreateAnimation","CreateMaskTexture"} do W[k]=function(self,_,layer,font,sub) local w=New(k,self); w.layer,w.sub=layer,type(font)=="number" and font or sub; if k=="CreateFontString" then w.isText,w.font=true,type(font)=="string" and font or nil end return w end end
-- key bindings and the red text in the middle of the screen
local binds,flash={["SHIFT-H"]="OPENBAGS"},nil
GetBindingKey=function(cmd) for k,c in pairs(binds) do if c==cmd then return k end end end
GetBindingText=function(k) return k end; GetBindingAction=function(k) return binds[k] or "" end; GetBindingName=function(c) return c end
SetBinding=function(k,c) binds[k]=c end; SaveBindings=function() end; GetCurrentBindingSet=function() return 1 end
local held={}; IsShiftKeyDown=function() return held.shift end; IsControlKeyDown=function() return held.ctrl end; IsAltKeyDown=function() return held.alt end
UIErrorsFrame={AddMessage=function(_,m) flash=m end}
function CreateFrame(kind,name,parent,tpl) local f=New(kind,parent); f.tpl=tpl; if tpl=="UICheckButtonTemplate" then f.isCheck=true end if name then _G[name]=f end return f end
UIParent=New("Frame"); UIParent.w,UIParent.h=1920,1080; UIParent.points={}; function UIParent.Rect() return 0,0,1920,1080 end; UISpecialFrames={}; SlashCmdList={}; StaticPopupDialogs={}; local popup; StaticPopup_Show=function(n) popup=n end; GameTooltip=New("Tip"); ColorPickerFrame=New("Frame")
max,min,floor=math.max,math.min,math.floor
print=function(...) prints[#prints+1]=table.concat({...}," ") end
strtrim=function(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end; strlower=string.lower
local epoch=1790000000; time=function() return epoch end; date=function() return "now" end
local clock=0; GetTime=function() return clock end
local timers={}; C_Timer={After=function(s,f) timers[#timers+1]={clock+s,f} end}
local CC={WARRIOR={.78,.61,.43},PALADIN={.96,.55,.73},HUNTER={.67,.83,.45},ROGUE={1,.96,.41},PRIEST={1,1,1},SHAMAN={0,.44,.87},MAGE={.25,.78,.92},WARLOCK={.53,.53,.93},DRUID={1,.49,.04}}
RAID_CLASS_COLORS={}; for k,c in pairs(CC) do RAID_CLASS_COLORS[k]={r=c[1],g=c[2],b=c[3]} end
Settings={RegisterCanvasLayoutCategory=function(p,n) return {GetID=function() return n end,panel=p} end,RegisterAddOnCategory=function(c) Settings.cat=c end,OpenToCategory=function() Settings.cat.panel:Show() end}
hooksecurefunc=function(name,post) local o=_G[name]; _G[name]=function(...) o(...); post(...) end end
InCombatLockdown=function() return false end; UnitAffectingCombat=InCombatLockdown; IsResting=InCombatLockdown; UnitIsPVP=InCombatLockdown
local cvars={nameplateShowAll="1",nameplateShowEnemies="1",nameplateShowFriendlyPlayers="1"}
C_CVar={GetCVar=function(k) return cvars[k] end,SetCVar=function(k,v) cvars[k]=v end}
GetNormalizedRealmName=function() return "Forever" end
CanInspect=function() return false end; CheckInteractDistance=function() return false end; NotifyInspect=function() end
UnitAura=nil

-- the battleground ----------------------------------------------------------
local BG={on=false,over=false,secs=0,players={},filter=-1,order=nil,flip=false,sorts={}}
IsInInstance=function() if BG.on then return true,"pvp" end return false,"none" end
local function visible() local t={} for _,p in ipairs(BG.players) do if BG.filter==-1 or p.f==BG.filter then t[#t+1]=p end end return t end
GetNumBattlefieldScores=function() return #visible() end
C_PvP={IsMatchComplete=function() return BG.over end,GetActiveMatchDuration=function() return BG.secs end,
 GetScoreInfo=function(i) local p=visible()[i]; if not p then return end
  local hide=not BG.over
  return {name=p.name,classToken=p.c,faction=p.f,healingDone=hide and secret() or p.h,damageDone=hide and secret() or p.d,talentSpec=hide and secret() or p.className or "",guid=secret()} end}
SetBattlefieldScoreFaction=function(f) BG.filter=f end
GetBattlefieldArenaFaction=function() return 1 end
SortBattlefieldScoreData=function(col) BG.sorts[#BG.sorts+1]=col
  local k=col=="healing" and "h" or col=="damage" and "d" or "kb"
  local s=BG.flip and -1 or 1
  table.sort(BG.players,function(a,b) return (a[k] or 0)*s>(b[k] or 0)*s end) end
local fire
RequestBattlefieldScoreData=function() fire("UPDATE_BATTLEFIELD_SCORE") end
PVPMatchScoreboard=New("Frame"); PVPMatchScoreboard.shown=false; PVPMatchScoreboard.selectedTab=1
PVPMatchScoreboard.Tab1={factionEnum=-1}; PVPMatchScoreboard.Tab2={factionEnum=1}; PVPMatchScoreboard.Tab3={factionEnum=0}
PVPMatchResults=New("Frame"); PVPMatchResults.shown=false; PVPMatchResults.selectedTab=1; PVPMatchResults.tab1={factionEnum=-1}
-- plates
local people,plates={}, {}
local target
local function who(u) if u=="target" then u=target end if u=="player" then return {f=1,me=true} end return u and people[u],u end
C_NamePlate={GetNamePlateForUnit=function(u) local p,r=who(u); return r and plates[r] end,GetNamePlates=function() local t={} for _,p in pairs(plates) do t[#t+1]=p end return t end}
UnitIsPlayer=function(u) return who(u)~=nil end
UnitClass=function(u) local p=who(u); if not p then return end if BG.on and p.f==0 then return secret(),secret() end return p.c,p.c end
UnitGUID=function(u) local p=who(u); if BG.on and p and p.f==0 then return secret() end return p and "GUID-"..(p.name or "me") end
UnitName=function(u) local p=who(u); if not p then return end if p.me then return "My","Hero" end local a,b=p.name:match("^(%S+)%s(%S+)$"); return a or p.name,b end
UnitCanAttack=function(_,u) local p=who(u); return p and p.f==0 end
UnitFactionGroup=function(u) local p=who(u); return p and (p.f==0 and "Horde" or "Alliance") end
UnitInParty=function() return false end; UnitInRaid=function(u) local p=who(u); return p and p.f==1 end
UnitGroupRolesAssigned=function(u) local p=who(u); if BG.on and p and p.f==0 then return secret() end return "NONE" end

local CM={}
for f in FILES:gmatch("[^;]+") do assert(loadfile(DIR.."/"..f))("ClassMarks",CM) end
fire=function(e,...) for i=1,#all do local f=all[i]; local ev=rawget(f,"ev"); if ev and ev[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,...) end end end
local driver; for _,f in ipairs(all) do local ev=rawget(f,"ev"); if ev and ev.NAME_PLATE_UNIT_ADDED then driver=f end end
local function run(sec) for _=1,sec*4 do clock=clock+.25; if BG.on and not BG.over then BG.secs=BG.secs+.25 end
  for i=#timers,1,-1 do if timers[i][1]<=clock then local f=timers[i][2]; table.remove(timers,i); f() end end
  driver.scripts.OnUpdate(driver,.25) end end
local function plate(u,p,plater) people[u]=p; local f=New("Frame",UIParent); f.namePlateUnitToken=u; f.UnitFrame=New("Frame",f); f.UnitFrame.name=New("FS",f.UnitFrame); plates[u]=f
  f:SetSize(120,40); f:SetPoint("CENTER",UIParent); f.UnitFrame:SetAllPoints(f); f.UnitFrame.name:SetSize(80,12); f.UnitFrame.name:SetPoint("TOP",f.UnitFrame)
  if plater then f.UnitFrame.shown=false; f.unitFrame=New("Frame",f); f.unitFrame.healthBar=New("Bar",f.unitFrame); f.unitFrame:SetAllPoints(f); f.unitFrame.healthBar:SetAllPoints(f) end fire("NAME_PLATE_UNIT_ADDED",u) end
local function mark(u) for _,f in ipairs(all) do if f.parent==plates[u] and rawget(f,"alertRing") then return f end end end
local function clearPlates() for u in pairs(plates) do fire("NAME_PLATE_UNIT_REMOVED",u); plates[u]=nil; people[u]=nil end end
local function enter() clearPlates(); BG.on,BG.over,BG.secs,BG.filter=true,false,0,-1; fire("PLAYER_ENTERING_WORLD",false,false) end
local function leave() clearPlates(); BG.on=false; fire("PLAYER_ENTERING_WORLD",false,false) end

local function team()
  local P={}
  local function add(name,c,f,h,d) P[#P+1]={name=name,c=c,f=f,h=h,d=d,kb=#P,className=c} return P[#P] end
  -- Horde
  add("Resto Shammy","SHAMAN",0,42000,3000); add("Holy Smokes","PRIEST",0,38000,2500); add("Tree Hugger","DRUID",0,25000,4000)
  add("Shadow Word","PRIEST",0,9000,41000); add("Bear Butt","DRUID",0,2500,22000); add("Zap Zap","SHAMAN",0,5000,30000)
  add("Frosty Bolt","MAGE",0,0,39000); add("Charge Lots","WARRIOR",0,300,35000); add("Stabby Mc","ROGUE",0,200,28000); add("Pew Pew","HUNTER",0,0,31000); add("Dot Dot","WARLOCK",0,4000,33000)
  -- Alliance
  add("Good Healer","PRIEST",1,36000,2000); add("Pally Van","PALADIN",1,30000,5000); add("Ret Guy","PALADIN",1,7000,27000)
  add("War One","WARRIOR",1,100,37000); add("War Two","WARRIOR",1,0,19000); add("Mage One","MAGE",1,0,42000); add("Rogue One","ROGUE",1,500,25000); add("Hunt One","HUNTER",1,0,26000)
  return P
end
local function by(n) for _,p in ipairs(BG.players) do if p.name==n then return p end end end

fire("ADDON_LOADED","ClassMarks"); CM.db.welcomeSeen=true
fire("PLAYER_ENTERING_WORLD",true,false)

-- the options page, at the size the game gives it
local panel=Settings.cat.panel
panel:SetSize(665,601); panel:SetPoint("TOPLEFT",UIParent,"TOPLEFT",0,0); panel.parent=UIParent
local function find(text) for _,f in ipairs(all) do
  if f._text==text and f:IsVisible() then local p=f.parent; return p and p.scripts.OnClick and p or f end end error("no control called "..text,2) end
local function tab(name) for _,f in ipairs(all) do if rawget(f,"SetSelected") and f.text._text==name then f:Click() return end end error("no tab "..name) end
local function noErrors() for _,l in ipairs(prints) do if l:find("error") then error(l) end end end
