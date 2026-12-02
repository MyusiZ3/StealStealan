local run=game:GetService("RunService")
local folder=workspace:WaitForChild("VehicleShowroom")
local exhibitName="Slot_04_BlenderVoidDragon"
local groups={}
local function track(model)
 if model.Name~=exhibitName then return end
 table.clear(groups)
 for _,group in model:GetChildren() do
  if group.Name~="Coachwork" then
   table.insert(groups,{group,group:GetPivot()})
  end
 end
end
folder.ChildAdded:Connect(track)
local initial=folder:FindFirstChild(exhibitName)
if initial then track(initial) end
local elapsed=0
run.RenderStepped:Connect(function(dt)
 elapsed+=dt
 if elapsed<1/30 then return end
 elapsed=0
 local cam=workspace.CurrentCamera
 if not cam or (cam.CFrame.Position-Vector3.new(65,1,84)).Magnitude>200 then return end
 local t=workspace:GetServerTimeNow()%6/6
 local boost=math.clamp(math.min((t-.31)/.18,(.98-t)/.23),0,1)
 for _,item in groups do
  local g,base=item[1],item[2]
  if not g.Parent then continue end
  local n=g.Name
  local rot=CFrame.identity
  if n:match("^Axle") then rot=CFrame.Angles(-math.pi*8*math.clamp((t-.29)/.71,0,1)^1.45,0,0)
  elseif n:match("^Halo") then rot=CFrame.Angles(0,0,-2*math.pi*t)
  elseif n:match("^Galaxy") then rot=CFrame.Angles(0,0,4*math.pi*t)
  elseif n:match("^Crown") then rot=CFrame.new(0,.12*(1-math.cos(4*math.pi*t)),0)
  elseif n:match("^Sigil") then rot=CFrame.Angles(0,math.pi*t/3,0)
  elseif n:match("^Wing") then rot=CFrame.Angles(0,0,(if n:match("001") then -1 else 1)*.24*boost)
  elseif n:match("^Boost") then
   local scale=math.max(.002,boost)
   if math.abs(scale-g:GetScale())>.001 then g:ScaleTo(scale) end
   continue
  end
  g:PivotTo(base*rot)
 end
end)
