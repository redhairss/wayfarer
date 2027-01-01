-- luajit tools/check_climbs.lua <server folder> <places.lua from list_places.lua> part parts : lines that go UP a ledge, and whether there is another way
package.path='./?.lua;'..package.path
local N=require('core.navmesh') local R=dofile('cdata/routes.lua') local B=dofile('cdata/bridges.lua')
local NAV=arg[1]..'/navmeshes/'
local part,parts=tonumber(arg[3]),tonumber(arg[4]) local q,by,into={}, {}, {}
for _,p in ipairs(dofile(arg[2])) do by[p[1]]=by[p[1]] or {} table.insert(by[p[1]],p) end
for from,l in pairs(R.exits) do for i,e in ipairs(l) do into[e[1]]=into[e[1]] or {} table.insert(into[e[1]],{from..':'..i,e}) end end
local zs={} for z,l in pairs(B) do if type(z)=='number' and R.nav[z] then for _,b in ipairs(l) do if math.abs(b[3]-b[6])>1 and b[7]~='down' then zs[#zs+1]=z break end end end end table.sort(zs)
for zi,z in ipairs(zs) do if zi%parts==part-1 then
 local d={} for _,b in ipairs(B[z]) do local c={unpack(b)} if math.abs(b[3]-b[6])>1 and b[7]~='down' then if b[3]>b[6] then c={b[4],b[5],b[6],b[1],b[2],b[3],'down'} else c[7]='down' end end d[#d+1]=c end
 local m,w=N.open(NAV..R.nav[z]..'.nav',B[z]),N.open(NAV..R.nav[z]..'.nav',d)
 local goals={} for _,p in ipairs(by[z] or {}) do goals[#goals+1]={('place %.0f,%.0f,%.0f'):format(p[2],p[3],p[4] or 0),p[2],p[3],p[4] or 0} end
 for i,e in ipairs(R.exits[z] or {}) do goals[#goals+1]={'exit '..i..' '..(R.nav[e[1]] or e[1]),e[2],e[3],e[4],true} end
 local out={}
 for _,g in ipairs(goals) do local only,round,ok,total={}, {}, 0,0
  for _,i in ipairs(into[z] or {}) do local e=i[2] local a={x=e[5],y=e[6],h=e[7]} local b={x=g[2],y=g[3],h=g[4]} local r=g[5] and 40 or 12
   local p,l=m:path(a,b,r) if p then total=total+1 local p2,l2=w:path(a,b,r) if not p2 then only[#only+1]=i[1] elseif l2>l+2 then round[#round+1]=('%s %d>%d'):format(i[1],l,l2) else ok=ok+1 end end end
  if #only>0 or #round>0 then out[#out+1]=('  %-34s %s  ok from %d | ONLY CLIMB: %s | longer way round: %s'):format(g[1],ok+#round>0 and 'SOME' or 'NONE',ok,table.concat(only,' '),table.concat(round,', ')) end end
 print(z,R.nav[z],#goals..' goals, '..#out..' hit') for _,s in ipairs(out) do print(s) end m,w=nil,nil collectgarbage() end end
