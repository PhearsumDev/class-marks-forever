-- The options page: every control works, everything fits, and the preview
-- draws exactly what nameplates do.
SlashCmdList.CLASSMARKS("")

-- everything inside its section, and nothing on top of anything else
local function box(f) local l,b,r,t=f:Rect(); return {l=l,b=b,r=r,t=t,f=f} end
local function within(f,p) while f do if f==p then return true end f=f.parent end end
local function name(f) return tostring(f._text or (f.label and type(f.label)=="table" and f.label._text) or (f.text and type(f.text)=="table" and f.text._text) or f.kind) end
local function checkFit(where)
  local texts={}
  local page=box(panel)
  for _,f in ipairs(all) do
    if within(f,panel) and f:IsVisible() and (f.isText and f._text and f._text~="" or f.tpl=="UIPanelButtonTemplate") then
      local b=box(f)
      local s=f.parent; while s and s~=panel and not rawget(s,"content") do s=s.parent end
      local out=(s and s~=panel) and box(s) or page
      if b.l<out.l-.5 or b.r>out.r+.5 or b.b<out.b-.5 or b.t>out.t+.5 then
        error(("%s: '%s' runs out of its box (%.0f %.0f %.0f %.0f in %.0f %.0f %.0f %.0f)"):format(where,name(f),b.l,b.b,b.r,b.t,out.l,out.b,out.r,out.t)) end
      if s and s~=panel then texts[#texts+1]=b end
    end
  end
  for i=1,#texts do for j=i+1,#texts do local a,b=texts[i],texts[j]
    if a.f.parent~=b.f and b.f.parent~=a.f and math.min(a.r,b.r)-math.max(a.l,b.l)>1 and math.min(a.t,b.t)-math.max(a.b,b.b)>2 then
      error(("%s: '%s' overlaps '%s'"):format(where,name(a.f),name(b.f))) end end end
  -- the sections themselves stay inside the pane
  for _,f in ipairs(all) do if rawget(f,"SetContentHeight") and f:IsVisible() then
    local b,p=box(f),box(f.parent); if b.b<p.b-.5 or b.r>p.r+.5 then error(("%s: a section runs %.0f px past the bottom"):format(where,p.b-b.b)) end end end
end
for _,t in ipairs{"Who","Icons","Healers","More"} do tab(t); checkFit(t) end
tab("Icons"); find("Spec name"):Click(); ok(CM.db.specName,"Spec name switches on"); checkFit("Icons with spec names"); find("Spec name"):Click()
for i=1,23 do CM.db.healers["healer"..i]={h=true,c=i%2==0 and "PRIEST" or "SHAMAN",t=epoch-i*86400/2,n="Averylong Healername"..i} end
CM.db.marked.somebody={h=false,c="DRUID",t=epoch,n="Some Body"}; CM.db.marked.oldmark={h=true}
CM:Changed(); tab("Healers"); checkFit("Healers with a full list")
ok(true,"nothing overflows or overlaps on any tab")

-- the healer list
ok(find("Some Body") and find("oldmark") and find("1-6 of 25"),"list: your marks first, then a page at a time")
find(">"):Click(); ok(find("7-12 of 25"),"list: next page"); for _=1,9 do find(">"):Click() end
ok(find("25-25 of 25"),"list: stops at the last page"); find("Remove"):Click(); ok(find("19-24 of 24"),"list: Remove takes one off")
find("Forget all"):Click(); ok(popup=="CLASSMARKS_FORGET" and #CM:KnownHealers()==24,"Forget all asks first")
StaticPopupDialogs.CLASSMARKS_FORGET.OnAccept(); ok(#CM:KnownHealers()==0 and find("No healers yet. Mark one with the key above, or play a battleground."),"...then clears the list")
plate("nameplate1",{name="Zap Zap",c="SHAMAN",f=0}); target="nameplate1"
find("Target is a healer"):Click(); ok(CM.db.marked.zapzap.h==true and find("Zap Zap") and find("Shaman"),"Target is a healer: marked and listed")
ok(mark("nameplate1").alert.shown,"...and flagged on their nameplate")
find("Target isn't a healer"):Click(); ok(CM.db.marked.zapzap.h==false and not mark("nameplate1").alert.shown,"Target isn't a healer: unflagged")
CM.db.healers.zapzap={h=true,c="SHAMAN",t=epoch,n="Zap Zap"}; ok(#CM:KnownHealers()==1,"nobody is listed twice"); CM:ForgetHealer("zapzap"); ok(#CM:KnownHealers()==0,"Remove clears both records")

-- who gets icons
tab("Who"); target=nil
plate("nameplate2",{name="Pew Pew",c="HUNTER",f=0}); plate("nameplate3",{name="Good Healer",c="PRIEST",f=1}); plate("nameplate4",{name="War One",c="WARRIOR",f=1})
SlashCmdList.CLASSMARKS("on")
CM.db.marked.goodhealer={h=true,c="PRIEST"}; CM.db.marked.zapzap={h=true,c="SHAMAN"}; CM:Changed()
local function seen() local s="" for i=1,4 do local m=mark("nameplate"..i); s=s..((m and m.shown) and i or "-") end return s end
ok(seen()=="1234","Everyone: "..seen())
find("Enemies only"):Click(); ok(seen()=="12--","Enemies only: "..seen())
find("Enemy healers"):Click(); ok(seen()=="1---","Enemy healers: "..seen())
target="nameplate4"; CM:UpdateAll(); ok(seen()=="1---","...a warrior you target stays bare"); target=nil
find("All healers"):Click(); ok(seen()=="1-3-","All healers: "..seen())
find("My target only"):Click(); ok(seen()=="----","My target only: nobody"); target="nameplate2"; CM:UpdateAll(); ok(seen()=="-2--","...until you target them")
ok(math.abs(mark("nameplate2").icon.w-CM.db.size)<.01,"...at normal size"); target=nil
find("Everyone"):Click(); target="nameplate2"; CM:UpdateAll(); ok(math.abs(mark("nameplate2").icon.w-CM.db.size*1.35)<.01,"with everyone showing, your target's are larger"); target=nil
SlashCmdList.CLASSMARKS("target"); ok(CM:IsWho("none","none","none",true),"/classmarks target"); SlashCmdList.CLASSMARKS("healersonly"); ok(CM:IsWho("healers","healers","healers",false),"/classmarks healersonly"); SlashCmdList.CLASSMARKS("all"); ok(CM:IsWho("all","all","all",true),"/classmarks all")

-- the preview and a nameplate come out the same, in every position
local sample; for _,f in ipairs(all) do if rawget(f,"alertRing") and within(f,panel) then sample=sample or f end end
local function where(m,anchor) local s,o=m:GetEffectiveScale(),{}; local l,_,r,t=anchor:Rect()
  for _,k in ipairs{"icon","spec","role","specText","arrow","alert","alertRing"} do local p=m[k]; if p.shown then local a,b,c,d=p:Rect(); o[#o+1]=("%s %.1f %.1f %.1f"):format(k,((a+c)/2-(l+r)/2)/s,((b+d)/2-t)/s,(c-a)/s) else o[#o+1]=k.." off" end end return table.concat(o,", ") end
local real=mark("nameplate1"); CM.db.roleCache["GUID-Zap Zap"]={tree=3,points={0,0,31},stamp=epoch}
CM.db.marked.zapzap=nil
for _,place in ipairs{"auto","custom"} do for _,specName in ipairs{false,true} do for _,size in ipairs{16,30,64} do
  CM.db.placement,CM.db.specName,CM.db.size=place,specName,size
  CM.db.layout.HEALER.role={x=2,y=1}
  -- the same spec name on both, so the text is the same width
  CM.TREES.PRIEST[2][1]="Restoration"; CM:Changed()
  local pn; for _,f in ipairs(all) do if f._text=="Enemy healer" then pn=f end end
  local a,b=where(sample,pn),where(real,plates.nameplate1.UnitFrame.name)
  local an,bn,same={},{},a:gsub("[-%d.]+","")==b:gsub("[-%d.]+","")
  for n in a:gmatch("[-%d.]+") do an[#an+1]=tonumber(n) end for n in b:gmatch("[-%d.]+") do bn[#bn+1]=tonumber(n) end
  for i,n in ipairs(an) do same=same and bn[i] and math.abs(n-bn[i])<.25 end   -- the preview may be scaled, so allow for rounding
  if not same then error(("%s, size %d, preview and nameplate differ:\n%s\n%s"):format(place,size,a,b)) end
end end end
CM.TREES.PRIEST[2][1]="Holy"; ok(true,"preview matches the nameplate: auto and custom, with and without spec names, three sizes")

-- nothing in the preview is cut off, wherever the icons sit
local pbox; for _,f in ipairs(all) do if f._text=="Live preview" then pbox=box(f.parent) end end
for _,place in ipairs{"auto","left","right"} do for _,size in ipairs{16,30,46,64} do for _,offset in ipairs{-20,4,60} do
  CM.db.placement,CM.db.size,CM.db.offset,CM.db.specName=place,size,offset,true; CM:Changed()
  for _,f in ipairs(all) do if rawget(f,"alertRing") and within(f,panel) then for _,k in ipairs{"icon","spec","role","arrow","specText"} do if f[k].shown and not (offset==-20 and k~="role") then local b=box(f[k])
    if b.l<pbox.l or b.r>pbox.r or b.b<pbox.b or b.t>pbox.t then error(("preview: %s cut off at %s, size %d, height %d"):format(k,place,size,offset)) end end end end end
end end end
ok(true,"nothing in the preview is cut off")

-- dragging a piece
CM:ResetToDefaults(); ok(CM.db.placement=="auto","reset")
local handle; for _,f in ipairs(all) do if f.scripts.OnDragStart and within(f,panel) then handle=handle or f end end
GetCursorPosition=function() return 0,0 end
handle.scripts.OnMouseDown(handle,"LeftButton"); handle.scripts.OnDragStart(handle)
ok(CM.db.placement=="custom" and handle.moving,"dragging switches Position to Custom")
local before=CM.db.layout.HEALER.class; local bx,by_=before.x,before.y
handle.points[1][4]=handle.points[1][4]+15; handle.points[1][5]=handle.points[1][5]+30; handle.scripts.OnDragStop(handle)
local after=CM.db.layout.HEALER.class; ok(math.abs(after.x-bx-.5)<.06 and math.abs(after.y-by_-1)<.06,("...and it lands where you drop it (%.2f, %.2f icons over)"):format(after.x-bx,after.y-by_))
ok(CM.db.layout.TANK.class.x~=after.x,"...without moving the tank's")
tab("Icons"); find("Reset arrangement"):Click(); ok(CM.db.layout.HEALER.class.x==CM.DEFAULTS.layout.HEALER.class.x,"Reset arrangement")

-- the key for marking healers
tab("Healers"); local kb=find("Click to set a key"); kb:Click(); find("Press a key...")
kb.scripts.OnKeyDown(kb,"LSHIFT"); held.shift=true; kb.scripts.OnKeyDown(kb,"H"); ok(popup=="CLASSMARKS_KEYUSED" and binds["SHIFT-H"]=="OPENBAGS","a key that's taken asks first")
StaticPopupDialogs.CLASSMARKS_KEYUSED.OnAccept(); held.shift=nil; ok(binds["SHIFT-H"]=="CLASSMARKS_MARKHEALER" and find("Shift-H"),"...then takes it over")
kb:Click(); kb.scripts.OnKeyDown(kb,"ESCAPE"); ok(find("Shift-H"),"Escape keeps the old key"); kb:Click(); kb.scripts.OnKeyDown(kb,"F6"); ok(binds.F6=="CLASSMARKS_MARKHEALER" and not binds["SHIFT-H"] and find("F6"),"a new key replaces the old one")
kb:Click(); kb:Click("Button4"); ok(binds.BUTTON4 and not binds.F6,"extra mouse buttons work"); kb:Click("RightButton"); ok(not binds.BUTTON4 and find("Click to set a key"),"right-click clears it")
kb:Click(); kb.scripts.OnEvent(kb,"PLAYER_REGEN_DISABLED"); find("Click to set a key"); ok(true,"a fight starting lets go of the keyboard")
SlashCmdList.CLASSMARKS("on"); CM.db.marked={}; CM.db.healers={}; target="nameplate2"
people.mouseover={name="Zap Zap",c="SHAMAN",f=0}; CM.db.roleCache["GUID-Zap Zap"]=nil
ClassMarks_ToggleHealer(); ok(CM.db.marked.zapzap and CM.db.marked.zapzap.h==true and flash=="Zap Zap is marked as a healer.","key: marks whoever the mouse is over, not the target")
ClassMarks_ToggleHealer(); ok(CM.db.marked.zapzap==nil and flash=="Zap Zap is no longer marked as a healer.","key: again takes it off")
CM.db.healers.zapzap={h=true,c="SHAMAN",t=epoch,n="Zap Zap"}; ClassMarks_ToggleHealer(); ok(CM.db.marked.zapzap.h==false,"key: on someone ClassMarks flagged itself, says they're not one")
ClassMarks_ToggleHealer(); ok(CM.db.marked.zapzap==nil and CM.db.healers.zapzap,"key: and back"); people.mouseover=nil
ClassMarks_ToggleHealer(); ok(CM.db.marked.pewpew==nil and flash:find("can't heal"),"key: falls back to your target, and won't mark a Hunter"); target=nil
ClassMarks_ToggleHealer(); ok(flash:find("mouse over a player"),"key: with nobody there, says what to do")

-- everything else still does something
for _,t in ipairs{"Who","Icons","Healers","More"} do tab(t); for i=1,#all do local f=all[i]; if rawget(f,"isCheck") and within(f,panel) and f:IsVisible() then f:Click(); f:Click() end end end
tab("Icons"); for _,p in ipairs{{"Above","above"},{"Left","left"},{"Right","right"},{"Custom","custom"},{"Auto","auto"}} do find(p[1]):Click(); assert(CM.db.placement==p[2]) end
tab("Who"); for _,p in ipairs{{"In combat","in"},{"Out of combat","out"},{"Always","always"}} do find(p[1]):Click(); assert(CM.db.combat==p[2]) end
for _,f in ipairs(all) do if f.kind=="Slider" then f:SetValue(f.hi); f:SetValue(f.lo) end end
ok(CM.db.size==16 and CM.db.otherAlpha==10,"every checkbox, choice and slider works")
for _,t in ipairs{"Who","Icons","Healers","More"} do tab(t); find("Setup check") end
find("Setup check"):Click(); ok(ClassMarksWelcome:IsShown(),"setup check opens from the top of any tab")
cvars.nameplateShowAll="0"; CM:Changed(); find("The game is hiding some nameplates. Press Setup check."); checkFit("with the warning up"); ClassMarksWelcome:Refresh(); find("Turn on"):Click(); ok(cvars.nameplateShowAll=="1","it spots Always show nameplates being off, warns, and turns it on")
CM:Changed(); for _,f in ipairs(all) do assert(f._text~="The game is hiding some nameplates. Press Setup check.") end; ok(true,"...and the warning goes")
find("Set a key"):Click(); ok(not ClassMarksWelcome:IsShown() and find("Known healers"),"Set a key goes to the Healers tab"); CM.ShowWelcome(); tab("More")
cvars.nameplateShowEnemies="0"; ClassMarksWelcome:Refresh(); find("Turn on"):Click(); ok(cvars.nameplateShowEnemies=="1","...and turns nameplates on")
for _,f in ipairs(all) do if within(f,ClassMarksWelcome) and f.isText and f:IsVisible() and f._text then local a,b=box(f),box(ClassMarksWelcome); assert(a.l>=b.l and a.r<=b.r and a.b>=b.b,"setup check: "..f._text) end end
find("Reset"):Click(); ok(popup=="CLASSMARKS_RESET","Reset asks first"); CM.db.marked.keepme={h=true}; StaticPopupDialogs.CLASSMARKS_RESET.OnAccept()
ok(CM.db.size==30 and CM.db.otherAlpha==100 and CM.db.marked.keepme,"...then resets the settings and keeps your healers")
for _,c in ipairs{"off","on","npc","npc","size 40","offset 10","role","healers","setup","neutral","neutral","debug","anchor","cvars","forget","help","reset"} do SlashCmdList.CLASSMARKS(c) end
ok(true,"every command runs"); noErrors()
