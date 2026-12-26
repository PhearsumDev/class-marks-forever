-- Settings saved by older versions carry over.
local function from(old,want,what)
  ClassMarksDB=old; CM:LoadSettings(); local db=CM.db
  for k,v in pairs(want) do if db[k]~=v then error(("%s: %s is %s, not %s"):format(what,k,tostring(db[k]),tostring(v))) end end
  for _,k in ipairs{"everyone","enemies","group","friendly","healersOnly","specMode","specs","roles","rolesNoDps"} do if db[k]~=nil then error(what..": old setting "..k.." left behind") end end
  CM:Changed(); ok(true,what) end
from({},{whoEnemy="all",whoGroup="all",whoFriend="all",alwaysTarget=true,specIcon=true,specName=false,size=30},"new players get the defaults")
from({everyone=true,enemies=true,group=true,friendly=true,healersOnly=false,specMode="icon",size=44},{whoEnemy="all",whoGroup="all",whoFriend="all",alwaysTarget=true,specIcon=true,specName=false,size=44},"1.8 defaults")
from({everyone=false,enemies=true,group=true,friendly=true},{whoEnemy="none",whoGroup="none",whoFriend="none",alwaysTarget=true},"your target only")
from({everyone=true,enemies=true,group=false,friendly=false},{whoEnemy="all",whoGroup="none",whoFriend="none",alwaysTarget=true},"enemies only")
from({everyone=true,enemies=true,group=true,friendly=false,healersOnly=true},{whoEnemy="healers",whoGroup="healers",whoFriend="none",alwaysTarget=false},"healers only, without strangers")
from({everyone=false,healersOnly=true},{whoEnemy="healers",whoGroup="healers",whoFriend="healers",alwaysTarget=false},"healers only on your target: all healers")
from({specMode="both"},{specIcon=true,specName=true},"spec shown as both")
from({specMode="text"},{specIcon=false,specName=true},"spec shown as text")
from({specMode="off"},{specIcon=false,specName=false},"spec off")
from({specs=false,roles=true,rolesNoDps=true},{specIcon=false,roleTank=true,roleDps=false},"settings from before 1.4")
from({marked={oldmark=true,notone=false,junk=3},healers={gone={h=true,c="PRIEST",t=1}}},{},"1.8 healer marks")
ok(CM.db.marked.oldmark.h==true and CM.db.marked.notone.h==false and CM.db.marked.junk==nil and CM.db.healers.gone==nil,"...kept, and old battleground healers dropped")
CM:LoadSettings(); ok(CM.db.marked.oldmark.h==true and CM.db.whoEnemy=="all","loading twice changes nothing")
noErrors()
