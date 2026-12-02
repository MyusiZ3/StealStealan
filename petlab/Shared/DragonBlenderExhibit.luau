local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local json = game:GetService("HttpService")
local Exhibit = {}
Exhibit.Name = "Slot_04_BlenderVoidDragon"

function Exhibit.Build()
 local data = json:JSONDecode(require(script.Parent.DragonBlenderGeometry))
 local model = Instance.new("Model")
 model.Name = Exhibit.Name
 model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
 local origin = CFrame.new(65, 0.8, 84) * CFrame.Angles(0, math.rad(150), 0)
 for name, group in pairs(data) do
  local assembly = Instance.new("Model")
  assembly.Name = name
  for material, payload in pairs(group.b) do
   local buf = encoding:Base64Decode(buffer.fromstring(payload))
   local n = buffer.readu32(buf,0)
   local edit = assert(assets:CreateEditableMesh())
   local ids, colors = {}, {}
   local lo, hi = Vector3.one*math.huge, -Vector3.one*math.huge
   for i=0,n-1 do
    local at=4+6*i
    local v=Vector3.new(buffer.readi16(buf,at),buffer.readi16(buf,at+2),buffer.readi16(buf,at+4))/1000
    lo=lo:Min(v)
    hi=hi:Max(v)
    ids[i]=edit:AddVertex(v)
   end
   local center=(lo+hi)/2
   for _,id in pairs(ids) do edit:SetPosition(id,edit:GetPosition(id)-center) end
   for at=4+6*n,buffer.len(buf)-9,9 do
    local face=edit:AddTriangle(ids[buffer.readu16(buf,at)],ids[buffer.readu16(buf,at+2)],ids[buffer.readu16(buf,at+4)])
    local r,g,b=buffer.readu8(buf,at+6),buffer.readu8(buf,at+7),buffer.readu8(buf,at+8)
    local key=r*65536+g*256+b
    colors[key]=colors[key] or edit:AddColor(Color3.fromRGB(r,g,b),1)
    local id=colors[key]
    edit:SetFaceColors(face,{id,id,id})
   end
   local result,content=assets:CreateDataModelContentAsync(Content.fromObject(edit))
   assert(result==Enum.CreateContentResult.Success,tostring(result))
   local part=assets:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box})
   edit:Destroy()
   part.Name=material
   part.Color=Color3.new(1,1,1)
   part.Material=Enum.Material[material]
   part.Anchored=true
   part.DoubleSided=true
   part.CanCollide=false
   part.CanTouch=false
   part.CFrame=origin*CFrame.new((lo+hi)/2)
   part.Parent=assembly
  end
  assembly.WorldPivot=origin*CFrame.new(table.unpack(group.p))
  assembly.Parent=model
 end
 return model
end
return Exhibit

