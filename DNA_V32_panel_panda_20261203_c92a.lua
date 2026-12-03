-- DNA V25: passive player-associated fish observation logger.
-- Only use in an experience you own or are authorized to test.
-- No server calls, HTTP, hooks, or changes to game state.
-- Counts messages, NOT guaranteed unique catches or complete server totals.
-- Run once; automatically ends after 10 minutes or 5000 observations.
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local H=game:GetService('HttpService')
local active=true
local started=os.clock()
local links,seen,totals={},{},{}
local attached,count=0,0
-- UI-only addition. Observation/parser/output logic remains V32.
-- Uses normal PlayerGui; no executor-only UI or network functions.
local refreshPanel=function() end
local function createPandaPanel()
 local observer=Players.LocalPlayer
 if not observer then warn('[DNA32] Panel requires a local client.');return end
 local playerGui=observer:WaitForChild('PlayerGui',10)
 if not playerGui then warn('[DNA32] PlayerGui unavailable; Output logging continues.');return end
 local gui=Instance.new('ScreenGui')
 gui.Name='DNA32PandaPanel'
 gui.ResetOnSpawn=false
 gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
 gui.DisplayOrder=50
 local uiLinks={}
 local function connect(signal,fn)
  local connection=signal:Connect(fn)
  uiLinks[#uiLinks+1]=connection
 end
 local function label(parent,name,value,position,size)
  local node=Instance.new('TextLabel')
  node.Name=name;node.Text=value;node.Position=position;node.Size=size
  node.BackgroundTransparency=1;node.TextColor3=Color3.fromRGB(234,245,255)
  node.Font=Enum.Font.Gotham;node.TextSize=13
  node.TextXAlignment=Enum.TextXAlignment.Left
  node.Parent=parent
  return node
 end
 local function rounded(node)
  local corner=Instance.new('UICorner');corner.CornerRadius=UDim.new(0,12);corner.Parent=node
 end
 local panel=Instance.new('Frame')
 panel.Name='Panel';panel.Size=UDim2.fromOffset(290,105)
 panel.Position=UDim2.fromOffset(20,80)
 panel.BackgroundColor3=Color3.fromRGB(20,30,52);panel.BorderSizePixel=0
 panel.Active=true;panel.Parent=gui;rounded(panel)
 local title=label(panel,'DragTitle','DNA by Panda',UDim2.fromOffset(14,5),UDim2.new(1,-65,0,32))
 title.Font=Enum.Font.GothamBold;title.TextSize=17;title.Active=true
 local status=label(panel,'Status','Pemantau lokal aktif',UDim2.fromOffset(14,44),UDim2.new(1,-28,0,22))
 local detail=label(panel,'Detail','0 pesan diamati',UDim2.fromOffset(14,70),UDim2.new(1,-28,0,22))
 detail.TextColor3=Color3.fromRGB(137,223,205)
 local minimize=Instance.new('TextButton')
 minimize.Name='Minimize';minimize.Text='−';minimize.TextSize=24
 minimize.Font=Enum.Font.GothamBold;minimize.Size=UDim2.fromOffset(34,30)
 minimize.Position=UDim2.new(1,-42,0,6)
 minimize.BackgroundColor3=Color3.fromRGB(38,63,78)
 minimize.TextColor3=Color3.new(1,1,1);minimize.Parent=panel;rounded(minimize)
 local compact=Instance.new('TextButton')
 compact.Name='PandaMinimized';compact.Text='🐼  DNA by Panda'
 compact.Font=Enum.Font.GothamBold;compact.TextSize=15
 compact.Size=UDim2.fromOffset(190,46);compact.Position=panel.Position
 compact.BackgroundColor3=Color3.fromRGB(20,55,61)
 compact.TextColor3=Color3.fromRGB(234,245,255)
 compact.Visible=false;compact.Parent=gui;rounded(compact)
 local inputService=game:GetService('UserInputService')
 local drag=nil
 local suppressCompactUntil=0
 local function bindDrag(handle,target)
  connect(handle.InputBegan,function(input)
   if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
   drag={input=input,target=target,start=input.Position,origin=target.Position,moved=false}
  end)
 end
 bindDrag(title,panel)
 bindDrag(compact,compact)
 connect(inputService.InputChanged,function(input)
  if not drag then return end
  if drag.input.UserInputType==Enum.UserInputType.Touch then
   if input~=drag.input then return end
  elseif input.UserInputType~=Enum.UserInputType.MouseMovement then return end
  local delta=input.Position-drag.start
  if delta.Magnitude<6 and not drag.moved then return end
  drag.moved=true
  local camera=workspace.CurrentCamera
  local viewport=camera and camera.ViewportSize or Vector2.new(800,600)
  local origin=drag.origin
  local x=origin.X.Offset+delta.X
  local y=origin.Y.Offset+delta.Y
  -- Keep the drag handle accessible even on a narrow screen.
  x=math.clamp(x,0,math.max(0,viewport.X-drag.target.AbsoluteSize.X))
  y=math.clamp(y,0,math.max(0,viewport.Y-drag.target.AbsoluteSize.Y-60))
  drag.target.Position=UDim2.fromOffset(x,y)
 end)
 connect(inputService.InputEnded,function(input)
  if not drag then return end
  if input==drag.input or (drag.input.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseButton1) then
   if drag.moved and drag.target==compact then suppressCompactUntil=os.clock()+0.25 end
   drag=nil
  end
 end)
 connect(minimize.Activated,function()
  compact.Position=panel.Position;panel.Visible=false;compact.Visible=true;drag=nil
 end)
 connect(compact.Activated,function()
  if (drag and drag.moved) or os.clock()<suppressCompactUntil then return end
  panel.Position=compact.Position;compact.Visible=false;panel.Visible=true;drag=nil
 end)
 refreshPanel=function()
  if not gui.Parent then return end
  status.Text=active and 'Pemantau lokal aktif' or 'Pemantauan selesai'
  detail.Text=tostring(count)..' pesan diamati • '..tostring(attached)..' kanal'
 end
 gui.Destroying:Connect(function()
  for _,connection in ipairs(uiLinks) do connection:Disconnect() end
  refreshPanel=function() end
 end)
 gui.Parent=playerGui
 refreshPanel()
end
local panelOK,panelError=pcall(createPandaPanel)
if not panelOK then warn('[DNA32] Panel unavailable: '..tostring(panelError)) end
local function out(v)
 refreshPanel()
 local ok,s=pcall(function() return H:JSONEncode(v) end)
 if ok then print('[DNA32] '..s) else warn('[DNA32] Encode failed') end
end
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
local function text(v,max) if type(v)=='string' then return string.sub(v,1,max or 120) end end
local function playerOf(v)
 if typeof(v)~='Instance' then return end
 if v:IsA('Player') then return v,'Player argument' end
 if v:IsA('Model') then
  local p=Players:GetPlayerFromCharacter(v)
  if p then return p,'Exact character instance match' end
 end
end
local function metadata(m)
 local r={}
 -- Weight is deliberately excluded from recap output.
 if type(m.Shiny)=='boolean' then r.Shiny=m.Shiny end
 r.VariantId=text(m.VariantId)
 if finite(m.VariantSeed) then r.variantSeed=m.VariantSeed end
 -- Preserve only explicit item UUID fields, never invent one.
 r.itemUUID=text(m.UUID or m.ItemUUID or m.InventoryItemUUID)
 if type(m.Attributes)=='table' then
  r.source=text(m.Attributes.Source)
  r.petUUID=text(m.Attributes.PetUUID)
 end
 return r
end
local function parseLabel(label)
 local name=label:gsub('<[^>]->',''):match('^%s*(.-)%s*$')
 local big,shiny=false,false
 -- Only whole leading words are removed, never words inside a fish name.
 for i=1,2 do
  local rest=name:match('^Big%s+(.+)$')
  if rest then big=true;name=rest
  else
   rest=name:match('^Shiny%s+(.+)$')
   if rest then shiny=true;name=rest else break end
  end
 end
 return name,big,shiny
end
local function petRelation(uuid)
 local matches={}
 if not uuid then return matches end
 for _,p in ipairs(Players:GetPlayers()) do
  local roles={}
  for _,key in ipairs({'EquippedPetUUID','EquippedSupportPetUUID'}) do
   if p:GetAttribute(key)==uuid then roles[#roles+1]=key end
  end
  if #roles>0 then matches[#matches+1]={userId=p.UserId,name=p.Name,roles=roles} end
 end
 return matches
end
local roster={}
local function registerPlayer(p)
 local key=tostring(p.UserId)
 roster[key]=roster[key] or {userId=p.UserId,name=p.Name,firstSeenSeconds=os.clock()-started}
 roster[key].present=true
 roster[key].displayName=p.DisplayName
 out({kind='PLAYER_PRESENT',seconds=os.clock()-started,userId=p.UserId,name=p.Name,displayName=p.DisplayName})
end
local function summary(kind,reason)
 local coverage={}
 for key,p in pairs(roster) do
  local observed=totals[key]
  coverage[#coverage+1]={userId=p.userId,name=p.name,displayName=p.displayName,present=p.present,firstSeenSeconds=p.firstSeenSeconds,leftSeconds=p.leftSeconds,observedMessages=observed and observed.observedMessages or 0,status=observed and 'MESSAGES_OBSERVED' or 'NO_MESSAGES_OBSERVED',note='No messages observed does not establish zero catches'}
 end
 table.sort(coverage,function(a,b) return a.name<b.name end)
 out({kind='PLAYER_COVERAGE',seconds=os.clock()-started,players=coverage})
 local rows={}
 for _,v in pairs(totals) do rows[#rows+1]=v end
 table.sort(rows,function(a,b) return a.observedMessages>b.observedMessages end)
 out({kind=kind,reason=reason,seconds=os.clock()-started,observedMessages=count,players=rows,note='Raw message counts. No heuristic deduplication. Without pet source does not mean manual. No complete-server coverage claim.'})
end
local function finish(reason)
 if not active then return end
 active=false
 for _,c in ipairs(links) do c:Disconnect() end
 summary('END',reason)
 print('[DNA32] SELESAI. Ekspor Output bertanda DNA32. Jumlah pesan bukan jaminan jumlah ikan unik.')
end
local function attach(o)
 if not active or seen[o] then return end
 if not (o:IsA('RemoteEvent') or o:IsA('UnreliableRemoteEvent')) then return end
 seen[o]=true;attached=attached+1
 links[#links+1]=o.OnClientEvent:Connect(function(...)
  if not active then return end
  local n=select('#',...)
  local a,b,c,d,e=...
  local p,basis=playerOf(a)
  local name,m,pattern,rarity
  if p and (n==4 or n==5) and typeof(b)=='Vector3' and type(c)=='string' and type(d)=='table' and finite(d.Weight) then
   name,m,pattern=c,d,'Player,position,fish-name,metadata'
  elseif n==6 and type(a)=='string' and typeof(c)=='Vector3' and type(d)=='string' and type(e)=='table' and finite(e.Weight) then
   p,basis=playerOf(b)
   if p then name,m,pattern,rarity=d,e,'rarity,character,position,fish-name,metadata',text(a) end
  end
  if not p or not name then return end
  count=count+1
  local data=metadata(m)
  local viaPet=data.source=='PetFishing'
  local id=tostring(p.UserId)
  local row=totals[id]
  if not row then
   row={userId=p.UserId,name=p.Name,observedMessages=0,viaPetMessages=0,withoutPetSourceMessages=0,petAttributeConfirmedMessages=0,petAttributeUnresolvedMessages=0,petAttributeConflictMessages=0,fish={},variants={},shinyMessages=0,rarityUnknownMessages=0}
   totals[id]=row
  end
  row.observedMessages=row.observedMessages+1
  if viaPet then row.viaPetMessages=row.viaPetMessages+1 else row.withoutPetSourceMessages=row.withoutPetSourceMessages+1 end
  local petMatches=viaPet and petRelation(data.petUUID) or {}
  local petStatus='NOT_PET_SOURCE'
  if viaPet then
   if #petMatches==1 and petMatches[1].userId==p.UserId then
    petStatus='EQUIPPED_UUID_CONFIRMS_MESSAGE_PLAYER'
    row.petAttributeConfirmedMessages=row.petAttributeConfirmedMessages+1
   elseif #petMatches==0 then
    petStatus='NO_EQUIPPED_UUID_MATCH'
    row.petAttributeUnresolvedMessages=row.petAttributeUnresolvedMessages+1
   else
    petStatus='AMBIGUOUS_OR_CONFLICTING_EQUIPPED_UUID'
    row.petAttributeConflictMessages=row.petAttributeConflictMessages+1
   end
  end
  local baseName,bigPrefix,shinyPrefix=parseLabel(text(name,160))
  if bigPrefix then data.Big=true end
  data.BigStatus=bigPrefix and 'TRUE_FROM_NAME_PREFIX' or 'UNKNOWN'
  data.BigSource=bigPrefix and 'message_name_prefix' or 'not_available'
  if data.Shiny==nil and shinyPrefix then data.Shiny=true end
  if data.VariantId then row.variants[data.VariantId]=(row.variants[data.VariantId] or 0)+1 end
  if data.Shiny==true then row.shinyMessages=row.shinyMessages+1 end
  row.bigMessages=row.bigMessages or 0
  row.bigUnknownMessages=row.bigUnknownMessages or 0
  if data.Big==true then row.bigMessages=row.bigMessages+1 else row.bigUnknownMessages=row.bigUnknownMessages+1 end
  if not rarity then row.rarityUnknownMessages=row.rarityUnknownMessages+1 end
  local fishName=baseName
  row.fish[fishName]=(row.fish[fishName] or 0)+1
  out({kind='OBSERVATION',sequence=count,seconds=os.clock()-started,utcTimestamp=DateTime.now():ToIsoDate(),channel=o:GetFullName(),player={name=p.Name,userId=p.UserId},playerBasis=basis,fishName=fishName,originalName=text(name,160),catalogStatus='LEGACY_CATALOG_NOT_LOADED',rarity=rarity or 'UNKNOWN',metadata=data,viaPet=viaPet,petAttributeStatus=petStatus,petPlayerCandidates=petMatches,pattern=pattern,attribution='Player associated with visual message; catcher role not independently verified for every event'})
  if count>=5000 then finish('observation limit') end
 end)
end
out({kind='START',schemaVersion='local-recap-1',mode='LOCAL_OUTPUT_ONLY',duration=600,limit=5000,note='Player-associated fish messages only. Logs every accepted message; same name/weight never automatically merged.'})
links[#links+1]=Players.PlayerAdded:Connect(registerPlayer)
links[#links+1]=Players.PlayerRemoving:Connect(function(p)
 local r=roster[tostring(p.UserId)]
 if r then r.present=false;r.leftSeconds=os.clock()-started end
 out({kind='PLAYER_LEFT',seconds=os.clock()-started,userId=p.UserId,name=p.Name})
end)
for _,p in ipairs(Players:GetPlayers()) do registerPlayer(p) end
local me=Players.LocalPlayer
if me then out({kind='OBSERVER',name=me.Name,userId=me.UserId}) end
links[#links+1]=RS.DescendantAdded:Connect(attach)
for _,o in ipairs(RS:GetDescendants()) do attach(o) end
out({kind='READY',attached=attached})
for seconds=60,540,60 do task.delay(seconds,function() if active then summary('SUMMARY','periodic') end end) end
task.delay(600,function() finish('time limit') end)
