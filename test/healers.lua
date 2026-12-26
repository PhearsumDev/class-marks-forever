-- Spotting healers in battlegrounds, from the scoreboard to the next match.
for _,flip in ipairs{false,true} do
  local tag=flip and " [sort upside down]" or ""
  BG.players=team(); BG.flip=flip; CM.db.healers={}
  enter()
  PVPMatchScoreboard.selectedTab=1
  plate("nameplate1",by("Resto Shammy")); plate("nameplate2",by("Shadow Word")); plate("nameplate3",by("Frosty Bolt")); plate("nameplate4",by("Holy Smokes"),true); plate("nameplate5",by("Bear Butt"))
  run(60)
  local m1,m2,m3,m4,m5=mark("nameplate1"),mark("nameplate2"),mark("nameplate3"),mark("nameplate4"),mark("nameplate5")
  ok(m1.shown and m1.icon.shown and not m1.alert.shown,"60s in: class icon, no healer call yet"..tag)
  run(80)
  ok(m1.alert.shown and m1.role.shown and m1.role.tex:find("role_healer") and m1.arrow.shown,"Horde Resto Shaman flagged: glow, healer icon, arrow"..tag)
  ok(m1.unsure.shown and m1.unsure:GetText()=="?","...marked ? (likely)"..tag)
  ok(not m2.alert.shown and not m5.alert.shown and not m3.alert.shown,"Shadow Priest, Feral Druid, Mage not flagged"..tag)
  ok(m4.alert.shown and m4.arrow.shown and math.abs(m4.arrow.rot-math.pi/2)<.01,"Plater plate: healer flagged, arrow shown pointing at the icons"..tag)
  if not flip then
    target="nameplate1"; prints={}; SlashCmdList.CLASSMARKS("debug"); for _,l in ipairs(prints) do out[#out+1]="     "..l:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","") end
    prints={}; SlashCmdList.CLASSMARKS("healers"); for _,l in ipairs(prints) do out[#out+1]="     "..l:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","") end
    ok(prints[1]:find("Tree Hugger") and not prints[1]:find("Shadow") and prints[2]:find("Pally Van") and not prints[2]:find("Ret Guy"),"/classmarks healers lists the right people on both teams")
    -- opening the scoreboard: your sort and tab come back, and ranking pauses
    PVPMatchScoreboard:Show(); SortBattlefieldScoreData("kills"); PVPMatchScoreboard.selectedTab=2; SetBattlefieldScoreFaction(1)
    local n=#BG.sorts; run(40); ok(#BG.sorts==n,"no re-sorting while your scoreboard is open")
    PVPMatchScoreboard:Hide(); run(6); ok(BG.filter==-1,"scoreboard closed on the Alliance tab: both teams read again")
    run(30); ok(#BG.sorts>n,"ranking resumes"); 
    PVPMatchScoreboard:Show(); ok(BG.filter==1 and BG.sorts[#BG.sorts]=="kills","reopened: your Alliance tab and your sorting are back"); PVPMatchScoreboard:Hide()
    PVPMatchScoreboard.selectedTab=1
    -- by hand
    target="nameplate2"; SlashCmdList.CLASSMARKS("healer"); ok(m2.alert.shown and not m2.unsure.shown,"/classmarks healer flags at once, no ?")
    SlashCmdList.CLASSMARKS("nothealer"); ok(not m2.alert.shown,"/classmarks nothealer clears it"); SlashCmdList.CLASSMARKS("unmark")
    target="nameplate1"; SlashCmdList.CLASSMARKS("nothealer"); ok(not m1.alert.shown,"nothealer overrides the scoreboard"); SlashCmdList.CLASSMARKS("unmark"); ok(m1.alert.shown,"unmark: back to automatic")
    CM.db.likelyHealers=false; n=#BG.sorts; run(40); ok(#BG.sorts==n,"setting off: scoreboard never sorted"); CM.db.likelyHealers=true
  end
  target=nil
end
-- healers only
do
  local a=mark("nameplate1"); local s2,mg,pl=mark("nameplate2"),mark("nameplate3"),mark("nameplate4")
  ok(a.shown and s2.shown and mg.shown,"healers only off: everyone has icons")
  target="nameplate3"; prints={}; SlashCmdList.CLASSMARKS("healersonly")
  ok(a.shown and a.alert.shown and pl.shown,"healers only: Horde healers keep theirs")
  ok(not s2.shown and not mg.shown,"...Shadow Priest and Mage get nothing, even targeted")
  CM.db.classIcon,CM.db.specIcon,CM.db.roleHealer=false,false,false; CM:Changed()
  ok(a.shown and a.alert.shown and a.arrow.shown and not a.icon.shown,"all icons off: healers still get the glow and arrow")
  CM.db.classIcon,CM.db.specIcon,CM.db.roleHealer=true,true,true; SlashCmdList.CLASSMARKS("healersonly")
  ok(mg.shown,"switched back: everyone again"); target=nil
end
-- end of match: real numbers, saved
BG.over=true; fire("PVP_MATCH_COMPLETE",0,0); run(6)
ok(CM.db.healers.restoshammy and CM.db.healers.restoshammy.n=="Resto Shammy" and CM.db.healers.restoshammy.h and CM.db.healers.shadowword and not CM.db.healers.shadowword.h and not CM.db.healers.frostybolt,"match over: healers and non-healers saved, pure classes skipped")
leave()
BG.players=team(); BG.flip=false; enter()
plate("nameplate1",by("Resto Shammy")); plate("nameplate2",by("Shadow Word")); run(6)
ok(mark("nameplate1").alert.shown and not mark("nameplate1").unsure.shown,"next match: known Horde healer flagged within seconds, no ?")
ok(not mark("nameplate2").alert.shown,"...and the Shadow Priest isn't")
-- respecced
by("Resto Shammy").h,by("Resto Shammy").d=500,45000; run(170)
ok(mark("nameplate1").unsure.shown,"they've gone DPS: drops to ?")
leave()
plate("nameplate1",{name="Resto Shammy",c="SHAMAN",f=0}); run(1)
ok(mark("nameplate1").alert.shown,"also flagged out in the world")
epoch=epoch+15*24*3600; CM:LoadSettings(); ok(next(CM.db.healers)==nil,"forgotten after two weeks")
-- nothing sorted outside battlegrounds
local n=#BG.sorts; run(60); ok(#BG.sorts==n,"never sorts outside battlegrounds")
-- one healer only / equal numbers early on
BG.players=team(); for _,p in ipairs(BG.players) do p.h,p.d=0,0 end; enter(); plate("nameplate1",by("Resto Shammy")); run(200); ok(true,"all-zero scoreboard: no errors")
leave()
noErrors()
